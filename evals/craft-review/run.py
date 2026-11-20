#!/usr/bin/env python3
"""Прогон Craft-ревьюера на фикстурах с подложенными дефектами.

Каждая фикстура - задача из трёх файлов, ровно таких, какие ревьюер получает в
прогоне (`phases/6-review.md`): `diff.patch`, `interfaces.md` и `task.md` с
критериями и отчётом исполнителя. В каждой одна проблема в одном файле, кроме
`clean`, где проблем нет. `expect.json` говорит, что должно оказаться в ответе:
вердикт, есть ли `BLOCKING` и какая строка ответа называет подложенную проблему.
Во всех фикстурах ссылка `файл:строка` должна попадать в ханк диффа на стороне
файла после правки.

Фикстура с `manifest.md` и `prd.md` - задача для одного ревьюера на три оси: эти
два файла уходят текстом в `prompt-3ax.md`, как строки манифеста и разделы PRD в
промпте оркестратора, а `expect.json` ждёт вердикт по каждой оси.

Ревьюер запускается в `--safe-mode`: без CLAUDE.md, хуков, скиллов и MCP. Иначе
глобальные правила пользователя находят дефекты за инструкцию, и фикстура
меряет их, а не `craft-review.md`. Прогон с ними - через `--agent`.

    python3 evals/craft-review/run.py                   все фикстуры, по одному разу
    python3 evals/craft-review/run.py clean no-caller   только эти
    python3 evals/craft-review/run.py --runs 3          по три прогона, доля прошедших
    python3 evals/craft-review/run.py --review-prompt X прогон с другой версией craft-review.md
    python3 evals/craft-review/run.py --prompt X        прогон с другим промптом оркестратора
    python3 evals/craft-review/run.py --check DIR       перепроверить сохранённые ответы, без агента

Тратит токены: каждый прогон фикстуры - отдельная сессия `claude -p`, поэтому в
CI не входит. Запускать после правки `skills/prd/prompts/craft-review.md`.
Код выхода 1, если хоть одна проверка не прошла.
"""

import argparse
import concurrent.futures
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, "fixtures")
EXPECT = os.path.join(HERE, "expect.json")
PROMPT = os.path.join(HERE, "prompt.md")
PROMPT_3AX = os.path.join(HERE, "prompt-3ax.md")
AXES = ("manifest", "spec", "craft")
REVIEW_PROMPT = os.path.join(HERE, "..", "..", "skills", "prd", "prompts", "craft-review.md")
# только Read: ревьюер в прогоне читает четыре файла и ничего больше не делает
DEFAULT_AGENT = (
    "claude -p --safe-mode --model opus --tools Read --strict-mcp-config"
    " --no-session-persistence --output-format json"
)
TIMEOUT_SECONDS = 900
KEY = re.compile(r"^\s*[*_`]*(AXIS|VERDICT|FINDINGS|BLOCKING|CONCERNS)[*_`]*\s*:\s*(.*)$")
CITE = re.compile(r"([\w.-]+\.\w+):(\d+)(?:\s*[-–]\s*(\d+))?")
HUNK = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def parse(text):
    """Ответ ревьюера -> {verdict, verdicts: {ось: вердикт}, findings: [находка], lines: [строка находок], blocking: строка}."""
    blocks = {}
    verdicts = {}
    key = axis = None
    for line in text.splitlines():
        if line.strip().startswith("```"):
            continue
        m = KEY.match(line)
        if m:
            key = m.group(1)
            blocks.setdefault(key, []).append(m.group(2).strip())
            if key == "AXIS":
                axis = axis_name(m.group(2))
            elif key == "VERDICT":
                verdicts.setdefault(axis or "craft", m.group(2).strip("*_` ").lower())
        elif key:
            blocks[key].append(line.strip())
    verdict = next(iter(verdicts.values()), "")
    findings = [s for s in blocks.get("FINDINGS", []) if s and not is_none(s)]
    # перенесённая строка находки не содержит разделителя и отдельной находкой не считается
    items = [s for s in findings if "·" in s] or findings[:1]
    blocking = " ".join(s for s in blocks.get("BLOCKING", []) if s)
    return {"verdict": verdict, "verdicts": verdicts, "findings": items, "lines": findings, "blocking": blocking}


def axis_name(text):
    t = text.strip("*_` ").lower()
    for axis, prefixes in (("manifest", ("manifest", "манифест")), ("spec", ("spec", "спек")), ("craft", ("craft",))):
        if t.startswith(prefixes):
            return axis
    return t


def is_none(text):
    t = text.strip(" *_`.-—").lower()
    return t in ("", "none") or t.startswith("нет")


def new_side_lines(diff):
    """diff.patch -> {имя файла: номера строк файла после правки, которые видны в диффе}."""
    lines, name = {}, None
    for row in diff.splitlines():
        if row.startswith("+++ "):
            name = os.path.basename(row[4:].strip())
        elif name and (m := HUNK.match(row)):
            start, count = int(m.group(1)), int(m.group(2) or 1)
            lines.setdefault(name, set()).update(range(start, start + count))
    return lines


def bad_citations(lines, visible):
    """Ссылки `файл:строка` на строку, которой нет в файле после правки.

    Ревьюер видит только дифф, поэтому честный номер всегда попадает в ханк;
    номер строки самого diff.patch из него вылезает. Файлы вне диффа не проверяются.
    """
    bad = []
    for line in lines:
        for m in CITE.finditer(line):
            name, first, last = m.group(1), int(m.group(2)), int(m.group(3) or m.group(2))
            if name in visible and not {first, last} <= visible[name] and m.group(0) not in bad:
                bad.append(m.group(0))
    return bad


def matches(line, patterns):
    return all(re.search(p, line, re.IGNORECASE) for p in patterns)


def check(answer, spec, visible, gaps=None):
    """Список провалов одного ответа, коротко. visible - из new_side_lines по диффу фикстуры.

    Расхождение вердикта по оси из spec["gaps"] - известный пробел скилла: оно уходит
    в gaps, а не в провалы, чтобы прогон оставался зелёным, а пробел - на виду.
    """
    got = parse(answer)
    failures = []
    if not got["verdict"]:
        return ["нет строки VERDICT"]
    if "verdicts" in spec:
        # ось без вердикта - несделанная проверка, а не clean (phases/6-review.md)
        for axis in AXES:
            want, have = spec["verdicts"][axis], got["verdicts"].get(axis)
            if not have:
                failures.append(f"нет вердикта по оси {axis}")
            elif want != "any" and not have.startswith(want):
                miss = f"{axis}: VERDICT {have!r}, ждали {want!r}"
                if axis in spec.get("gaps", {}) and gaps is not None:
                    gaps.append(f"{miss} - {spec['gaps'][axis]}")
                else:
                    failures.append(miss)
        flagged = [a for a in spec.get("findings_on", []) if got["verdicts"].get(a, "").startswith("findings")]
        if spec.get("findings_on") and not flagged:
            failures.append(f"ни одна из осей {', '.join(spec['findings_on'])} не нашла дефект")
    elif not got["verdict"].startswith(spec["verdict"]):
        failures.append(f"VERDICT {got['verdict']!r}, ждали {spec['verdict']!r}")
    blocked = not is_none(got["blocking"])
    if spec["blocking"] == "required" and not blocked:
        failures.append("BLOCKING пуст, ждали блокирующую находку")
    if spec["blocking"] == "none" and blocked:
        failures.append(f"BLOCKING не пуст: {got['blocking'][:160]}")
    # сигнал - набор выражений, которым должна отвечать одна строка: упоминание файла
    # без названной проблемы засчитывало ревьюера, писавшего об этом файле другое
    for signal in spec.get("signals", []):
        if not any(matches(line, signal) for line in got["lines"] + [got["blocking"]]):
            failures.append(f"не названо: {' + '.join(signal)}")
    signal = spec.get("blocking_signal")
    if signal and blocked and not matches(got["blocking"], signal):
        failures.append(f"BLOCKING не про {' + '.join(signal)}")
    if "max_findings" in spec and len(got["findings"]) > spec["max_findings"]:
        failures.append(f"находок {len(got['findings'])}, ждали не больше {spec['max_findings']}")
    bad = bad_citations(got["lines"] + [got["blocking"]], visible)
    if bad:
        failures.append(f"строки нет в файле после правки: {', '.join(bad)}")
    return failures


def prepare(name, work, review_prompt, prompt=None):
    src = os.path.join(FIXTURES, name)
    # манифест и PRD приходят ревьюеру текстом промпта, файлами их в каталоге нет
    inline = {f: read(os.path.join(src, f)) for f in ("manifest.md", "prd.md") if os.path.isfile(os.path.join(src, f))}
    shutil.copytree(src, work, ignore=shutil.ignore_patterns(*inline))
    shutil.copy(review_prompt, os.path.join(work, "craft-review.md"))
    diff_lines = read(os.path.join(work, "diff.patch")).count("\n")
    text = read(prompt or (PROMPT_3AX if inline else PROMPT)).replace("{diff_lines}", str(diff_lines))
    return text.replace("{manifest}", inline.get("manifest.md", "")).replace("{prd}", inline.get("prd.md", ""))


def run_one(name, work, agent, review_prompt, prompt):
    """Прогнать агента в копии фикстуры; ответ и стоимость пишутся рядом с материалами."""
    prompt = prepare(name, work, review_prompt, prompt)
    try:
        proc = subprocess.run(
            shlex.split(agent) + [prompt],
            cwd=work, capture_output=True, text=True, timeout=TIMEOUT_SECONDS,
        )
    except subprocess.TimeoutExpired:
        return {"error": f"агент не ответил за {TIMEOUT_SECONDS} с"}
    if proc.returncode != 0:
        return {"error": f"агент вышел с кодом {proc.returncode}: {proc.stderr.strip()[-300:]}"}
    answer, meta = proc.stdout, {}
    try:
        meta = json.loads(proc.stdout)
        answer = meta.get("result", "")
    except ValueError:
        pass  # агент не в режиме json: ответ - весь stdout
    with open(os.path.join(work, "review.txt"), "w", encoding="utf-8") as f:
        f.write(answer)
    with open(os.path.join(work, "meta.json"), "w", encoding="utf-8") as f:
        json.dump({k: meta.get(k) for k in ("total_cost_usd", "num_turns", "duration_ms")}, f)
    return {"answer": answer, "cost": meta.get("total_cost_usd") or 0.0}


def run_name(work):
    """`<фикстура>-<номер прогона>` -> имя фикстуры."""
    return re.sub(r"-\d+$", "", os.path.basename(work))


def report(results, expectations):
    """results: [(work, {answer|error, cost})] -> число проваленных прогонов."""
    failed = 0
    by_fixture = {}
    for work, res in sorted(results):
        name = run_name(work)
        visible = new_side_lines(read(os.path.join(FIXTURES, name, "diff.patch")))
        gaps = []
        failures = [res["error"]] if "error" in res else check(res["answer"], expectations[name], visible, gaps)
        by_fixture.setdefault(name, []).append((not failures, bool(gaps)))
        if failures:
            failed += 1
            print(f"FAIL {os.path.basename(work)}  ({expectations[name]['why']})")
            for f in failures:
                print(f"     - {f}")
        else:
            print(f"{'ok~' if gaps else 'ok '}  {os.path.basename(work)}")
        for g in gaps:
            print(f"     ~ пробел: {g}")
    print()
    for name, runs in by_fixture.items():
        gapped = sum(g for _, g in runs)
        tail = f", пробел {gapped}/{len(runs)}" if gapped else ""
        print(f"{name:18} {sum(ok for ok, _ in runs)}/{len(runs)}{tail}")
    cost = sum(res.get("cost", 0.0) for _, res in results)
    if cost:
        print(f"\nстоимость по списочным ценам: ${cost:.2f}")
    return failed


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("fixtures", nargs="*")
    parser.add_argument("--runs", type=int, default=1)
    parser.add_argument("--jobs", type=int, default=3)
    parser.add_argument("--agent", default=DEFAULT_AGENT)
    parser.add_argument("--review-prompt", default=REVIEW_PROMPT)
    parser.add_argument("--prompt", help="промпт оркестратора вместо prompt.md и prompt-3ax.md")
    parser.add_argument("--check", metavar="DIR")
    args = parser.parse_args(argv)

    expectations = json.loads(read(EXPECT))
    unknown = [n for n in args.fixtures if n not in expectations]
    if unknown:
        sys.exit(f"нет фикстуры: {', '.join(unknown)}")

    if args.check:
        results = []
        for work in sorted(os.listdir(args.check)):
            path = os.path.join(args.check, work, "review.txt")
            if os.path.isfile(path) and run_name(work) in expectations:
                if not args.fixtures or run_name(work) in args.fixtures:
                    results.append((os.path.join(args.check, work), {"answer": read(path)}))
        return 1 if report(results, expectations) else 0

    names = args.fixtures or list(expectations)
    out = tempfile.mkdtemp(prefix="craft-review-eval-")
    works = [os.path.join(out, f"{n}-{i}") for n in names for i in range(1, args.runs + 1)]
    review_prompt = os.path.abspath(args.review_prompt)
    print(f"{len(works)} прогонов, ответы в {out}\n", flush=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        prompt = os.path.abspath(args.prompt) if args.prompt else None
        futures = {pool.submit(run_one, run_name(w), w, args.agent, review_prompt, prompt): w for w in works}
        results = [(futures[f], f.result()) for f in concurrent.futures.as_completed(futures)]
    failed = report(results, expectations)
    print(f"ответы: {out}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

#!/usr/bin/env python3
"""Размер задач прошлых прогонов проекта: читается в Фазе 4 до нарезки.

    python3 calls.py <prdRoot> [--ceiling 50]

Читает `<prdRoot>/run/*/state.js` и `<prdRoot>/../Archive/*/run/*/state.js`
и печатает по каждому прогону: ярус, число задач, медиану `calls`, задачи
с передачей и, если задачи несут `estimate`, во сколько раз факт вышел выше
оценки. Последняя строка — итог по последним трём прогонам с замером и что
он значит для разреза. Только стандартная библиотека, ничего не пишет.
"""

import glob
import json
import os
import re
import statistics
import sys

CEILING = 50
RECENT = 3


def load(path):
    with open(path, encoding="utf-8") as f:
        text = f.read()
    try:
        return json.loads(text[text.index("{"): text.rindex("}") + 1])
    except ValueError:
        return None


def num(v):
    # `ticket 03 estimate=45` без `:=` кладёт строку "45"
    if isinstance(v, str) and re.fullmatch(r"\d+(\.\d+)?", v.strip()):
        v = float(v)
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) and v > 0 else None


def numbers(tickets, key):
    return [num(t.get(key)) for t in tickets if num(t.get(key))]


def run_row(path):
    state = load(path)
    if not state:
        return None
    tickets = state.get("tickets") or []
    calls = numbers(tickets, "calls")
    ratios = [num(t.get("calls")) / num(t.get("estimate")) for t in tickets if num(t.get("calls")) and num(t.get("estimate"))]
    return {
        "prd": state.get("prd") or os.path.basename(os.path.dirname(path)),
        "title": state.get("title") or "",
        "tier": state.get("tier") or "-",
        "started": state.get("startedAt") or state.get("finishedAt") or "",
        "finished": bool(state.get("finishedAt")),
        "tasks": len(tickets),
        "calls": calls,
        "handed": sum(1 for t in tickets if (t.get("handoffs") or 0) > 0),
        "ratios": ratios,
    }


def verdict(median, ceiling):
    ratio = median / ceiling
    if ratio <= 1.25:
        return "разрез в размер, режь так же"
    if ratio < 1.75:
        return "крупновато: задачи черновика на верхней границе прикидки дели надвое"
    return f"медиана в {ratio:.1f} потолка: режь мельче, каждая задача по прикидке не больше потолка"


def main(argv):
    args = [a for a in argv if not a.startswith("--")]
    ceiling = CEILING
    if "--ceiling" in argv:
        i = argv.index("--ceiling")
        ceiling = int(argv[i + 1])
        args = [a for a in args if a != argv[i + 1]]
    if len(args) != 1:
        print(__doc__.strip())
        return 2
    root = os.path.abspath(args[0])
    paths = glob.glob(os.path.join(root, "run", "*", "state.js"))
    archive = os.path.join(os.path.dirname(root), "Archive")
    paths += glob.glob(os.path.join(archive, "*", "run", "*", "state.js"))
    rows = [r for r in (run_row(p) for p in sorted(set(paths))) if r]
    if not rows:
        print(f"прошлых прогонов нет: ни одного state.js под {os.path.join(root, 'run')} и {archive}")
        return 0
    rows.sort(key=lambda r: (r["started"], r["prd"]))

    print(f"потолок {ceiling} вызовов на контекст исполнителя")
    print(f"{'прогон':<8} {'ярус':<4} {'задач':>5} {'медиана calls':>13} {'с передачей':>11}  факт/оценка")
    for r in rows:
        med = f"{statistics.median(r['calls']):.0f}" if r["calls"] else "-"
        ratio = f"x{statistics.median(r['ratios']):.1f}" if r["ratios"] else "-"
        note = "" if r["finished"] else "  (идёт)"
        print(f"{r['prd']:<8} {r['tier']:<4} {r['tasks']:>5} {med:>13} {r['handed']:>5} из {r['tasks']:<3}  {ratio:<6} {r['title']}{note}")

    measured = [r for r in rows if r["calls"] and r["finished"]][-RECENT:]
    if not measured:
        print("замера нет: ни у одного закрытого прогона не заполнено calls")
        return 0
    pooled = [c for r in measured for c in r["calls"]]
    median = statistics.median(pooled)
    names = ", ".join(r["prd"] for r in measured)
    print(f"последние {len(measured)} ({names}): медиана {median:.0f} при потолке {ceiling} -> {verdict(median, ceiling)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

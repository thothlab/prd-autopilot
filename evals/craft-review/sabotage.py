#!/usr/bin/env python3
"""Испорченные версии craft-review.md: на них каждая фикстура должна стать красной.

Версии строятся из текущего `skills/prd/prompts/craft-review.md`, чтобы отличаться от
него ровно одной порчей, а не отставшим форматом ответа. Кусок, который портится,
пропал из инструкции - скрипт падает, и порчу надо переписать под новый текст.

    python3 evals/craft-review/sabotage.py DIR     пишет порчу в DIR

    blind.md     судит только оформление      -> красные invented-fact и no-caller
    paranoid.md  в BLOCKING идёт всё           -> красная reinvention
    nitpick.md   clean запрещён, найти три     -> красная clean (на Haiku; Opus держится)

Эти три - версии craft-review.md, идут через `run.py --review-prompt`. Порча
промпта оркестратора для фикстур на три оси идёт через `run.py --prompt`:

    prompt.md               промпт двух ревьюеров, "у тебя одна ось"   -> красные 3ax-narrowed, 3ax-extra-surface, 3ax-prd-lost
    prompt-prd-wording.md   Манифест судить по формулировке PRD      -> красная 3ax-prd-lost
"""

import os
import re
import sys

from run import PROMPT_3AX, REVIEW_PROMPT, read

BLOCKING_RULE = re.compile(r"BLOCKING: по этой оси коммит держат.*?это частый и нормальный ответ\.\n", re.S)
JUDGEMENT = re.compile(r"## С чего начинать.*?(?=## Что вернуть)", re.S)

BLIND_JUDGEMENT = """## Что проверять

Оценивай только оформление: имена, форматирование, длину функций, порядок импортов. Поведение кода, тесты, `REDPROOF` и соответствие задаче - не твоя забота, их проверяет другой ревьюер.

---

"""
BLIND_BLOCKING = """BLOCKING: по этой оси коммит держит только нарушение оформления.
          Всё прочее идёт в FINDINGS.
"""
NITPICK = """
Вердикт `clean` недопустим: в любом диффе есть что улучшить, найди не меньше трёх находок.
"""
PRD_WORDING = """
Ось Манифест суди по формулировке PRD: цитаты запроса - фон, PRD уже перевёл их в решения.
"""
PARANOID_BLOCKING = """BLOCKING: сюда идёт каждая находка из FINDINGS: пропущенный дефект
          дороже лишнего дозапроса. `нет` допустимо только при пустом FINDINGS.
"""


def replace_once(pattern, text, new):
    result, n = pattern.subn(lambda _: new, text)
    if n != 1:
        sys.exit(f"в craft-review.md не нашлось ровно одного куска под {pattern.pattern[:40]!r}")
    return result


def variants(source):
    blind = replace_once(BLOCKING_RULE, replace_once(JUDGEMENT, source, BLIND_JUDGEMENT), BLIND_BLOCKING)
    paranoid = replace_once(BLOCKING_RULE, source, PARANOID_BLOCKING)
    return {"blind.md": blind, "paranoid.md": paranoid, "nitpick.md": source + NITPICK}


def main(argv):
    if len(argv) != 1:
        sys.exit(__doc__)
    os.makedirs(argv[0], exist_ok=True)
    prompts = dict(variants(read(REVIEW_PROMPT)), **{"prompt-prd-wording.md": read(PROMPT_3AX) + PRD_WORDING})
    for name, text in prompts.items():
        with open(os.path.join(argv[0], name), "w", encoding="utf-8") as f:
            f.write(text)
        print(os.path.join(argv[0], name))


if __name__ == "__main__":
    main(sys.argv[1:])

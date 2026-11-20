# Пересобрать diff.patch всех фикстур. task.md, interfaces.md и expect.json правятся руками.
cd "$(dirname "$0")"
for f in invented-fact reinvention self-test swallowed-error; do bash $f.sh; done
bash account-mask.sh clean
bash account-mask.sh no-caller

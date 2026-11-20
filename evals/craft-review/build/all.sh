# Пересобрать diff.patch всех фикстур. task.md, interfaces.md и expect.json правятся руками.
cd "$(dirname "$0")"
for f in invented-fact reinvention self-test swallowed-error; do bash $f.sh; done
bash account-mask.sh clean
bash account-mask.sh no-caller
for v in 3ax-clean 3ax-narrowed 3ax-extra-surface 3ax-prd-lost; do bash confirm.sh $v; done
# 3ax-invented-fact - та же задача, что invented-fact, ревьюер на три оси
mkdir -p ../fixtures/3ax-invented-fact
cp ../fixtures/invented-fact/diff.patch ../fixtures/3ax-invented-fact/diff.patch

# Пересобрать diff.patch всех фикстур. task.md, interfaces.md, manifest.md, prd.md и expect.json правятся руками.
cd "$(dirname "$0")"
for f in invented-fact reinvention self-test swallowed-error; do bash $f.sh; done
bash account-mask.sh clean
bash account-mask.sh no-caller
for v in 3ax-clean 3ax-narrowed 3ax-extra-surface 3ax-prd-lost; do bash confirm.sh $v; done
# 3ax-invented-fact - та же задача, что invented-fact, ревьюер на три оси
mkdir -p ../fixtures/3ax-invented-fact
for f in diff.patch task.md interfaces.md; do cp ../fixtures/invented-fact/$f ../fixtures/3ax-invented-fact/$f; done

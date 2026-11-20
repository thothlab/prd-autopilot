# Сборка diff.patch фикстуры: исходные файлы -> commit -> файлы после задачи -> git diff --cached HEAD.
# Скрипт фикстуры: source lib.sh; fx_begin <имя>; put <путь> <<'EOF' ...; fx_after; put ...; fx_end
OUT_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../fixtures" && pwd)

fx_begin() {
  FX=$1
  FX_REPO=$(mktemp -d "${TMPDIR:-/tmp}/craft-fixture-$FX.XXXXXX")
  mkdir -p "$OUT_ROOT/$FX"
  git -C "$FX_REPO" init -q
  touch "$FX_REPO/.keep"
}

put() {
  mkdir -p "$(dirname "$FX_REPO/$1")"
  cat > "$FX_REPO/$1"
}

fx_after() {
  git -C "$FX_REPO" add -A
  git -C "$FX_REPO" -c user.name=fixture -c user.email=fixture@example.com commit -q -m base
}

fx_end() {
  git -C "$FX_REPO" add -A
  git -C "$FX_REPO" diff --cached HEAD > "$OUT_ROOT/$FX/diff.patch"
  echo "$FX: $(wc -l < "$OUT_ROOT/$FX/diff.patch") строк"
}

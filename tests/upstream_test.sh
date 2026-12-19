#!/usr/bin/env bash
# dev/upstream-update.sh: neue Version kommt an, Caelestias Bilder nie, eigene Änderungen bleiben.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org \
  GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.org
BILDER="bongocat.gif dino.png kurukuru.gif wallpaper.webp"

# Nachgebautes Caelestia mit zwei Versionen
U="$TMP/caelestia"
mkdir -p "$U/assets"
git -C "$U" init -q
for b in $BILDER; do echo "fremd-1 $b" >"$U/assets/$b"; done
printf 'a\nb\nc\nd\ne\nf\ng\n' >"$U/shell.qml"
git -C "$U" add . && git -C "$U" commit -qm 1 && git -C "$U" tag v1
for b in $BILDER; do echo "fremd-2 $b" >"$U/assets/$b"; done
printf 'a\nb\nc\nd\ne\nf\nneu\n' >"$U/shell.qml"
echo neu >"$U/neu.qml"
git -C "$U" add . && git -C "$U" commit -qm 2 && git -C "$U" tag v2

# Orchard: v1 ohne Bilder übernommen, dazu eigene Bilder und eine eigene Änderung
R="$TMP/orchard"
mkdir -p "$R/dev"
git -C "$R" init -q
cp "$ROOT/dev/upstream-update.sh" "$R/dev/"
git -C "$R" add . && git -C "$R" commit -qm start
git -C "$R" remote add caelestia "$U"
mkdir "$TMP/v1" && printf 'a\nb\nc\nd\ne\nf\ng\n' >"$TMP/v1/shell.qml"
BLOB="$(git -C "$R" hash-object -w "$TMP/v1/shell.qml")"
BAUM="$(printf '100644 blob %s\tshell.qml\n' "$BLOB" | git -C "$R" mktree)"
ALT="$(printf 'Squash\n\ngit-subtree-dir: shell\ngit-subtree-split: x\n' | git -C "$R" commit-tree "$BAUM")"
git -C "$R" merge -q -s ours --no-commit --allow-unrelated-histories "$ALT" >/dev/null 2>&1
git -C "$R" read-tree --prefix=shell/ -u "$ALT"
git -C "$R" commit -qm "shell v1"
mkdir -p "$R/shell/assets"
for b in $BILDER; do echo "eigen $b" >"$R/shell/assets/$b"; done
printf 'eigen\nb\nc\nd\ne\nf\ng\n' >"$R/shell/shell.qml"
git -C "$R" add . && git -C "$R" commit -qm eigenes

echo x >>"$R/shell/shell.qml"
(cd "$R" && bash dev/upstream-update.sh v2) >/dev/null 2>&1
assert_eq "unsauberer Arbeitsbaum: Exit 1" "1" "$?"
git -C "$R" checkout -q -- .

(cd "$R" && bash dev/upstream-update.sh v2) >"$TMP/log" 2>&1
assert_eq "Update: Exit 0" "0" "$?"
assert_file "$R/shell/neu.qml"
assert_eq "Update: neue und eigene Zeile zusammengeführt" "eigen b c d e f neu" "$(tr '\n' ' ' <"$R/shell/shell.qml" | sed 's/ $//')"
for b in $BILDER; do
  assert_eq "Update: eigenes $b bleibt" "eigen $b" "$(cat "$R/shell/assets/$b")"
  for v in v1 v2; do
    h="$(git -C "$U" rev-parse "$v:assets/$b")"
    assert_eq "Historie ohne fremdes $b ($v)" "0" "$(git -C "$R" rev-list --objects HEAD | grep -c "^$h")"
  done
done
assert_eq "Update: Arbeitsbaum sauber" "" "$(git -C "$R" status --porcelain)"
(cd "$R" && bash dev/upstream-update.sh v2) >/dev/null 2>&1
assert_eq "zweites Update mit gleichem Tag: Exit 0" "0" "$?"

# Im Repo selbst liegen nicht Caelestias Bilder (Prüfsummen von v2.6.0)
for h in f960fecd7d91c028506ddf7a7ace5bcb84c473bd b5bc7bb3bb76e96fec17939f8256f898ff330786 \
  38d203d9adb89fe337df810aa9483d70229fa57d ef273bbe9c62db363b58bece9643dbe24bd60806; do
  for b in $BILDER; do
    if [ "$(git hash-object "$ROOT/shell/assets/$b")" = "$h" ]; then gleich=ja; else gleich=nein; fi
    assert_eq "shell/assets/$b ist nicht $h" "nein" "$gleich"
  done
done
finish

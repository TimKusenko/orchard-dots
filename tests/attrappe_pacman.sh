#!/usr/bin/env bash
# Falsches pacman für tests/install_test.sh und tests/altlasten_test.sh.
# $DB: installierte Pakete (eins pro Zeile), $DB.abh: davon als Abhängigkeit installiert,
# $DB.deps: „name abh1 abh2 …“, $DB.menue: Pakete mit Menüeintrag, $LOG: alle Aufrufe.
# KAPUTT=<muster> lässt einen passenden Aufruf scheitern.
echo "pacman $*" >>"$LOG"
if [ -n "${KAPUTT:-}" ] && [[ "pacman $*" == *"$KAPUTT"* ]]; then exit 1; fi
touch "$DB.abh" "$DB.deps" "$DB.menue"
drin() { grep -qx "$1" "$2"; }
abh() { sed -n "s/^$1 //p" "$DB.deps" | tr ' ' '\n' | sed '/^$/d'; }
weg_menge() { # weg_menge ziel… → was -Rns entfernen würde
  local r=("$@") neu q x noetig
  while :; do
    neu=0
    for q in "${r[@]}"; do
      for x in $(abh "$q"); do
        if ! drin "$x" "$DB" || ! drin "$x" "$DB.abh"; then continue; fi
        printf '%s\n' "${r[@]}" | grep -qx "$x" && continue
        noetig=0
        while IFS= read -r p; do
          printf '%s\n' "${r[@]}" | grep -qx "$p" && continue
          abh "$p" | grep -qx "$x" && noetig=1
        done <"$DB"
        [ "$noetig" -eq 1 ] && continue
        r+=("$x")
        neu=1
      done
    done
    [ "$neu" -eq 0 ] && break
  done
  printf '%s\n' "${r[@]}"
}
namen=()
for a in "${@:2}"; do case "$a" in -* | %n) ;; *) namen+=("$a") ;; esac; done
case "$1" in
  -Qq) if [ "${#namen[@]}" -eq 0 ]; then cat "$DB"; else drin "${namen[0]}" "$DB" || exit 1; fi ;;
  -Qqo) echo "${2##*/}" ;;
  -Qdtq) while IFS= read -r p; do
    drin "$p" "$DB.abh" || continue
    noetig=0
    while IFS= read -r q; do abh "$q" | grep -qx "$p" && noetig=1; done <"$DB"
    [ "$noetig" -eq 1 ] || echo "$p"
  done <"$DB" ;;
  -Qi) while IFS= read -r p; do printf 'Name            : %s\nDepends On      : %s\nProvides        : None\n\n' "$p" "$(abh "$p" | tr '\n' ' ')"; done <"$DB" ;;
  -Si) for p in "${namen[@]}"; do printf 'Name            : %s\nDepends On      : %s\n\n' "$p" "$(abh "$p" | tr '\n' ' ')"; done ;;
  -Ql) for p in "${namen[@]}"; do drin "$p" "$DB.menue" && echo "$p /usr/share/applications/$p.desktop"; done; exit 0 ;;
  -D) for p in "${namen[@]}"; do
    case "$2" in
      --asexplicit) grep -vx "$p" "$DB.abh" >"$DB.n" || true; mv "$DB.n" "$DB.abh" ;;
      --asdeps) drin "$p" "$DB.abh" || echo "$p" >>"$DB.abh" ;;
    esac
  done ;;
  -Rnsp) for p in "${namen[@]}"; do drin "$p" "$DB" || exit 1; done; weg_menge "${namen[@]}" ;;
  -Rns | -R)
    for p in "${namen[@]}"; do drin "$p" "$DB" || exit 1; done
    if [ "$1" = -Rns ]; then alle="$(weg_menge "${namen[@]}")"; else alle="$(printf '%s\n' "${namen[@]}")"; fi
    for p in $alle; do grep -vx "$p" "$DB" >"$DB.n" || true; mv "$DB.n" "$DB"; done ;;
  -S | -Syu) for p in "${namen[@]}"; do drin "$p" "$DB" || echo "$p" >>"$DB"; done ;;
esac
exit 0

#!/usr/bin/env bash
# Prüft den Agenten-Motor (bin/orchard-agent) mit einer Attrappe: ohne Netz, ohne echten Agenten, ohne Schlüssel.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/agent_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Agenten-Motor" "0" "$?"
printf '%s\n' "$aus"

# Dienst nur bei Bedarf: Socket-Aktivierung, kein Dauerdienst, kein Neustart-Zwang.
assert_eq "Sockel-Einheit" "1" "$(grep -c '^ListenStream=%t/orchard/agent.sock$' "$ROOT/systemd/orchard-agent.socket")"
assert_eq "Dienst ohne Neustart" "0" "$(grep -c '^Restart=always' "$ROOT/systemd/orchard-agent.service")"
assert_eq "Dienst nicht beim Anmelden" "0" "$(grep -c 'default.target' "$ROOT/systemd/orchard-agent.service")"
assert_eq "Nennung in CREDITS.md" "1" "$(grep -c 'goose' "$ROOT/CREDITS.md")"
# Keine fremde Marke in der Oberfläche.
assert_eq "keine fremde Marke in der Oberfläche" "" "$(grep -ril --include='*.qml' --include='*.js' 'goose' "$ROOT/orchard" || true)"
# Installer: nur auf Wunsch; Deinstallation räumt Sockel und Motor ab.
assert_eq "Installer fragt, --ja lädt nur mit --agent" "1" "$(grep -c 'if \[ "\$JA" -eq 0 \] && frage "Agent' "$ROOT/install.sh")"
assert_eq "Deinstallation schaltet den Sockel aus" "1" "$(grep -c 'orchard-agent.socket' "$ROOT/uninstall.sh")"
assert_eq "Deinstallation löscht den Motor" "1" "$(grep -c '.local/share/orchard/agent' "$ROOT/uninstall.sh")"
finish

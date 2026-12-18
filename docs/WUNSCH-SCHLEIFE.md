# Wunsch-Schleife

So wird aus einem Wunsch („die Leiste soll dicker sein“) eine Änderung auf dem Acer.

## Die fünf Schritte

1. **Wunsch:** der Nutzer sagt, was anders sein soll – ganz normal, in eigenen Worten.
2. **Issue:** Daraus entsteht ein GitHub-Issue (Vorlage „Wunsch“ oder „Fehler“) mit einem Bereichs-Label. Claude setzt das Bereichs-Label; du kannst es auch rechts unter „Labels“ wählen.
3. **Branch:** Für das Issue gibt es einen kleinen Branch `wunsch-<nr>-<kurz>`, z. B. `wunsch-12-leiste-dicker`.
4. **Live-Sync und Test:** `dev/sync.sh --watch` kopiert jede Änderung live auf den Laptop (den Acer). der Nutzer probiert es dort aus und sagt, ob es passt.
5. **Schließen und Merge:** Passt es, wird der Branch in `main` gemerged. Die Commits enthalten die Issue-Nummer (z. B. `#12 Leiste dicker`), die Merge-Nachricht enthält `Closes #12` und schließt das Issue automatisch. Alternativ klickst du selbst auf „Close issue“. Passt es nicht, geht es zurück zu Schritt 4.

## Regel: höchstens 3 Issues gleichzeitig in Arbeit

Es sind nie mehr als 3 Issues gleichzeitig offen in Bearbeitung. Erst ein Issue abschließen (oder zurückstellen), dann das nächste anfangen. So bleibt der Acer überschaubar und jede Änderung lässt sich einzeln testen.

Welche Issues gerade „in Arbeit“ sind, zeigt das Label `in-arbeit`: Es wird beim Start gesetzt und beim Schließen entfernt.

## Labels

| Label | Bereich |
|-------|---------|
| `leiste` | Leiste oben/unten |
| `dock` | Dock |
| `starter` | Programm-Starter |
| `wallpaper` | Hintergrundbilder |
| `farben` | Farben und Themes |
| `animation` | Animationen |
| `einstellungen` | Einstellungsfenster |
| `fehler` | Etwas ist kaputt |
| `sperrbildschirm` | Sperrbildschirm |
| `in-arbeit` | Issue ist gerade in Arbeit (höchstens 3) |

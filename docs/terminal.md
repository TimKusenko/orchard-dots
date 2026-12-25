# Terminal

Orchard richtet kitty und die Shell selbst ein, alles mit Paketen aus den offiziellen Arch-Quellen
(`zsh`, `zsh-autosuggestions`, `zsh-syntax-highlighting`, `starship`, `eza`, `bat`, `fzf`, `zoxide`, `less`).
Fehlt eines davon, läuft das Terminal trotzdem, nur ohne diese Hilfe.

## Was dazugehört
- **Prompt** (starship): Ordner, Git-Zweig mit Änderungen, Dauer langer Befehle, Fehlercode; Python-Umgebung,
  Container und SSH nur, wenn zutreffend. Stile: Pillen, Zweizeilig, Schlicht oder Eigener.
- **zsh**: Vorschläge aus dem Verlauf (→ übernimmt), Farben beim Tippen, Vervollständigung mit Menü,
  Strg+R sucht alte Befehle, Strg+T Dateien, Alt+C Ordner, `z name` springt in besuchte Ordner.
- **Abkürzungen**: `ls` (mit Symbolen), `ll`, `la`, `lt`, `..`, `bat datei`. `ls` mit Schaltern ist das echte `ls`.
- **kitty**: Reiter in Pillenform (ab zwei Reitern), geteilte Fenster, Glas, Rollbalken, Leuchtspur des Zeigers.
- **Befehlspalette** (Strg+Umschalt+P): alle Aktionen auf Deutsch zum Suchen – Reiter, Teilen, Ausgabe, Öffnen,
  Schrift – mit ihren Tasten daneben, dazu die Schnellbefehle. „Alle Aktionen von kitty“ öffnet kittys eigene Liste.
- **Schnellbefehle** (Strg+Umschalt+S): Enter setzt den Befehl in die Zeile, Alt+Enter führt ihn gleich aus.
  Eigene Liste: Einstellungen → Terminal → Schnellbefehle → Bearbeiten (`~/.config/orchard/terminal/schnellbefehle`,
  je Zeile `Name: Befehl`). Solange es die Datei nicht gibt, gelten die Vorgaben aus `orchard/terminal/schnellbefehle.tsv`.
- **Klickbare Dateien**: `ls`, `ll`, `la` und `lt` machen Namen zu Links. Ein Klick öffnet Ordner als neuen Reiter,
  Text und Code im Editor (`$VISUAL`, `$EDITOR`, sonst micro, nano, vim), Bilder gleich im Terminal, alles andere mit
  dem passenden Programm. Strg+Umschalt+O wählt eine Datei aus der Ausgabe mit der Tastatur.
- **Einfügen**: Eingefügtes läuft nie von selbst los. Bei mehreren Zeilen sagt zsh, wie viele es sind, und warnt
  bei sudo, rm, Downloads oder einer Weitergabe an eine Shell.
- **Meldung**: Läuft ein Befehl länger als die Schwelle (Vorgabe 20 s) und das Terminal ist nicht vorne, kommt eine
  Mitteilung „Befehl fertig“ oder „fehlgeschlagen (Code …)“; „Zeigen“ holt das Fenster nach vorne.
- **Schneller Start**: `orchard-terminal` öffnet alle Fenster in einem kitty-Prozess. Ein neues Fenster ist sofort
  da und kostet nur wenige MB statt eines ganzen Programms. Abschaltbar in den Einstellungen.
- **Hell oder dunkel**: wie die Oberfläche oder fest; Schemata mit nur einer Seite bleiben, wie sie sind.
- `hilfe` zeigt alle Tasten auf einer Seite.

## Sicherheit
Fernsteuern darf kitty nur die kurze Überlagerung der Befehlspalette, nie das ganze Terminal und nie ein Programm
darin. Schnellbefehle werden eingefügt, nicht getippt: Steuerzeichen bleiben Text, nichts startet ohne Enter.

## Wo was liegt
- Vorlagen: `orchard/terminal/` (zsh, bash, Prompts, Reiterleiste, Hilfe, Begrüßung, Farbschemata,
  Befehlspalette `palette.sh`/`palette.tsv`, Schnellbefehle, `bearbeite.sh`, Meldung `fertig.sh`).
- Erzeugt von der Shell: `~/.config/orchard/kitty/` (kitty.conf, tab_bar.py, open-actions.conf) und
  `~/.config/orchard/terminal/`.
- Eigenes bleibt unberührt und hat Vorrang: `~/.config/kitty/kitty.conf`, `~/.zshrc`, `~/.bashrc`.
  Die Anmelde-Shell wird nicht geändert; zsh bekommt Orchards Einrichtung nur im Orchard-Terminal.
- Verlauf von zsh: `~/.local/state/orchard/zsh-verlauf`. Ein Befehl mit Leerzeichen am Anfang wird nicht gemerkt.

## Farben
Alle Werkzeuge benutzen die 16 Farben des Schemas und drei eigene Plätze (17 Akzent, 18 Schrift darauf,
19 ruhige Fläche). Darum wechseln Prompt, `ls`, fzf und bat sofort mit, auch in offenen Fenstern.
Jede Farbe, die als Text dient, hat mindestens Kontrast 4,5 (geprüft von `tests/terminal_test.sh`).

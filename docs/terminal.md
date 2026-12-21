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
- **kitty**: Reiter in Pillenform (ab zwei Reitern), geteilte Fenster, Glas, Meldung nach langen Befehlen.
- `hilfe` zeigt alle Tasten auf einer Seite.

## Wo was liegt
- Vorlagen: `orchard/terminal/` (zsh, bash, Prompts, Reiterleiste, Hilfe, Begrüßung, Farbschemata).
- Erzeugt von der Shell: `~/.config/orchard/kitty/` und `~/.config/orchard/terminal/`.
- Eigenes bleibt unberührt und hat Vorrang: `~/.config/kitty/kitty.conf`, `~/.zshrc`, `~/.bashrc`.
  Die Anmelde-Shell wird nicht geändert; zsh bekommt Orchards Einrichtung nur im Orchard-Terminal.
- Verlauf von zsh: `~/.local/state/orchard/zsh-verlauf`. Ein Befehl mit Leerzeichen am Anfang wird nicht gemerkt.

## Farben
Alle Werkzeuge benutzen die 16 Farben des Schemas und drei eigene Plätze (17 Akzent, 18 Schrift darauf,
19 ruhige Fläche). Darum wechseln Prompt, `ls`, fzf und bat sofort mit, auch in offenen Fenstern.
Jede Farbe, die als Text dient, hat mindestens Kontrast 4,5 (geprüft von `tests/terminal_test.sh`).

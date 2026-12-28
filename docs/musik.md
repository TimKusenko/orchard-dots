# Musik

Programm `orchard-app musik` (Fenster) mit dem Dienst `bin/orchard-musik` (spielt weiter, wenn das Fenster zu ist).

## Quellen
- **Eigener Server** (Subsonic/OpenSubsonic, z. B. Navidrome): Adresse, Benutzer + Passwort oder API-Schlüssel.
  „Verbindung prüfen" sagt klar, was nicht stimmt (nicht erreichbar, Passwort falsch, Zertifikat ungültig).
  Ein selbst signiertes Zertifikat lässt sich bewusst per Fingerabdruck vertrauen. `http://` geht nur mit Warnung.
- **Dieser Computer**: der Musikordner (`xdg-user-dir MUSIC`, sonst `~/Music`), wird mit `ffprobe` gelesen.
- **Radio**: beliebige Stream-Adressen.

## Offline
Album, Künstler, Liste oder Titel „Herunterladen" – mit Fortschritt, Pause und Fortsetzen nach Abbruch.
Dateien landen unter `<Musikordner>/Orchard Offline/`. Grenze einstellbar (Seite „Offline"), mindestens 2 GB bleiben frei.
Ohne Netz zeigt die Mediathek nur Heruntergeladenes; Herzen, Sterne und „gehört" werden später nachgeholt.

## Sicherheit
- Passwörter liegen nur in `orchard-geheim`, nie in Dateien, Argumenten oder Protokollen.
- mpv bekommt nur lokale Adressen (`127.0.0.1` mit Zufallsschlüssel) über seinen IPC-Socket in `$XDG_RUNTIME_DIR/orchard-musik/` (0700).
- Weiterleitungen auf einen anderen Rechner bekommen keine Zugangsdaten. Texte vom Server werden nie als Rich Text gezeigt.

## Tasten
Leertaste Wiedergabe · Strg+←/→ Titel · Strg+↑/↓ Lautstärke · Strg+F Suche · Strg+L Läuft gerade · Esc/Alt+← zurück.
Medientasten, Leiste und Dashboard gehen über MPRIS: der Dienst meldet sich selbst als „Musik“ (nur wenn das
nicht geht, meldet sich mpv über mpv-mpris).
Pause und Stopp greifen immer – auch wenn gerade Spotify gewählt war (es gilt, was man hört). `orchard-musik stopp`
beendet Dienst und Ton; hängt der Dienst, beendet es ihn hart. mpv endet mit dem Dienst, nie läuft Musik ohne ihn.

## Spotify
Suche, Bibliothek und Steuerung über die Web API (eigene App im Entwicklerportal), Ton über spotifyd als Lautsprecher
„Orchard“. Beim Abspielen zeigt die App jeden Schritt (Lautsprecher startet, Spotify sieht ihn, Wechsel auf diesen
Computer) und bei Fehlern den Grund mit Knopf „Erneut“ bzw. „Freischalten“. Gründe kommen aus dem Protokoll von
spotifyd (`$XDG_RUNTIME_DIR/orchard-spotify/spotifyd.log`, nur im Arbeitsspeicher): Freischaltung ungültig, keine
Tonausgabe, kein Netz. Eine zu lange Antwort von Spotify gilt nicht als „kein Netz“: der Dienst sieht nach, ob es doch spielt.

## Lange Listen
Playlists mit Tausenden Titeln: Die Detailseite baut die Zeilen stückweise (120 auf einmal, mehr beim Scrollen).
Der Dienst nimmt Befehle bis 8 MB an – „Abspielen“ schickt die ganze Liste in einer Zeile.

## Dateien
`~/.config/orchard/musik.json` (Quellen), Gruppe `musik` in `einstellungen.json`,
`~/.local/share/orchard/musik/mediathek.db`, `~/.cache/orchard/musik/cover/`, `~/.local/state/orchard/musik-dienst.log` (Dienst; `musik.log` ist das Fenster).
Test: `bash tests/musikplayer_test.sh` (eigene Server-Attrappe auf 127.0.0.1).

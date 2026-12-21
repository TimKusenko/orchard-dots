<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/schriftzug-hell.svg">
    <img src="docs/logo/schriftzug-dunkel.svg" alt="Orchard" height="64">
  </picture>
</h1>

[Deutsch](README.de.md)

Orchard is a complete desktop for Arch Linux: its own shell, written from scratch with [Quickshell](https://quickshell.org) on top of [Hyprland](https://hypr.land). It is meant to look calm, react fast and run well on old laptops.

<p align="center"><img src="docs/bilder/desktop.jpg" alt="Overview at the top edge" width="49%"> <img src="docs/bilder/schnellzugriff.jpg" alt="Quick access" width="49%"></p>
<p align="center"><img src="docs/bilder/wetter.jpg" alt="Weather" width="49%"> <img src="docs/bilder/suche.jpg" alt="Search" width="49%"></p>
<p align="center"><img src="docs/bilder/einstellungen.jpg" alt="Settings with the bar builder" width="49%"> <img src="docs/bilder/sperre.jpg" alt="Lock screen" width="49%"></p>

## What you get

- **Bar** you build yourself: 30 items to drag around, four shapes, four presets, top or bottom, small info panels on hover
- **Overview**: move the mouse to the top edge, no click needed. Four tabs: Dashboard, Media, Weather and Performance
- **Screen edges**: clock, system load and notifications on the left; battery, Wi-Fi, Bluetooth and sound on the right. You choose the cards
- **Quick access** with 32 tiles to arrange, and pages for Wi-Fi, Bluetooth, sound, display, power and timer
- **Search** for apps, open windows, files, settings, emojis, sums and units, with a preview
- **Assistant** at the edge: answers questions about memory, storage or slow programs without AI. For everything else you choose a provider; nothing is sent before that
- **Dock** with magnification, pinned and running apps, at the bottom, left or right
- **Wallpaper picker** as a slanted strip with colour filters, favourites and ten transitions; the accent colour comes from the picture
- **Widgets**, all apps at a glance, notifications, a volume and brightness display and a power menu
- **Login screen and lock screen** that match, with a text login as a safety net
- **Adjustable glass**: transparency, blur, refraction, shine, colour and corner radius, with a preview and six presets. Four surface styles: Plain (the lightest), Soft, Glass and Glass Plus

Almost everything can be changed or switched off in the settings, including keyboard shortcuts. The weather comes from open-meteo.com. Without a place of your own, the city of your time zone is used; turn it off in Settings → Overview.

English and German follow your system language.

### Orchard's own apps

- **Files**: tabs, bookmarks, preview, trash, archives, drag and drop. Never overwrites without asking.
- **Terminal settings** for kitty: ten colour schemes, font, opacity, tabs
- **Assistant**, also as a window: talks to OpenAI, Ollama, MLX or any compatible server, and to Claude Code and Codex. It can look at your system and at folders you share. It asks before every change.
- **Infrastructure** *(off by default)*: your servers, NAS, services, network folders, phone and tablet in one view, with warnings
- **Business** *(off by default)*: customers, quotes, invoices as PDF, expenses, and maintenance of servers and customer sites. Made for Germany; no e-invoices (XRechnung, ZUGFeRD) yet and no tax advice.

### Optional

- [A matching boot menu](docs/startmenue.md) for GRUB, systemd-boot or Limine, with a way back (in German)
- [A security lab](docs/cyber.md) with BlackArch tools in a container, for learning and permitted tests (in German)

## Installation

You need a running Arch Linux (64-bit) and a normal user with `sudo`. Starting from scratch? See [Installing Arch from scratch](docs/arch-installation.md) (in German).

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

The installer first shows what it will do and asks. Then it

1. saves all of `~/.config` (without browser profiles and caches),
2. updates Arch with `pacman -Syu` and adds the packages in [packages/pacman.txt](packages/pacman.txt), all from the official repositories,
3. checks the new Hyprland setup before it replaces the old one,
4. removes an earlier desktop such as Caelestia completely – its packages (plus what only it needed), its settings and its look – and moves your own `~/.config/hypr` aside; apps with a menu entry, your login shell, network, sound, drivers, files, browser data and Wi-Fi networks stay. Leftovers of an earlier run are cleaned up too; `orchard-altlasten zeige` lists them, `orchard-altlasten entferne` removes them,
5. sets up the login screen and offers wallpapers and apps.

If it stops before step 4, your settings are unchanged. If it stops anywhere, it says at which step – run the same command again and it continues; later it updates. sudo asks for your password once at the start; the whole run takes about 10–30 minutes.

| Option | Effect |
|--------|--------|
| `--dry-run` | only show, change nothing |
| `--yes` | do not ask |
| `--no-wallpapers` | skip the wallpaper collection (190 MB) |
| `--no-login` | leave the login alone |
| `--apps firefox,chrome` | also install these apps |
| `--no-apps` | do not offer apps |

With the one-line command, put `install.sh` before the options: `bash -c "$(curl …)" install.sh --dry-run`.

## Updating

Orchard checks for updates by itself (Settings → System → Updates; how often is up to you). When there are some, one click on **Update now** is enough: you enter your password once and Orchard does the rest in the background, in this order

1. Arch with `pacman -Syu` (always complete, never partial),
2. Flatpak apps,
3. Orchard itself, last; the interface then reloads exactly once, and the previous version is backed up first.

The page shows the progress and, if you like, the log; at the end a notification tells you if a restart is needed. Orchard stops and tells you why if an Arch news item asks for a manual step first, another program has locked pacman, or pacman would have to remove something. It warns before updating on battery below 30%. AUR packages are built from other people's source code, so they run visibly in the terminal.

It also works without the interface: run the one-line command from above again, or `orchard-aktualisieren alles` in a terminal. Only then is the login screen updated too.

## Keys

| Key | Action |
|-----|--------|
| `Super + Space` | Search |
| `Super + D` | All apps |
| `Super + O` | Overview |
| `Super + A` | Quick access |
| `Super + W` | Wallpapers |
| `Super + I` | Settings |
| `Super + L` | Lock |
| `Super + Enter` | Terminal |
| `Super + C` / `N` / `G` | Assistant / infrastructure / business |
| `Super + E` / `Super + B` | Files / browser |
| `Super + Q` / `F` / `V` | Close / fullscreen / float |
| `Super + 1` … `9` | Workspace |
| `Print` | Screenshot of an area |
| `Ctrl + Alt + Delete` | Power menu |
| `Ctrl + Alt + T` | Terminal, works even if the shell does not |

All but the last can be changed under Settings → Keyboard shortcuts.

## Customising

The settings window writes `~/.config/orchard/einstellungen.json`. You can edit the file too; changes show at once. Your own Hyprland commands go into `~/.config/orchard/eigene.lua`. Updates never touch either file.

## If something goes wrong

- `orchard-pruefen` shows what is missing.
- `Ctrl + Alt + F3` opens a text console.
- `bash ~/.local/share/orchard-dots-backup/uninstall.sh` brings back your earlier setup and login.

## Status

New and still young. Installation, switching from another setup, login, lock screen and every panel have been tested in a virtual machine with current Arch. Wi-Fi, Bluetooth, battery, brightness, sound and sleep need real hardware and have not been checked yet. In the virtual machine the whole system uses about 750 MB of memory after login.

The assistant, infrastructure and business apps were tested with stand-ins, not with paid services or real servers. The security lab container and the boot menu have not run on real hardware yet. Keep an Arch USB stick at hand when you set up the boot menu.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and the [test checklist](docs/testing.md).

## Licence

AGPL-3.0, see [LICENSE](LICENSE). Sources and other people's work are listed in [CREDITS.md](CREDITS.md).

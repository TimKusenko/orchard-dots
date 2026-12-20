# Orchard

[Deutsch](README.de.md)

Orchard is a complete desktop for Arch Linux: its own shell, written from scratch with [Quickshell](https://quickshell.org) on top of [Hyprland](https://hypr.land). It is meant to look calm, react fast and run well on old laptops.

<p align="center"><img src="docs/bilder/desktop.jpg" alt="Desktop with quick access" width="49%"> <img src="docs/bilder/suche.jpg" alt="Search" width="49%"></p>
<p align="center"><img src="docs/bilder/einstellungen.jpg" alt="Settings" width="49%"> <img src="docs/bilder/sperre.jpg" alt="Lock screen" width="49%"></p>

## What you get

- **Top bar** with workspaces, window title, clock, tray, Wi-Fi, sound and battery
- **Dock** with magnification, pinned and running apps
- **Quick access** for Wi-Fi with password entry, Bluetooth, sound, brightness, night light, do not disturb, keep awake and music
- **Search** for apps, open windows, files, emojis and sums
- **Wallpaper picker** with ten transitions; the accent colour comes from the picture
- **Overview and widgets**: clock, weather, calendar, music, system, notes, timer, battery and your devices. The weather comes from open-meteo.com; without a place of your own, the city of your time zone is used. Turn it off in Settings → Overview
- **App overview** with all installed programs
- **Login screen and lock screen** that match, with a text login as a safety net
- **Notifications**, a volume and brightness display, a power menu and password prompts for admin rights
- **Settings window** where all of this can be changed or switched off, including keyboard shortcuts and four surface styles: Plain, Soft, Glass and Glass Plus

English and German follow your system language.

### Orchard's own apps

- **Files**: tabs, bookmarks, preview, trash, archives, drag and drop. Never overwrites without asking.
- **Terminal settings** for kitty: ten colour schemes, font, opacity, tabs
- **Assistant** *(off by default)*: talks to OpenAI, Ollama, MLX or any compatible server, and to Claude Code and Codex. It can look at your system and at folders you share. It asks before every change.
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
4. moves an existing `~/.config/hypr` aside and removes a Caelestia desktop if there is one; apps, files, browser data and Wi-Fi networks stay,
5. sets up the login screen and offers wallpapers and apps.

If it stops before step 4, your old desktop is unchanged. Run the same command again to continue, and later to update.

| Option | Effect |
|--------|--------|
| `--dry-run` | only show, change nothing |
| `--yes` | do not ask |
| `--no-wallpapers` | skip the wallpaper collection (190 MB) |
| `--no-login` | leave the login alone |
| `--apps firefox,chrome` | also install these apps |
| `--no-apps` | do not offer apps |

With the one-line command, put `install.sh` before the options: `bash -c "$(curl …)" install.sh --dry-run`.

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

New and still young. Installation, switching from another setup, login, lock screen and every panel have been tested in a virtual machine with current Arch. Wi-Fi, Bluetooth, battery, brightness, sound and sleep need real hardware and have not been checked yet. In the virtual machine the whole system uses about 600 MB of memory after login.

The assistant, infrastructure and business apps were tested with stand-ins, not with paid services or real servers. The security lab container and the boot menu have not run on real hardware yet. Keep an Arch USB stick at hand when you set up the boot menu.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and the [test checklist](docs/testing.md).

## Licence

AGPL-3.0, see [LICENSE](LICENSE). Sources and other people's work are listed in [CREDITS.md](CREDITS.md).

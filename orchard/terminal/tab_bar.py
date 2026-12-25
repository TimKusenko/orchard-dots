# Reiterleiste in Pillenform für kitty. Orchard legt sie neben die kitty.conf.
# Titel ist der Ordner oder das laufende Programm; ein selbst vergebener Name gewinnt.
import os

from kitty.boss import get_boss
from kitty.fast_data_types import truncate_point_for_length, wcswidth
from kitty.tab_bar import TabAccessor, as_rgb

# Shells und der Prompt (läuft kurz bei jedem Prompt): dann zählt der Ordner.
SHELLS = {"zsh", "bash", "fish", "sh", "dash", "nu", "starship"}


def titel(tab):
    echt = get_boss().tab_for_id(tab.tab_id)
    if echt is not None and echt.name:
        t = echt.name
    else:
        zugriff = TabAccessor(tab.tab_id)
        t = zugriff.active_exe
        if not t or t in SHELLS:
            ort = zugriff.active_wd
            t = "~" if ort == os.path.expanduser("~") else os.path.basename(ort) or ort or tab.title
    return "".join(z for z in t if z.isprintable())


def draw_tab(draw_data, screen, tab, before, max_tab_length, index, is_last, extra_data):
    flaeche = as_rgb(draw_data.tab_bg(tab))
    schrift = as_rgb(draw_data.tab_fg(tab))
    zusatz = f" {tab.num_window_groups}" if tab.num_window_groups > 1 else ""
    if tab.needs_attention or (tab.has_activity_since_last_focus and not tab.is_active):
        zusatz += " •"
    # Enden, Luft und Abstand brauchen sechs Zellen.
    platz = max(4, 24 - wcswidth(zusatz))
    text = titel(tab)
    if wcswidth(text) > platz:
        text = text[: truncate_point_for_length(text, platz - 1)] + "…"

    zeiger = screen.cursor
    zeiger.bold = zeiger.italic = False
    zeiger.bg, zeiger.fg = 0, flaeche
    screen.draw("\ue0b6")
    zeiger.bg, zeiger.fg = flaeche, schrift
    zeiger.bold = tab.is_active
    screen.draw(f" {text}{zusatz} ")
    zeiger.bold = False
    zeiger.bg, zeiger.fg = 0, flaeche
    screen.draw("\ue0b4")
    zeiger.fg = 0
    ende = zeiger.x
    if not is_last:
        screen.draw(" ")
    return ende

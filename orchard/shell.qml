//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QSG_RENDER_LOOP=threaded
import QtQuick
import Quickshell
import qs.dienste
import qs.module.hintergrund

ShellRoot {
    settings.watchFiles: true

    Variants {
        model: Quickshell.screens
        Hintergrund {}
    }
}

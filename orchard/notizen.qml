//@ pragma UseQApplication
//@ pragma AppId orchard-notizen
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.notizen

// Notizen: Markdown-Dateien in einem Ordner. Argument: eine Notiz, die gleich offen ist.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Notizen", "Notes")
        werkzeugleiste: false // Notizen hat links seine Liste und rechts den Kopf der Notiz
        // Vor dem Beenden (AppFenster schließt mit Qt.quit) Ausstehendes noch speichern.
        onVisibleChanged: if (!visible)
            notizen.sofort()
        onGerufen: arg => {
            if (arg !== "") {
                notizen.argument = arg;
                notizen.lies();
            }
        }
        Notizen {
            id: notizen
            anchors.fill: parent
            argument: fenster.argument
        }
    }
}

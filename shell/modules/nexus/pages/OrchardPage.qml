// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Einstellungsseite für alles, was Orchard ergänzt. Speichert in orchard.json.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var transitionNames: ({
            caelestia: "Caelestia",
            random: OrchardConfig.t("Zufällig", "Random"),
            fade: OrchardConfig.t("Überblenden", "Fade"),
            split: OrchardConfig.t("Aufziehen", "Split"),
            circle: OrchardConfig.t("Kreis", "Circle"),
            wipe: OrchardConfig.t("Wischen", "Wipe"),
            paint: OrchardConfig.t("Farbe", "Paint"),
            wave: OrchardConfig.t("Welle", "Wave"),
            blinds: OrchardConfig.t("Jalousie", "Blinds"),
            clock: OrchardConfig.t("Uhr", "Clock"),
            hexagon: OrchardConfig.t("Sechsecke", "Hexagons"),
            ink: OrchardConfig.t("Tinte", "Ink")
        })

    title: "Orchard"

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Variants {
            id: transitionItems

            model: Object.keys(root.transitionNames)

            MenuItem {
                required property string modelData

                text: root.transitionNames[modelData]
                value: modelData
            }
        }

        SectionHeader {
            first: true
            text: OrchardConfig.t("Menüleiste oben", "Menu bar")
        }

        ToggleRow {
            first: true
            text: OrchardConfig.t("Menüleiste anzeigen", "Show menu bar")
            checked: OrchardConfig.topBar.enabled
            onToggled: OrchardConfig.set("topBar", "enabled", checked)
        }

        StepperRow {
            label: OrchardConfig.t("Höhe", "Height")
            value: OrchardConfig.topBar.height
            from: 24
            to: 60
            stepSize: 2
            onMoved: v => OrchardConfig.set("topBar", "height", v)
        }

        ToggleRow {
            text: OrchardConfig.t("Arbeitsflächen", "Workspaces")
            checked: OrchardConfig.topBar.showWorkspaces
            onToggled: OrchardConfig.set("topBar", "showWorkspaces", checked)
        }

        ToggleRow {
            text: OrchardConfig.t("Fenstertitel", "Window title")
            checked: OrchardConfig.topBar.showTitle
            onToggled: OrchardConfig.set("topBar", "showTitle", checked)
        }

        ToggleRow {
            text: OrchardConfig.t("Symbole laufender Programme", "Tray icons")
            checked: OrchardConfig.topBar.showTray
            onToggled: OrchardConfig.set("topBar", "showTray", checked)
        }

        ToggleRow {
            text: OrchardConfig.t("Sekunden in der Uhr", "Seconds in the clock")
            checked: OrchardConfig.topBar.showSeconds
            onToggled: OrchardConfig.set("topBar", "showSeconds", checked)
        }

        ToggleRow {
            last: true
            text: OrchardConfig.t("Caelestias Leiste links", "Caelestia's bar on the left")
            subtext: OrchardConfig.t("Aus: erscheint, wenn die Maus am linken Rand ist", "Off: appears when the pointer is at the left edge")
            checked: GlobalConfig.bar.persistent
            onToggled: GlobalConfig.bar.persistent = checked
        }

        SectionHeader {
            text: "Dock"
        }

        ToggleRow {
            first: true
            text: OrchardConfig.t("Dock anzeigen", "Show dock")
            checked: OrchardConfig.dock.enabled
            onToggled: OrchardConfig.set("dock", "enabled", checked)
        }

        StepperRow {
            label: OrchardConfig.t("Symbolgröße", "Icon size")
            value: OrchardConfig.dock.iconSize
            from: 24
            to: 96
            stepSize: 4
            onMoved: v => OrchardConfig.set("dock", "iconSize", v)
        }

        ToggleRow {
            text: OrchardConfig.t("Vergrößern unter der Maus", "Magnify under the pointer")
            checked: OrchardConfig.dock.magnification
            onToggled: OrchardConfig.set("dock", "magnification", checked)
        }

        ToggleRow {
            text: OrchardConfig.t("Automatisch ausblenden", "Hide automatically")
            checked: OrchardConfig.dock.autoHide
            onToggled: OrchardConfig.set("dock", "autoHide", checked)
        }

        ToggleRow {
            last: true
            text: OrchardConfig.t("Laufende Programme zeigen", "Show running apps")
            subtext: OrchardConfig.t("Anheften: Rechtsklick auf ein Symbol im Dock", "To pin: right-click an icon in the dock")
            checked: OrchardConfig.dock.showRunning
            onToggled: OrchardConfig.set("dock", "showRunning", checked)
        }

        SectionHeader {
            text: OrchardConfig.t("Hintergrundbild", "Wallpaper")
        }

        NavRow {
            first: true
            icon: "view_carousel"
            text: OrchardConfig.t("Bilder-Karussell öffnen", "Open wallpaper carousel")
            onClicked: OrchardConfig.carouselOpen = true
        }

        SelectRow {
            label: OrchardConfig.t("Übergang beim Bildwechsel", "Wallpaper transition")
            subtext: OrchardConfig.t("Effekte aus Serpantinum", "Effects from Serpantinum")
            menuItems: transitionItems.instances
            active: transitionItems.instances.find(i => i.value === OrchardConfig.wallpaper.transition) ?? null
            onSelected: item => OrchardConfig.set("wallpaper", "transition", item.value)
        }

        StepperRow {
            last: true
            label: OrchardConfig.t("Dauer in Millisekunden", "Duration in milliseconds")
            value: OrchardConfig.wallpaper.duration
            from: 200
            to: 4000
            stepSize: 100
            onMoved: v => OrchardConfig.set("wallpaper", "duration", v)
        }

        SectionHeader {
            text: OrchardConfig.t("Schreibtisch", "Desktop")
        }

        ToggleRow {
            first: true
            text: OrchardConfig.t("Symbole auf dem Schreibtisch", "Desktop icons")
            checked: OrchardConfig.desktopIcons.enabled
            onToggled: OrchardConfig.set("desktopIcons", "enabled", checked)
        }

        StepperRow {
            label: OrchardConfig.t("Symbolgröße", "Icon size")
            value: OrchardConfig.desktopIcons.iconSize
            from: 32
            to: 128
            stepSize: 8
            onMoved: v => OrchardConfig.set("desktopIcons", "iconSize", v)
        }

        ToggleRow {
            last: true
            text: OrchardConfig.t("Versteckte Dateien", "Hidden files")
            checked: OrchardConfig.desktopIcons.showHidden
            onToggled: OrchardConfig.set("desktopIcons", "showHidden", checked)
        }

        SectionHeader {
            text: "Serpantinum"
        }

        NavRow {
            first: true
            last: true
            icon: "swap_horiz"
            text: OrchardConfig.t("Zu Serpantinum wechseln", "Switch to Serpantinum")
            subtext: OrchardConfig.t("Öffnet ein Terminal. Beim ersten Mal wird es dort eingerichtet.", "Opens a terminal. The first time it is set up there.")
            onClicked: Quickshell.execDetached([...GlobalConfig.general.apps.terminal, `${Paths.home}/.local/bin/orchard-shell`, "serpantinum"])
        }
    }
}

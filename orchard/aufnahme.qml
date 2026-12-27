//@ pragma UseQApplication
//@ pragma AppId orchard-aufnahme
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.apps.aufnahme

// Bildschirmaufnahme. Drei Arten, je nach ORCHARD_ARGUMENT:
//   leer oder ein Pfad  – das Fenster (Übersicht, Foto bearbeiten, Video kürzen)
//   leiste:<seit>:<ton> – kleine Leiste oben, solange ein Video läuft (startet orchard-aufnahme)
//   nachher:<pfad>      – Vorschaubild unten rechts nach einer Aufnahme, ein paar Sekunden lang
ShellRoot {
    id: wurzel

    readonly property string argument: Quickshell.env("ORCHARD_ARGUMENT") || ""
    readonly property string modus: argument.startsWith("leiste:") ? "leiste" : argument.startsWith("nachher:") ? "nachher" : "fenster"

    LazyLoader {
        active: wurzel.modus === "fenster"
        AppFenster {
            id: fenster
            titel: Sprache.t("Bildschirmaufnahme", "Screen Capture")
            seitenTitel: inhalt.pfad === "" ? titel : inhalt.name
            implicitWidth: 1020
            implicitHeight: 680
            einstellungsSeite: "aufnahme"
            aktionen: [
                Knopf {
                    visible: inhalt.pfad !== ""
                    flach: true
                    symbol: "arrow_back"
                    text: Sprache.t("Verlauf", "History")
                    onGedrueckt: inhalt.oeffne("")
                },
                Knopf {
                    visible: inhalt.pfad !== "" && !inhalt.istVideo
                    flach: true
                    symbol: "content_copy"
                    text: Sprache.t("Kopieren", "Copy")
                    onGedrueckt: inhalt.kopieren()
                },
                Knopf {
                    visible: inhalt.pfad !== ""
                    flach: true
                    symbol: "ios_share"
                    Accessible.name: Sprache.t("Teilen", "Share")
                    onGedrueckt: {
                        const p = mapToItem(inhalt, 0, height + 6);
                        inhalt.teilenMenue(inhalt.pfad, p.x - 200, p.y);
                    }
                },
                Knopf {
                    visible: inhalt.bearbeitet
                    aktiv: true
                    symbol: "save"
                    text: Sprache.t("Sichern", "Save")
                    onGedrueckt: inhalt.sichern()
                },
                Knopf {
                    visible: inhalt.pfad === ""
                    aktiv: true
                    symbol: inhalt.art === "video" ? "radio_button_checked" : "photo_camera"
                    text: Sprache.t("Aufnehmen", "Capture")
                    onGedrueckt: inhalt.aufnehmen()
                }
            ]
            menues: [
                { id: "ablage", punkte: [
                        { id: "foto", de: "Bildschirmfoto: Bereich", en: "Screenshot: Area", taste: "Druck" },
                        { id: "fotoganz", de: "Bildschirmfoto: Ganzer Bildschirm", en: "Screenshot: Entire Screen", taste: "Umschalt+Druck" },
                        { id: "video", de: "Video aufnehmen", en: "Record Video" },
                        { strich: true },
                        { id: "sichern", de: "Sichern", en: "Save", taste: "Strg+S", aus: !inhalt.bearbeitet },
                        { id: "ordner", de: "Ordner in Dateien zeigen", en: "Show Folder in Files" }] },
                { id: "darstellung", punkte: [
                        { id: "verlauf", de: "Verlauf", en: "History", aus: inhalt.pfad === "" },
                        { id: "neuladen", de: "Neu laden", en: "Reload", taste: "Strg+R" }] }
            ]
            onMenuePunkt: id => {
                if (id === "foto" || id === "fotoganz" || id === "video") {
                    Einstellungen.setze("aufnahme.art", id === "video" ? "video" : "foto");
                    Einstellungen.setze("aufnahme.wo", id === "fotoganz" ? "ganz" : id === "foto" ? "bereich" : inhalt.wo);
                    inhalt.aufnehmen();
                } else if (id === "sichern")
                    inhalt.sichern();
                else if (id === "ordner")
                    Quickshell.execDetached(["sh", "-c", "exec orchard-app dateien \"$(orchard-ordner PICTURES 2>/dev/null || echo \"$HOME/Pictures\")/Screenshots\""]);
                else if (id === "verlauf")
                    inhalt.oeffne("");
                else if (id === "neuladen")
                    inhalt.ladeVerlauf();
                else if (id === "bearbeiten.undo")
                    inhalt.bildItem?.zurueck();
                else if (id === "bearbeiten.copy")
                    inhalt.kopieren();
                else if (id === "bearbeiten.delete")
                    inhalt.bildItem?.entferne(inhalt.bildItem.gewaehlt);
            }
            onGerufen: arg => inhalt.oeffne(arg)
            Aufnahme {
                id: inhalt
                anchors.fill: parent
                focus: true
                pfad: fenster.argument
                onSchliessen: fenster.visible = false
            }
        }
    }

    // Leiste während einer Videoaufnahme
    LazyLoader {
        active: wurzel.modus === "leiste"
        PanelWindow {
            id: leiste
            readonly property var teile: wurzel.argument.split(":")
            readonly property real seit: Number(teile[1]) || Date.now() / 1000
            readonly property string ton: teile[2] || "aus"
            property real jetzt: Date.now() / 1000
            anchors.top: true
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            implicitWidth: pille.width + 24
            implicitHeight: 64
            margins.top: 50 // unter der Leiste, damit die Uhr frei bleibt
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-aufnahme"
            Timer {
                running: true
                repeat: true
                interval: 500
                onTriggered: leiste.jetzt = Date.now() / 1000
            }
            Rectangle {
                id: pille
                anchors.centerIn: parent
                width: reihe.implicitWidth + 22
                height: 42
                radius: 21
                color: Qt.rgba(0.08, 0.08, 0.09, 0.92)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.1)
                Row {
                    id: reihe
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        height: 12
                        radius: 6
                        color: "#ff453a"
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation {
                                to: 0.35
                                duration: 700
                            }
                            NumberAnimation {
                                to: 1
                                duration: 700
                            }
                        }
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        color: "#ffffff"
                        font.features: { "tnum": 1 }
                        text: {
                            const s = Math.max(0, Math.floor(leiste.jetzt - leiste.seit));
                            const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
                            return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(s % 60).padStart(2, "0");
                        }
                    }
                    Symbol {
                        visible: leiste.ton !== "aus"
                        anchors.verticalCenter: parent.verticalCenter
                        name: leiste.ton === "mikro" ? "mic" : "volume_up"
                        groesse: 16
                        color: Qt.rgba(1, 1, 1, 0.7)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: stoppText.implicitWidth + 40
                        height: 30
                        radius: 15
                        color: stoppMaus.containsMouse ? "#ff5f55" : "#ff453a"
                        Accessible.role: Accessible.Button
                        Accessible.name: Sprache.t("Aufnahme stoppen", "Stop recording")
                        Rectangle {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10
                            height: 10
                            radius: 2
                            color: "#ffffff"
                        }
                        Schrift {
                            id: stoppText
                            x: 30
                            anchors.verticalCenter: parent.verticalCenter
                            color: "#ffffff"
                            font.weight: Font.DemiBold
                            text: Sprache.t("Stopp", "Stop")
                        }
                        MouseArea {
                            id: stoppMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                parent.opacity = 0.5;
                                Quickshell.execDetached(["orchard-aufnahme", "stopp"]);
                            }
                        }
                    }
                }
            }
        }
    }

    // Vorschaubild nach der Aufnahme
    LazyLoader {
        active: wurzel.modus === "nachher"
        PanelWindow {
            id: nachher
            readonly property string pfad: wurzel.argument.slice(8)
            readonly property bool video: /\.(mp4|mkv|webm)$/i.test(pfad)
            property real auf: 0
            anchors.right: true
            anchors.bottom: true
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            implicitWidth: 260
            implicitHeight: karte.height + 36
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-aufnahme"
            Component.onCompleted: auf = 1
            Behavior on auf {
                NumberAnimation {
                    duration: Bewegung.oeffnen * 0.6
                    easing.type: Easing.OutCubic
                }
            }
            function weg() {
                auf = 0;
                ende.start();
            }
            Timer {
                id: ende
                interval: Bewegung.schliessen + 50
                onTriggered: Qt.quit()
            }
            Timer {
                running: !kartenMaus.containsMouse && nachher.auf === 1
                interval: 5500
                onTriggered: nachher.weg()
            }
            Rectangle {
                id: karte
                x: 18 + (1 - nachher.auf) * 60
                y: 18
                opacity: nachher.auf
                width: 220
                height: bild.status === Image.Ready ? Math.min(220, Math.max(80, 220 * bild.implicitHeight / Math.max(1, bild.implicitWidth))) : 124
                radius: 12
                color: "#1b1c1f"
                border.width: 2
                border.color: Qt.rgba(1, 1, 1, 0.85)
                clip: true
                Image {
                    id: bild
                    anchors.fill: parent
                    anchors.margins: 2
                    source: nachher.video ? "" : "file://" + nachher.pfad
                    sourceSize.width: 440
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Column {
                    visible: nachher.video
                    anchors.centerIn: parent
                    spacing: 6
                    Symbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "movie"
                        groesse: 34
                        color: "#ffffff"
                    }
                    Schrift {
                        width: 190
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        color: "#ffffff"
                        groesse: Optik.klein
                        text: nachher.pfad.replace(/^.*\//, "")
                    }
                }
                MouseArea {
                    id: kartenMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => {
                        if (m.button === Qt.LeftButton)
                            Quickshell.execDetached(["orchard-app", "aufnahme", nachher.pfad]);
                        nachher.weg();
                    }
                }
                Rectangle {
                    visible: kartenMaus.containsMouse
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 6
                    width: 24
                    height: 24
                    radius: 12
                    color: Qt.rgba(0, 0, 0, 0.6)
                    Symbol {
                        anchors.centerIn: parent
                        name: "close"
                        groesse: 15
                        color: "#ffffff"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: nachher.weg()
                    }
                }
            }
        }
    }
}

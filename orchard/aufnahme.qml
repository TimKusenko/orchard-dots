//@ pragma UseQApplication
//@ pragma AppId orchard-aufnahme
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.apps.aufnahme

// Bildschirmaufnahme. Vier Arten, je nach ORCHARD_ARGUMENT:
//   leer oder ein Pfad  – das Fenster (Übersicht, Foto bearbeiten, Video kürzen)
//   leiste:<seit>:<ton> – kleine Leiste oben, solange ein Video läuft (startet orchard-aufnahme)
//   zaehler:<n>         – Countdown in der Mitte vor einer verzögerten Aufnahme; ein Klick bricht ab
//   nachher:<pfad>      – Vorschaubild unten rechts nach einer Aufnahme, mit Kopieren, Bearbeiten, Löschen
ShellRoot {
    id: wurzel

    readonly property string argument: Quickshell.env("ORCHARD_ARGUMENT") || ""
    readonly property string modus: argument.startsWith("leiste:") ? "leiste" : argument.startsWith("nachher:") ? "nachher" : argument.startsWith("zaehler:") ? "zaehler" : "fenster"
    readonly property string lauf: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"

    LazyLoader {
        active: wurzel.modus === "fenster"
        AppFenster {
            id: fenster
            titel: Sprache.t("Bildschirmaufnahme", "Screen Capture")
            seitenTitel: inhalt.pfad === "" ? titel : inhalt.name
            implicitWidth: 1020
            implicitHeight: 680
            einstellungsSeite: "aufnahme"
            // Schließen mit ungesicherten Markierungen fragt erst (AppFenster).
            ungesichert: inhalt.bearbeitet
            ungesichertName: inhalt.name
            onSichernGewuenscht: inhalt.sichern()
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
                    flach: true
                    symbol: "folder_open"
                    Accessible.name: Sprache.t("Ordner zeigen", "Show folder")
                    onGedrueckt: fenster.zeigeOrdner()
                }
            ]
            menues: [
                { id: "ablage", punkte: [
                        { id: "neu", de: "Neue Aufnahme", en: "New Capture", taste: "Strg+N" },
                        { strich: true },
                        { id: "foto", de: "Bildschirmfoto: Bereich", en: "Screenshot: Area", taste: "Druck" },
                        { id: "fotoganz", de: "Bildschirmfoto: Ganzer Bildschirm", en: "Screenshot: Entire Screen", taste: "Umschalt+Druck" },
                        { id: "fotoletzter", de: "Bildschirmfoto: Wie zuletzt", en: "Screenshot: Same as Last" },
                        { id: "video", de: "Video aufnehmen", en: "Record Video" },
                        { strich: true },
                        { id: "sichern", de: "Sichern", en: "Save", taste: "Strg+S", aus: !inhalt.bearbeitet },
                        { id: "ordner", de: "Ordner in Dateien zeigen", en: "Show Folder in Files" }] },
                { id: "darstellung", punkte: [
                        { id: "verlauf", de: "Verlauf", en: "History", aus: inhalt.pfad === "" },
                        { id: "neuladen", de: "Neu laden", en: "Reload", taste: "Strg+R" }] }
            ]
            // Der eingestellte Ordner (Fotos oder Videos, je nach Art), sonst der Standard.
            function zeigeOrdner() {
                const eigen = String(Einstellungen.wert(inhalt.art === "video" ? "aufnahme.videoOrdner" : "aufnahme.ordner", "")).trim();
                if (eigen !== "")
                    Quickshell.execDetached(["orchard-app", "dateien", eigen.replace(/^~(?=\/|$)/, Quickshell.env("HOME") || "~")]);
                else if (inhalt.art === "video")
                    Quickshell.execDetached(["sh", "-c", "exec orchard-app dateien \"$(orchard-ordner VIDEOS 2>/dev/null || echo \"$HOME/Videos\")/$1\"", "sh", Sprache.t("Bildschirmaufnahmen", "Screen recordings")]);
                else
                    Quickshell.execDetached(["sh", "-c", "exec orchard-app dateien \"$(orchard-ordner PICTURES 2>/dev/null || echo \"$HOME/Pictures\")/Screenshots\""]);
            }
            onMenuePunkt: id => {
                if (id === "neu")
                    inhalt.aufnehmen();
                else if (id === "foto" || id === "fotoganz" || id === "fotoletzter" || id === "video") {
                    Einstellungen.setze("aufnahme.art", id === "video" ? "video" : "foto");
                    Einstellungen.setze("aufnahme.wo", id === "fotoganz" ? "ganz" : id === "foto" ? "bereich" : id === "fotoletzter" ? "letzter" : inhalt.wo);
                    inhalt.aufnehmen();
                } else if (id === "sichern")
                    inhalt.sichern();
                else if (id === "ordner")
                    fenster.zeigeOrdner();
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
                        width: 30
                        height: 30
                        radius: 15
                        color: verwerfMaus.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.08)
                        Accessible.role: Accessible.Button
                        Accessible.name: Sprache.t("Aufnahme verwerfen", "Discard recording")
                        Symbol {
                            anchors.centerIn: parent
                            name: "delete"
                            groesse: 17
                            color: "#ffffff"
                        }
                        MouseArea {
                            id: verwerfMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                parent.opacity = 0.5;
                                Quickshell.execDetached(["orchard-aufnahme", "verwerfen"]);
                            }
                        }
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

    // Countdown vor einer verzögerten Aufnahme: große Zahl in der Mitte, ein Klick (oder Esc) bricht ab.
    // Das Ende meldet sich über das Beenden des Prozesses; ein Abbruch legt zusätzlich eine Marke an.
    LazyLoader {
        active: wurzel.modus === "zaehler"
        PanelWindow {
            id: zaehler
            property int rest: Math.max(1, Math.min(60, parseInt(wurzel.argument.slice(8)) || 3))
            implicitWidth: 220
            implicitHeight: 220
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-aufnahme"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            function abbrechen() {
                Quickshell.execDetached(["touch", wurzel.lauf + "/orchard-aufnahme-abbruch"]);
                ende.start();
            }
            Timer {
                id: ende
                interval: 300 // die Marke liegt, bevor der Prozess endet (orchard-aufnahme wartet notfalls noch kurz)
                onTriggered: Qt.quit()
            }
            Timer {
                running: true
                repeat: true
                interval: 1000
                onTriggered: {
                    if (zaehler.rest <= 1) {
                        running = false;
                        Qt.quit();
                    } else {
                        zaehler.rest -= 1;
                        Klang.spiele("klick");
                    }
                }
            }
            Rectangle {
                id: scheibe
                anchors.centerIn: parent
                width: 168
                height: 168
                radius: 84
                color: Qt.rgba(0.08, 0.08, 0.09, 0.86)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)
                focus: true
                Keys.onEscapePressed: zaehler.abbrechen()
                Schrift {
                    id: zahl
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -10
                    color: "#ffffff"
                    groesse: 72
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                    text: zaehler.rest
                    onTextChanged: puls.restart()
                    NumberAnimation on scale {
                        id: puls
                        from: 1.18
                        to: 1
                        duration: Bewegung.an ? 260 : 0
                        easing.type: Easing.OutCubic
                    }
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 26
                    color: Qt.rgba(1, 1, 1, 0.7)
                    groesse: Optik.klein
                    text: Sprache.t("Klick bricht ab", "Click to cancel")
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: zaehler.abbrechen()
                }
            }
        }
    }

    // Vorschaubild nach der Aufnahme, darunter die wichtigsten Handgriffe
    LazyLoader {
        active: wurzel.modus === "nachher"
        PanelWindow {
            id: nachher
            readonly property string pfad: wurzel.argument.slice(8)
            readonly property bool video: /\.(mp4|mkv|webm)$/i.test(pfad)
            // Nur in der Zwischenablage (Laufzeitordner): „Behalten“ legt es in den Fotoordner.
            readonly property bool aufZeit: pfad.startsWith(wurzel.lauf + "/orchard-aufnahme-ablage/")
            readonly property int dauer: Math.max(2, Math.min(30, parseInt(Quickshell.env("ORCHARD_VORSCHAU_DAUER") || "6") || 6)) * 1000
            readonly property bool beruehrt: kartenMaus.containsMouse || knoepfeHover.hovered
            property real auf: 0
            anchors.right: true
            anchors.bottom: true
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 0
            implicitWidth: 268
            implicitHeight: karte.height + knoepfe.height + 48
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
                ende2.start();
            }
            function tu(befehl) {
                Quickshell.execDetached(befehl);
                weg();
            }
            Timer {
                id: ende2
                interval: Bewegung.schliessen + 50
                onTriggered: Qt.quit()
            }
            Timer {
                running: !nachher.beruehrt && nachher.auf === 1
                interval: nachher.dauer
                onTriggered: nachher.weg()
            }
            Item {
                x: 18 + (1 - nachher.auf) * 60
                y: 18
                width: 232
                height: karte.height + knoepfe.height + 10
                opacity: nachher.auf
                Rectangle {
                    id: karte
                    width: parent.width
                    height: bild.status === Image.Ready ? Math.min(220, Math.max(80, width * bild.implicitHeight / Math.max(1, bild.implicitWidth))) : 124
                    radius: 12
                    color: "#1b1c1f"
                    border.width: 2
                    border.color: Qt.rgba(1, 1, 1, 0.85)
                    clip: true
                    Image {
                        id: bild
                        anchors.fill: parent
                        anchors.margins: 2
                        // Videos: das Vorschaubild, das orchard-aufnahme gerade erstellt hat
                        source: nachher.video ? (Quickshell.env("ORCHARD_VORSCHAU_BILD") ? "file://" + Quickshell.env("ORCHARD_VORSCHAU_BILD") : "") : "file://" + nachher.pfad
                        sourceSize.width: 464
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Column {
                        visible: nachher.video && bild.status !== Image.Ready
                        anchors.centerIn: parent
                        spacing: 6
                        Symbol {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "movie"
                            groesse: 34
                            color: "#ffffff"
                        }
                        Schrift {
                            width: 200
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                            color: "#ffffff"
                            groesse: Optik.klein
                            text: nachher.pfad.replace(/^.*\//, "")
                        }
                    }
                    Rectangle {
                        visible: nachher.video && bild.status === Image.Ready
                        anchors.centerIn: parent
                        width: 44
                        height: 44
                        radius: 22
                        color: Qt.rgba(0, 0, 0, 0.55)
                        Symbol {
                            anchors.centerIn: parent
                            name: "play_arrow"
                            voll: true
                            groesse: 26
                            color: "#ffffff"
                        }
                    }
                    Rectangle {
                        visible: nachher.aufZeit
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 6
                        width: zeitText.implicitWidth + 16
                        height: 22
                        radius: 11
                        color: Qt.rgba(0, 0, 0, 0.66)
                        Schrift {
                            id: zeitText
                            anchors.centerIn: parent
                            color: "#ffffff"
                            groesse: Optik.klein
                            text: Sprache.t("Nur in der Zwischenablage", "Clipboard only")
                        }
                    }
                    MouseArea {
                        id: kartenMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => m.button === Qt.LeftButton ? nachher.tu(["orchard-app", "aufnahme", nachher.pfad]) : nachher.weg()
                    }
                }
                // Handgriffe: Kopieren, Bearbeiten/Kürzen, Behalten (nur Zwischenablage), Ordner, Löschen, Schließen
                Rectangle {
                    id: knoepfe
                    anchors.top: karte.bottom
                    anchors.topMargin: 8
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: knoepfeReihe.implicitWidth + 10
                    height: 40
                    radius: 20
                    color: Qt.rgba(0.08, 0.08, 0.09, 0.92)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.1)
                    HoverHandler {
                        id: knoepfeHover
                    }
                    Row {
                        id: knoepfeReihe
                        anchors.centerIn: parent
                        spacing: 2
                        Repeater {
                            model: [
                                ["content_copy", Sprache.t("Kopieren", "Copy"), !nachher.video, "kopieren"],
                                [nachher.video ? "content_cut" : "edit", nachher.video ? Sprache.t("Kürzen", "Trim") : Sprache.t("Markieren", "Mark up"), true, "bearbeiten"],
                                ["download", Sprache.t("Behalten", "Keep"), nachher.aufZeit, "behalten"],
                                ["folder_open", Sprache.t("In Dateien zeigen", "Show in Files"), !nachher.aufZeit, "ordner"],
                                ["delete", Sprache.t("Löschen", "Delete"), true, "loeschen"],
                                ["close", Sprache.t("Schließen", "Close"), true, "zu"]
                            ].filter(k => k[2])
                            Rectangle {
                                id: knopf
                                required property var modelData
                                width: 32
                                height: 32
                                radius: 16
                                color: knopfMaus.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData[1]
                                Symbol {
                                    anchors.centerIn: parent
                                    name: knopf.modelData[0]
                                    groesse: 17
                                    color: knopf.modelData[3] === "loeschen" && knopfMaus.containsMouse ? "#ff6b61" : "#ffffff"
                                }
                                MouseArea {
                                    id: knopfMaus
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        const p = nachher.pfad, w = knopf.modelData[3];
                                        if (w === "kopieren")
                                            nachher.tu(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", p]);
                                        else if (w === "bearbeiten")
                                            nachher.tu(["orchard-app", "aufnahme", p]);
                                        else if (w === "behalten")
                                            nachher.tu(["orchard-aufnahme", "behalten", p]);
                                        else if (w === "ordner")
                                            nachher.tu(["orchard-app", "dateien", p]);
                                        else if (w === "loeschen")
                                            nachher.tu(nachher.aufZeit ? ["rm", "-f", "--", p] : ["sh", "-c", "printf '%s' \"$1\" | orchard-fotos papierkorb -", "sh", JSON.stringify({ pfad: p })]);
                                        else
                                            nachher.weg();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

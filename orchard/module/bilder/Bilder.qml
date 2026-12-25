import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.dienste
import qs.bausteine

// Bildwahl über den ganzen Bildschirm: oben eine Glas-Pille, darunter die Bilder als Streifen oder Raster.
// Der Hintergrund zeigt dabei schon das Bild, um das es geht. Enter oder Klick setzt es.
PanelWindow {
    id: fenster

    readonly property bool offen: Flaechen.offen === "bilder"
    readonly property bool beschaeftigt: laden.running // lädt noch Bilder: nicht freigeben (shell.qml)
    readonly property bool raster: Einstellungen.wert("bild.ansicht", "streifen") === "raster"
    readonly property var blatt: raster ? gitter : streifen
    readonly property string jetzt: blatt.mitte
    readonly property string vorschau: blatt.unterZeiger !== "" ? blatt.unterZeiger : jetzt
    property real auf: offen ? 1 : 0

    visible: offen || auf > 0.001
    screen: Quickshell.screens.find(s => s.name === Flaechen.bildschirm) ?? Quickshell.screens[0]
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-bilder"
    WlrLayershell.keyboardFocus: offen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {
        width: fenster.offen ? fenster.width : 0
        height: fenster.offen ? fenster.height : 0
    }
    Behavior on auf {
        NumberAnimation {
            duration: fenster.offen ? Bewegung.oeffnen : Bewegung.schliessen
            easing.type: Easing.BezierSpline
            easing.bezierCurve: fenster.offen ? Bewegung.weich : Bewegung.ruhig
        }
    }
    onOffenChanged: if (offen)
        beginne()
    Component.onCompleted: if (offen)
        beginne()

    function beginne() {
        werkzeuge.feld.text = "";
        werkzeuge.sucht = false;
        werkzeuge.ordnerOffen = false;
        bestand.lies();
        tasten.forceActiveFocus();
    }
    function richteAus() {
        const i = Math.max(0, bestand.gezeigt.indexOf(Bild.gewaehlt));
        streifen.springe(i, true);
        gitter.springe(i);
    }

    Bestand {
        id: bestand
        aktiv: fenster.offen && fenster.auf > 0.99
        onGelesen: Qt.callLater(fenster.richteAus)
        onFilterChanged: Qt.callLater(fenster.richteAus)
        onFarbeChanged: Qt.callLater(fenster.richteAus)
        onUnterordnerChanged: Qt.callLater(fenster.richteAus)
        onFrageChanged: Qt.callLater(fenster.richteAus)
    }

    // Vorschau: dasselbe klein geladene Bild, groß gezogen. Zwei Ebenen blenden ineinander.
    Item {
        id: kulisse
        anchors.fill: parent
        opacity: fenster.auf
        property bool zweite: false
        function zeige(p) {
            const neu = zweite ? ebeneA : ebeneB;
            if (p === "" || (zweite ? ebeneB : ebeneA).datei === p)
                return;
            neu.datei = p;
            zweite = !zweite;
        }
        component Ebene: Image {
            property string datei: ""
            anchors.fill: parent
            source: Bild.url(datei)
            sourceSize: streifen.ladeMass
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
        }
        Ebene {
            id: ebeneA
        }
        Ebene {
            id: ebeneB
            opacity: kulisse.zweite && status === Image.Ready ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.oeffnen
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: "#66000000"
                }
                GradientStop {
                    position: 0.5
                    color: "#8c000000"
                }
                GradientStop {
                    position: 1
                    color: "#73000000"
                }
            }
        }
    }
    // Nicht bei jedem Bild, über das die Maus nur hinwegfährt.
    onVorschauChanged: ruhe.restart()
    Timer {
        id: ruhe
        interval: 140
        onTriggered: kulisse.zeige(fenster.vorschau)
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Flaechen.schliesse()
        onWheel: e => fenster.blatt.gehe(e.angleDelta.y > 0 ? -1 : 1)
    }

    FocusScope {
        id: tasten
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            const b = fenster.blatt, r = fenster.raster ? gitter.spalten : 1;
            e.accepted = true;
            if (e.key === Qt.Key_Escape)
                Flaechen.schliesse();
            else if (e.key === Qt.Key_Left)
                b.gehe(-1);
            else if (e.key === Qt.Key_Right)
                b.gehe(1);
            else if (e.key === Qt.Key_Up)
                b.gehe(-r);
            else if (e.key === Qt.Key_Down)
                b.gehe(r);
            else if (e.key === Qt.Key_PageUp)
                b.gehe(-5 * r);
            else if (e.key === Qt.Key_PageDown)
                b.gehe(5 * r);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                bestand.nimm(fenster.jetzt);
                Flaechen.schliesse();
            } else if (e.key === Qt.Key_Space)
                bestand.nimm(fenster.jetzt);
            else if (e.key === Qt.Key_F && !(e.modifiers & Qt.ControlModifier))
                bestand.favorit(fenster.jetzt);
            else if (e.key === Qt.Key_F || e.key === Qt.Key_Slash) {
                werkzeuge.sucht = true;
                werkzeuge.feld.feld.forceActiveFocus();
            } else
                e.accepted = false;
        }

        Streifen {
            id: streifen
            visible: !fenster.raster
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: 14
            }
            height: Math.round(fenster.height * 0.42)
            opacity: fenster.auf
            auf: fenster.auf
            liste: fenster.raster ? [] : bestand.gezeigt
            gesetzt: Bild.gewaehlt
            onGenommen: p => bestand.nimm(p)
            onFertig: Flaechen.schliesse()
        }
        Item {
            id: tafel
            visible: fenster.raster
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: werkzeugPille.bottom
                topMargin: 12 + (werkzeuge.ordnerOffen ? 48 : 0)
            }
            width: Math.min(1240, fenster.width - 80)
            height: fenster.height - y - 84
            opacity: fenster.auf
            Flaeche {
                anchors.fill: parent
                ortX: tafel.x
                ortY: tafel.y
                schirmB: fenster.width
                schirmH: fenster.height
            }
            MouseArea {
                anchors.fill: parent
            }
            Raster {
                id: gitter
                anchors.fill: parent
                liste: fenster.raster ? bestand.gezeigt : []
                favoriten: bestand.favoriten
                gesetzt: Bild.gewaehlt
                onGenommen: p => bestand.nimm(p)
            }
        }

        Pille {
            id: werkzeugPille
            width: werkzeuge.implicitWidth
            height: werkzeuge.implicitHeight
            y: (fenster.raster ? fenster.height * 0.07 : streifen.y - height - 22) - 16 * (1 - fenster.auf)
            Werkzeuge {
                id: werkzeuge
                anchors.fill: parent
                bestand: bestand
                raster: fenster.raster
                onAnsicht: {
                    Einstellungen.setze("bild.ansicht", fenster.raster ? "streifen" : "raster");
                    Qt.callLater(fenster.richteAus);
                }
                onZufall: {
                    const n = bestand.gezeigt.length;
                    let i = Math.floor(Math.random() * n);
                    if (bestand.gezeigt[i] === fenster.jetzt)
                        i = (i + 1) % n;
                    fenster.blatt.springe(i);
                    bestand.nimm(bestand.gezeigt[i]);
                }
                onZurueck: tasten.forceActiveFocus()
            }
        }
        // Unterordner, wenn aufgeklappt.
        Pille {
            id: ordnerPille
            readonly property bool da: werkzeuge.ordnerOffen
            width: Math.min(fenster.width - 80, ordnerReihe.implicitWidth + 12)
            height: 40
            y: fenster.raster ? werkzeugPille.y + werkzeugPille.height + 8 : werkzeugPille.y - height - 8
            sichtbar: da ? 1 : 0
            Flickable {
                anchors.fill: parent
                anchors.margins: 5
                contentWidth: ordnerReihe.implicitWidth
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Row {
                    id: ordnerReihe
                    spacing: 4
                    Repeater {
                        model: [""].concat(bestand.unterordnerListe)
                        Knopf {
                            required property string modelData
                            height: 30
                            radius: 15
                            flach: true
                            text: modelData === "" ? Sprache.t("Alle Ordner", "All folders") : modelData
                            aktiv: bestand.unterordner === modelData
                            onGedrueckt: bestand.unterordner = modelData
                        }
                    }
                }
            }
        }
        // Name und Stelle des gewählten Bildes.
        Pille {
            id: namenPille
            visible: fenster.jetzt !== ""
            width: namenReihe.implicitWidth + 22
            height: 44
            y: (fenster.raster ? tafel.y + tafel.height + 14 : streifen.y + streifen.height + 22) + 16 * (1 - fenster.auf)
            Row {
                id: namenReihe
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 3
                spacing: 10
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 6
                    width: Math.min(340, implicitWidth)
                    text: bestand.name(fenster.vorschau)
                    font.weight: Font.DemiBold
                    groesse: Optik.gross + 1
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    leise: true
                    font.features: ({ tnum: 1 })
                    text: (bestand.gezeigt.indexOf(fenster.vorschau) + 1) + " / " + bestand.gezeigt.length
                }
                Knopf {
                    readonly property bool mag: bestand.favoriten.indexOf(fenster.vorschau) >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    radius: 16
                    flach: !mag
                    aktiv: mag
                    symbol: "favorite"
                    Accessible.name: Sprache.t("Favorit", "Favourite")
                    onGedrueckt: bestand.favorit(fenster.vorschau)
                }
                Knopf {
                    readonly property bool gesetzt: Bild.gewaehlt === fenster.vorschau
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    radius: 16
                    symbol: gesetzt ? "check" : "wallpaper"
                    text: gesetzt ? Sprache.t("Gesetzt", "In use") : Sprache.t("Setzen", "Use")
                    enabled: !gesetzt
                    onGedrueckt: bestand.nimm(fenster.vorschau)
                }
            }
        }
        // Nichts da oder nichts gefunden.
        Pille {
            id: leerPille
            visible: bestand.gezeigt.length === 0 && !bestand.laedt
            width: leerSpalte.implicitWidth + 60
            height: leerSpalte.implicitHeight + 48
            y: (fenster.height - height) / 2
            rund: Optik.rundung
            Column {
                id: leerSpalte
                anchors.centerIn: parent
                spacing: 12
                Symbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: bestand.alle.length > 0 ? "image_search" : "wallpaper"
                    groesse: 40
                    color: Optik.leise
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    groesse: Optik.gross + 3
                    font.weight: Font.DemiBold
                    text: bestand.alle.length > 0 ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("Noch keine Bilder da", "No images yet")
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: bestand.alle.length === 0
                    leise: true
                    text: Sprache.t("Ordner: ", "Folder: ") + Einstellungen.wert("bild.ordner", "~/Pictures/Wallpapers")
                }
                Knopf {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: bestand.alle.length === 0
                    enabled: !laden.running
                    symbol: "download"
                    text: laden.running ? Sprache.t("Lädt, das dauert etwas …", "Downloading, this takes a while …") : laden.fehler ? Sprache.t("Fehlgeschlagen, noch einmal?", "Failed, try again?") : Sprache.t("Bildersammlung laden (190 MB)", "Download the collection (190 MB)")
                    onGedrueckt: laden.running = true
                }
            }
        }
    }
    Process {
        id: laden
        property bool fehler: false
        command: ["orchard-bilder"]
        onExited: rc => {
            fehler = rc !== 0;
            bestand.lies();
        }
    }

    // Schwebende Glas-Pille, waagerecht in der Mitte.
    component Pille: Item {
        id: pille
        property real rund: height / 2
        property real sichtbar: 1
        default property alias inhalt: halter.data
        x: Math.round((fenster.width - width) / 2)
        opacity: fenster.auf * sichtbar
        enabled: sichtbar > 0.5
        Behavior on sichtbar {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Behavior on width {
            enabled: fenster.auf > 0.99
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Flaeche {
            anchors.fill: parent
            radius: pille.rund
            ortX: pille.x
            ortY: pille.y
            schirmB: fenster.width
            schirmH: fenster.height
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
        Item {
            id: halter
            anchors.fill: parent
        }
    }
}

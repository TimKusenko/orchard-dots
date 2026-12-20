import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Hülle, Titel und Knöpfe. Wird es eng, kürzt der Text und verschwindet dann ganz.
Baustein {
    id: wurzel

    readonly property var s: Medien.spieler
    readonly property real textFrei: ziel - huelle.width - knoepfe.width - 18 - 2 * luft
    readonly property real textNatur: Math.min(150, Math.max(titelMass.breite, hoehe >= 26 ? kuenstlerMass.breite : 0))

    da: Medien.da
    info: "Medien"
    name: (s?.trackTitle ?? "") + " – " + (s?.trackArtist ?? "")
    offen: Flaechen.offen === "uebersicht" && Flaechen.seite === "medien"
    wunsch: huelle.width + knoepfe.width + 18 + 2 * luft + textNatur
    mindest: huelle.width + knoepfe.width + 8 + 2 * luft
    onGedrueckt: leiste.geh("uebersicht", "medien")
    onMittig: s?.togglePlaying()

    ClippingRectangle {
        id: huelle
        x: 2 + wurzel.luft
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.hoehe - 4
        height: width
        radius: Math.min(width / 2, Optik.rundung * 0.7)
        color: wurzel.leiste.beruehrt
        Symbol {
            anchors.centerIn: parent
            name: "music_note"
            color: wurzel.leiste.text
            groesse: wurzel.symbolGroesse - 2
        }
        Image {
            anchors.fill: parent
            // In der Leiste nur Bilder von diesem Computer; aus dem Netz lädt sie erst die geöffnete Übersicht.
            source: /^(file|data|image):/.test(wurzel.s?.trackArtUrl ?? "") ? wurzel.s.trackArtUrl : ""
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Mass {
        id: titelMass
        von: titel
    }
    Mass {
        id: kuenstlerMass
        von: kuenstler
    }
    Column {
        visible: wurzel.textFrei >= 30
        anchors {
            left: huelle.right
            leftMargin: 8
            verticalCenter: parent.verticalCenter
        }
        width: Math.max(0, wurzel.textFrei)
        spacing: -1
        Schrift {
            id: titel
            width: parent.width
            text: wurzel.s?.trackTitle ?? ""
            color: wurzel.leiste.text
            groesse: Optik.klein + (kuenstler.visible ? 0 : 1)
            font.weight: Font.Bold
        }
        Schrift {
            id: kuenstler
            visible: text !== "" && wurzel.hoehe >= 26
            width: parent.width
            text: wurzel.s?.trackArtist ?? ""
            groesse: Optik.klein - 2
            color: wurzel.leiste.leise
        }
    }
    Row {
        id: knoepfe
        anchors {
            right: parent.right
            rightMargin: 3 + wurzel.luft
            verticalCenter: parent.verticalCenter
        }
        component Taste: Item {
            id: taste
            property alias symbol: zeichen.name
            signal gedrueckt
            width: wurzel.hoehe - 5
            height: width
            opacity: enabled ? 1 : 0.4
            Accessible.role: Accessible.Button
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: maus.containsMouse ? wurzel.leiste.beruehrt : "transparent"
            }
            Symbol {
                id: zeichen
                anchors.centerIn: parent
                groesse: wurzel.symbolGroesse + 1
                voll: true
                color: wurzel.leiste.text
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    Klang.spiele("klick");
                    taste.gedrueckt();
                }
            }
        }
        Taste {
            symbol: "skip_previous"
            enabled: wurzel.s?.canGoPrevious ?? false
            Accessible.name: Sprache.t("Zurück", "Previous")
            onGedrueckt: wurzel.s.previous()
        }
        Taste {
            symbol: wurzel.s?.isPlaying ? "pause" : "play_arrow"
            enabled: wurzel.s?.canTogglePlaying ?? false
            Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
            onGedrueckt: wurzel.s.togglePlaying()
        }
        Taste {
            symbol: "skip_next"
            enabled: wurzel.s?.canGoNext ?? false
            Accessible.name: Sprache.t("Weiter", "Next")
            onGedrueckt: wurzel.s.next()
        }
    }
}

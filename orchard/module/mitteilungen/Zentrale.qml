import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.dienste
import qs.bausteine

// Mitteilungszentrale: fährt von rechts herein, nach Programm gruppiert, „Heute“ und „Früher“.
// Esc, das Kreuz oben oder ein Klick daneben schließen sie.
Klappe {
    id: fenster

    readonly property int innen: 14
    readonly property real kartenBreite: Math.max(280, Math.min(520, Einstellungen.wert("mitteilungen.breite", 360)))
    // Gruppen als Schlüssel (Text), damit beim Nachladen nichts neu gebaut wird.
    readonly property var gruppen: {
        const g = [];
        for (const m of Mitteilungen.verlauf) {
            const k = Mitteilungen.gruppieren ? Mitteilungen.schluessel(m) : "#" + m.id;
            if (g.indexOf(k) < 0)
                g.push(k);
        }
        return g;
    }
    function inGruppe(k) {
        return Mitteilungen.verlauf.filter(m => (Mitteilungen.gruppieren ? Mitteilungen.schluessel(m) : "#" + m.id) === k);
    }
    // Eine Gruppe zählt zu „Heute“, wenn ihre neueste Mitteilung von heute ist.
    readonly property var heute: gruppen.filter(k => Mitteilungen.heute(inGruppe(k)[0]))
    readonly property var frueher: gruppen.filter(k => heute.indexOf(k) < 0)
    property var aufgefaechert: ({})
    function umschalten(k) {
        const a = Object.assign({}, aufgefaechert);
        a[k] = !a[k];
        aufgefaechert = a;
    }
    onGeoeffnet: {
        aufgefaechert = ({});
        // Ohne Feld mit Fokus käme Esc nirgends an.
        Qt.callLater(() => rahmen.forceActiveFocus());
    }
    // Beim ersten Öffnen wird die Fläche erst geladen und ist dann schon offen.
    Component.onCompleted: if (offen)
        geoeffnet()

    name: "mitteilungen"
    lage: "rechts"
    einfahrt: 48
    breite: kartenBreite + 2 * innen
    // Endet immer mit Abstand über dem unteren Rand.
    hoehe: Math.min(kopf.height + 10 + Math.max(leer.visible ? leer.height : 0, spalte.height) + 2 * innen, height - Flaechen.obenBelegt - 80)

    FocusScope {
        id: rahmen
        anchors.fill: parent
        anchors.margins: fenster.innen
        focus: true
        Keys.onEscapePressed: Flaechen.schliesse()

        ColumnLayout {
            id: kopf
            width: parent.width
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Schrift {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    text: Sprache.t("Mitteilungen", "Notifications")
                    groesse: Optik.gross + 5
                    font.weight: Font.DemiBold
                }
                Knopf {
                    visible: Mitteilungen.verlauf.length > 0
                    height: 28
                    flach: true
                    symbol: "clear_all"
                    symbolGroesse: 17
                    text: Sprache.t("Alle löschen", "Clear all")
                    onGedrueckt: Mitteilungen.raeumeAuf()
                }
                Knopf {
                    width: 28
                    height: 28
                    radius: 14
                    symbol: "close"
                    symbolGroesse: 16
                    Accessible.name: Sprache.t("Schließen", "Close")
                    onGedrueckt: Flaechen.schliesse()
                }
            }
            // Nicht stören
            Karte {
                Layout.fillWidth: true
                implicitHeight: 48
                beruehrt: ruheMaus.containsMouse
                Symbol {
                    id: mond
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bedtime"
                    voll: Mitteilungen.ruhe
                    groesse: 20
                    color: Mitteilungen.ruhe ? Optik.akzent : Optik.text
                }
                Column {
                    anchors.left: mond.right
                    anchors.leftMargin: 10
                    anchors.right: schalter.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: Sprache.t("Nicht stören", "Do not disturb")
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        text: Mitteilungen.ruhe ? Sprache.t("An – nur Dringendes erscheint", "On – only urgent ones pop up") : Sprache.t("Aus", "Off")
                        groesse: Optik.klein
                        leise: true
                    }
                }
                MouseArea {
                    id: ruheMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: schalter.umgeschaltet(!Mitteilungen.ruhe)
                }
                Schalter {
                    id: schalter
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    an: Mitteilungen.ruhe
                    name: Sprache.t("Nicht stören", "Do not disturb")
                    onUmgeschaltet: neu => Einstellungen.setze("mitteilungen.ruhe", neu)
                }
            }
        }

        // Leer: ruhig und freundlich.
        Column {
            id: leer
            visible: Mitteilungen.verlauf.length === 0
            y: kopf.height + 10
            width: parent.width
            topPadding: 26
            bottomPadding: 22
            spacing: 6
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 60
                height: 60
                radius: 30
                color: Optik.erhoben
                border.width: 1
                border.color: Optik.kartenLinie
                Symbol {
                    anchors.centerIn: parent
                    name: "notifications"
                    groesse: 28
                    color: Optik.leise
                }
            }
            Item {
                width: 1
                height: 4
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Sprache.t("Keine Mitteilungen", "No notifications")
                groesse: Optik.gross + 1
                font.weight: Font.DemiBold
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Sprache.t("Hier sammelt sich, was Programme dir mitteilen.", "Messages from your apps collect here.")
                groesse: Optik.klein
                leise: true
            }
        }

        Flickable {
            id: rolle
            readonly property bool rollt: contentHeight > height + 1
            visible: !leer.visible
            // Etwas breiter als die Karten: das Schließen-Kreuz sitzt auf ihrer Ecke.
            x: -8
            y: kopf.height + 10
            width: parent.width + 16
            height: parent.height - y
            contentHeight: spalte.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Läuft die Liste über, blendet sie unten weich aus statt hart abzuschneiden.
            layer.enabled: rollt && !atYEnd
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: verlauf
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Column {
                id: spalte
                x: 8
                width: rolle.width - 16
                topPadding: 8 // Platz für das Schließen-Kreuz auf der Ecke
                spacing: 12
                Abschnitt {
                    visible: fenster.heute.length > 0
                    text: Sprache.t("Heute", "Today")
                }
                Repeater {
                    model: fenster.heute
                    Gruppe {
                        required property string modelData
                        width: spalte.width
                        schluessel: modelData
                        liste: fenster.inGruppe(modelData)
                        offen: fenster.aufgefaechert[modelData] === true
                        onUmschalten: fenster.umschalten(modelData)
                    }
                }
                Abschnitt {
                    visible: fenster.frueher.length > 0
                    text: Sprache.t("Früher", "Earlier")
                }
                Repeater {
                    model: fenster.frueher
                    Gruppe {
                        required property string modelData
                        width: spalte.width
                        schluessel: modelData
                        liste: fenster.inGruppe(modelData)
                        offen: fenster.aufgefaechert[modelData] === true
                        onUmschalten: fenster.umschalten(modelData)
                    }
                }
                Item {
                    width: 1
                    height: 2
                }
            }
        }
        Item {
            id: verlauf
            visible: false
            width: rolle.width
            height: rolle.height
            layer.enabled: rolle.rollt
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: "white"
                    }
                    GradientStop {
                        position: Math.max(0, 1 - 28 / Math.max(1, verlauf.height))
                        color: "white"
                    }
                    GradientStop {
                        position: 1
                        color: "transparent"
                    }
                }
            }
        }
    }

    component Abschnitt: Schrift {
        leftPadding: 4
        groesse: Optik.klein
        font.weight: Font.DemiBold
        leise: true
    }
}

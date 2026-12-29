import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Ein Gerät in der Übersicht: Lage, Hauptwert, Verfügbarkeit der letzten 24 Stunden und die letzten Prüfungen.
// Beim Zeigen erscheinen oben rechts die Schnellzugriffe (Weboberfläche, Terminal) statt der Lage.
Item {
    id: wurzel

    property var g: ({})
    readonly property string lage: Infra.lage(g)
    readonly property color farbe: Infra.lageFarbe(lage)
    readonly property var warnungen: g.warnungen ?? []
    readonly property var aktionen: g.aktionen ?? []
    readonly property var haupt: lage === "weg" ? null : Infra.haupt(g)
    readonly property real verfuegbar: Infra.verfuegbar(g.id, 24)
    readonly property bool zeigt: maus.containsMouse || activeFocus
    signal gewaehlt

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: (g.name ?? "") + " – " + Infra.lageText(lage) + (stand.text !== "" ? ", " + stand.text : "")
    Accessible.onPressAction: gewaehlt()
    Keys.onReturnPressed: gewaehlt()
    Keys.onSpacePressed: gewaehlt()

    Karte {
        id: karte
        anchors.fill: parent
        anchors.rightMargin: 12
        anchors.bottomMargin: 12
        beruehrt: maus.containsMouse
        opacity: wurzel.lage === "pause" ? 0.72 : 1
        border.color: wurzel.lage === "weg" ? Qt.alpha(Optik.warnung, 0.7) : wurzel.lage === "warnung" ? Qt.alpha(Optik.vorsicht, 0.55) : Optik.kartenLinie

        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                Klang.spiele("klick");
                wurzel.gewaehlt();
            }
        }
        // Art als Zeichen auf getönter Fläche in der Farbe der Lage.
        Rectangle {
            id: zeichen
            x: 14
            y: 14
            width: 34
            height: 34
            radius: Math.min(11, Optik.kartenRundung * 0.7)
            color: Qt.alpha(wurzel.lage === "gut" ? Optik.akzent : wurzel.farbe, 0.16)
            Symbol {
                anchors.centerIn: parent
                name: Infra.art(wurzel.g.art).symbol
                groesse: 20
                color: wurzel.lage === "gut" ? Optik.akzent : wurzel.farbe
            }
        }
        ColumnLayout {
            anchors {
                left: zeichen.right
                right: oben.left
                leftMargin: 10
                rightMargin: 8
                verticalCenter: zeichen.verticalCenter
            }
            spacing: 0
            Schrift {
                Layout.fillWidth: true
                text: wurzel.g.name ?? ""
                font.weight: Font.DemiBold
            }
            Schrift {
                Layout.fillWidth: true
                visible: text !== ""
                text: Infra.adresse(wurzel.g).replace(/^https?:\/\//, "").replace(/\/$/, "")
                stufe: "klein"
            }
        }
        // Oben rechts: die Lage als Pille, beim Zeigen die Schnellzugriffe.
        Item {
            id: oben
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: zeichen.verticalCenter
            width: schnell.active && schnell.item ? schnell.item.width : pille.width
            height: 28
            Rectangle {
                id: pille
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !schnell.active
                width: pilleText.implicitWidth + 26
                height: 22
                radius: 11
                color: Qt.alpha(wurzel.farbe, 0.14)
                Rectangle {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: wurzel.farbe
                }
                Schrift {
                    id: pilleText
                    x: 19
                    anchors.verticalCenter: parent.verticalCenter
                    text: Infra.lageText(wurzel.lage)
                    stufe: "klein"
                    leise: false
                    color: wurzel.lage === "neu" || wurzel.lage === "pause" ? Optik.leise : wurzel.farbe
                    font.weight: Font.DemiBold
                }
            }
            // Erst beim Zeigen gebaut: kostet in ruhenden Karten nichts.
            Loader {
                id: schnell
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                active: wurzel.zeigt && (wurzel.aktionen.indexOf("oberflaeche") >= 0 || wurzel.aktionen.indexOf("terminal") >= 0)
                sourceComponent: Row {
                    spacing: 4
                    Knopf {
                        visible: wurzel.aktionen.indexOf("oberflaeche") >= 0
                        symbol: "open_in_new"
                        flach: true
                        height: 28
                        width: 28
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Weboberfläche öffnen", "Open web interface")
                        onGedrueckt: Infra.tue(["aktion", wurzel.g.id, "oberflaeche"])
                    }
                    Knopf {
                        visible: wurzel.aktionen.indexOf("terminal") >= 0
                        symbol: "terminal"
                        flach: true
                        height: 28
                        width: 28
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Terminal öffnen", "Open terminal")
                        onGedrueckt: Infra.tue(["aktion", wurzel.g.id, "terminal"])
                    }
                }
            }
        }
        // Mitte: Hauptwert groß, rechts die Verfügbarkeit.
        Schrift {
            id: wert
            anchors.left: parent.left
            anchors.leftMargin: 15
            anchors.top: zeichen.bottom
            anchors.topMargin: 12
            width: parent.width - 30 - rechts.width
            text: wurzel.haupt ? wurzel.haupt[1] : wurzel.lage === "weg" ? (wurzel.g.werte?.status ? Sprache.t("Status ", "Status ") + wurzel.g.werte.status : Sprache.t("Keine Antwort", "No answer")) : wurzel.lage === "neu" ? "–" : ""
            stufe: "titel"
            color: wurzel.lage === "weg" ? Optik.warnung : Optik.text
        }
        Schrift {
            anchors.left: wert.left
            anchors.top: wert.bottom
            visible: wurzel.haupt !== null
            text: wurzel.haupt ? wurzel.haupt[0] : ""
            stufe: "klein"
        }
        Column {
            id: rechts
            anchors.right: parent.right
            anchors.rightMargin: 15
            anchors.top: wert.top
            visible: wurzel.verfuegbar >= 0
            Schrift {
                anchors.right: parent.right
                text: Infra.prozent(wurzel.verfuegbar)
                font.weight: Font.DemiBold
                color: wurzel.lage === "pause" ? Optik.leise : wurzel.verfuegbar < 95 ? Optik.warnung : wurzel.verfuegbar < 99.5 ? Optik.vorsicht : Optik.text
            }
            Schrift {
                anchors.right: parent.right
                text: Sprache.t("erreichbar, 24 h", "uptime, 24 h")
                stufe: "klein"
            }
        }
        // Fehler oder Warnungen; sonst weitere Werte in einer Zeile.
        Schrift {
            id: stand
            anchors {
                left: parent.left
                right: parent.right
                bottom: puls.top
                leftMargin: 15
                rightMargin: 15
                bottomMargin: 8
            }
            readonly property string fehler: wurzel.lage === "weg" ? Sprache.t(wurzel.g.fehler ?? "", wurzel.g.error ?? "") : ""
            readonly property string mehr: Infra.zeilen(wurzel.g).filter(z => ["system", "laufzeit", Infra.art(wurzel.g.art).kurve].indexOf(z[2]) < 0).slice(0, 3).map(z => z[0] + " " + z[1]).join(" · ")
            text: wurzel.lage === "pause" ? Sprache.t("Pausiert – wird nicht geprüft und meldet nichts", "Paused – not checked, no notifications") : fehler !== "" ? fehler : wurzel.warnungen.length > 0 ? wurzel.warnungen.map(w => Infra.text(w)).join(" · ") : wurzel.lage === "neu" ? Sprache.t("Noch nicht geprüft", "Not checked yet") : mehr
            stufe: "klein"
            leise: wurzel.lage !== "weg" && wurzel.lage !== "warnung"
            color: wurzel.lage === "weg" ? Optik.warnung : wurzel.lage === "warnung" ? Optik.vorsicht : Optik.leise
            wrapMode: Text.Wrap
            maximumLineCount: 2
            visible: text !== ""
        }
        Puls {
            id: puls
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: 15
                rightMargin: 15
                bottomMargin: 13
            }
            height: 18
            punkte: Infra.verlauf[wurzel.g.id] ?? []
            pausiert: wurzel.lage === "pause"
        }
    }
}

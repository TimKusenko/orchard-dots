import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import "gesundheit.js" as G

// Eine geplante Einheit: Haken (abhaken/öffnen), Art, Titel, Tag · Dauer · Stufe, Hinweis; erkanntes Training öffnet das Detail.
Item {
    id: wurzel

    required property var e
    property bool mitTag: true
    readonly property var a: G.art(e.art)
    readonly property bool fertig: e.stand === "erledigt"
    readonly property color stufeFarbe: e.stufe === "hart" ? Optik.warnung : e.stufe === "mittel" ? "#f59e0b" : "#13a07f"
    signal trainingGewaehlt(string id)
    Layout.fillWidth: true
    implicitHeight: Math.max(48, spalte.implicitHeight + 14)

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: wurzel.e.stand === "heute" ? Qt.alpha(Optik.akzent, 0.08) : maus.containsMouse ? Optik.beruehrt : "transparent"
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: wurzel.e.training ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (wurzel.e.training)
            wurzel.trainingGewaehlt(wurzel.e.training)
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 10
        spacing: 10
        // Haken: ein Klick hakt ab; ist sie (auch automatisch) erledigt, setzt ein Klick sie wieder offen
        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: 13
            color: wurzel.fertig ? "#13a07f" : "transparent"
            border.width: wurzel.fertig ? 0 : 2
            border.color: wurzel.e.stand === "verpasst" ? Qt.alpha(Optik.warnung, 0.7) : Optik.linie
            Symbol {
                anchors.centerIn: parent
                visible: wurzel.fertig
                name: "check"
                groesse: 17
                color: "white"
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: Alltag.tue("alltag", "sport_erledigt", { schluessel: wurzel.e.schluessel, an: !wurzel.fertig })
            }
            Accessible.role: Accessible.CheckBox
            Accessible.checked: wurzel.fertig
            Accessible.name: wurzel.e.titel
        }
        Symbol {
            name: wurzel.a[0]
            groesse: 20
            color: wurzel.fertig ? Optik.leise : "#13a07f"
        }
        ColumnLayout {
            id: spalte
            Layout.fillWidth: true
            spacing: 1
            RowLayout {
                spacing: 6
                Schrift {
                    Layout.fillWidth: true
                    text: wurzel.e.titel
                    font.weight: Font.DemiBold
                    font.strikeout: wurzel.fertig
                    color: wurzel.fertig ? Optik.leise : Optik.text
                    elide: Text.ElideRight
                }
            }
            Row {
                spacing: 6
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 4
                    color: wurzel.stufeFarbe
                }
                Schrift {
                    text: [wurzel.mitTag ? Alltag.tagName(wurzel.e.datum) : "", G.dauer(wurzel.e.dauer), wurzel.e.distanz ? Alltag.zahl(wurzel.e.distanz / 1000, 1) + " km" : "", wurzel.e.stufe === "hart" ? Sprache.t("fordernd", "hard") : wurzel.e.stufe === "mittel" ? Sprache.t("mittel", "moderate") : Sprache.t("locker", "easy"), wurzel.e.stand === "verpasst" ? Sprache.t("verpasst", "missed") : "", wurzel.e.training ? Sprache.t("Training erkannt", "workout found") : "", wurzel.e.eingeplant ? Sprache.t("im Tagesplan", "in day plan") : ""].filter(x => x !== "").join("  ·  ")
                    leise: true
                    groesse: Optik.klein
                }
            }
            Schrift {
                visible: wurzel.e.notiz !== "" && !wurzel.fertig
                Layout.fillWidth: true
                text: wurzel.e.notiz
                leise: true
                groesse: Optik.klein
                wrapMode: Text.Wrap
            }
        }
        Symbol {
            visible: !!wurzel.e.training
            name: "chevron_right"
            groesse: 18
            color: Optik.leise
        }
    }
}

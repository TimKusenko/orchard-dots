import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Kopf einer Unterseite: zurück, Titel, auf Wunsch ein Schalter.
RowLayout {
    id: wurzel

    property string titel
    property bool schalterDa: false
    property bool an: false
    signal umgeschaltet(bool neu)
    signal zurueck

    Layout.fillWidth: true
    Layout.bottomMargin: 6
    spacing: 10
    Knopf {
        symbol: "arrow_back"
        implicitHeight: 38
        implicitWidth: 38
        radius: 19
        symbolGroesse: 20
        Accessible.name: Sprache.t("Zurück", "Back")
        onGedrueckt: wurzel.zurueck()
    }
    Schrift {
        Layout.fillWidth: true
        text: wurzel.titel
        groesse: Optik.gross + 6
        font.weight: Font.Bold
    }
    Schalter {
        visible: wurzel.schalterDa
        an: wurzel.an
        name: wurzel.titel
        onUmgeschaltet: neu => wurzel.umgeschaltet(neu)
    }
}

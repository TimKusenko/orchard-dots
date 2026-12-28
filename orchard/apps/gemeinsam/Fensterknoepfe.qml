import QtQuick
import QtQuick.Window
import Quickshell
import qs.dienste
import qs.bausteine

// Drei runde Knöpfe oben links in jedem Orchard-Fenster: Schließen (rot), Ausblenden (gelb), Vollbild (grün).
// Die Zeichen erscheinen, sobald die Maus über der Gruppe ist. Ist das Fenster nicht vorn, sind alle drei grau.
// Ausblenden schiebt das Fenster auf die Arbeitsfläche „minimiert“ (das Dock holt es zurück),
// Vollbild schaltet um; mit gedrückter Alt-Taste wird nur maximiert.
// Für fremde Programme (Leiste, TeilAppmenue): ohne ziel, mit adresse und immerVorn – dann wirkt alles über orchard-fenster.
Row {
    id: wurzel

    property var ziel: null // das Fenster, das „Schließen“ ausblendet (AppFenster beendet sich dann)
    property string adresse: "" // address:0x… eines fremden Fensters; leer = das aktive
    property bool immerVorn: false // farbig, auch wenn das eigene Fenster (etwa die Leiste) nicht vorn ist
    property int groesse: 12
    readonly property bool vorn: immerVorn || Window.active
    readonly property bool zeigt: zeiger.hovered
    signal schliessen // statt fenster.visible = false, wenn gesetzt (z. B. Einstellungen)
    property bool eigenesSchliessen: false

    spacing: 8
    Accessible.role: Accessible.ToolBar
    Accessible.name: Sprache.t("Fensterknöpfe", "Window buttons")

    HoverHandler {
        id: zeiger
    }

    function tu(was, alt) {
        if (was === "schliessen" && (eigenesSchliessen || ziel)) {
            if (eigenesSchliessen)
                schliessen();
            else
                ziel.visible = false;
            return;
        }
        const befehl = ["orchard-fenster", was === "vollbild" && alt ? "maximieren" : was];
        if (/^address:0x[0-9a-fA-F]{1,16}$/.test(adresse))
            befehl.push(adresse);
        Quickshell.execDetached(befehl);
    }

    Repeater {
        model: [
            { id: "schliessen", farbe: "#ff5f57", rand: "#e0443e", zeichen: "close", de: "Schließen", en: "Close" },
            { id: "ausblenden", farbe: "#febc2e", rand: "#dea123", zeichen: "remove", de: "Ausblenden", en: "Minimise" },
            { id: "vollbild", farbe: "#28c840", rand: "#1aab29", zeichen: "open_in_full", de: "Vollbild", en: "Full screen" }
        ]
        Rectangle {
            id: knopf
            required property var modelData
            width: wurzel.groesse
            height: width
            radius: width / 2
            color: wurzel.vorn || wurzel.zeigt ? modelData.farbe : Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)
            border.width: 0.5
            border.color: wurzel.vorn || wurzel.zeigt ? modelData.rand : "transparent"
            scale: maus.pressed ? 0.88 : 1
            Behavior on color {
                ColorAnimation {
                    duration: Bewegung.effekt
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Bewegung.effekt * 0.6
                }
            }
            // Gedrückt wird die Farbe dunkler, wie bei einem echten Knopf.
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "#000000"
                opacity: maus.pressed ? 0.22 : 0
            }
            Symbol {
                anchors.centerIn: parent
                name: knopf.modelData.zeichen
                groesse: knopf.modelData.id === "vollbild" ? wurzel.groesse - 4 : wurzel.groesse - 2
                color: Qt.rgba(0.25, 0.08, 0.04, 0.82)
                voll: true
                opacity: wurzel.zeigt ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            MouseArea {
                id: maus
                // Etwas größer als der Punkt: so trifft man ihn auch mit dem Touchpad.
                anchors.fill: parent
                anchors.margins: -4
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: e => wurzel.tu(knopf.modelData.id, (e.modifiers & Qt.AltModifier) !== 0)
            }
            Accessible.role: Accessible.Button
            Accessible.name: Sprache.t(modelData.de, modelData.en)
            Accessible.onPressAction: wurzel.tu(modelData.id, false)
        }
    }
}

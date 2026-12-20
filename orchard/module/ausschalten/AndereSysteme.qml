import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// „Neu starten in …“: andere Systeme und die Firmware-Einstellungen. Wie beim Ausschalten muss man halten.
// Sucht erst, wenn aktiv gesetzt wird. Ohne Treffer ist die Höhe 0. gewaehlt() kommt kurz vor dem Neustart.
FocusScope {
    id: wurzel

    property bool aktiv: false
    property var eintraege: []
    readonly property int zeile: 40
    signal gewaehlt

    implicitWidth: 536
    implicitHeight: eintraege.length > 0 ? titel.height + 6 + liste.height : 0
    visible: eintraege.length > 0
    onAktivChanged: if (aktiv)
        ruf.rufe(["orchard-startmenue", "systeme"])

    function starte(e) {
        gewaehlt();
        Quickshell.execDetached(e.art === "firmware" ? ["systemctl", "reboot", "--firmware-setup"] : ["systemctl", "reboot", "--boot-loader-entry=" + e.id]);
    }

    Ruf {
        id: ruf
        property var neu: []
        onLaeuftChanged: if (laeuft)
            neu = []
        onZeile: o => neu.push(o)
        onFertig: wurzel.eintraege = neu
    }
    Schrift {
        id: titel
        x: 12
        width: parent.width - 24
        leise: true
        groesse: Optik.klein
        text: Sprache.t("Neu starten in …", "Restart into …")
    }
    ListView {
        id: liste
        anchors.top: titel.bottom
        anchors.topMargin: 6
        width: parent.width
        // Höchstens vier Zeilen, der Rest lässt sich rollen.
        height: Math.min(4, count) * (wurzel.zeile + spacing) - (count > 0 ? spacing : 0)
        spacing: 4
        clip: true
        focus: true
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: true
        model: wurzel.eintraege
        delegate: Rectangle {
            id: punkt
            required property var modelData
            required property int index
            readonly property bool geht: modelData.art !== "hinweis"
            property real voll: 0
            width: ListView.view.width
            height: wurzel.zeile
            radius: 12
            clip: true
            color: !geht ? "transparent" : maus.containsMouse ? Optik.beruehrt : Optik.erhoben
            border.width: activeFocus ? 2 : 0
            border.color: Optik.akzent
            Accessible.role: geht ? Accessible.Button : Accessible.StaticText
            Accessible.name: name.text

            function druecke() {
                if (geht)
                    fuellen.restart();
            }
            function lasse() {
                fuellen.stop();
                voll = 0;
            }
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
                    if (!e.isAutoRepeat)
                        druecke();
                    e.accepted = true;
                }
            }
            Keys.onReleased: e => {
                if (!e.isAutoRepeat)
                    lasse();
            }
            onActiveFocusChanged: if (!activeFocus)
                lasse()
            NumberAnimation {
                id: fuellen
                target: punkt
                property: "voll"
                from: 0
                to: 1
                duration: 900
                onFinished: {
                    punkt.voll = 0;
                    wurzel.starte(punkt.modelData);
                }
            }
            Rectangle {
                width: parent.width * punkt.voll
                height: parent.height
                radius: 12
                color: Optik.warnung
            }
            Symbol {
                id: bild
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                name: punkt.modelData.art === "firmware" ? "memory" : punkt.geht ? "restart_alt" : "info"
                groesse: 20
            }
            Schrift {
                id: name
                anchors.left: bild.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                leise: !punkt.geht
                text: {
                    const e = punkt.modelData;
                    if (punkt.voll > 0)
                        return Sprache.t("Halten …", "Hold …");
                    if (e.art === "firmware")
                        return Sprache.t("Firmware-Einstellungen (BIOS)", "Firmware settings (BIOS)");
                    return punkt.geht ? e.titel : Sprache.t(e.titel + " – beim Start auswählen", e.titel + " – choose it when starting");
                }
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                enabled: punkt.geht
                hoverEnabled: true
                preventStealing: true
                onPressed: {
                    liste.currentIndex = punkt.index;
                    punkt.forceActiveFocus();
                    punkt.druecke();
                }
                onReleased: punkt.lasse()
                onCanceled: punkt.lasse()
            }
        }
    }
}

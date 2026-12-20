import QtQuick
import qs.dienste
import qs.bausteine

// Gefährliches muss man halten: Der Knopf füllt sich, loslassen bricht ab. Mit Enter geht es auch.
Klappe {
    id: fenster

    name: "ausschalten"
    lage: "mitte"
    schleier: true
    breite: 560
    hoehe: 158 + (andere.implicitHeight > 0 ? andere.implicitHeight + 20 : 0)
    onGeoeffnet: reihe.children[0].forceActiveFocus()

    Row {
        id: reihe
        anchors.horizontalCenter: parent.horizontalCenter
        y: 20
        spacing: 12

        component Taste: FocusScope {
            id: taste
            property string symbol
            property string text
            property string tat
            property int halten: 0
            property real voll: 0
            width: 94
            height: 118
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: text
            function los() {
                fuellen.stop();
                voll = 0;
                Flaechen.schliesse();
                if (tat === "sperren")
                    Energie.sperren();
                else
                    Energie.tue(tat);
            }
            function druecke() {
                if (halten === 0)
                    los();
                else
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
                } else if (e.key === Qt.Key_Right || e.key === Qt.Key_Left) {
                    nextItemInFocusChain(e.key === Qt.Key_Right).forceActiveFocus();
                    e.accepted = true;
                } else if (e.key === Qt.Key_Down && andere.visible) {
                    andere.forceActiveFocus();
                    e.accepted = true;
                }
            }
            Keys.onReleased: e => {
                if (!e.isAutoRepeat)
                    lasse();
            }
            NumberAnimation {
                id: fuellen
                target: taste
                property: "voll"
                from: 0
                to: 1
                duration: taste.halten
                onFinished: taste.los()
            }
            Rectangle {
                id: kreis
                anchors.horizontalCenter: parent.horizontalCenter
                width: 84
                height: 84
                radius: 26
                color: tasteMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
                border.width: taste.activeFocus ? 2 : 0
                border.color: Optik.akzent
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.height * taste.voll
                    radius: Math.min(26, height / 2)
                    color: Optik.warnung
                }
                Symbol {
                    anchors.centerIn: parent
                    name: taste.symbol
                    groesse: 34
                }
            }
            Schrift {
                anchors.top: kreis.bottom
                anchors.topMargin: 8
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: taste.voll > 0 ? Sprache.t("Halten …", "Hold …") : taste.text
            }
            MouseArea {
                id: tasteMaus
                anchors.fill: parent
                hoverEnabled: true
                onPressed: {
                    taste.forceActiveFocus();
                    taste.druecke();
                }
                onReleased: taste.lasse()
                onCanceled: taste.lasse()
            }
        }
        Taste {
            symbol: "lock"
            text: Sprache.t("Sperren", "Lock")
            tat: "sperren"
            visible: Einstellungen.wert("sperre.an", true)
        }
        Taste {
            symbol: "bedtime"
            text: Sprache.t("Schlafen", "Sleep")
            tat: "schlafen"
        }
        Taste {
            symbol: "logout"
            text: Sprache.t("Abmelden", "Log out")
            tat: "abmelden"
            halten: 700
        }
        Taste {
            symbol: "restart_alt"
            text: Sprache.t("Neustart", "Restart")
            tat: "neustart"
            halten: 900
        }
        Taste {
            symbol: "power_settings_new"
            text: Sprache.t("Ausschalten", "Shut down")
            tat: "ausschalten"
            halten: 900
        }
    }
    AndereSysteme {
        id: andere
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: reihe.bottom
        anchors.topMargin: 20
        width: implicitWidth
        height: implicitHeight
        aktiv: fenster.offen
        onGewaehlt: Flaechen.schliesse()
    }
}

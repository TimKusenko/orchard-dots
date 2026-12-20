import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// WLAN: Netz, Band, Adresse, Tempo und die nächsten Netze (auf niedrigen Bildschirmen eins weniger).
Item {
    id: wurzel

    readonly property var andere: Netz.netze.filter(n => !n.connected).slice(0, Quickshell.screens[0].height < 800 ? 2 : 3)
    // Auf dem Schreibtisch liegt die Karte immer da: gesucht wird nur, wenn eine Fläche offen ist.
    readonly property bool sucht: Flaechen.offen !== "" && Netz.wlanDa && Netz.wlanAn
    property bool _gezaehlt: false
    function _zaehle() {
        if (sucht !== _gezaehlt)
            Netz.suchende += sucht ? 1 : -1;
        _gezaehlt = sucht;
    }
    onSuchtChanged: _zaehle()
    Component.onCompleted: {
        Netz.zuschauer++;
        _zaehle();
    }
    Component.onDestruction: {
        Netz.zuschauer--;
        if (_gezaehlt)
            Netz.suchende--;
    }
    implicitHeight: spalte.implicitHeight + 28

    component Wert: Item {
        id: wert
        property string symbol
        property string text
        width: (spalte.width - 8) / 2
        height: 30
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Optik.beruehrt
        }
        Symbol {
            id: pfeil
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            name: wert.symbol
            groesse: 15
            color: Optik.akzent
        }
        Schrift {
            anchors.left: pfeil.right
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: wert.text
            groesse: Optik.klein + 1
            font.features: ({ tnum: 1 })
        }
    }

    Column {
        id: spalte
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 9
        Kartenkopf {
            width: parent.width
            symbol: Netz.symbol
            text: Netz.netz ? Netz.netz.name : Netz.kabel ? Sprache.t("Kabel", "Wired") : Sprache.t("WLAN", "Wi-Fi")
            zeile: !Netz.verbunden ? (!Netz.wlanDa ? Sprache.t("Nicht verbunden", "Not connected") : Netz.wlanAn ? Sprache.t("Nicht verbunden", "Not connected") : Sprache.t("Aus", "Off")) : Netz.kabel ? Sprache.t("Verbunden", "Connected") : [Math.round(Netz.netz.signalStrength * 100) + " %", Netz.band].filter(t => t !== "").join(" · ")
            an: Netz.wlanDa ? Netz.wlanAn : Netz.verbunden
            schalterDa: Netz.wlanDa
            onUmgeschaltet: neu => Netz.schalte(neu)
            onGewaehlt: Flaechen.oeffne("schnellzugriff", "wlan")
        }
        Row {
            visible: Netz.verbunden
            spacing: 8
            Wert {
                symbol: "arrow_downward"
                text: Netz.tempo(Netz.ab)
            }
            Wert {
                symbol: "arrow_upward"
                text: Netz.tempo(Netz.auf)
            }
        }
        Item {
            visible: Netz.adresse !== ""
            width: parent.width
            height: 16
            Schrift {
                text: Sprache.t("Adresse", "Address")
                leise: true
                groesse: Optik.klein
            }
            Schrift {
                anchors.right: parent.right
                text: Netz.adresse
                groesse: Optik.klein
            }
        }
        Schrift {
            visible: !Netz.wlanDa && !Netz.kabel || Netz.wlanDa && !Netz.wlanAn && !Netz.kabel
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
            text: Netz.wlanDa ? Sprache.t("Einschalten, um Netze in der Nähe zu sehen.", "Turn it on to see networks nearby.") : Sprache.t("Dieses Gerät hat kein WLAN, und kein Kabel steckt.", "This device has no Wi-Fi and no cable is plugged in.")
        }
        Rectangle {
            visible: wurzel.andere.length > 0
            width: parent.width
            height: 1
            color: Optik.linie
        }
        Column {
            visible: wurzel.andere.length > 0
            width: parent.width
            Repeater {
                model: ScriptModel {
                    values: wurzel.andere
                }
                Item {
                    id: netz
                    required property var modelData
                    width: parent.width
                    height: 26
                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: -7
                        anchors.rightMargin: -7
                        radius: height / 2
                        color: maus.containsMouse ? Optik.beruehrt : "transparent"
                    }
                    Symbol {
                        id: balken
                        anchors.verticalCenter: parent.verticalCenter
                        name: Netz.balken(netz.modelData.signalStrength)
                        groesse: 16
                        color: Optik.leise
                    }
                    Schrift {
                        anchors {
                            left: balken.right
                            right: schloss.left
                            leftMargin: 9
                            rightMargin: 6
                            verticalCenter: parent.verticalCenter
                        }
                        text: netz.modelData.name
                    }
                    Symbol {
                        id: schloss
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        name: netz.modelData.known ? "check" : Netz.offenesNetz(netz.modelData) ? "lock_open" : "lock"
                        groesse: 14
                        color: Optik.leise
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        // Bekannte gleich verbinden, bei den anderen fehlt noch das Passwort.
                        onClicked: netz.modelData.known ? netz.modelData.connect() : Flaechen.oeffne("schnellzugriff", "wlan")
                    }
                }
            }
        }
    }
}

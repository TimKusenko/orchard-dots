//@ pragma UseQApplication
//@ pragma AppId orchard-assistent
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.assistent

ShellRoot {
    AppFenster {
        id: fenster

        // Neben einem anderen Fenster ist es eng: dann klappt die Seitenleiste nur auf Knopfdruck auf.
        readonly property bool schmal: an && width < 600
        property bool offen: false
        property string bereich: "chat" // chat, lage, protokoll, anbieter, einrichten
        readonly property bool an: Einstellungen.wert("assistent.an", false)

        // Text von außen landet nur im Eingabefeld, gesendet wird er nie von selbst.
        // „vertraulich:" davor (z. B. aus Geschäft) legt ein Gespräch an, das nur lokale Anbieter bekommen.
        function nimm(text) {
            if (text.trim() === "")
                return;
            // Aus der Fläche der Oberfläche: dasselbe Gespräch hier weiterführen.
            const kennung = /^gespraech:([0-9a-f]{16})$/.exec(text);
            if (kennung) {
                zentrale.oeffne(kennung[1]);
                bereich = "chat";
                return;
            }
            const geheim = text.startsWith("vertraulich:");
            zentrale.neu();
            zentrale.vertraulich = geheim;
            chat.entwurf(geheim ? text.slice(12).trim() : text);
            bereich = "chat";
        }

        titel: Sprache.t("Assistent", "Assistant")
        onGerufen: arg => nimm(arg)
        Component.onCompleted: nimm(argument)

        // Andere Namen als die Eigenschaften der Seiten, sonst zeigt die Bindung im Loader auf sich selbst.
        Leitung {
            id: zentrale
            onNichtGesendet: text => chat.entwurf(text)
        }
        Seitenleiste {
            id: rand
            visible: fenster.an && (!fenster.schmal || fenster.offen)
            z: fenster.schmal ? 60 : 0
            width: 208
            height: parent.height
            leitung: zentrale
            rueckfrage: nachfrage
            bereich: fenster.bereich
            onGewaehlt: b => {
                fenster.bereich = b;
                fenster.offen = false;
            }
            onGespraechGewaehlt: {
                fenster.offen = false;
                fenster.bereich = "chat";
                chat.fokus();
            }
        }
        MouseArea {
            anchors.fill: parent
            z: 50
            visible: fenster.schmal && fenster.offen
            onClicked: fenster.offen = false
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.4)
            }
            Rectangle {
                x: 10
                y: 10
                width: rand.width - 10
                height: parent.height - 20
                radius: Optik.kartenRundung + 2
                color: Optik.grund
            }
        }
        Knopf {
            x: 8
            y: 12
            visible: fenster.schmal
            flach: true
            symbol: "menu"
            Accessible.name: Sprache.t("Gespräche und Seiten", "Conversations and pages")
            onGedrueckt: fenster.offen = true
        }
        Item {
            anchors {
                left: parent.left
                leftMargin: !fenster.an ? 0 : fenster.schmal ? 40 : rand.width
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }
            Start {
                anchors.fill: parent
                visible: !fenster.an
            }
            Chat {
                id: chat
                anchors.fill: parent
                visible: fenster.an && fenster.bereich === "chat"
                leitung: zentrale
                rueckfrage: nachfrage
            }
            Loader {
                anchors.fill: parent
                active: fenster.an && fenster.bereich === "einrichten"
                sourceComponent: Einrichtung {
                    leitung: zentrale
                    breite: 540
                    onFertig: {
                        fenster.bereich = "chat";
                        chat.fokus();
                    }
                }
            }
            Loader {
                anchors.fill: parent
                active: fenster.an && fenster.bereich === "lage"
                sourceComponent: Lage {
                    onFrage: text => fenster.nimm(text)
                }
            }
            Loader {
                anchors.fill: parent
                active: fenster.an && fenster.bereich === "protokoll"
                sourceComponent: Protokoll {}
            }
            Loader {
                anchors.fill: parent
                active: fenster.an && fenster.bereich === "anbieter"
                sourceComponent: Anbieter {
                    leitung: zentrale
                    rueckfrage: nachfrage
                    onEinrichten: fenster.bereich = "einrichten"
                }
            }
        }
        Rueckfrage {
            id: nachfrage
        }
        Freigabe {
            leitung: zentrale
        }
    }
}

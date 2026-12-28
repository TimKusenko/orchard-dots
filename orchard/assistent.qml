//@ pragma UseQApplication
//@ pragma AppId orchard-assistent
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.assistent

ShellRoot {
    AppFenster {
        id: fenster
        einstellungsSeite: "assistent" // „Einstellungen …“ im Programmmenü

        // Neben einem anderen Fenster ist es eng: dann klappt die Seitenleiste nur auf Knopfdruck auf.
        readonly property bool schmal: an && width < 600
        property bool offen: false
        property string bereich: "chat" // chat, lage, protokoll, agent, anbieter, einrichten
        readonly property bool an: Einstellungen.wert("assistent.an", false)

        // Text von außen landet nur im Eingabefeld, gesendet wird er nie von selbst.
        // „vertraulich:" davor (z. B. aus Geschäft) legt ein Gespräch an, das nur lokale Anbieter bekommen.
        function nimm(text) {
            if (text.trim() === "")
                return;
            // Vom Weckwort-Dienst: zuhören. Der Text kommt aus der eigenen Stimme, nicht von außen.
            if (text === "zuhoeren") {
                bereich = "chat";
                chat.zuhoeren(true);
                return;
            }
            // Aus der Fläche der Oberfläche: dasselbe Gespräch hier weiterführen.
            const kennung = /^gespraech:([0-9a-f]{16})$/.exec(text);
            if (kennung) {
                zentrale.oeffne(kennung[1]);
                bereich = "chat";
                return;
            }
            // „anhang:/pfad/bild.png" (z. B. aus Fotos oder Dateien): Datei kommt sichtbar über das Eingabefeld, gesendet wird nichts.
            if (text.startsWith("anhang:/")) {
                bereich = "chat";
                chat.haenge(text.slice(7).split("\n").filter(p => p.startsWith("/")).map(p => "file://" + encodeURI(p)));
                return;
            }
            const geheim = text.startsWith("vertraulich:");
            zentrale.neu();
            zentrale.vertraulich = geheim;
            chat.entwurf(geheim ? text.slice(12).trim() : text);
            bereich = "chat";
        }

        titel: Sprache.t("Assistent", "Assistant")
        menues: [{ id: "ablage", punkte: [
                    { id: "gespraech.anhaengen", de: "Dateien anhängen …", en: "Attach Files …", aus: !an || bereich !== "chat" },
                    { id: "gespraech.kopieren", de: "Gespräch als Markdown kopieren", en: "Copy Conversation as Markdown", aus: !chat.hatGespraech },
                    { id: "gespraech.sichern", de: "Gespräch sichern …", en: "Save Conversation …", aus: !chat.hatGespraech }] }]
        onMenuePunkt: id => {
            if (id === "gespraech.anhaengen")
                chat.waehleDateien();
            else if (id === "gespraech.kopieren")
                chat.kopiereGespraech();
            else if (id === "gespraech.sichern")
                chat.sichereGespraech();
        }
        // Gemeinsamer Rahmen: Gespräche in der Seitenleiste; während der Einrichtung ohne Leiste.
        eigeneLeiste: true
        leisteAus: !an || bereich === "einrichten" || schmal && !offen
        leisteUeber: schmal
        // Der Chat hat seine eigene Kopfzeile (Modellwahl); die anderen Seiten zeigen den Titel oben.
        werkzeugleiste: an && bereich !== "chat" && bereich !== "einrichten"
        seitenTitel: ({ lage: Sprache.t("Lage", "Status"), protokoll: Sprache.t("Protokoll", "Activity log"), anbieter: Sprache.t("Anbieter und Rechte", "Providers and permissions") })[bereich] ?? ""
        leiste: Seitenleiste {
            id: rand
            anchors.fill: parent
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
        onGerufen: arg => nimm(arg)
        Component.onCompleted: nimm(argument)

        // Andere Namen als die Eigenschaften der Seiten, sonst zeigt die Bindung im Loader auf sich selbst.
        Leitung {
            id: zentrale
            onNichtGesendet: text => chat.entwurf(text)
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
                leftMargin: fenster.an && fenster.schmal ? 40 : 0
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
                    abbrechbar: true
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
                active: fenster.an && fenster.bereich === "agent"
                sourceComponent: AgentSeite {}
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

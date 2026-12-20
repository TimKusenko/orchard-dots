import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Kopieren, Verschieben, Löschen …: immer eins nach dem anderen, mit Fortschritt und Abbrechen.
// neu({ befehl, auftrag, text, danach(ergebnisse) })
Rectangle {
    id: wurzel

    property var warten: []
    property var jetzt: null
    property var stand: null
    property var _konflikte: []
    property var _probleme: []
    property var _ergebnisse: []
    readonly property bool laeuft: jetzt !== null
    readonly property real anteil: !stand ? 0 : stand.gesamt > 0 ? stand.bytes / stand.gesamt : stand.dateienGesamt > 0 ? stand.dateien / stand.dateienGesamt : 0
    property bool _sichtbar: false
    signal konflikte(var auftrag, var liste)
    signal meldung(string text, bool schlimm)
    signal erledigt

    function neu(a) {
        warten.push(a);
        warten = warten.slice();
        _naechster();
    }
    function _naechster() {
        if (jetzt !== null || warten.length === 0)
            return;
        jetzt = warten[0];
        warten = warten.slice(1);
        stand = null;
        _konflikte = [];
        _probleme = [];
        _ergebnisse = [];
        spaeter.restart();
        ruf.rufe(["orchard-dateien", jetzt.befehl, "-"], Pfad.json(jetzt.auftrag));
    }

    visible: laeuft && _sichtbar
    height: 62
    color: Optik.dunkel ? "#24262c" : "#ffffff"
    radius: Math.min(16, Optik.rundung)
    border.width: 1
    border.color: Optik.linie

    // Was in einem Augenblick fertig ist, blinkt nicht erst auf.
    Timer {
        id: spaeter
        interval: 350
        onTriggered: wurzel._sichtbar = true
    }
    Ruf {
        id: ruf
        onZeile: o => {
            if (o.fortschritt)
                wurzel.stand = o.fortschritt;
            else if (o.konflikt)
                wurzel._konflikte.push(o.konflikt);
            else if (o.problem)
                wurzel._probleme.push(Pfad.zeige(Pfad.name(o.problem.pfad)) + ": " + Sprache.t(o.problem.de, o.problem.en));
            else if (o.ergebnis)
                wurzel._ergebnisse.push(o.ergebnis);
            else if (o.hinweis)
                wurzel.meldung(Sprache.t(o.hinweis.de, o.hinweis.en), false);
        }
        onFertig: (code, meldung) => {
            const a = wurzel.jetzt, k = wurzel._konflikte, e = wurzel._ergebnisse, p = wurzel._probleme;
            spaeter.stop();
            wurzel._sichtbar = false;
            wurzel.jetzt = null;
            if (code !== 0) {
                const mehr = p.length > 4 ? "\n…" : "";
                wurzel.meldung([meldung || Sprache.t("Das hat nicht geklappt.", "That did not work."), ...p.slice(0, 4)].join("\n") + mehr, true);
            }
            a.danach?.(e, code === 0);
            wurzel.erledigt();
            if (k.length > 0)
                wurzel.konflikte(a, k);
            wurzel._naechster();
        }
    }

    Schrift {
        id: zeile
        anchors {
            left: parent.left
            right: halt.left
            top: parent.top
            leftMargin: 16
            rightMargin: 10
            topMargin: 9
        }
        text: (wurzel.jetzt?.text ?? "") + (wurzel.stand?.name ? "  ·  " + Pfad.zeige(wurzel.stand.name) : "") + (wurzel.warten.length > 0 ? "  ·  " + Sprache.t("%1 warten", "%1 waiting").arg(wurzel.warten.length) : "")
        elide: Text.ElideMiddle
    }
    Rectangle {
        anchors {
            left: zeile.left
            right: zeile.right
            bottom: parent.bottom
            bottomMargin: 14
        }
        height: 6
        radius: 3
        color: Optik.erhoben
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, wurzel.anteil))
            height: parent.height
            radius: 3
            color: Optik.akzent
        }
    }
    Schrift {
        anchors {
            right: zeile.right
            top: zeile.bottom
            topMargin: 1
        }
        visible: (wurzel.stand?.gesamt ?? 0) > 0
        leise: true
        groesse: Optik.klein - 1
        text: Pfad.groesse(wurzel.stand?.bytes ?? 0, Sprache.gebiet) + " / " + Pfad.groesse(wurzel.stand?.gesamt ?? 0, Sprache.gebiet)
    }
    Knopf {
        id: halt
        anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        symbol: "close"
        Accessible.name: Sprache.t("Abbrechen", "Cancel")
        onGedrueckt: ruf.abbrechen()
    }
}

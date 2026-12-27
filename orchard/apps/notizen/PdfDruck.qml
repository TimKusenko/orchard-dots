import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// PDF-Export ohne fremde Werkzeuge: die Notiz wird unsichtbar (links außerhalb des Fensters) auf
// A4-Papier gesetzt, an Zeilengrenzen in Seiten geteilt und Seite für Seite als Bild aufgenommen;
// orchard-notizen fügt die Bilder zu einer PDF zusammen.
Item {
    id: druck

    property bool laeuft: false
    property string ziel: ""
    property string name: ""
    property bool drucken: false // statt speichern an den Drucker
    property var _oben: [] // Anfang jeder Seite im Text (px)
    property int _seite: -1
    property var _bilder: []
    readonly property int rand: 60
    readonly property int innenH: height - 2 * rand - 24
    signal fertig(string pfad)
    signal fehler(string text)

    x: -width - 400 // außerhalb des Fensters: aufgenommen wird trotzdem
    width: 794 // A4 bei 96 dpi
    height: 1123
    visible: laeuft

    function los(text, notizPfad, titel, ordner) {
        if (laeuft)
            return;
        ziel = ordner;
        name = titel;
        _bilder = [];
        _seite = -1;
        laeuft = true;
        ed.notizPfad = notizPfad;
        ed.setze(text);
        warten.start();
    }
    function _teile() {
        const ganz = ed.flaeche.contentHeight;
        const l = [0];
        while (l[l.length - 1] + innenH < ganz && l.length < 400) {
            const t = l[l.length - 1], y = t + innenH;
            const r = ed.flaeche.positionToRectangle(ed.flaeche.positionAt(20, y));
            l.push(r.y > t + innenH / 3 && r.y <= y ? r.y : y);
        }
        _oben = l;
    }
    function _zeige(i) {
        _seite = i;
        fenster.oben = _oben[i];
        fenster.height = Math.min(innenH, (i + 1 < _oben.length ? _oben[i + 1] : ed.flaeche.contentHeight) - _oben[i]);
        aufnahme.start();
    }

    Timer {
        id: warten // Bilder und Layout fertig werden lassen
        interval: 500
        onTriggered: {
            druck._teile();
            druck._zeige(0);
        }
    }
    Timer {
        id: aufnahme
        interval: 80
        onTriggered: {
            const ort = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/orchard-notizen-seite-" + Date.now() + "-" + druck._seite + ".jpg";
            const ok = papier.grabToImage(r => {
                if (!r.saveToFile(ort)) {
                    druck.laeuft = false;
                    druck.fehler(Sprache.t("Die Seite ließ sich nicht aufnehmen.", "The page could not be captured."));
                    return;
                }
                druck._bilder = druck._bilder.concat([ort]);
                if (druck._seite + 1 < druck._oben.length)
                    druck._zeige(druck._seite + 1);
                else
                    bauer.rufe(["orchard-notizen", "pdf", "-"], JSON.stringify({ seiten: druck._bilder, ziel: druck.ziel, name: druck.name, drucken: druck.drucken }));
            }, Qt.size(druck.width * 2, druck.height * 2));
            if (!ok) {
                druck.laeuft = false;
                druck.fehler(Sprache.t("Die Seite ließ sich nicht aufnehmen.", "The page could not be captured."));
            }
        }
    }
    Ruf {
        id: bauer
        onZeile: o => {
            druck.laeuft = false;
            if (o.pfad)
                druck.fertig(o.pfad);
            else if (o.fehler)
                druck.fehler(Sprache.deutsch ? o.fehler : o.error);
        }
        onFertig: (code, m) => {
            if (code !== 0 && druck.laeuft) {
                druck.laeuft = false;
                druck.fehler(m);
            }
        }
    }

    Rectangle {
        id: papier
        anchors.fill: parent
        color: "white"
        Item {
            id: fenster
            property real oben: 0
            x: druck.rand
            y: druck.rand
            width: parent.width - 2 * druck.rand
            height: druck.innenH
            clip: true
            Editor {
                id: ed
                y: -fenster.oben
                width: parent.width
                druck: true
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            visible: druck._oben.length > 1
            text: (druck._seite + 1) + " / " + druck._oben.length
            color: Qt.rgba(0, 0, 0, 0.45)
            font.family: Optik.schrift
            font.pixelSize: 11
        }
    }
}

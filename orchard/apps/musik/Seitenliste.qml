import QtQuick

// Lange Listen seitenweise: nur was man sieht, wird beim Dienst geholt.
// Delegaten lesen zeile(index) und hängen an v, damit sie sich nach dem Laden erneuern.
QtObject {
    id: wurzel

    property string befehl: "liste"
    property var args: ({})
    property int anzahl: 0
    property int v: 0
    property bool geladen: false
    readonly property int seite: 100
    property var _seiten: ({})
    property var _unterwegs: ({})

    function neu() {
        _seiten = {};
        _unterwegs = {};
        _hole(0);
    }
    function zeile(i) {
        const s = Math.floor(i / seite);
        const t = _seiten[s];
        if (t === undefined) {
            _hole(s);
            return null;
        }
        return t[i - s * seite] ?? null;
    }
    function _hole(s) {
        if (_unterwegs[s])
            return;
        _unterwegs[s] = true;
        const a = Object.assign({}, args, { von: s * seite, anzahl: seite });
        Bibliothek.rufe(befehl, a, o => {
            delete _unterwegs[s];
            if (o.fehler !== undefined)
                return;
            _seiten[s] = o.zeilen ?? [];
            anzahl = o.gesamt ?? 0;
            geladen = true;
            v++;
        });
    }
    onArgsChanged: neu()
    property Connections _c: Connections {
        target: Bibliothek
        function onVersionChanged() {
            wurzel.neu();
        }
        function onBereitChanged() {
            wurzel.neu();
        }
    }
    Component.onCompleted: if (Bibliothek.bereit)
        neu()
}

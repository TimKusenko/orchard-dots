import QtQuick
import Quickshell.Io
import "Zeilen.js" as Zeilen

// Die offene Notiz auf der Platte. Ändert jemand draußen die Datei, meldet die Überwachung das;
// mit eigenen ungespeicherten Änderungen wird es ein Konflikt, und nichts wird überschrieben.
// Geschrieben wird atomar und sofort (auch beim Schließen des Fensters).
Item {
    id: wurzel

    property string pfad: ""
    property string basis: "" // Inhalt der Datei, wie wir ihn zuletzt gelesen oder geschrieben haben
    property string draussen: "" // zuletzt draußen gesehener Inhalt
    property bool konflikt: false
    property bool nurLesen: false // kein gültiges UTF-8: lieber nicht anfassen
    signal vonAussen(string text)

    // Öffnet die Datei und gibt den Text für die Schreibfläche zurück.
    function oeffne(p) {
        konflikt = false;
        pfad = p;
        f.path = "";
        f.path = p; // ein neuer Pfad lädt sofort (blockLoading)
        basis = f.text();
        draussen = basis;
        nurLesen = basis.includes("\ufffd");
        return Zeilen.zumZeigen(basis);
    }
    function schliesse() {
        pfad = "";
        f.path = "";
        basis = "";
        draussen = "";
        konflikt = false;
    }
    // true = gespeichert. zwingen: trotz Konflikt (die andere Fassung ist vorher als Kopie gesichert).
    function speichere(text, zwingen) {
        if (pfad === "" || nurLesen || konflikt && !zwingen)
            return false;
        // Die Überwachung meldet sich etwas später; deshalb unmittelbar vorher frisch lesen.
        pruefer.path = "";
        pruefer.path = pfad;
        const jetzt = pruefer.text();
        pruefer.path = "";
        if (!zwingen && jetzt !== basis) {
            draussen = jetzt;
            konflikt = true;
            return false;
        }
        const vorlage = zwingen ? draussen : basis;
        const roh = Zeilen.zurDatei(vorlage, text);
        if (roh !== vorlage || zwingen)
            f.setText(roh);
        basis = roh;
        draussen = roh;
        konflikt = false;
        return true;
    }
    function aufPlatte() {
        return Zeilen.zumZeigen(draussen);
    }

    FileView {
        id: pruefer
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: f
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (wurzel.pfad === "" || text() === wurzel.basis)
                return;
            wurzel.draussen = text();
            wurzel.vonAussen(Zeilen.zumZeigen(wurzel.draussen));
        }
        onSaveFailed: wurzel.konflikt = true
    }
}

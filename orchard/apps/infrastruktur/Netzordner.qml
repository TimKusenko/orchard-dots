import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam as Gemeinsam

// Netzspeicher als Ordner, dazu Offline-Kopien.
Item {
    id: wurzel

    property var ordner: []
    property bool geladen: false
    property string kopiert: "" // Kennung, deren Kopie gerade von hier aus läuft
    property var fortschritt: null
    property var _neu: []

    function lade() {
        if (!liste.laeuft) {
            _neu = [];
            liste.rufe(["orchard-infra", "ordner"]);
        }
    }
    function schalte(o, an) {
        schalter.rufe(["orchard-infra", "ordner-schalte", o.id, an ? "1" : "0"]);
    }
    function frischeAuf(o, ja) {
        fortschritt = null;
        kopiert = o.id;
        kopie.rufe(["orchard-infra", "offline", o.id].concat(ja ? ["--ja"] : []));
    }
    onVisibleChanged: if (visible)
        lade()
    Component.onCompleted: if (visible)
        lade()

    Timer {
        // Nur solange sich etwas ändert, öfter nachsehen; sonst gemächlich und nur, wenn die Seite offen ist.
        interval: schalter.laeuft || wurzel.ordner.some(o => o.an && !o.eingehaengt) ? 2000 : 10000
        running: wurzel.visible && wurzel.ordner.some(o => o.an)
        repeat: true
        onTriggered: wurzel.lade()
    }
    Ruf {
        id: liste
        onZeile: o => wurzel._neu.push(o)
        onFertig: (code, m) => {
            if (code === 0) {
                if (JSON.stringify(wurzel._neu) !== JSON.stringify(wurzel.ordner))
                    wurzel.ordner = wurzel._neu;
            } else
                Infra.melde(m);
            wurzel.geladen = true;
        }
    }
    Ruf {
        id: schalter
        onFertig: (code, m) => {
            if (code !== 0)
                Infra.melde(m);
            wurzel.lade();
        }
    }
    Ruf {
        id: kopie
        onZeile: o => {
            if (o.bytes !== undefined)
                wurzel.fortschritt = o;
        }
        onFertig: (code, m) => {
            wurzel.kopiert = "";
            wurzel.fortschritt = null;
            if (code === 0)
                Infra.melde(Sprache.t("Die Offline-Kopie ist aktuell.", "The offline copy is up to date."), true);
            else
                Infra.melde(m);
            wurzel.lade();
        }
    }

    Kopf {
        id: kopf
        x: 24
        y: 0
        width: parent.width - 48
        titel: Sprache.t("Netzordner", "Network folders")
        zusatz: Sprache.t("Liegen unter ~/Netz wie normale Ordner. Ist der Netzspeicher aus, verschwinden sie so lange.", "Found in ~/Netz like normal folders. While the storage is off they disappear.")
        Knopf {
            symbol: "add"
            text: Sprache.t("Netzordner", "Network folder")
            aktiv: true
            onGedrueckt: form.oeffne(null)
        }
    }
    ListView {
        id: sicht
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 12
        }
        clip: true
        spacing: 12
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: wurzel.ordner.length
        delegate: Karte {
            id: k
            required property int index
            readonly property var o: wurzel.ordner[index] ?? ({ offline: [], kopie: {} })
            readonly property bool laeuft: wurzel.kopiert === o.id && kopie.laeuft
            width: ListView.view.width - 14
            height: spalte.implicitHeight + 28
            ColumnLayout {
                id: spalte
                x: 14
                y: 14
                width: parent.width - 28
                spacing: 10
                RowLayout {
                    spacing: 11
                    Symbol {
                        name: "folder_shared"
                        groesse: 24
                        color: k.o.eingehaengt ? Optik.akzent : Optik.leise
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Schrift {
                            Layout.fillWidth: true
                            text: k.o.name ?? ""
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            Layout.fillWidth: true
                            leise: true
                            groesse: Optik.klein
                            text: ({ smb: "SMB", sftp: "SFTP", webdav: "WebDAV", nfs: "NFS" })[k.o.art] + " · " + (k.o.url || [k.o.host, k.o.pfad].filter(t => t).join("/"))
                        }
                    }
                    Schrift {
                        text: !k.o.an ? Sprache.t("Aus", "Off") : k.o.eingehaengt ? Sprache.t("Verbunden", "Connected") : k.o.hinweis ? Sprache.t("Fehler", "Error") : Sprache.t("Wartet auf den Speicher", "Waiting for the storage")
                        color: k.o.eingehaengt ? Optik.gut : k.o.an && k.o.hinweis ? Optik.warnung : Optik.leise
                        groesse: Optik.klein
                    }
                    Schalter {
                        an: k.o.an === true
                        enabled: !schalter.laeuft
                        name: k.o.name ?? ""
                        onUmgeschaltet: neu => wurzel.schalte(k.o, neu)
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    visible: text !== "" && k.o.an === true
                    text: Sprache.t(k.o.hinweis ?? "", k.o.note ?? "")
                    color: Optik.warnung
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Schrift {
                    Layout.fillWidth: true
                    visible: (k.o.offen ?? 0) > 0 && !k.o.eingehaengt
                    text: k.o.offen + Sprache.t(k.o.offen === 1 ? " geänderte Datei wartet noch auf die Übertragung. Sie geht raus, sobald der Netzordner wieder verbunden ist." : " geänderte Dateien warten noch auf die Übertragung. Sie gehen raus, sobald der Netzordner wieder verbunden ist.", k.o.offen === 1 ? " changed file is still waiting. It is sent as soon as the folder is connected again." : " changed files are still waiting. They are sent as soon as the folder is connected again.")
                    color: Optik.warnung
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Optik.linie
                }
                RowLayout {
                    visible: (k.o.offline ?? []).length > 0
                    spacing: 11
                    Symbol {
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 2
                        Layout.preferredWidth: 24
                        name: "offline_pin"
                        groesse: 20
                        color: (k.o.kopie?.fehler ?? "") !== "" ? Optik.warnung : Optik.akzent
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Schrift {
                            Layout.fillWidth: true
                            text: Sprache.t("Offline: ", "Offline: ") + (k.o.offline ?? []).join(", ")
                        }
                        Schrift {
                            Layout.fillWidth: true
                            leise: true
                            groesse: Optik.klein
                            wrapMode: Text.Wrap
                            text: {
                                const f = wurzel.fortschritt;
                                if (k.laeuft)
                                    return f ? f.ordner + " (" + f.nr + Sprache.t(" von ", " of ") + f.von + "): " + System.menge(f.bytes) + Sprache.t(" von ", " of ") + System.menge(f.bytes_gesamt) : Sprache.t("Vergleicht …", "Comparing …");
                                return Sprache.t("Stand: ", "State: ") + Infra.vor(k.o.kopie?.zeit ?? 0);
                            }
                        }
                        Schrift {
                            Layout.fillWidth: true
                            visible: text !== "" && !k.laeuft
                            text: Sprache.t(k.o.kopie?.fehler ?? "", k.o.kopie?.error ?? "")
                            color: Optik.warnung
                            groesse: Optik.klein
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Knopf {
                        visible: k.o.eingehaengt === true
                        symbol: "folder_open"
                        text: Sprache.t("Öffnen", "Open")
                        onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", k.o.ort])
                    }
                    Knopf {
                        visible: (k.o.offline ?? []).length > 0 && !k.laeuft
                        enabled: !kopie.laeuft
                        symbol: "sync"
                        text: Sprache.t("Kopie auffrischen", "Refresh copy")
                        onGedrueckt: k.o.kopie?.viele ? Infra.rueckfrage.frage(Sprache.t("Wirklich angleichen?", "Really bring it in line?"), Sprache.t("Auf dem Netzspeicher fehlen viele Dateien, die in deiner Offline-Kopie liegen. Wenn du fortfährst, verschwinden sie aus der Kopie. Gelöscht wird nichts: Sie kommen nach ~/Netz-Offline/.aufbewahrt.", "Many files of your offline copy are missing on the storage. If you continue they leave the copy. Nothing is deleted: they go to ~/Netz-Offline/.aufbewahrt."), Sprache.t("Angleichen", "Continue"), true, () => wurzel.frischeAuf(k.o, true)) : wurzel.frischeAuf(k.o, false)
                    }
                    Knopf {
                        visible: k.laeuft
                        symbol: "stop"
                        text: Sprache.t("Anhalten", "Stop")
                        onGedrueckt: kopie.abbrechen()
                    }
                    Knopf {
                        visible: (k.o.kopie?.zeit ?? 0) > 0
                        symbol: "folder_special"
                        text: Sprache.t("Kopie öffnen", "Open copy")
                        onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", k.o.kopie_ort])
                    }
                    Knopf {
                        symbol: "offline_pin"
                        text: Sprache.t("Offline verfügbar …", "Available offline …")
                        onGedrueckt: offline.oeffne(k.o)
                    }
                    Knopf {
                        symbol: "edit"
                        text: Sprache.t("Bearbeiten", "Edit")
                        onGedrueckt: form.oeffne(k.o)
                    }
                }
            }
        }
    }
    Gemeinsam.Leer {
        anchors.centerIn: parent
        visible: wurzel.geladen && wurzel.ordner.length === 0
        symbol: "folder_shared"
        titel: Sprache.t("Noch kein Netzordner", "No network folder yet")
        text: Sprache.t("Trag deinen Netzspeicher (NAS) oder einen Server ein, dann erscheint er im Dateimanager.", "Add your storage (NAS) or a server and it appears in the file manager.")
        knopf: Sprache.t("Netzordner hinzufügen", "Add network folder")
        knopfSymbol: "add"
        onGedrueckt: form.oeffne(null)
    }
    OrdnerForm {
        id: form
        onFertig: wurzel.lade()
    }
    OfflineWahl {
        id: offline
        onFertig: wurzel.lade()
    }
}

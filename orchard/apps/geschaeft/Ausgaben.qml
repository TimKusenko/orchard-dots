import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    property bool form: false
    property var a: null
    property var d: null

    function zeige(id) {
        form = false;
        lade(id);
    }
    function lade(id) {
        Geschaeft.hole("ausgaben", {}, o => {
            wurzel.d = o;
            const a = id > 0 ? o.ausgaben.find(x => x.id === id) : null;
            if (a)
                wurzel.bearbeite(a);
        });
    }
    function neu() {
        bearbeite(null);
    }
    function bearbeite(a) {
        wurzel.a = a;
        wurzel.form = true;
    }
    onVisibleChanged: if (visible)
        lade(0)
    Component.onCompleted: lade(0)
    Connections {
        target: Geschaeft
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade(0);
        }
    }

    // Ausgewähltes Jahr („alle“ = alles) und die Summen je Kategorie darin.
    readonly property var jahre: [...new Set((d?.ausgaben ?? []).map(x => x.datum.slice(0, 4)))].sort().reverse().slice(0, 4)
    readonly property var gezeigt: (d?.ausgaben ?? []).filter(x => liste.wahl === "alle" || x.datum.startsWith(liste.wahl))
    readonly property var kategorien: {
        const je = {};
        for (const x of gezeigt) {
            const k = x.kategorie || Sprache.t("Ohne Kategorie", "No category");
            je[k] = (je[k] ?? 0) + x.brutto_cent;
        }
        const l = Object.keys(je).map(k => [k, je[k]]).sort((a, b) => b[1] - a[1]);
        return l.length > 6 ? l.slice(0, 5).concat([[Sprache.t("Weitere", "Other"), l.slice(5).reduce((s, x) => s + x[1], 0)]]) : l;
    }
    Liste {
        id: liste
        visible: !wurzel.form
        filter: wurzel.jahre.length > 1 ? wurzel.jahre.map(j => [j, j, j]).concat([["alle", "Alle", "All"]]) : []
        unten: wurzel.gezeigt.length > 0 ? (wurzel.gezeigt.length === 1 ? Sprache.t("1 Ausgabe", "1 expense") : Sprache.t("%1 Ausgaben", "%1 expenses").arg(wurzel.gezeigt.length)) + " · " + Geschaeft.geld(wurzel.gezeigt.reduce((s, x) => s + x.brutto_cent, 0)) : ""
        kopfzeile: Item {
            width: ListView.view.width
            height: wurzel.kategorien.length > 1 ? karte.height + 10 : 0
            visible: wurzel.kategorien.length > 1
            Karte {
                id: karte
                width: parent.width
                height: spalte.implicitHeight + 26
                Column {
                    id: spalte
                    x: 16
                    y: 13
                    width: parent.width - 32
                    spacing: 8
                    Schrift {
                        text: Sprache.t("Nach Kategorie", "By category")
                        stufe: "abschnitt"
                    }
                    Repeater {
                        model: wurzel.kategorien
                        Item {
                            required property var modelData
                            width: spalte.width
                            height: 20
                            Schrift {
                                id: kname
                                width: 150
                                anchors.verticalCenter: parent.verticalCenter
                                text: parent.modelData[0]
                                stufe: "klein"
                                leise: false
                            }
                            Rectangle {
                                x: 160
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(4, (parent.width - 160 - 110) * parent.modelData[1] / Math.max(1, wurzel.kategorien[0][1]))
                                height: 8
                                radius: 4
                                color: Optik.akzent
                                opacity: 0.75
                            }
                            Schrift {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: Geschaeft.geld(parent.modelData[1])
                                stufe: "klein"
                                leise: false
                                font.features: ({ tnum: 1 })
                            }
                        }
                    }
                }
            }
        }
        titel: Sprache.t("Ausgaben", "Expenses")
        geladen: wurzel.d !== null
        leerSymbol: "shopping_bag"
        leer: Sprache.t("Noch keine Ausgaben.", "No expenses yet.")
        leerKnopf: Sprache.t("Ausgabe erfassen", "Add an expense")
        onLeerGewaehlt: wurzel.bearbeite(null)
        aktionen: Knopf {
            symbol: "add"
            text: Sprache.t("Neue Ausgabe", "New expense")
            aktiv: true
            onGedrueckt: wurzel.bearbeite(null)
        }
        model: wurzel.gezeigt
        delegate: Zeile {
            required property var modelData
            width: ListView.view.width
            symbol: modelData.datei ? "attach_file" : "shopping_bag"
            titel: modelData.text
            text: [Geschaeft.tag(modelData.datum), modelData.lieferant, modelData.kategorie].filter(t => t !== "").join(" · ")
            wert: Geschaeft.geld(modelData.brutto_cent)
            neben: modelData.vorsteuer_cent ? Sprache.t("Vorsteuer ", "input tax ") + Geschaeft.geld(modelData.vorsteuer_cent) : ""
            onGewaehlt: wurzel.bearbeite(modelData)
        }
    }
    Loader {
        anchors.fill: parent
        active: wurzel.form
        sourceComponent: Blatt {
            id: blatt
            readonly property var a: wurzel.a ?? ({})
            property string quelle: ""
            titel: wurzel.a ? Sprache.t("Ausgabe", "Expense") : Sprache.t("Neue Ausgabe", "New expense")
            zurueck: true
            onZurueckGewaehlt: wurzel.form = false
            aktionen: [
                Knopf {
                    visible: wurzel.a !== null
                    symbol: "delete"
                    Accessible.name: Sprache.t("Ausgabe löschen", "Delete expense")
                    onGedrueckt: Geschaeft.frage(Sprache.t("Ausgabe löschen?", "Delete expense?"), Sprache.t("Sie verschwindet aus Liste und Summen. Die Belegdatei und ein Vermerk im Export bleiben erhalten, weil du Belege aufbewahren musst.", "It disappears from the list and totals. The receipt file and a note in the export are kept, because receipts must be retained."), Sprache.t("Löschen", "Delete"), true, () => Geschaeft.tue("ausgabe-loeschen", { id: blatt.a.id }, () => wurzel.form = false))
                },
                Knopf {
                    text: Sprache.t("Speichern", "Save")
                    aktiv: true
                    enabled: !Geschaeft.schreibt
                    onGedrueckt: Geschaeft.tue("ausgabe-speichern", {
                        ausgabe: { id: blatt.a.id ?? null, datum: am.text, text: was.text, lieferant: wo.text, kategorie: kategorie.text, brutto: brutto.text, vorsteuer: vorsteuer.text, quelle: blatt.quelle }
                    }, () => wurzel.form = false)
                }
            ]
            RowLayout {
                spacing: 12
                Datumsfeld {
                    id: am
                    leerErlaubt: false
                    Layout.maximumWidth: 150
                    titel: Sprache.t("Datum", "Date")
                    text: blatt.a.datum ? Geschaeft.tag(blatt.a.datum) : Geschaeft.heute()
                }
                Feld {
                    id: was
                    titel: Sprache.t("Wofür", "What for")
                    text: blatt.a.text ?? ""
                }
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: wo
                    titel: Sprache.t("Bezahlt an", "Paid to")
                    text: blatt.a.lieferant ?? ""
                }
                Feld {
                    id: kategorie
                    titel: Sprache.t("Kategorie", "Category")
                    text: blatt.a.kategorie ?? ""
                }
            }
            Flow {
                Layout.fillWidth: true
                visible: (wurzel.d?.kategorien.length ?? 0) > 0
                spacing: 6
                Repeater {
                    model: (wurzel.d?.kategorien ?? []).slice(0, 12)
                    Knopf {
                        required property string modelData
                        implicitHeight: 28
                        text: modelData
                        aktiv: kategorie.text === modelData
                        onGedrueckt: kategorie.text = modelData
                    }
                }
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: brutto
                    titel: Sprache.t("Betrag (was du bezahlt hast)", "Amount (what you paid)")
                    hinweis: "0,00"
                    rechts: true
                    text: blatt.a.brutto ?? ""
                }
                Feld {
                    id: vorsteuer
                    visible: !(wurzel.d?.kleinunternehmer ?? false)
                    titel: Sprache.t("Darin Vorsteuer", "Input tax included")
                    hinweis: "0,00"
                    rechts: true
                    text: blatt.a.vorsteuer ?? ""
                }
                Repeater {
                    model: vorsteuer.visible ? [19, 7] : []
                    Knopf {
                        required property int modelData
                        Layout.alignment: Qt.AlignBottom
                        implicitHeight: 36
                        text: modelData + " %"
                        Accessible.description: Sprache.t("Vorsteuer ausrechnen", "Calculate input tax")
                        onGedrueckt: Geschaeft.hole("vorsteuer", { brutto: brutto.text, satz: modelData }, o => vorsteuer.text = o.vorsteuer)
                    }
                }
            }
            Abschnitt {
                titel: Sprache.t("Beleg", "Receipt")
                Schrift {
                    Layout.fillWidth: true
                    text: blatt.quelle !== "" ? decodeURIComponent(blatt.quelle.replace(/^.*\//, "")) : blatt.a.datei ? blatt.a.datei : Sprache.t("Datei hierher ziehen oder auswählen. Orchard legt eine Kopie ab.", "Drop a file here or choose one. Orchard keeps a copy.")
                    leise: blatt.quelle === "" && !blatt.a.datei
                    wrapMode: Text.Wrap
                }
                Row {
                    spacing: 8
                    Knopf {
                        symbol: "attach_file"
                        text: Sprache.t("Datei auswählen", "Choose file")
                        onGedrueckt: datei.open()
                    }
                    Knopf {
                        visible: !!blatt.a.datei
                        symbol: "open_in_new"
                        text: Sprache.t("Öffnen", "Open")
                        onGedrueckt: Geschaeft.hole("ausgabe-oeffnen", { id: blatt.a.id })
                    }
                }
                DropArea {
                    parent: blatt
                    anchors.fill: parent
                    keys: ["text/uri-list"]
                    onDropped: drop => {
                        if (drop.hasUrls && drop.urls.length > 0)
                            blatt.quelle = String(drop.urls[0]);
                    }
                }
            }
            FileDialog {
                id: datei
                title: Sprache.t("Beleg auswählen", "Choose receipt")
                nameFilters: [Sprache.t("Belege", "Receipts") + " (*.pdf *.jpg *.jpeg *.png *.webp *.xml)", Sprache.t("Alle Dateien", "All files") + " (*)"]
                onAccepted: blatt.quelle = String(selectedFile)
            }
        }
    }
}

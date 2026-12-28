import QtQuick
import QtQuick.Dialogs
import Quickshell
import qs.dienste
import qs.bausteine

// Eigenes Fenster zum Schreiben (so bleibt die Liste daneben lesbar). Entwürfe sichern sich von selbst
// ein paar Sekunden nach der letzten Änderung und beim Schließen. Strg+Enter sendet.
FloatingWindow {
    id: wurzel

    property var mail
    property var vorlage: ({})
    property int entwurf: vorlage.id ?? 0
    property string konto: vorlage.konto || (mail.ansicht.konto !== "" ? mail.ansicht.konto : (mail.konten[0]?.id ?? ""))
    property var anhaenge: vorlage.anhaenge ?? []
    property bool sendet: false
    property bool gesendet: false
    property bool geaendert: false
    property string fehler: ""
    property bool kopie: (vorlage.cc ?? "") !== "" || (vorlage.bcc ?? "") !== ""
    readonly property var kontoDaten: mail.konten.find(k => k.id === konto) ?? null
    // „formatiert“: die Leiste setzt eine kleine Auszeichnung (**fett**, *kursiv*, - Liste, [Text](Link), > Zitat);
    // orchard-mail macht daraus Text + eigenes, sicheres HTML. „text“: nur Text.
    property string format: (vorlage.bezug ?? {}).format ?? Einstellungen.wert("mail.format", "formatiert")
    readonly property bool formatiert: format === "formatiert"

    title: betreff.text !== "" ? betreff.text : Sprache.t("Neue E-Mail", "New Email")
    implicitWidth: 680
    implicitHeight: 600
    minimumSize: Qt.size(480, 380)
    color: "transparent"
    visible: true

    function signatur() {
        const s = (kontoDaten && kontoDaten.signatur) || Einstellungen.wert("mail.signatur", "");
        return s ? "\n\n-- \n" + s : "";
    }
    Component.onCompleted: {
        an.text = vorlage.an ?? "";
        cc.text = vorlage.cc ?? "";
        bcc.text = vorlage.bcc ?? "";
        betreff.text = vorlage.betreff ?? "";
        // Neue Mail und Antwort: Unterschrift über dem Zitat; ein Entwurf hat sie schon.
        // „eingabe“: schon Geschriebenes aus der Schnellantwort, steht über der Unterschrift.
        koerper.text = vorlage.id ? (vorlage.text ?? "") : (vorlage.eingabe ?? "") + (vorlage.text !== undefined ? signatur() + vorlage.text : signatur());
        geaendert = (vorlage.eingabe ?? "") !== ""; // sonst ginge das Mitgebrachte beim Schließen verloren
        (an.text === "" ? an.feld : koerper).forceActiveFocus();
        koerper.cursorPosition = (vorlage.eingabe ?? "").length;
    }
    function aenderung() {
        geaendert = true;
        sichernSpaeter.restart();
    }
    function daten() {
        return { konto: konto, an: an.text, cc: cc.text, bcc: bcc.text, betreff: betreff.text, text: koerper.text, anhaenge: anhaenge, format: format, bezug: Object.assign({}, vorlage.bezug ?? {}, { format: format }) };
    }
    function sichern() {
        if (gesendet || (!geaendert && entwurf === 0))
            return;
        if (an.text === "" && betreff.text === "" && koerper.text.trim() === signatur().trim() && anhaenge.length === 0)
            return;
        geaendert = false;
        mail.dienst.frage("entwurf_sichern", Object.assign(daten(), { id: entwurf }), o => {
            if (o.id)
                wurzel.entwurf = o.id;
        });
    }
    function senden() {
        if (sendet)
            return;
        fehler = "";
        if (betreff.text.trim() === "" && !leerFrage.gefragt) {
            leerFrage.gefragt = true;
            fehler = Sprache.t("Ohne Betreff senden? Noch einmal auf Senden drücken.", "Send without a subject? Press Send again.");
            return;
        }
        sendet = true;
        sichernSpaeter.stop();
        let hinweis = "";
        mail.dienst.frage("senden", Object.assign(daten(), { entwurf: entwurf }), o => {
            if (o.hinweis)
                hinweis = o.hinweis;
        }, f => {
            wurzel.sendet = false;
            if (f !== "") {
                wurzel.fehler = f;
                return;
            }
            wurzel.gesendet = true;
            Klang.spiele("mitteilung");
            wurzel.mail.melde(hinweis !== "" ? hinweis : Sprache.t("Gesendet", "Sent"));
            if (wurzel.mail.zeigtEntwuerfe)
                wurzel.mail.ladeListe();
            wurzel.visible = false;
        });
    }
    function verwerfen() {
        gesendet = true; // nichts mehr sichern
        if (entwurf > 0)
            mail.dienst.frage("entwurf_loeschen", { id: entwurf }, null, () => {
                if (wurzel.mail.zeigtEntwuerfe)
                    wurzel.mail.ladeListe();
            });
        visible = false;
    }
    // Auszeichnung um die Auswahl legen (oder an der Schreibmarke einfügen, Marke dazwischen).
    function umschliesse(vor, nach) {
        const a = koerper.selectionStart, b = koerper.selectionEnd;
        const sel = koerper.selectedText;
        koerper.remove(a, b);
        koerper.insert(a, vor + sel + nach);
        if (sel === "")
            koerper.cursorPosition = a + vor.length;
        else
            koerper.select(a + vor.length, a + vor.length + sel.length);
        koerper.forceActiveFocus();
    }
    // Jede Zeile der Auswahl (oder die Zeile der Schreibmarke) bekommt ein Zeichen vorn; noch einmal nimmt es weg.
    function zeilenAnfang(zeichen) {
        const t = koerper.text;
        const a = koerper.selectionStart === 0 ? 0 : t.lastIndexOf("\n", koerper.selectionStart - 1) + 1;
        let b = t.indexOf("\n", Math.max(koerper.selectionEnd - (koerper.selectionEnd > koerper.selectionStart ? 1 : 0), a));
        if (b < 0)
            b = t.length;
        const zeilen = t.slice(a, b).split("\n");
        const weg = zeilen.every(z => z.startsWith(zeichen));
        const neu = zeilen.map(z => weg ? z.slice(zeichen.length) : zeichen + z).join("\n");
        koerper.remove(a, b);
        koerper.insert(a, neu);
        koerper.cursorPosition = a + neu.length;
        koerper.forceActiveFocus();
    }
    function verlinke() {
        const sel = koerper.selectedText;
        const istZiel = /^(https?:\/\/|mailto:)\S+$/.test(sel);
        if (istZiel)
            umschliesse("[", "](" + sel + ")");
        else {
            const a = koerper.selectionStart, b = koerper.selectionEnd;
            koerper.remove(a, b);
            const vor = "[" + (sel || Sprache.t("Text", "Text")) + "](https://";
            koerper.insert(a, vor + ")");
            koerper.cursorPosition = a + vor.length;
            koerper.forceActiveFocus();
        }
    }
    function haengeAn(urls) {
        const neu = [];
        for (const u of urls) {
            const p = decodeURIComponent(String(u).replace(/^file:\/\//, ""));
            if (p.startsWith("/") && anhaenge.indexOf(p) < 0)
                neu.push(p);
        }
        if (neu.length > 0) {
            anhaenge = anhaenge.concat(neu);
            aenderung();
        }
    }
    onVisibleChanged: if (!visible) {
        sichern();
        if (mail.zeigtEntwuerfe)
            mail.ladeListe();
        Qt.callLater(wurzel.destroy);
    }
    QtObject {
        id: leerFrage
        property bool gefragt: false
    }
    Timer {
        id: sichernSpaeter
        interval: 4000
        onTriggered: wurzel.sichern()
    }

    Rectangle {
        anchors.fill: parent
        color: Rahmen.inhalt
        focus: true
        Keys.onPressed: e => {
            if ((e.modifiers & Qt.ControlModifier) && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) {
                wurzel.senden();
                e.accepted = true;
            } else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_S) {
                wurzel.geaendert = true;
                wurzel.sichern();
                wurzel.mail.melde(Sprache.t("Entwurf gesichert", "Draft saved"));
                e.accepted = true;
            } else if (wurzel.formatiert && (e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_B) {
                wurzel.umschliesse("**", "**");
                e.accepted = true;
            } else if (wurzel.formatiert && (e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_I) {
                wurzel.umschliesse("*", "*");
                e.accepted = true;
            } else if (e.key === Qt.Key_Escape && !vorschlaege.visible) {
                wurzel.visible = false;
                e.accepted = true;
            }
        }

        // Kopf: Senden, Anhängen, Verwerfen
        Row {
            id: kopf
            x: 16
            y: 12
            spacing: 8
            Knopf {
                aktiv: true
                implicitHeight: 34
                symbol: "send"
                text: wurzel.sendet ? Sprache.t("Wird gesendet …", "Sending …") : Sprache.t("Senden", "Send")
                enabled: !wurzel.sendet && an.text.trim() + cc.text.trim() + bcc.text.trim() !== ""
                onGedrueckt: wurzel.senden()
            }
            Knopf {
                flach: true
                symbol: "attach_file"
                text: Sprache.t("Anhängen", "Attach")
                onGedrueckt: dateiWahl.open()
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: 12
            spacing: 4
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                visible: wurzel.entwurf > 0 && !wurzel.geaendert
                text: Sprache.t("Entwurf gesichert", "Draft saved")
                stufe: "klein"
            }
            Knopf {
                flach: true
                symbol: "delete"
                Accessible.name: Sprache.t("Verwerfen", "Discard")
                onGedrueckt: wurzel.verwerfen()
            }
        }

        Column {
            id: felder
            anchors.top: kopf.bottom
            anchors.topMargin: 10
            width: parent.width
            Kopfzeile {
                visible: wurzel.mail.konten.length > 1
                titel: Sprache.t("Von:", "From:")
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Repeater {
                        model: wurzel.mail.konten
                        Knopf {
                            required property var modelData
                            implicitHeight: 28
                            text: modelData.adresse
                            aktiv: wurzel.konto === modelData.id
                            onGedrueckt: {
                                wurzel.konto = modelData.id;
                                wurzel.aenderung();
                            }
                        }
                    }
                }
            }
            Kopfzeile {
                titel: Sprache.t("An:", "To:")
                Adressfeld {
                    id: an
                    mail: wurzel.mail
                    liste: vorschlaege
                    onTextChanged: wurzel.aenderung()
                    KeyNavigation.tab: wurzel.kopie ? cc.feld : betreff
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !wurzel.kopie
                    flach: true
                    implicitHeight: 26
                    text: Sprache.t("Kopie", "Cc")
                    onGedrueckt: wurzel.kopie = true
                }
            }
            Kopfzeile {
                visible: wurzel.kopie
                titel: Sprache.t("Kopie:", "Cc:")
                Adressfeld {
                    id: cc
                    mail: wurzel.mail
                    liste: vorschlaege
                    onTextChanged: wurzel.aenderung()
                }
            }
            Kopfzeile {
                visible: wurzel.kopie
                titel: Sprache.t("Blindkopie:", "Bcc:")
                Adressfeld {
                    id: bcc
                    mail: wurzel.mail
                    liste: vorschlaege
                    onTextChanged: wurzel.aenderung()
                }
            }
            Kopfzeile {
                titel: Sprache.t("Betreff:", "Subject:")
                TextInput {
                    id: betreff
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x
                    x: 0
                    clip: true
                    color: Optik.text
                    selectionColor: Optik.akzent
                    selectedTextColor: Optik.aufAkzent
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross + 1
                    font.weight: Font.DemiBold
                    selectByMouse: true
                    onTextChanged: wurzel.aenderung()
                    KeyNavigation.tab: koerper
                    Keys.onReturnPressed: koerper.forceActiveFocus()
                }
            }
            // Anhänge
            Flow {
                x: 16
                width: parent.width - 32
                spacing: 6
                visible: wurzel.anhaenge.length > 0
                topPadding: 8
                bottomPadding: 4
                Repeater {
                    model: wurzel.anhaenge
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: Math.min(240, anText.implicitWidth + 58)
                        height: 30
                        radius: 15
                        color: Optik.erhoben
                        border.width: 1
                        border.color: Optik.linie
                        Symbol {
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            name: "attach_file"
                            groesse: 15
                            color: Optik.akzent
                        }
                        Schrift {
                            id: anText
                            x: 28
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 58
                            text: modelData.split("/").pop()
                            groesse: Optik.klein + 1
                        }
                        Symbol {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            name: "close"
                            groesse: 15
                            color: Optik.leise
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -5
                                onClicked: {
                                    wurzel.anhaenge = wurzel.anhaenge.filter((_, i) => i !== index);
                                    wurzel.aenderung();
                                }
                            }
                        }
                    }
                }
            }
            // Formatleiste
            Item {
                width: parent.width
                height: 40
                Row {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    opacity: wurzel.formatiert ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                    Format {
                        symbol: "format_bold"
                        tipp: Sprache.t("Fett (Strg+B)", "Bold (Ctrl+B)")
                        onGedrueckt: wurzel.umschliesse("**", "**")
                    }
                    Format {
                        symbol: "format_italic"
                        tipp: Sprache.t("Kursiv (Strg+I)", "Italic (Ctrl+I)")
                        onGedrueckt: wurzel.umschliesse("*", "*")
                    }
                    Format {
                        symbol: "format_list_bulleted"
                        tipp: Sprache.t("Liste", "List")
                        onGedrueckt: wurzel.zeilenAnfang("- ")
                    }
                    Format {
                        symbol: "link"
                        tipp: Sprache.t("Link", "Link")
                        onGedrueckt: wurzel.verlinke()
                    }
                    Format {
                        symbol: "format_quote"
                        tipp: Sprache.t("Zitat", "Quote")
                        onGedrueckt: wurzel.zeilenAnfang("> ")
                    }
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    flach: true
                    implicitHeight: 28
                    symbol: wurzel.formatiert ? "text_format" : "notes"
                    text: wurzel.formatiert ? Sprache.t("Formatiert", "Formatted") : Sprache.t("Reiner Text", "Plain text")
                    Accessible.name: Sprache.t("Zwischen formatiert und reinem Text wechseln", "Switch between formatted and plain text")
                    onGedrueckt: {
                        wurzel.format = wurzel.formatiert ? "text" : "formatiert";
                        wurzel.aenderung();
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    x: 20
                    width: parent.width - 40
                    height: 1
                    color: Optik.linie
                }
            }
        }

        Flickable {
            id: rolle
            anchors {
                top: felder.bottom
                topMargin: 6
                left: parent.left
                right: parent.right
                bottom: fuss.top
                leftMargin: 20
                rightMargin: 20
            }
            clip: true
            contentHeight: Math.max(height, koerper.implicitHeight + 20)
            boundsBehavior: Flickable.StopAtBounds
            function zeige(r) {
                if (r.y < contentY)
                    contentY = r.y;
                else if (r.y + r.height > contentY + height)
                    contentY = r.y + r.height - height + 8;
            }
            TextEdit {
                id: koerper
                width: rolle.width
                height: Math.max(rolle.height, implicitHeight)
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                color: Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                font.family: Optik.schrift
                font.pixelSize: Optik.gross + 1
                selectByMouse: true
                persistentSelection: true
                onTextChanged: wurzel.aenderung()
                onCursorRectangleChanged: rolle.zeige(cursorRectangle)
            }
        }
        Item {
            id: fuss
            anchors.bottom: parent.bottom
            width: parent.width
            height: wurzel.fehler !== "" ? fehlerText.implicitHeight + 24 : 8
            Schrift {
                id: fehlerText
                x: 20
                y: 10
                width: parent.width - 40
                visible: wurzel.fehler !== ""
                text: wurzel.fehler
                color: Optik.warnung
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }

        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: d => {
                if (d.hasUrls) {
                    wurzel.haengeAn(d.urls);
                    d.accept();
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 8
                visible: parent.containsDrag
                radius: 16
                color: Qt.alpha(Optik.akzent, 0.1)
                border.width: 2
                border.color: Optik.akzent
                Schrift {
                    anchors.centerIn: parent
                    text: Sprache.t("Zum Anhängen loslassen", "Drop to attach")
                    color: Optik.akzent
                    font.weight: Font.DemiBold
                }
            }
        }
        // Vorschläge aus bekannten Adressen, unter dem Feld, in das gerade getippt wird.
        Vorschlaege {
            id: vorschlaege
        }
    }

    FileDialog {
        id: dateiWahl
        title: Sprache.t("Dateien anhängen", "Attach files")
        fileMode: FileDialog.OpenFiles
        onAccepted: wurzel.haengeAn(selectedFiles)
    }

    component Format: Knopf {
        property string tipp: ""
        flach: true
        implicitHeight: 30
        implicitWidth: 34
        symbolGroesse: 19
        Accessible.name: tipp
    }

    component Kopfzeile: Item {
        id: kz
        property string titel: ""
        default property alias inhalt: platz.data
        width: parent.width
        height: 40
        Schrift {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 92
            text: kz.titel
            leise: true
        }
        Item {
            id: platz
            x: 114
            width: parent.width - x - 16
            height: parent.height
        }
        Rectangle {
            anchors.bottom: parent.bottom
            x: 20
            width: parent.width - 40
            height: 1
            color: Optik.linie
        }
    }
}

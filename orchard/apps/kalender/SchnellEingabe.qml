import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Schnell anlegen: ein Satz wie „Morgen 15 Uhr Zahnarzt @Praxis“ wird beim Tippen gedeutet und als Vorschau
// gezeigt. Enter legt an, „Mehr …“ öffnet das Blatt mit allen Feldern. Erkannt wird in zeit.js (deute).
Item {
    id: wurzel

    required property var kal
    property bool offen: false
    property string kalenderId: ""
    readonly property var deutung: Z.deute(feld.text, new Date(), Einstellungen.wert("kalender.dauer", 60), basis)
    property date basis: new Date()
    readonly property var kalInfo: kal.kalender.find(k => k.id === kalenderId) ?? null

    function zeige(tag) {
        basis = tag ?? new Date();
        feld.text = "";
        kalenderId = kal.standardKalender;
        offen = true;
        feld.forceActiveFocus();
    }
    function zu() {
        offen = false;
        kal.forceActiveFocus();
    }
    // Ohne erkannte Zeit: heute zur nächsten halben Stunde, so wie „+“ es auch tut
    function auftrag() {
        const d = deutung;
        let b = d.beginn, e = d.ende, g = d.ganztag;
        if (!d.erkannt) {
            const j = new Date();
            const s = new Date(j.getFullYear(), j.getMonth(), j.getDate(), 0, Math.ceil((j.getHours() * 60 + j.getMinutes()) / 30) * 30);
            b = Z.zeitText(s);
            e = Z.zeitText(new Date(+s + Einstellungen.wert("kalender.dauer", 60) * 60000));
            g = false;
        }
        return { titel: d.titel, ort: d.ort, beginn: b, ende: e, ganztag: g, kalender: kalenderId, regel: null, erinnerung: [] };
    }
    function anlegen() {
        if (feld.text.trim() === "" || kalenderId === "")
            return;
        const a = auftrag();
        const er = a.ganztag ? Einstellungen.wert("kalender.erinnerungGanztag", -540) : Einstellungen.wert("kalender.erinnerung", 15);
        a.erinnerung = er !== -1 ? [er] : [];
        a.notiz = "";
        a.url = "";
        zu();
        kal.ruf("speichere", Object.assign({ umfang: "alle" }, a), o => {
            kal.gewaehlt = o?.uid ?? "";
            kal.melde(Sprache.t("Angelegt: ", "Added: ") + (a.titel || Sprache.t("Neuer Termin", "New event")));
        });
        kal.datum = Z.lies(a.beginn);
    }
    function mehr() {
        const a = auftrag();
        zu();
        kal.editorNeu(a);
    }
    function vorschau() {
        const d = deutung;
        if (!d.erkannt)
            return Sprache.t("Ohne Zeitangabe: heute zur nächsten halben Stunde", "No time given: today at the next half hour");
        const s = Z.lies(d.beginn), e = Z.lies(d.ende);
        let t = s.toLocaleDateString(Sprache.gebiet, "dddd, d. MMMM");
        if (d.ganztag)
            t += Sprache.t(" · ganztägig", " · all-day");
        else
            t += " · " + Z.zz(s.getHours()) + ":" + Z.zz(s.getMinutes()) + " – " + Z.zz(e.getHours()) + ":" + Z.zz(e.getMinutes());
        if (d.ort !== "")
            t += " · " + d.ort;
        return t;
    }

    anchors.fill: parent
    visible: karte.opacity > 0.01
    z: 160

    MouseArea {
        anchors.fill: parent
        enabled: wurzel.offen
        onPressed: m => {
            wurzel.zu();
            m.accepted = false;
        }
    }
    Rectangle {
        id: karte
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: wurzel.offen ? 6 : -8
        width: Math.min(520, parent.width - 24)
        height: spalte.implicitHeight + 28
        radius: Optik.rundung * 0.75
        color: Optik.dunkel ? "#25272d" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        opacity: wurzel.offen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
        }
        Column {
            id: spalte
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 10
            Rectangle {
                width: parent.width
                height: 42
                radius: 12
                color: Optik.erhoben
                border.width: 2
                border.color: Optik.akzent
                Symbol {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    name: "bolt"
                    groesse: 20
                    color: Optik.akzent
                }
                TextInput {
                    id: feld
                    x: 40
                    width: parent.width - 52
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    color: Optik.text
                    selectionColor: Qt.alpha(Optik.akzent, 0.4)
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross + 1
                    selectByMouse: true
                    clip: true
                    Schrift {
                        anchors.fill: parent
                        visible: feld.text === "" && !feld.preeditText
                        text: Sprache.t("z. B. „Morgen 15 Uhr Zahnarzt @Praxis“", "e.g. “Tomorrow 3pm dentist @Clinic”")
                        leise: true
                        groesse: Optik.gross + 1
                    }
                    Keys.onEscapePressed: wurzel.zu()
                    Keys.onReturnPressed: e => {
                        if (e.modifiers & Qt.ShiftModifier)
                            wurzel.mehr();
                        else
                            wurzel.anlegen();
                    }
                    Keys.onEnterPressed: wurzel.anlegen()
                }
            }
            Row {
                width: parent.width
                spacing: 10
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: wurzel.deutung.erkannt ? "event_available" : "schedule"
                    groesse: 18
                    color: wurzel.deutung.erkannt ? Optik.akzent : Optik.leise
                }
                Column {
                    width: parent.width - 28
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: feld.text.trim() === "" ? Sprache.t("Tag, Uhrzeit und @Ort schreiben – der Rest wird der Titel.", "Write day, time and @place – the rest becomes the title.") : (wurzel.deutung.titel || Sprache.t("Ohne Titel", "Untitled"))
                        font.weight: feld.text.trim() === "" ? Font.Normal : Font.DemiBold
                        leise: feld.text.trim() === ""
                    }
                    Schrift {
                        visible: feld.text.trim() !== ""
                        width: parent.width
                        text: wurzel.vorschau()
                        stufe: "klein"
                        color: wurzel.deutung.erkannt ? Optik.text : Optik.leise
                    }
                }
            }
            Item {
                width: parent.width
                height: 34
                Ausklapper {
                    width: Math.min(220, parent.width - knoepfe.width - 12)
                    wert: wurzel.kalenderId
                    werte: wurzel.kal.kalender.filter(k => k.termine && !k.nurLesen).map(k => [k.id, k.name, k.name, k.farbe])
                    onGewaehlt: w => wurzel.kalenderId = w
                }
                Row {
                    id: knoepfe
                    anchors.right: parent.right
                    spacing: 6
                    Knopf {
                        flach: true
                        text: Sprache.t("Mehr …", "More …")
                        onGedrueckt: wurzel.mehr()
                    }
                    Knopf {
                        aktiv: true
                        enabled: feld.text.trim() !== ""
                        text: Sprache.t("Anlegen", "Add")
                        onGedrueckt: wurzel.anlegen()
                    }
                }
            }
        }
    }
}

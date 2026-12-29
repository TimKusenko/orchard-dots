import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Termin anlegen oder ändern: Titel, Ort, ganztägig, Beginn/Ende, Wiederholung, Kalender, Erinnerung, Notiz.
Blatt {
    id: wurzel

    required property var kal
    property var t: null // bearbeiteter Termin (null = neu)
    property bool neu: true
    property string kalenderId: ""
    property bool ganztag: false
    property string wiederholung: "nie"
    property string wiederBis: "nie" // nie | datum | anzahl
    property int erinnerung: -1 // Minuten vorher, -1 = keine
    property var tage: []
    property bool regelRoh: false
    readonly property bool nurLesen: t?.nurLesen ?? false

    titel: nurLesen ? Sprache.t("Termin", "Event") : neu ? Sprache.t("Neuer Termin", "New event") : Sprache.t("Termin bearbeiten", "Edit event")
    breite: 500

    function zeige(termin, istNeu) {
        t = termin;
        neu = istNeu;
        titelFeld.text = termin.titel ?? "";
        ortFeld.text = termin.ort ?? "";
        notizFeld.text = termin.notiz ?? "";
        urlFeld.text = termin.url ?? "";
        kalenderId = termin.kalender || kal.standardKalender;
        ganztag = termin.ganztag === true;
        const s = Z.lies(termin.beginn), e = Z.lies(termin.ende);
        const ee = ganztag ? Z.plusTage(e, -1) : e;
        vonTag.text = s.toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy");
        vonTag.alt = Z.tag(s);
        bisTag.text = ee.toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy");
        vonZeit.text = Z.zz(s.getHours()) + ":" + Z.zz(s.getMinutes());
        bisZeit.text = Z.zz(e.getHours()) + ":" + Z.zz(e.getMinutes());
        const r = termin.regel;
        regelRoh = r !== null && r !== undefined && !r.einfach;
        wiederholung = !r ? "nie" : regelRoh ? "eigen" : r.freq === "DAILY" ? "taeglich" : r.freq === "WEEKLY" ? (r.intervall === 2 ? "zweiwoechentlich" : (r.tage ?? []).join(",") === "MO,TU,WE,TH,FR" ? "werktags" : "woechentlich") : r.freq === "MONTHLY" ? "monatlich" : "jaehrlich";
        tage = r?.tage ?? [];
        wiederBis = !r ? "nie" : r.anzahl > 0 ? "anzahl" : r.bis !== "" ? "datum" : "nie";
        bisDatum.text = r?.bis ? Z.lies(r.bis).toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy") : "";
        anzahl.text = r?.anzahl > 0 ? String(r.anzahl) : "10";
        const er = termin.erinnerung ?? [];
        erinnerung = er.length > 0 ? er[0] : (istNeu ? (ganztag ? Einstellungen.wert("kalender.erinnerungGanztag", -540) : Einstellungen.wert("kalender.erinnerung", 15)) : -1);
        fehler.text = "";
        auf();
        if (!nurLesen)
            titelFeld.eingabe.forceActiveFocus();
        if (istNeu)
            titelFeld.eingabe.selectAll();
    }
    // „24.12.2026“, „24.12.“, „2026-12-24“ → Date (oder null)
    function liesTag(s) {
        s = s.trim();
        let m = /^(\d{1,2})\.(\d{1,2})\.(\d{2,4})?$/.exec(s);
        if (m) {
            const j = m[3] ? (m[3].length === 2 ? 2000 + +m[3] : +m[3]) : new Date().getFullYear();
            const d = new Date(j, +m[2] - 1, +m[1]);
            return d.getMonth() === +m[2] - 1 ? d : null;
        }
        m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(s);
        return m ? new Date(+m[1], +m[2] - 1, +m[3]) : null;
    }
    // Kleiner Monat unter dem Datumsfeld; die Wahl wirkt wie Tippen und Enter.
    function waehleDatum(feld, quelle) {
        datumsLader.active = true;
        datumsLader.item.zeige(liesTag(feld.text), quelle, d => {
            feld.text = d.toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy");
            feld.fertig();
        });
    }
    ueber: [
        Loader {
            id: datumsLader
            anchors.fill: parent
            active: false
            sourceComponent: Datumswahl {}
        }
    ]
    function liesZeit(s) {
        const m = /^(\d{1,2})(?::|\.)?(\d{2})?$/.exec(s.trim());
        if (!m || +m[1] > 23 || +(m[2] || 0) > 59)
            return -1;
        return +m[1] * 60 + +(m[2] || 0);
    }
    function regel() {
        if (wiederholung === "nie")
            return null;
        if (wiederholung === "eigen")
            return Object.assign({}, t.regel, { unveraendert: true });
        const r = { freq: { taeglich: "DAILY", werktags: "WEEKLY", woechentlich: "WEEKLY", zweiwoechentlich: "WEEKLY", monatlich: "MONTHLY", jaehrlich: "YEARLY" }[wiederholung], intervall: wiederholung === "zweiwoechentlich" ? 2 : 1, tage: [] };
        if (wiederholung === "werktags")
            r.tage = ["MO", "TU", "WE", "TH", "FR"];
        else if (wiederholung === "woechentlich" && tage.length > 0)
            r.tage = tage;
        if (wiederBis === "anzahl")
            r.anzahl = Math.max(1, parseInt(anzahl.text) || 1);
        else if (wiederBis === "datum") {
            const d = liesTag(bisDatum.text);
            if (d)
                r.bis = Z.tagText(d);
        }
        return r;
    }
    function speichern() {
        const a = liesTag(vonTag.text), b = liesTag(bisTag.text);
        const za = liesZeit(vonZeit.text), zb = liesZeit(bisZeit.text);
        if (!a || !b || (!ganztag && (za < 0 || zb < 0))) {
            fehler.text = Sprache.t("Bitte Datum (TT.MM.JJJJ) und Uhrzeit (HH:MM) prüfen.", "Please check date (DD.MM.YYYY) and time (HH:MM).");
            return;
        }
        let beginn, ende;
        if (ganztag) {
            beginn = Z.tagText(a);
            ende = Z.tagText(Z.plusTage(b < a ? a : b, 1));
        } else {
            const s = new Date(a.getFullYear(), a.getMonth(), a.getDate(), 0, za);
            let e = new Date(b.getFullYear(), b.getMonth(), b.getDate(), 0, zb);
            if (e < s)
                e = new Date(+s + 3600000);
            beginn = Z.zeitText(s);
            ende = Z.zeitText(e);
        }
        const auftrag = { kalender: kalenderId, titel: titelFeld.text, ort: ortFeld.text, notiz: notizFeld.text, url: urlFeld.text.trim(), ganztag: ganztag, beginn: beginn, ende: ende, regel: regel(), erinnerung: erinnerung >= -1440 && erinnerung !== -1 ? [erinnerung] : [] };
        if (!neu) {
            auftrag.uid = t.uid;
            auftrag.vonKalender = t.kalender;
            auftrag.instanz = t.instanz;
        }
        zu();
        kal.speichere(auftrag, !neu && t.wiederholt && t.instanz !== "");
    }

    Feld {
        id: titelFeld
        width: parent.width
        hinweis: Sprache.t("Titel", "Title")
        groesse: Optik.gross + 3
        fett: true
        implicitHeight: 40
        enabled: !wurzel.nurLesen
        onFertig: if (activeFocus) wurzel.speichern()
    }
    Feld {
        id: ortFeld
        width: parent.width
        hinweis: Sprache.t("Ort oder Videoanruf", "Location or video call")
        enabled: !wurzel.nurLesen
    }
    Zeile {
        text: Sprache.t("Ganztägig", "All-day")
        Schalter {
            an: wurzel.ganztag
            enabled: !wurzel.nurLesen
            onUmgeschaltet: neu => wurzel.ganztag = neu
        }
    }
    Zeile {
        text: Sprache.t("Beginn", "Starts")
        Feld {
            id: vonTag
            width: 120
            hinweis: "TT.MM.JJJJ"
            enabled: !wurzel.nurLesen
            property var alt: null
            onFertig: {
                // Ende rückt um gleich viele Tage mit, damit die Dauer bleibt
                const a = wurzel.liesTag(text), b = wurzel.liesTag(bisTag.text);
                if (a && b && alt && +a !== +alt)
                    bisTag.text = Z.plusTage(b, Math.round((a - alt) / 86400000)).toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy");
                else if (a && b && b < a)
                    bisTag.text = text;
                if (a)
                    alt = a;
            }
        }
        DatumKnopf {
            feld: vonTag
        }
        Feld {
            id: vonZeit
            visible: !wurzel.ganztag
            width: 72
            hinweis: "HH:MM"
            enabled: !wurzel.nurLesen
            property int vorher: -1
            eingabe.onActiveFocusChanged: if (eingabe.activeFocus)
                vorher = wurzel.liesZeit(text)
            onFertig: {
                const n = wurzel.liesZeit(text), e = wurzel.liesZeit(bisZeit.text);
                if (vorher >= 0 && n >= 0 && e >= 0 && vonTag.text === bisTag.text) {
                    const m = Math.min(23 * 60 + 59, e + n - vorher);
                    bisZeit.text = Z.zz(Math.floor(m / 60)) + ":" + Z.zz(m % 60);
                }
                vorher = n;
            }
        }
    }
    Zeile {
        text: Sprache.t("Ende", "Ends")
        Feld {
            id: bisTag
            width: 120
            hinweis: "TT.MM.JJJJ"
            enabled: !wurzel.nurLesen
        }
        DatumKnopf {
            feld: bisTag
        }
        Feld {
            id: bisZeit
            visible: !wurzel.ganztag
            width: 72
            hinweis: "HH:MM"
            enabled: !wurzel.nurLesen
        }
    }
    Zeile {
        text: Sprache.t("Wiederholen", "Repeat")
        Ausklapper {
            width: 220
            enabled: !wurzel.nurLesen
            wert: wurzel.wiederholung
            werte: [["nie", "Nie", "Never"], ["taeglich", "Jeden Tag", "Every day"], ["werktags", "An Werktagen", "On weekdays"], ["woechentlich", "Jede Woche", "Every week"], ["zweiwoechentlich", "Alle 2 Wochen", "Every 2 weeks"], ["monatlich", "Jeden Monat", "Every month"], ["jaehrlich", "Jedes Jahr", "Every year"]].concat(wurzel.regelRoh ? [["eigen", "Eigene Regel (beibehalten)", "Custom rule (keep)"]] : [])
            onGewaehlt: w => wurzel.wiederholung = w
        }
    }
    Zeile {
        visible: wurzel.wiederholung === "woechentlich"
        text: Sprache.t("An", "On")
        Repeater {
            model: [["MO", "Mo", "Mo"], ["TU", "Di", "Tu"], ["WE", "Mi", "We"], ["TH", "Do", "Th"], ["FR", "Fr", "Fr"], ["SA", "Sa", "Sa"], ["SU", "So", "Su"]]
            Knopf {
                required property var modelData
                width: 36
                height: 30
                text: Sprache.t(modelData[1], modelData[2])
                aktiv: wurzel.tage.indexOf(modelData[0]) >= 0
                onGedrueckt: wurzel.tage = aktiv ? wurzel.tage.filter(x => x !== modelData[0]) : wurzel.tage.concat([modelData[0]])
            }
        }
    }
    Zeile {
        visible: wurzel.wiederholung !== "nie" && wurzel.wiederholung !== "eigen"
        text: Sprache.t("Endet", "Ends")
        Ausklapper {
            width: 150
            wert: wurzel.wiederBis
            werte: [["nie", "Nie", "Never"], ["datum", "Am Datum", "On date"], ["anzahl", "Nach Anzahl", "After count"]]
            onGewaehlt: w => wurzel.wiederBis = w
        }
        Feld {
            id: bisDatum
            visible: wurzel.wiederBis === "datum"
            width: 120
            hinweis: "TT.MM.JJJJ"
        }
        DatumKnopf {
            feld: bisDatum
            visible: wurzel.wiederBis === "datum"
        }
        Feld {
            id: anzahl
            visible: wurzel.wiederBis === "anzahl"
            width: 60
            hinweis: "10"
        }
        Schrift {
            visible: wurzel.wiederBis === "anzahl"
            height: 34
            text: Sprache.t("Mal", "times")
            leise: true
        }
    }
    Zeile {
        text: Sprache.t("Kalender", "Calendar")
        Ausklapper {
            width: 220
            enabled: !wurzel.nurLesen
            wert: wurzel.kalenderId
            werte: wurzel.kal.kalender.filter(k => k.termine && (!k.nurLesen || k.id === wurzel.kalenderId)).map(k => [k.id, k.name, k.name, k.farbe])
            onGewaehlt: w => wurzel.kalenderId = w
        }
    }
    Zeile {
        text: Sprache.t("Hinweis", "Alert")
        Ausklapper {
            width: 220
            enabled: !wurzel.nurLesen
            wert: wurzel.erinnerung
            werte: wurzel.ganztag ? [[-1, "Keiner", "None"], [-540, "Am Tag um 9:00", "On the day at 9:00"], [900, "Am Tag vorher um 9:00", "The day before at 9:00"], [2340, "2 Tage vorher um 9:00", "2 days before at 9:00"], [9540, "1 Woche vorher", "1 week before"]] : [[-1, "Keiner", "None"], [0, "Zum Beginn", "At start"], [5, "5 Minuten vorher", "5 minutes before"], [10, "10 Minuten vorher", "10 minutes before"], [15, "15 Minuten vorher", "15 minutes before"], [30, "30 Minuten vorher", "30 minutes before"], [60, "1 Stunde vorher", "1 hour before"], [120, "2 Stunden vorher", "2 hours before"], [1440, "1 Tag vorher", "1 day before"]]
            onGewaehlt: w => wurzel.erinnerung = w
        }
    }
    Feld {
        id: urlFeld
        width: parent.width
        hinweis: Sprache.t("Link", "URL")
        enabled: !wurzel.nurLesen
    }
    Feld {
        id: notizFeld
        width: parent.width
        mehrzeilig: true
        hinweis: Sprache.t("Notiz", "Notes")
        enabled: !wurzel.nurLesen
    }
    Schrift {
        id: fehler
        visible: text !== ""
        width: parent.width
        wrapMode: Text.Wrap
        color: Optik.warnung
    }
    Schrift {
        visible: wurzel.nurLesen
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Dieser Kalender ist ein Abo und lässt sich nur lesen.", "This calendar is a subscription and is read-only.")
    }

    knoepfe: [
        Knopf {
            visible: !wurzel.neu && !wurzel.nurLesen
            symbol: "delete"
            text: Sprache.t("Löschen", "Delete")
            onGedrueckt: {
                wurzel.zu();
                wurzel.kal.loesche(wurzel.t);
            }
        },
        Knopf {
            visible: !wurzel.neu
            symbol: "content_copy"
            Accessible.name: Sprache.t("Duplizieren", "Duplicate")
            onGedrueckt: {
                const kopie = Object.assign({}, wurzel.t, { uid: "", instanz: "", wiederholt: false });
                wurzel.zeige(kopie, true);
            }
        },
        Knopf {
            text: wurzel.nurLesen ? Sprache.t("Schließen", "Close") : Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            visible: !wurzel.nurLesen
            aktiv: true
            text: wurzel.neu ? Sprache.t("Hinzufügen", "Add") : Sprache.t("Sichern", "Save")
            onGedrueckt: wurzel.speichern()
        }
    ]
    Keys.onPressed: e => {
        if ((e.key === Qt.Key_Return || e.key === Qt.Key_S) && (e.modifiers & Qt.ControlModifier)) {
            speichern();
            e.accepted = true;
        }
    }

    component DatumKnopf: Knopf {
        property var feld: null
        width: 30
        height: 34
        flach: true
        symbol: "calendar_month"
        symbolGroesse: 18
        enabled: !wurzel.nurLesen
        Accessible.name: Sprache.t("Datum wählen", "Choose date")
        onGedrueckt: wurzel.waehleDatum(feld, this)
    }
    component Zeile: Row {
        property alias text: name.text
        width: parent?.width ?? 0
        spacing: 8
        Schrift {
            id: name
            width: 96
            height: 34
            leise: true
        }
    }
}

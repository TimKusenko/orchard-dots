import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Einzelheiten einer Erinnerung: Titel, Notiz, Datum und Uhrzeit, Priorität, Liste, markiert.
Blatt {
    id: wurzel

    required property var kal
    property var a: null
    property string listeId: ""
    property int prioritaet: 0
    property bool markiert: false
    property bool mitTag: false
    property bool mitZeit: false

    titel: Sprache.t("Einzelheiten", "Details")
    breite: 440

    function zeige(aufgabe) {
        a = aufgabe;
        titelFeld.text = aufgabe.titel;
        notizFeld.text = aufgabe.notiz;
        listeId = aufgabe.liste;
        prioritaet = aufgabe.prioritaet;
        markiert = aufgabe.markiert;
        mitTag = aufgabe.faellig !== "";
        mitZeit = aufgabe.faellig.length > 10;
        const d = mitTag ? Z.lies(aufgabe.faellig) : new Date();
        tagFeld.text = d.toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy");
        zeitFeld.text = mitZeit ? Z.zz(d.getHours()) + ":" + Z.zz(d.getMinutes()) : "09:00";
        auf();
    }
    function speichern() {
        let faellig = "";
        if (mitTag) {
            const m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(tagFeld.text.trim());
            const z = /^(\d{1,2}):(\d{2})$/.exec(zeitFeld.text.trim());
            if (!m || (mitZeit && !z)) {
                fehler.text = Sprache.t("Bitte Datum (TT.MM.JJJJ) und Uhrzeit (HH:MM) prüfen.", "Please check date (DD.MM.YYYY) and time (HH:MM).");
                return;
            }
            faellig = m[3] + "-" + Z.zz(+m[2]) + "-" + Z.zz(+m[1]) + (mitZeit ? "T" + Z.zz(+z[1]) + ":" + z[2] : "");
        }
        zu();
        kal.speichereAufgabe({ uid: a.uid, liste: listeId, vonListe: a.liste, titel: titelFeld.text, notiz: notizFeld.text, faellig: faellig, prioritaet: prioritaet, markiert: markiert });
    }

    Feld {
        id: titelFeld
        width: parent.width
        groesse: Optik.gross + 2
        fett: true
        hinweis: Sprache.t("Titel", "Title")
    }
    Feld {
        id: notizFeld
        width: parent.width
        mehrzeilig: true
        hinweis: Sprache.t("Notiz", "Notes")
    }
    Row {
        spacing: 10
        Schalter {
            anchors.verticalCenter: parent.verticalCenter
            an: wurzel.mitTag
            onUmgeschaltet: n => wurzel.mitTag = n
        }
        Schrift {
            width: 110
            height: 34
            text: Sprache.t("Am Tag", "On a day")
        }
        Feld {
            id: tagFeld
            visible: wurzel.mitTag
            width: 120
            hinweis: "TT.MM.JJJJ"
        }
    }
    Row {
        visible: wurzel.mitTag
        spacing: 10
        Schalter {
            anchors.verticalCenter: parent.verticalCenter
            an: wurzel.mitZeit
            onUmgeschaltet: n => wurzel.mitZeit = n
        }
        Schrift {
            width: 110
            height: 34
            text: Sprache.t("Zur Uhrzeit", "At a time")
        }
        Feld {
            id: zeitFeld
            visible: wurzel.mitZeit
            width: 72
            hinweis: "HH:MM"
        }
    }
    Schrift {
        visible: wurzel.mitTag && wurzel.mitZeit
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        groesse: Optik.klein
        text: Sprache.t("Zur Uhrzeit kommt eine Mitteilung.", "You get a notification at that time.")
    }
    Row {
        spacing: 10
        Schalter {
            anchors.verticalCenter: parent.verticalCenter
            an: wurzel.markiert
            onUmgeschaltet: n => wurzel.markiert = n
        }
        Schrift {
            height: 34
            text: Sprache.t("Markiert", "Flagged")
        }
    }
    Row {
        spacing: 10
        Schrift {
            width: 96
            height: 34
            leise: true
            text: Sprache.t("Priorität", "Priority")
        }
        Ausklapper {
            width: 180
            wert: wurzel.prioritaet
            werte: [[0, "Keine", "None"], [9, "Niedrig", "Low"], [5, "Mittel", "Medium"], [1, "Hoch", "High"]]
            onGewaehlt: w => wurzel.prioritaet = w
        }
    }
    Row {
        spacing: 10
        Schrift {
            width: 96
            height: 34
            leise: true
            text: Sprache.t("Liste", "List")
        }
        Ausklapper {
            width: 220
            wert: wurzel.listeId
            werte: wurzel.kal.kalender.filter(k => k.aufgaben && !k.nurLesen).map(k => [k.id, k.name, k.name, k.farbe])
            onGewaehlt: w => wurzel.listeId = w
        }
    }
    Schrift {
        id: fehler
        visible: text !== ""
        width: parent.width
        color: Optik.warnung
        wrapMode: Text.Wrap
    }
    knoepfe: [
        Knopf {
            symbol: "delete"
            text: Sprache.t("Löschen", "Delete")
            onGedrueckt: {
                wurzel.zu();
                wurzel.kal.loescheAufgabe(wurzel.a);
            }
        },
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            aktiv: true
            text: Sprache.t("Sichern", "Save")
            onGedrueckt: wurzel.speichern()
        }
    ]
}

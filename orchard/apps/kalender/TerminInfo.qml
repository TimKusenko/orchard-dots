import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Kurzinfo zu einem Termin, neben dem angeklickten Termin: wann, wo, Kalender, Wiederholung, Hinweis, Notiz, Link.
// Knöpfe Bearbeiten, Duplizieren, Löschen. Klick daneben oder Esc schließt; Doppelklick auf den Termin bearbeitet.
Item {
    id: wurzel

    required property var kal
    property var t: null
    property bool offen: false
    property real zielX: 0 // Rechteck des angeklickten Termins (in wurzel)
    property real zielY: 0
    property real zielB: 0
    property real zielH: 0

    function zeige(termin, quelle) {
        t = termin;
        if (quelle) {
            const p = quelle.mapToItem(wurzel, 0, 0);
            zielX = p.x;
            zielY = p.y;
            zielB = quelle.width;
            zielH = quelle.height;
        } else {
            zielX = width / 2 - karte.width / 2;
            zielY = height / 3;
            zielB = 0;
            zielH = 0;
        }
        offen = true;
        forceActiveFocus();
    }
    function zu() {
        offen = false;
    }
    function wann(x) {
        if (!x)
            return "";
        const s = Z.lies(x.beginn), e = Z.lies(x.ende);
        const tag = d => d.toLocaleDateString(Sprache.gebiet, "ddd, d. MMMM yyyy");
        if (x.ganztag) {
            const letzt = Z.plusTage(e, -1);
            return Z.gleicherTag(s, letzt) ? tag(s) + " · " + Sprache.t("ganztägig", "all-day") : tag(s) + " – " + tag(letzt);
        }
        const zeit = d => Z.zz(d.getHours()) + ":" + Z.zz(d.getMinutes());
        if (Z.gleicherTag(s, e) || +e - +s < 86400000 && e.getHours() === 0 && e.getMinutes() === 0)
            return tag(s) + "\n" + zeit(s) + " – " + zeit(e) + "  (" + dauer(Math.round((e - s) / 60000)) + ")";
        return tag(s) + ", " + zeit(s) + " –\n" + tag(e) + ", " + zeit(e);
    }
    function dauer(m) {
        if (m < 60)
            return m + " min";
        const h = Math.floor(m / 60), r = m % 60;
        return h + " h" + (r > 0 ? " " + r + " min" : "");
    }
    function regelText(r) {
        if (!r)
            return "";
        if (!r.einfach)
            return Sprache.t("Wiederholt sich (eigene Regel)", "Repeats (custom rule)");
        const n = r.intervall > 1 ? r.intervall : 0;
        let s = r.freq === "DAILY" ? (n ? Sprache.t("Alle " + n + " Tage", "Every " + n + " days") : Sprache.t("Jeden Tag", "Every day")) : r.freq === "WEEKLY" ? (n ? Sprache.t("Alle " + n + " Wochen", "Every " + n + " weeks") : Sprache.t("Jede Woche", "Every week")) : r.freq === "MONTHLY" ? (n ? Sprache.t("Alle " + n + " Monate", "Every " + n + " months") : Sprache.t("Jeden Monat", "Every month")) : (n ? Sprache.t("Alle " + n + " Jahre", "Every " + n + " years") : Sprache.t("Jedes Jahr", "Every year"));
        if ((r.tage ?? []).length > 0) {
            const namen = { MO: 1, TU: 2, WE: 3, TH: 4, FR: 5, SA: 6, SU: 0 };
            s += Sprache.t(" am ", " on ") + r.tage.map(x => Sprache.gebiet.dayName(namen[x], Locale.ShortFormat)).join(", ");
        }
        if (r.anzahl > 0)
            s += Sprache.t(", " + r.anzahl + " Mal", ", " + r.anzahl + " times");
        else if (r.bis)
            s += Sprache.t(" bis ", " until ") + Z.lies(r.bis).toLocaleDateString(Sprache.gebiet, "d. MMM yyyy");
        return s;
    }
    function hinweisText(l) {
        if (!l || l.length === 0)
            return "";
        const m = l[0];
        if (t?.ganztag)
            return m === -540 ? Sprache.t("Am Tag um 9:00", "On the day at 9:00") : m === 900 ? Sprache.t("Am Tag vorher um 9:00", "The day before at 9:00") : m > 0 ? Sprache.t(Math.ceil(m / 1440) + " Tage vorher", Math.ceil(m / 1440) + " days before") : Sprache.t("Am Tag", "On the day");
        return m === 0 ? Sprache.t("Zum Beginn", "At start") : m % 1440 === 0 ? Sprache.t(m / 1440 + " Tag(e) vorher", m / 1440 + " day(s) before") : m % 60 === 0 ? Sprache.t(m / 60 + " Std. vorher", m / 60 + " h before") : Sprache.t(m + " Min. vorher", m + " min before");
    }

    anchors.fill: parent
    visible: karte.opacity > 0.01
    z: 150
    Keys.onEscapePressed: zu()
    Keys.onReturnPressed: if (t) kal.bearbeite(t)
    Keys.onDeletePressed: if (t && !t.nurLesen) {
        zu();
        kal.loesche(t);
    }

    // Klick daneben: schließen und den Klick durchlassen
    MouseArea {
        anchors.fill: parent
        enabled: wurzel.offen
        acceptedButtons: Qt.AllButtons
        onPressed: m => {
            wurzel.zu();
            m.accepted = false;
        }
    }
    Rectangle {
        id: karte
        readonly property real platzRechts: wurzel.width - (wurzel.zielX + wurzel.zielB) - 12
        readonly property bool rechts: platzRechts >= width || wurzel.zielX < width + 12
        width: Math.min(330, wurzel.width - 24)
        height: Math.min(wurzel.height - 24, inhalt.implicitHeight + 32)
        x: Math.max(12, Math.min(wurzel.width - width - 12, wurzel.zielB === 0 ? wurzel.zielX : rechts ? wurzel.zielX + wurzel.zielB + 8 : wurzel.zielX - width - 8))
        y: Math.max(12, Math.min(wurzel.height - height - 12, wurzel.zielY + Math.min(wurzel.zielH, 40) / 2 - 36))
        radius: Optik.rundung * 0.75
        color: Optik.dunkel ? "#25272d" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        opacity: wurzel.offen ? 1 : 0
        scale: wurzel.offen ? 1 : 0.97
        transformOrigin: rechts ? Item.Left : Item.Right
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
        }
        Column {
            id: inhalt
            x: 18
            y: 16
            width: parent.width - 36
            spacing: 10
            Row {
                width: parent.width
                spacing: 10
                Rectangle {
                    y: 6
                    width: 12
                    height: 12
                    radius: 4
                    color: wurzel.t?.farbe ?? Optik.akzent
                }
                Schrift {
                    width: parent.width - 22
                    text: wurzel.t?.titel || Sprache.t("Ohne Titel", "Untitled")
                    stufe: "ueberschrift"
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    font.strikeout: wurzel.t?.status === "CANCELLED"
                }
            }
            Zeile {
                symbol: "schedule"
                text: wurzel.wann(wurzel.t)
            }
            Zeile {
                symbol: "repeat"
                text: wurzel.t?.wiederholt ? wurzel.regelText(wurzel.t?.regel) : ""
            }
            Zeile {
                symbol: (wurzel.t?.ort ?? "").match(/^https?:/) ? "videocam" : "location_on"
                text: wurzel.t?.ort ?? ""
            }
            Zeile {
                symbol: "notifications"
                text: wurzel.hinweisText(wurzel.t?.erinnerung)
            }
            Zeile {
                symbol: "event"
                text: wurzel.kal.kalender.find(k => k.id === wurzel.t?.kalender)?.name ?? ""
                farbe: wurzel.t?.farbe ?? Optik.leise
            }
            Zeile {
                symbol: "link"
                text: wurzel.t?.url ?? ""
                link: true
            }
            Zeile {
                symbol: "notes"
                text: (wurzel.t?.notiz ?? "").trim()
                zeilen: 6
            }
            Schrift {
                visible: wurzel.t?.nurLesen ?? false
                width: parent.width
                wrapMode: Text.Wrap
                stufe: "klein"
                text: Sprache.t("Abo – nur zum Lesen.", "Subscription – read-only.")
            }
            Row {
                width: parent.width
                layoutDirection: Qt.RightToLeft
                spacing: 6
                Knopf {
                    aktiv: true
                    visible: !(wurzel.t?.nurLesen ?? true)
                    symbol: "edit"
                    text: Sprache.t("Bearbeiten", "Edit")
                    onGedrueckt: wurzel.kal.bearbeite(wurzel.t)
                }
                Knopf {
                    flach: true
                    symbol: "content_copy"
                    Accessible.name: Sprache.t("Duplizieren", "Duplicate")
                    onGedrueckt: {
                        wurzel.zu();
                        wurzel.kal.dupliziere(wurzel.t);
                    }
                }
                Knopf {
                    flach: true
                    visible: !(wurzel.t?.nurLesen ?? true)
                    symbol: "delete"
                    Accessible.name: Sprache.t("Löschen", "Delete")
                    onGedrueckt: {
                        const x = wurzel.t;
                        wurzel.zu();
                        wurzel.kal.loesche(x);
                    }
                }
            }
        }
    }

    component Zeile: Row {
        property string symbol: ""
        property alias text: zt.text
        property color farbe: Optik.leise
        property bool link: false
        property int zeilen: 3
        visible: zt.text !== ""
        width: parent?.width ?? 0
        spacing: 10
        Symbol {
            y: 1
            name: parent.symbol
            groesse: 17
            color: parent.farbe
        }
        Schrift {
            id: zt
            width: parent.width - 27
            wrapMode: Text.Wrap
            maximumLineCount: parent.zeilen
            color: parent.link ? Optik.akzent : Optik.text
            font.underline: parent.link && lm.containsMouse
            MouseArea {
                id: lm
                anchors.fill: parent
                enabled: parent.parent.link
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (/^(https?|mailto):/i.test(zt.text.trim()))
                    Qt.openUrlExternally(zt.text.trim())
            }
        }
    }
}

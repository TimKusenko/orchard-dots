import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Ein Eintrag: Kopf mit Scheibe und Name, darunter Karten mit Benutzername, Passwort, Einmalcode, Website, Notiz.
// Das Passwort holt „Zeigen“ einzeln und vergisst es nach 20 s, beim Wechsel und beim Sperren wieder.
Flickable {
    id: wurzel

    property string eintragId: ""
    property var e: null
    property string klartext: ""
    property var code: null // { code, rest, periode }
    signal bearbeiten
    signal loeschen
    signal grossZeigen
    signal waehle(string id)
    // Eintrag aus der Liste (ohne Passwort): Doppelt-Gruppe, Alter
    readonly property var listenEintrag: Tresor.eintraege.find(x => x.id === eintragId) ?? null
    readonly property var auchBei: listenEintrag && listenEintrag.doppeltGruppe > 0 ? Tresor.eintraege.filter(x => x.doppeltGruppe === listenEintrag.doppeltGruppe && x.id !== eintragId) : []
    readonly property bool alt: listenEintrag ? Tresor.istAlt(listenEintrag) : false

    contentHeight: spalte.height + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function lade() {
        klartext = "";
        code = null;
        if (eintragId === "") {
            e = null;
            return;
        }
        const id = eintragId;
        Tresor.tue("eintrag", { id: id }, o => {
            if (id !== wurzel.eintragId)
                return;
            wurzel.e = o;
            if (o.totp)
                wurzel.holeCode();
        });
    }
    function holeCode() {
        if (!e?.totp)
            return;
        const id = eintragId;
        Tresor.rufe("totp", { id: id }, o => {
            if (id === wurzel.eintragId && o.code)
                wurzel.code = o;
        });
    }
    function zeige() {
        if (klartext !== "") {
            klartext = "";
            return;
        }
        const id = eintragId;
        Tresor.tue("zeige", { id: id }, o => {
            if (id === wurzel.eintragId) {
                wurzel.klartext = o.passwort;
                vergessen.restart();
            }
        });
    }
    onEintragIdChanged: lade()
    onVisibleChanged: if (!visible)
        klartext = ""
    Connections {
        target: Tresor
        function onOffenChanged() {
            wurzel.klartext = "";
            wurzel.code = null;
        }
    }
    Timer {
        id: vergessen
        interval: 20000
        onTriggered: wurzel.klartext = ""
    }
    // Einmalcode: zählt hier herunter und holt den nächsten, wenn die Zeit um ist. Läuft nur, solange er zu sehen ist.
    Timer {
        interval: 1000
        repeat: true
        running: wurzel.visible && wurzel.code !== null && Tresor.offen
        onTriggered: {
            if (wurzel.code.rest <= 1)
                wurzel.holeCode();
            else
                wurzel.code = Object.assign({}, wurzel.code, { rest: wurzel.code.rest - 1 });
        }
    }

    Column {
        id: spalte
        x: 32
        y: 28
        width: Math.min(620, wurzel.width - 64)
        spacing: 14
        visible: wurzel.e !== null

        // Kopf
        Row {
            spacing: 16
            width: parent.width
            Scheibe {
                titel: wurzel.e?.titel ?? ""
                groesse: 64
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 64 - 16 - stern.width - 8
                spacing: 3
                Schrift {
                    width: parent.width
                    text: wurzel.e?.titel ?? ""
                    stufe: "grosstitel"
                    elide: Text.ElideRight
                }
                Schrift {
                    width: parent.width
                    leise: true
                    text: {
                        const g = wurzel.e?.gruppe ?? "";
                        const t = wurzel.e?.geaendert ?? 0;
                        const wann = t ? Sprache.t("Geändert ", "Changed ") + new Date(t * 1000).toLocaleDateString(Sprache.gebiet, Sprache.t("d. MMMM yyyy", "d MMMM yyyy")) : "";
                        return [g, wann].filter(x => x !== "").join(" · ");
                    }
                    elide: Text.ElideRight
                }
            }
            Knopf {
                id: stern
                anchors.verticalCenter: parent.verticalCenter
                flach: true
                width: 36
                height: 36
                symbol: "star"
                symbolGroesse: 22
                aktiv: wurzel.e?.favorit ?? false
                Accessible.name: Sprache.t("Favorit", "Favourite")
                onGedrueckt: Tresor.tue("speichere", { eintrag: { id: wurzel.e.id, titel: wurzel.e.titel, nutzer: wurzel.e.nutzer, url: wurzel.e.url, notiz: wurzel.e.notiz, gruppe: wurzel.e.gruppe, favorit: !wurzel.e.favorit } }, () => {
                    Tresor.lade();
                    wurzel.lade();
                })
            }
        }

        // Hinweis bei schwachem, mehrfach benutztem oder altem Passwort – mit den anderen Einträgen zum Anspringen
        Rectangle {
            id: hinweis
            readonly property bool doppelt: wurzel.auchBei.length > 0
            readonly property bool schwach: (wurzel.e?.stufe ?? "") === "schwach"
            visible: doppelt || schwach || wurzel.alt
            width: parent.width
            height: hinweisSpalte.implicitHeight + 22
            radius: Optik.kartenRundung
            color: Qt.alpha(Optik.warnung, 0.12)
            border.width: 1
            border.color: Qt.alpha(Optik.warnung, 0.35)
            Symbol {
                id: warnSymbol
                x: 14
                y: 12
                name: "shield_question"
                voll: true
                groesse: 20
                color: Optik.warnung
            }
            Column {
                id: hinweisSpalte
                anchors {
                    left: warnSymbol.right
                    right: parent.right
                    leftMargin: 10
                    rightMargin: 14
                    top: parent.top
                    topMargin: 11
                }
                spacing: 8
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: {
                        const t = [];
                        if (hinweis.schwach)
                            t.push(Sprache.t("Dieses Passwort ist leicht zu erraten.", "This password is easy to guess."));
                        if (hinweis.doppelt)
                            t.push(Sprache.t("Es wird auch bei anderen Einträgen benutzt – wird eines bekannt, sind alle offen.", "It is also used for other entries – if one leaks, all are open."));
                        if (wurzel.alt)
                            t.push(Sprache.t("Seit " + Tresor.alterText(wurzel.listenEintrag.pwZeit) + " nicht geändert.", "Unchanged for " + Tresor.alterText(wurzel.listenEintrag.pwZeit) + "."));
                        return t.join(" ") + " " + Sprache.t("Am besten ein neues erzeugen.", "Best generate a new one.");
                    }
                }
                Flow {
                    visible: hinweis.doppelt
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: wurzel.auchBei.slice(0, 6)
                        Knopf {
                            required property var modelData
                            height: 28
                            symbol: "arrow_forward"
                            text: modelData.titel
                            onGedrueckt: wurzel.waehle(modelData.id)
                        }
                    }
                }
                Knopf {
                    height: 30
                    farbe: Optik.akzent
                    symbol: "auto_awesome"
                    text: Sprache.t("Neues Passwort setzen", "Set a new password")
                    onGedrueckt: wurzel.bearbeiten()
                }
            }
        }

        // Felder
        Karte {
            width: parent.width
            height: felder.height
            Column {
                id: felder
                width: parent.width
                Feldzeile {
                    visible: (wurzel.e?.nutzer ?? "") !== ""
                    name: Sprache.t("Benutzername", "User name")
                    wert: wurzel.e?.nutzer ?? ""
                    knopfSymbol: "content_copy"
                    knopfName: Sprache.t("Benutzernamen kopieren", "Copy user name")
                    onKnopf: Tresor.kopiere(wurzel.eintragId, "nutzer")
                    onGeklickt: Tresor.kopiere(wurzel.eintragId, "nutzer")
                }
                Feldzeile {
                    visible: (wurzel.e?.laenge ?? 0) > 0
                    name: Sprache.t("Passwort", "Password")
                    wert: wurzel.klartext !== "" ? wurzel.klartext : "●".repeat(Math.min(14, wurzel.e?.laenge ?? 0))
                    fest: wurzel.klartext !== ""
                    zweitSymbol: wurzel.klartext !== "" ? "visibility_off" : "visibility"
                    zweitName: wurzel.klartext !== "" ? Sprache.t("Verbergen", "Hide") : Sprache.t("Zeigen", "Show")
                    knopfSymbol: "content_copy"
                    knopfName: Sprache.t("Passwort kopieren", "Copy password")
                    strich: (wurzel.e?.nutzer ?? "") !== ""
                    onZweit: wurzel.zeige()
                    onKnopf: Tresor.kopiere(wurzel.eintragId, "passwort")
                    onGeklickt: Tresor.kopiere(wurzel.eintragId, "passwort")
                }
                Feldzeile {
                    id: codeZeile
                    visible: wurzel.e?.totp ?? false
                    name: Sprache.t("Einmalcode", "One-time code")
                    wert: wurzel.code ? wurzel.code.code.replace(/^(\d{3})(\d{3})$/, "$1 $2") : "…"
                    fest: true
                    gross: true
                    knopfSymbol: "content_copy"
                    knopfName: Sprache.t("Einmalcode kopieren", "Copy one-time code")
                    strich: true
                    onKnopf: Tresor.kopiere(wurzel.eintragId, "totp")
                    onGeklickt: Tresor.kopiere(wurzel.eintragId, "totp")
                    // Ring, der die verbleibende Zeit zeigt
                    Canvas {
                        id: ring
                        readonly property real anteil: wurzel.code ? wurzel.code.rest / wurzel.code.periode : 0
                        x: codeZeile.wertRechts + 12
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 8
                        width: 22
                        height: 22
                        onAnteilChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d");
                            c.reset();
                            c.lineWidth = 2.5;
                            c.strokeStyle = Optik.beruehrt;
                            c.beginPath();
                            c.arc(11, 11, 8.5, 0, Math.PI * 2);
                            c.stroke();
                            c.strokeStyle = anteil < 0.2 ? Optik.warnung : Optik.akzent;
                            c.beginPath();
                            c.arc(11, 11, 8.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * anteil);
                            c.stroke();
                        }
                    }
                }
                Feldzeile {
                    visible: (wurzel.e?.url ?? "") !== ""
                    name: Sprache.t("Website", "Website")
                    wert: wurzel.e?.url ?? ""
                    verweis: true
                    knopfSymbol: "open_in_new"
                    knopfName: Sprache.t("Im Browser öffnen", "Open in browser")
                    zweitSymbol: "content_copy"
                    zweitName: Sprache.t("Adresse kopieren", "Copy address")
                    strich: true
                    onKnopf: {
                        const u = wurzel.e.url;
                        Qt.openUrlExternally(/^[a-z]+:\/\//i.test(u) ? u : "https://" + u);
                    }
                    onZweit: Tresor.kopiere(wurzel.eintragId, "url")
                    onGeklickt: knopf()
                }
            }
        }
        // Stärke und Alter des Passworts in einer ruhigen Zeile
        Row {
            visible: (wurzel.e?.laenge ?? 0) > 0
            spacing: 8
            x: 4
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8
                height: 8
                radius: 4
                color: wurzel.e?.stufe === "schwach" ? Optik.warnung : wurzel.e?.stufe === "mittel" ? "#e0a030" : Optik.gut
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                stufe: "klein"
                text: {
                    const st = wurzel.e?.stufe === "schwach" ? Sprache.t("Schwach", "Weak") : wurzel.e?.stufe === "mittel" ? Sprache.t("Mittel", "Fair") : Sprache.t("Stark", "Strong");
                    const teile = [st + " · " + (wurzel.e?.bits ?? 0) + " Bit", Sprache.t((wurzel.e?.laenge ?? 0) + " Zeichen", (wurzel.e?.laenge ?? 0) + " characters")];
                    if ((wurzel.e?.pwZeit ?? 0) > 0)
                        teile.push(Sprache.t("gesetzt vor " + Tresor.alterText(wurzel.e.pwZeit), "set " + Tresor.alterText(wurzel.e.pwZeit) + " ago").replace("vor heute", "heute").replace("today ago", "today"));
                    return teile.join(" · ");
                }
            }
        }
        Karte {
            visible: (wurzel.e?.notiz ?? "") !== ""
            width: parent.width
            height: notiz.implicitHeight + 40
            Schrift {
                x: 16
                y: 10
                text: Sprache.t("Notiz", "Note")
                stufe: "klein"
            }
            TextEdit {
                id: notiz
                x: 16
                y: 28
                width: parent.width - 32
                readOnly: true
                selectByMouse: true
                wrapMode: TextEdit.Wrap
                text: wurzel.e?.notiz ?? ""
                color: Optik.text
                selectionColor: Optik.akzent
                font.family: Optik.schrift
                font.pixelSize: Optik.gross
            }
        }
        Row {
            spacing: 8
            Knopf {
                symbol: "edit"
                text: Sprache.t("Bearbeiten", "Edit")
                onGedrueckt: wurzel.bearbeiten()
            }
            Knopf {
                visible: (wurzel.e?.laenge ?? 0) > 0
                symbol: "text_increase"
                text: Sprache.t("Groß zeigen", "Show large")
                onGedrueckt: wurzel.grossZeigen()
            }
            Knopf {
                symbol: "delete"
                text: Sprache.t("Löschen", "Delete")
                onGedrueckt: wurzel.loeschen()
            }
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            stufe: "klein"
            text: Sprache.t("Klick auf ein Feld kopiert es. Kopierte Passwörter und Codes verschwinden nach " + Tresor.sekunden + " s aus der Zwischenablage.", "Click a field to copy it. Copied passwords and codes are cleared from the clipboard after " + Tresor.sekunden + " s.")
        }
    }
}

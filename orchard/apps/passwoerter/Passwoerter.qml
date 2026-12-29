import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Inhalt des Fensters: gesperrt → Entsperren, offen → Liste links, Eintrag oder Formular rechts.
Item {
    id: wurzel

    property string bereich: "alle"
    property string suche: ""
    property string gewaehlt: ""
    property string modus: "zeigen" // zeigen | bearbeiten | neu
    property string sicherArt: "" // Filter auf der Seite Sicherheit: "" | schwach | doppelt | alt
    readonly property var treffer: Tresor.filtere(bereich, suche, sicherArt)
    // Buchstaben-Abschnitte nur in der schlichten, nach Namen sortierten Liste
    readonly property bool abschnitte: Tresor.sortierung === "name" && suche === "" && bereich !== "sicherheit" && bereich !== "totp" && treffer.length > 8
    // Einmalcodes in der Liste: nur auf der Seite „Einmalcodes“, ein gemeinsamer Sekundentakt
    readonly property bool codesLive: bereich === "totp" && Tresor.offen && visible
    property real jetzt: Date.now() / 1000

    function codeVon(id) {
        const c = Tresor.codes[id];
        if (!c)
            return null;
        const rest = Math.max(0, Math.round(c.rest - (jetzt - Tresor.codesZeit)));
        return { code: c.code.replace(/^(\d{3})(\d{3})$/, "$1 $2"), rest: rest };
    }
    function fokusListe() {
        if (treffer.length > 0 && !treffer.some(e => e.id === gewaehlt))
            gewaehlt = treffer[0].id;
        liste.forceActiveFocus();
    }

    function neuerEintrag() {
        if (!Tresor.offen)
            return;
        modus = "neu";
    }
    function generator() {
        gen.oeffne(false);
    }
    function kopiereGewaehlt(feld) {
        if (Tresor.offen && gewaehlt !== "")
            Tresor.kopiere(gewaehlt, feld);
    }
    onTrefferChanged: if (modus === "zeigen" && (gewaehlt === "" || !treffer.some(e => e.id === gewaehlt)))
        gewaehlt = treffer.length > 0 ? treffer[0].id : ""
    onGewaehltChanged: gross.zu()
    onBereichChanged: {
        modus = "zeigen";
        sicherArt = "";
    }
    onCodesLiveChanged: if (codesLive) {
        jetzt = Date.now() / 1000;
        Tresor.ladeCodes();
    }
    Timer {
        interval: 1000
        repeat: true
        running: wurzel.codesLive
        onTriggered: {
            wurzel.jetzt = Date.now() / 1000;
            for (const id in Tresor.codes)
                if (Tresor.codes[id].rest - (wurzel.jetzt - Tresor.codesZeit) <= 0) {
                    Tresor.ladeCodes();
                    break;
                }
        }
    }

    Entsperren {
        anchors.fill: parent
        visible: !Tresor.offen
    }

    Item {
        anchors.fill: parent
        visible: Tresor.offen

        // ── Liste ──
        Rectangle {
            id: listenGrund
            width: Math.min(320, Math.max(240, parent.width * 0.36))
            height: parent.height
            color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.025) : Qt.rgba(0, 0, 0, 0.02)
            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: Optik.linie
            }
            Loader {
                id: kopf
                active: wurzel.bereich === "sicherheit"
                visible: active
                x: 8
                y: 8
                width: parent.width - 17
                height: active ? item.implicitHeight : 0
                sourceComponent: Pruefung {
                    art: wurzel.sicherArt
                    onGewaehlt: a => wurzel.sicherArt = a
                }
            }
            ListView {
                id: liste
                anchors.fill: parent
                anchors.margins: 8
                anchors.rightMargin: 9
                anchors.topMargin: 8 + kopf.height
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: wurzel.treffer
                currentIndex: wurzel.treffer.findIndex(e => e.id === wurzel.gewaehlt)
                keyNavigationEnabled: true
                focus: true
                Keys.onUpPressed: if (currentIndex > 0)
                    wurzel.gewaehlt = wurzel.treffer[currentIndex - 1].id
                Keys.onDownPressed: if (currentIndex < count - 1)
                    wurzel.gewaehlt = wurzel.treffer[currentIndex + 1].id
                // Enter kopiert das Passwort (auf der Code-Seite den Code)
                Keys.onReturnPressed: if (wurzel.gewaehlt !== "")
                    Tresor.kopiere(wurzel.gewaehlt, wurzel.codesLive ? "totp" : "passwort")
                delegate: Item {
                    id: zeile
                    required property var modelData
                    required property int index
                    readonly property bool an: modelData.id === wurzel.gewaehlt
                    readonly property string buchstabe: wurzel.abschnitte ? (modelData.titel.replace(/^[^0-9A-Za-zÀ-ɏ]+/, "").charAt(0) || "#").toUpperCase() : ""
                    readonly property bool kopfZeile: wurzel.abschnitte && (index === 0 || buchstabe !== (wurzel.treffer[index - 1]?.titel.replace(/^[^0-9A-Za-zÀ-ɏ]+/, "").charAt(0) || "#").toUpperCase())
                    readonly property string grund: wurzel.bereich === "sicherheit" ? Tresor.gruende(modelData) : ""
                    readonly property var code: wurzel.codesLive ? wurzel.codeVon(modelData.id) : null
                    width: ListView.view.width
                    height: 54 + (kopfZeile ? 24 : 0)
                    Schrift {
                        visible: zeile.kopfZeile
                        x: 12
                        y: 8
                        text: zeile.buchstabe
                        stufe: "abschnitt"
                    }
                    Item {
                        id: koerper
                        width: parent.width
                        height: 54
                        anchors.bottom: parent.bottom
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: zeile.an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.26 : 0.16) : zeileMaus.containsMouse ? Optik.beruehrt : "transparent"
                        }
                        Scheibe {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            titel: zeile.modelData.titel
                            groesse: 34
                        }
                        Column {
                            anchors {
                                left: parent.left
                                leftMargin: 54
                                right: rechts.left
                                rightMargin: 6
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 1
                            Schrift {
                                width: parent.width
                                text: zeile.modelData.titel
                                font.weight: Font.DemiBold
                            }
                            Schrift {
                                width: parent.width
                                visible: text !== ""
                                text: zeile.grund !== "" ? zeile.grund : (zeile.modelData.nutzer || zeile.modelData.url)
                                stufe: "klein"
                                color: zeile.grund !== "" ? Optik.warnung : Optik.leise
                            }
                        }
                        Item {
                            id: rechts
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: zeile.code ? codeSpalte.width : zeichen.width
                            height: parent.height
                            // Live-Code statt der Zeichen (Seite Einmalcodes)
                            Column {
                                id: codeSpalte
                                visible: zeile.code !== null
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.right: parent.right
                                    text: zeile.code?.code ?? ""
                                    font.family: Optik.schriftFest
                                    font.pixelSize: Optik.gross + 3
                                    font.weight: Font.DemiBold
                                    color: (zeile.code?.rest ?? 30) <= 5 ? Optik.warnung : Optik.text
                                }
                                Schrift {
                                    anchors.right: parent.right
                                    text: (zeile.code?.rest ?? 0) + " s"
                                    stufe: "klein"
                                    font.features: ({ tnum: 1 })
                                }
                            }
                            Row {
                                id: zeichen
                                visible: zeile.code === null
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Symbol {
                                    visible: wurzel.bereich !== "sicherheit" && (zeile.modelData.stufe === "schwach" || zeile.modelData.doppelt)
                                    name: "warning"
                                    voll: true
                                    groesse: 15
                                    color: Optik.warnung
                                }
                                Symbol {
                                    visible: zeile.modelData.totp
                                    name: "timer"
                                    groesse: 15
                                    color: Optik.leise
                                }
                                Symbol {
                                    visible: zeile.modelData.favorit
                                    name: "star"
                                    voll: true
                                    groesse: 15
                                    color: "#e8b234"
                                }
                            }
                        }
                        MouseArea {
                            id: zeileMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                wurzel.gewaehlt = zeile.modelData.id;
                                wurzel.modus = "zeigen";
                                liste.forceActiveFocus();
                            }
                            // Doppelklick: auf der Code-Seite den Code, sonst das Passwort kopieren
                            onDoubleClicked: Tresor.kopiere(zeile.modelData.id, zeile.code ? "totp" : "passwort")
                        }
                    }
                }
            }
            Leer {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: kopf.height / 2
                visible: wurzel.treffer.length === 0
                symbol: wurzel.suche !== "" ? "search_off" : wurzel.bereich === "sicherheit" ? "verified_user" : "key"
                titel: wurzel.suche !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : wurzel.bereich === "sicherheit" ? Sprache.t("Alles in Ordnung", "All good") : Sprache.t("Noch leer", "Empty so far")
                text: wurzel.bereich === "sicherheit" && wurzel.suche === "" ? (wurzel.sicherArt === "" ? Sprache.t("Keine schwachen, mehrfach benutzten oder alten Passwörter.", "No weak, reused or old passwords.") : Sprache.t("Hier ist nichts zu tun.", "Nothing to do here.")) : ""
                knopf: wurzel.suche === "" && wurzel.bereich !== "sicherheit" ? Sprache.t("Eintrag anlegen", "Add entry") : ""
                knopfSymbol: "add"
                onGedrueckt: wurzel.neuerEintrag()
            }
        }

        // ── Rechts ──
        Item {
            anchors {
                left: listenGrund.right
                right: parent.right
                top: parent.top
                bottom: parent.bottom
            }
            Detail {
                id: detail
                anchors.fill: parent
                visible: wurzel.modus === "zeigen" && wurzel.gewaehlt !== ""
                eintragId: Tresor.offen ? wurzel.gewaehlt : ""
                onBearbeiten: wurzel.modus = "bearbeiten"
                onGrossZeigen: gross.oeffne(wurzel.gewaehlt, e?.titel ?? "")
                onWaehle: id => {
                    // Anderen Eintrag zeigen – notfalls in „Alle“, falls er hier herausgefiltert ist
                    if (!wurzel.treffer.some(x => x.id === id))
                        wurzel.sicherArt = "";
                    wurzel.gewaehlt = id;
                }
                onLoeschen: frage.frage(Sprache.t("„" + (e?.titel ?? "") + "“ löschen?", "Delete “" + (e?.titel ?? "") + "”?"), Sprache.t("Der Eintrag kommt in den Papierkorb des Tresors. Andere KeePass-Programme können ihn dort wiederherstellen.", "The entry goes to the vault's recycle bin. Other KeePass apps can restore it from there."), Sprache.t("Löschen", "Delete"), true, () => {
                    Tresor.tue("loesche", { id: wurzel.gewaehlt }, () => {
                        wurzel.gewaehlt = "";
                        Tresor.lade();
                    });
                })
            }
            Loader {
                id: formular
                anchors.fill: parent
                active: wurzel.modus !== "zeigen"
                sourceComponent: Bearbeiten {
                    e: wurzel.modus === "bearbeiten" ? detail.e : null
                    gruppeVorgabe: wurzel.bereich.startsWith("g:") ? wurzel.bereich.slice(2) : ""
                    onFertig: id => {
                        wurzel.modus = "zeigen";
                        wurzel.gewaehlt = id;
                        detail.lade();
                    }
                    onAbbrechen: wurzel.modus = "zeigen"
                    onGenerator: gen.oeffne(true)
                }
            }
            Leer {
                anchors.centerIn: parent
                visible: wurzel.modus === "zeigen" && wurzel.gewaehlt === "" && wurzel.treffer.length > 0
                symbol: "key"
                titel: Sprache.t("Kein Eintrag gewählt", "No entry selected")
            }
        }
    }

    // Unten in der Mitte: Countdown, solange ein Geheimnis in der Zwischenablage liegt (mit „Jetzt leeren“),
    // sonst kurze Meldungen (Gespeichert, Fehler).
    Rectangle {
        id: pille
        readonly property bool ablage: Tresor.ablageRest > 0
        readonly property bool zeigen: ablage || Tresor.meldung !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: zeigen ? 18 : -height
        width: pillenReihe.implicitWidth + (ablage ? 22 : 44)
        height: 42
        radius: 21
        opacity: zeigen ? 1 : 0
        clip: true
        color: Optik.dunkel ? "#2c2f36" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        // Restzeit als feiner Balken am unteren Rand
        Rectangle {
            visible: pille.ablage
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            x: parent.radius / 2
            height: 2
            radius: 1
            width: (parent.width - parent.radius) * (Tresor.ablageGesamt > 0 ? Tresor.ablageRest / Tresor.ablageGesamt : 0)
            color: Optik.akzent
            Behavior on width {
                NumberAnimation {
                    duration: 1000
                }
            }
        }
        Row {
            id: pillenReihe
            x: pille.ablage ? 16 : 22
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: pille.ablage ? "content_paste" : Tresor.meldungGut ? "check_circle" : "error"
                voll: true
                color: pille.ablage ? Optik.akzent : Tresor.meldungGut ? Optik.gut : Optik.warnung
            }
            Schrift {
                id: meldText
                anchors.verticalCenter: parent.verticalCenter
                text: pille.ablage ? Sprache.t(Tresor.ablageWas + " kopiert · wird in " + Tresor.ablageRest + " s geleert", Tresor.ablageWas + " copied · cleared in " + Tresor.ablageRest + " s") : Tresor.meldung
                font.weight: Font.Medium
                font.features: ({ tnum: 1 })
            }
            Knopf {
                visible: pille.ablage
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                flach: true
                text: Sprache.t("Jetzt leeren", "Clear now")
                onGedrueckt: Tresor.leereJetzt()
            }
        }
    }

    Generator {
        id: gen
        onUebernehmen: p => formular.item?.setzePasswort(p)
    }
    Grossanzeige {
        id: gross
    }
    Rueckfrage {
        id: frage
    }
}

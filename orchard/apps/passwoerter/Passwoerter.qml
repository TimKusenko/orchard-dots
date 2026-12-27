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
    readonly property var treffer: Tresor.filtere(bereich, suche)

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
    onBereichChanged: modus = "zeigen"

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
            ListView {
                id: liste
                anchors.fill: parent
                anchors.margins: 8
                anchors.rightMargin: 9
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
                delegate: Item {
                    id: zeile
                    required property var modelData
                    readonly property bool an: modelData.id === wurzel.gewaehlt
                    width: ListView.view.width
                    height: 54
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
                            right: zeichen.left
                            rightMargin: 6
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 1
                        Schrift {
                            width: parent.width
                            text: zeile.modelData.titel
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Schrift {
                            width: parent.width
                            visible: text !== ""
                            text: zeile.modelData.nutzer || zeile.modelData.url
                            leise: true
                            groesse: Optik.klein
                            elide: Text.ElideRight
                        }
                    }
                    Row {
                        id: zeichen
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Symbol {
                            visible: zeile.modelData.stufe === "schwach" || zeile.modelData.doppelt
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
                    MouseArea {
                        id: zeileMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            wurzel.gewaehlt = zeile.modelData.id;
                            wurzel.modus = "zeigen";
                            liste.forceActiveFocus();
                        }
                        onDoubleClicked: Tresor.kopiere(zeile.modelData.id, "passwort")
                    }
                }
            }
            Leer {
                anchors.centerIn: parent
                visible: wurzel.treffer.length === 0
                symbol: wurzel.suche !== "" ? "search_off" : wurzel.bereich === "sicherheit" ? "verified_user" : "key"
                titel: wurzel.suche !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : wurzel.bereich === "sicherheit" ? Sprache.t("Alles in Ordnung", "All good") : Sprache.t("Noch leer", "Empty so far")
                text: wurzel.bereich === "sicherheit" && wurzel.suche === "" ? Sprache.t("Keine schwachen oder doppelt benutzten Passwörter.", "No weak or reused passwords.") : ""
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

    // Meldung unten in der Mitte (Kopiert, Gespeichert, Fehler)
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tresor.meldung !== "" ? 18 : -height
        width: meldText.implicitWidth + 44
        height: 38
        radius: 19
        opacity: Tresor.meldung !== "" ? 1 : 0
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
        Row {
            anchors.centerIn: parent
            spacing: 8
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: Tresor.meldungGut ? "check_circle" : "error"
                voll: true
                color: Tresor.meldungGut ? Optik.gut : Optik.warnung
            }
            Schrift {
                id: meldText
                anchors.verticalCenter: parent.verticalCenter
                text: Tresor.meldung
                font.weight: Font.Medium
            }
        }
    }

    Generator {
        id: gen
        onUebernehmen: p => formular.item?.setzePasswort(p)
    }
    Rueckfrage {
        id: frage
    }
}

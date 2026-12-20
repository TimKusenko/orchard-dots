import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Rechts neben der Liste: was der gewählte Treffer ist und was man noch mit ihm tun kann.
Karte {
    id: wurzel

    property var e: null
    property Quellen quellen
    readonly property var w: e?.wert ?? null
    readonly property string art: e?.art ?? ""
    readonly property real noetig: spalte.implicitHeight + 28
    signal tu(var was, bool bleibt)

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentHeight: spalte.implicitHeight
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: parent.width
            spacing: 12

            Loader {
                width: parent.width
                active: wurzel.e?.foto === true
                visible: active
                sourceComponent: Rundbild {
                    implicitHeight: Math.round(width * 0.64)
                    rund: Math.max(6, Optik.kartenRundung - 6)
                    mass: 480
                    source: wurzel.e?.bild ?? ""
                }
            }
            Item {
                width: parent.width
                height: 84
                visible: wurzel.e !== null && !wurzel.e.foto && wurzel.art !== "rechnen"
                Zeichen {
                    anchors.centerIn: parent
                    groesse: 72
                    e: wurzel.e ?? ({})
                }
            }
            Column {
                width: parent.width
                spacing: 3
                Schrift {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: wurzel.e?.titel ?? ""
                    groesse: Optik.gross + (wurzel.art === "rechnen" ? 11 : 4)
                    font.weight: Font.Bold
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                }
                Schrift {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: text !== ""
                    text: wurzel.beschreibung
                    leise: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                }
            }
            Loader {
                width: parent.width
                active: ["programm", "fenster", "datei", "rechnen", "punkt", "web"].indexOf(wurzel.art) >= 0
                visible: active
                sourceComponent: wurzel.art === "programm" ? programm : wurzel.art === "fenster" ? fenster : wurzel.art === "datei" ? datei : wurzel.art === "rechnen" ? rechnen : wurzel.art === "punkt" ? punkt : web
            }
        }
    }
    readonly property string beschreibung: {
        if (w === null)
            return "";
        switch (art) {
        case "programm":
            return w.comment || w.genericName || "";
        case "punkt":
            return Sprache.t(w.hde ?? "", w.hen ?? "") || e.zeile;
        case "datei":
            return "";
        case "web":
            return quellen.webName;
        case "assistent":
            return Ki.bereit ? Sprache.t("Antwortet mit ", "Answers with ") + Ki.womit : Sprache.t("Noch ist keine KI gewählt. Deine Frage bleibt stehen, bis du eine einrichtest.", "No AI chosen yet. Your question waits until you set one up.");
        case "befehl":
            return Sprache.t("Läuft mit deinen Rechten. Prüfe ihn, bevor du Enter drückst.", "Runs with your rights. Check it before you press Enter.");
        }
        return e?.zeile ?? "";
    }

    // Eine Taste über die ganze Breite.
    component Tat: Knopf {
        id: tat
        property string was: ""
        width: parent?.width ?? 0
        implicitHeight: 34
        Row {
            x: 12
            height: parent.height
            spacing: 9
            Symbol {
                height: parent.height
                name: tat.was
                groesse: 17
            }
            Schrift {
                width: tat.width - 50
                height: parent.height
                text: tat.Accessible.name
            }
        }
    }
    component Paar: Item {
        id: paar
        property string name: ""
        property string wert: ""
        property bool kopierbar: false
        width: parent?.width ?? 0
        height: 28
        visible: wert !== ""
        Rectangle {
            width: parent.width
            height: 1
            color: Optik.linie
        }
        Schrift {
            id: links
            height: parent.height
            text: paar.name
            leise: true
            groesse: Optik.klein + 1
        }
        Schrift {
            anchors.right: parent.right
            width: Math.min(implicitWidth, parent.width - links.width - 10)
            height: parent.height
            text: paar.wert
            elide: Text.ElideMiddle
            color: kopie.containsMouse ? Optik.akzent : Optik.text
            groesse: Optik.klein + 1
        }
        MouseArea {
            id: kopie
            anchors.fill: parent
            enabled: paar.kopierbar
            hoverEnabled: true
            onClicked: wurzel.tu(() => wurzel.quellen.kopiere(Sprache.deutsch ? paar.wert.replace(/\.(?=\d{3})/g, "") : paar.wert.replace(/,(?=\d{3})/g, "")), false)
        }
    }

    Component {
        id: programm
        Column {
            spacing: 6
            Repeater {
                model: Programme.fensterVon(wurzel.w).slice(0, 3)
                Tat {
                    required property var modelData
                    was: "select_window"
                    Accessible.name: modelData.title
                    onGedrueckt: wurzel.tu(() => modelData.activate(), false)
                }
            }
            Repeater {
                model: (wurzel.w?.actions ?? []).slice(0, 5)
                Tat {
                    required property var modelData
                    was: "bolt"
                    Accessible.name: modelData.name
                    onGedrueckt: wurzel.tu(() => modelData.execute(), false)
                }
            }
            Tat {
                readonly property bool fest: wurzel.w ? Programme.angeheftet(wurzel.w) : false
                was: fest ? "keep_off" : "keep"
                Accessible.name: fest ? Sprache.t("Vom Dock lösen", "Remove from dock") : Sprache.t("Ans Dock heften", "Pin to dock")
                onGedrueckt: Programme.hefteUm(wurzel.w)
            }
        }
    }
    Component {
        id: fenster
        Column {
            spacing: 6
            Tat {
                was: "open_in_full"
                Accessible.name: Sprache.t("Vollbild umschalten", "Toggle full screen")
                onGedrueckt: wurzel.tu(() => {
                    wurzel.w.fullscreen = !wurzel.w.fullscreen;
                    wurzel.w.activate();
                }, false)
            }
            Tat {
                was: "close"
                Accessible.name: Sprache.t("Fenster schließen", "Close window")
                onGedrueckt: wurzel.tu(() => wurzel.w.close(), true)
            }
        }
    }
    Component {
        id: datei
        Column {
            spacing: 0
            Paar {
                name: Sprache.t("Ordner", "Folder")
                wert: wurzel.e?.zeile ?? ""
            }
            Paar {
                name: Sprache.t("Größe", "Size")
                wert: wurzel.w?.istOrdner === false ? System.menge(wurzel.w.groesse) : ""
            }
            Paar {
                name: Sprache.t("Geändert", "Changed")
                wert: wurzel.w?.zeit ? new Date(wurzel.w.zeit).toLocaleString(Sprache.gebiet, Sprache.deutsch ? "d. MMM yyyy, HH:mm" : "d MMM yyyy, HH:mm") : ""
            }
            Item {
                width: 1
                height: 8
            }
            Tat {
                was: "folder_open"
                Accessible.name: Sprache.t("Im Ordner zeigen", "Show in folder")
                onGedrueckt: wurzel.tu(wurzel.e.zwei, false)
            }
            Item {
                width: 1
                height: 6
            }
            Tat {
                was: "content_copy"
                Accessible.name: Sprache.t("Pfad kopieren", "Copy path")
                onGedrueckt: wurzel.tu(() => wurzel.quellen.kopiere(wurzel.w.pfad), false)
            }
        }
    }
    Component {
        id: rechnen
        Column {
            spacing: 0
            Repeater {
                model: Array.isArray(wurzel.w) ? wurzel.w : [] // beim Wechsel steht kurz noch der alte Treffer hier
                Paar {
                    required property var modelData
                    name: modelData[0]
                    wert: modelData[1]
                    kopierbar: true
                }
            }
            Schrift {
                topPadding: 8
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                leise: true
                groesse: Optik.klein
                text: Sprache.t("Anklicken kopiert", "Click to copy")
            }
        }
    }
    // Die Einstellung gleich hier ändern, ohne das Fenster zu öffnen.
    Component {
        id: punkt
        Column {
            id: regelung
            readonly property var p: wurzel.w ?? ({})
            readonly property var wert: p.w ? Einstellungen.wert(p.w) : undefined
            spacing: 8
            Schalter {
                visible: regelung.p.art === "schalter"
                anchors.horizontalCenter: parent.horizontalCenter
                an: regelung.wert === true
                name: wurzel.e?.titel ?? ""
                onUmgeschaltet: neu => Einstellungen.setze(regelung.p.w, neu)
            }
            Regler {
                visible: regelung.p.art === "regler"
                readonly property real spanne: Math.max(0.001, (regelung.p.bis ?? 1) - (regelung.p.von ?? 0))
                width: parent.width
                height: 24
                rad: false
                name: wurzel.e?.titel ?? ""
                wert: visible ? (regelung.wert - regelung.p.von) / spanne : 0
                schritt: (regelung.p.schritt ?? 1) / spanne
                onBewegt: v => {
                    const n = Number(Math.min(regelung.p.bis, regelung.p.von + Math.round(v * spanne / regelung.p.schritt) * regelung.p.schritt).toFixed(2));
                    if (n !== regelung.wert)
                        Einstellungen.setze(regelung.p.w, n);
                }
            }
            Schrift {
                visible: regelung.p.art === "regler"
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                leise: true
                text: wurzel.e?.rechts ?? ""
            }
            Flow {
                visible: regelung.p.art === "wahl"
                width: parent.width
                spacing: 6
                Repeater {
                    model: regelung.p.art === "wahl" ? regelung.p.werte : []
                    Knopf {
                        required property var modelData
                        implicitHeight: 30
                        text: Sprache.t(modelData[1], modelData[2])
                        aktiv: regelung.wert === modelData[0]
                        onGedrueckt: Einstellungen.setze(regelung.p.w, modelData[0])
                    }
                }
            }
        }
    }
    Component {
        id: web
        Tat {
            was: "content_copy"
            Accessible.name: Sprache.t("Adresse kopieren", "Copy address")
            onGedrueckt: wurzel.tu(wurzel.e.zwei, false)
        }
    }
}

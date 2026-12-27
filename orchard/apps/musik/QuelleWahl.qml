import QtQuick
import qs.dienste
import qs.bausteine

// „Andere Quelle wählen“: für einen Titel aus dem Netz die gefundenen Videos zeigen (bestes zuerst,
// Unpassendes und Gesperrtes markiert). Antippen nimmt dieses Video als Quelle und lädt damit.
Blatt {
    id: wurzel

    property var titelDaten: null
    property var kandidaten: []
    property bool sucht: false
    property string fehler: ""

    function zeige(t) {
        titelDaten = t;
        kandidaten = [];
        fehler = "";
        sucht = true;
        auf();
        const id = t?.id ?? "";
        Bibliothek.rufe("laden_auswahl", { id: id }, o => {
            if (wurzel.titelDaten?.id !== id)
                return;
            wurzel.sucht = false;
            if (o.fehler !== undefined)
                wurzel.fehler = Sprache.t(o.fehler, o.error);
            else
                wurzel.kandidaten = o.kandidaten ?? [];
        });
    }
    function nimm(k) {
        Bibliothek.tue("laden_quelle", { id: titelDaten.id, video: k.video }, () => {
            Bibliothek.melde(Sprache.t("Wird mit der gewählten Quelle geladen.", "Downloading from the chosen source."), true);
            wurzel.zu();
        });
    }

    titel: Sprache.t("Andere Quelle wählen", "Choose another source")
    breite: 600

    Schrift {
        width: parent.width
        text: (wurzel.titelDaten?.titel ?? "") + " · " + (wurzel.titelDaten?.kuenstler ?? "") + ((wurzel.titelDaten?.dauer ?? 0) > 0 ? " · " + Bibliothek.zeit(wurzel.titelDaten.dauer) : "")
        font.weight: Font.Medium
        wrapMode: Text.Wrap
    }
    Schrift {
        width: parent.width
        text: Sprache.t("Gefundene Videos bei YouTube, das passendste zuerst. Der Ton wird ohne Umrechnen geladen.", "Videos found on YouTube, best match first. The audio is downloaded without conversion.")
        leise: true
        wrapMode: Text.Wrap
    }
    Schrift {
        visible: wurzel.sucht
        text: Sprache.t("Sucht …", "Searching …")
        leise: true
    }
    Schrift {
        width: parent.width
        visible: wurzel.fehler !== ""
        text: wurzel.fehler
        color: Optik.warnung
        wrapMode: Text.Wrap
    }
    Schrift {
        width: parent.width
        visible: !wurzel.sucht && wurzel.fehler === "" && wurzel.kandidaten.length === 0
        text: Sprache.t("Nichts gefunden.", "Nothing found.")
        leise: true
    }
    Column {
        width: parent.width
        spacing: 2
        Repeater {
            model: wurzel.kandidaten
            Rectangle {
                id: zeile
                required property var modelData
                readonly property real abweichung: (wurzel.titelDaten?.dauer ?? 0) > 0 && modelData.dauer > 0 ? modelData.dauer - wurzel.titelDaten.dauer : 0
                width: parent.width
                height: 52
                radius: Math.min(10, Optik.rundung)
                color: wahlMaus.containsMouse ? Optik.beruehrt : modelData.gewaehlt ? Qt.alpha(Optik.akzent, 0.12) : "transparent"
                opacity: modelData.gesperrt ? 0.5 : 1
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name + ", " + modelData.kanal
                Symbol {
                    id: zeichen
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    name: zeile.modelData.gesperrt ? "block" : zeile.modelData.passt ? "check_circle" : "help"
                    color: zeile.modelData.gesperrt ? Optik.warnung : zeile.modelData.passt ? Optik.akzent : Optik.leise
                    groesse: 20
                }
                Column {
                    anchors.left: zeichen.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Schrift {
                        width: parent.width
                        text: zeile.modelData.name
                        font.weight: Font.Medium
                    }
                    Schrift {
                        width: parent.width
                        text: [zeile.modelData.kanal, zeile.modelData.dauer > 0 ? Bibliothek.zeit(zeile.modelData.dauer) + (Math.abs(zeile.abweichung) >= 3 ? " (" + (zeile.abweichung > 0 ? "+" : "−") + Math.round(Math.abs(zeile.abweichung)) + " s)" : "") : "", zeile.modelData.gesperrt ? Sprache.t("ließ sich nicht laden", "could not be downloaded") : zeile.modelData.passt ? "" : Sprache.t("passt vielleicht nicht", "may not match")].filter(x => x !== "").join("  ·  ")
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    id: wahlMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.nimm(zeile.modelData)
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Symbole: installierte Symbol-Themen mit kleiner Vorschau. Die Wahl setzt
// Hypr.qml über orchard-symbole für GTK, Qt und KDE; Dock und Programmliste folgen nach einem Neustart der Shell.
ColumnLayout {
    id: wurzel
    spacing: 8

    property var daten: ({ standard: "", themen: [] })
    property bool geladen: false
    readonly property string wahl: Einstellungen.wert("optik.symbolThema", "automatisch")
    readonly property var standardThema: daten.themen.find(x => x.name === daten.standard) ?? null
    // Was die Shell gerade benutzt (orchard-start setzt es beim Start).
    readonly property string laeuft: Quickshell.env("QS_ICON_THEME") ?? ""
    readonly property string soll: {
        const e = wahl === "automatisch" ? standardThema : daten.themen.find(x => x.name === wahl || x.hell === wahl || x.dunkel === wahl);
        if (!e)
            return "";
        if (wahl === e.hell || wahl === e.dunkel)
            return wahl;
        return Optik.dunkel ? e.dunkel : e.hell;
    }
    readonly property bool neuNoetig: laeuft !== "" && soll !== "" && soll !== laeuft

    Process {
        command: ["orchard-symbole", "liste"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.daten = JSON.parse(text);
                } catch (x) {
                    console.warn("orchard-symbole: keine Liste");
                }
                wurzel.geladen = true;
            }
        }
    }
    property bool neustartFehler: false
    Process {
        id: neustart
        command: ["orchard-symbole", "neustart"]
        onExited: code => wurzel.neustartFehler = code !== 0
    }

    Repeater {
        model: [{ name: "automatisch", automatisch: true }].concat(wurzel.daten.themen)
        Karte {
            id: zeile
            required property var modelData
            readonly property var e: modelData.automatisch ? wurzel.standardThema : modelData
            readonly property bool gewaehlt: wurzel.wahl === modelData.name || (!modelData.automatisch && (wurzel.wahl === modelData.hell || wurzel.wahl === modelData.dunkel))
            Layout.fillWidth: true
            Layout.preferredHeight: 58
            beruehrt: maus.containsMouse
            border.width: gewaehlt ? 2 : 1
            border.color: gewaehlt ? Optik.akzent : Optik.kartenLinie
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: titel.text
            Accessible.checked: gewaehlt
            Keys.onSpacePressed: maus.waehle()
            Keys.onReturnPressed: maus.waehle()

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 14
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Schrift {
                        id: titel
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: zeile.modelData.automatisch ? Sprache.t("Automatisch", "Automatic") : zeile.modelData.titel
                        font.weight: zeile.gewaehlt ? Font.DemiBold : Font.Normal
                    }
                    Schrift {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        leise: true
                        groesse: Optik.klein
                        text: zeile.modelData.automatisch ? (wurzel.standardThema ? Sprache.t("Empfohlen: ", "Recommended: ") + wurzel.standardThema.titel : Sprache.t("Kein Symbol-Thema installiert", "No icon theme installed")) : zeile.e && zeile.e.hell !== zeile.e.dunkel ? Sprache.t("Passt sich hell und dunkel an", "Follows light and dark") : Sprache.t("Eine Variante", "One variant")
                    }
                }
                Row {
                    spacing: 6
                    Repeater {
                        model: zeile.e ? zeile.e.vorschau : []
                        Image {
                            required property string modelData
                            width: 26
                            height: 26
                            source: "file://" + modelData
                            sourceSize: Qt.size(52, 52)
                            asynchronous: true
                            smooth: true
                        }
                    }
                }
                Symbol {
                    Layout.preferredWidth: 22
                    name: zeile.gewaehlt ? "check_circle" : "radio_button_unchecked"
                    voll: zeile.gewaehlt
                    groesse: 20
                    color: zeile.gewaehlt ? Optik.akzent : Optik.leise
                }
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function waehle() {
                    Einstellungen.setze("optik.symbolThema", zeile.modelData.name);
                }
                onClicked: waehle()
            }
        }
    }

    // Die Shell liest das Thema nur beim Start: Neustart anbieten, statt still zu warten.
    Karte {
        visible: wurzel.neuNoetig
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.preferredHeight: hinweis.implicitHeight + 24
        RowLayout {
            id: hinweis
            anchors.verticalCenter: parent.verticalCenter
            x: 16
            width: parent.width - 28
            spacing: 12
            Symbol {
                name: "restart_alt"
                groesse: 20
                color: Optik.akzent
            }
            Schrift {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: wurzel.neustartFehler ? Sprache.t("Neu starten ging nicht: Die Oberfläche wurde nicht über die Anmeldung gestartet. Nach dem nächsten Anmelden gilt das Thema überall.", "Could not restart: the desktop was not started by the login. After the next login the theme applies everywhere.") : Sprache.t("Fremde Programme haben das neue Thema schon. Dock und Programmliste übernehmen es nach einem Neustart der Oberfläche (Fenster bleiben offen).", "Other apps already use the new theme. The dock and the app list follow after the desktop restarts (windows stay open).")
            }
            Knopf {
                text: Sprache.t("Neu starten", "Restart")
                symbol: "restart_alt"
                enabled: !neustart.running
                onGedrueckt: neustart.running = true
            }
        }
    }
    Schrift {
        visible: !wurzel.geladen
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Lese installierte Symbol-Themen …", "Reading installed icon themes …")
    }
}

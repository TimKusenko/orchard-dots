import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.dienste
import qs.bausteine

// Inhalt einer Mitteilung, für Banner und Zentrale gleich: Programmsymbol links (ohne Kreis),
// darüber Programmname und Zeit, Titel fett, Text, Bildvorschau rechts, Knöpfe und Antwortfeld.
// Der Text steht immer gleich weit eingerückt, auch wenn ein Programm kein Symbol mitschickt.
Item {
    id: wurzel

    property var m: null
    property bool schwebt: false // Maus darüber: Knöpfe und Schließen zeigen
    property bool aktionenImmer: false
    property bool zuZeigen: true // das kleine × beim Darüberfahren
    property int zeilen: 4
    property int mehr: 0 // zusammengefasste ältere Mitteilungen derselben App
    property bool vorschau: Einstellungen.wert("mitteilungen.vorschau", true)
    readonly property alias tippt: antwort.offen
    signal zu
    signal geantwortet

    readonly property int innen: 12
    readonly property int symbolGroesse: 32
    readonly property bool dringend: m?.urgency === NotificationUrgency.Critical
    // Symbolnamen und Pfade kommen beide als „image://icon/…" an.
    readonly property string roh: (m?.image ?? "").replace(/^image:\/\/icon\//, "")
    readonly property bool nurSymbol: roh !== "" && !/[\/:]/.test(roh)
    property bool kaputt: false // das mitgeschickte Bild gibt es nicht
    onRohChanged: kaputt = false
    readonly property string bild: nurSymbol || kaputt ? "" : _quelle(roh)
    readonly property string symbol: _quelle((nurSymbol ? roh : "") || m?.appIcon || (DesktopEntries.heuristicLookup(m?.desktopEntry || m?.appName || "")?.icon ?? ""))
    property bool symbolKaputt: false
    onSymbolChanged: symbolKaputt = false
    readonly property var aktionen: m?.actions.filter(a => a.identifier !== "default" && a.identifier !== "inline-reply" && a.text !== "") ?? []
    readonly property bool knoepfe: (aktionenImmer || schwebt || antwort.offen) && (aktionen.length > 0 || (m?.hasInlineReply ?? false))

    function _quelle(i) {
        if (!i)
            return "";
        return i.startsWith("/") ? Bild.url(i) : /^(file|image):/.test(i) ? i : i.includes(":") ? "" : Quickshell.iconPath(i, true);
    }

    implicitHeight: spalte.implicitHeight + 2 * innen
    Accessible.role: Accessible.Notification
    Accessible.name: Mitteilungen.appName(m) + ": " + (m?.summary ?? "") + " " + (m?.body ?? "")

    // Programmsymbol: ohne Hintergrund. Fehlt es, ein ruhiges Ersatzzeichen in der gleichen Größe.
    Item {
        id: symbolFeld
        x: wurzel.innen
        y: wurzel.innen + 1
        width: wurzel.symbolGroesse
        height: wurzel.symbolGroesse
        Image {
            id: symbolBild
            anchors.fill: parent
            visible: !ersatz.visible
            source: wurzel.symbol
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            onStatusChanged: if (status === Image.Error)
                Qt.callLater(() => wurzel.symbolKaputt = true)
        }
        Rectangle {
            id: ersatz
            anchors.fill: parent
            visible: wurzel.symbol === "" || wurzel.symbolKaputt
            radius: 8
            color: Qt.alpha(wurzel.dringend ? Optik.warnung : Optik.akzent, Optik.dunkel ? 0.24 : 0.16)
            Symbol {
                anchors.centerIn: parent
                name: wurzel.dringend ? "priority_high" : "notifications"
                voll: true
                groesse: 19
                color: wurzel.dringend ? Optik.warnung : Optik.akzent
            }
        }
    }

    ColumnLayout {
        id: spalte
        x: wurzel.innen + wurzel.symbolGroesse + 10
        y: wurzel.innen
        width: wurzel.width - x - wurzel.innen
        spacing: 1

        // Kopfzeile: PROGRAMM ······ jetzt
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Schrift {
                Layout.fillWidth: true
                text: Mitteilungen.appName(wurzel.m)
                groesse: Optik.klein
                leise: true
            }
            Schrift {
                text: Mitteilungen.wann(wurzel.m)
                visible: text !== ""
                groesse: Optik.klein
                leise: true
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 1
            spacing: 10
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 2
                Schrift {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: wurzel.m?.summary ?? ""
                    font.weight: Font.DemiBold
                    color: wurzel.dringend ? Optik.warnung : Optik.text
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Schrift {
                    Layout.fillWidth: true
                    visible: wurzel.vorschau && text !== ""
                    // Manche Programme schicken trotzdem Auszeichnung mit.
                    text: (wurzel.m?.body ?? "").replace(/<[^>]*>/g, "").trim()
                    wrapMode: Text.Wrap
                    maximumLineCount: wurzel.zeilen
                    lineHeight: 1.1
                    color: Qt.alpha(Optik.text, 0.82)
                }
                Schrift {
                    visible: wurzel.mehr > 0
                    text: wurzel.mehr === 1 ? Sprache.t("+1 weitere", "+1 more") : Sprache.t("+" + wurzel.mehr + " weitere", "+" + wurzel.mehr + " more")
                    groesse: Optik.klein
                    leise: true
                }
            }
            // Mitgeschicktes Bild als kleine Vorschau rechts.
            ClippingRectangle {
                Layout.alignment: Qt.AlignTop
                visible: wurzel.bild !== "" && wurzel.vorschau
                implicitWidth: 42
                implicitHeight: 42
                radius: 8
                color: Optik.erhoben
                Image {
                    anchors.fill: parent
                    source: parent.visible ? wurzel.bild : ""
                    sourceSize: Qt.size(84, 84)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    onStatusChanged: if (status === Image.Error)
                        Qt.callLater(() => wurzel.kaputt = true)
                }
            }
        }
        // Knöpfe der Mitteilung; Antworten öffnet ein Feld.
        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 8
            visible: wurzel.knoepfe && !antwort.offen
            spacing: 6
            Repeater {
                model: wurzel.knoepfe ? wurzel.aktionen : []
                Knopf {
                    required property var modelData
                    height: 28
                    text: modelData.text
                    onGedrueckt: modelData.invoke()
                }
            }
            Knopf {
                visible: wurzel.m?.hasInlineReply ?? false
                height: 28
                symbol: "reply"
                symbolGroesse: 16
                text: Sprache.t("Antworten", "Reply")
                onGedrueckt: {
                    antwort.offen = true;
                    antwort.feld.forceActiveFocus();
                }
            }
        }
        Item {
            id: antwortZeile
            Layout.fillWidth: true
            Layout.topMargin: 8
            visible: antwort.offen
            implicitHeight: 34
            Suchfeld {
                id: antwort
                property bool offen: false
                anchors.left: parent.left
                anchors.right: senden.left
                anchors.rightMargin: 6
                height: 34
                symbol: "reply"
                groesse: Optik.gross
                hinweis: wurzel.m?.inlineReplyPlaceholder || Sprache.t("Antwort schreiben", "Write a reply")
                onAngenommen: senden.gedrueckt()
                Keys.onEscapePressed: e => {
                    antwort.offen = false;
                    antwort.text = "";
                    e.accepted = true;
                }
            }
            Knopf {
                id: senden
                anchors.right: parent.right
                width: 34
                height: 34
                radius: 17
                aktiv: antwort.text.trim() !== ""
                symbol: "arrow_upward"
                Accessible.name: Sprache.t("Senden", "Send")
                onGedrueckt: {
                    if (antwort.text.trim() === "")
                        return;
                    Mitteilungen.antworte(wurzel.m, antwort.text);
                    antwort.text = "";
                    antwort.offen = false;
                    wurzel.geantwortet();
                }
            }
        }
    }

    // Schließen-Kreuz oben links auf der Ecke, nur unter der Maus.
    Item {
        x: -7
        y: -7
        width: 22
        height: 22
        visible: wurzel.zuZeigen && opacity > 0
        opacity: wurzel.schwebt ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: 11
            color: zuMaus.containsMouse ? Optik.beruehrt : Optik.grund
            border.width: 1
            border.color: Optik.linie
        }
        Symbol {
            anchors.centerIn: parent
            name: "close"
            groesse: 14
            color: Optik.text
        }
        MouseArea {
            id: zuMaus
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            onClicked: wurzel.zu()
        }
        Accessible.role: Accessible.Button
        Accessible.name: Sprache.t("Schließen", "Close")
    }
}

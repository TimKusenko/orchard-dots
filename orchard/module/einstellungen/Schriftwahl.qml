import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "finden.js" as Finden

// Auswahl aus allen installierten Schriften, jede in sich selbst gezeigt.
// fc-list läuft erst beim Aufklappen; ohne fc-list helfen Qts eigene Familien.
ColumnLayout {
    id: wurzel

    property string schluessel: ""
    property bool fest: false // nur feste Breite
    property bool leer: false // „wie die Oberfläche" erlaubt
    readonly property string wert: Einstellungen.wert(schluessel, "") ?? ""
    readonly property string gezeigt: wert !== "" ? wert : leer ? Optik.schrift : ""
    property bool offen: false
    property var alle: []
    readonly property var liste: Finden.filtere(alle, frage.text, fest && !nurQt, wert)
    property bool nurQt: false // ohne fc-list weiß man nicht, welche fest sind
    readonly property string probe: fest ? "0O 1lI {}[] => ~/ordner" : Sprache.t("Zwölf Boxkämpfer jagen Viktor", "Sphinx of black quartz, judge my vow")

    spacing: 8
    onOffenChanged: {
        if (offen && alle.length === 0)
            lesen.running = true;
        if (offen)
            Qt.callLater(insBild);
    }
    // Die aufgeklappte Liste ganz zeigen: die umgebende Seite so weit rollen, wie nötig.
    function insBild() {
        let f = parent;
        while (f && (f.contentY === undefined || f.contentItem === undefined))
            f = f.parent;
        if (!f)
            return;
        const unten = mapToItem(f.contentItem, 0, height).y;
        if (unten > f.contentY + f.height - 16)
            f.contentY = Math.max(0, Math.min(f.contentHeight - f.height, unten - f.height + 16));
    }

    Process {
        id: lesen
        command: ["fc-list", "--format", "%{family[0]}\t%{style[0]}\t%{spacing}\n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = Finden.schriften(text);
                if (l.length > 0)
                    wurzel.alle = l;
            }
        }
        onExited: code => {
            if (wurzel.alle.length === 0) {
                wurzel.nurQt = true;
                wurzel.alle = Qt.fontFamilies().filter(n => n[0] !== ".").map(n => ({ name: n, stile: 1, fest: false }));
            }
        }
    }

    // Die gewählte Schrift als großer Knopf, darin ein Satz in ihr selbst.
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 58
        radius: Math.max(8, Optik.kartenRundung - 6)
        color: kopfMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
        border.width: kopfMaus.activeFocus ? 2 : 1
        border.color: kopfMaus.activeFocus ? Optik.akzent : Optik.linie
        Accessible.role: Accessible.Button
        Accessible.name: Sprache.t("Schrift wählen: ", "Choose font: ") + (wurzel.gezeigt || "–")
        ColumnLayout {
            anchors {
                left: parent.left
                right: pfeil.left
                leftMargin: 14
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: wurzel.wert === "" && wurzel.leer ? Sprache.t("Wie die Oberfläche", "Same as the interface") + " · " + Optik.schrift : wurzel.gezeigt
                font.family: wurzel.gezeigt
                font.pixelSize: Optik.gross + 3
                font.weight: Font.DemiBold
                color: Optik.text
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Text {
                Layout.fillWidth: true
                text: wurzel.probe
                font.family: wurzel.gezeigt
                font.pixelSize: Optik.klein + 1
                color: Optik.leise
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
        Symbol {
            id: pfeil
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            name: wurzel.offen ? "expand_less" : "expand_more"
            color: Optik.leise
        }
        MouseArea {
            id: kopfMaus
            anchors.fill: parent
            hoverEnabled: true
            activeFocusOnTab: true
            cursorShape: Qt.PointingHandCursor
            Keys.onReturnPressed: wurzel.offen = !wurzel.offen
            Keys.onSpacePressed: wurzel.offen = !wurzel.offen
            onClicked: {
                Klang.spiele("klick");
                wurzel.offen = !wurzel.offen;
                if (wurzel.offen)
                    frage.feld.forceActiveFocus();
            }
        }
    }

    RowLayout {
        visible: wurzel.offen
        Layout.fillWidth: true
        spacing: 10
        Suchfeld {
            id: frage
            Layout.fillWidth: true
            hinweis: Sprache.t("Schrift suchen", "Search fonts")
            feld.Keys.onEscapePressed: text === "" ? wurzel.offen = false : text = ""
            onAngenommen: if (wurzel.liste.length > 0)
                Einstellungen.setze(wurzel.schluessel, wurzel.liste[0].name)
        }
        Schrift {
            leise: true
            groesse: Optik.klein
            text: lesen.running ? Sprache.t("Lese Schriften …", "Reading fonts …") : wurzel.liste.length + (wurzel.liste.length === 1 ? Sprache.t(" Schrift", " font") : Sprache.t(" Schriften", " fonts"))
        }
    }

    Rectangle {
        visible: wurzel.offen
        Layout.fillWidth: true
        Layout.preferredHeight: 300
        radius: Math.max(8, Optik.kartenRundung - 6)
        color: "transparent"
        border.width: 1
        border.color: Optik.linie
        clip: true
        ListView {
            id: schriften
            anchors.fill: parent
            anchors.margins: 4
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            reuseItems: true
            cacheBuffer: 0
            header: wurzel.leer ? leerZeile : null
            model: wurzel.liste
            delegate: Zeile {
                required property var modelData
                width: ListView.view.width
                familie: modelData.name
                titel: modelData.name
                zusatz: (modelData.fest && !wurzel.fest ? Sprache.t("feste Breite · ", "monospaced · ") : "") + (modelData.stile === 1 ? Sprache.t("1 Schnitt", "1 style") : modelData.stile + Sprache.t(" Schnitte", " styles"))
                an: wurzel.wert === modelData.name
                onGewaehlt: Einstellungen.setze(wurzel.schluessel, modelData.name)
            }
        }
    }
    Component {
        id: leerZeile
        Zeile {
            width: schriften.width
            familie: Optik.schrift
            titel: Sprache.t("Wie die Oberfläche", "Same as the interface")
            zusatz: Optik.schrift
            an: wurzel.wert === ""
            onGewaehlt: Einstellungen.setze(wurzel.schluessel, "")
        }
    }

    component Zeile: Rectangle {
        id: zeile
        property string familie
        property string titel
        property string zusatz
        property bool an: false
        signal gewaehlt
        height: 52
        radius: Math.max(6, Optik.kartenRundung - 8)
        color: an ? Optik.beruehrt : zMaus.containsMouse ? Optik.erhoben : "transparent"
        Accessible.role: Accessible.RadioButton
        Accessible.name: titel
        Accessible.checked: an
        ColumnLayout {
            anchors {
                left: parent.left
                right: haken.left
                leftMargin: 12
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 1
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: zeile.titel
                    font.family: zeile.familie
                    font.pixelSize: Optik.gross + 2
                    color: Optik.text
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    Layout.maximumWidth: zeile.width * 0.55
                }
                Text {
                    Layout.fillWidth: true
                    text: wurzel.probe
                    font.family: zeile.familie
                    font.pixelSize: Optik.gross
                    color: Optik.leise
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
            Schrift {
                Layout.fillWidth: true
                text: zeile.zusatz
                leise: true
                groesse: Optik.klein - 1
            }
        }
        Symbol {
            id: haken
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            name: "check"
            visible: zeile.an
            color: Optik.akzent
        }
        MouseArea {
            id: zMaus
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Klang.spiele("klick");
                zeile.gewaehlt();
            }
        }
    }
}

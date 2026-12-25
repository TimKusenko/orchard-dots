import QtQuick
import QtQuick.Window
import qs.dienste
import qs.bausteine

// Eine PDF-Seite: Bild aus dem Zwischenspeicher (scharf in der gezeigten Größe), darüber Fundstellen,
// Formularfelder und die Anmerkungen. Gedreht wird nur die Anzeige; Lagen gelten für die ungedrehte Seite.
Item {
    id: wurzel

    required property var modelData
    required property int index
    required property var vorschau
    readonly property var ref: modelData
    readonly property string schluessel: ref.q + "|" + ref.s
    readonly property bool quer: ref.drehen % 180 !== 0
    readonly property real innenB: ref.b * vorschau.massstab
    readonly property real innenH: ref.h * vorschau.massstab
    // Bildbreite in Stufen, damit beim Zoomen nicht jede Kleinigkeit neu gerechnet wird
    readonly property int stufe: Math.max(300, Math.min(3000, Math.ceil(innenB * (Screen.devicePixelRatio || 1) / 300) * 300))
    readonly property string bild: (vorschau.stand, vorschau.bilder[schluessel + "|" + stufe] ?? "")
    property string _gezeigt: ""
    readonly property bool sichtbar: y + height > ListView.view.contentY - 200 && y < ListView.view.contentY + ListView.view.height + 200
    readonly property var woerter: (vorschau.stand, vorschau.woerter[schluessel] ?? [])

    width: ListView.view.width
    height: (quer ? innenB : innenH) + 18
    onBildChanged: if (bild !== "")
        _gezeigt = bild
    onSichtbarChanged: bitte()
    onStufeChanged: bitte()
    Component.onCompleted: bitte()
    function bitte() {
        if (sichtbar && bild === "")
            vorschau.bitte(ref.q, ref.s, stufe);
    }

    Rectangle {
        id: blatt
        anchors.horizontalCenter: parent.horizontalCenter
        y: 6
        width: wurzel.quer ? wurzel.innenH : wurzel.innenB
        height: wurzel.quer ? wurzel.innenB : wurzel.innenH
        color: "#ffffff"
        radius: 2
        // weicher Schatten
        Rectangle {
            z: -1
            anchors.fill: parent
            anchors.margins: -1
            radius: 3
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.5 : 0.12)
        }
        Rectangle {
            visible: wurzel.vorschau.aktuelleSeite === wurzel.index && wurzel.vorschau.seiten.length > 1 && wurzel.vorschau.zeigeAktuelle
            anchors.fill: parent
            anchors.margins: -4
            z: -2
            radius: 5
            color: "transparent"
            border.width: 2
            border.color: Qt.alpha(Optik.akzent, 0.5)
        }

        Item {
            id: inhalt
            anchors.centerIn: parent
            width: wurzel.innenB
            height: wurzel.innenH
            rotation: wurzel.ref.drehen
            Behavior on rotation {
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.OutCubic
                }
            }
            Image {
                id: bildFlaeche
                anchors.fill: parent
                source: wurzel._gezeigt !== "" ? "file://" + wurzel._gezeigt : ""
                asynchronous: true
                cache: false
                smooth: true
                mipmap: false
                fillMode: Image.Stretch
            }
            // Noch nicht gerechnet
            Schrift {
                anchors.centerIn: parent
                visible: wurzel._gezeigt === ""
                text: Sprache.t("Seite %1", "Page %1").arg(wurzel.index + 1)
                color: "#9aa0aa"
            }
            // Fundstellen der Suche
            Repeater {
                model: wurzel.ref.q === wurzel.vorschau.pfad ? wurzel.vorschau.trefferAuf(wurzel.ref.s + 1) : []
                Rectangle {
                    required property var modelData
                    readonly property bool aktuell: modelData.aktuell
                    x: modelData.r[0] * inhalt.width - 2
                    y: modelData.r[1] * inhalt.height - 1
                    width: modelData.r[2] * inhalt.width + 4
                    height: modelData.r[3] * inhalt.height + 2
                    radius: 3
                    color: aktuell ? Qt.rgba(1, 0.62, 0.05, 0.55) : Qt.rgba(1, 0.86, 0.1, 0.38)
                    border.width: aktuell ? 1.5 : 0
                    border.color: "#e07b00"
                }
            }
            Malflaeche {
                id: mal
                anchors.fill: parent
                werkzeug: wurzel.vorschau.werkzeug
                liste: (wurzel.vorschau.stand, wurzel.vorschau.anmerkungen[wurzel.schluessel] ?? [])
                gewaehlt: wurzel.vorschau.gewaehlt.k === wurzel.schluessel ? wurzel.vorschau.gewaehlt.i : -1
                woerter: wurzel.woerter
                skala: wurzel.vorschau.massstab
                farbe: wurzel.vorschau.farbe
                markierFarbe: wurzel.vorschau.markierFarbe
                breite: wurzel.vorschau.breite
                schrift: 14
                unterschrift: wurzel.vorschau.unterschrift
                onNeu: an => wurzel.vorschau.neu(wurzel.schluessel, an)
                onAendere: (i, an) => wurzel.vorschau.aendere(wurzel.schluessel, i, an)
                onEntferne: i => wurzel.vorschau.entferne(wurzel.schluessel, i)
                onWaehle: i => wurzel.vorschau.gewaehlt = { k: wurzel.schluessel, i: i }
                onAuswahlTextChanged: if (auswahlText !== "")
                    wurzel.vorschau.auswahlText = auswahlText
                onFertigGeschrieben: wurzel.vorschau.zurueckFokus()
                HoverHandler {
                    onHoveredChanged: if (hovered)
                        wurzel.vorschau.brauchtWoerter(wurzel.ref.q, wurzel.ref.s)
                }
                Connections {
                    target: wurzel.vorschau
                    function onAuswahlWeg() {
                        mal.auswahlWeg();
                    }
                }
            }
            // Formularfelder (nur die der geöffneten Datei)
            Repeater {
                model: wurzel.ref.q === wurzel.vorschau.pfad ? wurzel.vorschau.felder.filter(f => f.seite === wurzel.ref.s + 1) : []
                Item {
                    id: feld
                    required property var modelData
                    readonly property string wert: (wurzel.vorschau.stand, wurzel.vorschau.werte[modelData.name] ?? modelData.wert)
                    x: modelData.r[0] * inhalt.width
                    y: modelData.r[1] * inhalt.height
                    width: modelData.r[2] * inhalt.width
                    height: modelData.r[3] * inhalt.height
                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0.36, 0.55, 0.94, eingabe.activeFocus ? 0.16 : 0.09)
                        border.width: eingabe.activeFocus ? 1.5 : 1
                        border.color: Qt.rgba(0.36, 0.55, 0.94, 0.6)
                        radius: 2
                    }
                    TextInput {
                        id: eingabe
                        visible: feld.modelData.art === "text" || feld.modelData.art === "wahl"
                        anchors.fill: parent
                        anchors.leftMargin: 3
                        anchors.rightMargin: 3
                        verticalAlignment: TextInput.AlignVCenter
                        readOnly: feld.modelData.nur
                        clip: true
                        text: feld.wert
                        color: "#111111"
                        font.family: "Helvetica"
                        font.pixelSize: Math.max(7, Math.min(parent.height * 0.62, 12 * wurzel.vorschau.massstab))
                        selectByMouse: true
                        onTextEdited: wurzel.vorschau.setzeFeld(feld.modelData.name, text)
                        Keys.onTabPressed: e => {
                            nextItemInFocusChain(true).forceActiveFocus();
                        }
                    }
                    Symbol {
                        visible: feld.modelData.art === "haken" || feld.modelData.art === "rund"
                        anchors.centerIn: parent
                        name: feld.wert !== "/Off" && feld.wert !== "" ? "check" : ""
                        groesse: parent.height * 0.9
                        color: "#111111"
                    }
                    MouseArea {
                        enabled: (feld.modelData.art === "haken" || feld.modelData.art === "rund") && !feld.modelData.nur
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.vorschau.setzeFeld(feld.modelData.name, feld.wert !== "/Off" && feld.wert !== "" ? "/Off" : feld.modelData.an)
                    }
                }
            }
        }
    }
}

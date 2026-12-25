import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.karten
import "../widgets/einrasten.js" as Masse

// Einstellungen → Widgets: verkleinerter Bildschirm mit Raster. Nur hier werden Karten angeordnet:
// ziehen zum Verschieben, antippen zum Auswählen (Größe, Entfernen), unten hinzufügen, „Zurücksetzen“.
// Mit Fokus auf der Vorschau: Leertaste wählt die nächste Karte, Pfeiltasten verschieben die gewählte Karte ums Raster, Entf entfernt sie.
// Gespeichert wird wie bisher in widgets.liste ({ id, x, y, groesse }); der Schreibtisch zeigt es sofort.
ColumnLayout {
    id: wurzel
    spacing: 12

    readonly property var liste: Einstellungen.wert("widgets.liste", []).filter(w => w && Karten.karte(w.id))
    readonly property var frei: Karten.alle.filter(k => !liste.some(w => w.id === k.id))
    readonly property string uhrStil: {
        const s = Einstellungen.wert("widgets.uhrStil", "karte");
        return s === "gross" || s === "analog" ? s : "karte";
    }
    readonly property bool einrasten: Einstellungen.wert("widgets.einrasten", true)
    readonly property int raster: 20
    // Echter Bildschirm, im Rahmen verkleinert.
    readonly property real schirmB: Quickshell.screens[0]?.width ?? 1366
    readonly property real schirmH: Quickshell.screens[0]?.height ?? 768
    readonly property real oben: Flaechen.obenBelegt + 10
    readonly property real s: rahmen.width / schirmB
    property string gewaehlt: ""
    readonly property var gewaehlteKarte: Karten.karte(gewaehlt)
    readonly property var gewaehlterEintrag: liste.find(w => w.id === gewaehlt) ?? null
    onListeChanged: if (gewaehlt !== "" && !gewaehlterEintrag)
        gewaehlt = ""

    function mass(w) {
        return Masse.masse(w.id, uhrStil, w.groesse, Karten.breite, Karten.hoehe(w.id));
    }
    function aendere(id, felder) {
        Einstellungen.setze("widgets.liste", liste.map(w => w.id === id ? Object.assign({}, w, felder) : w));
    }
    function entferne(id) {
        Einstellungen.setze("widgets.liste", liste.filter(w => w.id !== id));
    }
    function fuegeHinzu(id) {
        // Vorschlag aus dem Katalog, aber nie auf eine andere Karte (Größen und Uhrstil zählen mit).
        const p = Karten.platz(id, liste), m = mass(p), o = Masse.lage(p.x, p.y, m.b, m.h, schirmB, schirmH, oben);
        const f = Masse.freiNahe(o.x, o.y, m.b, m.h, andere(id), schirmB, schirmH, oben, raster) ?? o;
        Einstellungen.setze("widgets.liste", liste.concat([Object.assign({ id: id }, Masse.anteil(f.x, f.y, m.b, m.h, schirmB, schirmH, oben))]));
        gewaehlt = id;
    }
    // Karte an echter Pixelstelle ablegen: einrasten und als Anteil speichern.
    function lege(id, x, y) {
        const w = liste.find(e => e.id === id);
        if (!w)
            return;
        const m = mass(w);
        const a = Masse.ablegen(x, y, m.b, m.h, andere(id), schirmB, schirmH, oben, Karten.luecke, einrasten, raster);
        aendere(id, { x: a.x, y: a.y });
    }
    function andere(id) {
        return liste.filter(e => e.id !== id).map(e => {
            const em = mass(e), o = Masse.lage(e.x, e.y, em.b, em.h, schirmB, schirmH, oben);
            return { x: o.x, y: o.y, b: em.b, h: em.h };
        });
    }
    // Pfeiltasten: ein Rasterschritt; liegt dort schon eine Karte, bleibt sie stehen.
    function schiebe(dx, dy) {
        const w = gewaehlterEintrag;
        if (!w)
            return;
        const m = mass(w), o = Masse.lage(w.x, w.y, m.b, m.h, schirmB, schirmH, oben);
        const nx = Math.max(10, Math.min(schirmB - 10 - m.b, o.x + dx * raster)), ny = Math.max(oben, Math.min(schirmH - 10 - m.h, o.y + dy * raster));
        if (!Masse.ueberdeckt(nx, ny, m.b, m.h, andere(w.id)))
            aendere(w.id, Masse.anteil(nx, ny, m.b, m.h, schirmB, schirmH, oben));
    }
    // Größe wechseln: wächst die Karte in eine andere hinein, rückt sie an die nächste freie Stelle.
    function groesse(id, g) {
        const w = liste.find(e => e.id === id);
        if (!w)
            return;
        const alt = mass(w), o = Masse.lage(w.x, w.y, alt.b, alt.h, schirmB, schirmH, oben);
        const neu = mass(Object.assign({}, w, { groesse: g }));
        const f = Masse.freiNahe(o.x, o.y, neu.b, neu.h, andere(id), schirmB, schirmH, oben, raster) ?? o;
        aendere(id, Object.assign({ groesse: g }, Masse.anteil(f.x, f.y, neu.b, neu.h, schirmB, schirmH, oben)));
    }

    // Der verkleinerte Bildschirm.
    Rectangle {
        id: rahmen
        Layout.preferredWidth: Math.min(wurzel.width, 600)
        Layout.preferredHeight: Math.round(Layout.preferredWidth * wurzel.schirmH / wurzel.schirmB)
        radius: Math.max(8, Optik.kartenRundung - 2)
        color: Optik.grund
        clip: true
        activeFocusOnTab: true
        Accessible.role: Accessible.Pane
        Accessible.name: Sprache.t("Vorschau des Schreibtischs", "Desktop preview")
        Keys.onPressed: e => {
            const r = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[e.key];
            if (e.key === Qt.Key_Space && wurzel.liste.length > 0) {
                const i = wurzel.liste.findIndex(w => w.id === wurzel.gewaehlt);
                wurzel.gewaehlt = wurzel.liste[(i + 1) % wurzel.liste.length].id;
                e.accepted = true;
            } else if (r && wurzel.gewaehlt !== "") {
                wurzel.schiebe(r[0], r[1]);
                e.accepted = true;
            } else if ((e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) && wurzel.gewaehlt !== "") {
                wurzel.entferne(wurzel.gewaehlt);
                e.accepted = true;
            } else if (e.key === Qt.Key_Escape && wurzel.gewaehlt !== "") {
                wurzel.gewaehlt = "";
                e.accepted = true;
            }
        }

        Image {
            anchors.fill: parent
            source: Bild.quelle
            sourceSize.width: 600
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
        // Leiste, so hoch wie in echt.
        Rectangle {
            visible: Flaechen.leistePlatz > 0
            width: parent.width
            height: Math.max(3, Flaechen.leisteHoehe * wurzel.s)
            y: Flaechen.untenBelegt > 0 ? parent.height - height : 0
            color: Qt.alpha(Optik.grund, 0.75)
        }
        // Raster: ruhig im Hintergrund, beim Ziehen deutlicher.
        Canvas {
            id: gitter
            anchors.fill: parent
            opacity: wurzel._zieht ? 0.9 : 0.35
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const schritt = wurzel.raster * 2 * wurzel.s;
                if (schritt < 4)
                    return;
                c.strokeStyle = Optik.linie;
                c.lineWidth = 1;
                c.beginPath();
                for (let x = 10 * wurzel.s; x < width; x += schritt) {
                    c.moveTo(Math.round(x) + 0.5, 0);
                    c.lineTo(Math.round(x) + 0.5, height);
                }
                for (let y = wurzel.oben * wurzel.s; y < height; y += schritt) {
                    c.moveTo(0, Math.round(y) + 0.5);
                    c.lineTo(width, Math.round(y) + 0.5);
                }
                c.stroke();
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: Optik
                function onDunkelChanged() {
                    gitter.requestPaint();
                }
            }
        }
        // Klick neben die Karten hebt die Auswahl auf.
        TapHandler {
            onTapped: {
                const p = point.position;
                let drauf = false;
                for (let i = 0; i < teile.count; i++) {
                    const t = teile.itemAt(i);
                    if (t && p.x >= t.x && p.x <= t.x + t.width && p.y >= t.y && p.y <= t.y + t.height)
                        drauf = true;
                }
                if (!drauf)
                    wurzel.gewaehlt = "";
                rahmen.forceActiveFocus();
            }
        }

        Repeater {
            id: teile
            model: ScriptModel {
                values: wurzel.liste
                objectProp: "id"
            }
            Rectangle {
                id: teil
                required property var modelData
                readonly property var karte: Karten.karte(modelData.id)
                readonly property var m: wurzel.mass(modelData)
                readonly property var ort: Masse.lage(modelData.x, modelData.y, m.b, m.h, wurzel.schirmB, wurzel.schirmH, wurzel.oben)
                readonly property bool an: wurzel.gewaehlt === modelData.id
                width: Math.round(m.b * wurzel.s)
                height: Math.round(m.h * wurzel.s)
                x: Math.round(ort.x * wurzel.s)
                y: Math.round(ort.y * wurzel.s)
                z: zug.active ? 2 : an ? 1 : 0
                radius: Math.max(3, Optik.kartenRundung * wurzel.s)
                color: Qt.alpha(Optik.grund, zug.active ? 0.95 : 0.86)
                border.width: an ? 2 : 1
                border.color: an ? Optik.akzent : Optik.kartenLinie
                scale: zug.active ? 1.04 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t(karte.de, karte.en)
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 6
                    spacing: 1
                    Symbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: teil.karte.symbol
                        groesse: Math.max(12, Math.min(22, teil.height * 0.32))
                        color: teil.an ? Optik.akzent : Optik.text
                    }
                    Schrift {
                        width: parent.width
                        visible: teil.height >= 34
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        groesse: Math.max(9, Optik.klein - 1)
                        text: Sprache.t(teil.karte.de, teil.karte.en)
                    }
                }
                HoverHandler {
                    cursorShape: zug.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                }
                TapHandler {
                    onTapped: {
                        wurzel.gewaehlt = teil.modelData.id;
                        rahmen.forceActiveFocus();
                    }
                }
                DragHandler {
                    id: zug
                    xAxis.minimum: 0
                    xAxis.maximum: rahmen.width - teil.width
                    yAxis.minimum: 0
                    yAxis.maximum: rahmen.height - teil.height
                    onActiveChanged: {
                        wurzel._zieht = active;
                        if (active) {
                            wurzel.gewaehlt = teil.modelData.id;
                            rahmen.forceActiveFocus();
                            return;
                        }
                        const px = teil.x / wurzel.s, py = teil.y / wurzel.s;
                        teil.x = Qt.binding(() => Math.round(teil.ort.x * wurzel.s));
                        teil.y = Qt.binding(() => Math.round(teil.ort.y * wurzel.s));
                        wurzel.lege(teil.modelData.id, px, py);
                    }
                }
            }
        }
        Schrift {
            anchors.centerIn: parent
            visible: wurzel.liste.length === 0
            text: Sprache.t("Keine Widgets – unten hinzufügen.", "No widgets – add some below.")
            color: Optik.text
        }
        // Der Rahmen rundet die Ecken nicht mit ab; eine feine Linie verbirgt die Kante.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: rahmen.activeFocus ? 2 : 1
            border.color: rahmen.activeFocus ? Optik.akzent : Optik.linie
        }
    }
    property bool _zieht: false

    // Gewählte Karte: Größe und Entfernen.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 34
        spacing: 10
        Symbol {
            visible: wurzel.gewaehlteKarte !== null
            name: wurzel.gewaehlteKarte?.symbol ?? ""
            groesse: 18
            color: Optik.akzent
        }
        Schrift {
            Layout.fillWidth: true
            elide: Text.ElideRight
            wrapMode: wurzel.gewaehlteKarte ? Text.NoWrap : Text.Wrap
            leise: wurzel.gewaehlteKarte === null
            groesse: wurzel.gewaehlteKarte ? Optik.gross : Optik.klein
            text: wurzel.gewaehlteKarte ? Sprache.t(wurzel.gewaehlteKarte.de, wurzel.gewaehlteKarte.en) : Sprache.t("Ziehen zum Verschieben, antippen für Größe und Entfernen. Auf dem Schreibtisch liegen die Widgets fest.", "Drag to move, tap for size and removal. On the desktop the widgets stay put.")
        }
        Segment {
            visible: wurzel.gewaehlterEintrag !== null
            werte: [["klein", "Klein", "Small"], ["mittel", "Mittel", "Medium"], ["gross", "Groß", "Large"]]
            wert: wurzel.gewaehlterEintrag?.groesse ?? "mittel"
            onGewaehlt: neu => wurzel.groesse(wurzel.gewaehlt, neu)
        }
        Knopf {
            visible: wurzel.gewaehlterEintrag !== null
            symbol: "delete"
            text: Sprache.t("Entfernen", "Remove")
            onGedrueckt: wurzel.entferne(wurzel.gewaehlt)
        }
    }

    // Hinzufügen.
    Schrift {
        visible: wurzel.frei.length > 0
        text: Sprache.t("Hinzufügen", "Add")
        font.weight: Font.DemiBold
    }
    Flow {
        Layout.fillWidth: true
        visible: wurzel.frei.length > 0
        spacing: 6
        Repeater {
            model: wurzel.frei
            Knopf {
                required property var modelData
                symbol: modelData.symbol
                text: Sprache.t(modelData.de, modelData.en)
                Accessible.name: Sprache.t(modelData.de + " hinzufügen", "Add " + modelData.en)
                onGedrueckt: wurzel.fuegeHinzu(modelData.id)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Item {
            Layout.fillWidth: true
        }
        Knopf {
            symbol: "restart_alt"
            text: Sprache.t("Zurücksetzen", "Reset")
            Accessible.name: Sprache.t("Anordnung zurücksetzen", "Reset layout")
            onGedrueckt: {
                wurzel.gewaehlt = "";
                Einstellungen.zuruecksetzen("widgets.liste");
            }
        }
    }
}

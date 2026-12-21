import QtQuick
import QtQuick.Effects
import qs.dienste
import qs.bausteine

// Ein Bild groß: zoomen (Rad, Geste, Doppelklick), ziehen, vor und zurück, Diashow, Bearbeiten.
// Bearbeitet wird nur die Vorschau; gespeichert wird immer eine Kopie.
FocusScope {
    id: wurzel

    required property var fotos
    property int stelle: -1
    readonly property var e: stelle >= 0 ? fotos.alle[stelle] ?? null : null
    property string ersatz: "" // umgewandelte Kopie für Formate, die Qt nicht lesen kann
    property real zoom: 1 // 1 = passt ins Fenster
    property bool diashow: false
    property bool bearbeitet: false
    // Bearbeiten
    property int drehen: 0
    property bool schneidet: false
    property rect schnitt: Qt.rect(0, 0, 1, 1)
    property real hell: 0
    property real kontrast: 0
    readonly property bool veraendert: drehen !== 0 || hell !== 0 || kontrast !== 0 || schnitt !== Qt.rect(0, 0, 1, 1)
    signal zu

    visible: stelle >= 0
    onStelleChanged: neu()
    function neu() {
        zoom = 1;
        bild.x = 0;
        bild.y = 0;
        ersatz = "";
        zuruecksetzen();
        if (e && !e.qt)
            fotos.umwandeln(e.p, p => {
                if (wurzel.e && wurzel.e.p !== p)
                    return;
            }, wurzel);
    }
    function zuruecksetzen() {
        drehen = 0;
        hell = 0;
        kontrast = 0;
        schnitt = Qt.rect(0, 0, 1, 1);
        schneidet = false;
    }
    function weiter(um) {
        if (fotos.alle.length === 0)
            return;
        stelle = (stelle + um + fotos.alle.length) % fotos.alle.length;
    }
    function zoomeUm(f, px, py) {
        const alt = zoom, z = Math.max(1, Math.min(12, zoom * f));
        // Der Punkt unter der Maus bleibt, wo er ist.
        const cx = px - buehne.width / 2, cy = py - buehne.height / 2;
        bild.x = z === 1 ? 0 : cx - (cx - bild.x) * z / alt;
        bild.y = z === 1 ? 0 : cy - (cy - bild.y) * z / alt;
        zoom = z;
        grenzen();
    }
    function grenzen() {
        const rx = Math.max(0, (rahmen.width * zoom - buehne.width) / 2), ry = Math.max(0, (rahmen.height * zoom - buehne.height) / 2);
        bild.x = Math.max(-rx, Math.min(rx, bild.x));
        bild.y = Math.max(-ry, Math.min(ry, bild.y));
    }
    function speichern() {
        fotos.bearbeite({ pfad: e.p, drehen: drehen, schnitt: [schnitt.x, schnitt.y, schnitt.width, schnitt.height], hell: hell, kontrast: kontrast });
        bearbeitet = false;
    }

    Keys.onPressed: k => {
        k.accepted = true;
        if (k.key === Qt.Key_Escape) {
            if (diashow)
                diashow = false;
            else if (bearbeitet)
                bearbeitet = false;
            else
                wurzel.zu();
        } else if (bearbeitet)
            k.accepted = false;
        else if (k.key === Qt.Key_Right || k.key === Qt.Key_Down)
            weiter(1);
        else if (k.key === Qt.Key_Left || k.key === Qt.Key_Up)
            weiter(-1);
        else if (k.key === Qt.Key_Space)
            diashow = !diashow;
        else if (k.key === Qt.Key_Plus || k.key === Qt.Key_Equal)
            zoomeUm(1.4, buehne.width / 2, buehne.height / 2);
        else if (k.key === Qt.Key_Minus)
            zoomeUm(1 / 1.4, buehne.width / 2, buehne.height / 2);
        else if (k.key === Qt.Key_0)
            zoomeUm(1 / zoom, 0, 0);
        else if (k.key === Qt.Key_E)
            bearbeitet = true;
        else if (k.key === Qt.Key_Delete)
            fotos.wegwerfen(stelle);
        else
            k.accepted = false;
    }
    Timer {
        interval: 4000
        running: wurzel.diashow && wurzel.visible
        repeat: true
        onTriggered: wurzel.weiter(1)
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.04, 0.05, wurzel.diashow ? 1 : 0.96)
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.oeffnen
            }
        }
    }

    // Bühne
    Item {
        id: buehne
        anchors {
            fill: parent
            rightMargin: wurzel.bearbeitet ? seite.width + 20 : 0
        }
        clip: true
        Item {
            id: bild
            width: buehne.width
            height: buehne.height
            Behavior on x {
                enabled: !ziehen.active && Bewegung.an
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Behavior on y {
                enabled: !ziehen.active && Bewegung.an
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            // Das gedrehte Bild, so groß wie es ins Fenster passt
            Item {
                id: rahmen
                readonly property bool quer: wurzel.drehen % 180 !== 0
                readonly property real qb: quer ? foto.implicitHeight : foto.implicitWidth
                readonly property real qh: quer ? foto.implicitWidth : foto.implicitHeight
                readonly property real f: qb > 0 && qh > 0 ? Math.min((buehne.width - 40) / qb, (buehne.height - (wurzel.diashow ? 0 : 170)) / qh, 1) : 1
                anchors.centerIn: parent
                anchors.verticalCenterOffset: wurzel.diashow ? 0 : -6
                width: qb * f
                height: qh * f
                scale: wurzel.zoom
                Behavior on scale {
                    enabled: Bewegung.an && !geste.active
                    NumberAnimation {
                        duration: Bewegung.effekt
                        easing.type: Easing.OutCubic
                    }
                }
                Image {
                    id: foto
                    anchors.centerIn: parent
                    width: rahmen.quer ? parent.height : parent.width
                    height: rahmen.quer ? parent.width : parent.height
                    rotation: wurzel.drehen
                    source: wurzel.e ? (wurzel.e.qt ? wurzel.fotos.url(wurzel.e.p) : wurzel.ersatz !== "" ? wurzel.fotos.url(wurzel.ersatz) : "") : ""
                    sourceSize: wurzel.zoom > 1.05 ? undefined : Qt.size(Math.min(3840, buehne.width * 1.5), Math.min(3840, buehne.height * 1.5))
                    asynchronous: true
                    autoTransform: true
                    retainWhileLoading: true
                    smooth: true
                    mipmap: true
                    layer.enabled: wurzel.hell !== 0 || wurzel.kontrast !== 0
                    layer.effect: MultiEffect {
                        brightness: wurzel.hell
                        contrast: wurzel.kontrast
                    }
                }
                Zuschnitt {
                    anchors.fill: parent
                    visible: wurzel.schneidet
                    schnitt: wurzel.schnitt
                    onGeaendert: r => wurzel.schnitt = r
                }
                // Außerhalb des Zuschnitts abdunkeln, auch wenn gerade nicht geschnitten wird
                Rectangle {
                    visible: !wurzel.schneidet && wurzel.schnitt !== Qt.rect(0, 0, 1, 1)
                    x: wurzel.schnitt.x * parent.width
                    y: wurzel.schnitt.y * parent.height
                    width: wurzel.schnitt.width * parent.width
                    height: wurzel.schnitt.height * parent.height
                    color: "transparent"
                    border.width: 2
                    border.color: Optik.akzent
                }
            }
        }
        Column {
            anchors.centerIn: parent
            visible: foto.status === Image.Error || foto.status === Image.Null && wurzel.e && !wurzel.e.qt
            spacing: 10
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                name: foto.status === Image.Error ? "broken_image" : "hourglass"
                groesse: 64
                color: "#c8c8d0"
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                text: foto.status === Image.Error ? Sprache.t("Dieses Bild lässt sich nicht zeigen.", "This image cannot be shown.") : Sprache.t("Wird vorbereitet …", "Preparing …")
                color: "#c8c8d0"
            }
        }
        // Rad und Geste zoomen, Ziehen verschiebt, Doppelklick wechselt zwischen passend und doppelt
        WheelHandler {
            enabled: !wurzel.schneidet
            onWheel: w => {
                if (w.modifiers & Qt.ControlModifier || wurzel.zoom > 1 || Math.abs(w.angleDelta.y) < 120 && w.pixelDelta.y !== 0 && false)
                    wurzel.zoomeUm(Math.pow(1.0018, w.angleDelta.y), w.x, w.y);
                else if (Math.abs(w.angleDelta.y) >= 60)
                    wurzel.weiter(w.angleDelta.y < 0 ? 1 : -1);
                else
                    wurzel.zoomeUm(Math.pow(1.0018, w.angleDelta.y), w.x, w.y);
            }
        }
        PinchHandler {
            id: geste
            target: null
            enabled: !wurzel.schneidet
            property real anfang: 1
            onActiveChanged: anfang = wurzel.zoom
            onActiveScaleChanged: if (active)
                wurzel.zoomeUm(anfang * activeScale / wurzel.zoom, centroid.position.x, centroid.position.y)
        }
        DragHandler {
            id: ziehen
            target: wurzel.zoom > 1 ? bild : null
            enabled: !wurzel.schneidet
            onActiveChanged: if (!active)
                wurzel.grenzen()
        }
        TapHandler {
            enabled: !wurzel.schneidet
            onDoubleTapped: p => wurzel.zoomeUm(wurzel.zoom > 1 ? 1 / wurzel.zoom : 2, p.position.x, p.position.y)
            onTapped: if (wurzel.diashow)
                wurzel.diashow = false
        }
    }

    // Kopf: Name und Datum
    Column {
        visible: !wurzel.diashow
        x: 24
        y: 18
        width: parent.width - 120
        Schrift {
            width: parent.width
            text: wurzel.e ? wurzel.e.p.slice(wurzel.e.p.lastIndexOf("/") + 1) : ""
            color: "#f4f4f6"
            groesse: Optik.gross + 2
            font.weight: Font.DemiBold
            elide: Text.ElideMiddle
        }
        Schrift {
            text: wurzel.e ? new Date(wurzel.e.d * 1000).toLocaleString(Sprache.gebiet, Sprache.t("dddd, d. MMMM yyyy, HH:mm", "dddd, d MMMM yyyy, HH:mm")) + "  ·  " + (wurzel.stelle + 1) + " / " + wurzel.fotos.alle.length : ""
            color: "#b0b0b8"
            groesse: Optik.klein
        }
    }
    Knopf {
        visible: !wurzel.diashow
        anchors.right: parent.right
        anchors.rightMargin: wurzel.bearbeitet ? seite.width + 36 : 18
        y: 16
        symbol: "close"
        Accessible.name: Sprache.t("Schließen", "Close")
        onGedrueckt: wurzel.zu()
    }

    // Leiste unten
    Rectangle {
        id: leiste
        visible: !wurzel.diashow && !wurzel.bearbeitet
        anchors.horizontalCenter: buehne.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: knoepfe.implicitWidth + 16
        height: 50
        radius: 25
        color: Qt.rgba(0.16, 0.16, 0.19, 0.86)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)
        Row {
            id: knoepfe
            anchors.centerIn: parent
            spacing: 2
            component Taste: Knopf {
                flach: true
                height: 38
                width: 42
                Accessible.name: tipp
                property string tipp
            }
            Taste {
                symbol: "chevron_left"
                tipp: Sprache.t("Zurück", "Previous")
                onGedrueckt: wurzel.weiter(-1)
            }
            Taste {
                symbol: "chevron_right"
                tipp: Sprache.t("Weiter", "Next")
                onGedrueckt: wurzel.weiter(1)
            }
            Rectangle {
                width: 1
                height: 24
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(1, 1, 1, 0.15)
            }
            Taste {
                symbol: "zoom_in"
                tipp: Sprache.t("Vergrößern", "Zoom in")
                onGedrueckt: wurzel.zoomeUm(1.5, buehne.width / 2, buehne.height / 2)
            }
            Taste {
                symbol: "zoom_out"
                tipp: Sprache.t("Verkleinern", "Zoom out")
                enabled: wurzel.zoom > 1
                onGedrueckt: wurzel.zoomeUm(1 / 1.5, buehne.width / 2, buehne.height / 2)
            }
            Taste {
                symbol: "tune"
                tipp: Sprache.t("Bearbeiten (E)", "Edit (E)")
                onGedrueckt: wurzel.bearbeitet = true
            }
            Taste {
                symbol: "slideshow"
                tipp: Sprache.t("Diashow (Leertaste)", "Slideshow (Space)")
                onGedrueckt: wurzel.diashow = true
            }
            Taste {
                symbol: "wallpaper"
                tipp: Sprache.t("Als Hintergrund", "Set as wallpaper")
                onGedrueckt: wurzel.fotos.hintergrund(wurzel.e.p)
            }
            Rectangle {
                width: 1
                height: 24
                anchors.verticalCenter: parent.verticalCenter
                color: Qt.rgba(1, 1, 1, 0.15)
            }
            Taste {
                symbol: "delete"
                tipp: Sprache.t("In den Papierkorb (Entf)", "Move to trash (Del)")
                onGedrueckt: wurzel.fotos.wegwerfen(wurzel.stelle)
            }
        }
    }

    // Bearbeiten
    Karte {
        id: seite
        visible: wurzel.bearbeitet
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 12
        width: 290
        height: parent.height - 24
        radius: Optik.kartenRundung + 4
        color: Qt.rgba(0.16, 0.16, 0.19, 0.92)
        Column {
            x: 18
            y: 18
            width: parent.width - 36
            spacing: 14
            Schrift {
                text: Sprache.t("Bearbeiten", "Edit")
                groesse: Optik.gross + 4
                font.weight: Font.Bold
                color: "#f4f4f6"
            }
            Schrift {
                width: parent.width
                text: Sprache.t("Gespeichert wird eine Kopie, das Original bleibt.", "A copy is saved, the original stays.")
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: "#b0b0b8"
                groesse: Optik.klein
            }
            component Titel: Schrift {
                color: "#d8d8de"
                font.weight: Font.DemiBold
                groesse: Optik.klein + 1
            }
            Titel {
                text: Sprache.t("Drehen und Zuschneiden", "Rotate and crop")
            }
            Row {
                spacing: 6
                Knopf {
                    symbol: "rotate_left"
                    Accessible.name: Sprache.t("Nach links drehen", "Rotate left")
                    onGedrueckt: {
                        wurzel.drehen = (wurzel.drehen + 270) % 360;
                        wurzel.schnitt = Qt.rect(0, 0, 1, 1);
                    }
                }
                Knopf {
                    symbol: "rotate_right"
                    Accessible.name: Sprache.t("Nach rechts drehen", "Rotate right")
                    onGedrueckt: {
                        wurzel.drehen = (wurzel.drehen + 90) % 360;
                        wurzel.schnitt = Qt.rect(0, 0, 1, 1);
                    }
                }
                Knopf {
                    symbol: "crop"
                    text: Sprache.t("Zuschneiden", "Crop")
                    aktiv: wurzel.schneidet
                    onGedrueckt: {
                        wurzel.zoom = 1;
                        bild.x = 0;
                        bild.y = 0;
                        wurzel.schneidet = !wurzel.schneidet;
                    }
                }
            }
            Titel {
                text: Sprache.t("Helligkeit", "Brightness")
            }
            Regler {
                width: parent.width
                symbol: "light_mode"
                wert: wurzel.hell / 0.8 + 0.5
                onBewegt: v => wurzel.hell = Math.abs(v - 0.5) < 0.02 ? 0 : (v - 0.5) * 0.8
            }
            Titel {
                text: Sprache.t("Kontrast", "Contrast")
            }
            Regler {
                width: parent.width
                symbol: "contrast"
                wert: wurzel.kontrast / 0.8 + 0.5
                onBewegt: v => wurzel.kontrast = Math.abs(v - 0.5) < 0.02 ? 0 : (v - 0.5) * 0.8
            }
        }
        Column {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            x: 18
            width: parent.width - 36
            spacing: 8
            Knopf {
                width: parent.width
                aktiv: true
                symbol: "save"
                text: Sprache.t("Als Kopie speichern", "Save as copy")
                enabled: wurzel.veraendert
                onGedrueckt: wurzel.speichern()
            }
            Knopf {
                width: parent.width
                text: Sprache.t("Zurücksetzen", "Reset")
                enabled: wurzel.veraendert
                onGedrueckt: wurzel.zuruecksetzen()
            }
            Knopf {
                width: parent.width
                flach: true
                text: Sprache.t("Fertig", "Done")
                onGedrueckt: wurzel.bearbeitet = false
            }
        }
    }
}

import QtQuick
import QtQuick.Effects
import qs.dienste
import Quickshell
import qs.bausteine
import "../dateien/Pfad.js" as P

// Ein Bild groß auf deckendem Grund (dunkel schwarz, hell weiß): zoomen (Rad, Geste, Doppelklick), ziehen,
// vor und zurück, Diashow (überblendet, Takt einstellbar), Favorit, Angaben zum Bild, Bearbeiten, Rechtsklick.
// Die Bedienleiste blendet sich nach 2 s ohne Maus aus.
// Bearbeitet wird nur die Vorschau; gespeichert wird immer eine Kopie.
FocusScope {
    id: wurzel

    required property var fotos
    property int knopfBreite: 0 // Fensterknöpfe oben links: der Titel beginnt dahinter
    property int stelle: -1
    readonly property var e: stelle >= 0 ? fotos.alle[stelle] ?? null : null
    property string ersatz: "" // umgewandelte Kopie für Formate, die Qt nicht lesen kann
    property real zoom: 1 // 1 = passt ins Fenster
    property bool diashow: false
    property bool bearbeitet: false
    property bool infoAn: false
    property var info: null // Angaben aus orchard-fotos info
    readonly property bool favorit: e ? fotos.sammlung.favoriten[e.p] === true : false
    readonly property int takt: Math.max(2, Math.min(30, Number(Einstellungen.wert("fotos.diashowTakt", 4)) || 4))
    // Bearbeiten
    property int drehen: 0
    property bool schneidet: false
    property rect schnitt: Qt.rect(0, 0, 1, 1)
    property real hell: 0 // −1 … 1 im Regler, gespeichert als ±0,4
    property real kontrast: 0
    property real saettigung: 0
    readonly property bool veraendert: drehen !== 0 || hell !== 0 || kontrast !== 0 || saettigung !== 0 || schnitt !== Qt.rect(0, 0, 1, 1)
    // Bedienelemente ruhen nach 2 s ohne Mausbewegung, solange nichts bearbeitet wird.
    property bool ruhig: false
    readonly property real bedienung: ruhig && !bearbeitet && !infoAn ? 0 : 1
    function wach() {
        ruhig = false;
        schlaf.restart();
    }
    signal zu

    visible: stelle >= 0
    onStelleChanged: neu()
    function neu() {
        zoom = 1;
        bild.x = 0;
        bild.y = 0;
        ersatz = "";
        info = null;
        if (infoAn && e)
            infoRuf.rufe(["orchard-fotos", "info", "-"], JSON.stringify({ pfad: e.p }));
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
        saettigung = 0;
        schnitt = Qt.rect(0, 0, 1, 1);
        schneidet = false;
    }
    function weiter(um) {
        if (fotos.alle.length === 0)
            return;
        // In der Diashow blendet das alte Bild sanft aus, statt hart zu wechseln.
        if (diashow && Bewegung.an && foto.status === Image.Ready) {
            alt.source = foto.source;
            alt.opacity = 1;
            ausblenden.restart();
        }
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
        fotos.bearbeite({ pfad: e.p, drehen: drehen, schnitt: [schnitt.x, schnitt.y, schnitt.width, schnitt.height], hell: hell * 0.4, kontrast: kontrast * 0.4, saettigung: saettigung });
        bearbeitet = false;
    }

    Keys.onPressed: k => {
        wach();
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
        else if (k.key === Qt.Key_F && e)
            fotos.favorit([e.p]);
        else if (k.key === Qt.Key_I)
            zeigeInfo(!infoAn);
        else if (k.key === Qt.Key_Delete)
            fotos.wegwerfen([e.p]);
        else
            k.accepted = false;
    }
    Timer {
        id: schlaf
        interval: 2000
        running: wurzel.visible
        onTriggered: wurzel.ruhig = !leistenMaus.hovered && !kopfMaus.hovered && !wurzel.fotos.menueOffen
    }
    onVisibleChanged: if (visible)
        wach()
    // Nur echte Bewegung weckt: Qt meldet nach jedem neuen Bild das Überfahren erneut, an derselben Stelle.
    property point _maus: Qt.point(-1, -1)
    HoverHandler {
        onPointChanged: {
            const p = point.position;
            if (Math.abs(p.x - wurzel._maus.x) + Math.abs(p.y - wurzel._maus.y) < 3)
                return;
            wurzel._maus = p;
            wurzel.wach();
        }
    }
    function zeigeInfo(an) {
        infoAn = an;
        info = null;
        if (an && e)
            infoRuf.rufe(["orchard-fotos", "info", "-"], JSON.stringify({ pfad: e.p }));
    }
    Ruf {
        id: infoRuf
        onZeile: o => {
            if (o.pfad && wurzel.e && o.pfad === wurzel.e.p)
                wurzel.info = o;
        }
    }
    onDiashowChanged: if (diashow) {
        bearbeitet = false;
        infoAn = false;
    }
    Timer {
        interval: wurzel.takt * 1000
        running: wurzel.diashow && wurzel.visible
        repeat: true
        onTriggered: wurzel.weiter(1)
    }

    // Deckend: hinter dem Bild schimmert nichts durch.
    Rectangle {
        anchors.fill: parent
        color: Optik.dunkel || wurzel.diashow ? Qt.rgba(0, 0, 0, 1) : Rahmen.inhalt
    }

    // Bühne
    Item {
        id: buehne
        anchors {
            fill: parent
            rightMargin: wurzel.bearbeitet ? seite.width + 20 : wurzel.infoAn ? infoKarte.width + 20 : 0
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
                    layer.enabled: wurzel.hell !== 0 || wurzel.kontrast !== 0 || wurzel.saettigung !== 0
                    layer.effect: MultiEffect {
                        brightness: wurzel.hell * 0.4
                        contrast: wurzel.kontrast * 0.4
                        saturation: wurzel.saettigung
                    }
                }
                Zuschnitt {
                    id: zuschnitt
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
        // Das vorige Bild beim Überblenden der Diashow
        Image {
            id: alt
            anchors.fill: parent
            visible: opacity > 0 && wurzel.diashow
            opacity: 0
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(Math.min(3840, buehne.width * 1.5), Math.min(3840, buehne.height * 1.5))
            asynchronous: false
            autoTransform: true
            smooth: true
            NumberAnimation on opacity {
                id: ausblenden
                running: false
                to: 0
                duration: Math.round(Bewegung.oeffnen * 1.7)
                easing.type: Easing.InOutQuad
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
                color: Optik.leise
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                text: foto.status === Image.Error ? Sprache.t("Dieses Bild lässt sich nicht zeigen.", "This image cannot be shown.") : Sprache.t("Wird vorbereitet …", "Preparing …")
                color: Optik.leise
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
            acceptedButtons: Qt.RightButton
            enabled: !wurzel.schneidet && !wurzel.diashow
            onTapped: p => {
                const q = buehne.mapToItem(wurzel.fotos, p.position.x, p.position.y);
                wurzel.fotos.zeigeMenue(wurzel.stelle, q.x, q.y, true);
            }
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
        opacity: wurzel.bedienung
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.oeffnen
            }
        }
        x: Math.max(24, wurzel.knopfBreite)
        y: 18
        width: parent.width - x - 96 - (wurzel.bearbeitet ? seite.width : wurzel.infoAn ? infoKarte.width : 0)
        HoverHandler {
            id: kopfMaus
        }
        Schrift {
            width: parent.width
            text: wurzel.e ? wurzel.e.p.slice(wurzel.e.p.lastIndexOf("/") + 1) : ""
            color: Optik.text
            groesse: Optik.gross + 2
            font.weight: Font.DemiBold
            elide: Text.ElideMiddle
        }
        Schrift {
            text: wurzel.e ? new Date(wurzel.e.d * 1000).toLocaleString(Sprache.gebiet, Sprache.t("dddd, d. MMMM yyyy, HH:mm", "dddd, d MMMM yyyy, HH:mm")) + "  ·  " + (wurzel.stelle + 1) + " / " + wurzel.fotos.alle.length : ""
            color: Optik.leise
            groesse: Optik.klein
        }
    }
    Knopf {
        visible: !wurzel.diashow
        opacity: wurzel.bedienung
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.oeffnen
            }
        }
        anchors.right: parent.right
        anchors.rightMargin: wurzel.bearbeitet ? seite.width + 36 : wurzel.infoAn ? infoKarte.width + 36 : 18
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
        opacity: wurzel.bedienung
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.oeffnen
            }
        }
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        HoverHandler {
            id: leistenMaus
        }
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
                color: Optik.linie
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
                symbol: "favorite"
                tipp: wurzel.favorit ? Sprache.t("Aus den Favoriten (F)", "Remove from favourites (F)") : Sprache.t("Zu den Favoriten (F)", "Add to favourites (F)")
                aktiv: wurzel.favorit
                onGedrueckt: wurzel.fotos.favorit([wurzel.e.p])
            }
            Taste {
                symbol: "info"
                tipp: Sprache.t("Angaben (I)", "Info (I)")
                aktiv: wurzel.infoAn
                onGedrueckt: wurzel.zeigeInfo(!wurzel.infoAn)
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
                color: Optik.linie
            }
            Taste {
                symbol: "delete"
                tipp: Sprache.t("In den Papierkorb (Entf)", "Move to trash (Del)")
                onGedrueckt: wurzel.fotos.wegwerfen([wurzel.e.p])
            }
        }
    }

    // Angaben zum Bild
    Karte {
        id: infoKarte
        visible: wurzel.infoAn && !wurzel.bearbeitet && !wurzel.diashow
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 12
        width: 290
        height: Math.min(parent.height - 24, infoSpalte.height + 36)
        radius: Optik.kartenRundung + 4
        border.width: 1
        border.color: Optik.linie
        Column {
            id: infoSpalte
            x: 18
            y: 18
            width: parent.width - 36
            spacing: 12
            Item {
                width: parent.width
                height: 28
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Angaben", "Info")
                    groesse: Optik.gross + 4
                    font.weight: Font.Bold
                }
                Knopf {
                    anchors.right: parent.right
                    width: 28
                    height: 28
                    flach: true
                    symbol: "close"
                    symbolGroesse: 16
                    Accessible.name: Sprache.t("Angaben schließen", "Close info")
                    onGedrueckt: wurzel.infoAn = false
                }
            }
            component Angabe: Column {
                property string titel
                property string wert
                visible: wert !== ""
                width: parent.width
                spacing: 2
                Schrift {
                    text: parent.titel
                    leise: true
                    groesse: Optik.klein
                }
                Schrift {
                    width: parent.width
                    text: parent.wert
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    elide: Text.ElideNone
                }
            }
            Angabe {
                titel: Sprache.t("Name", "Name")
                wert: wurzel.e ? wurzel.e.p.slice(wurzel.e.p.lastIndexOf("/") + 1) : ""
            }
            Angabe {
                titel: Sprache.t("Aufgenommen", "Taken")
                wert: wurzel.e ? new Date(wurzel.e.d * 1000).toLocaleString(Sprache.gebiet, Sprache.t("d. MMMM yyyy, HH:mm", "d MMMM yyyy, HH:mm")) : ""
            }
            Angabe {
                titel: Sprache.t("Abmessungen", "Dimensions")
                wert: wurzel.info && wurzel.info.breite > 0 ? wurzel.info.breite + " × " + wurzel.info.hoehe + " px  ·  " + (wurzel.info.breite * wurzel.info.hoehe / 1e6).toLocaleString(Sprache.gebiet, "f", 1) + " MP" : ""
            }
            Angabe {
                titel: Sprache.t("Datei", "File")
                wert: wurzel.info ? [wurzel.info.format ?? "", P.groesse(wurzel.info.groesse ?? 0, Sprache.gebiet)].filter(t => t !== "").join("  ·  ") : ""
            }
            Angabe {
                titel: Sprache.t("Kamera", "Camera")
                wert: wurzel.info?.kamera ?? ""
            }
            Angabe {
                titel: Sprache.t("Aufnahme", "Exposure")
                wert: wurzel.info?.aufnahme ?? ""
            }
            Angabe {
                titel: Sprache.t("Ordner", "Folder")
                wert: wurzel.e ? wurzel.e.p.slice(0, wurzel.e.p.lastIndexOf("/")).replace(wurzel.fotos.heim, "~") : ""
            }
            Knopf {
                symbol: "folder_open"
                text: Sprache.t("In Dateien zeigen", "Show in Files")
                onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", wurzel.e.p])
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
        border.width: 1
        border.color: Optik.linie
        Column {
            x: 18
            y: 18
            width: parent.width - 36
            spacing: 14
            Schrift {
                text: Sprache.t("Bearbeiten", "Edit")
                groesse: Optik.gross + 4
                font.weight: Font.Bold
            }
            Schrift {
                width: parent.width
                text: Sprache.t("Gespeichert wird eine Kopie, das Original bleibt.", "A copy is saved, the original stays.")
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                leise: true
                groesse: Optik.klein
            }
            component Titel: Schrift {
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
            Item {
                width: 1
                height: 4
            }
            Mittelregler {
                width: parent.width
                titel: Sprache.t("Helligkeit", "Brightness")
                wert: wurzel.hell
                onBewegt: v => wurzel.hell = v
            }
            Mittelregler {
                width: parent.width
                titel: Sprache.t("Kontrast", "Contrast")
                wert: wurzel.kontrast
                onBewegt: v => wurzel.kontrast = v
            }
            Mittelregler {
                width: parent.width
                titel: Sprache.t("Sättigung", "Saturation")
                wert: wurzel.saettigung
                onBewegt: v => wurzel.saettigung = v
            }
            Knopf {
                symbol: "filter_b_and_w"
                text: Sprache.t("Schwarzweiß", "Black and white")
                aktiv: wurzel.saettigung === -1
                onGedrueckt: wurzel.saettigung = wurzel.saettigung === -1 ? 0 : -1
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

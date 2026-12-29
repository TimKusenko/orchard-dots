import QtQuick
import QtQuick.Effects
import qs.dienste
import Quickshell
import qs.bausteine
import "../dateien/Pfad.js" as P

// Ein Bild groß auf deckendem Grund (dunkel schwarz, hell weiß): zoomen (Rad, Geste, Doppelklick), ziehen,
// vor und zurück, Filmstreifen, Diashow (überblendet, Takt einstellbar), Favorit, Angaben zum Bild, Bearbeiten,
// Rechtsklick. Die Bedienleiste blendet sich nach 2 s ohne Maus aus.
// Bearbeitet wird nur die Vorschau (Stile, Regler, Vorher/Nachher); gespeichert wird immer eine Kopie.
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
    readonly property alias film: film_
    property bool vergleich: false // Vorher zeigen: das Original ohne Änderungen
    readonly property int winkel: vergleich ? 0 : drehen
    readonly property bool farbig: !vergleich && (hell !== 0 || kontrast !== 0 || saettigung !== 0)
    onHellChanged: vergleich = false
    onKontrastChanged: vergleich = false
    onSaettigungChanged: vergleich = false
    onDrehenChanged: vergleich = false
    onBearbeitetChanged: vergleich = false
    // Stile: fertige Mischungen der drei Regler (Werte wie im Regler, −1 … 1)
    readonly property var stile: [
        { de: "Original", en: "Original", h: 0, k: 0, s: 0 },
        { de: "Lebendig", en: "Vivid", h: 0.05, k: 0.35, s: 0.5 },
        { de: "Weich", en: "Soft", h: 0.25, k: -0.45, s: -0.2 },
        { de: "Kräftig", en: "Punchy", h: -0.1, k: 0.75, s: 0.2 },
        { de: "S/W", en: "Mono", h: 0, k: 0.15, s: -1 }
    ]
    function stil(t) {
        hell = t.h;
        kontrast = t.k;
        saettigung = t.s;
    }
    readonly property bool filmAn: Einstellungen.wert("fotos.filmstreifen", true) === true && fotos.alle.length > 1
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
        if (film_.currentIndex !== stelle)
            film_.currentIndex = stelle;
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
        else if (k.key === Qt.Key_F2 && e)
            fotos.umbenennen(e.p);
        else if (k.key === Qt.Key_Home)
            stelle = 0;
        else if (k.key === Qt.Key_End)
            stelle = fotos.alle.length - 1;
        else
            k.accepted = false;
    }
    Timer {
        id: schlaf
        interval: 2000
        running: wurzel.visible
        onTriggered: wurzel.ruhig = !leistenMaus.hovered && !kopfMaus.hovered && !filmMaus.hovered && !film_.moving && !wurzel.fotos.menueOffen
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
                readonly property bool quer: wurzel.winkel % 180 !== 0
                readonly property real qb: quer ? foto.implicitHeight : foto.implicitWidth
                readonly property real qh: quer ? foto.implicitWidth : foto.implicitHeight
                readonly property real f: qb > 0 && qh > 0 ? Math.min((buehne.width - 40) / qb, (buehne.height - (wurzel.diashow ? 0 : wurzel.filmAn && !wurzel.bearbeitet ? 226 : 170)) / qh, 1) : 1
                anchors.centerIn: parent
                anchors.verticalCenterOffset: wurzel.diashow ? 0 : wurzel.filmAn && !wurzel.bearbeitet ? -32 : -6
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
                    rotation: wurzel.winkel
                    source: wurzel.e ? (wurzel.e.qt ? wurzel.fotos.url(wurzel.e.p) : wurzel.ersatz !== "" ? wurzel.fotos.url(wurzel.ersatz) : "") : ""
                    sourceSize: wurzel.zoom > 1.05 ? undefined : Qt.size(Math.min(3840, buehne.width * 1.5), Math.min(3840, buehne.height * 1.5))
                    asynchronous: true
                    autoTransform: true
                    retainWhileLoading: true
                    smooth: true
                    mipmap: true
                    layer.enabled: wurzel.farbig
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
                    visible: !wurzel.schneidet && !wurzel.vergleich && wurzel.schnitt !== Qt.rect(0, 0, 1, 1)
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
            stufe: "ueberschrift"
            elide: Text.ElideMiddle
        }
        Schrift {
            text: wurzel.e ? new Date(wurzel.e.d * 1000).toLocaleString(Sprache.gebiet, Sprache.t("dddd, d. MMMM yyyy, HH:mm", "dddd, d MMMM yyyy, HH:mm")) + "  ·  " + (wurzel.stelle + 1) + " / " + wurzel.fotos.alle.length : ""
            stufe: "klein"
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

    // Vergrößert: wie stark, ein Klick passt das Bild wieder ein
    Rectangle {
        visible: wurzel.zoom > 1.01 && !wurzel.diashow
        opacity: Math.max(0.6, wurzel.bedienung)
        anchors.horizontalCenter: buehne.horizontalCenter
        y: 20
        width: zoomText.implicitWidth + 40
        height: 30
        radius: 15
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Accessible.role: Accessible.Button
        Accessible.name: Sprache.t("Einpassen", "Fit")
        Schrift {
            id: zoomText
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.zoom.toLocaleString(Sprache.gebiet, "f", 1) + " ×"
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Symbol {
            anchors.right: parent.right
            anchors.rightMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            name: "fit_screen"
            groesse: 15
            color: Optik.leise
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.zoomeUm(1 / wurzel.zoom, 0, 0)
        }
    }

    // Filmstreifen: kleine Vorschaubilder, das offene in der Mitte; ziehen blättert, Klick springt.
    // Nur sichtbare Bildchen leben (ListView), fehlende Vorschaubilder werden bestellt wie im Raster.
    ListView {
        id: film_
        visible: wurzel.filmAn && !wurzel.diashow && !wurzel.bearbeitet && wurzel.zoom <= 1.01
        opacity: wurzel.bedienung
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.oeffnen
            }
        }
        anchors.horizontalCenter: buehne.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 80
        width: Math.min(buehne.width - 160, 640, count * 40 + 8)
        height: 50
        orientation: ListView.Horizontal
        spacing: 0
        clip: true
        model: visible ? wurzel.fotos.alle.length : 0
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: width / 2 - 20
        preferredHighlightEnd: width / 2 + 20
        highlightMoveDuration: Bewegung.an ? Bewegung.effekt * 1.5 : 0
        boundsBehavior: Flickable.StopAtBounds
        // Speicher: kaum Vorrat neben dem Sichtbaren, kein Vorrat an Bildchen nach dem Schließen (cache: false unten)
        cacheBuffer: 80
        onCountChanged: if (count > 0) {
            currentIndex = wurzel.stelle;
            positionViewAtIndex(wurzel.stelle, ListView.Center);
        }
        // Ziehen und Rad verschieben die Mitte: das Bild darunter wird das offene.
        onCurrentIndexChanged: if ((moving || dragging) && currentIndex >= 0 && currentIndex !== wurzel.stelle)
            wurzel.stelle = currentIndex
        HoverHandler {
            id: filmMaus
        }
        delegate: Item {
            id: bildchen
            required property int index
            readonly property var e: wurzel.fotos.alle[index] ?? null
            readonly property bool an: index === wurzel.stelle
            readonly property string v: e ? wurzel.fotos.vorschau(e) : ""
            width: 40
            height: 50
            onVChanged: if (v === "" && e)
                wurzel.fotos.bitte(e.p)
            Component.onCompleted: if (v === "" && e)
                wurzel.fotos.bitte(e.p)
            Item {
                anchors.centerIn: parent
                width: bildchen.an ? 40 : 34
                height: bildchen.an ? 50 : 42
                clip: true
                Behavior on width {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: Optik.erhoben
                }
                Image {
                    anchors.fill: parent
                    source: bildchen.v !== "" ? "file://" + bildchen.v : bildchen.e && bildchen.e.qt ? wurzel.fotos.url(bildchen.e.p) : ""
                    sourceSize: Qt.size(80, 80)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    opacity: bildchen.an || filmMaus.hovered ? 1 : 0.72
                }
                Rectangle {
                    visible: bildchen.an
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 2
                    border.color: Optik.dunkel ? "white" : Optik.akzent
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    wurzel.stelle = bildchen.index;
                    wurzel.forceActiveFocus();
                }
            }
        }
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
                    stufe: "ueberschrift"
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
                    stufe: "klein"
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
            spacing: 12
            Schrift {
                text: Sprache.t("Bearbeiten", "Edit")
                stufe: "ueberschrift"
            }
            component Titel: Schrift {
                stufe: "abschnitt"
            }
            Titel {
                text: Sprache.t("Stile", "Styles")
            }
            // Fertige Stile mit kleinem Vorschaubild des Bildes; nur sichtbar, solange bearbeitet wird
            Row {
                spacing: 6
                Repeater {
                    model: wurzel.stile
                    Item {
                        id: stilKnopf
                        required property var modelData
                        required property int index
                        readonly property bool an: Math.abs(wurzel.hell - modelData.h) < 0.01 && Math.abs(wurzel.kontrast - modelData.k) < 0.01 && Math.abs(wurzel.saettigung - modelData.s) < 0.01
                        width: 45
                        height: 66
                        Accessible.role: Accessible.Button
                        Accessible.name: Sprache.t(modelData.de, modelData.en)
                        Rectangle {
                            id: stilRahmen
                            width: 45
                            height: 45
                            radius: 8
                            color: Optik.erhoben
                            border.width: stilKnopf.an ? 2 : 1
                            border.color: stilKnopf.an ? Optik.akzent : Optik.linie
                            Image {
                                anchors.fill: parent
                                anchors.margins: 3
                                readonly property string v: wurzel.e ? wurzel.fotos.vorschau(wurzel.e) : ""
                                source: !seite.visible || !wurzel.e ? "" : v !== "" ? "file://" + v : wurzel.e.qt ? wurzel.fotos.url(wurzel.e.p) : ""
                                sourceSize: Qt.size(96, 96)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                layer.enabled: seite.visible && stilKnopf.index > 0
                                layer.effect: MultiEffect {
                                    brightness: stilKnopf.modelData.h * 0.4
                                    contrast: stilKnopf.modelData.k * 0.4
                                    saturation: stilKnopf.modelData.s
                                }
                            }
                        }
                        Schrift {
                            anchors.top: stilRahmen.bottom
                            anchors.topMargin: 4
                            width: parent.width + 4
                            x: -2
                            horizontalAlignment: Text.AlignHCenter
                            text: Sprache.t(stilKnopf.modelData.de, stilKnopf.modelData.en)
                            groesse: Optik.klein - 1
                            leise: !stilKnopf.an
                            font.weight: stilKnopf.an ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.stil(stilKnopf.modelData)
                        }
                    }
                }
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
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Sprache.t("Das Original bleibt unverändert.", "The original stays unchanged.")
                stufe: "klein"
            }
            Row {
                width: parent.width
                spacing: 8
                Knopf {
                    width: (parent.width - 8) / 2
                    symbol: "compare"
                    text: wurzel.vergleich ? Sprache.t("Nachher", "After") : Sprache.t("Vorher", "Before")
                    aktiv: wurzel.vergleich
                    enabled: wurzel.veraendert
                    Accessible.name: Sprache.t("Vorher und nachher vergleichen", "Compare before and after")
                    onGedrueckt: wurzel.vergleich = !wurzel.vergleich
                }
                Knopf {
                    width: (parent.width - 8) / 2
                    symbol: "restart_alt"
                    text: Sprache.t("Zurücksetzen", "Reset")
                    enabled: wurzel.veraendert
                    onGedrueckt: wurzel.zuruecksetzen()
                }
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

import QtQuick
import qs.dienste
import qs.bausteine
import "../../module/suche" as S

// Alle Bilder als enges Raster nach Tagen, Monaten oder Jahren (oder nach Gruppen wie bei Duplikaten):
// quadratische Kacheln, 2 px Abstand, feine Rundung. Nur sichtbare Zeilen leben; fehlende Vorschaubilder
// werden erst bestellt, wenn ihre Zeile auftaucht.
// Tastatur: Pfeile, Bild auf/ab, Pos1/Ende bewegen einen Fokusring (mit Umschalt wird gewählt).
// Am rechten Rand eine Zeitleiste (Jahre bzw. Monate) zum Springen; der Kopf des obersten Abschnitts bleibt stehen.
ListView {
    id: wurzel

    required property var fotos // Fotos.qml: alle, vorschau(), bitte(), auswahl, sammlung
    property int groesse: 150
    property string gliederung: "monate" // tage | monate | jahre | gruppen (Einträge tragen g und gt)
    property bool zeitleiste: true // Zeitleiste und stehender Kopf (nur wenn nach Datum geordnet)
    readonly property int spalten: Math.max(2, Math.floor((width + 2) / groesse))
    readonly property real zelle: (width + 2) / spalten // die letzte Spalte trägt ihre Lücke über den Rand
    readonly property bool waehlt: fotos.waehlt
    readonly property int kopfHoehe: 52
    property int fokus: -1 // Stelle in fotos.alle mit dem Tastaturfokus
    property bool tastatur: false // Fokusring nur nach Tastenbedienung, nicht nach Mausklick

    function tagText(d) {
        const heute = new Date(), gestern = new Date(heute.getFullYear(), heute.getMonth(), heute.getDate() - 1);
        if (d.toDateString() === heute.toDateString())
            return Sprache.t("Heute", "Today");
        if (d.toDateString() === gestern.toDateString())
            return Sprache.t("Gestern", "Yesterday");
        return d.toLocaleDateString(Sprache.gebiet, d.getFullYear() === heute.getFullYear() ? Sprache.t("dddd, d. MMMM", "dddd, d MMMM") : Sprache.t("dddd, d. MMMM yyyy", "dddd, d MMMM yyyy"));
    }
    // Zeilen: { kopf: "Dezember 2026", anzahl, von, bis } oder { von, bis, k } (Stellen in fotos.alle, k = Zeile des Kopfs)
    readonly property var zeilen: {
        const l = [], a = fotos.alle, art = gliederung;
        const schluessel = x => {
            if (art === "gruppen")
                return x.g;
            const d = new Date(x.d * 1000);
            return art === "jahre" ? d.getFullYear() : art === "tage" ? d.getFullYear() * 10000 + d.getMonth() * 100 + d.getDate() : d.getFullYear() * 12 + d.getMonth();
        };
        let i = 0;
        while (i < a.length) {
            const d = new Date(a[i].d * 1000), k = schluessel(a[i]);
            let j = i;
            while (j < a.length && schluessel(a[j]) === k)
                j++;
            const kopf = art === "gruppen" ? a[i].gt ?? "" : art === "jahre" ? String(d.getFullYear()) : art === "tage" ? tagText(d) : d.toLocaleDateString(Sprache.gebiet, "MMMM yyyy");
            const kz = l.length;
            l.push({ kopf: kopf, anzahl: j - i, von: i, bis: j });
            for (let m = i; m < j; m += spalten)
                l.push({ von: m, bis: Math.min(j, m + spalten), k: kz });
            i = j;
        }
        return l;
    }
    // Oberkante jeder Zeile im Inhalt (für Zeitleiste und Sprünge), letzte Zahl = ganze Höhe
    readonly property var _oben: {
        const y = [];
        let h = 0;
        for (const z of zeilen) {
            y.push(h);
            h += z.kopf !== undefined ? kopfHoehe : zelle;
        }
        y.push(h);
        return y;
    }
    signal oeffne(int stelle)
    signal menue(int stelle, real x, real y)
    signal gruppenAktion(int von, int bis)
    property string gruppenKnopf: "" // Beschriftung des Knopfs in jedem Gruppenkopf (leer: keiner)

    // Zeile (Index in zeilen), in der die Stelle liegt; Kachelzeilen sind nach von geordnet.
    function zeileVon(stelle) {
        let lo = 0, hi = zeilen.length - 1;
        while (lo <= hi) {
            const m = (lo + hi) >> 1, z = zeilen[m];
            if (stelle < z.von)
                hi = m - 1;
            else if (stelle >= z.bis)
                lo = m + 1;
            else
                return z.kopf !== undefined ? m + 1 : m;
        }
        return -1;
    }
    function zeige(stelle) {
        const zi = zeileVon(stelle);
        if (zi < 0)
            return;
        if (zi > 0 && zeilen[zi - 1].kopf !== undefined)
            positionViewAtIndex(zi - 1, ListView.Contain);
        positionViewAtIndex(zi, ListView.Contain);
    }
    // art: links | rechts | hoch | runter | seiteHoch | seiteRunter | anfang | ende
    function bewege(art, umschalt) {
        const n = fotos.alle.length;
        if (n === 0)
            return;
        tastatur = true;
        let f = fokus >= 0 && fokus < n ? fokus : -1;
        const vorher = f;
        if (f < 0) {
            // Erster Druck: die erste Kachel, die gerade zu sehen ist
            const i = indexAt(10, contentY + kopfHoehe);
            f = i >= 0 ? zeilen[i].von : 0;
        } else if (art === "links")
            f = Math.max(0, f - 1);
        else if (art === "rechts")
            f = Math.min(n - 1, f + 1);
        else if (art === "anfang")
            f = 0;
        else if (art === "ende")
            f = n - 1;
        else {
            const runter = art === "runter" || art === "seiteRunter";
            let schritte = art.startsWith("seite") ? Math.max(1, Math.floor(height / zelle) - 1) : 1;
            let zi = zeileVon(f);
            const spalte = f - zeilen[zi].von;
            while (schritte-- > 0) {
                let j = zi + (runter ? 1 : -1);
                while (j >= 0 && j < zeilen.length && zeilen[j].kopf !== undefined)
                    j += runter ? 1 : -1;
                if (j < 0 || j >= zeilen.length)
                    break;
                zi = j;
            }
            f = Math.min(zeilen[zi].von + spalte, zeilen[zi].bis - 1);
        }
        if (umschalt) {
            if (fotos._anker < 0)
                fotos._anker = vorher >= 0 ? vorher : f;
            fotos.waehleBis(f);
        }
        fokus = f;
        zeige(f);
    }
    // Zu einer Stelle der Zeitleiste (0 … 1) springen
    function springe(anteil) {
        const ziel = Math.max(0, Math.min(1, anteil)) * _oben[_oben.length - 1];
        let lo = 0, hi = zeilen.length - 1;
        while (lo < hi) {
            const m = (lo + hi + 1) >> 1;
            if (_oben[m] <= ziel)
                lo = m;
            else
                hi = m - 1;
        }
        positionViewAtIndex(lo, ListView.Beginning);
        return lo;
    }
    onCountChanged: if (fokus >= fotos.alle.length)
        fokus = fotos.alle.length - 1

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: zeilen
    cacheBuffer: 400
    reuseItems: true

    delegate: Item {
        id: zeile
        required property var modelData
        readonly property bool kopf: modelData.kopf !== undefined
        width: wurzel.width
        height: kopf ? wurzel.kopfHoehe : wurzel.zelle
        Schrift {
            id: kopfText
            visible: zeile.kopf
            x: 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            width: Math.min(implicitWidth, parent.width - 220)
            text: zeile.modelData.kopf ?? ""
            stufe: wurzel.gliederung === "tage" || wurzel.gliederung === "gruppen" ? "ueberschrift" : "titel"
            Schrift {
                anchors.left: parent.right
                anchors.leftMargin: 10
                anchors.baseline: parent.baseline
                text: wurzel.gliederung === "gruppen" || !zeile.kopf ? "" : (zeile.modelData.anzahl === 1 ? Sprache.t("1 Bild", "1 picture") : Sprache.t("%1 Bilder", "%1 pictures").arg(zeile.modelData.anzahl))
                stufe: "klein"
            }
        }
        Knopf {
            visible: zeile.kopf && wurzel.gruppenKnopf !== ""
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            height: 30
            symbol: "delete_sweep"
            text: wurzel.gruppenKnopf
            onGedrueckt: wurzel.gruppenAktion(zeile.modelData.von, zeile.modelData.bis)
        }
        Row {
            visible: !zeile.kopf
            x: 0
            Repeater {
                model: zeile.kopf ? 0 : zeile.modelData.bis - zeile.modelData.von
                Item {
                    id: kachel
                    required property int index
                    readonly property int stelle: zeile.modelData.von + index
                    readonly property var e: wurzel.fotos.alle[stelle]
                    readonly property string v: e ? wurzel.fotos.vorschau(e) : ""
                    readonly property bool gewaehlt: e ? wurzel.fotos.auswahl[e.p] === true : false
                    readonly property bool fokussiert: wurzel.tastatur && wurzel.activeFocus && stelle === wurzel.fokus
                    width: wurzel.zelle
                    height: wurzel.zelle
                    onVChanged: if (v === "" && e)
                        wurzel.fotos.bitte(e.p)
                    Component.onCompleted: if (v === "" && e)
                        wurzel.fotos.bitte(e.p)
                    S.Rundbild {
                        id: bild
                        x: 0
                        y: 0
                        width: parent.width - 2
                        height: parent.height - 2
                        rund: 3
                        mass: 256
                        // Bis das Vorschaubild da ist, liest Qt das Original verkleinert (JPEG/PNG können das schnell).
                        source: kachel.v !== "" ? "file://" + kachel.v : kachel.e && kachel.e.qt ? wurzel.fotos.url(kachel.e.p) : ""
                        scale: maus.pressed ? 0.97 : kachel.gewaehlt ? 0.9 : 1
                        Behavior on scale {
                            NumberAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                        // Überfahren: ein leichter Schleier statt eines dicken Rahmens
                        Rectangle {
                            anchors.fill: parent
                            radius: 3
                            color: maus.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                            border.width: kachel.gewaehlt ? 2 : 0
                            border.color: Optik.akzent
                        }
                        // Favorit: kleines Herz unten links
                        Symbol {
                            visible: kachel.e ? wurzel.fotos.sammlung.favoriten[kachel.e.p] === true : false
                            x: 6
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 5
                            name: "favorite"
                            voll: true
                            groesse: Math.max(13, Math.min(18, wurzel.zelle * 0.12))
                            color: "white"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.45)
                        }
                        // Bei Duplikaten: welches Bild bleibt
                        Rectangle {
                            visible: kachel.e?.behalten === true
                            x: 6
                            y: 6
                            width: behaltenText.implicitWidth + 14
                            height: 22
                            radius: 11
                            color: Optik.akzent
                            Schrift {
                                id: behaltenText
                                anchors.centerIn: parent
                                text: Sprache.t("Behalten", "Keep")
                                groesse: Optik.klein - 1
                                color: Optik.aufAkzent
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                    // Tastaturfokus: Ring in der Akzentfarbe mit hellem Innenrand, damit er auf jedem Bild sichtbar ist
                    Rectangle {
                        visible: kachel.fokussiert
                        x: -1
                        y: -1
                        width: parent.width
                        height: parent.height
                        radius: 5
                        color: "transparent"
                        border.width: 3
                        border.color: Optik.akzent
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: 3
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.8)
                        }
                    }
                    // Auswahl: Haken oben rechts (leerer Kreis beim Überfahren, solange ausgewählt wird)
                    Rectangle {
                        visible: kachel.gewaehlt || wurzel.waehlt && (maus.containsMouse || kachel.fokussiert)
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        y: 7
                        width: 22
                        height: 22
                        radius: 11
                        color: kachel.gewaehlt ? Optik.akzent : Qt.rgba(0, 0, 0, 0.25)
                        border.width: 2
                        border.color: "white"
                        Symbol {
                            visible: kachel.gewaehlt
                            anchors.centerIn: parent
                            name: "check"
                            groesse: 14
                            color: Optik.aufAkzent
                        }
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onPressed: {
                            wurzel.tastatur = false;
                            wurzel.fokus = kachel.stelle;
                            wurzel.forceActiveFocus();
                        }
                        onClicked: m => {
                            if (m.button === Qt.RightButton) {
                                const p = mapToItem(wurzel, m.x, m.y);
                                wurzel.menue(kachel.stelle, p.x, p.y);
                            } else if (m.modifiers & Qt.ShiftModifier)
                                wurzel.fotos.waehleBis(kachel.stelle);
                            else if (m.modifiers & Qt.ControlModifier || wurzel.waehlt)
                                wurzel.fotos.waehle(kachel.stelle);
                            else
                                wurzel.oeffne(kachel.stelle);
                        }
                        onDoubleClicked: m => {
                            if (wurzel.waehlt && m.button === Qt.LeftButton && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                                wurzel.oeffne(kachel.stelle);
                        }
                    }
                }
            }
        }
    }

    // --- Stehender Kopf: der Abschnitt, in dem man gerade ist, bleibt oben lesbar ---
    readonly property bool _nachDatum: zeitleiste && gliederung !== "gruppen" && !fotos.vonAussen && !fotos.seite.startsWith("album:")
    property int _kopfOben: -1
    function _obenPruefen() {
        const i = indexAt(10, contentY + 1);
        const z = i >= 0 ? zeilen[i] : null;
        _kopfOben = z && z.kopf === undefined ? z.k : -1;
    }
    onContentYChanged: {
        _obenPruefen();
        if (_nachDatum && contentHeight > height * 1.5) {
            leiste.wach = true;
            leisteSchlaf.restart();
        }
    }
    onZeilenChanged: Qt.callLater(_obenPruefen)
    Rectangle {
        parent: wurzel
        visible: wurzel._nachDatum && wurzel._kopfOben >= 0 && wurzel._kopfOben < wurzel.zeilen.length
        width: wurzel.width
        height: 46
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Rahmen.inhalt
            }
            GradientStop {
                position: 0.62
                color: Qt.alpha(Rahmen.inhalt, 0.88)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(Rahmen.inhalt, 0)
            }
        }
        Schrift {
            id: stehText
            y: 8
            text: visible ? wurzel.zeilen[wurzel._kopfOben]?.kopf ?? "" : ""
            stufe: "ueberschrift"
            Schrift {
                anchors.left: parent.right
                anchors.leftMargin: 10
                anchors.baseline: parent.baseline
                readonly property int n: stehText.visible ? wurzel.zeilen[wurzel._kopfOben]?.anzahl ?? 0 : 0
                text: n === 1 ? Sprache.t("1 Bild", "1 picture") : Sprache.t("%1 Bilder", "%1 pictures").arg(n)
                stufe: "klein"
            }
        }
    }

    // --- Zeitleiste am rechten Rand: Jahre (bei wenigen Jahren Monate), ziehen oder klicken springt ---
    Item {
        id: leiste
        parent: wurzel
        property bool wach: false
        readonly property bool zeigen: wach || greifer.containsMouse || greifer.pressed
        // Unsichtbar (Deckkraft 0) bleibt der schmale Greifer am Rand bedienbar: Überfahren holt die Leiste.
        visible: wurzel._nachDatum && wurzel.contentHeight > wurzel.height * 1.5
        opacity: zeigen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt * 1.5
            }
        }
        anchors.right: parent.right
        y: 10
        width: 64
        height: wurzel.height - 20
        // Marken: { text, y (0 … 1) }, zu nah beieinander liegende fallen weg
        readonly property var marken: {
            if (!visible)
                return [];
            const a = wurzel.fotos.alle, z = wurzel.zeilen, oben = wurzel._oben, ganz = oben[oben.length - 1];
            if (ganz <= 0)
                return [];
            const jahre = {};
            for (const r of z)
                if (r.kopf !== undefined)
                    jahre[new Date(a[r.von].d * 1000).getFullYear()] = true;
            const monatsweise = Object.keys(jahre).length < 3;
            const l = [];
            let letzt = null, letztY = -100;
            for (let i = 0; i < z.length; i++) {
                if (z[i].kopf === undefined)
                    continue;
                const d = new Date(a[z[i].von].d * 1000), k = monatsweise ? d.getFullYear() * 12 + d.getMonth() : d.getFullYear();
                if (k === letzt)
                    continue;
                letzt = k;
                const y = oben[i] / ganz;
                if ((y - letztY) * height < 22)
                    continue;
                letztY = y;
                l.push({ text: monatsweise ? d.toLocaleDateString(Sprache.gebiet, "MMM yy") : String(d.getFullYear()), y: y });
            }
            return l;
        }
        Timer {
            id: leisteSchlaf
            interval: 1400
            onTriggered: leiste.wach = false
        }
        Repeater {
            model: leiste.marken
            Rectangle {
                required property var modelData
                anchors.right: parent.right
                anchors.rightMargin: 6
                y: Math.min(leiste.height - height, modelData.y * leiste.height)
                width: markeText.implicitWidth + 12
                height: 18
                radius: 9
                color: Qt.alpha(Rahmen.inhalt, 0.86)
                Schrift {
                    id: markeText
                    anchors.centerIn: parent
                    text: parent.modelData.text
                    stufe: "klein"
                    groesse: Optik.klein - 1
                    font.weight: Font.DemiBold
                }
            }
        }
        // Wo man gerade ist
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 1
            readonly property real anteil: wurzel.contentHeight > wurzel.height ? wurzel.contentY / (wurzel.contentHeight - wurzel.height) : 0
            y: Math.max(0, Math.min(leiste.height - height, anteil * (leiste.height - height)))
            width: 4
            height: 36
            radius: 2
            color: Optik.akzent
        }
        // Blase mit dem Abschnitt beim Ziehen
        Rectangle {
            visible: greifer.pressed && blasenText.text !== ""
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: Math.max(0, Math.min(leiste.height - height, greifer.mouseY - height / 2))
            width: blasenText.implicitWidth + 24
            height: 32
            radius: 16
            color: Optik.akzent
            Schrift {
                id: blasenText
                anchors.centerIn: parent
                color: Optik.aufAkzent
                font.weight: Font.DemiBold
                text: ""
            }
        }
        MouseArea {
            id: greifer
            anchors.right: parent.right
            width: 14
            height: parent.height
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor
            preventStealing: true
            function hin(y) {
                const i = wurzel.springe(y / height);
                const z = wurzel.zeilen[i];
                const k = z ? (z.kopf !== undefined ? i : z.k) : -1;
                blasenText.text = k >= 0 ? wurzel.zeilen[k].kopf : "";
            }
            onPressed: m => hin(m.y)
            onPositionChanged: m => {
                if (pressed)
                    hin(m.y);
            }
        }
    }
}

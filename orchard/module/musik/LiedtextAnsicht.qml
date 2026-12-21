import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Liedtext, der mitläuft: die aktuelle Zeile groß, Klick auf eine Zeile springt dorthin.
// ort reicht einmal je Sekunde; dazwischen rechnet die Ansicht selbst und weckt sich nur zur nächsten Zeile.
Item {
    id: wurzel

    property string titel: ""
    property string kuenstler: ""
    property string album: ""
    property string datei: ""
    property real ort: 0
    property real laenge: 0
    property bool laeuft: false
    property bool springbar: true
    property real obenLinks: 0
    signal gesprungen(real sekunden)

    property int aktuell: -1
    property bool waehlt: false
    property real _basis: 0
    property real _seit: Date.now()

    implicitWidth: 600
    implicitHeight: 226

    function jetzt() {
        return _basis + (laeuft ? (Date.now() - _seit) / 1000 : 0);
    }
    function plane() {
        aktuell = Liedtext.stelle(jetzt());
        const z = Liedtext.zeilen;
        if (!laeuft || !Liedtext.synchron || aktuell + 1 >= z.length) {
            wecker.stop();
            return;
        }
        wecker.interval = Math.max(40, Math.min(60000, (z[aktuell + 1][0] - Liedtext.versatz - jetzt()) * 1000 + 15));
        wecker.restart();
    }
    function frage() {
        Liedtext.zeige({ titel: titel, kuenstler: kuenstler, album: album, laenge: laenge, datei: datei });
    }
    onOrtChanged: {
        _basis = ort;
        _seit = Date.now();
        plane();
    }
    onLaeuftChanged: {
        _basis = jetzt();
        _seit = Date.now();
        plane();
    }
    onTitelChanged: Qt.callLater(frage)
    onKuenstlerChanged: Qt.callLater(frage)
    onDateiChanged: Qt.callLater(frage)
    onAktuellChanged: liste.zentriere(Bewegung.an)
    Component.onCompleted: {
        _basis = ort;
        frage();
        plane();
    }
    Connections {
        target: Liedtext
        function onZeilenChanged() {
            wurzel.plane();
            Qt.callLater(() => liste.zentriere(false));
        }
        function onVersatzChanged() {
            wurzel.plane();
        }
    }
    Timer {
        id: wecker
        onTriggered: wurzel.plane()
    }

    // Oben rechts: woher der Text kommt, Verzögerung, Netz, Datei wählen.
    Row {
        id: oben
        anchors.right: parent.right
        height: 34
        spacing: 6
        Schrift {
            visible: Liedtext.zeilen.length > 0
            anchors.verticalCenter: parent.verticalCenter
            rightPadding: 4
            leise: true
            groesse: Optik.klein
            text: ({ eigene: Sprache.t("Eigene Datei", "Own file"), datei: Sprache.t("Datei neben dem Lied", "File next to the track"), puffer: Sprache.t("Gespeichert", "Saved"), netz: "lrclib.net" })[Liedtext.quelle] ?? ""
        }
        Row {
            visible: Liedtext.synchron
            anchors.verticalCenter: parent.verticalCenter
            component Klein: Knopf {
                width: 28
                height: 28
                flach: true
                symbolGroesse: 17
            }
            Klein {
                symbol: "remove"
                Accessible.name: Sprache.t("Text später", "Lyrics later")
                onGedrueckt: Liedtext.verschiebe(-0.25)
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                width: 52
                horizontalAlignment: Text.AlignHCenter
                text: (Liedtext.versatz > 0 ? "+" : "") + Liedtext.versatz.toLocaleString(Sprache.gebiet, "f", 2).replace(/0$/, "") + " s"
                groesse: Optik.klein
                font.features: ({ tnum: 1 })
                leise: Liedtext.versatz === 0
                TapHandler {
                    onDoubleTapped: Liedtext.verschiebe(-Liedtext.versatz)
                }
            }
            Klein {
                symbol: "add"
                Accessible.name: Sprache.t("Text früher", "Lyrics earlier")
                onGedrueckt: Liedtext.verschiebe(0.25)
            }
        }
        Knopf {
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            width: 30
            radius: 15
            symbol: Liedtext.netz ? "cloud_done" : "cloud_off"
            symbolGroesse: 17
            flach: true
            Accessible.name: Liedtext.netz ? Sprache.t("Liedtexte aus dem Netz: an", "Lyrics from the internet: on") : Sprache.t("Liedtexte aus dem Netz: aus", "Lyrics from the internet: off")
            onGedrueckt: Liedtext.erlaubeNetz(!Liedtext.netz)
        }
        Knopf {
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            symbol: "lyrics"
            symbolGroesse: 17
            text: Sprache.t("Datei wählen", "Choose file")
            flach: !wurzel.waehlt
            aktiv: wurzel.waehlt
            onGedrueckt: {
                wurzel.waehlt = !wurzel.waehlt;
                if (wurzel.waehlt)
                    Liedtext.sucheDateien();
            }
        }
    }

    ListView {
        id: liste
        visible: !wurzel.waehlt && Liedtext.zeilen.length > 0
        y: 42
        width: parent.width
        height: parent.height - y
        clip: true
        model: Liedtext.zeilen
        // Die aktuelle Zeile gleitet ins obere Drittel; die nächsten sieht man kommen.
        function zentriere(weich) {
            if (!Liedtext.synchron || wurzel.aktuell < 0 || count === 0) {
                if (!weich)
                    positionViewAtBeginning();
                return;
            }
            const vorher = contentY;
            positionViewAtIndex(wurzel.aktuell, ListView.Beginning);
            const ziel = Math.max(originY, Math.min(contentY - height * 0.3, originY + contentHeight - height));
            gleiten.stop();
            if (weich) {
                contentY = vorher;
                gleiten.to = ziel;
                gleiten.start();
            } else
                contentY = ziel;
        }
        NumberAnimation {
            id: gleiten
            target: liste
            property: "contentY"
            duration: 450
            easing.type: Easing.OutCubic
        }
        boundsBehavior: Flickable.StopAtBounds
        // Sanft ausblenden an den Rändern
        delegate: Item {
            id: zeile
            required property var modelData
            required property int index
            readonly property bool jetzt: index === wurzel.aktuell
            readonly property int abstand: Math.abs(index - wurzel.aktuell)
            width: liste.width
            height: text.implicitHeight + 10
            Schrift {
                id: text
                y: 5
                width: parent.width - 8
                text: zeile.modelData[1] === "" ? "♪" : zeile.modelData[1]
                wrapMode: Text.Wrap
                maximumLineCount: 2
                groesse: zeile.jetzt ? Optik.gross + 6 : Optik.gross + 1
                font.weight: zeile.jetzt ? Font.Bold : Font.Normal
                color: zeile.jetzt ? Optik.text : !Liedtext.synchron || wurzel.aktuell < 0 ? Optik.text : Optik.leise
                opacity: !Liedtext.synchron || zeile.jetzt ? 1 : Math.max(0.35, 1 - zeile.abstand * 0.18)
                Behavior on groesse {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: Liedtext.synchron && wurzel.springbar && zeile.modelData[0] >= 0
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: wurzel.gesprungen(Math.max(0, zeile.modelData[0] - Liedtext.versatz))
            }
        }
    }

    // Kein Text da: sagen warum, und was man tun kann.
    Column {
        visible: !wurzel.waehlt && Liedtext.zeilen.length === 0
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 14
        width: Math.min(parent.width - 40, 460)
        spacing: 10
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            groesse: Optik.gross + 3
            font.weight: Font.DemiBold
            text: wurzel.titel === "" ? Sprache.t("Kein Lied", "No track") : Liedtext.sucht ? Sprache.t("Suche Liedtext …", "Looking for lyrics …") : Sprache.t("Kein Liedtext gefunden", "No lyrics found")
        }
        Schrift {
            visible: wurzel.titel !== "" && !Liedtext.sucht
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            leise: true
            lineHeight: 1.2
            text: Liedtext.netzFehler ? Sprache.t("lrclib.net ist gerade nicht erreichbar.", "lrclib.net cannot be reached right now.") : Liedtext.netz ? Sprache.t("Auch lrclib.net kennt dieses Lied nicht. Eine .lrc-Datei mit gleichem Namen neben dem Lied wird immer gefunden.", "lrclib.net does not know this track either. A .lrc file with the same name next to the track is always found.") : Sprache.t("Lege eine .lrc-Datei mit gleichem Namen neben das Lied oder wähle eine. Auf Wunsch holt Orchard Liedtexte aus dem Netz – dann gehen Titel und Künstler an lrclib.net.", "Put a .lrc file with the same name next to the track or choose one. If you like, Orchard fetches lyrics from the internet – title and artist are then sent to lrclib.net.")
        }
        Knopf {
            visible: wurzel.titel !== "" && !Liedtext.sucht && !Liedtext.netz
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "cloud_download"
            text: Sprache.t("Liedtexte aus dem Netz holen", "Fetch lyrics from the internet")
            onGedrueckt: Liedtext.erlaubeNetz(true)
        }
    }

    // Datei wählen: gefundene .lrc in Musik und Downloads, oder einen Pfad eintippen.
    Item {
        visible: wurzel.waehlt
        y: 42
        width: parent.width
        height: parent.height - y
        Suchfeld {
            id: suche
            width: parent.width
            hinweis: Sprache.t("Suchen oder Pfad zu einer .lrc-Datei", "Search or path to a .lrc file")
            onVisibleChanged: if (visible)
                feld.forceActiveFocus()
            onAngenommen: {
                const t = text.trim().replace(/^~\//, Quickshell.env("HOME") + "/");
                const p = t.startsWith("/") ? t : treffer.model[0]?.pfad ?? "";
                if (p !== "") {
                    Liedtext.waehleDatei(p);
                    wurzel.waehlt = false;
                    text = "";
                }
            }
        }
        ListView {
            id: treffer
            anchors.top: suche.bottom
            anchors.topMargin: 6
            width: parent.width
            height: parent.height - suche.height - 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: {
                const w = suche.text.trim().toLowerCase().split(/\s+/).filter(x => x !== "");
                const zuerst = (wurzel.kuenstler + " " + wurzel.titel).toLowerCase();
                return Liedtext.dateien.filter(d => w.every(x => d.name.toLowerCase().includes(x)))
                    .sort((a, b) => (zuerst.includes(b.name.toLowerCase().split(" - ").pop()) ? 1 : 0) - (zuerst.includes(a.name.toLowerCase().split(" - ").pop()) ? 1 : 0)).slice(0, 80);
            }
            delegate: Rectangle {
                id: eintrag
                required property var modelData
                width: treffer.width
                height: 34
                radius: height / 2
                color: zeiger.hovered ? Optik.beruehrt : "transparent"
                Symbol {
                    id: zeichen
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    name: "lyrics"
                    color: Optik.leise
                }
                Schrift {
                    anchors.left: zeichen.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: eintrag.modelData.name
                }
                HoverHandler {
                    id: zeiger
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: {
                        Klang.spiele("klick");
                        Liedtext.waehleDatei(eintrag.modelData.pfad);
                        wurzel.waehlt = false;
                    }
                }
            }
            Schrift {
                visible: treffer.count === 0
                anchors.centerIn: parent
                leise: true
                text: Liedtext.suchtDateien ? Sprache.t("Suche …", "Searching …") : Sprache.t("Keine .lrc-Dateien in Musik oder Downloads", "No .lrc files in Music or Downloads")
            }
        }
    }
}

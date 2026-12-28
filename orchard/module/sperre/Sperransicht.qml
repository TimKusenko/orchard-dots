import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Aussehen von Sperre und Login: große ruhige Uhr, Passwort in einer Glas-Pille, der Rest leise am Rand.
// Einstellbar unter „anmeldung.*“ (Einstellungen → Anmeldung, gilt für beide) und „sperre.*“ (Einstellungen →
// Sperre, nur die Sperre). Geprüft wird hier nichts, das machen Sperre.qml und login.qml.
// login: ohne Musik, Wetter, Mitteilungen und Ausschalten (das bringt der Login selbst mit).
// vorschau: nur ansehen, keine Eingabe; als Sperre mit Beispiel-Mitteilungen und -Musik.
Item {
    id: wurzel

    property string eingabe: ""
    property string meldung: ""
    property string name: ""
    property bool beschaeftigt: false
    property bool login: false
    property bool vorschau: false
    property bool entsperrt: false // Sperre.qml: Passwort stimmt, jetzt ausblenden
    property alias unten: zusatz.data // Knöpfe unten rechts (Login: Benutzer, Ausschalten …)
    readonly property string stil: Einstellungen.wert("sperre.uhrStil", "gross")
    readonly property real mass: Math.min(height / 768, width / 1100)
    readonly property bool sperre: !login // Elemente nur für die Sperre
    // Für den Bearbeiten-Modus (SperreAnpassen.qml): wo Uhr, Widgets und Passwortfeld gerade liegen.
    readonly property var teile: ({ uhr: kopf, mitteilungen: mitteilungen, woche: woche, anmeldung: anmeldung, infos: infos, energie: energie, musik: musik })
    signal getippt(string t)
    signal fertig

    // ── Einstellungen ──
    readonly property string hintergrund: Einstellungen.wert("anmeldung.hintergrund", "bild")
    readonly property string eigenesBild: Bild.pfad(Einstellungen.wert("anmeldung.bild", ""))
    readonly property real unschaerfe: Einstellungen.wert("anmeldung.unschaerfe", 0)
    readonly property real dunkel: Einstellungen.wert("anmeldung.abdunkeln", 35) / 35
    readonly property string lage: Einstellungen.wert("anmeldung.lage", "unten")
    readonly property bool links: lage === "links"
    readonly property string uhrLage: Einstellungen.wert("anmeldung.uhrLage", "oben")
    readonly property bool uhrLinks: uhrLage === "links" || (uhrLage === "oben" && links)
    readonly property bool uhrRechts: uhrLage === "rechts"
    readonly property string avatar: Einstellungen.wert("anmeldung.avatar", "buchstabe")
    readonly property string avatarDatei: Bild.pfad(Einstellungen.wert("anmeldung.avatarBild", "") || Quickshell.env("HOME") + "/.face")
    readonly property string gruss: Einstellungen.wert("anmeldung.gruss", "aus")
    readonly property string nachricht: (Einstellungen.wert("anmeldung.nachricht", "") || "").trim()
    readonly property string entsperrStil: Einstellungen.wert("sperre.animation", "zoom")
    readonly property color verlauf: Einstellungen.wert("anmeldung.verlauf", "akzent") === "eigen" ? (Einstellungen.wert("anmeldung.verlaufFarbe", "#7c5cff") || Optik.akzent) : Optik.akzent
    // Glas zeigt den Ausschnitt des Schreibtischbilds. Passt das nicht zum Hintergrund, wird es mattes Glas.
    readonly property bool echtesGlas: hintergrund === "bild" && unschaerfe === 0
    readonly property url quelle: hintergrund === "eigen" && eigenesBild !== "" ? Bild.url(eigenesBild) : hintergrund === "diashow" && dias.count > 0 ? dias.get(diaNr % dias.count, "fileUrl") : Bild.quelle

    function wackle() {
        feld.text = "";
        wackeln.restart();
        feld.forceActiveFocus();
    }
    function begruessung() {
        if (gruss === "eigen")
            return Einstellungen.wert("anmeldung.grussText", "");
        if (gruss !== "tageszeit")
            return "";
        const h = uhr.date.getHours();
        const vor = (name.split(" ")[0] ?? "");
        const g = h < 5 ? Sprache.t("Hallo", "Hello") : h < 11 ? Sprache.t("Guten Morgen", "Good morning") : h < 18 ? Sprache.t("Guten Tag", "Good afternoon") : Sprache.t("Guten Abend", "Good evening");
        return vor !== "" ? g + ", " + vor : g;
    }
    property real auf: vorschau ? 1 : 0
    Component.onCompleted: {
        auf = 1;
        if (!vorschau)
            feld.forceActiveFocus();
    }
    Behavior on auf {
        enabled: !wurzel.vorschau
        NumberAnimation {
            duration: Bewegung.oeffnen * 1.6
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }
    // Entsperren: 0 → 1, danach gibt Sperre.qml den Bildschirm frei. Nur Bewegung, geprüft ist da schon alles.
    property real weg: 0
    readonly property real sicht: auf * (1 - weg)
    onEntsperrtChanged: weg = entsperrt && entsperrStil !== "aus" ? 1 : 0
    Behavior on weg {
        enabled: wurzel.entsperrt
        NumberAnimation {
            duration: 380
            easing.type: Easing.InCubic
        }
    }
    readonly property real hoch: entsperrStil === "hoch" ? -wurzel.height * 0.18 * weg : 0

    // ── Hintergrund ──
    FolderListModel {
        id: dias
        folder: wurzel.hintergrund === "diashow" ? Bild.url(Bild.pfad(Einstellungen.wert("anmeldung.diashowOrdner", "") || Bild.datei.replace(/\/[^\/]*$/, ""))) : ""
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG"]
        showDirs: false
        sortField: FolderListModel.Name
    }
    property int diaNr: 0
    // Diashow: wechselt alle paar Minuten mit weicher Überblendung. Kein Takt, solange nur ein Bild da ist.
    Timer {
        interval: Math.max(1, Einstellungen.wert("anmeldung.diashowMinuten", 5)) * 60000
        running: wurzel.hintergrund === "diashow" && dias.count > 1
        repeat: true
        onTriggered: {
            vorher.source = bild.source;
            vorher.opacity = 1;
            wurzel.diaNr = (wurzel.diaNr + 1) % dias.count;
            blende.restart();
        }
    }
    Item {
        anchors.fill: parent
        clip: true
        Item {
            id: bildHuelle
            anchors.fill: parent
            scale: (1.05 - 0.05 * wurzel.auf) * (wurzel.entsperrStil === "zoom" ? 1 + 0.08 * wurzel.weg : 1)
            visible: wurzel.hintergrund !== "farbe"
            Image {
                id: bild
                anchors.fill: parent
                source: parent.visible ? wurzel.quelle : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(wurzel.width, 0)
                asynchronous: true
            }
            Image {
                id: vorher
                anchors.fill: parent
                visible: opacity > 0
                opacity: 0
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(wurzel.width, 0)
                NumberAnimation {
                    id: blende
                    target: vorher
                    property: "opacity"
                    to: 0
                    duration: 1400
                    easing.type: Easing.InOutQuad
                    onFinished: vorher.source = ""
                }
            }
            // Weichzeichnen kostet nur einmal: Das Bild steht still, nur beim Öffnen wird neu gerechnet.
            layer.enabled: wurzel.unschaerfe > 0
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1
                blurMax: Math.round(wurzel.unschaerfe * Math.max(0.3, wurzel.mass))
                autoPaddingEnabled: false
            }
        }
        // Immer dunkel, auch im hellen Modus: Uhr und Schrift darauf sind weiß (wie die Abdunklung darüber).
        Rectangle {
            anchors.fill: parent
            visible: wurzel.hintergrund === "farbe"
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.tint("#232637", Qt.alpha(wurzel.verlauf, 0.7))
                }
                GradientStop {
                    position: 0.6
                    color: Qt.tint("#171923", Qt.alpha(wurzel.verlauf, 0.3))
                }
                GradientStop {
                    position: 1
                    color: "#0c0d12"
                }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        opacity: wurzel.sicht
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, Math.min(0.92, 0.45 * wurzel.dunkel))
            }
            GradientStop {
                position: 0.55
                color: Qt.rgba(0, 0, 0, Math.min(0.92, 0.18 * wurzel.dunkel))
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, Math.min(0.92, 0.5 * wurzel.dunkel))
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !wurzel.vorschau
        onClicked: feld.forceActiveFocus()
    }

    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    component Hell: Schrift {
        color: "#ffffff"
    }

    // ── Uhr ──
    Sperruhr {
        id: kopf
        readonly property real ziel: wurzel.uhrLage === "mitte" ? wurzel.height * (wurzel.lage === "mitte" ? 0.3 : 0.4) - height / 2 : wurzel.height * (wurzel.stil === "gestapelt" ? 0.075 : wurzel.stil === "klein" ? 0.09 : wurzel.stil === "analog" ? 0.07 : wurzel.lage === "mitte" ? 0.08 : 0.13)
        mass: wurzel.mass
        jetzt: uhr.date
        links: wurzel.uhrLinks
        rechts: wurzel.uhrRechts
        x: wurzel.uhrLinks ? wurzel.width * 0.07 : wurzel.uhrRechts ? wurzel.width * 0.93 - width : (wurzel.width - width) / 2
        y: ziel - 26 * (1 - wurzel.auf) + (wurzel.entsperrStil === "hoch" ? wurzel.hoch * 1.4 : -20 * wurzel.weg)
        opacity: wurzel.sicht
    }

    // ── Mitteilungen unter der Uhr (nur Sperre) ──
    SperrMitteilungen {
        id: mitteilungen
        readonly property real untenDran: woche.visible ? woche.y + woche.height + 14 : kopf.y + kopf.height + 26 * wurzel.mass
        // Reicht der Platz unter der Uhr nicht für eine Karte, rücken die Mitteilungen rechts an den Rand.
        readonly property bool seitlich: anmeldung.y - untenDran - 24 < 70 && !wurzel.uhrRechts
        readonly property real oben: seitlich ? energie.y + energie.height + 24 : untenDran
        readonly property real platz: seitlich ? (musik.visible ? musik.y : wurzel.height - 26) - oben - 24 : anmeldung.y - oben - 24
        ansicht: wurzel
        echtesGlas: wurzel.echtesGlas
        links: wurzel.uhrLinks && !seitlich
        width: Math.min(380, wurzel.width * 0.4)
        x: seitlich ? wurzel.width - width - 22 : wurzel.uhrLinks ? wurzel.width * 0.07 : wurzel.uhrRechts ? wurzel.width * 0.93 - width : (wurzel.width - width) / 2
        y: oben + 20 * (1 - wurzel.auf) + wurzel.hoch
        opacity: wurzel.sicht
        hoechstens: Math.max(1, Math.min(3, Math.floor(platz / 74)))
        visible: wurzel.sperre && art !== "aus" && liste.length > 0 && platz > 44
        liste: {
            if (!wurzel.sperre)
                return [];
            if (wurzel.vorschau)
                return [{ app: Sprache.t("Nachrichten", "Messages"), titel: "Alex", text: Sprache.t("Bin in zehn Minuten da!", "Be there in ten minutes!"), wann: Sprache.t("jetzt", "now") }, { app: Sprache.t("Kalender", "Calendar"), titel: Sprache.t("Training um 18 Uhr", "Training at 6 pm"), text: Sprache.t("In 30 Minuten", "In 30 minutes"), wann: "17:30" }];
            return Mitteilungen.verlauf.map(m => ({ app: Mitteilungen.appName(m), titel: m.summary ?? "", text: m.body ?? "", wann: Mitteilungen.wann(m) }));
        }
    }

    // ── Anmeldung: Bild, Gruß, Name, Passwort ──
    Column {
        id: anmeldung
        readonly property real unten: wurzel.height * 0.12
        x: wurzel.links ? wurzel.width * 0.07 : (wurzel.width - width) / 2
        y: (wurzel.lage === "mitte" ? wurzel.height * 0.62 - height / 2 : wurzel.height - height - unten) + 26 * (1 - wurzel.auf) + (wurzel.entsperrStil === "hoch" ? wurzel.hoch : 16 * wurzel.weg)
        opacity: wurzel.sicht
        spacing: 12
        Item {
            id: profil
            readonly property bool mitBild: wurzel.avatar === "bild" && foto.status === Image.Ready
            x: wurzel.links ? 0 : (parent.width - width) / 2
            visible: wurzel.avatar !== "aus"
            width: Math.round(84 * Math.max(0.8, wurzel.mass))
            height: width
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                visible: !profil.mitBild
                color: Qt.rgba(1, 1, 1, 0.2)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.35)
                Hell {
                    anchors.centerIn: parent
                    text: wurzel.name.charAt(0).toUpperCase()
                    groesse: Math.round(parent.width * 0.42)
                    font.weight: Font.DemiBold
                }
            }
            Image {
                id: foto
                anchors.fill: parent
                visible: false
                source: wurzel.avatar === "bild" ? Bild.url(wurzel.avatarDatei) : ""
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            Rectangle {
                id: maske
                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                visible: profil.mitBild
                source: foto
                maskEnabled: true
                maskSource: maske
            }
            Rectangle {
                anchors.fill: parent
                visible: profil.mitBild
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.35)
            }
        }
        Hell {
            readonly property string gruss: wurzel.begruessung()
            x: wurzel.links ? 0 : (parent.width - width) / 2
            visible: gruss !== ""
            text: gruss
            groesse: Math.round(22 * Math.max(0.8, wurzel.mass))
            font.weight: Font.DemiBold
        }
        Hell {
            x: wurzel.links ? 0 : (parent.width - width) / 2
            // Der Gruß nach Tageszeit nennt den Namen schon.
            visible: wurzel.gruss !== "tageszeit"
            text: wurzel.name
            groesse: 16
            font.weight: wurzel.gruss === "aus" ? Font.DemiBold : Font.Medium
            color: wurzel.gruss === "aus" ? "#ffffff" : "#d9ffffff"
        }
        Item {
            id: kapsel
            x: wurzel.links ? 0 : (parent.width - width) / 2
            width: 300
            height: 52
            transform: Translate {
                id: ruck
            }
            SequentialAnimation {
                id: wackeln
                loops: 3
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: -9
                    duration: 45
                }
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: 9
                    duration: 70
                }
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: 0
                    duration: 45
                }
            }
            Glas {
                ort: anmeldung
                dx: kapsel.x
                dy: kapsel.y
            }
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                border.width: wurzel.meldung !== "" ? 2 : 0
                border.color: Optik.warnung
            }
            Symbol {
                id: schloss
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                name: wurzel.entsperrt ? "lock_open" : "lock"
                voll: true
                groesse: 18
                color: wurzel.entsperrt ? Optik.gut : Optik.leise
            }
            TextInput {
                id: feld
                anchors {
                    left: schloss.right
                    right: pfeil.left
                    leftMargin: 10
                    rightMargin: 8
                    verticalCenter: parent.verticalCenter
                }
                clip: true
                focus: !wurzel.vorschau
                enabled: !wurzel.vorschau
                echoMode: TextInput.Password
                passwordCharacter: "●"
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                readOnly: wurzel.beschaeftigt || wurzel.vorschau || wurzel.entsperrt
                color: Optik.text
                font.family: Optik.schrift
                font.pixelSize: 15
                Accessible.name: Sprache.t("Passwort", "Password")
                onTextEdited: wurzel.getippt(text)
                onAccepted: wurzel.fertig()
                Keys.onEscapePressed: {
                    text = "";
                    wurzel.getippt("");
                }
                Schrift {
                    visible: feld.text === ""
                    text: Sprache.t("Passwort", "Password")
                    groesse: 15
                    leise: true
                }
            }
            Rectangle {
                id: pfeil
                readonly property bool bereit: feld.text !== "" || wurzel.beschaeftigt
                anchors {
                    right: parent.right
                    rightMargin: 7
                    verticalCenter: parent.verticalCenter
                }
                width: 38
                height: 38
                radius: 19
                color: bereit ? Optik.akzent : Optik.erhoben
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.beschaeftigt ? "hourglass_empty" : "arrow_forward"
                    groesse: 20
                    color: pfeil.bereit ? Optik.aufAkzent : Optik.leise
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !wurzel.vorschau
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.fertig()
                }
            }
        }
        Hell {
            // Feste Breite: Ein leerer Text ließe die Pille springen.
            x: wurzel.links ? 0 : (parent.width - width) / 2
            width: kapsel.width + (wurzel.links ? 0 : 120)
            height: 20
            horizontalAlignment: wurzel.links ? Text.AlignLeft : Text.AlignHCenter
            text: wurzel.meldung
            color: "#ffc2bb"
            font.weight: Font.Medium
        }
    }

    // ── Eigene Nachricht, unten in der Mitte (etwa „Gefunden? Bitte melden: …“) ──
    Hell {
        visible: wurzel.nachricht !== ""
        width: Math.min(implicitWidth, wurzel.width - 2 * Math.max(infos.width, rechtsUnten.width) - 120)
        x: (wurzel.width - width) / 2
        y: wurzel.height - height - 36 + 20 * (1 - wurzel.auf)
        opacity: wurzel.sicht * 0.92
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        text: wurzel.nachricht
        groesse: Math.round(14 * Math.max(0.85, wurzel.mass))
        font.weight: Font.Medium
    }

    // ── Woche (Kalender) und nächster Wecker unter der Uhr, gleich ausgerichtet ──
    // Privatsphäre: Vorgabe nur Punkte und Anzahl; Titel nur, wenn „sperre.kalenderInhalt“ = titel.
    Item {
        id: woche
        readonly property date heute: uhr.date
        readonly property int beginn: Einstellungen.wert("uebersicht.woche", "mo") === "so" ? 0 : 1
        readonly property bool mitWoche: Einstellungen.wert("sperre.kalender", false)
        readonly property bool mitTiteln: Einstellungen.wert("sperre.kalenderInhalt", "punkte") === "titel"
        readonly property bool mitWecker: wurzel.sperre && Einstellungen.wert("sperre.wecker", true) && Wecker.naechsterWecker > 0
        readonly property bool mitDaten: mitWoche && wurzel.sperre
        // Login (wurzel.sperre falsch) fasst Termine und Wecker nie an. Termine nur laden, solange die Woche auf der Sperre zu sehen ist (orchard-kalender, lokal, kein Netz).
        property bool _angemeldet: false
        function melde() {
            if (mitDaten !== _angemeldet) {
                Termine.gebraucht += mitDaten ? 1 : -1;
                _angemeldet = mitDaten;
            }
        }
        onMitDatenChanged: melde()
        Component.onCompleted: melde()
        Component.onDestruction: if (_angemeldet)
            Termine.gebraucht--
        function schluessel(d) {
            return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0");
        }
        function zeit(d) {
            return Qt.formatTime(d, Einstellungen.wert("anmeldung.uhr24", true) ? "H:mm" : "h:mm AP");
        }
        readonly property string heuteS: schluessel(heute)
        readonly property int heuteTermine: mitDaten ? (Termine.zahl[heuteS] ?? 0) : 0
        readonly property int heuteErinnerungen: mitDaten ? (Termine.faellig[heuteS] ?? 0) : 0
        // Mit Titeln: die nächsten zwei Termine von heute (noch nicht vorbei).
        readonly property var heuteListe: mitTiteln && mitDaten ? Termine.termine.filter(t => (t.beginn ?? "").slice(0, 10) === heuteS).slice(0, 2) : []
        readonly property string zusammenfassung: {
            const teile = [];
            if (heuteTermine > 0)
                teile.push(heuteTermine === 1 ? Sprache.t("1 Termin", "1 event") : Sprache.t(heuteTermine + " Termine", heuteTermine + " events"));
            if (heuteErinnerungen > 0)
                teile.push(heuteErinnerungen === 1 ? Sprache.t("1 Erinnerung", "1 reminder") : Sprache.t(heuteErinnerungen + " Erinnerungen", heuteErinnerungen + " reminders"));
            return teile.length > 0 ? Sprache.t("Heute: ", "Today: ") + teile.join(" · ") : Sprache.t("Heute keine Termine", "Nothing scheduled today");
        }
        readonly property string weckerText: {
            if (!mitWecker)
                return "";
            const d = new Date(Wecker.naechsterWecker);
            const morgen = new Date(heute.getFullYear(), heute.getMonth(), heute.getDate() + 1);
            const tag = d.toDateString() === heute.toDateString() ? "" : d.toDateString() === morgen.toDateString() ? Sprache.t("morgen ", "tomorrow ") : d.toLocaleString(Sprache.gebiet, "ddd") + " ";
            return Sprache.t("Nächster Wecker ", "Next alarm ") + tag + zeit(d);
        }
        visible: mitWoche || mitWecker
        width: 7 * 36 + 20
        // Mit Woche steht der Wecker als letzte Zeile in der Karte, sonst als eigene Pille.
        height: mitWoche ? tageFeld.height : mitWecker ? weckerZeile.height : 0
        x: wurzel.uhrLinks ? wurzel.width * 0.07 : wurzel.uhrRechts ? wurzel.width * 0.93 - width : (wurzel.width - width) / 2
        y: kopf.y + kopf.height + 22 * wurzel.mass + 10 * (1 - wurzel.auf)
        opacity: wurzel.sicht
        Item {
            id: tageFeld
            visible: woche.mitWoche
            width: parent.width
            height: 72 + (infoSpalte.visible ? infoSpalte.height + 10 : 0)
            SperrGlas {
                ansicht: wurzel
                echt: wurzel.echtesGlas
                rund: 18
            }
            Row {
                x: 10
                y: 6
                Repeater {
                    model: 7
                    Item {
                        id: tagZelle
                        required property int index
                        readonly property date tag: {
                            const h = woche.heute;
                            const start = new Date(h.getFullYear(), h.getMonth(), h.getDate() - ((h.getDay() - woche.beginn + 7) % 7));
                            return new Date(start.getFullYear(), start.getMonth(), start.getDate() + index);
                        }
                        readonly property bool istHeute: tag.toDateString() === woche.heute.toDateString()
                        readonly property string s: woche.schluessel(tag)
                        readonly property var farben: woche.mitDaten ? (Termine.tage[s] ?? []) : []
                        readonly property int anzahl: woche.mitDaten ? (Termine.zahl[s] ?? 0) + (Termine.faellig[s] ?? 0) : 0
                        width: 36
                        height: 60
                        Schrift {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 2
                            text: tagZelle.tag.toLocaleString(Sprache.gebiet, "ddd").slice(0, 2)
                            groesse: Optik.klein
                            leise: !tagZelle.istHeute
                            font.weight: Font.Medium
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 21
                            width: 28
                            height: 28
                            radius: 14
                            color: tagZelle.istHeute ? Optik.akzent : "transparent"
                            Schrift {
                                anchors.centerIn: parent
                                text: tagZelle.tag.getDate()
                                font.weight: tagZelle.istHeute ? Font.Bold : Font.Normal
                                color: tagZelle.istHeute ? Optik.aufAkzent : Optik.text
                                font.features: ({ tnum: 1 })
                            }
                        }
                        // Ein Punkt je Termin/Erinnerung (höchstens drei), in der Farbe des Kalenders – nie ein Titel.
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 53
                            spacing: 3
                            Repeater {
                                model: Math.min(3, tagZelle.anzahl)
                                Rectangle {
                                    required property int index
                                    width: 5
                                    height: 5
                                    radius: 2.5
                                    color: tagZelle.farben[index] ?? (tagZelle.farben[0] ?? Optik.akzent)
                                    opacity: tagZelle.tag < new Date(woche.heute.getFullYear(), woche.heute.getMonth(), woche.heute.getDate()) ? 0.45 : 1
                                }
                            }
                        }
                    }
                }
            }
            Column {
                id: infoSpalte
                readonly property bool mitTerminen: woche.mitDaten && Termine.geladen
                visible: mitTerminen || woche.mitWecker
                x: 16
                y: 70
                width: parent.width - 32
                spacing: 4
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Optik.linie
                }
                Schrift {
                    width: parent.width
                    visible: infoSpalte.mitTerminen && woche.heuteListe.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    text: woche.zusammenfassung
                    groesse: Optik.klein
                    leise: true
                }
                Repeater {
                    model: woche.heuteListe
                    Row {
                        required property var modelData
                        width: infoSpalte.width
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 4
                            height: 14
                            radius: 2
                            color: modelData.farbe ?? Optik.akzent
                        }
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.ganztag ? Sprache.t("ganztägig", "all day") : woche.zeit(new Date(modelData.beginn))
                            groesse: Optik.klein
                            leise: true
                            font.features: ({ tnum: 1 })
                        }
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x
                            text: modelData.titel || Sprache.t("Ohne Titel", "Untitled")
                            groesse: Optik.klein
                            elide: Text.ElideRight
                        }
                    }
                }
                Row {
                    visible: woche.mitWecker
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "alarm"
                        groesse: 15
                        voll: true
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: woche.weckerText
                        groesse: Optik.klein
                        font.weight: Font.Medium
                        font.features: ({ tnum: 1 })
                    }
                }
            }
        }
        // Nächster Wecker, eine leise Pille
        Item {
            id: weckerZeile
            visible: woche.mitWecker && !woche.mitWoche
            width: weckerReihe.implicitWidth + 28
            height: 32
            x: wurzel.uhrLinks ? 0 : wurzel.uhrRechts ? parent.width - width : (parent.width - width) / 2
            SperrGlas {
                ansicht: wurzel
                echt: wurzel.echtesGlas
            }
            Row {
                id: weckerReihe
                anchors.centerIn: parent
                spacing: 7
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "alarm"
                    groesse: 16
                    voll: true
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: woche.weckerText
                    groesse: Optik.klein
                    font.weight: Font.Medium
                    font.features: ({ tnum: 1 })
                }
            }
        }
    }

    // Links Wetter, Akku, Netz, Tastatur. Das Wetter kommt nur aus dem letzten Stand, gesperrt fragt niemand das Netz.
    Row {
        id: infos
        readonly property bool mitWetter: !wurzel.login && Einstellungen.wert("sperre.wetter", true) && Wetter.da && Date.now() - Wetter.daten.zeit < 6 * 3600000
        readonly property bool mitAkku: Einstellungen.wert("anmeldung.akku", true) && Akku.da
        readonly property bool mitNetz: Einstellungen.wert("anmeldung.netz", false)
        readonly property bool mitTastatur: Einstellungen.wert("anmeldung.tastatur", true) && tastatur.kurz !== ""
        x: 26
        y: wurzel.height - height - 26 + 20 * (1 - wurzel.auf) + 20 * wurzel.weg
        opacity: wurzel.sicht
        spacing: 10
        component Info: Item {
            id: info
            property string symbol
            property string text
            property color farbe: Optik.text
            signal geklickt
            width: infoReihe.implicitWidth + 30
            height: 40
            Glas {
                ort: infos
                dx: info.x
            }
            Row {
                id: infoReihe
                anchors.centerIn: parent
                spacing: 8
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: info.symbol
                    voll: true
                    color: info.farbe
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: text !== ""
                    text: info.text
                    font.weight: Font.Medium
                }
            }
        }
        Info {
            visible: infos.mitWetter
            symbol: infos.mitWetter ? Wetter.symbol(Wetter.daten.code, Wetter.daten.tag) : ""
            text: infos.mitWetter ? Wetter.daten.grad + "° · " + Wetter.wort(Wetter.daten.code) : ""
        }
        Info {
            visible: infos.mitAkku
            symbol: infos.mitAkku ? Akku.symbol : ""
            text: infos.mitAkku ? Akku.prozent + " %" : ""
            farbe: infos.mitAkku && Akku.knapp ? Optik.warnung : Optik.text
        }
        Info {
            visible: infos.mitNetz
            symbol: infos.mitNetz ? Netz.symbol : ""
            text: !infos.mitNetz ? "" : Netz.kabel ? Sprache.t("Kabel", "Ethernet") : Netz.netz ? Netz.netz.name : Sprache.t("Nicht verbunden", "Not connected")
            farbe: infos.mitNetz && !Netz.verbunden ? Optik.warnung : Optik.text
        }
        // Tastaturbelegung: wichtig fürs Passwort. Antippen wechselt zur nächsten Belegung.
        Info {
            id: tastaturInfo
            visible: infos.mitTastatur
            symbol: "keyboard"
            text: tastatur.kurz
            MouseArea {
                anchors.fill: parent
                enabled: !wurzel.vorschau
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
                    tastaturNach.restart();
                    feld.forceActiveFocus();
                }
            }
        }
    }
    Process {
        id: tastatur
        property string kurz: wurzel.vorschau ? "DE" : ""
        running: !wurzel.vorschau && Einstellungen.wert("anmeldung.tastatur", true)
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const l = JSON.parse(text).keyboards;
                    const t = l.find(k => k.main) ?? l[0];
                    tastatur.kurz = (t.layout.split(",")[t.active_layout_index ?? 0] ?? t.layout.split(",")[0]).trim().slice(0, 3).toUpperCase();
                } catch (e) {}
            }
        }
    }
    Timer {
        id: tastaturNach
        interval: 200
        onTriggered: tastatur.running = true
    }

    // ── Oben rechts: Ruhezustand, Neustart, Ausschalten (nur Sperre; zweimal tippen gegen Versehen) ──
    Item {
        id: energie
        property string frage: ""
        readonly property var knoepfe: [["schlafen", "bedtime", "Ruhezustand", "Sleep"], ["neustart", "restart_alt", "Neu starten", "Restart"], ["ausschalten", "power_settings_new", "Ausschalten", "Shut down"]]
        visible: wurzel.sperre && Einstellungen.wert("sperre.ausschalten", true)
        width: energieReihe.implicitWidth + 12
        height: 44
        x: wurzel.width - width - 22
        y: 22 - 20 * (1 - wurzel.auf) - 20 * wurzel.weg
        opacity: wurzel.sicht
        Timer {
            id: frageWeg
            interval: 3500
            onTriggered: energie.frage = ""
        }
        SperrGlas {
            ansicht: wurzel
            echt: wurzel.echtesGlas
        }
        Row {
            id: energieReihe
            anchors.centerIn: parent
            spacing: 2
            Repeater {
                model: energie.knoepfe
                Knopf {
                    required property var modelData
                    readonly property bool fragt: energie.frage === modelData[0]
                    height: 34
                    width: fragt ? implicitWidth : 34
                    radius: 17
                    flach: !fragt
                    farbe: fragt ? Optik.warnung : "transparent"
                    activeFocusOnTab: false
                    symbol: modelData[1]
                    text: fragt ? Sprache.t("Nochmal: " + modelData[2], "Again: " + modelData[3]) : ""
                    Accessible.name: Sprache.t(modelData[2], modelData[3])
                    onGedrueckt: {
                        if (wurzel.vorschau)
                            return;
                        if (fragt) {
                            energie.frage = "";
                            Energie.tue(modelData[0]);
                        } else {
                            energie.frage = modelData[0];
                            frageWeg.restart();
                        }
                        feld.forceActiveFocus();
                    }
                }
            }
        }
    }

    // Rechts unten: Knöpfe vom Login oder die Musik auf der Sperre.
    Item {
        id: rechtsUnten
        width: musik.visible ? musik.width : zusatzHuelle.visible ? zusatzHuelle.width : 0
    }
    Item {
        id: zusatzHuelle
        visible: zusatz.children.length > 0
        width: zusatz.implicitWidth + 12
        height: Math.max(40, zusatz.implicitHeight + 8)
        x: wurzel.width - width - 26
        y: wurzel.height - height - 26 + 20 * (1 - wurzel.auf)
        opacity: wurzel.sicht
        Glas {
            ort: zusatzHuelle
        }
        Row {
            id: zusatz
            anchors.centerIn: parent
            spacing: 4
        }
    }
    Item {
        id: musik
        readonly property var s: wurzel.login || wurzel.vorschau ? null : Medien.spieler
        readonly property bool beispiel: wurzel.vorschau && wurzel.sperre
        readonly property string kunst: /^(file|data|image):/.test(s?.trackArtUrl ?? "") ? s.trackArtUrl : ""
        visible: wurzel.sperre && Einstellungen.wert("sperre.musik", true) && (beispiel || (!wurzel.vorschau && Medien.da))
        width: 320
        height: 68
        x: wurzel.width - width - 26
        y: wurzel.height - height - 26 + 20 * (1 - wurzel.auf) + 20 * wurzel.weg
        opacity: wurzel.sicht
        Glas {
            ort: musik
            rund: 22
        }
        Rectangle {
            id: huelle
            x: 12
            width: 46
            height: 46
            radius: 12
            anchors.verticalCenter: parent.verticalCenter
            color: Optik.erhoben
            clip: true
            Symbol {
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                name: "music_note"
                voll: true
                groesse: 22
                color: Optik.akzent
            }
            Image {
                id: cover
                anchors.fill: parent
                source: musik.kunst
                sourceSize: Qt.size(92, 92)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors {
                left: huelle.right
                right: knoepfe.left
                leftMargin: 12
                rightMargin: 6
                verticalCenter: parent.verticalCenter
            }
            spacing: 1
            Schrift {
                width: parent.width
                text: musik.beispiel ? Sprache.t("Ein Lied", "A song") : musik.s?.trackTitle ?? ""
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                text: musik.beispiel ? Sprache.t("Eine Band", "A band") : musik.s?.trackArtist ?? ""
                leise: true
                groesse: Optik.klein
                elide: Text.ElideRight
            }
        }
        Row {
            id: knoepfe
            anchors {
                right: parent.right
                rightMargin: 10
                verticalCenter: parent.verticalCenter
            }
            component Taste: Knopf {
                width: 34
                height: 34
                radius: 17
                flach: true
                activeFocusOnTab: false
            }
            Taste {
                visible: musik.beispiel || (musik.s?.canGoPrevious ?? false)
                symbol: "skip_previous"
                symbolGroesse: 22
                Accessible.name: Sprache.t("Voriges Lied", "Previous song")
                onGedrueckt: musik.s?.previous()
            }
            Taste {
                symbol: musik.beispiel || musik.s?.isPlaying ? "pause" : "play_arrow"
                symbolGroesse: 24
                Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
                onGedrueckt: musik.s?.togglePlaying()
            }
            Taste {
                visible: musik.beispiel || (musik.s?.canGoNext ?? false)
                symbol: "skip_next"
                symbolGroesse: 22
                Accessible.name: Sprache.t("Nächstes Lied", "Next song")
                onGedrueckt: musik.s?.next()
            }
        }
    }

    // Echtes Glas, wenn der Hintergrund das Schreibtischbild ist; sonst mattes Glas in der Optik-Farbe.
    component Glas: Item {
        id: glas
        property Item ort: null
        property real dx: 0
        property real dy: 0
        property real rund: height / 2
        anchors.fill: parent
        Flaeche {
            anchors.fill: parent
            visible: wurzel.echtesGlas
            radius: glas.rund
            deckung: Optik.decke("sperre")
            ortX: (glas.ort?.x ?? 0) + glas.dx
            ortY: (glas.ort?.y ?? 0) + glas.dy
            schirmB: wurzel.width
            schirmH: wurzel.height
        }
        Rectangle {
            anchors.fill: parent
            visible: !wurzel.echtesGlas
            radius: glas.rund
            color: Qt.alpha(Optik.glasGrund, Math.max(0.55, Optik.decke("sperre")))
            border.width: 1
            border.color: Optik.linie
        }
    }
}

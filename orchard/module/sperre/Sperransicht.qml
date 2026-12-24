import QtQuick
import QtQuick.Effects
import Quickshell
import qs.dienste
import qs.bausteine

// Aussehen von Sperre und Login: große ruhige Uhr, Passwort in einer Glas-Pille, der Rest leise am Rand.
// Alles Einstellbare liegt unter „anmeldung.*“ (Einstellungen → Anmeldung). Geprüft wird hier nichts,
// das machen Sperre.qml und login.qml. login: ohne Musik und Wetter; vorschau: nur ansehen, keine Eingabe.
Item {
    id: wurzel

    property string eingabe: ""
    property string meldung: ""
    property string name: ""
    property bool beschaeftigt: false
    property bool login: false
    property bool vorschau: false
    property alias unten: zusatz.data // Knöpfe unten rechts (Login: Benutzer, Ausschalten …)
    readonly property string stil: Einstellungen.wert("sperre.uhrStil", "gross")
    readonly property real mass: Math.min(height / 768, width / 1100)
    signal getippt(string t)
    signal fertig

    // ── Einstellungen ──
    readonly property string hintergrund: Einstellungen.wert("anmeldung.hintergrund", "bild")
    readonly property string eigenesBild: Bild.pfad(Einstellungen.wert("anmeldung.bild", ""))
    readonly property real unschaerfe: Einstellungen.wert("anmeldung.unschaerfe", 0)
    readonly property real dunkel: Einstellungen.wert("anmeldung.abdunkeln", 35) / 35
    readonly property string lage: Einstellungen.wert("anmeldung.lage", "unten")
    readonly property bool links: lage === "links"
    readonly property string avatar: Einstellungen.wert("anmeldung.avatar", "buchstabe")
    readonly property string avatarDatei: Bild.pfad(Einstellungen.wert("anmeldung.avatarBild", "") || Quickshell.env("HOME") + "/.face")
    readonly property string gruss: Einstellungen.wert("anmeldung.gruss", "aus")
    readonly property string uhrSchrift: Einstellungen.wert("anmeldung.uhrSchrift", "") || Optik.schriftKopf
    readonly property int uhrGewicht: ({ duenn: Font.Light, normal: Font.Normal, halbfett: Font.DemiBold, fett: Font.Bold })[Einstellungen.wert("anmeldung.uhrGewicht", "halbfett")] ?? Font.DemiBold
    // Glas zeigt den Ausschnitt des Schreibtischbilds. Passt das nicht zum Hintergrund, wird es mattes Glas.
    readonly property bool echtesGlas: hintergrund === "bild" && unschaerfe === 0
    readonly property url quelle: hintergrund === "eigen" && eigenesBild !== "" ? Bild.url(eigenesBild) : Bild.quelle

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

    // ── Hintergrund ──
    Item {
        anchors.fill: parent
        clip: true
        Image {
            id: bild
            anchors.fill: parent
            visible: wurzel.hintergrund !== "farbe"
            source: visible ? wurzel.quelle : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(wurzel.width, 0)
            asynchronous: true
            scale: 1.05 - 0.05 * wurzel.auf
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
                    color: Qt.tint("#232637", Qt.alpha(Optik.akzent, 0.7))
                }
                GradientStop {
                    position: 0.6
                    color: Qt.tint("#171923", Qt.alpha(Optik.akzent, 0.3))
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
        opacity: wurzel.auf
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

    // ── Uhr: „gross" in einer Zeile, „gestapelt" Stunden über Minuten, „klein" ruhig oben, „aus" nur das Datum ──
    Column {
        id: kopf
        readonly property real ziel: wurzel.height * (wurzel.stil === "gestapelt" ? 0.075 : wurzel.stil === "klein" ? 0.09 : wurzel.lage === "mitte" ? 0.08 : 0.13)
        x: wurzel.links ? wurzel.width * 0.07 : (wurzel.width - width) / 2
        y: ziel - 26 * (1 - wurzel.auf)
        opacity: wurzel.auf
        spacing: wurzel.stil === "gestapelt" ? 10 * wurzel.mass : 0
        Hell {
            visible: Einstellungen.wert("anmeldung.datum", true) || wurzel.stil === "aus"
            x: wurzel.links ? 0 : (parent.width - width) / 2
            text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM")
            groesse: Math.round((wurzel.stil === "klein" || wurzel.stil === "aus" ? 22 : 20) * wurzel.mass)
            font.weight: Font.Medium
            color: "#e6ffffff"
        }
        Hell {
            visible: wurzel.stil === "gross" || wurzel.stil === "klein"
            x: wurzel.links ? 0 : (parent.width - width) / 2
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: Math.round((wurzel.stil === "klein" ? 72 : 148) * wurzel.mass)
            font.family: wurzel.uhrSchrift
            font.weight: wurzel.uhrGewicht
            font.letterSpacing: (wurzel.stil === "klein" ? -2 : -6) * wurzel.mass
            font.features: ({ tnum: 1 })
            lineHeight: 0.95
        }
        Repeater {
            model: wurzel.stil === "gestapelt" ? ["HH", "mm"] : []
            Hell {
                required property string modelData
                required property int index
                x: wurzel.links ? 0 : (parent.width - width) / 2
                text: uhr.date.toLocaleString(Sprache.gebiet, modelData)
                groesse: Math.round(158 * wurzel.mass)
                height: 128 * wurzel.mass
                font.family: wurzel.uhrSchrift
                font.weight: Math.min(Font.Black, wurzel.uhrGewicht + 100)
                font.letterSpacing: -5 * wurzel.mass
                font.features: ({ tnum: 1 })
                color: index === 0 ? "#ffffff" : Qt.tint(Optik.akzent, "#73ffffff")
            }
        }
    }

    // ── Anmeldung: Bild, Gruß, Name, Passwort ──
    Column {
        id: anmeldung
        readonly property real unten: wurzel.height * 0.12
        x: wurzel.links ? wurzel.width * 0.07 : (wurzel.width - width) / 2
        y: (wurzel.lage === "mitte" ? wurzel.height * 0.62 - height / 2 : wurzel.height - height - unten) + 26 * (1 - wurzel.auf)
        opacity: wurzel.auf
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
                name: "lock"
                voll: true
                groesse: 18
                color: Optik.leise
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
                readOnly: wurzel.beschaeftigt || wurzel.vorschau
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

    // Links Wetter, Akku und Netz. Das Wetter kommt nur aus dem letzten Stand, gesperrt fragt niemand das Netz.
    Row {
        id: infos
        readonly property bool mitWetter: !wurzel.login && Einstellungen.wert("sperre.wetter", true) && Wetter.da && Date.now() - Wetter.daten.zeit < 6 * 3600000
        readonly property bool mitAkku: Einstellungen.wert("anmeldung.akku", true) && Akku.da
        readonly property bool mitNetz: Einstellungen.wert("anmeldung.netz", false)
        x: 26
        y: wurzel.height - height - 26 + 20 * (1 - wurzel.auf)
        opacity: wurzel.auf
        spacing: 10
        component Info: Item {
            id: info
            property string symbol
            property string text
            property color farbe: Optik.text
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
    }

    // Rechts unten: Knöpfe vom Login oder die Musik auf der Sperre.
    Item {
        id: zusatzHuelle
        visible: zusatz.children.length > 0
        width: zusatz.implicitWidth + 12
        height: Math.max(40, zusatz.implicitHeight + 8)
        x: wurzel.width - width - 26
        y: wurzel.height - height - 26 + 20 * (1 - wurzel.auf)
        opacity: wurzel.auf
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
        visible: !wurzel.login && !wurzel.vorschau && Medien.da && Einstellungen.wert("sperre.musik", true)
        width: 300
        height: 64
        x: wurzel.width - width - 26
        y: wurzel.height - height - 26 + 20 * (1 - wurzel.auf)
        opacity: wurzel.auf
        Glas {
            ort: musik
            rund: 22
        }
        Rectangle {
            id: huelle
            x: 10
            width: 44
            height: 44
            radius: 13
            anchors.verticalCenter: parent.verticalCenter
            color: Optik.erhoben
            clip: true
            Symbol {
                anchors.centerIn: parent
                name: "music_note"
                voll: true
                groesse: 22
                color: Optik.akzent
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
                text: musik.s?.trackTitle ?? ""
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                text: musik.s?.trackArtist ?? ""
                leise: true
                groesse: Optik.klein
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
                symbol: musik.s?.isPlaying ? "pause" : "play_arrow"
                symbolGroesse: 24
                Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
                onGedrueckt: musik.s?.togglePlaying()
            }
            Taste {
                visible: musik.s?.canGoNext ?? false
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

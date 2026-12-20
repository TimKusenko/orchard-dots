import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Aussehen der Sperre: große ruhige Uhr, Passwort in einer Glas-Pille, der Rest leise am Rand.
// Geprüft wird hier nichts, das macht Sperre.qml.
Item {
    id: wurzel

    property string eingabe: ""
    property string meldung: ""
    property string name: ""
    property bool beschaeftigt: false
    readonly property string stil: Einstellungen.wert("sperre.uhrStil", "gross")
    readonly property real mass: Math.min(height / 768, width / 1100)
    signal getippt(string t)
    signal fertig

    function wackle() {
        feld.text = "";
        wackeln.restart();
        feld.forceActiveFocus();
    }
    property real auf: 0
    Component.onCompleted: {
        auf = 1;
        feld.forceActiveFocus();
    }
    Behavior on auf {
        NumberAnimation {
            duration: Bewegung.oeffnen * 1.6
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    Image {
        anchors.fill: parent
        source: Bild.quelle
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(wurzel.width, 0)
        asynchronous: true
        scale: 1.05 - 0.05 * wurzel.auf
    }
    Rectangle {
        anchors.fill: parent
        opacity: wurzel.auf
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "#73000000"
            }
            GradientStop {
                position: 0.55
                color: "#2e000000"
            }
            GradientStop {
                position: 1
                color: "#80000000"
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: feld.forceActiveFocus()
    }

    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    component Hell: Schrift {
        color: "#ffffff"
    }

    // Uhr: „gross" in einer Zeile, „gestapelt" Stunden über Minuten.
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: wurzel.height * (wurzel.stil === "gestapelt" ? 0.075 : 0.13) - 26 * (1 - wurzel.auf)
        opacity: wurzel.auf
        spacing: wurzel.stil === "gestapelt" ? 10 * wurzel.mass : 0
        Hell {
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM")
            groesse: Math.round(20 * wurzel.mass)
            font.weight: Font.Medium
            color: "#e6ffffff"
        }
        Hell {
            visible: wurzel.stil !== "gestapelt"
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: Math.round(148 * wurzel.mass)
            font.weight: Font.DemiBold
            font.letterSpacing: -6 * wurzel.mass
            font.features: ({ tnum: 1 })
            lineHeight: 0.95
        }
        Repeater {
            model: wurzel.stil === "gestapelt" ? ["HH", "mm"] : []
            Hell {
                required property string modelData
                required property int index
                anchors.horizontalCenter: parent.horizontalCenter
                text: uhr.date.toLocaleString(Sprache.gebiet, modelData)
                groesse: Math.round(158 * wurzel.mass)
                height: 128 * wurzel.mass
                font.weight: Font.Bold
                font.letterSpacing: -5 * wurzel.mass
                font.features: ({ tnum: 1 })
                color: index === 0 ? "#ffffff" : Qt.tint(Optik.akzent, "#73ffffff")
            }
        }
    }

    Column {
        id: anmeldung
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: wurzel.height * 0.12 - 26 * (1 - wurzel.auf)
        opacity: wurzel.auf
        spacing: 12
        Hell {
            anchors.horizontalCenter: parent.horizontalCenter
            text: wurzel.name
            groesse: 16
            font.weight: Font.DemiBold
        }
        Item {
            id: kapsel
            anchors.horizontalCenter: parent.horizontalCenter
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
                focus: true
                echoMode: TextInput.Password
                passwordCharacter: "●"
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                readOnly: wurzel.beschaeftigt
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
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.fertig()
                }
            }
        }
        Hell {
            // Feste Breite: Ein leerer Text ließe die Pille springen.
            width: kapsel.width + 120
            height: 20
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.meldung
            color: "#ffc2bb"
            font.weight: Font.Medium
        }
    }

    // Links Wetter und Akku. Das Wetter kommt nur aus dem letzten Stand, gesperrt fragt niemand das Netz.
    Row {
        id: infos
        readonly property bool mitWetter: Einstellungen.wert("sperre.wetter", true) && Wetter.da && Date.now() - Wetter.daten.zeit < 6 * 3600000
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
            visible: Akku.da
            symbol: Akku.symbol
            text: Akku.prozent + " %"
            farbe: Akku.knapp ? Optik.warnung : Optik.text
        }
    }

    // Rechts die Musik.
    Item {
        id: musik
        readonly property var s: Medien.spieler
        visible: Medien.da && Einstellungen.wert("sperre.musik", true)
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

    component Glas: Flaeche {
        property Item ort: null
        property real dx: 0
        property real dy: 0
        property real rund: height / 2
        anchors.fill: parent
        radius: rund
        deckung: Math.max(0.35, Optik.deckung)
        ortX: (ort?.x ?? 0) + dx
        ortY: (ort?.y ?? 0) + dy
        schirmB: wurzel.width
        schirmH: wurzel.height
    }
}

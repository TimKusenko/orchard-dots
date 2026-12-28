import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// „Dienste & Erweiterungen“: nicht nur Programme. Je Gruppe (VPN, Drucker, Schriften, Hintergründe) ein Kopf,
// was es dort zu tun gibt (einschalten, einbinden, verwalten), und die Pakete als Karten.
// Darunter die Bausteine der Oberfläche zum Zu- und Abschalten – dieselben Schalter wie in den Einstellungen.
Column {
    id: wurzel

    required property var laden // Laden.qml
    property int spalten: 2
    property real karte: 300
    spacing: 10

    function einstellungen(seite) {
        Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "flaeche", "seite", "einstellungen", seite]);
    }

    Repeater {
        model: wurzel.laden.dienste
        Column {
            id: gruppe
            required property var modelData
            readonly property var k: wurzel.laden.katalog.kategorien?.[modelData.name] ?? null
            width: wurzel.width
            spacing: 10
            bottomPadding: 14

            Row {
                spacing: 10
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: gruppe.k?.symbol ?? "extension"
                    groesse: 20
                    color: Optik.akzent
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: wurzel.laden.kategorieName(gruppe.modelData.name)
                    groesse: Optik.gross + 3
                    font.weight: Font.Bold
                }
            }
            Schrift {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: gruppe.k && gruppe.k.zeile_de ? Sprache.t(gruppe.k.zeile_de, gruppe.k.zeile_en) : ""
                leise: true
            }

            // Was es in dieser Gruppe zu tun gibt
            Aktion {
                visible: gruppe.modelData.name === "VPN"
                width: parent.width
                symbol: "vpn_lock"
                titel: Sprache.t("VPN-Verbindungen", "VPN connections")
                zeile: Sprache.t("Anlegen, .conf- oder .ovpn-Datei übernehmen, an- und ausschalten. Auch im Kontrollzentrum als Kachel.", "Add one, import a .conf or .ovpn file, switch on and off. Also a tile in the control centre.")
                knopf: Sprache.t("Verwalten", "Manage")
                onGedrueckt: wurzel.einstellungen("vpn")
            }
            Aktion {
                visible: gruppe.modelData.name === "Bluetooth"
                width: parent.width
                symbol: "bluetooth"
                titel: Sprache.t("Bluetooth-Geräte", "Bluetooth devices")
                zeile: Sprache.t("Kopfhörer und Lautsprecher koppeln, verbinden, Akku sehen. Auch im Kontrollzentrum.", "Pair and connect headphones and speakers, see the battery. Also in the control centre.")
                knopf: Sprache.t("Öffnen", "Open")
                onGedrueckt: wurzel.einstellungen("bluetooth")
            }
            Aktion {
                visible: gruppe.modelData.name === "Drucker"
                width: parent.width
                symbol: wurzel.laden.drucker === "an" ? "check_circle" : "print"
                gut: wurzel.laden.drucker === "an"
                titel: wurzel.laden.drucker === "an" ? Sprache.t("Der Druckdienst läuft", "The printing service is running") : wurzel.laden.drucker === "aus" ? Sprache.t("Der Druckdienst ist aus", "The printing service is off") : Sprache.t("Noch kein Druckdienst", "No printing service yet")
                zeile: wurzel.laden.drucker === "an" ? Sprache.t("Drucker fügst du mit „Drucker einrichten“ hinzu.", "Add printers with “Set up printers”.") : wurzel.laden.drucker === "aus" ? Sprache.t("Einschalten fragt einmal nach deinem Passwort.", "Switching on asks for your password once.") : Sprache.t("Hol zuerst den Druckdienst (CUPS) – unten bei den Karten.", "Get the printing service (CUPS) first – below in the cards.")
                knopf: wurzel.laden.drucker === "aus" ? Sprache.t("Einschalten", "Switch on") : ""
                onGedrueckt: wurzel.laden.druckerEinschalten()
            }
            Aktion {
                visible: gruppe.modelData.name === "Hintergründe"
                width: parent.width
                symbol: "wallpaper"
                titel: Sprache.t("Orchard-Bildersammlung", "Orchard wallpaper collection")
                zeile: wurzel.laden.bildpakete.length > 0 ? Sprache.t("Geholte Sammlungen erscheinen von selbst im Bilder-Wähler. Fehlt eine, hier einbinden.", "Collections you got appear in the wallpaper picker by themselves. If one is missing, add it here.") : Sprache.t("Die große Sammlung von Orchard laden – oder unten eine fertige wählen.", "Download Orchard's big collection – or pick a ready one below.")
                knopf: wurzel.laden.bildpakete.length > 0 ? Sprache.t("Einbinden", "Add") : Sprache.t("Sammlung laden", "Download")
                onGedrueckt: {
                    if (wurzel.laden.bildpakete.length > 0)
                        wurzel.laden.bilderEinbinden();
                    else
                        Quickshell.execDetached(["setsid", "kitty", "--class", "orchard-laden-terminal", "--title", Sprache.t("Bildersammlung", "Wallpaper collection"), "env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "sh", "-c", "orchard-bilder; printf '\\n%s' \"$1\"; read x", "sh", Sprache.t("Eingabetaste schließt das Fenster … ", "Press Enter to close … ")]);
                }
            }

            Grid {
                columns: wurzel.spalten
                columnSpacing: 12
                rowSpacing: 12
                Repeater {
                    model: gruppe.modelData.apps
                    Kachel {
                        required property var modelData
                        width: wurzel.karte
                        e: modelData
                        laden: wurzel.laden
                    }
                }
            }
        }
    }

    // Bausteine der Oberfläche
    Row {
        visible: (wurzel.laden.katalog.erweiterungen ?? []).length > 0
        spacing: 10
        topPadding: 4
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: "extension"
            groesse: 20
            color: Optik.akzent
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("Bausteine der Oberfläche", "Desktop building blocks")
            groesse: Optik.gross + 3
            font.weight: Font.Bold
        }
    }
    Schrift {
        visible: (wurzel.laden.katalog.erweiterungen ?? []).length > 0
        width: parent.width
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        text: Sprache.t("Teile von Orchard, die du dazu- oder wegnehmen kannst. Was aus ist, braucht keinen Speicher.", "Parts of Orchard you can add or take away. Whatever is off uses no memory.")
        leise: true
    }
    Karte {
        visible: (wurzel.laden.katalog.erweiterungen ?? []).length > 0
        width: parent.width
        height: bausteine.implicitHeight + 16
        radius: Optik.kartenRundung + 2
        ColumnLayout {
            id: bausteine
            x: 16
            y: 8
            width: parent.width - 32
            spacing: 0
            Repeater {
                model: wurzel.laden.katalog.erweiterungen ?? []
                RowLayout {
                    id: z
                    required property var modelData
                    required property int index
                    readonly property bool ein: Einstellungen.wert(modelData.w, modelData.an) === true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: 16
                        color: z.ein ? Optik.akzent : Optik.beruehrt
                        Symbol {
                            anchors.centerIn: parent
                            name: z.modelData.symbol
                            groesse: 18
                            voll: z.ein
                            color: z.ein ? Optik.aufAkzent : Optik.text
                        }
                    }
                    Column {
                        Layout.fillWidth: true
                        Schrift {
                            width: parent.width
                            text: Sprache.t(z.modelData.de, z.modelData.en)
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            width: parent.width
                            text: Sprache.t(z.modelData.hde, z.modelData.hen)
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Schalter {
                        an: z.ein
                        name: Sprache.t(z.modelData.de, z.modelData.en)
                        onUmgeschaltet: neu => Einstellungen.setze(z.modelData.w, neu)
                    }
                }
            }
        }
    }

    // Eine Zeile mit Symbol, Text und Knopf rechts
    component Aktion: Karte {
        id: aktion
        property string symbol: ""
        property string titel: ""
        property string zeile: ""
        property string knopf: ""
        property bool gut: false
        signal gedrueckt
        height: Math.max(64, aktionText.implicitHeight + 24)
        radius: Optik.kartenRundung + 2
        Symbol {
            id: aktionSymbol
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            name: aktion.symbol
            groesse: 26
            color: aktion.gut ? Optik.gut : Optik.akzent
        }
        Column {
            id: aktionText
            anchors {
                left: aktionSymbol.right
                leftMargin: 14
                right: aktionKnopf.visible ? aktionKnopf.left : parent.right
                rightMargin: 14
                verticalCenter: parent.verticalCenter
            }
            spacing: 2
            Schrift {
                width: parent.width
                text: aktion.titel
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                text: aktion.zeile
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                leise: true
                groesse: Optik.klein
            }
        }
        Knopf {
            id: aktionKnopf
            visible: aktion.knopf !== ""
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: aktion.knopf
            onGedrueckt: aktion.gedrueckt()
        }
    }
}

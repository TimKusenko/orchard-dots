import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Wächter einstellen und die Anleitung für einen eigenen Server, der immer an ist.
Item {
    id: wurzel

    readonly property bool waechter: Einstellungen.wert("infrastruktur.waechter", true)
    readonly property int minuten: Einstellungen.wert("infrastruktur.minuten", 5)

    component Zahl: RowLayout {
        id: z
        property string name: ""
        property string text: ""
        property int ersatz: 0
        property int von: 0
        property int bis: 100
        property int schritt: 1
        property string einheit: ""
        readonly property int wert: Einstellungen.wert("infrastruktur." + name, ersatz)
        signal neu(int n)
        spacing: 12
        Schrift {
            Layout.fillWidth: true
            text: z.text
        }
        Regler {
            Layout.preferredWidth: 220
            Layout.preferredHeight: 22
            rad: false
            name: z.text
            wert: (z.wert - z.von) / (z.bis - z.von)
            schritt: z.schritt / (z.bis - z.von)
            onBewegt: v => {
                const n = z.von + Math.round(v * (z.bis - z.von) / z.schritt) * z.schritt;
                if (n !== z.wert) {
                    Einstellungen.setze("infrastruktur." + z.name, n);
                    z.neu(n);
                }
            }
        }
        Schrift {
            Layout.preferredWidth: 62
            horizontalAlignment: Text.AlignRight
            text: z.wert + " " + z.einheit
            leise: true
        }
    }
    Timer {
        // Erst wenn der Regler ruht, nicht bei jedem Schritt.
        id: spaeter
        interval: 800
        onTriggered: Infra.gleicheAb(true, wurzel.waechter, wurzel.minuten)
    }
    Kopf {
        id: kopf
        x: 24
        y: 18
        width: parent.width - 48
        titel: Sprache.t("Dauerbetrieb", "Always on")
        zusatz: Sprache.t("Wann geprüft wird und ab wann du eine Mitteilung bekommst", "When devices are checked and when you get a notification")
    }
    Seite {
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 12
        }
        Karte {
            Layout.fillWidth: true
            implicitHeight: a.implicitHeight + 32
            ColumnLayout {
                id: a
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 14
                RowLayout {
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t("Im Hintergrund prüfen", "Check in the background")
                        font.weight: Font.DemiBold
                    }
                    Schalter {
                        an: wurzel.waechter
                        name: Sprache.t("Im Hintergrund prüfen", "Check in the background")
                        onUmgeschaltet: neu => {
                            Einstellungen.setze("infrastruktur.waechter", neu);
                            Infra.gleicheAb(true, neu, wurzel.minuten);
                        }
                    }
                }
                Zahl {
                    enabled: wurzel.waechter
                    name: "minuten"
                    text: Sprache.t("Abstand", "Interval")
                    ersatz: 5
                    von: 1
                    bis: 60
                    einheit: "min"
                    onNeu: spaeter.restart()
                }
                RowLayout {
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t("Im Akkubetrieb aussetzen", "Pause on battery")
                    }
                    Schalter {
                        an: Einstellungen.wert("infrastruktur.nurNetzteil", true)
                        name: Sprache.t("Im Akkubetrieb aussetzen", "Pause on battery")
                        onUmgeschaltet: neu => Einstellungen.setze("infrastruktur.nurNetzteil", neu)
                    }
                }
            }
        }
        Karte {
            Layout.fillWidth: true
            implicitHeight: b.implicitHeight + 32
            ColumnLayout {
                id: b
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 14
                Schrift {
                    text: Sprache.t("Mitteilung, wenn …", "Notify me when …")
                    font.weight: Font.DemiBold
                }
                Zahl {
                    name: "platteProzent"
                    text: Sprache.t("eine Platte voll ist ab", "a disk is full from")
                    ersatz: 90
                    von: 50
                    bis: 99
                    einheit: "%"
                }
                Zahl {
                    name: "temperatur"
                    text: Sprache.t("es zu heiß wird ab", "it gets too hot from")
                    ersatz: 85
                    von: 40
                    bis: 110
                    schritt: 5
                    einheit: "°C"
                }
                Zahl {
                    name: "tlsTage"
                    text: Sprache.t("ein Zertifikat abläuft in weniger als", "a certificate expires in less than")
                    ersatz: 14
                    von: 1
                    bis: 60
                    einheit: Sprache.t("Tagen", "days")
                }
                Zahl {
                    name: "akkuProzent"
                    text: Sprache.t("der Akku eines Geräts leer wird ab", "a device's battery runs low from")
                    ersatz: 15
                    von: 5
                    bis: 50
                    schritt: 5
                    einheit: "%"
                }
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Außerdem immer, wenn ein Gerät zweimal hintereinander nicht antwortet oder ein Dienst ausfällt. Jede Warnung kommt nur einmal, und einmal die Entwarnung.", "Also whenever a device does not answer twice in a row or a service fails. Every warning comes once, and so does the all-clear.")
                    wrapMode: Text.Wrap
                    leise: true
                    groesse: Optik.klein
                }
            }
        }
        Karte {
            Layout.fillWidth: true
            implicitHeight: c.implicitHeight + 32
            ColumnLayout {
                id: c
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 10
                Schrift {
                    text: Sprache.t("Auf einem Server, der immer an ist", "On a server that is always on")
                    font.weight: Font.DemiBold
                }
                Schrift {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    text: Sprache.t("Ist der Laptop zu, prüft er nicht. Derselbe Wächter läuft auch auf einem Linux-Server mit Python und systemd. Es passiert nichts von selbst; im Terminal:", "While the laptop is closed it does not check anything. The same watcher also runs on a Linux server with Python and systemd. Nothing happens by itself; in a terminal:")
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: anleitung.implicitHeight + 22
                    radius: 10
                    color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0, 0, 0, 0.05)
                    TextEdit {
                        id: anleitung
                        x: 12
                        y: 11
                        width: parent.width - 24
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.WrapAnywhere
                        textFormat: TextEdit.PlainText
                        color: Optik.text
                        selectionColor: Optik.akzent
                        selectedTextColor: Optik.aufAkzent
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: Optik.klein
                        text: "ssh server 'mkdir -p .local/bin .config/orchard .config/systemd/user'\nscp ~/.local/bin/orchard-infra ~/.local/bin/orchard-geheim server:.local/bin/\nscp ~/.config/orchard/geraete.json server:.config/orchard/\nscp ~/.config/systemd/user/orchard-waechter.{service,timer} server:.config/systemd/user/\nssh server\necho '{\"infrastruktur\":{\"an\":true,\"nurNetzteil\":false}}' > ~/.config/orchard/einstellungen.json\nloginctl enable-linger\nsystemctl --user daemon-reload\nsystemctl --user enable --now orchard-waechter.timer"
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Schlüssel wandern nicht mit, weil sie an dieses Gerät gebunden sind. Leg sie dort neu ab: orchard-geheim setze infra-<gerät>. Der Server meldet sich nicht auf dem Laptop; seinen Stand zeigt ~/.local/state/orchard/infrastruktur.json.", "Keys do not move along because they are bound to this device. Store them there again: orchard-geheim setze infra-<device>. The server does not notify the laptop; its state is in ~/.local/state/orchard/infrastruktur.json.")
                }
            }
        }
        Knopf {
            symbol: "power_settings_new"
            text: Sprache.t("Infrastruktur ausschalten", "Turn infrastructure off")
            onGedrueckt: Infra.rueckfrage.frage(Sprache.t("Infrastruktur ausschalten?", "Turn infrastructure off?"), Sprache.t("Der Wächter hört auf, Netzordner werden getrennt und der Fernzugriff endet. Deine Geräte und Einstellungen bleiben gespeichert.", "The watcher stops, network folders are disconnected and remote access ends. Your devices and settings stay stored."), Sprache.t("Ausschalten", "Turn off"), false, () => Infra.schalte(false))
        }
    }
}

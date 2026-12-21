import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Ein Programm im Einzelnen: was es ist, woher es kommt, wie groß es ist. Installieren und Entfernen
// laufen sichtbar im Terminal; dort fragt sudo nach dem Passwort und pacman nach der Zustimmung.
Item {
    id: wurzel

    property var e: null // Eintrag aus Liste oder Themen
    property var d: null // Antwort von „details"
    property string aur: ""
    property bool wartet: false // ein Terminal läuft gerade für dieses Paket
    signal zurueck
    signal tue(string was)

    readonly property bool da: d ? d.da : e ? e.da === true : false

    Knopf {
        id: zurueckKnopf
        x: 20
        y: 16
        flach: true
        symbol: "arrow_back"
        text: Sprache.t("Zurück", "Back")
        onGedrueckt: wurzel.zurueck()
    }
    Flickable {
        anchors {
            top: zurueckKnopf.bottom
            topMargin: 10
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        contentHeight: inhalt.height + 30
        Column {
            id: inhalt
            x: Math.max(24, (parent.width - 760) / 2)
            width: Math.min(760, parent.width - 48)
            spacing: 18
            Row {
                spacing: 18
                width: parent.width
                Image {
                    id: bild
                    width: 72
                    height: 72
                    sourceSize: Qt.size(144, 144)
                    source: wurzel.e ? Quickshell.iconPath(wurzel.e.id ?? wurzel.e.paket, true) || Quickshell.iconPath(wurzel.e.paket, true) : ""
                    visible: status === Image.Ready
                }
                Rectangle {
                    visible: !bild.visible
                    width: 72
                    height: 72
                    radius: 20
                    color: Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0.2)
                    Symbol {
                        anchors.centerIn: parent
                        name: "package_2"
                        groesse: 36
                        color: Optik.akzent
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 90 - knopf.width - 20
                    spacing: 4
                    Schrift {
                        width: parent.width
                        text: wurzel.e ? wurzel.e.name : ""
                        groesse: Optik.gross + 9
                        font.weight: Font.Bold
                    }
                    Schrift {
                        width: parent.width
                        text: !wurzel.d ? Sprache.t("Wird nachgesehen …", "Looking it up …") : wurzel.d.text
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        leise: true
                    }
                }
                Knopf {
                    id: knopf
                    anchors.verticalCenter: parent.verticalCenter
                    aktiv: !wurzel.da
                    enabled: wurzel.d !== null && !wurzel.wartet && (wurzel.da ? !wurzel.d.schutz : wurzel.d.gibt && (wurzel.e.quelle !== "aur" || wurzel.aur !== ""))
                    symbol: wurzel.wartet ? "hourglass" : wurzel.da ? "delete" : "download"
                    text: wurzel.wartet ? Sprache.t("Im Terminal …", "In terminal …") : wurzel.da ? Sprache.t("Entfernen", "Remove") : Sprache.t("Installieren", "Install")
                    onGedrueckt: wurzel.tue(wurzel.da ? "entferne" : "installiere")
                }
            }
            // Hinweise
            Rectangle {
                visible: wurzel.e !== null && wurzel.e.quelle === "aur"
                width: parent.width
                height: aurText.implicitHeight + 28
                radius: Optik.kartenRundung
                color: Qt.rgba(0.9, 0.55, 0.2, 0.16)
                border.width: 1
                border.color: Qt.rgba(0.9, 0.55, 0.2, 0.45)
                Row {
                    x: 14
                    y: 14
                    spacing: 10
                    Symbol {
                        name: "warning"
                        color: "#e08a3c"
                        groesse: 20
                    }
                    Schrift {
                        id: aurText
                        width: inhalt.width - 60
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: wurzel.aur === "" ? Sprache.t("Dieses Programm kommt aus dem AUR. Dafür braucht es yay oder paru – beides ist nicht installiert.", "This program comes from the AUR. That needs yay or paru – neither is installed.") : Sprache.t("Aus dem AUR: Pakete von Freiwilligen, ungeprüft. %1 zeigt im Terminal das Bauskript – erst lesen, dann zustimmen.", "From the AUR: packages by volunteers, unreviewed. %1 shows the build script in the terminal – read it before agreeing.").arg(wurzel.aur)
                    }
                }
            }
            Schrift {
                visible: wurzel.d !== null && wurzel.d.schutz === true && wurzel.da
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: wurzel.d && wurzel.d.ohneListe ? Sprache.t("Die Paketliste von Orchard ist nicht zu finden – solange wird hier nichts entfernt.", "Orchard's package list cannot be found – until then nothing is removed here.") : Sprache.t("Orchard braucht dieses Paket selbst, deshalb lässt es sich hier nicht entfernen.", "Orchard needs this package itself, so it cannot be removed here.")
                leise: true
            }
            Schrift {
                visible: wurzel.d !== null && !wurzel.d.gibt && !wurzel.da && !(wurzel.e.quelle === "aur" && wurzel.aur === "")
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: Sprache.t("Dieses Paket ist in den eingerichteten Quellen nicht zu finden.", "This package cannot be found in the configured sources.")
                leise: true
            }
            // Steckbrief
            Karte {
                width: parent.width
                height: tabelle.height + 24
                visible: wurzel.d !== null
                Column {
                    id: tabelle
                    x: 18
                    y: 12
                    width: parent.width - 36
                    Repeater {
                        model: !wurzel.d ? [] : [
                            [Sprache.t("Paket", "Package"), wurzel.d.paket],
                            [Sprache.t("Quelle", "Source"), wurzel.d.herkunft === "local" ? Sprache.t("Nur lokal installiert", "Installed locally only") : wurzel.d.herkunft],
                            [Sprache.t("Version", "Version"), wurzel.d.version],
                            [Sprache.t("Größe installiert", "Installed size"), wurzel.d.groesse],
                            [Sprache.t("Download", "Download"), wurzel.d.laden ?? ""],
                            [Sprache.t("Webseite", "Website"), wurzel.d.url],
                            [Sprache.t("Status", "Status"), wurzel.da ? Sprache.t("Installiert", "Installed") : Sprache.t("Nicht installiert", "Not installed")]
                        ].filter(z => z[1])
                        Item {
                            required property var modelData
                            required property int index
                            width: tabelle.width
                            height: 40
                            Rectangle {
                                visible: parent.index > 0
                                width: parent.width
                                height: 1
                                color: Optik.linie
                            }
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 170
                                text: parent.modelData[0]
                                leise: true
                            }
                            Schrift {
                                x: 180
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 180
                                text: parent.modelData[1]
                                color: parent.modelData[0] === Sprache.t("Webseite", "Website") ? Optik.akzent : Optik.text
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: /^https?:\/\//.test(parent.text)
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Qt.openUrlExternally(parent.text)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Ein Programm im Einzelnen: Symbol, Name, Kurzbeschreibung, großer Laden-Knopf mit Fortschritt,
// Abzeichen (Quelle, Größe, Version) und ein Steckbrief. Entfernen läuft sichtbar im Terminal;
// dort fragt pacman nach der Zustimmung (nie --noconfirm).
Item {
    id: wurzel

    property var e: null // Eintrag aus Liste oder Karten
    property var d: null // Antwort von „details"
    required property var laden // Laden.qml
    signal zurueck

    readonly property bool da: d ? d.da : e ? e.da === true : false
    readonly property bool aurOhneHelfer: e !== null && e.quelle === "aur" && laden.aur === ""
    readonly property var zeige: e ? Object.assign({}, e, { da: da }) : null

    Knopf {
        id: zurueckKnopf
        x: Rahmen.rand - 8
        y: 4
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
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: inhalt
            x: Math.max(Rahmen.rand, (parent.width - 760) / 2)
            width: Math.min(760, parent.width - 2 * Rahmen.rand)
            spacing: 18

            // Kopf
            Item {
                width: parent.width
                height: 96
                Symbolbild {
                    anchors.verticalCenter: parent.verticalCenter
                    e: wurzel.e
                    mass: 88
                }
                Column {
                    x: 108
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - knopf.width - 16
                    spacing: 4
                    Schrift {
                        width: parent.width
                        text: wurzel.d && wurzel.d.name && wurzel.d.name !== wurzel.d.paket ? wurzel.d.name : wurzel.e ? wurzel.e.name : ""
                        groesse: Optik.gross + 10
                        font.weight: Font.Bold
                    }
                    Schrift {
                        width: parent.width
                        text: !wurzel.e ? "" : wurzel.laden.beschreibung(wurzel.e) || (!wurzel.d ? Sprache.t("Wird nachgesehen …", "Looking it up …") : wurzel.d.text)
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        maximumLineCount: 3
                        leise: true
                    }
                }
                Holknopf {
                    id: knopf
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    gross: true
                    da: wurzel.da
                    prozent: wurzel.e && wurzel.laden.holt === wurzel.e.paket ? wurzel.laden.prozent : -1
                    wartet: wurzel.e !== null && wurzel.laden.wartet === wurzel.e.paket
                    gesperrt: wurzel.laden.beschaeftigt || wurzel.d === null || !wurzel.d.gibt || wurzel.aurOhneHelfer
                    oeffnenGeht: wurzel.da && wurzel.e !== null && wurzel.laden.kannOeffnen(wurzel.e)
                    onLaden: wurzel.laden.hole(wurzel.e)
                    onOeffnen: wurzel.laden.programmOeffnen(wurzel.e)
                }
            }

            // Abzeichen wie im Laden: Quelle, Größe, Version
            Row {
                visible: wurzel.d !== null
                spacing: 8
                Repeater {
                    model: !wurzel.d ? [] : [
                        [wurzel.e.quelle === "aur" ? "group" : wurzel.e.quelle === "flatpak" ? "deployed_code" : "verified", wurzel.d.abzeichen ?? ""],
                        ["hard_drive", wurzel.d.groesse ?? ""],
                        ["tag", wurzel.d.version ?? ""]
                    ].filter(z => z[1] !== "")
                    Rectangle {
                        required property var modelData
                        width: reihe.implicitWidth + 22
                        height: 30
                        radius: 15
                        color: Optik.beruehrt
                        Row {
                            id: reihe
                            anchors.centerIn: parent
                            spacing: 6
                            Symbol {
                                anchors.verticalCenter: parent.verticalCenter
                                name: modelData[0]
                                groesse: 15
                                color: Optik.leise
                            }
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData[1]
                                groesse: Optik.klein + 1
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }

            // Bildschirmfoto aus den AppStream-Daten: erst beim Öffnen der Seite geladen, weich eingeblendet
            Rectangle {
                visible: (wurzel.d?.bild ?? "") !== "" && foto.status !== Image.Error
                width: parent.width
                height: Math.min(360, width * 0.56)
                radius: Optik.kartenRundung + 4
                color: Optik.beruehrt
                clip: true
                Image {
                    id: foto
                    anchors.fill: parent
                    anchors.margins: 1
                    source: /^https:\/\//.test(wurzel.d?.bild ?? "") ? wurzel.d.bild : ""
                    sourceSize.width: 1000
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                Symbol {
                    anchors.centerIn: parent
                    visible: foto.status === Image.Loading
                    name: "image"
                    groesse: 32
                    color: Optik.leise
                }
            }
            // Längere Beschreibung
            Schrift {
                visible: (wurzel.d?.lang ?? "") !== ""
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                lineHeight: 1.25
                text: wurzel.d?.lang ?? ""
            }

            // Hinweise
            Rectangle {
                visible: wurzel.e !== null && wurzel.e.quelle === "aur"
                width: parent.width
                height: aurText.implicitHeight + 28
                radius: Optik.kartenRundung
                color: Qt.alpha(Optik.warnung, 0.1)
                border.width: 1
                border.color: Qt.alpha(Optik.warnung, 0.35)
                Row {
                    x: 14
                    y: 14
                    spacing: 10
                    Symbol {
                        name: "warning"
                        color: Optik.warnung
                        groesse: 20
                    }
                    Schrift {
                        id: aurText
                        width: inhalt.width - 60
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: wurzel.laden.aur === "" ? Sprache.t("Dieses Programm kommt aus dem AUR. Dafür braucht es yay oder paru – beides ist nicht installiert.", "This program comes from the AUR. That needs yay or paru – neither is installed.") : Sprache.t("Aus dem AUR: Pakete von Freiwilligen, ungeprüft. Installiert wird im Terminal; %1 zeigt dort das Bauskript – erst lesen, dann zustimmen.", "From the AUR: packages by volunteers, unreviewed. It installs in the terminal; %1 shows the build script there – read it before agreeing.").arg(wurzel.laden.aur)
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
                visible: wurzel.d !== null && !wurzel.d.gibt && !wurzel.da && !wurzel.aurOhneHelfer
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
                            [Sprache.t("Quelle", "Source"), wurzel.d.herkunft === "local" ? Sprache.t("Nur lokal installiert", "Installed locally only") : (wurzel.d.abzeichen ?? "") + (wurzel.d.herkunft && wurzel.d.herkunft !== wurzel.d.abzeichen ? " · " + wurzel.d.herkunft : "")],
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
                                color: /^https?:\/\//.test(text) ? Optik.akzent : Optik.text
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

            // Entfernen: bewusst unten, leise, und immer mit Rückfrage im Terminal
            Knopf {
                visible: wurzel.da && wurzel.d !== null && !wurzel.d.schutz
                enabled: !wurzel.laden.beschaeftigt
                flach: true
                farbe: "transparent"
                symbol: "delete"
                text: Sprache.t("Entfernen …", "Remove …")
                onGedrueckt: wurzel.laden.entferne(wurzel.e)
            }
        }
    }
}

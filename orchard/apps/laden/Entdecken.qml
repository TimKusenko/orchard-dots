import QtQuick
import qs.dienste
import qs.bausteine
import "katalog.js" as K

// „Entdecken“ mit dem ganzen Katalog: oben was gut zu diesem Laptop passt, dann alle Kategorien und Bereiche,
// darunter Beliebt, Top bewertet, Neu und die Orchard-Auswahl – je zwei Reihen, „Alle zeigen“ öffnet die ganze Liste.
Column {
    id: wurzel

    required property var laden // Laden.qml
    property int spalten: 2
    property real karte: 300
    property string auswahl: "" // Thema der Orchard-Auswahl
    readonly property var f: laden.kat?.fakten ?? ({})
    readonly property var passt: laden.liste("passt")
    spacing: 12

    function gb(mb) {
        return mb >= 1000 ? (Math.round(mb / 1024 * 10) / 10).toLocaleString(Sprache.gebiet, "f", mb >= 10240 ? 0 : 1).replace(/[,.]0$/, "") + " GB" : mb + " MB";
    }
    readonly property string geraet: {
        const teile = [];
        const cpu = String(f.cpu ?? "").replace(/\(R\)|\(TM\)|CPU|Processor|@.*$|\d+th Gen|Gen \d+/g, "").replace(/\s+/g, " ").trim();
        if (cpu !== "")
            teile.push(cpu);
        if (f.ram)
            teile.push(Sprache.t("%1 Arbeitsspeicher", "%1 memory").arg(gb(f.ram)));
        const g = ({
                intel: Sprache.t("Intel-Grafik", "Intel graphics"),
                amd: Sprache.t("AMD-Grafik", "AMD graphics"),
                nvidia: Sprache.t("NVIDIA-Grafik", "NVIDIA graphics")
            })[f.gpu ?? ""];
        if (g)
            teile.push(g);
        return teile.join("  ·  ");
    }

    // --- Für deinen Laptop ---
    Rectangle {
        width: parent.width
        height: 148
        radius: Optik.kartenRundung + 6
        clip: true
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.30 : 0.20)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(Optik.akzent, 0.04)
            }
        }
        border.width: 1
        border.color: Optik.kartenLinie
        Column {
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - symbole.width - 40
            spacing: 6
            Row {
                spacing: 6
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "laptop_chromebook"
                    groesse: 16
                    color: Optik.akzent
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("FÜR DEINEN LAPTOP", "FOR YOUR LAPTOP")
                    groesse: Optik.klein - 1
                    font.weight: Font.Bold
                    font.letterSpacing: 1
                    color: Optik.akzent
                }
            }
            Schrift {
                width: parent.width
                text: Sprache.t("Passt gut zu deinem Laptop", "A good fit for your laptop")
                groesse: Optik.gross + 9
                font.weight: Font.Bold
            }
            Schrift {
                width: parent.width
                text: (wurzel.geraet !== "" ? wurzel.geraet + "  –  " : "") + Sprache.t("leicht, flüssig und unter Wayland zu Hause.", "light, smooth and at home on Wayland.")
                leise: true
            }
            Knopf {
                height: 30
                symbol: "arrow_forward"
                text: Sprache.t("%1 Programme ansehen", "See %1 programs").arg(wurzel.passt.length)
                onGedrueckt: wurzel.laden.waehleSeite("liste:passt")
            }
        }
        Row {
            id: symbole
            anchors.right: parent.right
            anchors.rightMargin: 26
            anchors.verticalCenter: parent.verticalCenter
            spacing: -14
            visible: parent.width > 640
            Repeater {
                model: wurzel.passt.slice(0, 4)
                Rectangle {
                    required property var modelData
                    required property int index
                    width: 78
                    height: 78
                    radius: 22
                    color: Optik.dunkel ? Qt.rgba(0.12, 0.12, 0.14, 0.92) : Qt.rgba(1, 1, 1, 0.94)
                    border.width: 1
                    border.color: Optik.kartenLinie
                    rotation: (index - 1.5) * 5
                    z: 4 - index
                    Symbolbild {
                        anchors.centerIn: parent
                        e: wurzel.laden.eintrag(parent.modelData)
                        mass: 54
                    }
                }
            }
        }
    }
    Abschnitt {
        eintraege: wurzel.passt.slice(0, wurzel.spalten * 2)
        ziel: ""
    }

    // --- Kategorien und Bereiche ---
    Schrift {
        topPadding: 6
        text: Sprache.t("Kategorien", "Categories")
        groesse: Optik.gross + 3
        font.weight: Font.Bold
    }
    Grid {
        id: kacheln
        columns: Math.max(2, Math.floor((wurzel.width + 10) / 200))
        columnSpacing: 10
        rowSpacing: 10
        bottomPadding: 8
        Repeater {
            model: wurzel.laden.kat?.kategorien ?? []
            KategorieKachel {
                required property var modelData
                width: (wurzel.width - (kacheln.columns - 1) * 10) / kacheln.columns
                k: modelData
                name: Sprache.t(modelData.de, modelData.en)
                anzahl: modelData.anzahl
                onGewaehlt: wurzel.laden.waehleSeite("k:" + modelData.id)
            }
        }
        Repeater {
            model: wurzel.laden.bereichSeiten
            KategorieKachel {
                required property var modelData
                width: (wurzel.width - (kacheln.columns - 1) * 10) / kacheln.columns
                k: modelData
                name: Sprache.t(modelData.de, modelData.en)
                anzahl: modelData.anzahl ?? 0
                unter: modelData.unter_de ? Sprache.t(modelData.unter_de, modelData.unter_en) : modelData.einheit_de ? Sprache.t(modelData.einheit_de, modelData.einheit_en).arg(modelData.anzahl) : ""
                onGewaehlt: wurzel.laden.waehleSeite(modelData.id)
            }
        }
    }

    Abschnitt {
        titel: Sprache.t("Beliebt", "Popular")
        unterzeile: Sprache.t("Was die meisten installieren", "What most people install")
        symbol: "local_fire_department"
        ziel: "liste:beliebt"
        eintraege: wurzel.laden.liste("beliebt").slice(0, wurzel.spalten * 2)
    }
    Abschnitt {
        titel: Sprache.t("Top bewertet", "Top rated")
        unterzeile: Sprache.t("Die meisten Sterne bei vielen Stimmen", "Most stars with many votes")
        symbol: "star"
        ziel: "liste:top"
        eintraege: wurzel.laden.liste("top").slice(0, wurzel.spalten * 2)
    }
    Abschnitt {
        titel: Sprache.t("Neu", "New")
        unterzeile: Sprache.t("Gerade auf Flathub erschienen", "Just arrived on Flathub")
        symbol: "new_releases"
        ziel: "liste:neu"
        eintraege: wurzel.laden.liste("neu").slice(0, wurzel.spalten * 2)
    }

    // --- Orchard-Auswahl: die kuratierte Liste, nach Themen ---
    Column {
        visible: wurzel.laden.themen.length > 0
        width: parent.width
        spacing: 10
        bottomPadding: 12
        Row {
            spacing: 8
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: "verified"
                groesse: 20
                color: Optik.akzent
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Schrift {
                    text: Sprache.t("Orchard-Auswahl", "Orchard picks")
                    groesse: Optik.gross + 3
                    font.weight: Font.Bold
                }
                Schrift {
                    text: Sprache.t("Von Hand ausgesucht und geprüft", "Hand-picked and checked")
                    leise: true
                    groesse: Optik.klein
                }
            }
        }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: wurzel.laden.themen
                Rectangle {
                    id: pille
                    required property var modelData
                    required property int index
                    readonly property bool an: (wurzel.auswahl === "" ? index === 0 : wurzel.auswahl === modelData.name)
                    width: pt.implicitWidth + 28
                    height: 32
                    radius: 16
                    color: an ? Optik.akzent : pm.containsMouse ? Optik.beruehrt : Optik.erhoben
                    border.width: an ? 0 : 1
                    border.color: Optik.kartenLinie
                    Schrift {
                        id: pt
                        anchors.centerIn: parent
                        text: wurzel.laden.kategorieName(pille.modelData.name)
                        font.weight: pille.an ? Font.DemiBold : Font.Normal
                        color: pille.an ? Optik.aufAkzent : Optik.text
                    }
                    MouseArea {
                        id: pm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.auswahl = pille.modelData.name
                    }
                }
            }
        }
        Grid {
            columns: wurzel.spalten
            columnSpacing: 12
            rowSpacing: 12
            Repeater {
                model: {
                    const t = wurzel.laden.themen;
                    const th = t.find(x => x.name === wurzel.auswahl) ?? t[0];
                    return th ? th.apps : [];
                }
                Kachel {
                    required property var modelData
                    width: wurzel.karte
                    e: modelData
                    laden: wurzel.laden
                }
            }
        }
    }

    // Ein Abschnitt: Kopf mit „Alle zeigen“, darunter zwei Reihen Karten
    component Abschnitt: Column {
        id: ab
        property string titel: ""
        property string unterzeile: ""
        property string symbol: ""
        property string ziel: ""
        property var eintraege: []
        visible: eintraege.length > 0
        width: wurzel.width
        spacing: 10
        bottomPadding: 12
        Item {
            visible: ab.titel !== ""
            width: parent.width
            height: 40
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: ab.symbol
                    groesse: 20
                    color: Optik.akzent
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        text: ab.titel
                        groesse: Optik.gross + 3
                        font.weight: Font.Bold
                    }
                    Schrift {
                        visible: text !== ""
                        text: ab.unterzeile
                        leise: true
                        groesse: Optik.klein
                    }
                }
            }
            Knopf {
                visible: ab.ziel !== ""
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                flach: true
                height: 28
                text: Sprache.t("Alle zeigen", "See all")
                onGedrueckt: wurzel.laden.waehleSeite(ab.ziel)
            }
        }
        Grid {
            columns: wurzel.spalten
            columnSpacing: 12
            rowSpacing: 12
            Repeater {
                model: ab.eintraege
                Kachel {
                    required property var modelData
                    width: wurzel.karte
                    e: wurzel.laden.eintrag(modelData)
                    laden: wurzel.laden
                }
            }
        }
    }
}

import QtQuick
import qs.dienste
import qs.bausteine

// Linke Leiste der Fotos: Mediathek, Favoriten, Bildschirmfotos, Duplikate, darunter die eigenen Alben und die Ordner.
// Seiten: "mediathek", "favoriten", "bildschirmfotos", "duplikate", "album:<Name>", "ordner:<Name>".
Flickable {
    id: wurzel

    required property var fotos // Fotos.qml (sammlung, bibliothek, anzahl())
    property string seite: "mediathek"
    signal gewaehlt(string seite)
    signal albumMenue(string name, real x, real y)
    signal neuesAlbum

    clip: true
    contentHeight: spalte.height + 20
    boundsBehavior: Flickable.StopAtBounds

    component Kopf: Item {
        id: kopf
        property string text: ""
        property bool plus: false
        signal plusGedrueckt
        width: spalte.width
        height: 36
        Schrift {
            x: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: kopf.text
            stufe: "abschnitt"
        }
        Knopf {
            visible: kopf.plus
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 28
            height: 28
            flach: true
            symbol: "add"
            symbolGroesse: 17
            Accessible.name: Sprache.t("Neues Album", "New album")
            onGedrueckt: kopf.plusGedrueckt()
        }
    }

    Column {
        id: spalte
        x: 10
        width: parent.width - 20
        spacing: 2
        Repeater {
            model: [
                { id: "mediathek", symbol: "photo_library", de: "Mediathek", en: "Library" },
                { id: "favoriten", symbol: "favorite", de: "Favoriten", en: "Favourites" },
                { id: "bildschirmfotos", symbol: "screenshot_monitor", de: "Bildschirmfotos", en: "Screenshots" },
                { id: "duplikate", symbol: "content_copy", de: "Duplikate", en: "Duplicates" }
            ]
            LeistenZeile {
                required property var modelData
                width: spalte.width
                symbol: modelData.symbol
                text: Sprache.t(modelData.de, modelData.en)
                zusatz: modelData.id === "duplikate" ? (wurzel.fotos.duplikatZahl > 0 ? String(wurzel.fotos.duplikatZahl) : "") : String(wurzel.fotos.anzahl(modelData.id))
                an: wurzel.seite === modelData.id
                onGewaehlt: wurzel.gewaehlt(modelData.id)
            }
        }
        Kopf {
            text: Sprache.t("Alben", "Albums")
            plus: true
            onPlusGedrueckt: wurzel.neuesAlbum()
        }
        Repeater {
            model: wurzel.fotos.sammlung.alben
            LeistenZeile {
                required property var modelData
                width: spalte.width
                symbol: "photo_album"
                text: modelData.name
                zusatz: String(wurzel.fotos.anzahl("album:" + modelData.name))
                an: wurzel.seite === "album:" + modelData.name
                onGewaehlt: wurzel.gewaehlt("album:" + modelData.name)
                onRechts: (x, y) => {
                    const p = mapToItem(wurzel, x, y);
                    wurzel.albumMenue(modelData.name, p.x, p.y);
                }
            }
        }
        Schrift {
            visible: wurzel.fotos.sammlung.alben.length === 0
            x: 10
            width: spalte.width - 20
            text: Sprache.t("Noch keine Alben. Bilder auswählen und „Zu Album“ wählen.", "No albums yet. Select pictures and choose “Add to album”.")
            stufe: "klein"
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        // Ordner: die Unterordner des Bilderordners (Einstellungen → Programme → Fotos)
        readonly property bool ordnerAn: Einstellungen.wert("fotos.ordnerLeiste", true) === true && wurzel.fotos.ordnerListe.length > 0
        Kopf {
            visible: spalte.ordnerAn
            text: Sprache.t("Ordner", "Folders")
        }
        Repeater {
            model: spalte.ordnerAn ? wurzel.fotos.ordnerListe : []
            LeistenZeile {
                required property var modelData
                width: spalte.width
                symbol: "folder"
                text: modelData.name
                zusatz: String(modelData.anzahl)
                an: wurzel.seite === "ordner:" + modelData.name
                onGewaehlt: wurzel.gewaehlt("ordner:" + modelData.name)
            }
        }
    }
}

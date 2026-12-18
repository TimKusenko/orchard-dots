// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Desktop-Symbole v1: zeigt den Inhalt von OrchardConfig.desktopIcons.path
// (Standard ~/Desktop) als Raster. Einfachklick markiert, Doppelklick öffnet
// mit xdg-open, Klick auf freie Fläche hebt die Markierung auf.
// FolderListModel beobachtet den Ordner selbst – kein Polling.
pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    readonly property int iconSize: OrchardConfig.desktopIcons.iconSize

    function iconFor(isDir: bool, suffix: string): string {
        if (isDir)
            return Quickshell.iconPath("folder", "inode-directory");

        const s = suffix.toLowerCase();
        let name = "text-x-generic";
        if (["jpg", "jpeg", "png", "webp", "gif", "svg"].includes(s))
            name = "image-x-generic";
        else if (["txt", "md"].includes(s))
            name = "text-x-generic";
        else if (s === "pdf")
            name = "application-pdf";
        else if (["mp3", "flac", "ogg", "wav"].includes(s))
            name = "audio-x-generic";
        else if (["mp4", "mkv", "webm"].includes(s))
            name = "video-x-generic";
        else if (["zip", "tar", "gz", "7z"].includes(s))
            name = "package-x-generic";

        return Quickshell.iconPath(name, "text-x-generic");
    }

    // Klick auf freie Fläche: Markierung aufheben. Liegt unter dem Raster,
    // die Symbole selbst fangen ihre Klicks vorher ab.
    MouseArea {
        anchors.fill: parent
        onClicked: view.currentIndex = -1
    }

    FontMetrics {
        id: labelMetrics

        font: Tokens.font.body.small
    }

    GridView {
        id: view

        anchors.fill: parent

        flow: GridView.FlowTopToBottom
        interactive: false
        currentIndex: -1

        cellWidth: Math.round(root.iconSize * 1.6) + Tokens.padding.medium * 2
        cellHeight: root.iconSize + Tokens.padding.small * 2 + Tokens.spacing.small + Math.ceil(labelMetrics.height * 2) + Tokens.padding.small * 2 + Tokens.spacing.small

        model: FolderListModel {
            folder: "file://" + OrchardConfig.desktopIcons.path
            showDirsFirst: true
            showDotAndDotDot: false
            showHidden: OrchardConfig.desktopIcons.showHidden
            sortField: FolderListModel.Name
            sortCaseSensitive: false
        }

        // Ändert sich der Ordnerinhalt, zeigt der Index evtl. auf ein anderes Symbol.
        Connections {
            target: view.model

            function onCountChanged(): void {
                view.currentIndex = -1;
            }
        }

        delegate: Item {
            id: entry

            required property int index
            required property string fileName
            required property string filePath
            required property string fileSuffix
            required property bool fileIsDir

            readonly property bool selected: GridView.isCurrentItem

            width: view.cellWidth
            height: view.cellHeight

            StyledRect {
                id: cell

                anchors.fill: parent
                anchors.margins: Tokens.spacing.small / 2

                radius: Tokens.rounding.medium
                color: entry.selected ? Qt.alpha(Colours.palette.m3primary, 0.3) : "transparent"

                StateLayer {
                    radius: cell.radius
                    onClicked: view.currentIndex = entry.index
                    onDoubleClicked: Quickshell.execDetached(["xdg-open", entry.filePath])
                }

                IconImage {
                    id: icon

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Tokens.padding.small

                    implicitSize: root.iconSize
                    source: root.iconFor(entry.fileIsDir, entry.fileSuffix)
                    asynchronous: true
                }

                // Halbtransparente Platte hinter dem Namen, damit er auf jedem
                // Hintergrundbild lesbar bleibt.
                StyledRect {
                    anchors.horizontalCenter: label.horizontalCenter
                    anchors.top: label.top
                    anchors.topMargin: -Tokens.padding.small / 2

                    width: label.contentWidth + Tokens.padding.small * 2
                    height: label.contentHeight + Tokens.padding.small
                    radius: Tokens.rounding.small
                    color: Qt.alpha(Colours.palette.m3surface, 0.65)
                }

                StyledText {
                    id: label

                    anchors.top: icon.bottom
                    anchors.topMargin: Tokens.spacing.small
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Tokens.padding.small
                    anchors.rightMargin: Tokens.padding.small

                    text: entry.fileName
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
        }
    }
}

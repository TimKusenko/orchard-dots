import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine

PanelWindow {
    id: fenster

    required property var modelData
    readonly property real groesse: Math.max(28, Math.min(80, Einstellungen.wert("dock.groesse", 48)))
    readonly property real faktor: Einstellungen.wert("dock.vergroessern", true) ? Math.max(1, Math.min(2, Einstellungen.wert("dock.faktor", 1.4))) : 1
    readonly property real rand: 8
    readonly property bool versteckt: Einstellungen.wert("dock.automatischAusblenden", false)
    readonly property bool gezeigt: !versteckt || maus.hovered || menue.visible
    readonly property real ueberstand: Math.ceil(groesse * (faktor - 1)) + 4

    screen: modelData
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    implicitHeight: groesse + 2 * rand + ueberstand + 8
    exclusiveZone: versteckt ? 0 : groesse + 2 * rand + 8
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "orchard-dock"
    color: "transparent"
    mask: Region {
        x: boden.x
        y: fenster.gezeigt ? boden.y : fenster.height - 3
        width: boden.width
        height: fenster.height - y
    }

    // Angeheftete zuerst, danach laufende, die nicht angeheftet sind.
    readonly property var eintraege: {
        Programme.alle; // neu rechnen, wenn die Programmliste eingelesen ist oder sich ändert
        const liste = [], gesehen = new Set();
        for (const id of Einstellungen.wert("dock.angeheftet", [])) {
            const e = DesktopEntries.byId(id);
            if (e && !gesehen.has(e.id)) {
                gesehen.add(e.id);
                liste.push({ schluessel: e.id, eintrag: e, angeheftet: true });
            }
        }
        for (const f of Programme.fenster) {
            const e = Programme.eintrag(f.appId);
            const k = e ? e.id : "?" + f.appId;
            if (f.appId === "org.quickshell" || gesehen.has(k))
                continue;
            gesehen.add(k);
            liste.push({ schluessel: k, eintrag: e, angeheftet: false, appId: f.appId });
        }
        return liste;
    }
    function fensterVon(m) {
        return m.eintrag ? Programme.fensterVon(m.eintrag) : Programme.fenster.filter(f => f.appId === m.appId);
    }
    function hefte(m) {
        const l = Einstellungen.wert("dock.angeheftet", []).filter(i => i !== m.eintrag.id);
        if (!m.angeheftet)
            l.push(m.eintrag.id);
        Einstellungen.setze("dock.angeheftet", l);
    }

    HoverHandler {
        id: maus
    }

    Item {
        id: boden
        visible: fenster.eintraege.length > 0
        width: reihe.width + 2 * fenster.rand
        height: fenster.groesse + 2 * fenster.rand
        x: Math.round((fenster.width - width) / 2)
        y: fenster.gezeigt ? fenster.height - height - 6 : fenster.height + 4
        Behavior on y {
            NumberAnimation {
                duration: fenster.gezeigt ? Bewegung.oeffnen : Bewegung.schliessen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: fenster.gezeigt ? Bewegung.federnd : Bewegung.ruhig
            }
        }
        Flaeche {
            anchors.fill: parent
            radius: Math.min(height / 2, Optik.rundung + 4)
            ortX: boden.x
            ortY: fenster.modelData.height - fenster.height + boden.y
            schirmB: fenster.width
            schirmH: fenster.modelData.height
        }
        Row {
            id: reihe
            x: fenster.rand
            anchors.bottom: parent.bottom
            anchors.bottomMargin: fenster.rand
            spacing: 6
            Repeater {
                model: ScriptModel {
                    values: fenster.eintraege
                    objectProp: "schluessel"
                }
                Item {
                    id: teil
                    required property var modelData
                    readonly property var laufend: fenster.fensterVon(modelData)
                    // Glockenkurve um den Mauszeiger, gerechnet mit der Ruhelage, damit nichts zittert.
                    readonly property real naehe: {
                        if (fenster.faktor <= 1 || !maus.hovered || !fenster.gezeigt)
                            return 0;
                        const a = Math.abs(maus.point.position.x - (boden.x + fenster.rand + x + width / 2)) / (fenster.groesse * 2);
                        return a >= 1 ? 0 : Math.pow(Math.cos(a * Math.PI / 2), 2);
                    }
                    width: fenster.groesse
                    height: fenster.groesse
                    z: naehe
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.eintrag?.name ?? modelData.appId
                    Image {
                        id: bild
                        anchors.fill: parent
                        sourceSize: Qt.size(Math.ceil(fenster.groesse * fenster.faktor), Math.ceil(fenster.groesse * fenster.faktor))
                        source: Programme.symbol(teil.modelData.eintrag, teil.modelData.appId)
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        transformOrigin: Item.Bottom
                        scale: (1 + (fenster.faktor - 1) * teil.naehe) * (klick.pressed ? 0.92 : 1)
                        Behavior on scale {
                            NumberAnimation {
                                duration: Bewegung.an ? 90 : 0
                            }
                        }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 1
                        width: teil.laufend.some(f => f.activated) ? 14 : 4
                        height: 4
                        radius: 2
                        color: Optik.text
                        opacity: 0.8
                        visible: teil.laufend.length > 0
                        Behavior on width {
                            NumberAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                    }
                    MouseArea {
                        id: klick
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: e => {
                            if (e.button === Qt.RightButton) {
                                menue.zeige(teil);
                                return;
                            }
                            const l = teil.laufend;
                            if (e.button === Qt.MiddleButton || l.length === 0)
                                Programme.starte(teil.modelData.eintrag);
                            else
                                // Mehrere Fenster: der Reihe nach.
                                l[(l.findIndex(f => f.activated) + 1) % l.length].activate();
                        }
                    }
                }
            }
        }
    }

    PopupWindow {
        id: menue
        property Item teil: null
        function zeige(t) {
            teil = t;
            visible = true;
        }
        anchor.window: fenster
        anchor.rect.x: teil ? boden.x + fenster.rand + teil.x + teil.width / 2 - width / 2 : 0
        anchor.rect.y: boden.y - height - 8
        implicitWidth: 210
        implicitHeight: spalte.implicitHeight + 16
        color: "transparent"
        grabFocus: true
        Rectangle {
            anchors.fill: parent
            radius: Optik.rundung * 0.8
            color: Optik.grund
            border.width: 1
            border.color: Optik.linie
        }
        Column {
            id: spalte
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 2
            Schrift {
                width: parent.width
                height: 26
                leftPadding: 8
                leise: true
                text: menue.teil?.modelData.eintrag?.name ?? menue.teil?.modelData.appId ?? ""
            }
            Repeater {
                model: menue.teil ? menue.teil.laufend : []
                Knopf {
                    required property var modelData
                    width: spalte.width
                    flach: true
                    text: modelData.title.length > 24 ? modelData.title.slice(0, 23) + "…" : modelData.title
                    onGedrueckt: {
                        modelData.activate();
                        menue.visible = false;
                    }
                }
            }
            Knopf {
                visible: !!menue.teil?.modelData.eintrag
                width: spalte.width
                flach: true
                text: Sprache.t("Neues Fenster", "New window")
                onGedrueckt: {
                    Programme.starte(menue.teil.modelData.eintrag);
                    menue.visible = false;
                }
            }
            Knopf {
                visible: !!menue.teil?.modelData.eintrag
                width: spalte.width
                flach: true
                text: menue.teil?.modelData.angeheftet ? Sprache.t("Lösen", "Unpin") : Sprache.t("Anheften", "Pin")
                onGedrueckt: {
                    const m = menue.teil.modelData;
                    menue.visible = false;
                    fenster.hefte(m);
                }
            }
            Knopf {
                visible: (menue.teil?.laufend.length ?? 0) > 0
                width: spalte.width
                flach: true
                text: Sprache.t("Schließen", "Close")
                onGedrueckt: {
                    for (const f of menue.teil.laufend)
                        f.close();
                    menue.visible = false;
                }
            }
        }
    }
}

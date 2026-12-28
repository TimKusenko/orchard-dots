import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import "gesundheit.js" as G

// Ein Training im Detail: Kennzahlen, Strecke als Linienzeichnung (falls GPX oder Strava sie liefern), Höhenprofil.
Blatt {
    id: wurzel

    property var t: null
    readonly property var a: t ? G.art(t.art) : G.art("training")
    breite: 560
    titel: t ? (t.titel || Sprache.t(a[1], a[2])) : ""

    function zeige(id) {
        t = null;
        auf();
        Alltag.hole("alltag", "training", { id: id }, o => wurzel.t = o);
    }
    function km(m) {
        return m >= 1000 ? Alltag.zahl(m / 1000, m < 10000 ? 2 : 1) + " km" : Alltag.zahl(m) + " m";
    }

    Schrift {
        width: parent.width
        text: wurzel.t ? Alltag.tagName(wurzel.t.beginn.slice(0, 10)) + ", " + wurzel.t.beginn.slice(11, 16) + "  ·  " + Sprache.t(wurzel.a[1], wurzel.a[2]) + "  ·  " + wurzel.t.quelleName : Sprache.t("Wird geladen …", "Loading …")
        leise: true
        groesse: Optik.klein + 1
    }
    Grid {
        id: zahlen
        visible: wurzel.t !== null
        width: parent.width
        columns: width > 440 ? 4 : 2
        spacing: 8
        Repeater {
            model: wurzel.t ? [[G.dauer(wurzel.t.dauer / 60), Sprache.t("Dauer", "Time"), "timer"], [wurzel.t.distanz ? wurzel.km(wurzel.t.distanz) : "", Sprache.t("Strecke", "Distance"), "route"], [["laufen", "gehen", "wandern"].includes(wurzel.t.art) ? G.tempo(wurzel.t.dauer, wurzel.t.distanz) : (wurzel.t.distanz && wurzel.t.dauer ? Alltag.zahl(wurzel.t.distanz / wurzel.t.dauer * 3.6, 1) + " km/h" : ""), Sprache.t("Tempo", "Pace"), "speed"], [wurzel.t.puls ? wurzel.t.puls + " /min" : "", Sprache.t("Puls", "Heart rate"), "favorite"], [wurzel.t.energie ? Alltag.zahl(wurzel.t.energie) + " kcal" : "", Sprache.t("Energie", "Energy"), "local_fire_department"], [wurzel.t.hoehe ? wurzel.t.hoehe + " m" : "", Sprache.t("Anstieg", "Climb"), "landscape"]].filter(x => x[0] !== "") : []
            Rectangle {
                required property var modelData
                width: (zahlen.width - zahlen.spacing * (zahlen.columns - 1)) / zahlen.columns
                height: 58
                radius: 12
                color: Optik.erhoben
                Column {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Row {
                        spacing: 5
                        Symbol {
                            name: modelData[2]
                            groesse: 14
                            color: "#13a07f"
                        }
                        Schrift {
                            text: modelData[1]
                            leise: true
                            groesse: Optik.klein - 1
                        }
                    }
                    Schrift {
                        text: modelData[0]
                        font.weight: Font.DemiBold
                        groesse: Optik.gross + 2
                    }
                }
            }
        }
    }
    Strecke {
        visible: wurzel.t !== null && wurzel.t.strecke !== null
        width: parent.width
        strecke: wurzel.t ? wurzel.t.strecke : null
        profil: wurzel.t ? wurzel.t.profil : []
    }
    Schrift {
        visible: wurzel.t !== null && wurzel.t.strecke === null
        width: parent.width
        wrapMode: Text.Wrap
        text: Sprache.t("Zu diesem Training gibt es keine Strecke. Strecken kommen von Strava oder aus GPX-Dateien (Quellen → Datei wählen).", "There is no route for this workout. Routes come from Strava or from GPX files (Sources → choose file).")
        leise: true
        groesse: Optik.klein
    }
    knoepfe: [
        Knopf {
            text: Sprache.t("Fertig", "Done")
            aktiv: true
            onGedrueckt: wurzel.zu()
        }
    ]
}

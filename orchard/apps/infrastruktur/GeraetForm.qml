import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Gerät anlegen oder ändern. Die Felder kommen von orchard-infra, neue Arten brauchen hier nichts.
Blatt {
    id: wurzel

    property var alt: null
    property string art: "ping"
    property var daten: ({})
    property bool speichert: false
    readonly property var felder: Infra.art(art).felder.filter(f => !f.nur || f.nur === (daten.typ || "shelly"))

    // vorlage: Werte für ein neues Gerät, z. B. aus dem Fernzugriff { name, host }.
    function oeffne(g, vorgabe, vorlage) {
        alt = g;
        art = g ? g.art : (vorgabe ?? "ping");
        daten = g ? Object.assign({}, g) : Object.assign({}, vorlage ?? {});
        name.text = g ? g.name : (vorlage?.name ?? "");
        speichert = false;
        auf();
        name.feld.forceActiveFocus();
    }
    function setze(k, w) {
        const d = Object.assign({}, daten);
        d[k] = w;
        daten = d;
    }
    function speichere() {
        if (speichert)
            return;
        speichert = true;
        fehler = "";
        const o = { id: alt?.id ?? "", art: art, name: name.text };
        for (const f of felder)
            o[f.id] = daten[f.id] ?? "";
        Infra.tue(["speichere"], o, (ok, l, m) => {
            speichert = false;
            if (!ok) {
                fehler = m;
                return;
            }
            daten = {};
            zu();
            Infra.lade();
            Infra.pruefe(l[0].id);
        });
    }
    function holeZertifikat() {
        fehler = "";
        Infra.tue(["zertifikat"], { url: daten.url ?? "" }, (ok, l, m) => {
            if (!ok) {
                fehler = m;
                return;
            }
            const z = l[0];
            Infra.rueckfrage.frage(Sprache.t("Stimmt dieser Fingerabdruck?", "Is this fingerprint correct?"), z.fingerabdruck + Sprache.t("\n\nGültig bis ", "\n\nValid until ") + new Date(z.bis * 1000).toLocaleDateString(Sprache.gebiet) + Sprache.t(".\n\nVergleiche ihn mit dem, den das Gerät selbst anzeigt (bei Proxmox: Knoten → System → Zertifikate). Danach gilt genau dieses Zertifikat und kein anderes.", ".\n\nCompare it with the one shown on the device itself (Proxmox: node → System → Certificates). After that exactly this certificate is accepted and no other."), Sprache.t("Stimmt", "It matches"), false, () => setze("fingerabdruck", z.fingerabdruck));
        });
    }
    onGeschlossen: daten = {} // auch ein eingetippter Schlüssel soll nicht liegen bleiben
    titel: alt ? Sprache.t("Gerät bearbeiten", "Edit device") : Sprache.t("Gerät hinzufügen", "Add device")

    Feld {
        id: name
        titel: Sprache.t("Name", "Name")
        hinweis: Sprache.t("z. B. Router", "e.g. Router")
        onAngenommen: wurzel.speichere()
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        visible: !wurzel.alt
        Schrift {
            text: Sprache.t("Art", "Type")
            leise: true
            groesse: Optik.klein
        }
        Auswahl {
            Layout.fillWidth: true
            werte: Infra.arten.map(a => [a.id, Sprache.t(a.de, a.en), a.symbol])
            wert: wurzel.art
            onGewaehlt: w => wurzel.art = w
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t(Infra.art(wurzel.art).kde ?? "", Infra.art(wurzel.art).ken ?? "")
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
        }
    }
    Repeater {
        model: wurzel.visible ? wurzel.felder : []
        ColumnLayout {
            id: zeile
            required property var modelData
            Layout.fillWidth: true
            spacing: 6
            Schrift {
                visible: zeile.modelData.art === "wahl"
                text: Sprache.t(zeile.modelData.de, zeile.modelData.en)
                leise: true
                groesse: Optik.klein
            }
            Auswahl {
                visible: zeile.modelData.art === "wahl"
                Layout.fillWidth: true
                werte: (zeile.modelData.werte ?? []).map(w => [w[0], Sprache.t(w[1], w[2])])
                wert: wurzel.daten[zeile.modelData.id] || werte[0]?.[0]
                onGewaehlt: w => wurzel.setze(zeile.modelData.id, w)
            }
            Feld {
                id: eingabe
                visible: zeile.modelData.art !== "wahl"
                titel: Sprache.t(zeile.modelData.de, zeile.modelData.en) + (zeile.modelData.pflicht ? "" : Sprache.t(" (freiwillig)", " (optional)"))
                erklaerung: Sprache.t(zeile.modelData.hde ?? "", zeile.modelData.hen ?? "")
                geheim: zeile.modelData.art === "geheim"
                hinweis: geheim && wurzel.alt?.geheim_da ? Sprache.t("Gespeichert. Leer lassen, um ihn zu behalten.", "Stored. Leave empty to keep it.") : zeile.modelData.hinweis
                text: wurzel.daten[zeile.modelData.id] ?? ""
                onAngenommen: wurzel.speichere()
                Connections {
                    target: eingabe.feld
                    function onTextEdited() {
                        // Nicht über setze(): Sonst würden die Felder beim Tippen neu gebaut.
                        wurzel.daten[zeile.modelData.id] = eingabe.text;
                    }
                }
            }
            // Schon vergebene Gruppen zum Antippen.
            Flow {
                Layout.fillWidth: true
                visible: zeile.modelData.id === "gruppe" && gruppen.length > 0
                spacing: 6
                readonly property var gruppen: [...new Set(Infra.eingerichtet.map(g => (g.gruppe ?? "").trim()).filter(n => n !== ""))].sort()
                Repeater {
                    model: parent.gruppen
                    Knopf {
                        required property string modelData
                        text: modelData
                        aktiv: (wurzel.daten.gruppe ?? "") === modelData
                        height: 28
                        onGedrueckt: wurzel.setze("gruppe", modelData)
                    }
                }
            }
            Knopf {
                visible: zeile.modelData.art === "abdruck"
                symbol: "verified_user"
                text: Sprache.t("Zertifikat abrufen", "Fetch certificate")
                onGedrueckt: wurzel.holeZertifikat()
            }
        }
    }
    fuss: [
        Item {
            Layout.fillWidth: true
        },
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            text: Sprache.t("Speichern", "Save")
            aktiv: true
            enabled: !wurzel.speichert
            onGedrueckt: wurzel.speichere()
        }
    ]
}

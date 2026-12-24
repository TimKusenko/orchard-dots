import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Netzordner anlegen oder ändern.
Blatt {
    id: wurzel

    property var alt: null
    property string art: "smb"
    property bool speichert: false
    signal fertig

    function oeffne(o) {
        alt = o;
        art = o?.art ?? "smb";
        name.text = o?.name ?? "";
        adresse.text = o?.url ?? o?.host ?? "";
        port.text = o?.port ?? "";
        pfad.text = o?.pfad ?? "";
        benutzer.text = o?.benutzer ?? "";
        passwort.text = "";
        speichert = false;
        auf();
        name.feld.forceActiveFocus();
    }
    function speichere() {
        if (speichert)
            return;
        speichert = true;
        fehler = "";
        const o = { id: alt?.id ?? "", art: art, name: name.text, pfad: pfad.text, benutzer: benutzer.text, geheim: passwort.text, offline: alt?.offline ?? [], auto: alt?.auto ?? true };
        o[art === "webdav" ? "url" : "host"] = adresse.text.trim();
        if (art !== "webdav" && art !== "nfs")
            o.port = port.text;
        if (art === "nfs") {
            o.benutzer = "";
            o.geheim = "";
        }
        Infra.tue(["ordner-speichere"], o, (ok, l, m) => {
            if (!ok) {
                speichert = false;
                fehler = m;
                return;
            }
            // Gleich ausprobieren, damit ein Tippfehler jetzt auffällt und nicht erst später.
            const id = l[0].id, neu = alt === null;
            Infra.tue(["ordner-pruefe", id], null, (gut, z, meldung) => {
                speichert = false;
                fertig();
                if (gut) {
                    zu();
                    Infra.melde(Sprache.t("Verbindung klappt. ", "The connection works. ") + (neu ? Sprache.t("Jetzt kannst du den Netzordner einschalten.", "You can turn the network folder on now.") : ""), true);
                } else {
                    alt = Object.assign({}, o, { id: id, geheim_da: passwort.text !== "" || alt?.geheim_da });
                    fehler = Sprache.t("Gespeichert, aber die Verbindung klappt noch nicht: ", "Saved, but the connection does not work yet: ") + meldung;
                }
            });
        });
    }
    onGeschlossen: passwort.text = ""
    titel: alt ? Sprache.t("Netzordner bearbeiten", "Edit network folder") : Sprache.t("Netzordner hinzufügen", "Add network folder")

    Feld {
        id: name
        titel: Sprache.t("Name des Ordners", "Folder name")
        hinweis: "NAS"
    }
    ColumnLayout {
        spacing: 6
        Schrift {
            text: Sprache.t("Art", "Type")
            leise: true
            groesse: Optik.klein
        }
        Auswahl {
            werte: [["smb", Sprache.t("Windows-Freigabe (SMB)", "Windows share (SMB)")], ["sftp", "SFTP (ssh)"], ["webdav", "WebDAV"], ["nfs", "NFS"]]
            wert: wurzel.art
            onGewaehlt: w => wurzel.art = w
        }
        Schrift {
            Layout.fillWidth: true
            text: wurzel.art === "smb" ? Sprache.t("Das Übliche bei Netzspeichern zu Hause.", "The usual choice for storage at home.") : wurzel.art === "sftp" ? Sprache.t("Für Server mit ssh. Verbinde dich einmal im Terminal, damit das Gerät bekannt ist.", "For servers with ssh. Connect once in a terminal so the device is known.") : wurzel.art === "nfs" ? Sprache.t("Für Linux-Server und Netzspeicher mit NFS-Freigabe. Ohne Passwort: Der Server entscheidet nach der Adresse dieses Rechners. Braucht gvfs-nfs.", "For Linux servers and storage with an NFS export. No password: the server decides by this computer's address. Needs gvfs-nfs.") : Sprache.t("Für Cloud-Speicher wie Nextcloud, nur über https.", "For cloud storage such as Nextcloud, over https only.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
    }
    RowLayout {
        spacing: 12
        Feld {
            id: adresse
            titel: Sprache.t("Adresse", "Address")
            hinweis: wurzel.art === "webdav" ? "https://cloud.example.com/dav" : "nas.example.com"
        }
        Feld {
            id: port
            visible: wurzel.art !== "webdav" && wurzel.art !== "nfs"
            Layout.fillWidth: false
            Layout.preferredWidth: 130
            titel: Sprache.t("Port (freiwillig)", "Port (optional)")
            hinweis: wurzel.art === "sftp" ? "22" : "445"
            symbol: "tag"
        }
    }
    Feld {
        id: pfad
        titel: wurzel.art === "smb" ? Sprache.t("Freigabe und Ordner", "Share and folder") : wurzel.art === "nfs" ? Sprache.t("Pfad der Freigabe", "Path of the export") : Sprache.t("Ordner (freiwillig)", "Folder (optional)")
        hinweis: wurzel.art === "nfs" ? "srv/daten" : Sprache.t("daten/dokumente", "data/documents")
    }
    RowLayout {
        visible: wurzel.art !== "nfs"
        spacing: 12
        Feld {
            id: benutzer
            Layout.preferredWidth: 1
            titel: Sprache.t("Benutzer", "User")
            symbol: "person"
        }
        Feld {
            id: passwort
            Layout.preferredWidth: 1
            titel: Sprache.t("Passwort", "Password")
            geheim: true
            hinweis: wurzel.alt?.geheim_da ? Sprache.t("Gespeichert", "Stored") : ""
            onAngenommen: wurzel.speichere()
        }
    }
    Schrift {
        visible: wurzel.art !== "nfs"
        Layout.fillWidth: true
        text: Sprache.t("Das Passwort wird verschlüsselt auf diesem Gerät abgelegt.", "The password is stored encrypted on this device.")
        leise: true
        groesse: Optik.klein
    }
    fuss: [
        Knopf {
            visible: wurzel.alt !== null
            symbol: "delete"
            text: Sprache.t("Entfernen", "Remove")
            onGedrueckt: Infra.rueckfrage.frage(wurzel.alt.name + Sprache.t(" entfernen?", ": remove?"), Sprache.t("Nur die Einrichtung und das gespeicherte Passwort verschwinden. Auf dem Netzspeicher und in der Offline-Kopie bleibt alles liegen.", "Only the setup and the stored password are removed. Everything on the storage and in the offline copy stays."), Sprache.t("Entfernen", "Remove"), true, () => Infra.tue(["ordner-loesche", wurzel.alt.id], null, (ok, l, m) => {
                    if (!ok) {
                        wurzel.fehler = m;
                        return;
                    }
                    if (l[0].offen > 0)
                        Infra.melde(l[0].offen + Sprache.t(" geänderte Dateien waren noch nicht übertragen. Sie liegen hier: ", " changed files had not been sent yet. They are here: ") + l[0].puffer);
                    wurzel.zu();
                    wurzel.fertig();
                }))
        },
        Item {
            Layout.fillWidth: true
        },
        Knopf {
            text: Sprache.t("Schließen", "Close")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            text: wurzel.speichert ? Sprache.t("Prüft …", "Checking …") : Sprache.t("Speichern", "Save")
            aktiv: true
            enabled: !wurzel.speichert
            onGedrueckt: wurzel.speichere()
        }
    ]
}

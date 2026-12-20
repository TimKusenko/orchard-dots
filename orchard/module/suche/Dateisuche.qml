import QtQuick
import Quickshell
import Quickshell.Io

// Sucht Dateien und Ordner nach Namen: kurz verzögert, mit wenig Vorrang, begrenzt. Versteckte bleiben draußen.
// Ohne Frage: was sich in den letzten zwei Wochen geändert hat.
Scope {
    id: wurzel

    property string frage: ""
    property bool an: false
    property var treffer: [] // [{pfad, name, ordner, groesse, zeit, istOrdner}]
    readonly property bool laeuft: verzug.running || finden.running
    readonly property string heim: Quickshell.env("HOME")
    property var _neu: []

    onFrageChanged: neu()
    onAnChanged: neu()
    function neu() {
        finden.running = false;
        treffer = [];
        if (an)
            verzug.restart();
        else
            verzug.stop();
    }
    Timer {
        id: verzug
        interval: 180
        onTriggered: {
            wurzel._neu = [];
            finden.gefragt = wurzel.frage;
            finden.running = true;
        }
    }
    Timer {
        id: zeigen
        interval: 150
        onTriggered: wurzel._zeige()
    }
    function _zeige() {
        zeigen.stop();
        if (finden.gefragt === frage)
            treffer = _neu.slice();
    }
    Process {
        id: finden
        property string gefragt: ""
        // Der Suchtext ist ein eigenes Argument und kommt nie in eine Shell-Zeile.
        readonly property string muster: "*" + gefragt.trim().replace(/[\\*?\[\]]/g, "\\$&").replace(/\s+/g, "*") + "*"
        command: ["nice", "-n", "15", "timeout", "4", "find", wurzel.heim, "-mindepth", "1", "-maxdepth", gefragt === "" ? "3" : "7", "(", "-name", ".*", "-o", "-name", "node_modules", "-o", "-name", "__pycache__", ")", "-prune", "-o"].concat(gefragt === "" ? ["-type", "f", "-mtime", "-14"] : ["-iname", muster], ["-printf", "%y\\t%s\\t%T@\\t%p\\n"])
        stdout: SplitParser {
            onRead: z => {
                const t = z.split("\t");
                if (t.length < 4 || finden.gefragt !== wurzel.frage)
                    return;
                const pfad = t.slice(3).join("\t"), i = pfad.lastIndexOf("/");
                wurzel._neu.push({ pfad: pfad, name: pfad.slice(i + 1), ordner: pfad.slice(0, i), groesse: Number(t[1]), zeit: Number(t[2]) * 1000, istOrdner: t[0] === "d" });
                if (wurzel._neu.length >= (finden.gefragt === "" ? 400 : 120))
                    finden.running = false;
                else if (!zeigen.running)
                    zeigen.start();
            }
        }
        onExited: wurzel._zeige()
    }

    function istBild(name) {
        return /\.(jpe?g|png|webp|gif|bmp|svg)$/i.test(name);
    }
    function symbol(d) {
        if (d.istOrdner)
            return Quickshell.iconPath("folder", "inode-directory");
        const e = d.name.toLowerCase().split(".").pop();
        const arten = [["application-pdf", "pdf"], ["x-office-document", "doc docx odt rtf"], ["x-office-spreadsheet", "xls xlsx ods csv"], ["x-office-presentation", "ppt pptx odp"], ["image-x-generic", "jpg jpeg png webp gif bmp svg heic"], ["audio-x-generic", "mp3 flac ogg wav m4a opus"], ["video-x-generic", "mp4 mkv webm avi mov"], ["package-x-generic", "zip tar gz xz zst 7z rar"], ["text-x-script", "sh py js qml lua c cpp rs go html css json"]];
        return Quickshell.iconPath(arten.find(a => a[1].split(" ").indexOf(e) >= 0)?.[0] ?? "text-x-generic", "text-x-generic");
    }
}

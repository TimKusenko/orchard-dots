import QtQuick
import qs.dienste
import qs.bausteine

// Stärke eines Passworts als ruhiger Balken mit Wort. Gerechnet wird hier in der Oberfläche
// (gleiche grobe Formel wie im Helfer), damit nichts Geheimes für eine Anzeige hin und her geht.
Item {
    id: wurzel

    property string passwort: ""
    readonly property int bits: {
        const p = passwort;
        if (p === "")
            return 0;
        let v = 0;
        if (/[a-z]/.test(p))
            v += 26;
        if (/[A-Z]/.test(p))
            v += 26;
        if (/[0-9]/.test(p))
            v += 10;
        if (/[^a-zA-Z0-9]/.test(p))
            v += 33;
        const einzig = new Set(p.split("")).size;
        let b = Math.min(p.length, einzig * 2) * Math.log2(Math.max(v, 2));
        if (/passwor|123456|qwert|hallo|admin|geheim|letmein|sommer|winter/i.test(p))
            b = Math.min(b, 20);
        return Math.round(b);
    }
    readonly property string stufe: bits < 45 ? "schwach" : bits < 70 ? "mittel" : "stark"
    readonly property color farbe: stufe === "schwach" ? Optik.warnung : stufe === "mittel" ? "#e0a030" : Optik.gut

    implicitHeight: 18
    visible: passwort !== ""
    Rectangle {
        id: bahn
        width: parent.width - wort.width - 12
        height: 5
        radius: 2.5
        anchors.verticalCenter: parent.verticalCenter
        color: Optik.beruehrt
        Rectangle {
            width: parent.width * Math.min(1, wurzel.bits / 100)
            height: parent.height
            radius: parent.radius
            color: wurzel.farbe
            Behavior on width {
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
    Schrift {
        id: wort
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        groesse: Optik.klein
        font.weight: Font.Medium
        color: wurzel.farbe
        text: (wurzel.stufe === "schwach" ? Sprache.t("Schwach", "Weak") : wurzel.stufe === "mittel" ? Sprache.t("Mittel", "Fair") : Sprache.t("Stark", "Strong")) + " · " + wurzel.bits + " Bit"
    }
}

import QtQuick
import Quickshell
import Quickshell.Io

// Nur für Tests und Bildschirmfotos auf Rechnern ohne Bluetooth: ORCHARD_BT_ATTRAPPE=<datei.json>
// mit {"geraete": [{address, name, deviceName, icon, paired, connected, battery, batteryAvailable}]}.
// Verhält sich wie ein Adapter von Quickshell.Bluetooth, nur ohne Funk.
Scope {
    id: wurzel

    property string datei
    property var liste: []
    readonly property QtObject adapter: QtObject {
        property bool enabled: true
        property bool discovering: false
        property string name: "orchard"
        readonly property var devices: ({ values: wurzel.liste })
    }

    FileView {
        path: wurzel.datei
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                wurzel.liste = (JSON.parse(text()).geraete ?? []).map(g => geraet.createObject(wurzel, g));
            } catch (e) {
                wurzel.liste = [];
            }
        }
    }
    Component {
        id: geraet
        QtObject {
            property string address: ""
            property string name: ""
            property string deviceName: ""
            property string icon: ""
            property bool paired: false
            property bool connected: false
            property bool pairing: false
            property bool trusted: false
            property int state: 0
            property real battery: 0
            property bool batteryAvailable: false
            function connect() {
                connected = true;
            }
            function disconnect() {
                connected = false;
            }
            function pair() {
                paired = true;
            }
            function forget() {
                paired = false;
                connected = false;
            }
        }
    }
}

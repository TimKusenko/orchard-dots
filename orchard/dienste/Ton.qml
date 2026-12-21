pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: wurzel

    readonly property PwNode ausgang: Pipewire.defaultAudioSink
    readonly property PwNode eingang: Pipewire.defaultAudioSource
    readonly property bool da: (ausgang?.ready ?? false) && ausgang.audio !== null
    readonly property bool mikroDa: (eingang?.ready ?? false) && eingang.audio !== null
    readonly property real laut: da ? ausgang.audio.volume : 0
    readonly property bool stumm: da ? ausgang.audio.muted : false
    readonly property bool mikroStumm: mikroDa ? eingang.audio.muted : false
    readonly property var ausgaenge: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && !String(n.name).startsWith("orchard_klang"))
    readonly property var eingaenge: Pipewire.nodes.values.filter(n => !n.isSink && !n.isStream && n.audio)
    // Programme, die gerade Ton ausgeben. Ihre Lautstärke wird nur verfolgt, solange jemand zuschaut.
    readonly property var programme: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && n.audio)
    property int zuschauer: 0
    readonly property real mikroLaut: mikroDa ? eingang.audio.volume : 0
    readonly property string symbol: !da || stumm || laut <= 0.001 ? "volume_off" : laut < 0.34 ? "volume_mute" : laut < 0.67 ? "volume_down" : "volume_up"

    function setze(v) {
        if (!da)
            return;
        ausgang.audio.muted = false;
        ausgang.audio.volume = Math.max(0, Math.min(1, v));
    }
    function stummUm() {
        if (da)
            ausgang.audio.muted = !ausgang.audio.muted;
    }
    function mikroUm() {
        if (mikroDa)
            eingang.audio.muted = !eingang.audio.muted;
    }
    function setzeMikro(v) {
        if (!mikroDa)
            return;
        eingang.audio.muted = false;
        eingang.audio.volume = Math.max(0, Math.min(1, v));
    }
    function nimm(knoten) {
        Pipewire.preferredDefaultAudioSink = knoten;
    }
    function nimmEingang(knoten) {
        Pipewire.preferredDefaultAudioSource = knoten;
    }
    function name(knoten) {
        return knoten?.description || knoten?.nickname || knoten?.name || "";
    }
    function programmName(knoten) {
        return knoten.properties["application.name"] || knoten.properties["media.name"] || name(knoten);
    }
    function geraeteSymbol(knoten) {
        const n = (knoten.name + " " + name(knoten)).toLowerCase();
        return /hdmi|displayport/.test(n) ? "tv" : /blue|head|kopfh/.test(n) ? "headphones" : /usb/.test(n) ? "usb" : knoten.isSink ? "speaker" : "mic";
    }

    PwObjectTracker {
        objects: [wurzel.ausgang, wurzel.eingang].concat(wurzel.zuschauer > 0 ? wurzel.programme : [])
    }
}

.pragma library

// Ordnerfarben: nur Farbtöne, Sättigung und Helligkeit kommen aus der Akzentfarbe,
// damit jede Farbe in hell und dunkel so ruhig wirkt wie der Akzent selbst.
var toene = { rot: 0.0, orange: 0.07, gelb: 0.13, gruen: 0.37, tuerkis: 0.49, blau: 0.6, lila: 0.75, rosa: 0.91 };
var namen = ["akzent", "rot", "orange", "gelb", "gruen", "tuerkis", "blau", "lila", "rosa", "grau"];

function farbe(name, akzent, dunkel) {
    if (!name || name === "akzent" || (toene[name] === undefined && name !== "grau"))
        return akzent;
    const s = Math.max(0.5, Math.min(0.75, akzent.hslSaturation));
    const l = dunkel ? 0.64 : 0.52;
    return name === "grau" ? Qt.hsla(0, 0, dunkel ? 0.6 : 0.55, 1) : Qt.hsla(toene[name], s, l, 1);
}

function de(name) {
    return { akzent: "Akzent", rot: "Rot", orange: "Orange", gelb: "Gelb", gruen: "Grün", tuerkis: "Türkis", blau: "Blau", lila: "Lila", rosa: "Rosa", grau: "Grau" }[name] || name;
}

function en(name) {
    return { akzent: "Accent", rot: "Red", orange: "Orange", gelb: "Yellow", gruen: "Green", tuerkis: "Teal", blau: "Blue", lila: "Purple", rosa: "Pink", grau: "Grey" }[name] || name;
}

var symbole = ["folder", "star", "favorite", "work", "school", "home", "code", "terminal", "photo_camera", "image", "movie", "music_note", "description",
    "receipt_long", "savings", "sports_esports", "cloud", "download", "backup", "lock", "inventory_2", "travel_explore", "palette", "science"];

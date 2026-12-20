.pragma library

// JSON nur aus ASCII: einzelne Ersatzzeichen (ungültiges UTF-8 in Dateinamen) gingen sonst beim Schreiben verloren.
function json(o) {
    return JSON.stringify(o).replace(/[\u007f-\uffff]/g, c => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));
}

// Zum Anzeigen: Steuerzeichen, Schreibrichtungs-Tricks und Ungültiges sichtbar machen.
function zeige(s) {
    return String(s).replace(/[\ud800-\udbff][\udc00-\udfff]|[\ud800-\udfff]|[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, m => m.length === 2 ? m : m === "\n" ? "↵" : "\ufffd");
}

// Datei-URL; jedes Byte eines ungültigen Namens wird einzeln kodiert.
function url(p) {
    const teile = p.match(/[\ud800-\udbff][\udc00-\udfff]|[\ud800-\udfff]|[^\ud800-\udfff]+/g) || [];
    return "file://" + teile.map(t => t.length === 1 && t >= "\ud800" && t <= "\udfff" ? "%" + (t.charCodeAt(0) & 0xff).toString(16) : t.split("/").map(encodeURIComponent).join("/")).join("");
}

function name(p) {
    return p === "/" ? "/" : p.slice(p.lastIndexOf("/") + 1);
}

function eltern(p) {
    return p.slice(0, Math.max(1, p.lastIndexOf("/")));
}

function in_(innen, aussen) {
    return innen === aussen || innen.startsWith(aussen === "/" ? "/" : aussen + "/");
}

function kind(ordner, n) {
    return ordner === "/" ? "/" + n : ordner + "/" + n;
}

// Wo die Endung beginnt; „Sicherung.tar.gz" hat zwei, „.profil" keine.
function stamm(n) {
    const t = /^(.+?)(\.tar)?\.[^.\/]{1,12}$/.exec(n);
    return t ? t[1].length : n.length;
}

function groesse(b, gebiet) {
    const e = ["B", "KB", "MB", "GB", "TB", "PB"];
    let i = 0;
    while (b >= 1000 && i < e.length - 1) {
        b /= 1000;
        i++;
    }
    return Number(b).toLocaleString(gebiet, "f", i === 0 || b >= 100 ? 0 : 1) + " " + e[i];
}

const symbole = {
    ordner: "folder", bild: "image", video: "movie", musik: "music_note", text: "description", pdf: "picture_as_pdf",
    archiv: "folder_zip", dokument: "article", programm: "terminal", kaputt: "link_off", besonders: "settings_input_component"
};
function symbol(art) {
    return symbole[art] || "draft";
}

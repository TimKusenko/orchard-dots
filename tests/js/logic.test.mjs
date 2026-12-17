import test from "node:test";
import assert from "node:assert/strict";
import { loadLogic } from "./load.mjs";

const L = loadLogic();
// vm-Kontext hat eigene Prototypen -> normalisieren.
const j = (x) => JSON.parse(JSON.stringify(x));

test("defaults entspricht exakt der Vorgabe", () => {
  assert.deepStrictEqual(j(L.defaults()), {
    performance: "ausgewogen",
    appearance: { mode: "dark", accent: "#0A84FF", radius: 14, font: "Inter", fontSize: 13 },
    modules: { bar: "apple", dock: "apple", launcher: "spotlight", controlCenter: "apple", wallpaperPicker: "carousel" },
    paths: { wallpapers: "~/Pictures/Wallpapers" },
  });
});

test("LEVELS", () => {
  assert.deepStrictEqual(j(L.LEVELS), ["sparsam", "ausgewogen", "voll"]);
});

test("resolve: leer, kaputt, Array, null -> defaults", () => {
  for (const t of ["", "{kaputt", "[]", "null", "42", '"x"']) {
    assert.deepStrictEqual(j(L.resolve(t)), j(L.defaults()), t);
  }
});

test("resolve: Teilüberschreibung", () => {
  const a = L.resolve('{"appearance":{"radius":20}}').appearance;
  assert.equal(a.radius, 20);
  assert.equal(a.accent, "#0A84FF");
});

test("resolve: falscher Typ -> Standardwert", () => {
  assert.equal(L.resolve('{"appearance":{"radius":"groß"}}').appearance.radius, 14);
});

test("resolve: unbekannte Leistungsstufe -> ausgewogen", () => {
  assert.equal(L.resolve('{"performance":"turbo"}').performance, "ausgewogen");
  assert.equal(L.resolve('{"performance":"voll"}').performance, "voll");
});

test("resolve: unbekannte Schlüssel verworfen", () => {
  const r = L.resolve('{"foo":1,"appearance":{"bar":2}}');
  assert.equal("foo" in r, false);
  assert.equal("bar" in r.appearance, false);
});

test("profile", () => {
  assert.deepStrictEqual(j(L.profile("sparsam")), { blur: false, shadows: false, shaderTransitions: false, animScale: 0.6 });
  assert.deepStrictEqual(j(L.profile("ausgewogen")), { blur: true, shadows: false, shaderTransitions: false, animScale: 1.0 });
  assert.deepStrictEqual(j(L.profile("voll")), { blur: true, shadows: true, shaderTransitions: true, animScale: 1.0 });
  assert.deepStrictEqual(j(L.profile("x")), j(L.profile("ausgewogen")));
});

test("palette", () => {
  assert.equal(L.palette("light").bg, "#F2F2F7");
  assert.deepStrictEqual(j(L.palette("dark")), { bg: "#1C1C1E", surface: "#2C2C2E", text: "#FFFFFF", secondary: "#98989D" });
  assert.deepStrictEqual(j(L.palette("light")), { bg: "#F2F2F7", surface: "#FFFFFF", text: "#000000", secondary: "#6C6C70" });
  assert.deepStrictEqual(j(L.palette("?")), j(L.palette("dark")));
});

test("durations", () => {
  assert.deepStrictEqual(j(L.durations(0.6)), { short: 90, normal: 150, long: 240 });
  assert.deepStrictEqual(j(L.durations(1)), { short: 150, normal: 250, long: 400 });
});

test("merge verändert base nicht, Arrays/null zählen nicht als Objekt", () => {
  const base = { a: 1, o: { x: "s" }, arr: [1] };
  const snap = JSON.stringify(base);
  const r = L.merge(base, { a: 2, o: { x: "t", y: 1 }, arr: { k: 1 }, zzz: 1 });
  assert.equal(JSON.stringify(base), snap);
  assert.equal(r.a, 2);
  assert.equal(r.o.x, "t");
  assert.equal("y" in r.o, false);
  assert.deepStrictEqual(j(r.arr), [1]);
  assert.equal(L.merge({ o: { x: 1 } }, { o: null }).o.x, 1);
});

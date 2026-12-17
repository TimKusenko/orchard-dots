// Prüft: config.example.json ist gültiges JSON und gleich defaults(). Exit 0 = gleich.
import { readFileSync } from "node:fs";
import { loadLogic } from "./load.mjs";

const file = process.argv[2];
const example = JSON.parse(readFileSync(file, "utf8"));
const defaults = JSON.parse(JSON.stringify(loadLogic().defaults()));
const same = JSON.stringify(example) === JSON.stringify(defaults);
process.exit(same ? 0 : 1);

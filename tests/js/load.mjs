import { readFileSync } from "node:fs";
import vm from "node:vm";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
const LOGIC = join(here, "..", "..", "home", ".config", "quickshell", "orchard", "config", "logic.js");

// Lädt logic.js (ohne `.pragma library`) in einen leeren vm-Kontext.
export function loadLogic() {
  const src = readFileSync(LOGIC, "utf8")
    .split("\n")
    .filter((l) => l.trim() !== ".pragma library")
    .join("\n");
  const ctx = vm.createContext({});
  vm.runInContext(src, ctx);
  return ctx;
}

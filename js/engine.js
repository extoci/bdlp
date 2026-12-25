// The JavaScript engine that can be built into bdlp. YouTube hides its links behind a script of its
// own, and Blood can't run JavaScript. This runs one script in an empty world, without files,
// network or programs, and prints what the script gives to print().
import { createContext, runInContext } from "node:vm";
import { readFileSync } from "node:fs";

// Without a script, bdlp only wants to know if this machine can run the engine.
if (!process.argv[2]) process.exit(0);

const world = createContext(Object.create(null), { codeGeneration: { strings: true, wasm: false } });
runInContext('delete globalThis.console; var __said = ""; function print(s) { __said += s + "\\n"; }', world);
runInContext(readFileSync(process.argv[2], "utf8"), world, { timeout: 30000 });
process.stdout.write(String(runInContext("__said", world)));

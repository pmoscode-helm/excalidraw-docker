#!/usr/bin/env node
// Patches excalidraw-app/data/firebase.ts so collaboration rooms can be stored
// on a self-hosted storage server instead of Firestore (see
// room-storage.snippet.ts and https://github.com/pmoscode-helm/excalidraw/issues/14).
//
// A diff would not fit all supported Excalidraw versions (the imports of the
// file differ), so this renames the two exported functions and appends
// replacements that pick the backend at runtime. It fails loudly when the
// file no longer looks as expected.
//
// Usage: node room-storage.mjs <path to firebase.ts>

import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const file = process.argv[2];
if (!file) {
  console.error("usage: room-storage.mjs <path to firebase.ts>");
  process.exit(2);
}

const MARKER = "pmoscode/excalidraw: collaboration rooms";

// original export -> new (private) name
const RENAMES = {
  "export const saveToFirebase = async (": "const saveToFirestore = async (",
  "export const loadFromFirebase = async (": "const loadFromFirestore = async (",
};

// names the appended code uses from the original file
const REQUIRED = [
  "const encryptElements = async (",
  "class FirebaseSceneVersionCache",
  "export const isSavedToFirebase = (",
  "decryptData,",
  "restoreElements",
  "reconcileElements",
  "getSyncableElements",
  "OrderedExcalidrawElement",
  "RemoteExcalidrawElement",
  "ExcalidrawElement,",
];

const fail = (message) => {
  console.error(`room-storage patch: ${message} in ${file}`);
  process.exit(1);
};

const count = (text, needle) => text.split(needle).length - 1;

let source = readFileSync(file, "utf8");

if (source.includes(MARKER)) {
  fail("already patched");
}

for (const [from, to] of Object.entries(RENAMES)) {
  const n = count(source, from);
  if (n !== 1) {
    fail(`expected "${from}" once, found it ${n} times`);
  }
  source = source.replace(from, to);
}

for (const needle of REQUIRED) {
  if (!source.includes(needle)) {
    fail(`"${needle}" not found`);
  }
}

const snippet = readFileSync(
  join(dirname(fileURLToPath(import.meta.url)), "room-storage.snippet.ts"),
  "utf8",
);

writeFileSync(file, `${source.trimEnd()}\n${snippet}`);
console.log(`room-storage patch: applied to ${file}`);

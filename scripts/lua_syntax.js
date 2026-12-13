#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");
const luaparse = require("luaparse");

const root = path.resolve(__dirname, "..");
const addons = [
    "WarbandMate",
    "WarbandMate_Fishing",
    "WarbandMate_Inventory",
    "WarbandMate_Cooking",
    "WarbandMate_Archaeology",
    "WarbandMate_Tooltip",
    "WarbandMate_Gold",
];
let failures = 0;

for (const addon of addons) {
    const dir = path.join(root, addon);
    if (!fs.existsSync(dir)) continue;
    for (const file of fs.readdirSync(dir)) {
        if (!file.endsWith(".lua")) continue;
        const full = path.join(dir, file);
        try {
            luaparse.parse(fs.readFileSync(full, "utf8"), { luaVersion: "5.1" });
        } catch (error) {
            failures += 1;
            console.error(`FAIL  ${addon}/${file}: ${error.message}`);
        }
    }
}

if (failures > 0) {
    console.error(`\n${failures} Lua syntax error(s)`);
    process.exit(1);
}
console.log("Lua syntax OK");

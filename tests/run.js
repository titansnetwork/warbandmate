"use strict";

const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require("fengari");

const root = path.resolve(__dirname, "..");
process.chdir(root);

function runHarness(file) {
    const L = lauxlib.luaL_newstate();
    lualib.luaL_openlibs(L);
    const source = fs.readFileSync(path.join(__dirname, file), "utf8");
    if (lauxlib.luaL_loadbuffer(L, to_luastring(source), null, to_luastring(file)) !== lua.LUA_OK) {
        throw new Error(`${file}: ${to_jsstring(lua.lua_tostring(L, -1))}`);
    }
    if (lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
        throw new Error(`${file}: ${to_jsstring(lua.lua_tostring(L, -1))}`);
    }
}

let failed = false;
for (const file of ["full_harness.lua", "fishing_harness.lua", "inventory_harness.lua", "cooking_harness.lua", "archaeology_harness.lua", "tooltip_harness.lua", "gold_harness.lua", "vendor_harness.lua", "teleport_harness.lua", "loot_harness.lua"]) {
    console.log(`--- ${file}`);
    try {
        runHarness(file);
    } catch (error) {
        failed = true;
        console.error(error.message);
    }
}

if (failed) {
    process.exit(1);
}
console.log("\nAll headless tests passed");

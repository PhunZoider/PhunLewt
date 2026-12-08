local json = require("PhunLewt2/json")
local tools = {}

tools.isLocal = not isClient() and not isServer() and not isCoopHost()

function tools.debug(...)

    local args = {...}
    for i, v in ipairs(args) do
        if type(v) == "table" then
            tools.printTable(v)
        else
            print(tostring(v))
        end
    end

end

function tools.printTable(t, indent)
    indent = indent or ""
    for key, value in pairs(t or {}) do
        if type(value) == "table" then
            print(indent .. key .. ":")
            tools.printTable(value, indent .. "  ")
        elseif type(value) ~= "function" then
            print(indent .. key .. ": " .. tostring(value))
        end
    end
end

function tools.getPlayerByUsername(name, caseSensitive)
    local online = tools.onlinePlayers()
    local text = caseSensitive and name or name:lower()
    for i = 0, online:size() - 1 do
        local player = online:get(i);
        if (caseSensitive and player:getUsername() == name) or
            (not caseSensitive and player:getUsername():lower() == text) then
            return player
        end
    end
    return nil
end

function tools.onlinePlayers(all)

    local onlinePlayers;

    if tools.isLocal then
        onlinePlayers = ArrayList.new();
        local p = getPlayer()
        onlinePlayers:add(p);
    elseif all ~= false and isClient() then
        onlinePlayers = ArrayList.new();
        for i = 0, getOnlinePlayers():size() - 1 do
            local player = getOnlinePlayers():get(i);
            if player:isLocalPlayer() then
                onlinePlayers:add(player);
            end
        end
    else
        onlinePlayers = getOnlinePlayers();
    end

    return onlinePlayers;
end

function tools.isAdmin()

    return (getAccessLevel and (getAccessLevel() == "moderator" or getAccessLevel() == "admin")) or false

end

local tid = nil
function tools.getCategory(item)
    if tid == nil then
        if TweakItemData then
            tid = TweakItemData
        else
            tid = false
        end
    end
    if tid then
        local check = TweakItemData[item:getFullName()] or {}
        local test = check["DisplayCategory"] or check["displaycategory"]
        if test then
            return test
        end
    end

    local category = item.getCategory and item:getCategory() or item.getTypeString and item:getTypeString() or nil
    local dcategory = item:getDisplayCategory();

    category = tostring(dcategory or category)

    -- print("Checking category for item: " .. item:getFullName() .. " - DisplayCategory: " .. category)

    if item.fluidContainer then
        local fluid = item.fluidContainer:getFluidContainer():getPrimaryFluid();
        if fluid and item:getFluidContainer():getAmount() > 0 then
            if fluid:isCategory(FluidCategory.Alcoholic) then
                category = "FoodA";
            elseif fluid:isCategory(FluidCategory.Beverage) then
                category = "FoodB";
            elseif fluid:isCategory(FluidCategory.Fuel) then
                category = "Fuel"
            end
        else
            category = "Container";
        end
    elseif item.getCanStoreWater and item:getCanStoreWater() then
        if item:getTypeString() ~= "Drainable" then
            category = "Container";
        else
            category = "FoodB";
        end

    elseif item:getDisplayCategory() == "Water" then
        category = "FoodB";

    elseif item.getTypeString and item:getTypeString() == "Food" then
        if item:getDaysTotallyRotten() > 0 and item:getDaysTotallyRotten() < 1000000000 then
            category = "FoodP";
        else
            category = "FoodN";
        end

    elseif item.getTypeString and item:getTypeString() == "Literature" then
        if string.len(item:getSkillTrained()) > 0 then
            category = "LitS";
        elseif item.getTeachedRecipes and item:getTeachedRecipes() and not item:getTeachedRecipes():isEmpty() then
            category = "LitR";
        elseif item.getStressChange and item:getStressChange() ~= 0 or item:getBoredomChange() ~= 0 or
            item:getUnhappyChange() ~= 0 then
            category = "LitE";
        else
            category = "LitW";
        end

    elseif item.getTypeString and item:getTypeString() == "Weapon" then
        if item:getDisplayCategory() == "Explosives" or item:getDisplayCategory() == "Devices" then
            category = "WepBomb";
        end

        -- Tsar's True Music Cassette and Vinyls
    elseif string.find(item:getFullName(), "Tsarcraft.Cassette") or string.find(item:getFullName(), "Tsarcraft.Vinyl") then
        category = "MediaA";

        -- Tsar's True Actions Dance Cards
    elseif item.getTypeString and item:getTypeString() == "Normal" and item:getModuleName() == "TAD" then
        category = "Misc";
    end

    return category or "Unknown"
end

function tools.getAllItemCategories()

    if tools.itemCategories == nil then
        tools.getAllItems()
    end

    return tools.itemCategories

end

function tools.getAllItems(refresh)

    if tools.itemsAll ~= nil and not refresh then
        return tools.itemsAll
    end
    tools.itemsAll = {}
    tools.itemCategories = {}
    local catMap = {}

    local itemList = getScriptManager():getAllItems()
    for i = 0, itemList:size() - 1 do
        local item = itemList:get(i)
        if not item:getObsolete() and not item:isHidden() then

            local cat = tools.getCategory(item) or "Unknown" -- tools.getCategory(item)
            if cat ~= "" and catMap[cat] == nil then
                catMap[cat] = true
                table.insert(tools.itemCategories, {
                    label = cat,
                    type = cat
                })
            end
            table.insert(tools.itemsAll, {
                type = item:getFullName(),
                label = item:getDisplayName(),
                texture = item:getNormalTexture(),
                category = cat
            })
        end
    end

    table.sort(tools.itemsAll, function(a, b)
        return a.label:lower() < b.label:lower()
    end)
    table.sort(tools.itemCategories, function(a, b)
        return a.label:lower() < b.label:lower()
    end)

    return tools.itemsAll
end

function tools.isAdmin(player, ignoreLocal)

    if isAdmin() or getDebug() or (Core.isLocal and not ignoreLocal) then
        return true
    end
    return (getAccessLevel and (getAccessLevel() == "moderator" or getAccessLevel() == "admin")) or false

end

function tools.formatWholeNumber(n)
    n = tonumber(n) or 0
    -- Round half-up (works for positives; good enough for UI values)
    local rounded = math.floor(n + 0.5)

    local s = tostring(rounded)
    local sign = ""

    if s:sub(1, 1) == "-" then
        sign = "-"
        s = s:sub(2)
    end

    -- Insert commas
    local rev = s:reverse()
    rev = rev:gsub("(%d%d%d)", "%1,")
    s = rev:reverse():gsub("^,", "")

    return sign .. s
end

function tools.formatNumber(number, decimals)
    number = number or 0
    -- Round the number to remove the decimal part
    local roundedNumber = math.floor(number + (decimals and 0.005 or 0.5))
    -- Convert to string and format with commas
    local formattedNumber = tostring(roundedNumber):reverse():gsub("(%d%d%d)", "%1,")
    formattedNumber = formattedNumber:reverse():gsub("^,", "")
    return formattedNumber
end

-- ---------------------------------------------------------------------------
-- SHALLOW COPY
-- Returns a shallow copy of a table, optionally excluding specified keys.
-- Nested tables are not copied — they remain as shared references.
--
-- @param original    table
-- @param excludeKeys table|nil  array of keys to omit  e.g. {"points", "inherits"}
-- @return            table
-- ---------------------------------------------------------------------------
function tools.shallowCopy(original, excludeKeys)
    local exclude = {}
    for _, k in ipairs(excludeKeys or {}) do
        exclude[k] = true
    end
    local copy = {}
    for key, value in pairs(original or {}) do
        if not exclude[key] then
            copy[key] = value
        end
    end
    return copy
end

-- ---------------------------------------------------------------------------
-- DEEP COPY
-- Returns a fully independent deep copy of a table, optionally excluding
-- specified keys. Metatables are copied as-is (shallow reference).
-- Safe for nested zone property tables.
--
-- @param original    table
-- @param excludeKeys table|nil  array of keys to omit
-- @return            table
-- ---------------------------------------------------------------------------
function tools.deepCopy(original, excludeKeys)
    local exclude = {}
    for _, k in ipairs(excludeKeys or {}) do
        exclude[k] = true
    end

    local function _copy(obj)
        if type(obj) ~= "table" then
            return obj
        end
        local result = {}
        for k, v in pairs(obj) do
            if not exclude[k] then
                result[_copy(k)] = _copy(v)
            end
        end
        setmetatable(result, getmetatable(obj))
        return result
    end

    return _copy(original)
end

-- ---------------------------------------------------------------------------
-- TABLE SERIALISATION
-- Converts a Lua table to JSON for safe storage and import/export.
--
-- Build 42.20.4 removed loadstring/load/loadfile, so mutable configuration is
-- stored as JSON rather than as executable Lua source.
-- ---------------------------------------------------------------------------
function tools.tableToString(tbl)
    local result, err = json.encode(tbl)
    if not result then
        error(err)
    end
    return result
end

function tools.jsonToTable(src)
    return json.decode(src)
end

-- ---------------------------------------------------------------------------
-- FILE STORAGE
-- 42.23 gives every mod its own folder, Zomboid/mod_storage/<modid>/, reached
-- through getModStorage(). Reads there fall back to the old Zomboid/Lua file
-- when the new one does not exist yet, so a file written by an older build
-- still loads; writes only ever go to the new folder. Older builds have no
-- getModStorage and keep using the Zomboid/Lua globals. Everything that
-- touches a file goes through these helpers so one copy of the mod runs on
-- both.
--
-- getModStorage() picks the mod from the Lua file that calls it, which is
-- this one, so it must be called from here and not passed in from elsewhere.
--
-- Moving files over: that fallback is the only way a mod can read Zomboid/Lua
-- on 42.23, and nothing promises it outlives the move. So on 42.23 a file is
-- copied into mod storage the first time any helper here touches it, and the
-- files a mod names in migrateStorage at startup are copied whether touched
-- or not. The names copied are kept in MIGRATED_LIST so each is copied once.
-- The Zomboid/Lua copy is left where it was, as the way back for anyone
-- returning to an older build.
-- ---------------------------------------------------------------------------
local MOD_ID = "phunlewt2.1"
local MIGRATED_LIST = "storage_migrated.txt"

-- What this session has already checked, and what earlier sessions copied.
local storageSession = {
    seen = {},
    migrated = nil
}

local function modStorage()
    if getModStorage == nil then
        return nil
    end
    return getModStorage()
end

local function storageLines(reader)
    local lines = {}
    local line = reader:readLine()
    while line do
        lines[#lines + 1] = line
        line = reader:readLine()
    end
    reader:close()
    return lines
end

local function migratedNames(storage)
    if storageSession.migrated == nil then
        storageSession.migrated = {}
        local reader = storage:reader(MIGRATED_LIST)
        if reader then
            for _, name in ipairs(storageLines(reader)) do
                if name ~= "" then
                    storageSession.migrated[name] = true
                end
            end
        end
    end
    return storageSession.migrated
end

local function recordMigrated(storage, filename)
    local names = migratedNames(storage)
    names[filename] = true
    local list = {}
    for name in pairs(names) do
        list[#list + 1] = name
    end
    table.sort(list)
    local writer = storage:writer(MIGRATED_LIST)
    if writer then
        writer:write(table.concat(list, "\n") .. "\n")
        writer:close()
    end
end

-- Copy one file into mod storage, once. `keepContents` is false for a file
-- about to be replaced, where copying it first would be wasted work.
local function migrate(storage, filename, keepContents)
    if storageSession.seen[filename] or filename == MIGRATED_LIST then
        return
    end
    storageSession.seen[filename] = true
    if migratedNames(storage)[filename] or not storage:exists(filename) then
        return
    end
    if keepContents then
        -- Read in full before the writer opens: opening it empties the file.
        -- The reader takes the mod storage copy if there is one and the
        -- Zomboid/Lua one if not, so what is written is what the mod would
        -- have read either way.
        local reader = storage:reader(filename)
        if not reader then
            storageSession.seen[filename] = nil
            return
        end
        local text = table.concat(storageLines(reader), "\n")
        local writer = storage:writer(filename)
        if not writer then
            storageSession.seen[filename] = nil
            return
        end
        writer:write(text)
        writer:close()
        print("[" .. MOD_ID .. "] " .. filename .. " is now kept in " .. tools.storagePath(filename) ..
                  "; any copy in Zomboid/Lua is no longer read")
    end
    recordMigrated(storage, filename)
end

function tools.usesModStorage()
    return getModStorage ~= nil
end

-- Copy the named files into mod storage now, rather than on first use. Call it
-- at startup with every file the mod reads. Does nothing before 42.23.
function tools.migrateStorage(filenames)
    local storage = modStorage()
    if not storage then
        return
    end
    for _, filename in ipairs(filenames) do
        migrate(storage, filename, true)
    end
end

-- Forget what this session has checked. Tests use it to stand in for a restart.
function tools.resetStorageSession()
    storageSession.seen = {}
    storageSession.migrated = nil
end

-- Where a file is written, for messages people will act on.
function tools.storagePath(filename)
    if tools.usesModStorage() then
        return "Zomboid/mod_storage/" .. MOD_ID .. "/" .. filename
    end
    return "Zomboid/Lua/" .. filename
end

-- Where a file is looked for, for messages about reading one.
function tools.storageReadPaths(filename)
    if tools.usesModStorage() then
        return tools.storagePath(filename) .. " (or Zomboid/Lua/" .. filename .. ")"
    end
    return tools.storagePath(filename)
end

-- A writer, or nil. Replaces the file's contents unless `append` is true.
function tools.storageWriter(filename, append)
    local storage = modStorage()
    if storage then
        migrate(storage, filename, append == true)
        if append then
            return storage:appender(filename)
        end
        return storage:writer(filename)
    end
    return getFileWriter(filename, true, append == true)
end

-- A reader with readLine/close, or nil when the file does not exist.
function tools.storageReader(filename, createIfNotExists)
    local storage = modStorage()
    if not storage then
        return getFileReader(filename, createIfNotExists == true)
    end
    migrate(storage, filename, true)
    if createIfNotExists and not storage:exists(filename) then
        local w = storage:writer(filename)
        if w then
            w:close()
        end
    end
    return storage:reader(filename)
end

function tools.storageExists(filename)
    local storage = modStorage()
    if storage then
        migrate(storage, filename, true)
        return storage:exists(filename)
    end
    local reader = getFileReader(filename, false)
    if reader then
        reader:close()
        return true
    end
    return false
end

-- ---------------------------------------------------------------------------
-- SAVE TABLE
-- Serialises a table as JSON and writes it to a file in the mod's storage
-- folder.
--
-- @param filename  string  file name inside the storage folder
-- @param data      table   the table to serialise and save
-- ---------------------------------------------------------------------------
function tools.saveTable(filename, data)
    if not data then
        return
    end
    -- Encode before opening: opening the writer empties the file, so a
    -- failed encode must not leave the old contents wiped.
    local result, err = json.encode(data)
    if not result then
        error(err)
    end
    local fileWriterObj = tools.storageWriter(filename)
    if not fileWriterObj then
        error("PhunLewt: could not open " .. tools.storagePath(filename) .. " for writing")
    end
    fileWriterObj:write(result)
    fileWriterObj:close()
end

-- ---------------------------------------------------------------------------
-- LOAD TABLE
-- Reads and decodes a JSON file from the server Lua folder.
-- Returns nil if the file does not exist or cannot be parsed.
--
-- Unlike require, this bypasses Lua's module cache so it always reflects
-- the current state of the file on disk. Use this for mutable config files.
-- Use require for static data files that never change at runtime.
--
-- @param filename          string   path relative to the server Lua folder
-- @param createIfNotExists boolean  if true, creates the file if missing
-- @return                  table|nil
-- ---------------------------------------------------------------------------
function tools.loadTable(filename, createIfNotExists)
    local fileReaderObj = tools.storageReader(filename, createIfNotExists)
    if not fileReaderObj then
        return nil
    end

    local lines = {}
    local line = fileReaderObj:readLine()
    while line do
        lines[#lines + 1] = line
        line = fileReaderObj:readLine()
    end
    fileReaderObj:close()

    -- Guard against empty files
    if #lines == 0 then
        return nil
    end

    local result, err = json.decode(table.concat(lines, "\n"))
    if err then
        print("PhunLewt file_utils: error loading '" .. filename .. "': " .. err)
        return nil
    end

    return result
end

-- ---------------------------------------------------------------------------
-- FILE EXISTS
-- Returns true if a file exists in the mod's storage folder (or, on 42.23+,
-- the old Lua folder it falls back to). Used to detect pre-42.20.4 .txt
-- configuration files that need converting.
-- ---------------------------------------------------------------------------
function tools.fileExists(filename)
    return tools.storageExists(filename)
end

return tools

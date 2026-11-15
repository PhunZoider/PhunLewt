if isClient() then
    return
end
local Core = PhunLewt
local PZ = PhunZones

local getGameTime = getGameTime
local getSandboxOptions = getSandboxOptions

local function removeItem(container, item, ctx)
    container:Remove(item)
    if ctx.isDeadBody then
        sendRemoveItemFromContainer(container, item)
    end
end

-- Is this item worn by, or attached to, the zed/corpse that owns the container?
-- Only relevant for the top level of a zed inventory. Worn/attached lists are checked
-- on the owner when it exposes them; anything with a body location is also treated as
-- worn, as zeds almost never carry loose clothing and the worn list may not be
-- populated yet when OnFillContainer fires.
local function isWornOrAttached(item, ctx, depth)
    if not ctx.protectWorn or depth > 0 then
        return false
    end

    local owner = ctx.owner
    if owner then
        local ok, worn = pcall(function()
            local list = owner:getWornItems()
            return list ~= nil and list:contains(item)
        end)
        if ok and worn then
            return true
        end
        local okA, attached = pcall(function()
            local list = owner:getAttachedItems()
            return list ~= nil and list:contains(item)
        end)
        if okA and attached then
            return true
        end
    end

    if instanceof(item, "Clothing") then
        return true
    end
    local okB, location = pcall(function()
        return item:getBodyLocation()
    end)
    return okB and location ~= nil and tostring(location) ~= ""
end

-- Applies a resolved config to a container's items, recursing into any bag that
-- survives. Build 42 does fire OnFillContainer for the contents of a
-- spawned bag, but hands it ItemPickerJava$ItemPickerContainer -- the distribution
-- definition rather than the container -- so those items are unreachable from the
-- event itself, and can only be found from the container holding the bag. The
-- parent's event fires after its bags are filled, so they are populated by now.
--
-- Order: percentage rolls, then trim random survivors down to the cap (worn/attached
-- items are exempt from both and don't count toward the cap), then descend into
-- whichever bags are left. Each bag gets the same cap applied to its own contents.
local function applyReduction(container, ctx, depth)

    local items = container and container.getItems and container:getItems()
    if not items or items:size() == 0 then
        return 0
    end

    local lookup = ctx.lookup
    local indent = string.rep("   ", depth + 1)
    local removed = 0
    local survivors = {} -- kept items that count toward the cap
    local protected = {} -- kept items exempt from the cap (worn/attached)

    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        if item and item.getFullType then
            local name = item:getFullType()

            if isWornOrAttached(item, ctx, depth) then
                if ctx.doDebug then
                    print(indent .. "* " .. (name or "???") .. " is worn/attached. Keeping.")
                end
                table.insert(protected, item)
            else
                local category = ctx.categoryLookup[name] or ""
                local chance = (lookup.items and lookup.items[name]) or
                                   (lookup.categories and lookup.categories[category]) or nil

                if chance == nil then
                    chance = ctx.defaultReduction
                end

                local kept = true
                if chance ~= nil and chance > 0 then
                    local rand = ZombRand(100)
                    if ctx.doDebug then
                        print(indent .. "* " .. (name or "???") .. " (" .. (category or "???") .. "): " ..
                                  tostring(chance) .. "%, adjusted to " ..
                                  Core.tools.formatWholeNumber(chance * ctx.adjustment) .. "%, rolled: " ..
                                  tostring(rand) .. (rand < (chance * ctx.adjustment) and " = removing" or " = keeping"))
                    end

                    if rand < (chance * ctx.adjustment) then
                        removeItem(container, item, ctx)
                        removed = removed + 1
                        kept = false
                    end
                elseif ctx.doDebug then
                    print(indent .. "* no reduction for " .. (name or "???") .. ". Keeping.")
                end

                if kept then
                    table.insert(survivors, item)
                end
            end
        end
    end

    -- trim random survivors down to the cap. Random rather than first-N, as items
    -- arrive in distribution order and keeping the first N would favour the same ones
    if ctx.maxItems and ctx.maxItems > 0 and #survivors > ctx.maxItems then
        if ctx.doDebug then
            print(indent .. "> " .. tostring(#survivors) .. " items exceed cap of " .. tostring(ctx.maxItems))
        end
        while #survivors > ctx.maxItems do
            local idx = ZombRand(#survivors) + 1
            local item = survivors[idx]
            if ctx.doDebug then
                print(indent .. "* capped " .. tostring(item:getFullType()) .. " = removing")
            end
            removeItem(container, item, ctx)
            removed = removed + 1
            survivors[idx] = survivors[#survivors]
            survivors[#survivors] = nil
        end
    end

    -- a bag that survived still holds loot of its own (including a worn backpack)
    if depth < ctx.maxDepth then
        for _, list in ipairs({survivors, protected}) do
            for _, item in ipairs(list) do
                if item.getItemContainer and instanceof(item, "InventoryContainer") then
                    local inner = item:getItemContainer()
                    if inner then
                        if ctx.doDebug then
                            print(indent .. "> descending into " .. tostring(item:getFullType()))
                        end
                        removed = removed + applyReduction(inner, ctx, depth + 1)
                    end
                end
            end
        end
    end

    return removed
end

function Core.removeItemsFromContainer(container, isZed)

    -- OnFillContainer can fire with an ItemPickerJava$ItemPickerContainer (or another
    -- non-ItemContainer wrapper). That class isn't exposed to Lua, so even indexing it
    -- (container.getSourceGrid) throws -- check the type with instanceof instead.
    if not container or not instanceof(container, "ItemContainer") then
        return
    end

    local categoryLookup = Core.getCategoryLookup()

    local square = container:getSourceGrid()
    local defItem = nil
    local adjustment = 1
    local parent = container:getParent()
    local checks = {}

    if not square and parent and parent.getSquare then
        square = parent:getSquare()
    end

    if square and Core.resolvedData then
        local items = container and container.getItems and container:getItems()
        local removed = 0
        local doDebug = Core.settings.Debug or false

        if items and items:size() > 0 then

            local isDeadBody = parent and (instanceof(parent, "IsoDeadBody") or instanceof(parent, "IsoZombie"))
            local zed = isZed or isDeadBody or container:getType() == "inventorymale" or container:getType() ==
                            "inventoryfemale"

            -- Resolve lewtkey from PhunZones if available
            local lewtkey = nil
            local zoneMax = nil
            if PZ then
                local z = PZ.getLocation(square)
                if z then
                    if zed then
                        if z.zlewtkey and z.zlewtkey ~= "" and z.zlewtkey ~= "none" then
                            lewtkey = z.zlewtkey
                        end
                        zoneMax = tonumber(z.zlewtmax)
                    else
                        if z.lewtkey and z.lewtkey ~= "" and z.lewtkey ~= "none" then
                            lewtkey = z.lewtkey
                        end
                        zoneMax = tonumber(z.lewtmax)
                    end
                end
            end

            -- Zed inventory: prevent duplicate processing on the same corpse
            if zed and parent then
                local md = parent:getModData()
                if md.PhunLewtChecked then
                    return
                end
                md.PhunLewtChecked = true
            end

            -- Resolve config: PhunZones lewtkey > admin default for type > hardcoded "default"
            local configKey = lewtkey
            if not configKey then
                local defaults = Core.defaults or {}
                if zed and defaults.zedConfig then
                    configKey = defaults.zedConfig
                elseif not zed and defaults.containerConfig then
                    configKey = defaults.containerConfig
                end
            end
            local lookup = (configKey and Core.resolvedData[configKey]) or
                               Core.resolvedData[Core.consts.defaultConfigKey] or {
                items = {},
                categories = {}
            }

            local defaultReduction = lookup.default or 0

            -- item cap: zone value (if set) overrides the config. 0 = no cap
            local maxItems = zoneMax
            if maxItems == nil then
                maxItems = tonumber(lookup.max)
            end
            if maxItems ~= nil and maxItems <= 0 then
                maxItems = nil
            end

            -- worn/attached items on zeds are left alone unless the config opts out
            local protectWorn = zed and lookup.protectworn ~= false

            if lookup.onempty ~= nil and lookup.onempty ~= "" then
                defItem = lookup.onempty
            end

            local hours = (lookup.hours and lookup.hours > 0) and lookup.hours or nil

            if hours ~= nil then
                if getGameTime():getWorldAgeHours() < hours then
                    adjustment = getGameTime():getWorldAgeHours() / hours
                end
            end

            if doDebug then
                local adjustmentText = ""
                if adjustment < 1 then
                    adjustmentText =
                        " adjustment: " .. Core.tools.formatWholeNumber(adjustment * 100) .. "% (hours: " ..
                            tostring(hours) .. " of " .. Core.tools.formatWholeNumber(getGameTime():getWorldAgeHours()) ..
                            ") "

                end
                print("PhunLewt " .. tostring(container:getType()) .. " at " .. tostring(square:getX()) .. ", " ..
                          tostring(square:getY()) .. ", " .. tostring(square:getZ()) .. ", config: " ..
                          tostring(configKey) .. adjustmentText .. " default reduction: " .. tostring(defaultReduction) ..
                          ", max items: " .. tostring(maxItems or "none") .. (zed and (", protect worn: " .. tostring(protectWorn)) or ""))

            end

            -- nested bags share the parent config: they have no square of their own
            removed = applyReduction(container, {
                categoryLookup = categoryLookup,
                lookup = lookup,
                defaultReduction = defaultReduction,
                adjustment = adjustment,
                doDebug = doDebug,
                isDeadBody = isDeadBody,
                maxItems = maxItems,
                protectWorn = protectWorn,
                owner = (zed and parent) or nil,
                maxDepth = Core.consts.maxContainerDepth or 3
            }, 0)
        end

        if removed > 0 and container:isEmpty() then
            if defItem then
                container:AddItem(defItem)
                Core.debug("PhunLewt: added default item " .. tostring(defItem) ..
                               " to container after removing all items")
            end
            container:setExplored(true)
            container:setHasBeenLooted(true)
        end
    end
end

function Core:setZoneData(data)

    local fileData = Core:getSavedData()
    fileData[data.name] = data
    Core:saveChanges(fileData)

end

function Core:saveChanges(data)

    Core.data = data
    ModData.add(Core.name, data)
    if Core.settings.Debug then
        Core.debug("PhunLewt: saving data to ModData", data)
    end
    Core.tools.saveTable(Core.consts.luaDataFileName, {
        groups = Core.groups or {},
        data = data,
        defaults = Core.defaults or {}
    })
    Core:buildLookup()
end

--[[
    EqFoalVisuals.lua
    Horses too young to ride (EqFoals.rideAge: 6 months accelerated, 12 realistic) show as foals in the pen. The base game gives every horse
    coat one visual from birth, all on $dataS horse.i3d; this swaps the HORSE type's husbandry
    config for data/foals/horseAnimals.xml (the 8 base adults unchanged, then 8 foals in the same
    coat order) and gives each horse subtype a foal visual from 0 months, its adult one after.

    Off until data/foals/foal.i3d exists, and left alone when a map or another mod has already
    replaced the horse config (anything not from dataS), so their horses are never broken.

    The one exception is the Horse Breeds pack (FS25_HorseBreedsRLRM), whose newborn and foal
    stages are its adult horse reshaped (James, 2026-12-23: use our foal instead). Its config is
    copied with every path made whole, our foals are added after its 32 models, and the copy is
    written to modSettings for the engine to load (applyPack):
      * 33-40: a foal in each base coat, for RLRM's plain-colour horses
      * 41:    a foal with all 8 coats, for the pack's breeds and ours; each breed's
               textureIndexes pick its coats from it, in the same order as its adult model
    The pack's newborn and foal stages become our foal, and its yearling takes over at the
    riding age (6 or 12 months by the Horse maturing setting). Donkeys are left alone.
    Runs once the animal system has loaded, before any husbandry is built, so it works the same
    with or without RLRM.
]]

EqFoalVisuals = {}
EqFoalVisuals.CONFIG = "data/foals/horseAnimals.xml"
EqFoalVisuals.MODEL = "data/foals/foal.i3d"
EqFoalVisuals.ADULTS = 8
-- The Horse Breeds pack's model slots: newborn 13-16 and foal 17-20 (standard, pony, small,
-- heavy) become our foal; yearling 21-24 starts at the riding age; 25-32 are donkeys.
EqFoalVisuals.PACK_MODELS = 32
EqFoalVisuals.PACK_YOUNG = { first = 13, last = 20 }
EqFoalVisuals.PACK_YEARLING = { first = 21, last = 24 }
EqFoalVisuals.PACK_FILE = "horseBreedsFoals.xml"
-- Our foal models' attributes (as in data/foals/horseAnimals.xml).
EqFoalVisuals.FOAL_ANIMAL = { radius = "1.0", handleThreats = "false", threatAwarenessRadius = "5", slowingDistance = "0.3",
    allowMilkingPlace = "false", headOffset = "0.8", canEat = "true", canDrink = "true", canSleep = "true",
    canEatDuringNight = "true", canBeCleaned = "true", interessDistance = "10.0" }
EqFoalVisuals.FOAL_TIMERS = { idleMin = 6666, idleMax = 13332, sleepMin = 120000, sleepMax = 180000, restMin = 5000, restMax = 10000,
    grazeMin = 50000, grazeMax = 100000, chewMin = 3333, chewMax = 6666, eatMin = 60000, eatMax = 90000, wanderMin = 20000, wanderMax = 50000 }
-- Atlas tile of each base coat (GRAY, PINTO, PALOMINO, CHESTNUT, BAY, BLACK, SEAL_BROWN, DUN).
EqFoalVisuals.TILES = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } }
-- Foal shop/list icons by base coat index (the 8 base visuals' order).
EqFoalVisuals.ICONS = { "grey", "pinto", "palomino", "chestnut", "bay", "black", "sealBrown", "dun" }
EqFoalVisuals.applied = false
EqFoalVisuals.installed = false
-- The adult visual of each horse subtype, whose minAge follows the Horse maturing setting (sync).
EqFoalVisuals.adults = {}

local Log = EqLog


--- Call from EqMain.activate, never at source time: RLRM sources after this mod and replaces
--- AnimalSystem.loadMapData without calling the original, which would drop a hook added earlier.
function EqFoalVisuals.install(guarded, modDirectory)
    if EqFoalVisuals.installed then return end
    EqFoalVisuals.installed = true
    if not fileExists(modDirectory .. EqFoalVisuals.MODEL) then
        Log:info("Foal visuals: no foal model yet, horses keep the base look at every age")
        return
    end
    if AnimalSystem == nil or AnimalSystem.loadMapData == nil then
        Log:warning("Foal visuals: AnimalSystem.loadMapData not found")
        return
    end
    AnimalSystem.loadMapData = Utils.appendedFunction(AnimalSystem.loadMapData, function(system)
        guarded("foal visuals", function() EqFoalVisuals.apply(system, modDirectory) end)
    end)
    Log:info("Foal visuals: hooked the animal system's map load")
end


--- Swap in the foal config and add the foal stage to every horse subtype.
function EqFoalVisuals.apply(system, modDirectory)
    if system.eqFoalsApplied then return end
    local horse = system.nameToType ~= nil and system.nameToType.HORSE or nil
    if horse == nil then return end
    local current = tostring(horse.configFilename or "")
    if not string.startsWith(current, "dataS") then
        if EqFoalVisuals.isPackConfig(current, #(horse.animals or {})) then
            EqFoalVisuals.applyPack(system, horse, modDirectory, current)
            return
        end
        Log:info("Foal visuals: horse config is '%s' (a map or mod's own), foals left off", current)
        return
    end

    local previous = horse.animals
    horse.animals = {}
    local config = modDirectory .. EqFoalVisuals.CONFIG
    local ok = system:loadAnimalConfig(horse, modDirectory, config)
    if not ok or #horse.animals < EqFoalVisuals.ADULTS * 2 then
        Log:warning("Foal visuals: could not load '%s' (%d models), foals left off", config, #horse.animals)
        horse.animals = previous
        return
    end
    horse.configFilename = config

    local age = EqFoals.rideAge()
    EqFoalVisuals.adults = {}
    for _, subTypeIndex in ipairs(horse.subTypes) do
        local subType = system.subTypes[subTypeIndex]
        if subType ~= nil and subType.visuals ~= nil then
            -- the reload made new model tables, so every visual points at its new one
            for _, visual in ipairs(subType.visuals) do
                visual.visualAnimal = horse.animals[visual.visualAnimalIndex] or visual.visualAnimal
            end
            local first = subType.visuals[1]
            local index = first ~= nil and first.visualAnimalIndex or nil
            if index ~= nil and index <= EqFoalVisuals.ADULTS and (first.minAge or 0) < age then
                local foal = {}
                for k, v in pairs(first) do foal[k] = v end
                foal.minAge = 0
                foal.visualAnimalIndex = index + EqFoalVisuals.ADULTS
                foal.visualAnimal = horse.animals[foal.visualAnimalIndex]
                -- own store table (RLRM's dealer sets canBeBought per visual), with the foal icon
                if type(first.store) == "table" then
                    foal.store = {}
                    for k, v in pairs(first.store) do foal.store[k] = v end
                    local icon = string.format("%sdata/foals/icons/store_foal_%s.dds", modDirectory, EqFoalVisuals.ICONS[index])
                    if fileExists(icon) then foal.store.imageFilename = icon end
                end
                first.minAge = age
                table.insert(subType.visuals, 1, foal)
                table.insert(EqFoalVisuals.adults, first)
            end
        end
    end
    EqFoalVisuals.applied = true
    system.eqFoalsApplied = true
    Log:info("Foal visuals: horses under %d months show as foals", age)
end


--- Move the foal-to-adult switch to the Horse maturing setting's age. Pens pick it up when
--- RLRM next refreshes their visuals (a horse's age changes monthly).
function EqFoalVisuals.sync()
    local age = EqFoals.rideAge()
    for _, visual in ipairs(EqFoalVisuals.adults) do visual.minAge = age end
end


--- Is this the Horse Breeds pack's horse config, with the layout we were built against? Pure.
--- @param configFilename string
--- @param models number how many models it holds
--- @return boolean
function EqFoalVisuals.isPackConfig(configFilename, models)
    local path = string.gsub(configFilename or "", "\\", "/")
    return string.find(path, "FS25_HorseBreedsRLRM", 1, true) ~= nil and string.sub(path, -#"models/horse/animals.xml") == "models/horse/animals.xml"
        and models == EqFoalVisuals.PACK_MODELS
end


--- A path from the pack's config, made whole: relative ones are relative to the config's folder. Pure.
--- @param value string|nil
--- @param folder string ends in /
--- @return string|nil
function EqFoalVisuals.wholePath(value, folder)
    if value == nil or value == "" then return value end
    if string.sub(value, 1, 1) == "$" or string.sub(value, 1, 1) == "/" or string.find(value, "^%a:[/\\]") ~= nil then return value end
    return folder .. value
end


--- Write the pack's horse config with whole paths and our foals after its models.
--- @param packConfig string
--- @param modDirectory string
--- @param path string where to write it
--- @return boolean ok
function EqFoalVisuals.writePackConfig(packConfig, modDirectory, path)
    local xmlFile = XMLFile.load("eqPackHorses", packConfig)
    if xmlFile == nil then return false end
    local folder = string.match(packConfig, "^(.*[/\\])") or ""
    local count = 0
    for _, key in xmlFile:iterator("animalHusbandry.animals.animal") do
        count = count + 1
        for _, attribute in ipairs({ ".assets#filename", ".assets#filenamePosed", ".assets#animation", ".locomotion#filename" }) do
            local value = xmlFile:getString(key .. attribute)
            if value ~= nil then xmlFile:setString(key .. attribute, EqFoalVisuals.wholePath(value, folder)) end
        end
    end
    for _, key in xmlFile:iterator("animalHusbandry.sound.soundGroup") do
        for _, sample in xmlFile:iterator(key .. ".sample") do
            local value = xmlFile:getString(sample .. "#filename")
            if value ~= nil then xmlFile:setString(sample .. "#filename", EqFoalVisuals.wholePath(value, folder)) end
        end
    end

    -- our foals: one per base coat, then one with every coat
    local foalSets = {}
    for coat = 1, EqFoalVisuals.ADULTS do foalSets[coat] = { coat } end
    foalSets[EqFoalVisuals.ADULTS + 1] = { 1, 2, 3, 4, 5, 6, 7, 8 }
    for i, coats in ipairs(foalSets) do
        local key = string.format("animalHusbandry.animals.animal(%d)", count + i - 1)
        xmlFile:setInt(key .. "#visualAnimalIndex", count + i)
        for name, value in pairs(EqFoalVisuals.FOAL_ANIMAL) do xmlFile:setString(key .. "#" .. name, value) end
        for name, value in pairs(EqFoalVisuals.FOAL_TIMERS) do xmlFile:setInt(key .. ".statesTimers#" .. name, value) end
        xmlFile:setString(key .. ".assets#filename", modDirectory .. EqFoalVisuals.MODEL)
        xmlFile:setString(key .. ".assets#filenamePosed", modDirectory .. "data/foals/foal_posed.i3d")
        xmlFile:setString(key .. ".assets#animation", modDirectory .. EqFoalVisuals.MODEL)
        xmlFile:setString(key .. ".assets#skeletonIndex", "0>0")
        xmlFile:setString(key .. ".assets#meshIndex", "0>1")
        xmlFile:setString(key .. ".assets#proxyIndex", "0>2")
        xmlFile:setString(key .. ".assets#shaderIndex", "0>1")
        for t, coat in ipairs(coats) do
            local texture = string.format("%s.assets.texture(%d)", key, t - 1)
            xmlFile:setBool(texture .. "#multi", true)
            xmlFile:setInt(texture .. "#tileUIndex", EqFoalVisuals.TILES[coat][1])
            xmlFile:setInt(texture .. "#tileVIndex", EqFoalVisuals.TILES[coat][2])
            xmlFile:setInt(texture .. "#numTilesU", 4)
            xmlFile:setInt(texture .. "#numTilesV", 2)
            xmlFile:setBool(texture .. "#mirrorV", false)
        end
        xmlFile:setString(key .. ".locomotion#filename", modDirectory .. "data/foals/locomotion.xml")
        xmlFile:setString(key .. ".audio#eatSoundGroup", "eat")
        xmlFile:setString(key .. ".audio#yellSoundGroup", "yell")
        xmlFile:setInt(key .. ".audio#yellMinInterval", 13000)
        xmlFile:setInt(key .. ".audio#yellMaxInterval", 30000)
        xmlFile:setFloat(key .. ".audio#yellTimerCrowdScale", 0.3)
    end
    local ok = xmlFile:saveTo(path)
    xmlFile:delete()
    return ok ~= false
end


--- A visual's model, with only its textureIndexes' coats (as RLRM links a visual). Pure.
--- @param visual table
--- @param model table
--- @return table model
function EqFoalVisuals.linkModel(visual, model)
    if model == nil or visual.textureIndexes == nil or model.variations == nil then return model end
    local filtered = {}
    for k, v in pairs(model) do filtered[k] = v end
    filtered.variations = {}
    for _, textureIndex in ipairs(visual.textureIndexes) do
        if model.variations[textureIndex] ~= nil then table.insert(filtered.variations, model.variations[textureIndex]) end
    end
    if #filtered.variations == 0 then return model end
    return filtered
end


--- Point every horse subtype's young stages at our foals once the pack's config is extended. Pure
--- apart from its arguments.
--- @param system table the animal system
--- @param horse table its HORSE type, with the extended models
--- @param modDirectory string
--- @param age number the riding age (EqFoals.rideAge)
--- @return number changed subtypes
function EqFoalVisuals.redirectPack(system, horse, modDirectory, age)
    local plainFoal = EqFoalVisuals.PACK_MODELS
    local breedFoal = EqFoalVisuals.PACK_MODELS + EqFoalVisuals.ADULTS + 1
    local young, yearling = EqFoalVisuals.PACK_YOUNG, EqFoalVisuals.PACK_YEARLING
    EqFoalVisuals.adults = {}
    local changed = 0
    for _, subTypeIndex in ipairs(horse.subTypes) do
        local subType = system.subTypes[subTypeIndex]
        if subType ~= nil and subType.visuals ~= nil then
            local first = subType.visuals[1]
            local index = first ~= nil and first.visualAnimalIndex or nil
            if index ~= nil and index <= EqFoalVisuals.ADULTS and #subType.visuals == 1 then
                -- a plain-colour horse: a foal stage in its coat, then the adult
                local foal = {}
                for k, v in pairs(first) do foal[k] = v end
                foal.minAge = 0
                foal.visualAnimalIndex = plainFoal + index
                foal.visualAnimal = horse.animals[foal.visualAnimalIndex]
                if type(first.store) == "table" then
                    foal.store = {}
                    for k, v in pairs(first.store) do foal.store[k] = v end
                    foal.store.imageFilename = string.format("%sdata/foals/icons/store_foal_%s.dds", modDirectory, EqFoalVisuals.ICONS[index])
                end
                first.minAge = age
                table.insert(subType.visuals, 1, foal)
                table.insert(EqFoalVisuals.adults, first)
                changed = changed + 1
            else
                local touched = false
                for _, visual in ipairs(subType.visuals) do
                    local i = visual.visualAnimalIndex
                    if i ~= nil and i >= young.first and i <= young.last then
                        visual.visualAnimalIndex = breedFoal
                        visual.visualAnimal = EqFoalVisuals.linkModel(visual, horse.animals[breedFoal])
                        local coat = visual.textureIndexes ~= nil and visual.textureIndexes[1] or 1
                        if type(visual.store) == "table" then
                            local store = {}
                            for k, v in pairs(visual.store) do store[k] = v end
                            store.imageFilename = string.format("%sdata/foals/icons/store_foal_%s.dds", modDirectory, EqFoalVisuals.ICONS[coat] or "bay")
                            visual.store = store
                        end
                        touched = true
                    elseif i ~= nil and i >= yearling.first and i <= yearling.last then
                        visual.minAge = age
                        table.insert(EqFoalVisuals.adults, visual)
                        touched = true
                    end
                end
                if touched then changed = changed + 1 end
            end
        end
    end
    return changed
end


--- The Horse Breeds pack is on: extend its config with our foals and use them.
function EqFoalVisuals.applyPack(system, horse, modDirectory, packConfig)
    local folder = g_modSettingsDirectory
    if folder == nil then
        Log:warning("Foal visuals: no modSettings folder, Horse Breeds foals left as they are")
        return
    end
    if createFolder ~= nil then createFolder(folder) end
    local path = folder .. EqFoalVisuals.PACK_FILE
    if not EqFoalVisuals.writePackConfig(packConfig, modDirectory, path) then
        Log:warning("Foal visuals: could not write '%s', Horse Breeds foals left as they are", path)
        return
    end

    local previous = horse.animals
    horse.animals = {}
    -- every path in it is whole, so no base folder (Utils.getFilename would prefix one)
    local ok = system:loadAnimalConfig(horse, "", path)
    local expected = EqFoalVisuals.PACK_MODELS + EqFoalVisuals.ADULTS + 1
    if not ok or #horse.animals ~= expected then
        Log:warning("Foal visuals: '%s' gave %d models, not %d; Horse Breeds foals left as they are", path, #horse.animals, expected)
        horse.animals = previous
        return
    end
    horse.configFilename = path

    -- the reload made new model tables: every visual points at its new one (its coats only)
    for _, subTypeIndex in ipairs(horse.subTypes) do
        local subType = system.subTypes[subTypeIndex]
        for _, visual in ipairs(subType ~= nil and subType.visuals or {}) do
            local model = horse.animals[visual.visualAnimalIndex]
            if model ~= nil then visual.visualAnimal = EqFoalVisuals.linkModel(visual, model) end
        end
    end

    local age = EqFoals.rideAge()
    local changed = EqFoalVisuals.redirectPack(system, horse, modDirectory, age)
    EqFoalVisuals.applied = true
    system.eqFoalsApplied = true
    Log:info("Foal visuals: our foals on the Horse Breeds pack, %d horse kinds, foals under %d months", changed, age)
end

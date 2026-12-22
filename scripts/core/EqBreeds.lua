--[[
    EqBreeds.lua
    Horse breeds: which horse kinds count as horses for Realistic Equestrian, each breed's
    talent (the gene means its horses are born around), and its size class.

    Breeds come from breed packs (RLRM's subType.breed, such as THOROUGHBRED from the Horse
    Breeds pack, FS25_HorseBreedsRLRM) and from our own breed pack (EqBreedPack). A horse of a
    breed with no entry here, such as RLRM's plain colour horses, is average in every stat, so
    nothing changes without a breed pack.

    A horse kind with no ridden horse at all (the Horse Breeds pack's donkeys) is not a horse to
    us: no record, no events, no staff, no riding bar.

    Pure apart from isHorse/breedOf/sizeOf, which read the game's animal objects; the maths runs
    headless.
]]

EqBreeds = {}

-- Gene means per breed (EqConstants.GENE_MEAN = 1.0 is today's average horse; a ceiling is
-- CEILING_BASE + CEILING_PER_GENE x gene, so 1.4 = 86 and 0.5 = 50). budget = the talent budget
-- gene's mean. James approved the shape on 2026-12-23; the heavy horses are "absolute tanks".
EqBreeds.MEANS = {
    -- Horse Breeds pack (Con_Gan)
    THOROUGHBRED      = { stamina = 1.2,  speed = 1.4,  agility = 1.05, temperament = 0.75 },
    ARABIAN           = { stamina = 1.4,  speed = 1.15, agility = 1.0,  temperament = 0.85 },
    QUARTER_HORSE     = { stamina = 0.85, speed = 1.3,  agility = 1.15, temperament = 1.15 },
    IRISH_SPORT_HORSE = { stamina = 1.1,  speed = 1.05, agility = 1.35, temperament = 1.05 },
    IRISH_DRAUGHT     = { stamina = 1.1,  speed = 0.9,  agility = 1.15, temperament = 1.25 },
    CONNEMARA         = { stamina = 1.1,  speed = 0.85, agility = 1.25, temperament = 1.15 },
    FRIESIAN          = { stamina = 0.9,  speed = 0.85, agility = 0.95, temperament = 1.3 },
    HAFLINGER         = { stamina = 1.15, speed = 0.75, agility = 0.9,  temperament = 1.25 },
    IRISH_COB         = { stamina = 1.0,  speed = 0.7,  agility = 0.85, temperament = 1.35 },
    CLYDESDALE        = { stamina = 1.4,  speed = 0.55, agility = 0.55, temperament = 1.35 },
    PERCHERON         = { stamina = 1.4,  speed = 0.6,  agility = 0.6,  temperament = 1.3 },
    SHIRE             = { stamina = 1.45, speed = 0.5,  agility = 0.5,  temperament = 1.4 },
    -- Our own breeds (EqBreedPack): elite warmbloods with a raised talent budget, and the
    -- Australian Stock Horse.
    EQ_ZANGERSHEIDE   = { stamina = 1.1,  speed = 1.2,  agility = 1.6,  temperament = 1.15, budget = 1.6 },
    EQ_DUTCH_WB       = { stamina = 1.15, speed = 1.2,  agility = 1.5,  temperament = 1.35, budget = 1.6 },
    EQ_BELGIAN_WB     = { stamina = 1.15, speed = 1.2,  agility = 1.55, temperament = 1.2,  budget = 1.6 },
    EQ_HOLSTEINER     = { stamina = 1.2,  speed = 1.15, agility = 1.5,  temperament = 1.2,  budget = 1.6 },
    EQ_HANOVERIAN     = { stamina = 1.2,  speed = 1.1,  agility = 1.35, temperament = 1.45, budget = 1.6 },
    EQ_OLDENBURGER    = { stamina = 1.15, speed = 1.1,  agility = 1.35, temperament = 1.45, budget = 1.6 },
    EQ_SELLE_FRANCAIS = { stamina = 1.25, speed = 1.25, agility = 1.5,  temperament = 1.1,  budget = 1.6 },
    EQ_WESTPHALIAN    = { stamina = 1.15, speed = 1.1,  agility = 1.4,  temperament = 1.4,  budget = 1.6 },
    EQ_TRAKEHNER      = { stamina = 1.4,  speed = 1.25, agility = 1.35, temperament = 1.25, budget = 1.6 },
    EQ_DANISH_WB      = { stamina = 1.15, speed = 1.1,  agility = 1.35, temperament = 1.5,  budget = 1.6 },
    EQ_SWEDISH_WB     = { stamina = 1.2,  speed = 1.15, agility = 1.4,  temperament = 1.4,  budget = 1.6 },
    EQ_STOCK_HORSE    = { stamina = 1.3,  speed = 1.15, agility = 1.2,  temperament = 1.2,  budget = 1.1 },
}

-- How a size class changes riding, on top of the stats (EqTraining.handling). James 2026-12-23:
-- heavy horses ride heavier, slower and slower turning; shorter horses jump a little lower.
EqBreeds.SIZE_HANDLING = {
    heavy = { speed = 0.88, turn = 0.8, acceleration = 0.85, brake = 0.85 },
    small = { jump = 0.92 },
    pony  = { jump = 0.85 },
}

-- Size class of each of our own subtypes (filled by EqBreedPack); the Horse Breeds pack's come
-- from its HorseBreedsData.subTypes.
EqBreeds.ownSizes = {}

-- true once we know whether any horse kind has a ridden horse (set by anyRideable)
EqBreeds.rideableKnown = nil


--- @param breed string|nil RLRM breed name
--- @return table|nil means stat -> gene mean (+ budget), nil for an average breed
function EqBreeds.means(breed)
    if breed == nil then return nil end
    return EqBreeds.MEANS[breed]
end


--- Gene means between two breeds (a cross): the average of each, average breeds counting 1.0.
--- @param breedA string|nil
--- @param breedB string|nil
--- @return table|nil means nil when both are average
function EqBreeds.blend(breedA, breedB)
    local a, b = EqBreeds.means(breedA), EqBreeds.means(breedB)
    if a == nil and b == nil then return nil end
    local mean = EqConstants.GENE_MEAN
    local result = {}
    for _, key in ipairs(EqConstants.STAT_KEYS) do
        result[key] = 0.5 * ((a and a[key] or mean) + (b and b[key] or mean))
    end
    result.budget = 0.5 * ((a and a.budget or mean) + (b and b.budget or mean))
    return result
end


--- The talent score (EqDealer.talentScore) of a breed's typical horse, born on its means.
--- @param means table|nil
--- @return number score
function EqBreeds.typicalTalent(means)
    local genes = {}
    for _, key in ipairs(EqConstants.STAT_KEYS) do
        genes[key] = means ~= nil and means[key] or EqConstants.GENE_MEAN
    end
    local ceilings = EqStats.computeCeilings(genes, means ~= nil and means.budget or EqConstants.GENE_MEAN)
    local values = {}
    for _, key in ipairs(EqConstants.STAT_KEYS) do table.insert(values, ceilings[key]) end
    table.sort(values, function(x, y) return x > y end)
    return (values[1] + values[2]) / 2
end


--- Where the dealer prices talent for this breed: a breed's price already pays for its usual
--- talent, so a typical warmblood sells near its breed price and only a better one costs more.
--- @param breed string|nil
--- @return number pivot talent score worth the base price (EqConstants.VALUE_PIVOT for average)
function EqBreeds.talentPivot(breed)
    local means = EqBreeds.means(breed)
    if means == nil then return EqConstants.VALUE_PIVOT end
    return EqConstants.VALUE_PIVOT + EqBreeds.typicalTalent(means) - EqBreeds.typicalTalent(nil)
end


--- @param size string|nil "pony", "small", "standard", "heavy"
--- @return table factors key -> multiplier (missing keys are 1)
function EqBreeds.sizeHandling(size)
    return EqBreeds.SIZE_HANDLING[size or ""] or {}
end


local function subTypeOf(animal)
    if type(animal) ~= "table" then return nil end
    if type(animal.getSubType) == "function" then
        local ok, subType = pcall(animal.getSubType, animal)
        if ok and subType ~= nil then return subType end
    end
    if animal.subTypeIndex ~= nil and g_currentMission ~= nil and g_currentMission.animalSystem ~= nil then
        return g_currentMission.animalSystem:getSubTypeByIndex(animal.subTypeIndex)
    end
    return nil
end
EqBreeds.subTypeOf = subTypeOf


--- @param animal table|nil
--- @return string|nil breed RLRM breed name
function EqBreeds.breedOf(animal)
    local subType = subTypeOf(animal)
    return subType ~= nil and subType.breed or nil
end


--- @param animal table|nil
--- @return string size "pony", "small", "standard" or "heavy"
function EqBreeds.sizeOf(animal)
    local subType = subTypeOf(animal)
    local name = subType ~= nil and subType.name or nil
    if name == nil then return "standard" end
    if EqBreeds.ownSizes[name] ~= nil then return EqBreeds.ownSizes[name] end
    local pack = rawget(_G, "HorseBreedsData")
    if type(pack) == "table" and type(pack.subTypes) == "table" and pack.subTypes[name] ~= nil then
        return pack.subTypes[name]
    end
    return "standard"
end


--- Does any horse kind have a ridden horse? Base game and RLRM horses all do; if none does, the
--- game names it differently and every horse kind counts.
local function anyRideable()
    if EqBreeds.rideableKnown ~= nil then return EqBreeds.rideableKnown end
    local system = g_currentMission ~= nil and g_currentMission.animalSystem or nil
    if system == nil or system.subTypes == nil or AnimalType == nil then return false end
    local found = false
    for _, subType in ipairs(system.subTypes) do
        if subType.typeIndex == AnimalType.HORSE and subType.rideableFilename ~= nil then found = true break end
    end
    EqBreeds.rideableKnown = found
    return found
end


--- A horse Realistic Equestrian looks after: a horse kind with a ridden horse. Donkeys from the
--- Horse Breeds pack are horses to the game but can never be ridden, so they are left out.
--- @param animal table|nil RLRM Animal or base game cluster
--- @return boolean
function EqBreeds.isHorse(animal)
    if type(animal) ~= "table" or animal.isHorse == nil or not animal:isHorse() then return false end
    local donkeys = rawget(_G, "HorseBreedsDonkeys")
    if type(donkeys) == "table" and type(donkeys.isDonkey) == "function" then
        local ok, donkey = pcall(donkeys.isDonkey, animal)
        if ok and donkey then return false end
    end
    local subType = subTypeOf(animal)
    if subType ~= nil and subType.rideableFilename == nil and anyRideable() then return false end
    return true
end

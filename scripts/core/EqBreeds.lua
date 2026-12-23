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
-- A maxed-out Shire or Haflinger must not win a championship it isn't built for (James,
-- 2026-12-23), from these numbers alone: low speed and agility, and a small talent budget, so
-- its stamina and calm leave little room for the rest. A pure breed is also more alike than an
-- average horse (PURE_SPREAD), so a Secretariat turns up among plain horses, not among Shires.
EqBreeds.MEANS = {
    -- Horse Breeds pack (Con_Gan)
    THOROUGHBRED      = { stamina = 1.2,  speed = 1.4,  agility = 1.05, temperament = 0.75 },
    ARABIAN           = { stamina = 1.4,  speed = 1.15, agility = 1.0,  temperament = 0.85 },
    QUARTER_HORSE     = { stamina = 0.85, speed = 1.3,  agility = 1.15, temperament = 1.15 },
    IRISH_SPORT_HORSE = { stamina = 1.1,  speed = 1.05, agility = 1.35, temperament = 1.05 },
    IRISH_DRAUGHT     = { stamina = 1.1,  speed = 0.9,  agility = 1.15, temperament = 1.25 },
    CONNEMARA         = { stamina = 1.1,  speed = 0.85, agility = 1.25, temperament = 1.15 },
    FRIESIAN          = { stamina = 0.9,  speed = 0.75, agility = 0.95, temperament = 1.3,  budget = 0.85 },
    HAFLINGER         = { stamina = 1.15, speed = 0.6,  agility = 0.9,  temperament = 1.25, budget = 0.85 },
    IRISH_COB         = { stamina = 1.0,  speed = 0.6,  agility = 0.85, temperament = 1.35, budget = 0.85 },
    CLYDESDALE        = { stamina = 1.4,  speed = 0.45, agility = 0.5,  temperament = 1.35, budget = 0.7 },
    PERCHERON         = { stamina = 1.4,  speed = 0.5,  agility = 0.55, temperament = 1.3,  budget = 0.7 },
    SHIRE             = { stamina = 1.45, speed = 0.4,  agility = 0.45, temperament = 1.4,  budget = 0.7 },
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

-- Spread of a pure breed's genes, as a share of an average horse's (rolls and breeding).
EqBreeds.PURE_SPREAD = 0.7

-- Name premium on the dealer price for the fancier breeds; stats set the rest of the price.
EqBreeds.BRAND = {
    THOROUGHBRED = 1.1, ARABIAN = 1.1,
    EQ_ZANGERSHEIDE = 1.2, EQ_DUTCH_WB = 1.2, EQ_BELGIAN_WB = 1.2, EQ_HOLSTEINER = 1.2, EQ_HANOVERIAN = 1.2,
    EQ_OLDENBURGER = 1.2, EQ_SELLE_FRANCAIS = 1.2, EQ_WESTPHALIAN = 1.2, EQ_TRAKEHNER = 1.2,
    EQ_DANISH_WB = 1.2, EQ_SWEDISH_WB = 1.2,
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

EqBreeds.PACK_MOD = "FS25_HorseBreedsRLRM"


--- A global of the Horse Breeds pack. Each FS25 mod's top-level globals live in its own
--- environment, reached as _G.<modName>; the headless tests put them in _G itself.
--- @param name string such as "HorseBreedsData"
--- @return any
function EqBreeds.packGlobal(name)
    local env = _G[EqBreeds.PACK_MOD]
    if type(env) == "table" and env[name] ~= nil then return env[name] end
    return _G[name]
end


--- @param breed string|nil RLRM breed name
--- @return table|nil means stat -> gene mean (+ budget), nil for an average breed
function EqBreeds.means(breed)
    if breed == nil then return nil end
    local means = EqBreeds.MEANS[breed]
    if means ~= nil and means.spread == nil then means.spread = EqBreeds.PURE_SPREAD end
    return means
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
    -- Two of one breed breed true; a cross varies like any horse.
    result.spread = (a ~= nil and a == b) and EqBreeds.PURE_SPREAD or 1
    return result
end


--- A well-known breed's name is worth a little on top of what its stats fetch (James, 2026-12-23).
--- @param breed string|nil
--- @return number factor times the price
function EqBreeds.brandFactor(breed)
    return breed ~= nil and EqBreeds.BRAND[breed] or 1
end


--- An elite breed (the warmbloods): rare at the dealer without a broker.
--- @param breed string|nil
--- @return boolean
function EqBreeds.isElite(breed)
    return EqBreeds.brandFactor(breed) >= 1.2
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
    local pack = EqBreeds.packGlobal("HorseBreedsData")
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
    local donkeys = EqBreeds.packGlobal("HorseBreedsDonkeys")
    if type(donkeys) == "table" and type(donkeys.isDonkey) == "function" then
        local ok, donkey = pcall(donkeys.isDonkey, animal)
        if ok and donkey then return false end
    end
    local subType = subTypeOf(animal)
    if subType ~= nil and subType.rideableFilename == nil and anyRideable() then return false end
    return true
end

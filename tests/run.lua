--[[
    Headless tests for the pure stats maths.

    Run from the repo root:  luajit tests/run.lua <path to an RLRM checkout>
    RLRM's own BreedingMath.lua is loaded from that checkout rather than copied here.
]]

local rlrmPath = arg[1]
assert(rlrmPath, "usage: luajit tests/run.lua <path to FS25_RealisticLivestockRM>")

dofile(rlrmPath .. "/scripts/animal/BreedingMath.lua")
dofile("scripts/core/EqConstants.lua")
dofile("scripts/core/EqAge.lua")
dofile("scripts/core/EqSettings.lua")
dofile("scripts/core/EqRandom.lua")
dofile("scripts/core/EqStats.lua")
dofile("scripts/core/EqBreeds.lua")
dofile("scripts/training/EqExertion.lua")
dofile("scripts/training/EqJump.lua")
dofile("scripts/training/EqTraining.lua")
dofile("scripts/training/EqTemperament.lua")
dofile("scripts/staff/EqStaffNames.lua")
dofile("scripts/staff/EqStaff.lua")
dofile("scripts/training/EqDressagePath.lua")
dofile("scripts/training/EqDressageLevels.lua")
dofile("scripts/training/EqDressageTests.lua")
dofile("scripts/training/EqCourseGlow.lua")
dofile("scripts/training/EqRidingInput.lua")
dofile("scripts/training/EqLateral.lua")
dofile("scripts/training/EqDressage.lua")
dofile("scripts/training/EqCourse.lua")
dofile("scripts/training/EqShowJumping.lua")
dofile("scripts/training/EqMetabolism.lua")
dofile("scripts/core/EqRLRM.lua")
dofile("scripts/core/EqBase.lua")
dofile("scripts/core/EqI18N.lua")
dofile("scripts/competition/EqEventConfig.lua")
dofile("scripts/competition/EqPerformance.lua")
dofile("scripts/competition/EqRivals.lua")
dofile("scripts/competition/EqStory.lua")
dofile("scripts/competition/EqCompetition.lua")
dofile("scripts/competition/EqExperience.lua")
dofile("scripts/competition/EqRisk.lua")
dofile("scripts/core/EqLog.lua")
for _, level in ipairs({ "debug", "info", "warning", "error" }) do EqLog[level] = function() end end
dofile("scripts/core/EqBreedPack.lua")
dofile("scripts/competition/EqInjury.lua")
dofile("scripts/competition/EqQuarantine.lua")
dofile("scripts/training/EqPoles.lua")
dofile("scripts/facilities/EqJumpColours.lua")
dofile("scripts/attire/EqAttire.lua")
dofile("scripts/facilities/EqFacility.lua")
dofile("scripts/hosting/EqHosting.lua")
dofile("scripts/hosting/EqHostManager.lua")
dofile("scripts/hosting/EqSpectators.lua")
dofile("scripts/sponsors/EqSponsorship.lua")
dofile("scripts/facilities/EqPlinths.lua")
dofile("scripts/facilities/EqTurntable.lua")
dofile("scripts/facilities/EqSponsors.lua")
dofile("scripts/facilities/EqSponsorBoards.lua")
dofile("scripts/sponsors/EqLizard.lua")
dofile("scripts/core/EqHorseRecord.lua")
dofile("scripts/core/EqRole.lua")
dofile("scripts/core/EqStatLog.lua")
dofile("scripts/training/EqFeed.lua")
dofile("scripts/dealer/EqDealer.lua")
dofile("scripts/dealer/EqDealerStock.lua")
dofile("scripts/core/EqRegistry.lua")
dofile("scripts/core/EqFreshStart.lua")
dofile("scripts/gui/EqMenuPaging.lua")
dofile("scripts/training/EqLooseHorses.lua")
dofile("scripts/training/EqFoals.lua")
dofile("scripts/gui/EqAnimalsPageButton.lua")
dofile("scripts/gui/EqRideButton.lua")
local TestXML = dofile("tests/xml.lua")

local passed, failed = 0, 0

local function check(name, condition, detail)
    if condition then
        passed = passed + 1
    else
        failed = failed + 1
        print("FAIL " .. name .. (detail and (": " .. detail) or ""))
    end
end

-- Runs fn with the Horse maturing setting (EqFoals) set to "accelerated" or "realistic".
local function withMaturing(mode, fn)
    local had = EqCompetitionManager
    if had == nil then EqCompetitionManager = { settings = {} } end
    local settings = EqCompetitionManager.settings or {}
    EqCompetitionManager.settings = settings
    local old = settings.maturing
    settings.maturing = mode
    local ok, err = pcall(fn)
    settings.maturing = old
    if had == nil then EqCompetitionManager = nil end
    if not ok then error(err) end
end

local function genesOf(s, sp, a, t)
    return { stamina = s, speed = sp, agility = a, temperament = t }
end

local function countAtLeast(ceilings, value)
    local n = 0
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        if ceilings[stat] >= value then n = n + 1 end
    end
    return n
end

-- Ceiling range follows the gene range.
check("ceiling at min gene", EqStats.ceilingFromGene(0.25) == 40)
check("ceiling at mean gene", EqStats.ceilingFromGene(1.0) == 70)
check("ceiling at max gene", EqStats.ceilingFromGene(1.75) == 100)

-- Talent budget: two stats can max, three never can, four is far out.
local two = EqStats.computeCeilings(genesOf(1.75, 1.75, 0.25, 0.25), 1.75)
check("two maxed stats fit the top budget", countAtLeast(two, 99.999) == 2)

local three = EqStats.computeCeilings(genesOf(1.75, 1.75, 1.75, 0.25), 1.75)
check("three maxed stats never fit", countAtLeast(three, 95) == 0,
    string.format("got %.1f %.1f %.1f", three.stamina, three.speed, three.agility))

local four = EqStats.computeCeilings(genesOf(1.75, 1.75, 1.75, 1.75), 1.75)
check("perfect genes squeeze to an all-rounder", math.abs(four.stamina - 80) < 0.01,
    string.format("got %.3f", four.stamina))

local average = EqStats.computeCeilings(genesOf(1, 1, 1, 1), 1)
check("an average horse is not squeezed", average.speed == 70)

-- Seeded rolls are repeatable and differ between horses.
local a1, b1 = EqStats.rollGenes(EqRandom.new("DE 1 42"))
local a2, b2 = EqStats.rollGenes(EqRandom.new("DE 1 42"))
local a3 = EqStats.rollGenes(EqRandom.new("DE 1 43"))
check("same id rolls the same genes", a1.speed == a2.speed and b1 == b2)
check("different ids roll different genes", a1.speed ~= a3.speed)

-- Rolled genes look like a population around the mean.
local sum, n = 0, 2000
for i = 1, n do
    local genes = EqStats.rollGenes(EqRandom.new("horse " .. i))
    sum = sum + genes.stamina
end
check("rolled genes average about 1.0", math.abs(sum / n - 1.0) < 0.03, string.format("mean %.3f", sum / n))

-- Selective breeding: always breed the best two horses in a herd for 40 generations. With
-- the talent budget, no horse may ever reach three ceilings at 99+.
math.randomseed(12345)
local breed, sd = BreedingMath.breedOffspring, BreedingMath.SD_CONST
local rng = EqRandom.new(7)
local herd = {}
for i = 1, 20 do
    local genes, budgetGene = EqStats.rollGenes(rng)
    herd[i] = { genes = genes, budgetGene = budgetGene }
end

local function score(horse)
    local ceilings = EqStats.computeCeilings(horse.genes, horse.budgetGene)
    return ceilings.agility * 3 + ceilings.temperament * 2 + ceilings.speed
end

local worstViolation, bestAgility, maxedTwo = 0, 0, 0
for _ = 1, 40 do
    table.sort(herd, function(x, y) return score(x) > score(y) end)
    local dam, sire = herd[1], herd[2]
    local foals = {}
    for i = 1, 20 do
        local genes, budgetGene = EqStats.breedGenes(dam, sire, breed, sd)
        foals[i] = { genes = genes, budgetGene = budgetGene }
        local ceilings = EqStats.computeCeilings(genes, budgetGene)
        worstViolation = math.max(worstViolation, countAtLeast(ceilings, 95))
        bestAgility = math.max(bestAgility, ceilings.agility)
        if countAtLeast(ceilings, 99) == 2 then maxedTwo = maxedTwo + 1 end
    end
    herd = foals
end
check("selective breeding never gets three stats to 95+", worstViolation <= 2, "max maxed " .. worstViolation)
-- Translations: no key twice in English, and every other language has each English key with the
-- same placeholders in the same order (string.format can't reorder them).
;(function()
    local function texts(path)
        local list, byName = {}, {}
        for _, node in ipairs(TestXML.load(path).root.children[1].children[1].children) do
            table.insert(list, node.attrs.name)
            byName[node.attrs.name] = (byName[node.attrs.name] or 0) > 0 and false or node.attrs.text
        end
        return list, byName
    end
    local function placeholders(text)
        local found = {}
        for spec in text:gmatch("%%[-+]?%d*%.?%d*[sdf%%]") do table.insert(found, spec) end
        return table.concat(found, " ")
    end
    local enList, en = texts("translations/translation_en.xml")
    for _, name in ipairs(enList) do check("English text " .. name .. " appears once", en[name] ~= false) end
    for _, language in ipairs({ "de", "fr", "es", "br", "pt", "ru", "pl", "it", "nl", "cz", "jp", "cs", "ct", "uk" }) do
        local _, other = texts("translations/translation_" .. language .. ".xml")
        for _, name in ipairs(enList) do
            check(language .. " has " .. name, type(other[name]) == "string")
            if type(other[name]) == "string" and en[name] then
                check(language .. " " .. name .. " keeps the placeholders", placeholders(other[name]) == placeholders(en[name]),
                    placeholders(en[name]) .. " / " .. placeholders(other[name]))
            end
        end
    end
end)()

print(string.format("info: 40 generations of show-jumping selection -> best agility ceiling %.1f, foals with two stats at 99+: %d of 800",
    bestAgility, maxedTwo))

-- Regression keeps a single elite cross from beating its parents on average.
local elite = { genes = genesOf(1.6, 1.6, 1.6, 1.6), budgetGene = 1.6 }
local total = 0
for _ = 1, 2000 do
    local genes = EqStats.breedGenes(elite, elite, breed, sd)
    total = total + genes.speed
end
check("elite x elite averages below the parents", total / 2000 < 1.5, string.format("mean %.3f", total / 2000))

-- Age curve.
check("young horses train at full speed", EqStats.ageTrainingFactor(12) == 1.0 and EqStats.ageTrainingFactor(30) == 1.0)
check("a stat at 0 trains three times as fast", EqTraining.lowSkillFactor(0) == EqTraining.LOW_SKILL_MAX)
check("a stat at 20 trains twice as fast", math.abs(EqTraining.lowSkillFactor(20) - 2) < 1e-9)
check("from 40 a stat trains at the normal rate", EqTraining.lowSkillFactor(40) == 1 and EqTraining.lowSkillFactor(70) == 1)
check("prime age trains fully", EqStats.ageTrainingFactor(100) == 1.0)
do
    -- Starting stats: a bell curve, low for the young, around START_MEAN for adults.
    local function spread(ceilings, age, n)
        local sum, sq, over80, values = 0, 0, 0, 0
        for i = 1, n do
            local t = EqStats.initialTrained(ceilings, age, EqRandom.new("start " .. i))
            for _, stat in ipairs(EqConstants.STAT_KEYS) do
                sum, sq, values = sum + t[stat], sq + t[stat] ^ 2, values + 1
                if t[stat] > 80 then over80 = over80 + 1 end
            end
        end
        local mean = sum / values
        return mean, math.sqrt(sq / values - mean ^ 2), over80 / values
    end
    local typical = { stamina = 70, speed = 70, agility = 70, temperament = 70 }
    local mean, sd = spread(typical, 120, 2000)
    check("adult starting stats centre around 50", mean > 46 and mean < 53, string.format("%.1f", mean))
    check("adult starting stats spread widely", sd > 11 and sd < 16, string.format("%.1f", sd))
    -- Across real rolled horses (each with its own ceilings), a start above 80 is very rare.
    local over80, values, horses80 = 0, 0, 0
    for i = 1, 3000 do
        local record = EqRegistry.rollRecord("adult " .. i, 120, 1, false)
        local any = false
        for _, stat in ipairs(EqConstants.STAT_KEYS) do
            values = values + 1
            if record.trained[stat] > 80 then over80, any = over80 + 1, true end
        end
        if any then horses80 = horses80 + 1 end
    end
    print(string.format("info: adult starting stats: mean %.1f, sd %.1f; %.2f%% of stats and %.1f%% of horses above 80",
        mean, sd, 100 * over80 / values, 100 * horses80 / 3000))
    check("starting above 80 is very rare", over80 > 0 and over80 / values < 0.01, string.format("%d of %d", over80, values))
    local young = spread(typical, 12, 500)
    check("a yearling starts low", young > 15 and young < 30, string.format("%.1f", young))
    local foal = EqStats.initialTrained(typical, 0, EqRandom.new(1))
    check("a newborn starts near foal level", math.abs(foal.speed - EqConstants.START_FOAL_MEAN) < 15)
    local talented = spread({ stamina = 95, speed = 95, agility = 95, temperament = 95 }, 120, 500)
    check("talent leans the start upward", talented > mean + 4, string.format("%.1f vs %.1f", talented, mean))
    local capped = EqStats.initialTrained({ stamina = 42, speed = 42, agility = 42, temperament = 42 }, 120, EqRandom.new(3))
    check("a start never passes the ceiling", capped.speed <= 42)
end

-- SEEDED BREEDING through RLRM's own BreedingMath

local mare = { genes = genesOf(1.5, 0.8, 1.4, 1.2), budgetGene = 1.3 }
local stallion = { genes = genesOf(1.3, 1.1, 1.6, 0.9), budgetGene = 1.2 }
local function foalGenes(id)
    local genes = EqStats.breedGenes(mare, stallion, EqRLRM.makeSeededBreeder(BreedingMath, EqRandom.new(id)), BreedingMath.SD_CONST)
    return genes
end
local f1, f1again, f2 = foalGenes("UK 1 500"), foalGenes("UK 1 500"), foalGenes("UK 1 501")
check("a foal breeds the same genes everywhere", f1.agility == f1again.agility and f1.speed == f1again.speed)
check("siblings differ", f1.agility ~= f2.agility)
local realRandn = BreedingMath.randn
pcall(EqRLRM.makeSeededBreeder(BreedingMath, EqRandom.new(1)), 1, 1, { sd = "bad" })
check("RLRM's randn is put back even after an error", BreedingMath.randn == realRandn)

-- Horses left in a farm's livestock trailer still count as the farm's.
;(function()
    local savedMission = g_currentMission
    local function horse(name) return { name = name, isHorse = function() return true end } end
    local cow = { isHorse = function() return false end }
    local function trailer(farmId, animals)
        return { spec_livestockTrailer = {}, getOwnerFarmId = function() return farmId end,
            getClusters = function() return animals end }
    end
    local tractor = { getOwnerFarmId = function() return 1 end }
    g_currentMission = { vehicleSystem = { vehicles = {
        trailer(1, { horse("Iolanthe"), cow }), trailer(2, { horse("Other farm") }), tractor,
        trailer(1, { horse("Shiver") }) } } }
    local found = EqRLRM.listHorsesInTrailers(1)
    check("trailer horses found, cows and other farms left out", #found == 2
        and found[1].name == "Iolanthe" and found[2].name == "Shiver")
    g_currentMission = nil
    check("no trailer horses without a mission", #EqRLRM.listHorsesInTrailers(1) == 0)
    g_currentMission = savedMission
end)()

local agilitySum = 0
for i = 1, 2000 do agilitySum = agilitySum + foalGenes("UK 1 " .. (1000 + i)).agility end
local expected = (EqStats.regress(1.4) + EqStats.regress(1.6)) / 2
check("seeded foals centre on the regressed mid-parent", math.abs(agilitySum / 2000 - expected) < 0.02,
    string.format("mean %.3f expected %.3f", agilitySum / 2000, expected))

-- RLRM version check behind the startup popup. In a function: the main chunk is near Lua's local limit.
local function rlrmVersionTests()
    check("older RLRM is older", EqRLRM.isOlder("1.4.1.0", "1.4.2.0"))
    check("same RLRM is not older", not EqRLRM.isOlder("1.4.2.0", "1.4.2.0"))
    check("dev build of the minimum counts as it", not EqRLRM.isOlder("1.4.2.0-dev.4", "1.4.2.0"))
    check("newer RLRM is not older", not EqRLRM.isOlder("1.10.0.0", "1.4.2.0"))
    check("short version compares", EqRLRM.isOlder("1.4", "1.4.2.0") and not EqRLRM.isOlder("1.5", "1.4.2.0"))
    check("unreadable version is not older", not EqRLRM.isOlder("unknown", "1.4.2.0"))

    local savedRLRM, savedGlobal, savedManager, savedI18n = EqRLRM, _G[EqRLRM.MOD_NAME], g_modManager, g_i18n
    -- EqRLRM.lua was loaded before EqLog above; a fresh copy gets the (silenced) logger.
    dofile("scripts/core/EqRLRM.lua")
    local function initWith(env, version)
        _G[EqRLRM.MOD_NAME] = env
        g_modManager = { getModByName = function() return { version = version } end }
        EqRLRM.problem = nil
        return EqRLRM.init()
    end
    local full = {}
    local function add(path) full[path[1]] = full[path[1]] or {}; full[path[1]][path[2]] = function() end end
    for _, path in ipairs(EqRLRM.REQUIRED) do add(path) end
    for _, paths in pairs(EqRLRM.OPTIONAL) do for _, path in ipairs(paths) do add(path) end end
    check("missing RLRM is reported", not initWith(nil, nil) and EqRLRM.problem == "missing")
    g_modIsLoaded = {}
    check("RLRM left over but not active on this save counts as missing",
        not initWith(full, "1.4.2.0-dev.4") and EqRLRM.problem == "missing" and EqRLRM.isMissing())
    g_modIsLoaded = { [EqRLRM.MOD_NAME] = true }
    check("RLRM active on this save is used", initWith(full, "1.4.2.0-dev.4") and EqRLRM.problem == nil)
    g_modIsLoaded = nil
    check("current RLRM has no problem", initWith(full, "1.4.2.0-dev.4") and EqRLRM.problem == nil)
    check("old RLRM still runs with a popup", initWith(full, "1.4.1.0") and EqRLRM.problem == "old")
    local partial = {}
    for k, v in pairs(full) do partial[k] = v end
    partial.RLMenu = nil
    check("missing optional function asks for an update", initWith(partial, "1.4.2.0") and EqRLRM.problem == "old")
    check("missing required function switches off", not initWith({ Animal = {} }, "1.4.2.0") and EqRLRM.problem == "incompatible")

    dofile("scripts/gui/EqRLRMWarning.lua")
    g_i18n = { getText = function(_, key) return key .. " %s %s" end }
    EqRLRM.problem, EqRLRM.version = "old", "1.4.1.0"
    check("old RLRM popup names both versions", EqRLRMWarning.getText() == "eq_rlrm_old 1.4.1.0 " .. EqRLRM.MIN_VERSION)
    EqRLRM.problem = nil
    check("no popup without a problem", EqRLRMWarning.getText() == nil)

    EqRLRM, _G[EqRLRM.MOD_NAME], g_modManager, g_i18n = savedRLRM, savedGlobal, savedManager, savedI18n
end
rlrmVersionTests()

-- TRAINING

local function horse(focus, level)
    return { trained = { stamina = level, speed = level, agility = level, temperament = level }, focus = focus, idleDays = 0 }
end

local function ridden(gait, ms, jumps)
    local sheet = EqTraining.newSheet()
    EqTraining.addRiding(sheet, gait, ms)
    for _ = 1, jumps or 0 do EqTraining.addJump(sheet) end
    return sheet
end

local cap70 = { stamina = 70, speed = 70, agility = 70, temperament = 70 }

local canterDay = EqTraining.playerEffort(ridden("canter", 100000))
check("a full canter day trains agility a little; stamina and speed don't train from riding for now",
    canterDay.stamina == 0 and math.abs(canterDay.agility - 0.12) < 1e-9 and canterDay.speed == 0)
check("galloping fills riding three times as fast", EqTraining.playerRidingPoints(ridden("gallop", 100000)) == 100)
check("galloping trains no speed while the exertion system is tested", EqTraining.playerEffort(ridden("gallop", 60000)).speed == 0)
check("backing up fills riding 2.5 times as fast as walking", EqTraining.playerRidingPoints(ridden("reverse", 120000)) == 100)
do
    local reversePoints, reverseTimer, reverseTotal = 0, 0, 0
    for _ = 1, 6000 do
        reversePoints, reverseTimer = EqTraining.reverseExtraRiding(reverseTimer, 20, EqConstants.RIDING_FULL_MS)
        reverseTotal = reverseTotal + reversePoints
    end
    check("two minutes of backing up add 60 riding points on top of the base game's 40", reverseTotal == 60,
        string.format("got %d", reverseTotal))
end
do
    -- Jump combos: each clear in a row is worth more, up to x5; the clock runs ten times as fast
    -- at a walk or a halt, but not at a trot.
    local jumping = EqTraining.newSheet()
    local mults = {}
    for _ = 1, 7 do table.insert(mults, EqTraining.clearJump(jumping, false)) end
    check("a jump combo climbs to x5", table.concat(mults, ",") == "1,2,3,4,5,5,5")
    check("cleared jumps train agility", math.abs(jumping.focused.agility - EqTraining.AGILITY_PER_JUMP * 25) < 1e-9)
    for _ = 1, 90 do EqTraining.comboTick(jumping, "trot", 100) end
    check("trotting keeps the combo for ten seconds", jumping.combo.count == 7)
    local lost = false
    for _ = 1, 15 do lost = EqTraining.comboTick(jumping, "trot", 100) or lost end
    check("the combo is lost after ten seconds without a clear", lost and jumping.combo.count == 0)
    for _ = 1, 25 do EqTraining.comboTick(jumping, "canter", 100) end
    EqTraining.clearJump(jumping, false)
    for _ = 1, 10 do lost = EqTraining.comboTick(jumping, "walk", 100) end
    for _ = 1, 25 do EqTraining.comboTick(jumping, "canter", 100) end
    check("walking drains the combo clock ten times as fast", lost and jumping.combo.count == 0)
    EqTraining.clearJump(jumping, false)
    check("losing a combo reports it", EqTraining.loseCombo(jumping) and not EqTraining.loseCombo(jumping))
    check("a clear just after losing a combo starts no new one", EqTraining.clearJump(jumping, false) == nil and jumping.combo.count == 0)
    for _ = 1, 25 do EqTraining.comboTick(jumping, "canter", 100) end
    check("a new combo can start 2.5 s after losing one", EqTraining.clearJump(jumping, false) == 1)
    local knocked = EqTraining.newSheet()
    EqTraining.clearJump(knocked, false)
    check("a knock takes time off the combo clock", EqTraining.knockCombo(knocked) == "knocked"
        and knocked.combo.count == 1 and math.abs(knocked.combo.timer - (EqTraining.COMBO_SECONDS - EqTraining.COMBO_KNOCK_SECONDS)) < 1e-9)
    check("a second knock straight after costs nothing", EqTraining.knockCombo(knocked) == nil)
    for _ = 1, 30 do EqTraining.comboTick(knocked, "canter", 100) end
    do
        local air = EqTraining.newSheet()
        EqTraining.clearJump(air, false)
        local lost = false
        for _ = 1, 120 do lost = EqTraining.comboTick(air, "canter", 100, true) or lost end
        check("the combo can't run out mid-jump", not lost and air.combo.count == 1)
        check("it runs out once the jump has landed without a clear", EqTraining.comboTick(air, "canter", 100, false))
    end
    knocked.combo.timer = 2
    check("a knock that runs the clock out loses the combo", EqTraining.knockCombo(knocked) == "lost" and knocked.combo.count == 0)
    local wornJump = EqTraining.newSheet()
    EqTraining.clearJump(wornJump, true)
    check("a worn-out horse's jumps count for the combo but train nothing", wornJump.combo.count == 1 and wornJump.focused.agility == 0)
    local showJump = EqTraining.newSheet()
    EqTraining.clearJump(showJump, false, true)
    check("a cleared show jump trains more agility than a fence",
        math.abs(showJump.focused.agility - EqTraining.AGILITY_PER_JUMP * EqTraining.SHOW_JUMP_FACTOR) < 1e-9)

    do
        -- No free routine (James, 2026-10-29): walking, trotting or backing up anywhere asks
        -- for nothing; only dressage markers start one.
        local idle = EqTraining.newSheet()
        local events = 0
        for _, move in ipairs({ "walk", "trot", "halt", "reverse", "walk" }) do
            for _ = 1, 100 do
                if EqTraining.routineStep(idle, move, nil, 100, false, function() return 1 end) ~= nil then events = events + 1 end
            end
        end
        check("walking without markers starts no routine and asks for nothing", not idle.routine.active and idle.routine.request == nil and events == 0)
        check("the free routine's settings are gone", EqTraining.FREE_ROUTINE_SHARE == nil and EqTraining.routineChoices == nil
            and EqTraining.ROUTINE_START_MS == nil)
    end
end
do
    -- One riding bar of jumping or a routine, ridden frame by frame.
    local function bar(policy)
        local sheet, t, state = EqTraining.newSheet(), 0, {}
        local rng = function() return 1 end
        while EqTraining.playerRidingPoints(sheet) < 100 and t < 3600000 do
            local gait, move, jumped = policy(sheet, t, state)
            if jumped then EqTraining.clearJump(sheet, false) end
            EqTraining.comboTick(sheet, gait, 50)
            local steer = (move == "left" or move == "right") and move or nil
            EqTraining.routineStep(sheet, steer == nil and (move or gait) or gait, steer, 50, false, rng)
            if gait ~= "halt" then EqTraining.addRiding(sheet, gait, 50) end
            t = t + 50
        end
        return EqTraining.playerEffort(sheet)
    end
    local course = bar(function(_, t) return "canter", "fast", t > 0 and t % 5000 == 0 end)
    local spaced = bar(function(_, t) return "canter", "fast", t > 0 and t % 12000 == 0 end)
    local walked = bar(function() return "walk" end)
    check("a jump course with a clear every 5 s trains agility up to double the old full day", course.agility >= 1.8,
        string.format("got %.2f", course.agility))
    check("jumps too far apart for a combo train agility far less", spaced.agility < course.agility / 3,
        string.format("got %.2f", spaced.agility))
    check("just walking trains temperament at about a quarter of the old day", walked.temperament < 0.3,
        string.format("got %.2f", walked.temperament))
end
do
    local big = ridden("canter", 900000)
    big.focused.agility = 5
    check("agility effort is capped at two full days", EqTraining.playerEffort(big).agility == 2)
end
do
    local function near(a, b) return math.abs(a - b) < 1e-6 end
    do
        local slow, fast, mid = EqTraining.handling(10, 0, 0), EqTraining.handling(100, 100, 100), EqTraining.handling(nil, nil, nil)
        local function near(a, b) return math.abs(a - b) < 0.01 end
        check("speed 10 runs about 10% slower, speed 100 20% faster", near(slow.speed, 0.9) and near(fast.speed, 1.2))
        check("agility raises jump height and turn rate", slow.jump < 1 and fast.jump > 1 and slow.turn < mid.turn and fast.turn > mid.turn and slow.turn >= 1)
        check("agility and temperament give better brakes, never worse than the base game",
            slow.brake == 1 and fast.brake > mid.brake and mid.brake > 1
            and EqTraining.handling(nil, 100, 0).brake > EqTraining.handling(nil, 0, 0).brake
            and EqTraining.handling(nil, 0, 100).brake > EqTraining.handling(nil, 0, 0).brake)
        check("temperament quickens gait changes and shortens crash stops",
            slow.acceleration < fast.acceleration and slow.crashHalt > fast.crashHalt)
        check("an unknown horse rides like the base game", near(mid.speed, 1.035) and near(mid.acceleration, 1) and near(mid.crashHalt, 1))
        check("handling stays inside its limits", near(EqTraining.handling(150, -20).speed, 1.2)
            and near(EqTraining.handling(150, -20).jump, 0.8))
    end
    check("a fit horse's riding bar fills more slowly", EqTraining.ridingBarFactor(40) == 1
        and math.abs(EqTraining.ridingBarFactor(100) - 1.4) < 1e-9)
    withMaturing("realistic", function()
        check("a young horse's riding bar fills twice as fast", EqTraining.ridingBarFactor(40, 12) == 0.5
            and EqTraining.ridingBarFactor(40, 23) == 0.5 and EqTraining.ridingBarFactor(40, 24) == 1
            and math.abs(EqTraining.ridingBarFactor(100, 18) - 0.7) < 1e-9)
    end)
    withMaturing("accelerated", function()
        check("accelerated: light work until 1 year", EqTraining.ridingBarFactor(40, 6) == 0.5
            and EqTraining.ridingBarFactor(40, 11) == 0.5 and EqTraining.ridingBarFactor(40, 12) == 1)
    end)
    do
        local timer, total = 0, 0
        for _ = 1, 1000 do
            local points
            points, timer = EqTraining.ridingAdjust(timer, 100, "gallop", 1.5, EqConstants.RIDING_FULL_MS)
            total = total + points
        end
        -- 100 s of gallop is 100 points to the base game; at 1.5x it should be 67.
        check("a fit horse's gallop takes riding points back off", total == -33, string.format("got %d", total))
    end
end

-- A gallop jump from the bottom third drops exertion and lets the horse land into a canter.
;(function()
    local E = EqExertion
    local ex = E.new()
    E.step(ex, "gallop", 100)
    for _ = 1, 30 do E.step(ex, "gallop", 100) end
    local before = ex.value
    check("a gallop pushes exertion up", before > 5 and before < E.LINE / 3, tostring(before))
    check("a canter is not allowed straight from a push", not E.allowGait(ex, "gallop", "canter"))
    E.setAir(ex, true)
    check("a low gallop jump lets the rider queue a slower gait", E.airQueue(ex))
    for _ = 1, 9 do E.step(ex, "gallop", 100) end
    check("exertion plummets in a low gallop jump", ex.value == 0, tostring(ex.value))
    E.setAir(ex, false)
    check("landing at the canter line allows a canter", E.allowGait(ex, "gallop", "canter"))
    for _ = 1, 16 do E.step(ex, "gallop", 100) end
    check("the canter is only allowed just after landing", not E.allowGait(ex, "gallop", "canter"))

    local high = E.new()
    E.step(high, "gallop", 100)
    high.value = 60
    E.setAir(high, true)
    check("a jump high in the gallop queues nothing", not E.airQueue(high))
    E.step(high, "gallop", 100)
    check("and exertion does not plummet", high.value > 59)
end)()

-- EXERTION: the gallop's Pushing, Recovering and Sprinting (EqExertion).
do
    local E = EqExertion
    local function near(a, b, tolerance) return math.abs(a - b) < (tolerance or 1e-6) end
    local function ride(ex, gait, ms, stamina, speed)
        local events = {}
        for _ = 1, ms / 50 do
            local event = E.step(ex, gait, 50, stamina, speed)
            if event ~= nil then table.insert(events, event) end
        end
        return events
    end

    local ex = E.new()
    ride(ex, "canter", 2000)
    check("a canter is not a gallop pace and stays empty", ex.mode == nil and ex.value == 0)
    ride(ex, "gallop", 50)
    check("galloping starts Pushing", ex.mode == "push")
    ride(ex, "gallop", 5000)
    local early = E.rate(ex, "gallop", 50)
    ex.value = 80
    check("Pushing tires the horse faster the higher exertion is", E.rate(ex, "gallop", 50) > early * 1.5)
    check("a fitter horse tires more slowly when Pushing", E.rate(ex, "gallop", 90) < E.rate(ex, "gallop", 20))

    local function pushUntilBlown(stamina)
        local p, t = E.new(), 0
        while p.lock == nil and t < 600000 do
            E.step(p, "gallop", 50, stamina)
            t = t + 50
        end
        return t / 1000
    end
    local unfit, average, fit = pushUntilBlown(10), pushUntilBlown(50), pushUntilBlown(90)
    check("Pushing from empty blows an average horse in about a quarter of a minute, a fit one later",
        unfit < average and average < fit and average > 10 and average < 22 and fit < 30,
        string.format("stamina 10 %.0f s, 50 %.0f s, 90 %.0f s", unfit, average, fit))

    local function pushFrom(value, stamina)
        local p, t = E.new(), 0
        p.value = value
        E.step(p, "gallop", 0.001, stamina)
        while p.lock == nil and t < 600000 do
            E.step(p, "gallop", 50, stamina)
            t = t + 50
        end
        return t / 1000
    end
    local fromEmpty = E.new()
    check("pushSecondsLeft from empty matches a real Push", near(E.pushSecondsLeft(fromEmpty, 50), average, 0.1),
        string.format("%.2f s vs %.2f s", E.pushSecondsLeft(fromEmpty, 50), average))
    for _, start in ipairs({ 40, 70, 90 }) do
        for _, stamina in ipairs({ 10, 90 }) do
            local mid = E.new()
            mid.value = start
            check(string.format("pushSecondsLeft from %d%% at stamina %d matches a real Push", start, stamina),
                near(E.pushSecondsLeft(mid, stamina), pushFrom(start, stamina), 0.1),
                string.format("%.2f s vs %.2f s", E.pushSecondsLeft(mid, stamina), pushFrom(start, stamina)))
        end
    end
    local full = E.new()
    full.value = E.LINE
    check("no Push left at the line", E.pushSecondsLeft(full, 50) == 0)
    local lower, higher = E.new(), E.new()
    lower.value, higher.value = 40, 60
    check("less Push is left higher up the bar", E.pushSecondsLeft(higher, 50) < E.pushSecondsLeft(lower, 50))

    local blown = E.new()
    local events = {}
    while blown.lock == nil and #events == 0 do events = ride(blown, "gallop", 50) end
    check("Pushing up to the line blows the horse", events[#events] == "blown" and blown.lock == "blown"
        and blown.value == E.LINE and E.forcedGait(blown) == "canter")
    check("a blown horse can't gallop", not E.allowGait(blown, "canter", "gallop"))
    events = ride(blown, "canter", 5000)
    check("a blown horse's exertion falls fast at a canter", blown.value < 85 and blown.lock == "blown")
    events = ride(blown, "canter", 30000)
    check("once empty it may gallop again", events[#events] == "fresh" and blown.lock == nil and E.allowGait(blown, "canter", "gallop"))
    local walkFall, canterFall = E.new(), E.new()
    walkFall.value, canterFall.value = 50, 50
    ride(walkFall, "walk", 2000)
    ride(canterFall, "canter", 2000)
    check("slower gaits bring exertion down faster", walkFall.value < canterFall.value)

    -- Recovering, and slowing to a canter.
    local r = E.new()
    ride(r, "gallop", 8000)
    check("S while Pushing Recovers", E.press(r, "back") == "recover" and r.mode == "recover")
    check("a single S while Recovering with exertion left keeps the gallop", (function()
        ride(r, "gallop", 1000)
        E.press(r, "back")
        return not E.allowGait(r, "gallop", "canter") and r.mode == "recover"
    end)())
    local before = r.value
    ride(r, "gallop", 3000)
    check("Recovering brings exertion down while still galloping", r.value < before and r.mode == "recover")
    ride(r, "gallop", 120000)
    check("Recovering stops at empty and stays a gallop", r.value == 0 and r.mode == "recover")
    check("one S while Recovering with an empty bar allows a canter", E.press(r, "back") == "canter" and E.allowGait(r, "gallop", "canter"))
    ride(r, "gallop", 1000)
    check("the canter is allowed only just after the press", not E.allowGait(r, "gallop", "canter"))
    local recoverHigh, recoverLow = E.new(), E.new()
    recoverHigh.mode, recoverHigh.value, recoverLow.mode, recoverLow.value = "recover", 90, "recover", 10
    local recoverZone = E.new()
    recoverZone.mode, recoverZone.value = "recover", 50
    check("Recovering speeds up as the bar heads for empty",
        -E.rate(recoverLow, "gallop") > -E.rate(recoverZone, "gallop")
        and -E.rate(recoverZone, "gallop") > -E.rate(recoverHigh, "gallop"))
    local d = E.new()
    ride(d, "gallop", 6000)
    E.press(d, "back")
    ride(d, "gallop", 200)
    check("a quick double tap of S allows a canter from Pushing", E.press(d, "back") == "canter" and E.allowGait(d, "gallop", "canter"))
    ride(d, "canter", 50)
    check("in a canter the gallop's pace is gone", d.mode == nil)
    local slowTaps = E.new()
    ride(slowTaps, "gallop", 6000)
    E.press(slowTaps, "back")
    ride(slowTaps, "gallop", 800)
    check("two slow presses of S are not a double tap", E.press(slowTaps, "back") == "recover" and not E.allowGait(slowTaps, "gallop", "canter"))
    check("W while Recovering pushes on", E.press(slowTaps, "forward") == "push" and slowTaps.mode == "push")

    -- Sprinting.
    local function tap(sp, n, gap)
        local event
        for i = 1, n do
            event = E.sprintTap(sp) or event
            if i < n then ride(sp, "gallop", gap) end
        end
        return event
    end
    local slow = E.new()
    ride(slow, "gallop", 1000)
    check("slow sprint taps don't Sprint", tap(slow, 4, 600) ~= "sprint" and slow.mode == "push")
    local sp = E.new()
    ride(sp, "gallop", 1000)
    check("three quick sprint taps Sprint", tap(sp, 3, 150) == "sprint" and sp.mode == "sprint")
    check("Sprint is the fastest pace, Recovering the slowest", E.speedShare(sp) > 1
        and E.GALLOP_SHARE.recover < E.GALLOP_SHARE.push and E.GALLOP_SHARE.push < E.speedShare(sp))
    check("a faster horse Sprints faster", E.speedShare(sp, 100) > E.speedShare(sp, 50) and E.speedShare(sp, 50) > E.speedShare(sp, 0)
        and near(E.speedShare(sp, 0), E.SPRINT_PACE[1]) and near(E.speedShare(sp, 100), E.SPRINT_PACE[2]))
    check("Speed doesn't change Pushing's or Recovering's share", E.speedShare({ mode = "push" }, 100) == E.GALLOP_SHARE.push
        and E.speedShare({ mode = "recover" }, 0) == E.GALLOP_SHARE.recover)
    local fitSprint, unfitSprint = { mode = "sprint", value = 40, sprintMs = 2000 }, { mode = "sprint", value = 40, sprintMs = 2000 }
    check("a fitter horse's Sprint tires it more slowly", E.rate(fitSprint, "gallop", 100) < E.rate(unfitSprint, "gallop", 0) * 0.7)
    events = ride(sp, "gallop", 1000)
    check("a Sprint ends when the tapping stops, into Recovering", events[1] == "sprintOver" and sp.mode == "recover")
    check("no new Sprint until the bar is empty", not E.canSprint(sp) and tap(sp, 3, 150) ~= "sprint" and sp.mode == "recover")
    check("but Pushing is fine", E.press(sp, "forward") == "push" and sp.mode == "push")
    check("W never starts a Sprint", (function()
        local w = E.new()
        ride(w, "gallop", 1000)
        for _ = 1, 5 do E.press(w, "forward"); ride(w, "gallop", 100) end
        return w.mode == "push"
    end)())
    ride(sp, "canter", 30000)
    ride(sp, "gallop", 100)
    check("an empty bar allows a Sprint again", E.canSprint(sp) and tap(sp, 3, 150) == "sprint")
    local ramp = E.new()
    ramp.mode, ramp.tapAt = "sprint", 0
    local first = E.rate(ramp, "gallop", 50, 50)
    ramp.sprintMs = 6000
    check("a Sprint fills the bar slowly at first, then ever faster", E.rate(ramp, "gallop", 50, 50) > first * 3)
    local pushRate = E.new()
    pushRate.mode, pushRate.value = "push", 40
    check("a Sprint starts no faster than Pushing near the top", first < E.rate(pushRate, "gallop", 50) * 1.5)
    local function sprintFill(gap)
        local f = E.new()
        f.mode, f.value, f.tapAt = "sprint", 40, 0
        local t = 0
        while f.value < E.LINE and t < 60000 do
            E.sprintTap(f)
            ride(f, "gallop", gap)
            t = t + gap
        end
        return t / 1000
    end
    local quickFill, slowFill = sprintFill(150), sprintFill(450)
    print(string.format("info: Sprint from 40%% to the line: quick taps %.1f s, slow taps %.1f s", quickFill, slowFill))
    check("a Sprint from 40% reaches the line in a few seconds, sooner with slow taps",
        slowFill < quickFill and quickFill < 9 and slowFill > 2.5, string.format("quick taps %.1f s, slow taps %.1f s", quickFill, slowFill))
    local function sprintRise(gap, after)
        local s2 = E.new()
        ride(s2, "gallop", 100)
        tap(s2, 3, 100)
        local t = 0
        while t < after do
            s2.value = 0
            ride(s2, "gallop", gap)
            E.sprintTap(s2)
            t = t + gap
        end
        return E.rate(s2, "gallop", 50, 50)
    end
    check("quick taps slow the Sprint's rise", sprintRise(150, 1000) < sprintRise(400, 1000) * 0.7)
    check("but only for so long", near(sprintRise(150, 11000), sprintRise(400, 11000), 1e-9))
    check("Speed doesn't change how fast a Sprint tires the horse", (function()
        local a, b = E.new(), E.new()
        a.mode, b.mode = "sprint", "sprint"
        return E.rate(a, "gallop", 50, 90) == E.rate(b, "gallop", 50, 10)
    end)())

    local last = E.new()
    last.mode, last.value = "push", 95
    E.sprintTap(last)
    ride(last, "gallop", 100)
    E.sprintTap(last)
    ride(last, "gallop", 100)
    E.sprintTap(last)
    for _ = 1, 30 do
        ride(last, "gallop", 100)
        E.sprintTap(last)
    end
    check("a Sprint goes past the Fatigued line without blowing", last.mode == "sprint" and last.value > E.LINE and last.lock == nil)
    check("the marker runs on into the Fatigued section", E.marker(last, "gallop") > E.BAR.line)
    events = ride(last, "gallop", 1000)
    check("a Sprint that ends past the line leaves the horse exhausted", events[1] == "spent" and last.lock == "spent"
        and E.forcedGait(last) == "canter")
    local fresh = E.new()
    fresh.lock, fresh.value = "blown", last.value
    check("an exhausted horse recovers much more slowly while past the line", -E.rate(last, "canter") < -E.rate(fresh, "canter") * 0.3)
    check("slower gaits still help an exhausted horse", -E.rate(last, "trot") > -E.rate(last, "canter"))
    local under = E.new()
    under.lock, under.value = "spent", 60
    check("once back under the line it recovers at the normal rate", near(E.rate(under, "canter"), E.rate(fresh, "canter")))
    local recovering = E.new()
    recovering.mode, recovering.value = "recover", 60
    check("dropping to a canter brings the bar down much faster than Recovering", -E.rate(fresh, "canter") > -E.rate(recovering, "gallop") * 2)
    local gasp = E.new()
    gasp.mode, gasp.value, gasp.tapAt = "sprint", E.EXERTION_MAX - 0.01, 0
    events = ride(gasp, "gallop", 50)
    check("the last gasp ends at the end of the bar", events[1] == "spent" and gasp.lock == "spent")
    local dropOut = E.new()
    dropOut.mode, dropOut.value, dropOut.tapAt = "sprint", 110, 0
    E.press(dropOut, "back")
    check("easing off a Sprint past the line exhausts the horse too", dropOut.lock == "spent")

    -- The bar.
    local m = E.new()
    check("an empty bar sits on the gait's line", E.marker(m, "walk") == E.BAR.walk and E.marker(m, "canter") == E.BAR.canter
        and E.marker(m, "gallop") == E.BAR.canter and E.marker(m, "reverse") == 0)
    m.value = 50
    check("exertion runs along the gallop section", near(E.marker(m, "walk"), (E.BAR.canter + E.BAR.line) / 2))
    m.value = E.LINE
    check("the Fatigued line is the end of the gallop section", near(E.marker(m, "gallop"), E.BAR.line))
    check("the state names the pace, the lock or the gait", E.state(E.new(), "trot") == "trot" and E.state(blown, "canter") ~= nil
        and E.state(sp, "gallop") == "sprint")

    -- A rider who pushes, eases off before the line and pushes again keeps a fast average for
    -- five minutes without blowing; one who only pushes blows.
    local function gallopFor(policy, stamina)
        local g, t, share, blownAt = E.new(), 0, 0, nil
        E.step(g, "gallop", 50, stamina)
        while t < 300000 do
            local key = policy(g)
            if key ~= nil then E.press(g, key) end
            local gait = g.lock ~= nil and "canter" or "gallop"
            if E.step(g, gait, 50, stamina) == "blown" and blownAt == nil then blownAt = t end
            share = share + (g.lock ~= nil and 0.5 or E.speedShare(g)) * 50
            t = t + 50
        end
        return share / t, blownAt
    end
    local skilled, skilledBlown = gallopFor(function(g)
        if g.mode == "push" and g.value >= 90 then return "back" end
        if g.mode == "recover" and g.value <= 50 then return "forward" end
    end, 50)
    local reckless, recklessBlown = gallopFor(function() return nil end, 50)
    check("pushing and recovering in turn never blows and keeps up the pace", skilledBlown == nil and skilled > 0.83,
        string.format("average %.2f of the gallop", skilled))
    check("pushing flat out blows, and is slower in the end", recklessBlown ~= nil and reckless < skilled,
        string.format("average %.2f, blown at %s ms", reckless, tostring(recklessBlown)))
    print(string.format("info: five minutes at a gallop: push 90/recover 50 %.2f of top speed, flat out %.2f", skilled, reckless))

    local resting = E.new()
    resting.value, resting.mode = 60, "push"
    E.rest(resting, 60000)
    check("time out of the saddle rests the horse", resting.value == 0 and resting.mode == nil)
end

-- GALLOP TRAINING: speed banked from Sprints, stamina at a live multiplier (EqTraining).
do
    local E, T = EqExertion, EqTraining
    check("a Sprint's speed multiplier is 2x half way to the line and nearly 10x at it",
        math.abs(T.sprintMultiplier(50) - 2) < 1e-6 and T.sprintMultiplier(99.9) > 9.9 and T.sprintMultiplier(20) < 1.3)
    check("a Sprint that ends at or past the line is worth only 1x", T.sprintMultiplier(E.LINE) == 1 and T.sprintMultiplier(80, true) == 1)

    -- Gallop under a policy (rider's key for the frame, from the sheet), returning the sheet.
    local function gallop(policy, ms, worn)
        local sheet = T.newSheet()
        local ex = sheet.exertion
        local banked, blown, multMs = {}, false, 0
        for _ = 1, ms / 50 do
            local key = policy(ex, sheet)
            if key == "sprint" then
                for _ = 1, E.SPRINT_TAPS do E.sprintTap(ex) end
            elseif key ~= nil then
                E.press(ex, key)
            end
            if ex.mode == "sprint" and ex.clock - ex.tapAt > 150 then E.sprintTap(ex) end
            local gait = ex.lock ~= nil and "canter" or "gallop"
            if E.step(ex, gait, 50) == "blown" then blown = true end
            local mult = T.speedStep(sheet, 50, worn)
            if mult ~= nil then table.insert(banked, mult) end
            T.staminaStep(sheet, 50, worn)
            multMs = multMs + sheet.stamina.mult * 50
        end
        sheet.banked, sheet.blown, sheet.averageMult = banked, blown, multMs / ms
        return sheet
    end
    local function sprintTo(stop)
        return function(ex)
            if ex.mode == "push" and E.canSprint(ex) then return "sprint" end
            if ex.mode == "sprint" and ex.value >= stop then return "back" end
        end
    end
    local high, half = gallop(sprintTo(95), 20000), gallop(sprintTo(50), 20000)
    check("a Sprint banks speed when it ends, more for one taken higher",
        #high.banked >= 1 and high.banked[1] > 7 and #half.banked >= 1 and half.banked[1] < 2.5
        and high.focused.speed > half.focused.speed * 3,
        string.format("x%.1f %.3f vs x%.1f %.3f", high.banked[1] or 0, high.focused.speed, half.banked[1] or 0, half.focused.speed))
    local over = gallop(sprintTo(115), 20000)
    check("a Sprint past the line banks only 1x", over.banked[1] == 1 and over.exertion.lock == "spent")
    local tooTired = gallop(sprintTo(95), 20000, true)
    check("a worn-out horse's Sprints bank nothing", tooTired.focused.speed == 0)
    local filled = T.newSheet()
    filled.exertion.mode, filled.exertion.value, filled.exertion.tapAt = "sprint", 90, 0
    T.speedStep(filled, 3000, false)
    local plain = filled.focused.speed
    local fillMult = T.speedStep(filled, 50, true)
    local paid = filled.focused.speed
    T.speedStep(filled, 3000, true)
    filled.exertion.mode = "recover"
    check("a riding bar that fills mid-Sprint pays the Sprint out at once, then nothing more",
        fillMult ~= nil and fillMult > 5 and paid > plain * 5 and filled.focused.speed == paid
        and T.speedStep(filled, 50, true) == nil and not filled.sprint.cashed,
        string.format("x%s %.4f -> %.4f -> %.4f", tostring(fillMult), plain, paid, filled.focused.speed))
    local dropped = T.newSheet()
    dropped.exertion.mode, dropped.exertion.value, dropped.exertion.tapAt = "sprint", 70, 0
    T.speedStep(dropped, 3000, false)
    check("dropping out of a Sprint to a canter ends and banks it",
        E.step(dropped.exertion, "canter", 50) == "sprintOver" and T.speedStep(dropped, 50, false) ~= nil and dropped.focused.speed > 0)

    -- Stamina: turn the bar round inside the band, which hops between the top and bottom thirds.
    local realRandom = T.paceRandom
    T.paceRandom = function() return 0.5 end
    local function turner(margin)
        return function(ex, sheet)
            local st = sheet.stamina
            if st.from == nil then return nil end
            local target = (st.from + st.to) / 2 + margin
            if ex.mode == "push" and st.side == "high" and ex.value >= target then return "back" end
            if ex.mode == "recover" and st.side == "low" and ex.value <= target then return "forward" end
        end
    end
    local skilled = gallop(turner(0), 150000)
    local early = gallop(function(ex, sheet)
        local st = sheet.stamina
        if ex.mode == "push" and st.side == "high" and ex.value >= st.from - 5 then return "back" end
        if ex.mode == "recover" and st.side == "low" and ex.value <= st.to + 5 then return "forward" end
    end, 150000)
    local middle = gallop(function(ex)
        if ex.mode == "push" and ex.value >= 52 then return "back" end
        if ex.mode == "recover" and ex.value <= 48 then return "forward" end
    end, 150000)
    local flatOut = gallop(function() return nil end, 150000)
    check("turning round inside the band builds the stamina multiplier to x5 without Fatigued",
        not skilled.blown and skilled.stamina.mult == T.STAMINA_MULT_MAX and skilled.averageMult > 2.5,
        string.format("x%.1f now, x%.2f average", skilled.stamina.mult, skilled.averageMult))
    check("switching before the band keeps the multiplier at x1", early.stamina.mult == 1 and early.averageMult < 1.1,
        string.format("x%.2f average", early.averageMult))
    check("jiggling the bar in the middle earns nothing extra", middle.averageMult < 1.1,
        string.format("x%.2f average", middle.averageMult))
    check("Fatigued drops the multiplier to x1 and stops stamina training",
        flatOut.blown and flatOut.focused.stamina < skilled.focused.stamina * 0.6)
    check("good stamina riding fills most of a day's effort in a riding bar of gallop",
        skilled.focused.stamina > 1.2, string.format("%.2f in 150 s", skilled.focused.stamina))
    local band = T.newSheet()
    band.exertion.mode, band.exertion.value = "push", 10
    T.staminaStep(band, 50, false)
    local st = band.stamina
    local wide = st.to - st.from
    check("a gallop starts with a full-width band in the top third",
        st.side == "high" and st.from >= T.PACE_HIGH[1][1] and math.abs(wide - T.PACE_WIDTH[1]) < 1e-6)
    band.exertion.value = st.from + 1
    band.exertion.mode = "recover"
    local hit = T.staminaStep(band, 50, false)
    check("turning round inside the band raises the multiplier and moves the band to the bottom third, narrower",
        hit == "hit" and st.mult == 1 + T.PACE_STEP and st.side == "low" and st.to <= T.PACE_LOW[2][2] and st.to - st.from < wide)
    band.exertion.value = st.from - 1
    local past = T.staminaStep(band, 50, false)
    check("recovering past the bottom band drops to x1 and puts a full band in the top third",
        past == "past" and st.mult == 1 and st.side == "high" and math.abs(st.to - st.from - T.PACE_WIDTH[1]) < 1e-6)
    local eased = T.newSheet()
    eased.exertion.mode, eased.exertion.value = "push", 50
    T.staminaStep(eased, 50, false)
    local plainPush = E.rate(eased.exertion, "gallop", 50)
    local est = eased.stamina
    eased.exertion.value, eased.exertion.mode = (est.from + est.to) / 2, "recover"
    check("no help before a hit", eased.exertion.pushShare == 1)
    T.staminaStep(eased, 50, false)
    local plainRecover = -E.rate({ mode = "recover", value = 50 }, "gallop", 50)
    local fastRecover = -E.rate({ mode = "recover", value = 50, recoverShare = eased.exertion.recoverShare }, "gallop", 50)
    eased.exertion.value, eased.exertion.mode = (est.from + est.to) / 2, "push"
    T.staminaStep(eased, 50, false)
    local slowPush = E.rate({ mode = "push", value = 50, pushShare = eased.exertion.pushShare }, "gallop", 50)
    check("a hit at the top speeds Recovering, a hit at the bottom slows Pushing",
        fastRecover > plainRecover * 1.25 and slowPush < plainPush * 0.95 and est.mult == 1 + 2 * T.PACE_STEP,
        string.format("%.2f vs %.2f, %.2f vs %.2f", fastRecover, plainRecover, slowPush, plainPush))
    local lowHigh = T.paceRange("low", 5)
    check("the bands sit higher at a higher multiplier", lowHigh > T.PACE_LOW[1][2] and T.paceRange("high", 5) > T.PACE_HIGH[1][1])
    local cantered = T.newSheet()
    cantered.stamina.mult = 4
    local canterNews = T.staminaStep(cantered, 50, false)
    check("dropping to a canter loses the stamina multiplier at once", cantered.stamina.mult == 1 and canterNews == "lost")
    local earlySheet = T.newSheet()
    earlySheet.exertion.mode, earlySheet.exertion.value = "push", 30
    T.staminaStep(earlySheet, 50, false)
    earlySheet.exertion.mode = "recover"
    check("turning round before the band is too early", T.staminaStep(earlySheet, 50, false) == "early" and earlySheet.stamina.side == "low")
    T.paceRandom = realRandom
    local blownSheet = T.newSheet()
    blownSheet.exertion.lock, blownSheet.exertion.value, blownSheet.stamina.mult = "blown", 60, 4
    T.staminaStep(blownSheet, 1000, false)
    check("while Fatigued there is no multiplier and no stamina training",
        blownSheet.stamina.mult == 1 and blownSheet.focused.stamina == 0)
    print(string.format("info: stamina over 150 s: band turns x%.2f avg (%.2f effort), middle x%.2f, early x%.2f, flat out %.2f effort; speed Sprint to 95%% x%.1f %.3f",
        skilled.averageMult, skilled.focused.stamina, middle.averageMult, early.averageMult, flatOut.focused.stamina,
        high.banked[1] or 0, high.focused.speed))
    do
        -- Riding that earns nothing costs a quarter of the bar; steady focused work the full rate.
        local easy = EqTraining.newSheet()
        local share
        for _ = 1, 600 do share = EqTraining.workStep(easy, 100) end
        check("an easy ride costs a quarter of the riding bar", math.abs(share - EqTraining.CRUISE_BAR_SHARE) < 1e-9)
        local busy = EqTraining.newSheet()
        for _ = 1, 600 do
            busy.focused.stamina = busy.focused.stamina + 0.015 * 0.1
            share = EqTraining.workStep(busy, 100)
        end
        check("good focused work costs the full riding bar", math.abs(share - 1) < 1e-6, string.format("got %.3f", share))
        -- Two clear jumps keep it above the easy rate for a while, then it fades.
        local jumps = EqTraining.newSheet()
        EqTraining.workStep(jumps, 100)
        EqTraining.clearJump(jumps, false)
        EqTraining.clearJump(jumps, false)
        local after = EqTraining.workStep(jumps, 100)
        for _ = 1, 1200 do share = EqTraining.workStep(jumps, 100) end
        check("jumps lift the riding cost, then it fades", after > 0.3 and share < 0.26,
            string.format("after %.3f, later %.3f", after, share))
        -- A test of figures costs more of the bar from the start and trains temperament faster.
        local tested = EqTraining.newSheet()
        tested.routine.active, tested.routine.kind, tested.routine.mult = true, "path", 3
        check("a dressage test costs TEST_BAR_SHARE of the bar however low the work",
            EqTraining.barShare(tested, EqTraining.CRUISE_BAR_SHARE) == EqTraining.TEST_BAR_SHARE
            and EqTraining.barShare(easy, EqTraining.CRUISE_BAR_SHARE) == EqTraining.CRUISE_BAR_SHARE)
        local markers = EqTraining.newSheet()
        markers.routine.active, markers.routine.kind, markers.routine.mult = true, "markers", 3
        EqTraining.routineTrain(tested, false, 1000)
        EqTraining.routineTrain(markers, false, 1000)
        check("a dressage test trains temperament TEST_TEMPERAMENT_FACTOR times as fast as the markers",
            math.abs(tested.focused.temperament - markers.focused.temperament * EqTraining.TEST_TEMPERAMENT_FACTOR) < 1e-12
            and markers.focused.temperament > 0)
        local sheet = EqTraining.newSheet()
        EqTraining.addRiding(sheet, "canter", 1000, 0.25)
        check("easy riding counts less towards the player's share", sheet.ms.canter == 250)
    end
end

local helped = EqTraining.helperEffort(100, 0, false)
check("helpers give a tiny general effort", helped.speed == EqTraining.HELPER_EFFORT and helped.agility == EqTraining.HELPER_EFFORT)
check("riding the player did is not credited to helpers", EqTraining.helperEffort(100, 100, false).speed == 0)
check("grooming adds temperament", EqTraining.helperEffort(0, 0, true).temperament > 0)

-- Helpers alone stop at HELPER_CAP of the ceiling; the player's riding takes it the rest of the way.
local staffHorse = horse("showJumping", 10)
for _ = 1, 400 do
    EqTraining.applyDay(staffHorse, cap70, { riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1 })
end
check("helpers stop at their cap", staffHorse.trained.agility <= 70 * EqTraining.HELPER_CAP + 1e-6
    and staffHorse.trained.agility > 70 * EqTraining.HELPER_CAP - 2, string.format("got %.2f", staffHorse.trained.agility))
for _ = 1, 400 do
    local sheet = ridden("canter", 100000)
    sheet.focused.agility = 1
    EqTraining.applyDay(staffHorse, cap70, { sheet = sheet, riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1 })
end
check("the player's riding reaches the ceiling", staffHorse.trained.agility > 69.5, string.format("got %.2f", staffHorse.trained.agility))

-- Hired staff: a groom and a show jumping trainer on one horse.
do
    local function member(id, job, level, worksOn)
        local skills = {}
        for _, skill in ipairs(EqStaff.SKILLS) do skills[skill] = 10 end
        for _, skill in ipairs(EqStaff.JOBS[job].main) do skills[skill] = level end
        return { id = id, name = job .. id, job = job, grade = 2, skills = skills, wage = 1000,
            worksOn = worksOn or { kind = EqStaff.WORKS_GENERAL } }  -- an old save's shape, read as every horse
    end
    local star = { id = "S", role = "showJumping" }
    local other = { id = "O", role = "dressage" }
    local onStar = { kind = EqStaff.WORKS_HORSE, id = "S" }
    local pair = { member(1, "groom", 55, onStar), member(2, "showJumping", 55, onStar) }
    local horses = { star, other }
    local counts = EqStaff.targetCounts(pair, horses)
    local work = EqStaff.workOn(pair, star, counts)
    check("a targeted trainer gives its stats half its skill", math.abs(work.agility[2].effort - 0.275) < 1e-9
        or math.abs(work.agility[1].effort - 0.275) < 1e-9)
    local general = EqStaff.workOn(pair, other, counts)
    check("other horses get the general share", math.abs(general.agility[1].effort + general.agility[2].effort
        - (0.275 + 0.35 * 0.55) * EqStaff.GENERAL_SHARE) < 1e-9)
    check("stacking: best full, second at 40%", math.abs(EqStaff.stack({ 0.1, 0.3, 0.2 }) - (0.3 + 0.4 * 0.2 + 0.1 * 0.1)) < 1e-9)
    local byRole = { member(3, "groom", 60, { kind = EqStaff.WORKS_ROLE, role = "showJumping" }) }
    local many = {}
    for i = 1, 8 do table.insert(many, { id = "H" .. i, role = "showJumping" }) end
    table.insert(many, { id = "R", role = "showJumping", retired = true })
    local roleCounts = EqStaff.targetCounts(byRole, many)
    check("a role group covers that role's horses, not retired ones", roleCounts[3] == 8)
    local shared = EqStaff.workOn(byRole, many[1], roleCounts)
    check("past 4 horses the work is shared", math.abs(shared.speed[1].effort - 0.35 * 0.6 * 0.5) < 1e-9)
    check("a member's cap follows their skill", math.abs(select(2, EqStaff.memberEffort(byRole[1], "speed", true, 1))
        - (EqStaff.CAP_BASE + EqStaff.CAP_SKILL * 0.6)) < 1e-9)

    -- Two years with an Experienced pair beat helpers alone, and riding on top beats both.
    local function run(staffWork, ride)
        local h = horse("showJumping", 10)
        for _ = 1, 24 * 4 do
            local sheet = nil
            if ride then
                sheet = ridden("canter", 30000)
                sheet.focused.agility = 1.5
            end
            EqTraining.applyDay(h, cap70, { sheet = sheet, riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 0.25,
                staff = staffWork })
        end
        return h.trained.agility
    end
    local alone, staffed, ridingOnly, both = run(nil, false), run(work, false), run(nil, true), run(work, true)
    check("an Experienced pair trains well past the helpers", staffed > alone + 10, string.format("%.1f vs %.1f", staffed, alone))
    check("riding with staff beats riding alone", both > ridingOnly, string.format("%.1f vs %.1f", both, ridingOnly))
    print(string.format("info: 2 years agility from 10 (ceiling 70): helpers %.1f, Experienced pair %.1f, riding %.1f, riding + pair %.1f",
        alone, staffed, ridingOnly, both))

    -- Candidates, wages, the one-vet rule and cleaning.
    local rng = EqRandom.new("staff test")
    local candidates, grades, jobs = {}, {}, {}
    local nextId = EqStaff.refreshCandidates(candidates, 1, rng, 1, true)
    check("six candidates on offer", #candidates == EqStaff.CANDIDATES and nextId == EqStaff.CANDIDATES + 1)
    for i = 1, 2000 do
        local c = EqStaff.roll(rng, i, 1)
        grades[c.grade] = (grades[c.grade] or 0) + 1
        jobs[c.job] = (jobs[c.job] or 0) + 1
        for _, skill in ipairs(EqStaff.SKILLS) do
            if c.skills[skill] < 0 or c.skills[skill] > 100 then check("skills stay 0-100", false, skill) end
        end
        if c.wage <= 0 then check("wages are positive", false, tostring(c.wage)) end
        local scale = EqStaff.scaleOf(c.job)
        if c.job == "groom" then
            for _, skill in ipairs(EqStaff.SKILLS) do
                if c.skills[skill] > 60 then check("a groom's skills stay at 60 or below", false, skill .. " " .. c.skills[skill]) end
            end
        end
        if c.grade == 4 then
            local stars = 0
            for _, skill in ipairs(EqStaff.JOBS[c.job].main) do
                if c.skills[skill] >= 90 * scale then stars = stars + 1 end
                if c.skills[skill] < 80 * scale - 0.5 then check("legendary main skills stay 80 and up", false, skill) end
            end
            if stars ~= 1 then check("a legendary has exactly one main skill at 90+", false, c.job .. " " .. stars) end
        end
    end
    check("juniors are the most common grade", grades[1] > 1000 and grades[1] > grades[2] and grades[2] > grades[3])
    check("every job turns up", jobs.groom ~= nil and jobs.vet ~= nil and jobs.broker ~= nil and jobs.racing ~= nil)
    local legend = { stamina = 54, speed = 54, agility = 54, temperament = 54 }
    local junior = { stamina = 21, speed = 21, agility = 21, temperament = 21 }
    check("a legendary groom costs far more than a junior", EqStaff.wageFor("groom", 4, legend, 0, 0)
        > 4 * EqStaff.wageFor("groom", 1, junior, 0, 0))
    check("a groom's wage reads skills at the groom's scale", EqStaff.wageFor("groom", 1, junior, 0, 0) == 200,
        tostring(EqStaff.wageFor("groom", 1, junior, 0, 0)))
    local oldGroom = { job = "groom", skills = { stamina = 50, speed = 40, veterinary = 10 } }
    EqStaff.rescale(oldGroom, 1)
    check("an old save's groom is scaled down once", oldGroom.skills.stamina == 30 and oldGroom.skills.speed == 24
        and oldGroom.skills.veterinary == 6)
    EqStaff.rescale(oldGroom, EqStaff.scaleOf("groom"))
    check("a groom saved at today's scale stays", oldGroom.skills.stamina == 30)
    local oldTrainer = { job = "racing", skills = { speed = 50 } }
    EqStaff.rescale(oldTrainer, 1)
    check("trainers keep their skills", oldTrainer.skills.speed == 50)
    check("names have a last initial", string.match(candidates[1].name, "^%a+ %u%.$") ~= nil, candidates[1].name)
    check("a junior groom is cheap", EqStaff.wageFor("groom", 1, junior, 0, 0)
        <= 200)

    -- The mix on offer: 2-3 grooms, 2-3 trainers of different events, at most one vet and broker.
    local mixOk, passiveSeen = true, 0
    for trial = 1, 200 do
        local offer = {}
        EqStaff.refreshCandidates(offer, trial, rng, 1, true)
        local count, grooms, trainers = {}, 0, 0
        for _, c in ipairs(offer) do
            count[c.job] = (count[c.job] or 0) + 1
            if c.job == "groom" then grooms = grooms + 1 end
            if EqStaff.JOBS[c.job].event ~= nil then trainers = trainers + 1 end
        end
        if grooms < 2 or grooms > 3 or trainers < 2 or trainers > 3 or (count.vet or 0) > 1 or (count.broker or 0) > 1 then
            mixOk = false
        end
        for _, event in ipairs(EqStaff.EVENTS) do
            if (count[event] or 0) > 1 then mixOk = false end
        end
        if count.vet or count.broker then passiveSeen = passiveSeen + 1 end
    end
    check("candidates come in a good mix", mixOk)
    check("a vet or broker is on offer now and then", passiveSeen > 40 and passiveSeen < 160, tostring(passiveSeen))
    local people = { member(1, "racing", 30), member(2, "groom", 40), member(3, "racing", 60), member(4, "vet", 50) }
    people[3].grade = 3
    EqStaff.sortPeople(people)
    check("people sort by job, then grade", people[1].job == "groom" and people[2].id == 3 and people[3].id == 1
        and people[4].job == "vet")
    check("a broker buys cheaper and sells dearer", EqStaff.dealFactor(1, false) < 1 and EqStaff.dealFactor(1, true) > 1
        and EqStaff.dealFactor(0, true) == 1)
    local vet = member(9, "vet", 70)
    check("only one vet", not EqStaff.canHire({ vet }, member(10, "vet", 80)) and EqStaff.canHire({ vet }, member(11, "groom", 50)))
    check("a vet's skill stacks with others'", EqStaff.strength({ vet, member(12, "groom", 50) }, "veterinary") > 0.7)
    local firstLeaves = candidates[1].leavesAt
    check("candidates stay a day or two, leaving on an 8-hour step", firstLeaves % 8 == 0
        and firstLeaves >= 24 and firstLeaves <= 1 + 48)
    check("hours left", EqStaff.hoursLeft(candidates[1], firstLeaves - 5) == 5)
    local staggered = {}
    for _, c in ipairs(candidates) do table.insert(staggered, c) end
    local maxSeen, arrivals = 0, 0
    for hour = 2, 200 do
        local ids = {}
        for _, c in ipairs(staggered) do ids[c.id] = true end
        nextId = EqStaff.refreshCandidates(staggered, hour, rng, nextId, false)
        local new = 0
        for _, c in ipairs(staggered) do if not ids[c.id] then new = new + 1 end end
        maxSeen = math.max(maxSeen, new)
        arrivals = arrivals + new
        if #staggered > EqStaff.CANDIDATES then maxSeen = 99 end
    end
    check("new candidates arrive a few at a time", maxSeen >= 1 and maxSeen <= EqStaff.CANDIDATES and arrivals > 10,
        string.format("%d, %d", maxSeen, arrivals))
    local before = #staggered
    local snapshot = {}
    for _, c in ipairs(staggered) do snapshot[c.id] = true end
    for hour = 201, 207 do nextId = EqStaff.refreshCandidates(staggered, hour, rng, nextId, false) end
    local same = #staggered == before
    for _, c in ipairs(staggered) do same = same and snapshot[c.id] == true end
    check("nobody comes or goes between 8-hour steps", same)
    local stale = { { id = 1, job = "groom" } }
    EqStaff.refreshCandidates(stale, 100, rng, 2, false)
    check("old saves get a fresh window", stale[1].leavesAt ~= nil and stale[1].leavesAt > 100)
    local yard = {}
    for i = 1, 12 do table.insert(yard, { id = "Y" .. i, role = "balanced" }) end
    yard[12].role = "racing"
    local grooms = { member(20, "groom", 40, { kind = EqStaff.WORKS_ROLE, role = "racing" }) }
    local clean = EqStaff.toClean(grooms, yard)
    check("a groom cleans 8 horses, theirs first", #clean == EqStaff.CLEAN_PER_GROOM and clean[1].id == "Y12")
    check("no grooms, no cleaning", #EqStaff.toClean({ vet }, yard) == 0)
    -- Works on: stables, roles or chosen horses, and switching staff off.
    local barn = { { id = "a", name = "Ace", role = "racing", stable = "barn" },
        { id = "b", name = "Bella", role = "racing", stable = "yard" },
        { id = "c", name = "Cody", role = "dressage", stable = "barn" },
        { id = "r", name = "Old", role = "racing", stable = "barn", retired = true } }
    local counts = EqStaff.roleCounts(barn, { "barn" })
    check("role counts follow the stables, not retired horses", counts.racing == 1 and counts.dressage == 1)
    check("role counts in every stable", EqStaff.roleCounts(barn, nil).racing == 2)
    local listed = EqStaff.horsesIn(barn, { "yard" })
    check("the horse list follows the stables", #listed == 1 and listed[1].name == "Bella")
    local inBarn = member(40, "groom", 50, { mode = EqStaff.WORKS_ROLE, stables = { "barn" }, roles = { "racing" } })
    check("a stable and role pick", EqStaff.targets(inBarn, barn[1]) and not EqStaff.targets(inBarn, barn[2])
        and not EqStaff.targets(inBarn, barn[3]) and not EqStaff.targets(inBarn, barn[4]))
    local everyone = member(41, "groom", 50, EqStaff.defaultWorks())
    check("by default staff work on every horse but the retired", EqStaff.targets(everyone, barn[2])
        and not EqStaff.targets(everyone, barn[4]))
    local picked = member(42, "groom", 50, { mode = EqStaff.WORKS_HORSE, horses = { "b", "r" } })
    check("chosen horses, retired too", EqStaff.targets(picked, barn[2]) and EqStaff.targets(picked, barn[4])
        and not EqStaff.targets(picked, barn[1]))
    check("old saves' Works on still read", EqStaff.normalizeWorks({ kind = EqStaff.WORKS_ROLE, role = "racing" }).roles[1] == "racing"
        and EqStaff.normalizeWorks({ kind = EqStaff.WORKS_GENERAL }).roles == nil)
    local off = member(43, "groom", 50)
    off.enabled = false
    check("a disabled member does no work", not EqStaff.targets(off, barn[1])
        and #EqStaff.workOn({ off }, barn[1], {}).speed == 0 and #EqStaff.toClean({ off }, barn) == 0)
    check("a disabled member is paid half", EqStaff.dailyWages({ off, member(44, "groom", 50) }) == 1500)
    local vet = { job = "vet", wage = 600 }
    check("a vet's wage is per day on one-day months", EqStaff.wageOf(vet, 1) == 600)
    check("a vet's wage is spread over a 28-day month", EqStaff.wageOf(vet, 28) == 20)
    check("a cheap broker still costs something", EqStaff.wageOf({ job = "broker", wage = 20 }, 28) == 5)
    check("a groom's wage is not spread", EqStaff.wageOf({ job = "groom", wage = 200 }, 28) == 200)
    check("daily wages spread a disabled vet too", EqStaff.dailyWages({ { job = "vet", wage = 600, enabled = false } }, 3) == 100)
    -- Portraits: mostly a face for the name, 10% any face.
    local faceRng = EqRandom.new("faces")
    local maleOk, femaleFaces, total = 0, {}, 0
    local maleSet = {}
    for _, f in ipairs(EqStaff.FACES.male) do maleSet[f] = true end
    for _, f in ipairs(EqStaff.FACES.either) do maleSet[f] = true end
    for _ = 1, 2000 do
        local f = EqStaff.rollFace(faceRng, "male")
        if maleSet[f] then maleOk = maleOk + 1 end
        femaleFaces[EqStaff.rollFace(faceRng, "female")] = true
    end
    for _ in pairs(femaleFaces) do total = total + 1 end
    check("men mostly get men's or either faces", maleOk > 1850 and maleOk < 2000, tostring(maleOk))
    check("every face turns up", total == EqStaff.FACE_COUNT)
    local count = #EqStaff.FACES.male + #EqStaff.FACES.either + #EqStaff.FACES.female
    check("the face groups cover the sheet once", count == EqStaff.FACE_COUNT)
    check("names know their gender", EqStaffNames.genderOf("Amara K.") == "female" and EqStaffNames.genderOf("Liam T.") == "male")
    local oldMember = { id = 77, name = "Liam T." }
    check("people from before portraits get a steady face", EqStaff.faceOf(oldMember) == EqStaff.faceOf({ id = 77, name = "Liam T." }))
    check("skill words", EqStaff.level(95).word == 6 and EqStaff.level(0).word == 1 and EqStaff.level(59).word == 3)
    check("best skills first", EqStaff.bestSkills(member(30, "racing", 70), 2)[1] == "racing")

    -- Vet and broker.
    local function near(a, b) return math.abs(a - b) < 1e-9 end
    check("no vet changes nothing", EqStaff.injuryFactor(0) == 1 and EqStaff.careFactor(0) == 1)
    check("a full vet cuts injuries and care", near(EqStaff.injuryFactor(1), 1 - EqStaff.VET_INJURY)
        and near(EqStaff.careFactor(1), 1 - EqStaff.VET_CARE))
    check("a cheaper fee with a vet", EqInjury.fee(4000, false, 0.65) == 2600 and EqInjury.fee(4000, true, 0.5) == 800)
    local said, real = { stamina = 80, speed = 40, agility = 60, temperament = 60 },
        { stamina = 60, speed = 60, agility = 60, temperament = 60 }
    check("no broker shows the dealer's view", EqStaff.brokerView(said, real, 0) == said)
    local read = EqStaff.brokerView(said, real, 1)
    check("a broker reads closer to the truth", read.stamina == 66 and read.speed == 54 and read.agility == 60,
        string.format("stamina %.1f speed %.1f", read.stamina, read.speed))
    check("a broker brings the reveal sooner", EqStaff.revealMonths(3, 0) == 3 and EqStaff.revealMonths(3, 1) == 1
        and EqStaff.revealMonths(1, 1) == 1)

    -- Event bonuses.
    check("races use racing", EqStaff.eventSkills({ name = "raceLong", racing = true })[1] == "racing")
    check("eventing uses its phases", #EqStaff.eventSkills({ name = "eventing",
        phases = { "dressage", "showJumping", "crossCountry" } }) == 3)
    check("show jumping uses its own", EqStaff.eventSkills({ name = "showJumping" })[1] == "showJumping")
    local jumpWeights = { stamina = 1, speed = 1, agility = 3, temperament = 2 }
    local coach = member(40, "showJumping", 100, onStar)
    local bonus = EqStaff.eventBonus({ coach }, star, EqStaff.targetCounts({ coach }, horses), { "showJumping" }, jumpWeights)
    check("a top trainer gives full points to the main stat", near(bonus.agility, EqStaff.EVENT_POINTS)
        and near(bonus.stamina, EqStaff.EVENT_POINTS / 3))
    local elsewhere = EqStaff.eventBonus({ coach }, other, EqStaff.targetCounts({ coach }, horses), { "showJumping" }, jumpWeights)
    check("other horses get the general share", near(elsewhere.agility, EqStaff.EVENT_POINTS * EqStaff.GENERAL_SHARE))
    local groom = member(41, "groom", 100, onStar)
    local groomOnly = EqStaff.eventBonus({ groom }, star, EqStaff.targetCounts({ groom }, horses), { "showJumping" }, jumpWeights)
    check("a groom coaches by their off-job skill", near(groomOnly.agility, EqStaff.EVENT_POINTS * 0.1))
    local vet = member(43, "vet", 100)
    local vetBonus = EqStaff.eventBonus({ vet }, star, EqStaff.targetCounts({ vet }, horses), { "showJumping" }, jumpWeights)
    check("a vet coaches every horse at the general share",
        near(vetBonus.agility, EqStaff.EVENT_POINTS * 0.1 * EqStaff.GENERAL_SHARE))
    local vetWork = EqStaff.workOn({ vet }, star, EqStaff.targetCounts({ vet }, horses))
    check("a vet trains every horse at the general share", #vetWork.stamina == 1 and not vetWork.stamina[1].targeted
        and near(vetWork.stamina[1].effort, EqStaff.GROOM_SHARE * 0.1 * EqStaff.GENERAL_SHARE))
    local twice = EqStaff.eventBonus({ coach, member(42, "showJumping", 100, onStar) }, star,
        EqStaff.targetCounts({ coach }, horses), { "showJumping" }, jumpWeights)
    check("a second trainer adds less", twice.agility > bonus.agility and twice.agility < 1.5 * bonus.agility)
    local mixed = EqStaff.mixForm({ stamina = 8, speed = 0, agility = 8, temperament = 2 }, bonus)
    check("form and bonus mix, bigger in full", near(mixed.agility, 8 + 0.5 * EqStaff.EVENT_POINTS)
        and near(mixed.speed, bonus.speed))
    local capped = EqStaff.mixForm({ stamina = 10, speed = 10, agility = 10, temperament = 10 }, bonus)
    check("form stays under its cap", capped.agility == EqStaff.FORM_CAP)
end

-- The same months give the same result whatever the days per month.
local short, long = horse("balanced", 10), horse("balanced", 10)
for _ = 1, 12 do EqTraining.applyDay(short, cap70, { riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1 }) end
for _ = 1, 12 * 28 do EqTraining.applyDay(long, cap70, { riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1 / 28 }) end
check("days per month does not change the yearly gain", math.abs(short.trained.stamina - long.trained.stamina) < 2.5,
    string.format("1 day/month %.1f, 28 days/month %.1f", short.trained.stamina, long.trained.stamina))

-- Fading.
local idle = horse("balanced", 60)
EqTraining.applyDay(idle, cap70, { riding = 0, dirt = 50, ageMonths = 60, timeAdjustment = 1 })
check("one idle day is forgiven", idle.trained.stamina == 60)
for _ = 1, 40 do EqTraining.applyDay(idle, cap70, { riding = 0, dirt = 50, ageMonths = 60, timeAdjustment = 1 }) end
check("an idle horse fades to half its ceiling", math.abs(idle.trained.stamina - 35) < 1e-6, string.format("got %.2f", idle.trained.stamina))
local green = horse("balanced", 20)
for _ = 1, 10 do EqTraining.applyDay(green, cap70, { riding = 0, dirt = 50, ageMonths = 60, timeAdjustment = 1 }) end
check("fading never raises a horse to the floor", green.trained.stamina == 20)

local veteran = horse("balanced", 60)
for _ = 1, 12 do EqTraining.applyDay(veteran, cap70, { riding = 100, dirt = 50, ageMonths = 200, timeAdjustment = 1 }) end
check("a veteran in work still declines", veteran.trained.speed < 60, string.format("got %.2f", veteran.trained.speed))

-- COMPETITIONS

local config = EqEventConfig.read(TestXML.load("data/events.xml"))
check("events.xml has the seven disciplines", #config.disciplines == 7)
check("events.xml has five tiers with training first", #config.tiers == 5 and config.tiers[1].name == "training")
check("events.xml has five conditions", #config.goings == 5)
check("steeplechase is drawn rarely", config.disciplineByName.steeplechase.chance < 0.3
    and config.disciplineByName.showJumping.chance == 1)
do
    local counts = {}
    for seed = 1, 200 do
        local schedule = EqCompetition.drawSchedule(config, EqRandom.new("rare " .. seed), EqCompetition.KIND_ROUND, true)
        for _, event in ipairs(schedule) do counts[event.discipline] = (counts[event.discipline] or 0) + 1 end
    end
    print(string.format("info: 200 round draws: %d steeplechases vs %d show jumping", counts.steeplechase or 0, counts.showJumping or 0))
    check("steeplechases are far rarer than show jumping", (counts.steeplechase or 0) * 4 < (counts.showJumping or 1))

do
    check("events.xml has four venue regions", #config.regions == 4)
    local regions, venues, unnamed, named = {}, {}, 0, 0
    for seed = 1, 300 do
        for _, event in ipairs(EqCompetition.drawSchedule(config, EqRandom.new("venue " .. seed), EqCompetition.KIND_MONTH, true)) do
            if event.venue ~= nil then
                named = named + 1
                regions[event.region] = (regions[event.region] or 0) + 1
                venues[event.venue] = true
            else
                unnamed = unnamed + 1
            end
        end
    end
    local regionCount, venueCount = 0, 0
    for _ in pairs(regions) do regionCount = regionCount + 1 end
    for _ in pairs(venues) do venueCount = venueCount + 1 end
    print(string.format("info: %d named monthly events across %d regions and %d venues", named, regionCount, venueCount))
    check("every monthly event has a venue", named > 0 and unnamed == 0)
    check("every region hosts events", regionCount == 4)
    local listed = 0
    for _, region in ipairs(config.regions) do listed = listed + #region.venues end
    check("every venue is used", venueCount == listed, string.format("%d of %d", venueCount, listed))
    for _, event in ipairs(EqCompetition.drawSchedule(config, EqRandom.new("round 3"), EqCompetition.KIND_ROUND, true)) do
        check("everyday events have no venue", event.venue == nil)
    end
end

do
    local d = function(a, b) return EqCompetition.distanceBetween(config, a, b) end
    check("same region is local", d("europe", "europe") == "local")
    check("North America to Europe is near, both ways", d("northAmerica", "europe") == "near" and d("europe", "northAmerica") == "near")
    check("North America to South America is near", d("southAmerica", "northAmerica") == "near")
    check("Europe to South America is far", d("europe", "southAmerica") == "far")
    check("Asia and Oceania is far from everywhere", d("asiaOceania", "europe") == "far" and d("northAmerica", "asiaOceania") == "far")
    check("far costs more than near", config.distances.far.factor > config.distances.near.factor
        and config.distances.far.quarantine > config.distances.near.quarantine)

    for _, home in ipairs({ "northAmerica", "southAmerica", "europe", "asiaOceania" }) do
        local byDistance, total = {}, 0
        for seed = 1, 300 do
            for _, event in ipairs(EqCompetition.drawSchedule(config, EqRandom.new("trip " .. seed), EqCompetition.KIND_MONTH, true, home)) do
                local distance = d(home, event.region)
                byDistance[distance] = (byDistance[distance] or 0) + 1
                total = total + 1
            end
        end
        local l, n, f = byDistance["local"] or 0, byDistance.near or 0, byDistance.far or 0
        print(string.format("info: home %s: %d named events, local %.0f%%, near %.0f%%, far %.0f%%", home, total,
            100 * l / total, 100 * n / total, 100 * f / total))
        check("home " .. home .. ": local events most common", l > n and l > f)
        check("home " .. home .. ": far trips rarest", f < l and (n == 0 or f < n))
    end
end
end

-- Success and training words on the Events tab
do
    local event = { discipline = "dressage", tier = "novice", prize = 2000 }
    local line = {}
    local last = -1
    local rising = true
    for _, rating in ipairs({ 25, 35, 42, 48, 55 }) do
        local chance = EqCompetition.podiumChance(event, config, rating, 1, 0, EqRandom.new("odds " .. rating))
        if chance < last then rising = false end
        last = chance
        table.insert(line, string.format("%d: %.2f %s", rating, chance, EqCompetition.successBand(chance)))
    end
    print("info: Novice podium chance by rating -> " .. table.concat(line, ", "))
    check("podium chance rises with rating", rising)
    check("a weak horse is a long shot", EqCompetition.successBand(
        EqCompetition.podiumChance(event, config, 25, 1, 0, EqRandom.new("odds weak"))) == "longShot")
    check("a strong horse is the favourite", EqCompetition.successBand(
        EqCompetition.podiumChance(event, config, 58, 1, 0, EqRandom.new("odds strong"))) == "favourite")
    check("elimination risk lowers the chance", EqCompetition.podiumChance(event, config, 48, 1, 0.5, EqRandom.new("x"))
        < EqCompetition.podiumChance(event, config, 48, 1, 0, EqRandom.new("x")))

    local ceilings = { stamina = 60, speed = 60, agility = 60, temperament = 60 }
    local weights = config.disciplineByName.dressage.weights
    local green = { stamina = 10, speed = 10, agility = 10, temperament = 10 }
    local schooled = { stamina = 56, speed = 56, agility = 56, temperament = 56 }
    local _, greenBand = EqTraining.boostBenefit(green, ceilings, weights, 24)
    local _, schooledBand = EqTraining.boostBenefit(schooled, ceilings, weights, 30)
    check("a green two-year-old gets a high training benefit", greenBand == "high")
    check("a horse at staff level gets none", schooledBand == "none")
    local full = EqTraining.boostBenefit(green, ceilings, weights, 60, 1)
    local novice = EqTraining.boostBenefit(green, ceilings, weights, 60, config.tierByName.novice.trainingBoost)
    local older = EqTraining.boostBenefit(green, ceilings, weights, 160, config.tierByName.novice.trainingBoost)
    check("a Novice event teaches less than a young horse class, but something", novice > 0 and novice < full)
    check("a Novice event teaches an older horse less", older < novice)
end

local jumping = config.disciplineByName.showJumping
local eventing = config.disciplineByName.eventing
local specialist = { stamina = 40, speed = 50, agility = 95, temperament = 85 }
local allRounder = { stamina = 72, speed = 72, agility = 72, temperament = 72 }
check("a specialist beats an all-rounder at its discipline",
    EqCompetition.rating(specialist, jumping) > EqCompetition.rating(allRounder, jumping))
check("an all-rounder beats a specialist at eventing",
    EqCompetition.rating(allRounder, eventing) > EqCompetition.rating(specialist, eventing),
    string.format("all-rounder %.1f specialist %.1f", EqCompetition.rating(allRounder, eventing), EqCompetition.rating(specialist, eventing)))
check("dressage ignores speed", EqCompetition.rating({ stamina = 0, speed = 0, agility = 60, temperament = 60 }, config.disciplineByName.dressage) == 60)

local sprinter = { stamina = 50, speed = 90, agility = 30, temperament = 30 }
local race = config.disciplineByName.raceShort
local firm, soft = config.goings[1], config.goings[3]
check("firm going suits a fast horse", EqCompetition.rating(sprinter, race, firm) > EqCompetition.rating(sprinter, race, soft))
check("going does not change arena events", EqCompetition.rating(specialist, jumping, firm) == EqCompetition.rating(specialist, jumping, soft))

check("condition is 1 for a fit, healthy horse", EqCompetition.condition(100, 100) == 1)
check("an unfit horse is held back", EqCompetition.condition(0, 100) == 0.75)

local training, novice = config.tierByName.training, config.tierByName.novice
withMaturing("realistic", function()
    check("two-year-olds can enter Training Events", EqCompetition.canEnter(training, 26, 20))
    check("three-year-olds cannot", not EqCompetition.canEnter(training, 40, 20))
    local okYoung, whyYoung = EqCompetition.canEnter(novice, 30, 20)
    check("two-year-olds cannot enter Novice", not okYoung and whyYoung == "tooYoung")
end)
withMaturing("accelerated", function()
    local _, whyFoal = EqCompetition.canEnter(training, 11, 20)
    check("accelerated: training events from 1 year", EqCompetition.canEnter(training, 12, 20) and whyFoal == "tooYoung")
    local _, whyOld = EqCompetition.canEnter(training, 24, 20)
    check("accelerated: training events until 2 years", EqCompetition.canEnter(training, 23, 20) and whyOld == "tooOld")
    local okYoung, whyYoung = EqCompetition.canEnter(novice, 23, 20)
    check("accelerated: Novice from 2 years", EqCompetition.canEnter(novice, 24, 20) and not okYoung and whyYoung == "tooYoung")
    local minAge, maxAge = EqFoals.tierAges(training)
    check("accelerated: training tier shows 12-23 months", minAge == 12 and maxAge == 23)
end)
local okHigh, whyHigh = EqCompetition.canEnter(novice, 60, 70)
check("strong horses cannot farm Novice", not okHigh and whyHigh == "ratingHigh")

local rounds, monthly, empty, racing, monthlyInRound = 0, 0, 0, 0, 0
local disciplinesSeen = {}
for round = 1, 200 do
    local events = EqCompetition.drawSchedule(config, EqRandom.new("round " .. round), EqCompetition.KIND_ROUND, false)
    rounds = rounds + #events
    local perDiscipline = {}
    for _, event in ipairs(events) do
        perDiscipline[event.discipline] = (perDiscipline[event.discipline] or 0) + 1
        if config.disciplineByName[event.discipline].racing then racing = racing + 1 end
        if config.tierByName[event.tier].monthly then monthlyInRound = monthlyInRound + 1 end
    end
    if (perDiscipline.dressage or 0) == 0 then empty = empty + 1 end
    for name in pairs(perDiscipline) do disciplinesSeen[name] = true end
    monthly = monthly + #EqCompetition.drawSchedule(config, EqRandom.new("month " .. round), EqCompetition.KIND_MONTH, true)
end
check("racing off means no races", racing == 0)
check("round draws hold no monthly tiers", monthlyInRound == 0)
check("a round draws 3 to 8 events by default", rounds / 200 >= 3 and rounds / 200 <= 8, string.format("%.1f per round", rounds / 200))
check("some rounds have no dressage at all", empty > 0 and empty < 100, empty .. " of 200")
print(string.format("info: %.1f round events and %.1f monthly events per draw; dressage missing in %d of 200 rounds",
    rounds / 200, monthly / 200, empty))

do
    local sizes, outside, enterableShort, monthlyCounts = {}, 0, 0, {}
    local onlyNovice = function(_, tierName) return tierName == "novice" end
    for round = 1, 300 do
        local count = EqCompetition.drawCount(EqRandom.new("count " .. round), 3, 8)
        sizes[count] = (sizes[count] or 0) + 1
        if count < 3 or count > 8 then outside = outside + 1 end
        local events = EqCompetition.drawSchedule(config, EqRandom.new("enter " .. round), EqCompetition.KIND_ROUND, true, nil,
            { count = count, enterable = onlyNovice })
        local novices = 0
        for _, event in ipairs(events) do if event.tier == "novice" then novices = novices + 1 end end
        if novices < math.ceil(#events / 2) then enterableShort = enterableShort + 1 end
        local monthly = #EqCompetition.drawSchedule(config, EqRandom.new("monthly " .. round), EqCompetition.KIND_MONTH, true)
        monthlyCounts[monthly] = (monthlyCounts[monthly] or 0) + 1
    end
    local spread = 0
    for _ in pairs(sizes) do spread = spread + 1 end
    check("event counts stay in the range", outside == 0)
    check("event counts vary across the whole range", spread == 6, spread .. " sizes")
    check("at least half of a draw is enterable", enterableShort == 0, enterableShort .. " short draws")
    check("monthly draws hold 1 or 2 events", (monthlyCounts[1] or 0) > 0 and (monthlyCounts[2] or 0) > 0
        and (monthlyCounts[1] or 0) + (monthlyCounts[2] or 0) == 300)
    local noTraining, trainingShort = 0, 0
    for round = 1, 300 do
        local count = EqCompetition.drawCount(EqRandom.new("count " .. round), 1, 8)
        local enterable = round % 2 == 0 and onlyNovice or nil
        local trainings = 0
        for _, event in ipairs(EqCompetition.drawSchedule(config, EqRandom.new("training " .. round), EqCompetition.KIND_ROUND,
            round % 3 ~= 0, nil, { count = count, enterable = enterable })) do
            if event.tier == "training" then trainings = trainings + 1 end
        end
        if trainings == 0 then noTraining = noTraining + 1 end
        if enterable ~= nil and count >= 3 and trainings == 0 then trainingShort = trainingShort + 1 end
    end
    check("every round draw holds a Training Event", noTraining == 0, noTraining .. " draws without one")
    check("the Training Event fits beside the enterable half", trainingShort == 0)
    local none = EqCompetition.drawSchedule(config, EqRandom.new("nobody"), EqCompetition.KIND_ROUND, true, nil,
        { count = 5, enterable = function() return false end })
    check("a draw still fills when no horse can enter anything", #none == 5)
end

local sameDraw = EqCompetition.drawSchedule(config, EqRandom.new("round 7"), EqCompetition.KIND_ROUND, true)
local sameAgain = EqCompetition.drawSchedule(config, EqRandom.new("round 7"), EqCompetition.KIND_ROUND, true)
check("a round draws the same events from the same seed", #sameDraw == #sameAgain and sameDraw[1].fee == sameAgain[1].fee)

-- Event experience: grows with starts, adds to the rating, fades when not kept up.
local function experienceOf(values)
    local record = { experience = {} }
    for name, value in pairs(values) do record.experience[name] = { value = value, idle = 0 } end
    return record
end
local dressageHorse = { experience = nil }
for _ = 1, 10 do EqExperience.addStart(dressageHorse, config.disciplineByName.dressage) end
local xp10 = EqExperience.get(dressageHorse, "dressage")
check("ten starts take experience about half way", xp10 > 40 and xp10 < 60, string.format("%.1f", xp10))
for _ = 1, 200 do EqExperience.addStart(dressageHorse, config.disciplineByName.dressage) end
check("experience never passes the maximum", EqExperience.get(dressageHorse, "dressage") <= EqExperience.MAX)
check("dressage teaches a little eventing", EqExperience.get(dressageHorse, "eventing") > 0
    and EqExperience.get(dressageHorse, "eventing") < EqExperience.get(dressageHorse, "dressage"))
check("full experience adds the whole bonus", math.abs(EqExperience.ratingBonus(experienceOf({ dressage = 100 }), "dressage")
    - EqExperience.RATING_BONUS) < 1e-9)
check("no experience adds nothing", EqExperience.ratingBonus({}, "dressage") == 0)

local fading = experienceOf({ dressage = 80 })
for _ = 1, EqExperience.FADE_GRACE_MONTHS do EqExperience.monthlyFade(fading) end
check("experience holds through the grace months", EqExperience.get(fading, "dressage") == 80)
for _ = 1, 9 do EqExperience.monthlyFade(fading) end
local afterYear = EqExperience.get(fading, "dressage")
check("a year without dressage fades it slowly", afterYear > 40 and afterYear < 60, string.format("%.1f", afterYear))
EqExperience.addStart(fading, config.disciplineByName.dressage)
EqExperience.monthlyFade(fading)
check("a start restarts the grace months", EqExperience.get(fading, "dressage") > afterYear)

local function specialtyOf(values)
    return (EqExperience.specialty(experienceOf(values), config.disciplines))
end
check("no experience, no specialty", specialtyOf({}) == "none")
check("a little experience is not a specialty", specialtyOf({ dressage = 5 }) == "none")
check("one clear best is the specialty", specialtyOf({ dressage = 60, showJumping = 30 }) == "one")
local _, names = EqExperience.specialty(experienceOf({ dressage = 30, showJumping = 60 }), config.disciplines)
check("the specialty names the best", names[1] == "showJumping")
check("two close make a pair", specialtyOf({ dressage = 60, showJumping = 55 }) == "pair")
check("jumping, dressage and cross country close make an eventer",
    specialtyOf({ dressage = 60, showJumping = 55, crossCountry = 58, eventing = 50 }) == "eventer")
check("eventing alone makes an eventer", specialtyOf({ eventing = 60, raceShort = 20 }) == "eventer")
check("eventing with a phase makes an eventer", specialtyOf({ eventing = 60, dressage = 55 }) == "eventer")
check("cross country alone stays itself", specialtyOf({ crossCountry = 60 }) == "one")
check("eventing beside a race is a pair", specialtyOf({ eventing = 60, raceLong = 55 }) == "pair")
check("close races make a racehorse", specialtyOf({ raceShort = 60, raceLong = 55, steeplechase = 50 }) == "racehorse")
check("three unrelated close make an all-rounder", specialtyOf({ dressage = 60, raceShort = 55, crossCountry = 58 }) == "allRounder")

-- Experience is saved with the horse.
local function memoryXML()
    local values = {}
    local store = {}
    function store:setString(path, v) values[path] = v end
    store.setFloat, store.setInt, store.setBool = store.setString, store.setString, store.setString
    function store:getString(path, default) local v = values[path]; if v == nil then return default end return v end
    function store:getFloat(path, default) local v = values[path]; if v == nil then return default end return tonumber(v) end
    store.getInt = store.getFloat
    function store:getBool(path, default) local v = values[path]; if v == nil then return default end return v == true end
    function store:hasProperty(path)
        for key in pairs(values) do
            if key == path or key:sub(1, #path + 1) == path .. "#" or key:sub(1, #path + 1) == path .. "." then return true end
        end
        return false
    end
    return store
end
local saved = EqHorseRecord.new("DE 1 7")
EqExperience.addStart(saved, config.disciplineByName.eventing)
local xml = memoryXML()
saved:saveToXMLFile(xml, "horse")
local loaded = EqHorseRecord.loadFromXMLFile(xml, "horse")
check("experience survives a save", math.abs(EqExperience.get(loaded, "eventing") - EqExperience.get(saved, "eventing")) < 1e-9
    and math.abs(EqExperience.get(loaded, "dressage") - EqExperience.get(saved, "dressage")) < 1e-9)
check("an old save loads with no experience", EqHorseRecord.loadFromXMLFile((function()
    local x = memoryXML(); EqHorseRecord.new("DE 1 8"):saveToXMLFile(x, "h"); return x end)(), "h").experience == nil)

-- Show jumping courses recorded by riding through the jumps (EqCourse).
;(function()
    local rec = EqCourse.newRecording(0, 0, 0)
    -- A straight: points every POINT_SPACING[1] metres after the first.
    for z = 0.5, 40, 0.5 do EqCourse.recordStep(rec, 0, 0, z) end
    check("a straight drops few points", #rec.points >= 4 and #rec.points <= 7, tostring(#rec.points))
    local straight = #rec.points
    -- A tight circle (radius 4 m) drops far more per metre.
    for i = 1, 60 do
        local a = i / 60 * math.pi * 2
        EqCourse.recordStep(rec, 4 - 4 * math.cos(a), 0, 40 + 4 * math.sin(a))
    end
    check("a tight turn drops many points", #rec.points - straight >= 12, tostring(#rec.points - straight))
    check("course length follows the path", rec.length > 60 and rec.length < 70, string.format("%.1f", rec.length))

    -- A jump from (-2, 0) to (2, 0).
    check("crossing a jump between its ends passes it", EqCourse.crossSide(-2, 0, 2, 0, 0, 1, 0.2, -0.5) ~= nil)
    check("crossing the other way is the other side",
        EqCourse.crossSide(-2, 0, 2, 0, 1, -1, 1, 0.5) == -EqCourse.crossSide(-2, 0, 2, 0, 0, 1, 0.2, -0.5))
    check("going round the end of a jump is no pass", EqCourse.crossSide(-2, 0, 2, 0, 4, 1, 4, -1) == nil)
    check("just past an end still counts", EqCourse.crossSide(-2, 0, 2, 0, 2.5, 1, 2.5, -1) ~= nil)
    check("staying on one side is no pass", EqCourse.crossSide(-2, 0, 2, 0, 0, 1, 0, 0.2) == nil)
    check("a jump far away in one frame is no pass", EqCourse.crossSide(-2, 0, 2, 0, 0, 5, 0, -5) == nil)
    check("a jump at an angle works too", EqCourse.crossSide(0, 0, 3, 3, 2, 0, 0, 2) ~= nil)

    local jumpA, jumpB = { x = 10, z = 10, ry = 0 }, { x = 30, z = 10, ry = 1.57 }
    check("first fence is number 1", EqCourse.addJump(rec, jumpA, 1, 1000) == 1)
    check("wobbling back over it counts once", EqCourse.addJump(rec, jumpA, -1, 2000) == nil)
    check("too few fences are not saved", select(2, EqCourse.finish(rec, "Course 1")) == "jumps")
    check("second fence is number 2", EqCourse.addJump(rec, jumpB, 1, 3000) == 2)
    check("the same fence later in the course counts again", EqCourse.addJump(rec, jumpA, 1, 20000) == 3)
    EqCourse.reset()
    local course = EqCourse.finish(rec, EqCourse.nextName())
    check("a course with fences is saved", course ~= nil and #course.jumps == 3 and course.name == "Course 1")
    EqCourse.add(course)
    check("names don't repeat", EqCourse.nextName() == "Course 2")
    check("nearest finds a course close by", EqCourse.nearest(1, 20, 10) == course)
    check("nearest ignores a course far away", EqCourse.nearest(500, 500, 40) == nil)
    local line = EqCourse.smooth(course.points)
    check("the drawn line runs through the ends", #line > #course.points
        and math.abs(line[1].z - course.points[1].z) < 1e-6 and math.abs(line[#line].z - course.points[#course.points].z) < 1e-6)

    -- Rewind: back to the nearest point, dropping later points and fences.
    local again = EqCourse.newRecording(0, 0, 0)
    for z = 1, 30 do EqCourse.recordStep(again, 0, 0, z) end
    EqCourse.addJump(again, jumpA, 1, 1000)
    EqCourse.recordStep(again, 0, 0, 31, true)
    for z = 32, 60 do EqCourse.recordStep(again, 0, 0, z) end
    EqCourse.addJump(again, jumpB, 1, 9000)
    EqCourse.recordStep(again, 0, 0, 61, true)
    local index, away = EqCourse.nearestPoint(again, 2, 40)
    check("nearest point is found", math.abs(again.points[index].z - 40) <= 5 and away < 6)
    EqCourse.rewind(again, index)
    check("rewind drops later points", again.points[#again.points].z <= 45 and #again.jumps == 1)
    check("rewind keeps the length right", math.abs(again.length - EqCourse.pathLength(again.points)) < 1e-6)
    local before = #again.points
    EqCourse.recordStep(again, 3, 0, again.points[#again.points].z + 1)
    check("no point right after a rewind, even on a turn", #again.points == before)
    EqCourse.recordStep(again, 6, 0, again.points[#again.points].z + 2)
    check("the first point after a rewind comes a few metres on", #again.points == before + 1)
    local labels = EqCourse.labels({ { x = 1, z = 1 }, { x = 9, z = 9 }, { x = 1, z = 1 } })
    check("a jump ridden twice gets one label", #labels == 2 and labels[1].text == "1, 3" and labels[2].text == "2")
    EqCourse.rewind(again, 1)
    check("rewind to the start drops every fence", #again.points == 1 and #again.jumps == 0 and again.length == 0)

    local store = memoryXML()
    EqCourse.saveToXMLFile(store, "c")
    EqCourse.loadFromXMLFile(store, "c")
    local back = EqCourse.list[1]
    check("a course survives a save", #EqCourse.list == 1 and back.name == "Course 1" and #back.jumps == 3
        and #back.points == #course.points and math.abs(back.length - course.length) < 1 and back.jumps[2].side == 1
        and math.abs(back.jumps[2].ry - 1.57) < 0.01)
    check("fence points survive a save", back.jumps[1].pointIndex ~= nil and back.jumps[1].pointIndex == course.jumps[1].pointIndex)
    local edit = EqCourse.editRecording(back)
    check("editing starts from the saved course", #edit.points == #back.points and #edit.jumps == 3 and edit.rewound)
    edit.points[1].x = 999
    check("editing does not change the saved course until saved", back.points[1].x ~= 999)
    EqCourse.replace(1, EqCourse.finish(edit, back.name))
    check("a saved edit replaces the course", #EqCourse.list == 1 and EqCourse.list[1].points[1].x == 999)
    local xc = EqCourse.finish(EqCourse.editRecording(EqCourse.list[1]), "Cross Country 1")
    xc.kind = EqCourse.CROSS_COUNTRY
    EqCourse.add(xc)
    local kinds = memoryXML()
    EqCourse.saveToXMLFile(kinds, "c")
    EqCourse.loadFromXMLFile(kinds, "c")
    check("a course keeps its kind through a save", EqCourse.list[1].kind == EqCourse.SHOW_JUMPING
        and EqCourse.list[2].kind == EqCourse.CROSS_COUNTRY)
    check("editing keeps the kind", EqCourse.finish(EqCourse.editRecording(EqCourse.list[2]), "x").kind == EqCourse.CROSS_COUNTRY)
    check("a cross country course gets less time over the same route",
        EqShowJumping.timeAllowed(EqCourse.list[2]) <= EqShowJumping.timeAllowed(EqCourse.list[1]))
    EqCourse.loadFromXMLFile(nil, "c")
    check("a new game has no courses", #EqCourse.list == 0)
end)()

-- Which course a round or a key belongs to (James, 2026-10-29: a big cross country course
-- next door hid "New show jumping course" and cut into rounds).
;(function()
    local function line(x0, kind)
        local points = {}
        for z = 28, 120, 2 do points[#points + 1] = { x = x0, y = 0, z = z } end
        local function fence(z) return { x = x0, z = z, pointIndex = (z - 28) / 2 + 1, ax = x0 - 2, az = z, bx = x0 + 2, bz = z } end
        return { name = kind, points = points, jumps = { fence(40), fence(70) }, length = 120, kind = kind }
    end
    local saved = EqCourse.list
    local sj, xc = line(0, EqCourse.SHOW_JUMPING), line(30, EqCourse.CROSS_COUNTRY)
    EqCourse.list = { sj, xc }
    check("each course key only looks at its own kind", EqCourse.nearest(28, 50, 40, EqCourse.SHOW_JUMPING) == sj
        and EqCourse.nearest(28, 50, 40) == xc and EqCourse.nearest(2, 50, 40, EqCourse.CROSS_COUNTRY) == xc)
    check("no course of a kind nearby is nil", EqCourse.nearest(-60, 50, 40, EqCourse.CROSS_COUNTRY) == nil)
    local course, d = EqShowJumping.nearestStart(EqCourse.list, 25, 27, 60)
    check("a round is offered on the course whose start line is nearest", course == xc and math.abs(d - math.sqrt(26)) < 1e-6)
    check("the middle of a course is not near its start", EqShowJumping.nearestStart(EqCourse.list, 0, 110, 60) == nil)
    check("a course too short for a round offers none", EqShowJumping.nearestStart({ { points = sj.points, jumps = { sj.jumps[1] } } }, 0, 27, 60) == nil)
    check("the countdown waits until the horse is right at the start", EqShowJumping.READY_RADIUS <= 4)
    EqCourse.list = saved
end)()

-- A timed show jumping round over a course (EqShowJumping).
;(function()
    local points = {}
    -- Recorded from z = 28 (where the rider pressed the key) to z = 82 (where it was saved).
    for z = 28, 82, 2 do points[#points + 1] = { x = 0, y = 0, z = z } end
    local function fence(z)
        return { x = 0, z = z, ry = 0, side = -1, pointIndex = (z - 28) / 2 + 1, ax = -2, az = z, bx = 2, bz = z }
    end
    local course = { name = "Course 1", points = points, jumps = { fence(40), fence(70) }, length = 120 }
    local round = EqShowJumping.newRound(course)
    check("the start line stands where recording began", math.abs(round.start.z - 28) < 1e-6 and round.start.ax < round.start.bx)
    check("the finish line stands where the course was saved", math.abs(round.finish.z - 82) < 1e-6)
    -- James, 2026-11-02: a start 12 m before fence 1 sat 5 m ahead of where he started.
    local far = { points = {}, jumps = {} }
    for k = 0, 50 do far.points[#far.points + 1] = { x = 0, y = 0, z = k } end
    far.jumps = { fence(40), fence(45) }
    far.jumps[1].pointIndex, far.jumps[2].pointIndex = 41, 46
    local farStart, farFrom = EqShowJumping.startFromPath(far)
    local farFinish = EqShowJumping.finishFromPath(far)
    check("a start recorded 40 m out stays 40 m out", math.abs(farStart.z) < 1e-6 and farFrom == 1)
    check("a finish saved 5 m past the last fence stays there", math.abs(farFinish.z - 50) < 1e-6)
    local close = { points = {}, jumps = {} }
    for k = 0, 20 do close.points[#close.points + 1] = { x = 0, y = 0, z = k } end
    close.jumps = { fence(1), fence(19) }
    close.jumps[1].pointIndex, close.jumps[2].pointIndex = 2, 20
    local closeStart, _, before = EqShowJumping.startFromPath(close)
    local closeFinish, _, after = EqShowJumping.finishFromPath(close)
    check("a start recorded on top of fence 1 stands LINE_GAP before it",
        math.abs(closeStart.z - (1 - EqShowJumping.LINE_GAP)) < 1e-6 and math.abs(before - 2) < 1e-6 and closeStart.ax < closeStart.bx)
    check("a finish saved on the last fence stands LINE_GAP after it",
        math.abs(closeFinish.z - (19 + EqShowJumping.LINE_GAP)) < 1e-6 and math.abs(after - 2) < 1e-6)
    check("the time allowed is at least the minimum", round.allowed >= EqShowJumping.MIN_TIME)

    -- Ride along x = 0 from one z to another, a frame each half metre; returns the events seen.
    -- Frames end a quarter metre off the lines, as a real horse never stops exactly on one.
    local z = 0.25
    local function ride(to, dt, extra)
        local seen = {}
        while z < to do
            local input = { px = 0, pz = z, x = 0, z = z + 0.5, dt = dt or 100 }
            if extra ~= nil then extra(input) end
            z = input.z
            local event = EqShowJumping.step(round, input)
            if event ~= nil then seen[#seen + 1] = event; seen[event] = (seen[event] or 0) + 1 end
        end
        return seen
    end
    local function wait(ms)
        local seen = {}
        for _ = 1, ms / 100 do
            local event = EqShowJumping.step(round, { px = 0, pz = z, x = 0, z = z, dt = 100 })
            if event ~= nil then seen[#seen + 1] = event; seen[event] = (seen[event] or 0) + 1 end
        end
        return seen
    end

    ride(22)
    check("6 m from the start line nothing happens yet", round.state == "approach")
    local seen = ride(25)
    check("close behind the start line the countdown starts", round.state == "countdown" and round.count == 3)
    seen = ride(30)
    check("crossing the line in the countdown is too early", seen.early == 1 and round.state == "approach")
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    seen = wait(3000)
    check("the countdown counts down to go", round.state == "go" and seen.count == 2 and seen.go == 1)
    seen = ride(39)
    check("the clock starts at the start line", seen.started == 1 and round.state == "running" and round.next == 1)
    seen = ride(41, 100, function(input) if input.z >= 40 and input.pz < 40 then input.judged = "clear" end end)
    check("fence 1 cleared", round.next == 2 and seen.rail == nil and round.faults == 0)
    seen = ride(71, 100, function(input) if input.z >= 70 and input.pz < 70 then input.judged = "knock" end end)
    check("a rail down is 4 faults", seen.rail == 1 and round.faults == 4)
    seen = ride(90)
    check("the finish line stops the clock", seen.finished == 1 and round.state == "done"
        and round.result.faults == 4 and round.result.timeFaults == 0 and not round.result.clear)
    check("a round with faults pays less than a clear", EqShowJumping.payoff(round.result) > 0
        and EqShowJumping.payoff(round.result) < EqShowJumping.payoff({ total = 0, clear = true }))
    seen = wait(EqShowJumping.REST_MS)
    check("after the result the next round can start", seen.ready == 1 and round.state == "approach")

    -- Out of order: fence 2 before fence 1.
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(29)
    round.course.jumps[1].ax, round.course.jumps[1].bx = 10, 14
    seen = ride(75)
    check("jumping the wrong fence eliminates", seen.eliminated == 1 and round.result.eliminated == "wrongCourse")
    check("an elimination pays nothing", EqShowJumping.payoff(round.result) == 0)
    round.course.jumps[1].ax, round.course.jumps[1].bx = -2, 2

    -- Refusals and time.
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(38)
    check("a crash at the next fence is a refusal", EqShowJumping.step(round, { px = 0, pz = 38, x = 0, z = 38, dt = 100, crashed = true }) == "refusal"
        and round.faults == 4)
    round.refusals = 0
    check("going past the end of the next fence is a run-out", EqShowJumping.step(round, { px = 2.3, pz = 39.75, x = 2.3, z = 40.25, dt = 100 }) == "runout"
        and round.faults == 8 and round.next == 1)
    round.faults = 4
    check("running into something else is no refusal", EqShowJumping.step(round, { px = 0, pz = 35, x = 6, z = 35, dt = 100, crashed = true }) == nil
        and round.faults == 4)
    check("a second refusal eliminates", EqShowJumping.step(round, { px = 0, pz = 38, x = 0, z = 38, dt = 100, crashed = true }) == "eliminated"
        and round.result.eliminated == "refusals")
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(30)
    ride(85, (round.allowed + 2.5) * 1000 / 110)
    check("a slow round gets time faults", round.result ~= nil and round.result.timeFaults > 0
        and round.result.timeFaults == math.ceil(round.result.seconds - round.allowed), round.result and tostring(round.result.timeFaults))
    round = EqShowJumping.newRound(course, nil, false)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    -- No judgement comes, so the last fence counts as clear after PENDING_MS.
    seen = ride(110)
    check("with no finish line the round ends after the last fence", seen.finished == 1)

    -- Our show jumps: a pole falling is the rail, once per fence (James, 2026-10-29).
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(39.5)
    check("a pole falling just before the line is a rail at that fence",
        EqShowJumping.step(round, { px = 0, pz = 39.75, x = 0, z = 39.75, dt = 100, polesDown = { { x = 0.5, z = 40.1 } } }) == "rail"
        and round.faults == 4 and round.railed[1])
    seen = ride(41, 100, function(input)
        if input.z >= 40 and input.pz < 40 then input.polesDown = { { x = -0.4, z = 40.2 }, { x = 0.4, z = 40.2 } } end
    end)
    check("more poles of the same fence add nothing", round.faults == 4 and round.next == 2)
    seen = wait(EqShowJumping.PENDING_MS + 200)
    check("a railed fence is never announced clear after", seen.fence == nil)
    seen = ride(65, 100, function(input) if input.z >= 50 and input.pz < 50 then input.polesDown = { { x = 0, z = 50 } } end end)
    check("a pole down far from any fence of the round counts nothing", round.faults == 4 and seen.rail == nil)
    seen = ride(71, 100, function(input) if input.z >= 70 and input.pz < 70 then input.judged = "knock"; input.polesDown = { { x = 0, z = 70.3 } } end end)
    check("a pole down and a knock at one fence are one rail", seen.rail == 1 and round.faults == 8)
    check("a fallen pole belongs to the nearest fence of the two", EqShowJumping.fenceOfPole(
        { course = course, next = 2, pending = { index = 1 } }, 0, 69) == 2
        and EqShowJumping.fenceOfPole({ course = course, next = 2, pending = { index = 1 } }, 0, 41) == 1)
    round = EqShowJumping.newRound(course)
    round.xc = true
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(39.5)
    check("cross country has no rails from poles", EqShowJumping.step(round, { px = 0, pz = 39.75, x = 0, z = 39.75, dt = 100,
        polesDown = { { x = 0, z = 40 } } }) == nil and round.faults == 0)

    -- A course's fences onto the jumps on the map now (a jump replaced since recording).
    local jumps = { { x = 0, z = 40, ry = 0, ax = -2, az = 40, bx = 2, bz = 40 }, { x = 0, z = 70, ry = 0, ax = -2, az = 70, bx = 2, bz = 70 } }
    local live = { { x = 1.2, z = 41.5, ry = 0.1, ax = 3.6, az = 41.6, bx = -1.2, bz = 41.4 }, { x = 30, z = 70, ax = 28, az = 70, bx = 32, bz = 70 } }
    check("a fence moves onto a jump nearby", EqCourse.refreshJumps(jumps, live, 3) == 1
        and jumps[1].x == 1.2 and jumps[1].z == 41.5 and jumps[1].ry == 0.1)
    check("its ends stay the same way round", jumps[1].ax == -1.2 and jumps[1].bx == 3.6)
    check("a fence with no jump nearby stays", jumps[2].x == 0 and jumps[2].ax == -2)
    check("a fence already on its jump does not move", EqCourse.refreshJumps(jumps, live, 3) == 0)
    -- A jump moved 4 m takes its fence, but not a jump another fence still stands on.
    jumps = { { x = 0, z = 0, ax = -2, az = 0, bx = 2, bz = 0 }, { x = 5, z = 0, ax = 3, az = 0, bx = 7, bz = 0 },
        { x = 0, z = 50, ax = -2, az = 50, bx = 2, bz = 50 }, { x = 0, z = 50, ax = -2, az = 50, bx = 2, bz = 50 } }
    live = { { x = 5, z = 0, ax = 3, az = 0, bx = 7, bz = 0 }, { x = 0, z = 54, ax = -2, az = 54, bx = 2, bz = 54 } }
    EqCourse.refreshJumps(jumps, live, 6)
    check("a fence keeps off a jump another fence stands on", jumps[1].x == 0 and jumps[2].x == 5)
    check("a jump moved 4 m takes its fence, used twice in the course", jumps[3].z == 54 and jumps[4].z == 54)
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    seen = ride(85, 10)
    check("a finish line crossed before the last fence is judged still ends the round", seen.finished == 1 and round.result.clear)
    -- Cross country: eventing rules.
    course.kind = EqCourse.CROSS_COUNTRY
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(38)
    local crash = { px = 0, pz = 38, x = 0, z = 38, dt = 100, crashed = true }
    check("a cross country refusal is 20", EqShowJumping.step(round, crash) == "refusal" and round.faults == 20 and round.represent)
    check("no second refusal until the horse backs off the fence", EqShowJumping.step(round, crash) == nil and round.faults == 20
        and EqShowJumping.step(round, { px = 0, pz = 38, x = 0, z = 37.8, dt = 100 }) == nil and EqShowJumping.step(round, crash) == nil
        and round.faults == 20)
    local backOff = { px = 0, pz = 38, x = 0, z = 37, dt = 100 }
    EqShowJumping.step(round, backOff)
    check("a second at the same fence is 40 more, not out", EqShowJumping.step(round, crash) == "refusal" and round.faults == 60)
    EqShowJumping.step(round, backOff)
    check("a third at the same fence eliminates", EqShowJumping.step(round, crash) == "eliminated")
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    seen = ride(90, 100, function(input) if input.z >= 40 and input.pz < 40 then input.judged = "knock" end end)
    check("a cross country knock is no fault", seen.rail == nil and round.result ~= nil and round.result.faults == 0)
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    ride(30)
    ride(85, (round.allowed + 5.5) * 1000 / 110)
    check("cross country time faults are 0.4 a second", round.result ~= nil and round.result.timeFaults > 0
        and math.abs(round.result.timeFaults / 0.4 - math.floor(round.result.timeFaults / 0.4 + 0.5)) < 1e-6, round.result and tostring(round.result.timeFaults))
    course.kind = nil

    course.jumps[2].side = 1
    round = EqShowJumping.newRound(course)
    z = 25.25
    EqShowJumping.step(round, { px = 0, pz = 24.75, x = 0, z = 25.25, dt = 100 })
    wait(3000)
    seen = ride(110)
    check("the next fence counts whichever way its side was recorded", seen.finished == 1 and seen.eliminated == nil)
    course.jumps[2].side = -1
end)()

-- Peak form: the month's best minigame session per stat, never stacked over days.
;(function()
    local sheet = EqTraining.newSheet()
    sheet.month = 4
    sheet.ms.gallop = 600000
    check("plain gait riding gives no peak form", not EqTraining.hasForm(EqTraining.formFrom(sheet)))
    sheet.focused.speed = EqTraining.FORM_FULL
    sheet.focused.agility = EqTraining.FORM_FULL / 2
    sheet.focused.stamina = EqTraining.FORM_FULL * 3
    local points = EqTraining.formFrom(sheet)
    check("a strong session gives full form", math.abs(points.speed - EqTraining.FORM_MAX) < 1e-9)
    check("half a session gives half", math.abs(points.agility - EqTraining.FORM_MAX / 2) < 1e-9)
    check("form never passes FORM_MAX", math.abs(points.stamina - EqTraining.FORM_MAX) < 1e-9)

    local form = EqTraining.mergeForm(nil, 4, points)
    local weaker = EqTraining.newSheet()
    weaker.month = 4
    weaker.focused.speed = EqTraining.FORM_FULL / 4
    weaker.focused.temperament = EqTraining.FORM_FULL
    form = EqTraining.mergeForm(form, 4, EqTraining.formFrom(weaker))
    check("a second day keeps each stat's best, not the sum", math.abs(form.speed - EqTraining.FORM_MAX) < 1e-9
        and math.abs(form.temperament - EqTraining.FORM_MAX) < 1e-9 and math.abs(form.agility - EqTraining.FORM_MAX / 2) < 1e-9)
    local again = EqTraining.mergeForm(form, 4, EqTraining.formFrom(sheet))
    check("riding the same session again adds nothing", math.abs(again.speed - EqTraining.FORM_MAX) < 1e-9)
    check("a new month starts afresh", EqTraining.mergeForm(form, 5, {}).speed == 0)
    check("an older month's session can't replace a newer form", EqTraining.mergeForm(form, 3, { speed = 1 }) == form)

    check("form counts in its own month", math.abs(EqTraining.formFor(form, 4).speed - EqTraining.FORM_MAX) < 1e-9)
    check("form is gone the next month", not EqTraining.hasForm(EqTraining.formFor(form, 5)))
    local today = EqTraining.newSheet()
    today.month = 5
    today.focused.agility = EqTraining.FORM_FULL
    local live = EqTraining.formFor(form, 5, today)
    check("today's riding counts before the day is applied", math.abs(live.agility - EqTraining.FORM_MAX) < 1e-9 and live.speed == 0)
    check("a sheet from another month doesn't count", not EqTraining.hasForm(EqTraining.formFor(nil, 6, today)))

    local stats = EqTraining.withForm({ stamina = 50, speed = 96, agility = 30, temperament = 0 }, { speed = 8, agility = 4 })
    check("form adds to the stats, capped at 100", stats.speed == 100 and stats.agility == 34 and stats.stamina == 50)

    local horse = EqHorseRecord.new("DE 1 9")
    horse.form = form
    local x = memoryXML()
    horse:saveToXMLFile(x, "h")
    local back = EqHorseRecord.loadFromXMLFile(x, "h")
    check("peak form survives a save", back.form ~= nil and back.form.month == 4
        and math.abs(back.form.speed - form.speed) < 1e-6 and math.abs(back.form.agility - form.agility) < 1e-6)
    check("an old save loads with no form", EqHorseRecord.loadFromXMLFile((function()
        local y = memoryXML(); EqHorseRecord.new("DE 1 10"):saveToXMLFile(y, "h"); return y end)(), "h").form == nil)
end)()

-- Event results: checks, the story lines, rivals and the results kept on a horse.
;(function()
    local sj = config.disciplineByName.showJumping
    check("show jumping has its checks", #sj.checks == 6 and sj.story == "jumping" and sj.checks[6].tag == "hardest")
    check("dressage only ends early with a refusal", config.disciplineByName.dressage.refusalsOnly
        and EqPerformance.storyKey(config.disciplineByName.dressage, { checks = {} }, true, config) == "eq_story_dressage_elimRefusal")
    check("eventing is only ended by a fall, never a refusal",
        EqPerformance.storyKey(config.disciplineByName.eventing, { phases = { { checks = { { check = { stat = "temperament", weight = 1, difficulty = 0 }, passed = false } } } } },
            true, config) == "eq_story_eventing_eliminated")
    -- In your own event a ridden phase's line comes from the ride, not the simulated checks.
    local passedAll = { { check = { stat = "agility", weight = 1, difficulty = 0 }, passed = true } }
    local function ridRun(d, sj, xc)
        return { checks = passedAll, phases = { { name = "dressage", checks = passedAll, sheet = { penalties = d, ridden = true } },
            { name = "showJumping", checks = passedAll, sheet = { penalties = sj, ridden = true } },
            { name = "crossCountry", checks = passedAll, sheet = { penalties = xc } } } }
    end
    local eventing = config.disciplineByName.eventing
    check("ridden story: clear over fences but a poor dressage says so",
        EqPerformance.storyKey(eventing, ridRun(34, 0, 0), false, config, 5, { dressage = 5 }) == "eq_story_eventing_clearFences"
        and EqPerformance.storyKey(eventing, ridRun(22, 0, 0), false, config, 1, { dressage = 1 }) == "eq_story_eventing_clean")
    check("ridden story: faults over fences are never clear", EqPerformance.storyKey(eventing, ridRun(22, 4, 0), false, config, 2, { dressage = 1 })
        == "eq_story_eventing_fenceFaults")
    local oneSj = { checks = passedAll, phases = { { name = "showJumping", checks = passedAll, sheet = { penalties = 8, ridden = true } } } }
    check("ridden story: a one-phase round with rails isn't a clear round",
        EqPerformance.storyKey(sj, oneSj, false, config, 3, { showJumping = 3 }) == "eq_story_ridden_faults"
        and EqPerformance.storyKey(eventing, { checks = passedAll, phases = { { name = "dressage", checks = passedAll, sheet = { penalties = 30 } } } },
            false, config) == "eq_story_eventing_clean")
    local race = config.disciplineByName.raceShort
    local function raceRun(passes)
        local checks = {}
        for i, c in ipairs(race.checks) do checks[i] = { check = c, passed = passes[i] } end
        return { checks = checks }
    end
    local behind = raceRun({ true, false, false, true })
    check("a placed horse that fell behind and won the sprint gets the comeback line",
        EqPerformance.storyKey(race, behind, false, config, 2) == "eq_story_race_comeback")
    check("no comeback off the podium", EqPerformance.storyKey(race, behind, false, config, 4) ~= "eq_story_race_comeback")
    check("no comeback without an early miss", EqPerformance.storyKey(race, raceRun({ true, true, true, true }), false, config, 1) == "eq_story_race_clean")
    check("no comeback when the sprint was lost", EqPerformance.storyKey(race, raceRun({ true, false, true, false }), false, config, 3) == "eq_story_race_finish")
    check("eventing runs three phases", #config.disciplineByName.eventing.phases == 3
        and config.disciplineByName.eventing.phases[1] == "dressage")
    for _, d in ipairs(config.disciplines) do
        check(d.name .. " has checks or phases", #d.checks > 0 or d.phases ~= nil)
    end

    local novice = config.tierByName.novice
    check("a check at difficulty 0 is below the weakest rival", EqPerformance.target(novice, 0) < novice.rivalMin
        and EqPerformance.target(novice, 1) < novice.rivalMax)
    check("an even match passes half the time", math.abs(EqPerformance.passChance(50, 50) - 0.5) < 1e-9)
    check("a better horse passes more", EqPerformance.passChance(60, 50) > 0.75 and EqPerformance.passChance(40, 50) < 0.25)

    local function c(stat, difficulty, weight, tag) return { stat = stat, difficulty = difficulty, weight = weight, tag = tag } end
    local course = { c("agility", 0.1, 1), c("speed", 0, 1), c("agility", 0.5, 1.5), c("temperament", 0.4, 2), c("agility", 1, 2.5, "hardest") }
    local function results(passes)
        local list = {}
        for i, check in ipairs(course) do list[i] = { check = check, passed = passes[i] } end
        return list
    end
    check("a clean run", EqPerformance.issue(results({ true, true, true, true, true })) == "clean")
    check("only the hardest fence down", EqPerformance.issue(results({ true, true, true, true, false })) == "hardest")
    check("the hardest and another fence down: several", EqPerformance.issue(results({ false, true, true, true, false })) == "agilityMany")
    check("a refusal is the biggest problem when it weighs most", EqPerformance.issue(results({ true, true, false, false, true })) == "temperament")
    check("slow round", EqPerformance.issue(results({ true, false, true, true, true })) == "speed")
    check("failing most of it is a struggle", EqPerformance.issue(results({ false, true, false, false, false })) == "struggled")
    check("eliminated with a failed temperament check is a refusal",
        EqPerformance.eliminationIssue(results({ true, true, true, false, true })) == "elimRefusal"
        and EqPerformance.eliminationIssue(results({ true, true, true, true, false })) == "eliminated")

    -- The start check: a layup unless the horse is very fractious.
    local function startRate(temperament)
        local started = 0
        for i = 1, 2000 do
            if EqPerformance.startCheck({ temperament = temperament }, 0.9, EqRandom.new("start " .. i)) then started = started + 1 end
        end
        return started / 2000
    end
    local calm, green, wild = startRate(45), startRate(20), startRate(5)
    print(string.format("info: start check pass rate at temperament 45: %.3f, 20: %.3f, 5: %.3f", calm, green, wild))
    check("an ordinary horse almost always starts", calm > 0.998)
    check("a green horse usually starts", green > 0.85 and green < 0.99)
    check("a very fractious horse often doesn't", wild < 0.5)
    local en0 = io.open("translations/translation_en.xml"):read("*a")
    local de0 = io.open("translations/translation_de.xml"):read("*a")
    local fr0 = io.open("translations/translation_fr.xml"):read("*a")
    local es0 = io.open("translations/translation_es.xml"):read("*a")
    for n = 1, EqPerformance.START_FAIL_TEXTS do
        local key = 'name="eq_scratch_fractious_' .. n .. '"'
        check("start scratch text " .. n, en0:find(key, 1, true) ~= nil and de0:find(key, 1, true) ~= nil
            and fr0:find(key, 1, true) ~= nil and es0:find(key, 1, true) ~= nil)
    end

    -- How often each line comes up for a horse in its band, and that the checks match the placing.
    local event = { discipline = "showJumping", tier = "novice", prize = 2000 }
    local stats = { stamina = 45, speed = 45, agility = 45, temperament = 45 }
    local issues, cleanPlace, struggledPlace, cleanRuns, struggledRuns = {}, 0, 0, 0, 0
    for i = 1, 1000 do
        for _, r in ipairs(EqCompetition.run(event, config, { { key = "me", rating = 45, condition = 0.95, stats = stats } }, EqRandom.new("story " .. i))) do
            if r.key == "me" then
                local issue = EqPerformance.issue(r.run.checks)
                issues[issue] = (issues[issue] or 0) + 1
                if issue == "clean" then cleanPlace, cleanRuns = cleanPlace + r.place, cleanRuns + 1 end
                if issue == "struggled" then struggledPlace, struggledRuns = struggledPlace + r.place, struggledRuns + 1 end
            end
        end
    end
    local parts = {}
    for issue, count in pairs(issues) do table.insert(parts, issue .. " " .. count) end
    table.sort(parts)
    print("info: Novice show jumping lines for a mid-band horse (of 1000): " .. table.concat(parts, ", "))
    check("a mid-band horse gets a mix of lines", (issues.clean or 0) > 50 and (issues.hardest or 0) > 30 and (issues.struggled or 0) > 10
        and (issues.temperament or 0) > 20, table.concat(parts, ", "))
    check("clear rounds place better than struggles", cleanRuns > 0 and struggledRuns > 0
        and cleanPlace / cleanRuns + 2 < struggledPlace / struggledRuns,
        string.format("%.1f vs %.1f", cleanPlace / math.max(cleanRuns, 1), struggledPlace / math.max(struggledRuns, 1)))

    -- Eventing: placed per phase, and the phases keep the eventing rating's expectation.
    local scaled = EqPerformance.scalePhases({ dressage = 70, showJumping = 50, crossCountry = 30 }, 45)
    check("phase ratings average the event rating", math.abs((scaled.dressage + scaled.showJumping + scaled.crossCountry) / 3 - 45) < 1e-9
        and scaled.dressage > scaled.crossCountry)
    local eventing = { discipline = "eventing", tier = "intermediate", going = "good", prize = 5000 }
    local ran = EqCompetition.run(eventing, config, { { key = "me", rating = 60, condition = 1, stats = stats, phaseRatings = scaled } }, EqRandom.new("eventing"))
    local mine
    for _, r in ipairs(ran) do if r.key == "me" then mine = r end end
    check("eventing places every runner in every phase", mine.phasePlaces ~= nil and mine.phasePlaces.dressage ~= nil
        and mine.phasePlaces.crossCountry ~= nil and #mine.run.phases == 3)
    -- Scored in penalties: lowest total wins, each phase placed on its own penalties.
    local ordered, phasesAdd, dressageWinner, sjClear, xcRefusals, sjRuns = true, true, true, 0, 0, 0
    local penaltyRng = EqRandom.new("penalties")
    for _ = 1, 200 do
        local field = EqCompetition.run(eventing, config, {}, penaltyRng)
        for i, runner in ipairs(field) do
            if i > 1 and runner.run.penalties < field[i - 1].run.penalties then ordered = false end
            local sum = 0
            for _, phase in ipairs(runner.run.phases) do sum = sum + phase.sheet.penalties end
            if math.abs(sum - runner.run.penalties) > 0.06 then phasesAdd = false end
            if runner.phasePlaces.dressage == 1 and runner.run.phases[1].sheet.penalties ~= EqPerformance.PHASE_SCORING.dressage.best then
                dressageWinner = false
            end
            sjRuns = sjRuns + 1
            if runner.run.phases[2].sheet.penalties == 0 then sjClear = sjClear + 1 end
            if runner.run.phases[3].sheet.refusals > 0 then xcRefusals = xcRefusals + 1 end
        end
    end
    check("eventing: fewest penalties wins", ordered)
    check("eventing: the phases add up to the total", phasesAdd)
    check("eventing: the dressage winner scores the best marks", dressageWinner)
    check("eventing: a fair share of clear show jumping rounds", sjClear / sjRuns > 0.25 and sjClear / sjRuns < 0.6,
        string.format("%.0f%%", sjClear / sjRuns * 100))
    check("eventing: cross country refusals now and then", xcRefusals / sjRuns > 0.04 and xcRefusals / sjRuns < 0.25,
        string.format("%.0f%%", xcRefusals / sjRuns * 100))
    local sheet = EqPerformance.phaseSheet("crossCountry", {}, 0.1, EqRandom.new("x"))
    check("cross country time: 0.4 a second over", sheet.time == 3.2 and sheet.penalties == 3.2, tostring(sheet.time))

    -- Every line a run can produce has its text, in English, German, French and Spanish.
    local en = io.open("translations/translation_en.xml"):read("*a")
    local de = io.open("translations/translation_de.xml"):read("*a")
    local fr = io.open("translations/translation_fr.xml"):read("*a")
    local es = io.open("translations/translation_es.xml"):read("*a")
    local seen = {}
    for _, d in ipairs(config.disciplines) do
        for _, key in ipairs(EqPerformance.storyKeys(d, config)) do
            if not seen[key] then
                seen[key] = true
                check("story text " .. key, en:find('name="' .. key .. '"', 1, true) ~= nil and de:find('name="' .. key .. '"', 1, true) ~= nil
                    and fr:find('name="' .. key .. '"', 1, true) ~= nil and es:find('name="' .. key .. '"', 1, true) ~= nil)
            end
        end
    end
    for _, key in ipairs({ "eq_story_ridden_test", "eq_story_ridden_faults", "eq_story_eventing_fenceFaults", "eq_story_eventing_clearFences" }) do
        check("ridden story text " .. key, en:find('name="' .. key .. '"', 1, true) ~= nil and de:find('name="' .. key .. '"', 1, true) ~= nil
            and fr:find('name="' .. key .. '"', 1, true) ~= nil and es:find('name="' .. key .. '"', 1, true) ~= nil)
    end
    for i = 1, 300 do
        local d = config.disciplines[(i % #config.disciplines) + 1]
        local r = EqPerformance.run(d, config, config.tierByName.intermediate, { rating = 30 + i % 50, condition = 0.9 },
            EqCompetition.LUCK_SD, EqRandom.new("keys " .. i))
        for _, eliminated in ipairs({ false, true }) do
            local key = EqPerformance.storyKey(d, r, eliminated, config)
            if not seen[key] then
                seen[key] = true
                check("rolled story text " .. key, en:find('name="' .. key .. '"', 1, true) ~= nil)
            end
        end
    end

    -- Rivals: the same save draws the same horses; the best name the top events.
    local rivals = EqRivals.generate(42, config.disciplines)
    local again = EqRivals.generate(42, config.disciplines)
    check("fifty rivals", #rivals == EqRivals.RIVAL_COUNT)
    check("a save's rivals are the same every load", rivals[1].name == again[1].name and rivals[50].levels.dressage == again[50].levels.dressage)
    check("another save gets other rivals", EqRivals.generate(7, config.disciplines)[1].name ~= rivals[1].name
        or EqRivals.generate(7, config.disciplines)[1].levels.dressage ~= rivals[1].levels.dressage)
    local names = {}
    for _, rival in ipairs(rivals) do names[rival.name] = true end
    local unique = 0
    for _ in pairs(names) do unique = unique + 1 end
    check("rival names are unique", unique == #rivals)
    local used, pickRng = {}, EqRandom.new("pick")
    local top = EqRivals.pick(rivals, "showJumping", 95, used, pickRng)
    local second = EqRivals.pick(rivals, "showJumping", 95, used, pickRng)
    check("a name is used once per event", top ~= nil and second ~= nil and top ~= second)
    local function levelOf(name)
        for _, rival in ipairs(rivals) do if rival.name == name then return rival.levels.showJumping end end
    end
    check("the picked rival is near the rating", math.abs(levelOf(EqRivals.pick(rivals, "showJumping", 40, {}, pickRng)) - 40)
        <= EqRivals.MATCH_RANGE)
    check("championship and novice podiums name different horses",
        EqRivals.pick(rivals, "showJumping", 92, {}, pickRng) ~= EqRivals.pick(rivals, "showJumping", 40, {}, pickRng))
    -- Over many Advanced show jumping podiums, a handful of names do most of the winning.
    local winners, distinct = {}, 0
    for i = 1, 200 do
        local name = EqRivals.pick(rivals, "showJumping", 80 + (i % 9), {}, EqRandom.new("winner " .. i))
        if winners[name] == nil then distinct = distinct + 1 end
        winners[name] = (winners[name] or 0) + 1
    end
    check("the same names keep turning up, but not just one", distinct >= 3 and distinct <= 20, distinct .. " winners")

    -- Story lines, with a stand-in for the game's texts.
    local savedI18n = g_i18n
    local texts = {
        eq_ord_1 = "%dst", eq_ord_2 = "%dnd", eq_ord_3 = "%drd", eq_ord_n = "%dth",
        eq_story_podium = "Winner: %s, 2nd: %s, 3rd: %s.", eq_story_winner = "Winner: %s.",
        eq_story_phaseScore = "%s: %s, %s penalties", eq_story_phaseFaults = "%s: %s, %s penalties (%s)",
        eq_story_phaseClear = "%s: %s, clear", eq_story_down1 = "1 down", eq_story_downN = "%d down",
        eq_story_refusal1 = "1 refusal", eq_story_refusalN = "%d refusals", eq_story_time = "%s time",
        eq_story_total = "Total: %s penalties", eq_story_gains = "Gained %s.",
        eq_story_injury = "Came home with %s.", eq_story_careerEnded = "Career over.",
        eq_discipline_dressage = "Dressage", eq_discipline_showJumping = "Show Jumping", eq_discipline_crossCountry = "Cross Country",
        eq_stat_stamina = "Stamina", eq_stat_speed = "Speed", eq_stat_agility = "Agility", eq_stat_temperament = "Temperament",
        eq_injury_tendon = "a tendon strain",
    }
    g_i18n = { getText = function(_, key) return texts[key] or key end }
    check("ordinals", EqStory.ordinal(1) == "1st" and EqStory.ordinal(2) == "2nd" and EqStory.ordinal(3) == "3rd"
        and EqStory.ordinal(4) == "4th" and EqStory.ordinal(11) == "11th" and EqStory.ordinal(12) == "12th"
        and EqStory.ordinal(22) == "22nd")
    check("podium line", EqStory.podiumLine({ "Bracken", "Torben", "Winter" }) == "Winner: **Bracken**, 2nd: **Torben**, 3rd: **Winter**.")
    local sheetRun = { penalties = 53.6, phases = {
        { name = "dressage", sheet = { penalties = 28, down = 0, refusals = 0, time = 0 } },
        { name = "showJumping", sheet = { penalties = 0, down = 0, refusals = 0, time = 0 } },
        { name = "crossCountry", sheet = { penalties = 25.6, down = 0, refusals = 1, time = 5.6 } } } }
    local sheetLines = EqStory.scoreLines(sheetRun, { dressage = 4, showJumping = 2, crossCountry = 6 })
    check("eventing scoresheet: each phase, then the total", sheetLines ~= nil and #sheetLines == 4
        and sheetLines[1] == "Dressage: **4th**, 28.0 penalties" and sheetLines[2] == "Show Jumping: **2nd**, clear"
        and sheetLines[3] == "Cross Country: **6th**, 25.6 penalties (1 refusal, 5.6 time)"
        and sheetLines[4] == "Total: **53.6** penalties", table.concat(sheetLines or {}, " | "))
    local jumped = EqStory.scoreLines({ penalties = 34, phases = { { name = "showJumping", sheet = { penalties = 9, down = 2, refusals = 0, time = 1 } } } },
        { showJumping = 7 })
    check("show jumping faults read as fences down and time", jumped[1] == "Show Jumping: **7th**, 9 penalties (2 down, 1 time)", jumped[1])
    check("no scoresheet without penalties", EqStory.scoreLines({ phases = {} }, {}) == nil and EqStory.scoreLines(nil, nil) == nil)
    check("gains line skips tiny gains", EqStory.gainsLine({ agility = 0.42, temperament = 0.2, speed = 0.01 })
        == "Gained Agility **+0.4**, Temperament **+0.2**.")
    local runs = EqStory.runs("Winner: **Bracken**, 2nd: **Torben**.")
    check("a line splits into plain and bold runs", #runs == 5 and runs[1].text == "Winner: " and not runs[1].bold
        and runs[2].text == "Bracken" and runs[2].bold and runs[5].text == "." and not runs[5].bold)
    check("an old line with no marks is one plain run", #EqStory.runs("Clear inside the time.") == 1
        and not EqStory.runs("Clear inside the time.")[1].bold)
    check("plain text drops the marks", EqStory.plain("Gained Agility **+0.4**.") == "Gained Agility +0.4.")
    check("no gains, no line", EqStory.gainsLine({ agility = 0.01 }) == nil and EqStory.gainsLine(nil) == nil)
    check("injury line", EqStory.injuryLine({ name = "tendon" }) == "Came home with a tendon strain.")
    local lines = EqStory.lines({ performance = "Jumped clear.", podium = "Winner: X.", gains = "Gained.", injury = "Hurt." })
    check("story keeps it short: the injury replaces the gains", #lines == 3 and lines[3] == "Hurt.")
    check("story skips missing lines", #EqStory.lines({ performance = "Clear.", gains = "Gained." }) == 2)
    local withSheet = EqStory.lines({ performance = "Clear.", phases = { "A", "B", "C", "Total" }, podium = "Winner: X.", gains = "Gained." })
    check("the scoresheet sits between the run and the podium", #withSheet == 7 and withSheet[2] == "A" and withSheet[5] == "Total"
        and withSheet[6] == "Winner: X.")
    g_i18n = savedI18n

    -- The last five results are kept on the horse and saved with it.
    local horse = EqHorseRecord.new("DE 1 9")
    for i = 1, 7 do
        horse:addResult({ day = i, discipline = "showJumping", tier = "novice", place = i, field = 10, prize = 0,
            lines = { "Line " .. i, "Winner: X." } })
    end
    check("five results kept, newest first", #horse.results == 5 and horse.results[1].day == 7 and horse.results[5].day == 3)
    horse.results[2].status = "eliminated"
    horse.results[1].venue = "Pallegney"
    local store = memoryXML()
    horse:saveToXMLFile(store, "horse")
    local back = EqHorseRecord.loadFromXMLFile(store, "horse")
    check("results survive a save", #back.results == 5 and back.results[1].lines[1] == "Line 7" and back.results[1].lines[2] == "Winner: X."
        and back.results[1].venue == "Pallegney" and back.results[2].status == "eliminated" and back.results[5].place == 3)

    -- The hidden link a result line carries to its horse.
    dofile("scripts/core/EqMessages.lua")
    check("link round trip", EqMessages.linkedHorse({ "text", EqMessages.linkFor("GB 1 42") }) == "GB 1 42")
    check("plain lines have no link", EqMessages.linkedHorse({ "text" }) == nil and EqMessages.linkedHorse({ "a", "rl_x" }) == nil
        and EqMessages.linkedHorse(nil) == nil)
end)()

-- Running a field: a strong horse in its band places well most of the time.
local event = { discipline = "showJumping", tier = "novice", prize = 2000 }
local wins, podiums, paid, fullField = 0, 0, 0, true
for i = 1, 500 do
    local results = EqCompetition.run(event, config, { { key = "me", rating = 45, condition = 1 } }, EqRandom.new("race " .. i))
    if #results ~= config.tierByName.novice.field then fullField = false end
    for _, runner in ipairs(results) do
        if runner.key == "me" then
            if runner.place == 1 then wins = wins + 1 end
            if runner.place <= 3 then podiums = podiums + 1 end
            paid = paid + runner.prize
        end
    end
end
check("the field is always full", fullField)
check("a top-of-band horse often wins, but not always", wins > 60 and wins < 250, wins .. " wins of 500")
print(string.format("info: rating 45 in Novice: %d wins, %d podiums of 500, average prize %.0f vs fee 250",
    wins, podiums, paid / 500))

local weak = 0
for i = 1, 500 do
    local results = EqCompetition.run(event, config, { { key = "me", rating = 20, condition = 0.8 } }, EqRandom.new("weak " .. i))
    for _, runner in ipairs(results) do if runner.key == "me" and runner.place <= 3 then weak = weak + 1 end end
end
check("an unready horse rarely places", weak < 25, weak .. " podiums of 500")

-- Risk: config, scratches, eliminations, injuries.
check("risk config: eight injury kinds", #config.injuries == 8)
check("risk config: cross country riskier than dressage",
    config.disciplineByName.crossCountry.elimination > config.disciplineByName.dressage.elimination
    and config.disciplineByName.crossCountry.injury > config.disciplineByName.dressage.injury)
check("risk config: Training Events are gentler", config.tierByName.training.risk < config.tierByName.intermediate.risk)

local rng = EqRandom.new("scratch")
check("an injured horse is scratched", EqRisk.scratchReason({ injury = { monthsLeft = 2 } }, 100, rng) == EqRisk.SCRATCH_INJURED)
check("a horse at 25 health or under is always scratched", EqRisk.scratchReason({}, 25, rng) == EqRisk.SCRATCH_UNSOUND)
check("unsound chance: 10% per 5 points under 50", EqRisk.unsoundChance(50) == 0 and EqRisk.unsoundChance(49) == 0.1
    and EqRisk.unsoundChance(45) == 0.1 and math.abs(EqRisk.unsoundChance(44) - 0.2) < 1e-9
    and math.abs(EqRisk.unsoundChance(26) - 0.5) < 1e-9 and EqRisk.unsoundChance(25) == 1 and EqRisk.unsoundChance(nil) == 0)
;(function()
    local unsound40 = 0
    for i = 1, 5000 do
        if EqRisk.scratchReason({}, 40, EqRandom.new("unsound " .. i)) == EqRisk.SCRATCH_UNSOUND then unsound40 = unsound40 + 1 end
    end
    check("a horse at 40 health is scratched about 20% of the time", unsound40 > 900 and unsound40 < 1100, unsound40 .. " of 5000")
end)()
check("poor health raises the injury chance", EqRisk.healthInjuryFactor(100) == 1 and EqRisk.healthInjuryFactor(50) == 1.5
    and EqRisk.healthInjuryFactor(nil) == 1)
local shoes = 0
for i = 1, 5000 do if EqRisk.scratchReason({}, 100, EqRandom.new("shoe " .. i)) ~= nil then shoes = shoes + 1 end end
check("a sound horse is rarely scratched", shoes > 10 and shoes < 120, shoes .. " of 5000")

local xc, intermediate = config.disciplineByName.crossCountry, config.tierByName.intermediate
local outclassed = EqRisk.eliminationChance(xc, intermediate, 40, 20)
local outclassing = EqRisk.eliminationChance(xc, intermediate, 75, 80)
check("a horse out of its depth is eliminated more", outclassed > 2.5 * outclassing,
    string.format("%.3f vs %.3f", outclassed, outclassing))
local firm, good = config.goings[1], config.goings[2]
check("firm going injures more than good", EqRisk.injuryChance(xc, intermediate, firm, 80, 50, false)
    > EqRisk.injuryChance(xc, intermediate, good, 80, 50, false))
check("an unfit horse is injured more", EqRisk.injuryChance(xc, intermediate, good, 20, 50, false)
    > 1.5 * EqRisk.injuryChance(xc, intermediate, good, 100, 50, false))
check("falls over fences injure more", EqRisk.injuryChance(xc, intermediate, good, 80, 50, true)
    == 2 * EqRisk.injuryChance(xc, intermediate, good, 80, 50, false))
check("an unhealthy horse is injured more", EqRisk.injuryChance(config.disciplineByName.crossCountry, config.tierByName.intermediate,
    config.goings[2], 80, 50, false, 1, 50) == 1.5 * EqRisk.injuryChance(config.disciplineByName.crossCountry,
    config.tierByName.intermediate, config.goings[2], 80, 50, false, 1))
check("a far trip injures more", EqRisk.injuryChance(xc, intermediate, good, 80, 50, false, config.distances.far.injury)
    > EqRisk.injuryChance(xc, intermediate, good, 80, 50, false, config.distances["local"].injury))

-- Risk words on the Events tab.
local heavy = config.goings[4]
local function eventBand(discipline, tier, going, distance)
    return EqRisk.riskBand(EqRisk.eventInjuryChance(config.disciplineByName[discipline], config.tierByName[tier],
        going, config.distances[distance].injury))
end
check("dressage is low risk", eventBand("dressage", "championship", nil, "far") == "low")
check("training show jumping is low risk", eventBand("showJumping", "training", nil, "local") == "low")
check("a heavy steeplechase abroad is risky", eventBand("steeplechase", "advanced", heavy, "far") == "risky")
check("a good-going steeplechase at home is moderate, not risky", eventBand("steeplechase", "advanced", good, "local") == "moderate")
check("an unfit horse carries more risk than the event's typical horse",
    EqRisk.runInjuryChance(xc, intermediate, good, 20, 10, 0.1, 1) > EqRisk.eventInjuryChance(xc, intermediate, good, 1))

local counts, endings, endingsOff = {}, 0, 0
for i = 1, 20000 do
    local injury = EqRisk.rollInjury(config.injuries, EqRandom.new("injury " .. i), true)
    counts[injury.name] = (counts[injury.name] or 0) + 1
    if injury.careerEnding then endings = endings + 1 end
    if EqRisk.rollInjury(config.injuries, EqRandom.new("injury " .. i), false).careerEnding then endingsOff = endingsOff + 1 end
end
check("most injuries are the small ones", counts.bruisedSole > counts.tendon and counts.tendon > counts.suspensory
    and counts.abscess > counts.chipFracture)
check("forced retirement is rare", endings > 150 and endings < 320, endings .. " of 20000")
check("forced retirement off means never", endingsOff == 0)
print(string.format("info: injuries sole %d abscess %d overreach %d back %d splints %d tendon %d chip %d suspensory %d, career-ending %d of 20000",
    counts.bruisedSole, counts.abscess, counts.overreach, counts.soreBack, counts.splints, counts.tendon,
    counts.chipFracture, counts.suspensory, endings))

-- Over a season of Intermediate cross country: how often a fit, matched horse comes to grief.
local event2 = { discipline = "crossCountry", tier = "intermediate", going = "good" }
local elim, hurt = 0, 0
local settingsOn = { injuries = true, forcedRetirement = false }
for i = 1, 5000 do
    local out = EqRisk.rollEvent(event2, config, { { key = "me", rating = 60, temperament = 50, fitness = 80, stamina = 60 } },
        EqRandom.new("season " .. i), settingsOn)
    if out.me.eliminated then elim = elim + 1 end
    if out.me.injury ~= nil then hurt = hurt + 1 end
end
check("a matched horse is eliminated now and then", elim > 150 and elim < 700, elim .. " of 5000")
check("a matched horse is injured rarely", hurt > 20 and hurt < 200, hurt .. " of 5000")
print(string.format("info: Intermediate cross country, matched fit horse: %.1f%% eliminated, %.1f%% injured per run",
    elim / 50, hurt / 50))
local off = EqRisk.rollEvent(event2, config, { { key = "me", rating = 60, temperament = 50, fitness = 80, stamina = 60 } },
    EqRandom.new("season 1"), { injuries = false })
local on = EqRisk.rollEvent(event2, config, { { key = "me", rating = 60, temperament = 50, fitness = 80, stamina = 60 } },
    EqRandom.new("season 1"), settingsOn)
check("injuries off changes nothing else", off.me.eliminated == on.me.eliminated and off.me.injury == nil)

local forced = EqRisk.rollEvent(event2, config, { { key = "me", rating = 60, temperament = 50, fitness = 100, stamina = 100 } },
    EqRandom.new("season 1"), { injuries = false, forceInjuries = true })
check("forced injuries hurt every starter, even with injuries off", forced.me.injury ~= nil)
check("forced injuries change nothing else", forced.me.eliminated == on.me.eliminated)

-- Stat change log: the day's breakdown and the kept window.
do
    EqStatLog.reset()
    local logged = { trained = { stamina = 20, speed = 20, agility = 20, temperament = 20 }, focus = "balanced", idleDays = 0 }
    local logDay = { sheet = ridden("canter", 100000), riding = 100, dirt = 5, ageMonths = 60, timeAdjustment = 1, feedBoost = { stamina = 0.1 } }
    local logDeltas, logDetail = EqTraining.applyDay(logged, cap70, logDay)
    check("applyDay explains each stat", logDetail.stats.agility ~= nil and logDetail.stats.agility.fromPlayer > 0)
    check("applyDay detail matches the delta", math.abs(EqTraining.mixGains(logDetail.stats.agility.fromPlayer, logDetail.stats.agility.fromStaff)
        + logDetail.stats.agility.faded + logDetail.stats.agility.aged - logDeltas.agility) < 1e-9)
    local logNotes = EqStatLog.explainDay(logDetail, logDay, { focus = "balanced", sheet = logDay.sheet,
        playerPoints = EqTraining.playerRidingPoints(logDay.sheet) })
    local joined = table.concat(logNotes, "\n")
    check("explain names the riding", joined:find("canter", 1, true) ~= nil, joined)
    check("explain names the feed boost", joined:find("feed sta +10%", 1, true) ~= nil, joined)
    check("explain says groomed", joined:find("groomed", 1, true) ~= nil, joined)
    for d = 1, 10 do EqStatLog.add("DE 1 1", d, "daily training", logDeltas, logNotes, logged.trained) end
    check("log keeps a week", #EqStatLog.entries["DE 1 1"] == EqStatLog.KEEP_DAYS)
    check("log since yesterday", #EqStatLog.since("DE 1 1", 9) == 2)
    local snapshot = EqStatLog.entries["DE 1 1"][1].after
    logged.trained.speed = 99
    check("log copies the levels", snapshot.speed ~= 99)
    local idleHorse = { trained = { stamina = 40, speed = 40, agility = 40, temperament = 40 }, focus = "balanced", idleDays = 5 }
    local _, idleDetail = EqTraining.applyDay(idleHorse, cap70, { riding = 0, dirt = 50, ageMonths = 60, timeAdjustment = 1 })
    local idleNotes = table.concat(EqStatLog.explainDay(idleDetail, { riding = 0, dirt = 50, ageMonths = 60 }, { focus = "balanced", playerPoints = 0 }), "\n")
    check("explain says fading", idleNotes:find("Fading: idle 6", 1, true) ~= nil, idleNotes)
end


-- DEALER HORSES

-- Talent leans on RLRM genetics, and only when the horse has them.
local leanGenes = genesOf(1, 1, 1, 1)
local leanBudget = EqDealer.leanOnRlrm(leanGenes, 1, 1.4)
check("good RLRM genetics lift talent", math.abs(leanGenes.speed - (1 + 0.4 * EqConstants.RLRM_GENE_LEAN)) < 1e-9 and leanBudget > 1)
local plainGenes = genesOf(1, 1, 1, 1)
check("no RLRM genetics, no lean", EqDealer.leanOnRlrm(plainGenes, 1, nil) == 1 and plainGenes.speed == 1)

-- Dealer stock: mostly ordinary, a few really good horses.
local good, great, prospects, n = 0, 0, 0, 4000
local qualities = { 0.7, 0.9, 1.0, 1.0, 1.1, 1.3 }
for i = 1, n do
    local record = EqRegistry.rollRecord("dealer " .. i, 60, qualities[i % #qualities + 1], true)
    local talent = EqDealer.talentScore(record:getCeilings())
    if talent >= 85 then good = good + 1 end
    if talent >= 90 then great = great + 1 end
    local _, isProspect = EqDealer.maybeProspect(genesOf(1, 1, 1, 1), 1, EqRandom.new("p " .. i))
    if isProspect then prospects = prospects + 1 end
end
check("prospects are about 8% of rolled horses", prospects > 0.06 * n and prospects < 0.1 * n, prospects .. " of " .. n)
check("the dealer has some really good horses", good > 0.03 * n and good < 0.15 * n, good .. " of " .. n)
check("championship prospects are rare but there", great > 0 and great < 0.05 * n, great .. " of " .. n)
print(string.format("info: dealer stock: %.1f%% talent 85+, %.1f%% talent 90+", good / n * 100, great / n * 100))

-- Dealer horses arrive green; the same horse is the same at the dealer on every machine.
local greenSum, homeSum = 0, 0
for i = 1, 500 do
    local dealer = EqRegistry.rollRecord("horse " .. i, 72, 1, true)
    local home = EqRegistry.rollRecord("horse " .. i, 72, 1, false)
    local dc, hc = dealer:getCeilings(), home:getCeilings()
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        greenSum = greenSum + dealer.trained[stat] / dc[stat]
        homeSum = homeSum + home.trained[stat] / hc[stat]
    end
end
check("dealer horses are greener than home-produced ones", greenSum < 0.95 * homeSum,
    string.format("%.2f vs %.2f", greenSum / 2000, homeSum / 2000))
local d1, d2 = EqRegistry.rollRecord("DE 3 77", 60, 1.2, true), EqRegistry.rollRecord("DE 3 77", 60, 1.2, true)
check("a dealer horse rolls the same everywhere", d1.trained.speed == d2.trained.speed and d1.advertised.agility == d2.advertised.agility
    and d1.origin == "dealer" and d1.revealed == false)
check("shown potential is the dealer's view until revealed", d1:getShownCeilings() == d1.advertised)
d1.revealed = true
check("then the real one", d1:getShownCeilings().speed == d1:getCeilings().speed)

-- The dealer's view: usually right, sometimes generous, now and then modest.
local exact, generous, modest = 0, 0, 0
for i = 1, 2000 do
    local ceilings = { stamina = 70, speed = 70, agility = 70, temperament = 70 }
    local view = EqDealer.advertise(ceilings, EqRandom.new("advert " .. i))
    local d = view.speed - 70
    if d == 0 then exact = exact + 1 elseif d > 0 then generous = generous + 1 else modest = modest + 1 end
end
check("the dealer is usually right", exact > 1000 and exact < 1300, exact .. " of 2000")
check("generous more often than modest", generous > modest and modest > 200, generous .. " vs " .. modest)
check("verdict better", EqDealer.verdict({ stamina = 70, speed = 70, agility = 70, temperament = 70 },
    { stamina = 82, speed = 70, agility = 70, temperament = 70 }) == "better")
check("verdict worse", EqDealer.verdict({ stamina = 84, speed = 70, agility = 70, temperament = 70 },
    { stamina = 70, speed = 70, agility = 70, temperament = 70 }) == "worse")
check("verdict fair", EqDealer.verdict({ stamina = 78, speed = 70, agility = 70, temperament = 70 },
    { stamina = 70, speed = 70, agility = 70, temperament = 70 }) == "fair")

-- Price: talent doubles every VALUE_DOUBLING points, schooling adds to it, age takes it away.
check("talent 75 is worth the base price", math.abs(EqDealer.talentFactor(75) - 1) < 1e-9)
check("talent 82.5 is worth double", math.abs(EqDealer.talentFactor(82.5) - 2) < 1e-9)
check("talent factor is capped", EqDealer.talentFactor(200) == EqConstants.VALUE_MAX_FACTOR and EqDealer.talentFactor(0) == EqConstants.VALUE_MIN_FACTOR)
local c85 = { stamina = 88, speed = 82, agility = 60, temperament = 60 }
local green = { stamina = 25, speed = 25, agility = 20, temperament = 20 }
local schooled = { stamina = 84, speed = 78, agility = 57, temperament = 57 }
local greenPrice = EqDealer.price(4000, 5000, c85, green, 60)
local schooledPrice = EqDealer.price(4000, 5000, c85, schooled, 60)
check("a green talent-85 horse costs about $6-12k", greenPrice > 6000 and greenPrice < 12000, string.format("%.0f", greenPrice))
check("skill drives the price: a schooled horse is worth far more", schooledPrice > 1.8 * greenPrice,
    string.format("%.0f -> %.0f", greenPrice, schooledPrice))
local youngTalent = EqDealer.price(4000, 5000, c85, green, 20)
local youngPlain = EqDealer.price(4000, 5000, { stamina = 60, speed = 60, agility = 60, temperament = 60 }, green, 20)
check("in a young horse, potential is worth a lot", youngTalent > 1.8 * youngPlain,
    string.format("%.0f vs %.0f", youngTalent, youngPlain))
local sick = EqDealer.price(4000, 5000, c85, schooled, 60, { health = 0.05, soundness = 0.05, intact = true })
check("a sick horse loses most of its premium", sick < 0.4 * schooledPrice, string.format("%.0f", sick))
local gelded = EqDealer.price(4000, 5000, c85, schooled, 60, { health = 1, soundness = 1, intact = false })
check("gelding takes away the stud value", gelded < schooledPrice and gelded > 0.6 * schooledPrice,
    string.format("%.0f vs %.0f", gelded, schooledPrice))
local ended = EqDealer.price(4000, 5000, c85, schooled, 60, { health = 1, soundness = 0, intact = true })
check("a career-ended horse keeps only its stud value", ended < 0.5 * schooledPrice, string.format("%.0f", ended))
check("a gelding with no stud value reads as not intact", not EqDealer.condition({ gender = "male", isCastrated = true }, nil).intact
    and EqDealer.condition({ gender = "female" }, nil).intact)
check("an old horse's talent is worth less", EqDealer.price(4000, 5000, c85, schooled, 200) < 0.6 * schooledPrice)
local poorPrice = EqDealer.price(4000, 5000, { stamina = 50, speed = 50, agility = 50, temperament = 50 }, green, 60)
check("a poor horse is cheaper, but never nothing", poorPrice < 0.4 * 4000 and poorPrice >= 4000 * EqConstants.VALUE_FLOOR,
    string.format("%.0f", poorPrice))

-- The investment: a green talent-85 dealer horse in full work, two round starts a month plus a
-- monthly event when it can, entering whatever pays best. Not a quick flip, but it pays back.
local tiers = config.tierByName
local function bestDiscipline(trained)
    local bestD, bestR
    for _, d in ipairs(config.disciplines) do
        local r = EqCompetition.rating(trained, d, nil)
        if bestR == nil or r > bestR then bestD, bestR = d, r end
    end
    return bestD, bestR
end
local evCache = {}
local function expected(d, tier, rating)
    local key = d.name .. tier.name .. math.floor(rating)
    if evCache[key] == nil then
        local total, rng = 0, EqRandom.new(key)
        local event = { discipline = d.name, tier = tier.name, prize = tier.prize }
        for _ = 1, 150 do
            for _, r in ipairs(EqCompetition.run(event, config, { { key = "me", rating = rating, condition = 0.95 } }, rng)) do
                if r.key == "me" then total = total + r.prize end
            end
        end
        evCache[key] = total / 150 - tier.fee - 150   -- transport
    end
    return evCache[key]
end
local function bestEarning(d, monthly, age, rating)
    local best = 0
    for _, tier in ipairs(config.tiers) do
        if tier.monthly == monthly and tier.prize > 0 and EqCompetition.canEnter(tier, age, rating) then
            best = math.max(best, expected(d, tier, rating))
        end
    end
    return best
end
local prospectCeilings = { stamina = 90, speed = 80, agility = 66, temperament = 72 }
local trained = EqDealer.greenTrained(prospectCeilings, 48, EqRandom.new("investment"))
local price = EqDealer.price(5000, 5000, prospectCeilings, trained, 48) * 1.075
local cash, worth = -price, {}
for month = 1, 36 do
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        trained[stat] = trained[stat] + EqTraining.gain(trained[stat], prospectCeilings[stat] * 0.97,
            EqConstants.TRAIN_MONTHLY[stat], 0.8, EqStats.ageTrainingFactor(48 + month), 1)
    end
    local d, rating = bestDiscipline(trained)
    if month > EqConstants.SETTLE_MONTHS then
        cash = cash + EqConstants.MAX_ROUND_STARTS * bestEarning(d, false, 48 + month, rating) + 0.5 * bestEarning(d, true, 48 + month, rating)
    end
    worth[month] = cash + EqDealer.price(5000, 5000, prospectCeilings, trained, 48 + month)
end
check("no quick flip: after 3 months you are about where you started", worth[3] < 0.15 * price,
    string.format("price %.0f, up %.0f", price, worth[3]))
check("after two years it has paid for itself", worth[24] > 0, string.format("%.0f", worth[24]))
-- Green stats train fast (lowSkillFactor), so a year's work can a little more than double the outlay.
check("but it takes a while to make a lot", worth[12] < 1.15 * price, string.format("%.0f", worth[12]))
print(string.format("info: talent-%.0f dealer horse at $%.0f: up $%.0f after 3 months, $%.0f after 12, $%.0f after 24, $%.0f after 36",
    EqDealer.talentScore(prospectCeilings), price, worth[3], worth[12], worth[24], worth[36]))

-- No dead zones: from rating 50 up, some tier pays.
local zones = {}
for rating = 50, 100, 5 do
    local d = config.disciplineByName.showJumping
    local best = math.max(bestEarning(d, false, 60, rating), bestEarning(d, true, 60, rating))
    if best <= 0 then table.insert(zones, rating) end
end
check("every rating from 50 has an event worth entering", #zones == 0, table.concat(zones, ","))

-- Metabolism: faster gets fit faster, slower slower; losses unchanged.
check("average metabolism changes nothing", EqMetabolism.fitnessFactor(1.0) == 1 and EqMetabolism.fitnessFactor(nil) == 1)
check("fast metabolism gains fitness faster", EqMetabolism.scaleFitness({ genetics = { metabolism = 1.5 } }, 10) == 13)
check("slow metabolism gains fitness slower", EqMetabolism.scaleFitness({ genetics = { metabolism = 0.5 } }, 10) == 7)
check("metabolism factor is bounded", EqMetabolism.fitnessFactor(0.25) == EqConstants.METABOLISM_FITNESS_MIN
    and EqMetabolism.fitnessFactor(1.75) == EqConstants.METABOLISM_FITNESS_MAX)
check("fitness lost is not scaled", EqMetabolism.scaleFitness({ genetics = { metabolism = 1.5 } }, -5) == -5)

-- Facilities: data/facilities.xml matches the supported mods and caps the bonuses.
local facilities = EqFacility.read(TestXML.load("data/facilities.xml"))
local modsDir = "C:/Users/User/Documents/My Games/FarmingSimulator2025/mods/"
check("horsePack riding hall is an indoor arena",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_horsePack/xml/ridingHall.xml", false) == "indoorArena")
check("horsePack outdoor area is an outdoor arena",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_horsePack/xml/outdoorRidingArea.xml", false) == "outdoorArena")
check("Riding Hall 2k26 hall matches, backslashes and case aside",
    EqFacility.kindForXml(facilities, "C:\\mods\\fs25_ridinghall\\reithalle.xml", false) == "indoorArena")
check("Riding Hall 2k26 jumps match by prefix",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_RidingHall/props07.xml", false) == "jumps")
check("Riding Hall 2k26 letters are not jumps",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_RidingHall/objekt.xml", false) == nil)
check("Riding Stable is a riding centre",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_RidingStable/XML/horseBarnBig.xml", true) == "ridingCentre")
check("plain stables give no bonus",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_horseStable/horseStable.xml", true) == nil
    and EqFacility.kindForXml(facilities, modsDir .. "FS25_horsePack/xml/horseStable.xml", true) == nil)
check("keywords catch an unknown riding hall",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_SomeRidingHall/ridingHallBig.xml", false) == "indoorArena")
check("keywords skip husbandries",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_SomeRidingHall/ridingHallBig.xml", true) == nil)
check("base game stables are not facilities",
    EqFacility.kindForXml(facilities, "data/placeables/mapUS/stable02/stable02.xml", true) == nil)
check("the base game round barn is a round pen",
    EqFacility.kindForXml(facilities, "data/placeables/mapUS/barn02/barn02.xml", false) == "roundPen")
check("the game's round barn matches however the path is resolved",
    EqFacility.kindForXml(facilities, "$data/placeables/mapUS/barn02/barn02.xml", false) == "roundPen")
check("a map's or mod's own barn02 is not a round pen",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_SomeMap/maps/map/placeables/barn02/barn02.xml", false) == nil
    and EqFacility.kindForXml(facilities, modsDir .. "FS25_SomeMap/data/placeables/mapUS/barn02/barn02.xml", false) == nil)
check("other barns are not round pens",
    EqFacility.kindForXml(facilities, "data/placeables/mapUS/barn01/barn01.xml", false) == nil
    and EqFacility.kindForXml(facilities, "data/placeables/mapUS/oldbarn02/barn02.xml", false) == nil)
check("a round pen is a temperament and dressage place",
    EqFacility.improvedStats(facilities.kindByName.roundPen)[1] == "temperament"
    and EqFacility.eventBonus(facilities, { roundPen = 1 }, "dressage") > EqFacility.eventBonus(facilities, { roundPen = 1 }, "showJumping"))
check("Elmcreek obstacles are jumps", EqFacility.kindForNode(facilities, "horseObstacleBales_PREFAB") == "jumps"
    and EqFacility.kindForNode(facilities, "horseSoccerBall") == nil)
check("our log piles are cross country fences, flags alone are not",
    EqFacility.kindForXml(facilities, modsDir .. "FS25_RealisticEquestrian/placeables/xcJumps/xcLogPile.xml", false) == "xcFence"
    and EqFacility.kindForXml(facilities, "C:\\mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcLogPileSmall.xml", false) == "xcFence"
    and EqFacility.kindForXml(facilities, modsDir .. "FS25_RealisticEquestrian/placeables/xcJumps/courseFlags.xml", false) == nil
    and EqFacility.kindForXml(facilities, modsDir .. "FS25_RealisticEquestrian/placeables/dressageArena/dressageArena20x40.xml", false) == nil)
check("a cross country course helps cross country more than show jumping",
    EqFacility.eventBonus(facilities, { xcFence = 8 }, "crossCountry") > EqFacility.eventBonus(facilities, { xcFence = 8 }, "showJumping"))

dofile("scripts/facilities/EqXcFlags.lua")
do
    check("the flag fence is found by its xml", EqXcFlags.isFlagFence("C:\\mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\courseFlags.xml")
        and EqXcFlags.isFlagFence("FS25_RealisticEquestrian/placeables/xcJumps/courseFlags.xml")
        and not EqXcFlags.isFlagFence("FS25_RealisticEquestrian/placeables/xcJumps/xcLogPile.xml")
        and not EqXcFlags.isFlagFence(nil))
    check("flag fence nodes give a flag colour, nothing else does", EqXcFlags.classify("eqXcFlagRed") == "red"
        and EqXcFlags.classify("eqXcFlagWhite") == "white" and EqXcFlags.classify("eqXcBar90") == nil
        and EqXcFlags.classify("eqXcLine") == nil and EqXcFlags.classify("eqXcGuide") == nil and EqXcFlags.classify(nil) == nil)
    local function f(colour, x, z) return { colour = colour, x = x, z = z } end
    local fences = EqXcFlags.pair({
        f("white", 0, 0), f("red", 4, 0),        -- a 4 m fence
        f("white", -6, 0),                       -- further from the red: left over
        f("white", 200, 0), f("red", 216, 0),    -- too far apart
        f("white", 300, 0), f("red", 300.5, 0),  -- too close
        f("white", 400, 0), f("red", 405, 0),    -- another fence
    })
    check("each red flag pairs with the nearest white flag, with no fence height", #fences == 2
        and fences[1].white.x == 0 and fences[1].red.x == 4 and math.abs(fences[1].width - 4) < 1e-9 and fences[1].height == nil
        and fences[1].poleHeight == EqXcFlags.POLE_HEIGHT and fences[2].white.x == 400)
    local shared = EqXcFlags.pair({ f("red", 0, 0), f("white", 5, 0), f("red", 9, 0) })
    check("a white flag between two red ones goes to the nearer", #shared == 1 and shared[1].red.x == 9)
end
dofile("scripts/facilities/EqFlagLabels.lua")
do
    check("a letter over a menu panel is left out", EqFlagLabels.covered({ { 0, 0, 0.5, 1 } }, 0.3, 0.5)
        and not EqFlagLabels.covered({ { 0, 0, 0.5, 1 } }, 0.7, 0.5) and not EqFlagLabels.covered({}, 0.3, 0.5))
    check("jump flag nodes are white or red, from every source", EqFlagLabels.classify("eqFlagsWhite") == "white"
        and EqFlagLabels.classify("eqFlagsRed") == "red" and EqFlagLabels.classify("modernFlagsWhite") == "white"
        and EqFlagLabels.classify("modernFlagsRed01") == "red" and EqFlagLabels.classify("eqXcFlagWhite") == "white"
        and EqFlagLabels.classify("eqXcFlagRed") == "red" and EqFlagLabels.classify("eqXcGuide") == nil
        and EqFlagLabels.classify("flagPole") == nil and EqFlagLabels.classify(nil) == nil)
    local texts = { eq_flagLeft = "G", eq_flagRight = "D" }
    check("white flags say left, red flags say right, translated when the text exists",
        EqFlagLabels.letter("white") == "L" and EqFlagLabels.letter("red") == "R"
        and EqFlagLabels.letter("white", function(key) return texts[key] end) == "G"
        and EqFlagLabels.letter("red", function(key) return texts[key] end) == "D"
        and EqFlagLabels.letter("red", function(key) return "Missing '" .. key .. "'" end) == "R"
        and EqFlagLabels.letter("red", function() error("no texts") end) == "R")
    local savedLocalToWorld = localToWorld
    localToWorld = function(node, x, y, z) return node * 10, 0, z end
    local placed = EqFlagLabels.positions({ { node = 1, colour = "white", offset = 0.15 }, { node = 2, colour = "red" }, { node = 1, colour = "white", offset = 0.15 } })
    localToWorld = savedLocalToWorld
    check("flag positions are read from their nodes, each node once", #placed == 2 and placed[1].x == 10 and placed[1].z == 0.15
        and placed[2].colour == "red" and placed[2].z == 0)
    local lift = EqFlagLabels.LIFT
    local near = EqFlagLabels.near({ { x = 0, y = 0, z = 10 }, { x = 40, y = 0, z = 40 }, { x = 0, y = 0, z = 40 } }, 0, lift, 0, 45)
    check("labels only near the camera", #near == 2 and near[1].distance == 10 and near[2].flag.z == 40)
    local high = EqFlagLabels.near({ { x = 0, y = 0, z = 10 } }, 0, 100, 0, 45)
    check("a camera high above the flags shows no labels", #high == 0)
    check("labels shrink with distance, whole up close", EqFlagLabels.scale(5) == 1 and EqFlagLabels.scale(EqFlagLabels.FULL_SIZE_RANGE) == 1
        and EqFlagLabels.scale(30) < 1 and EqFlagLabels.scale(30) > EqFlagLabels.MIN_SCALE
        and math.abs(EqFlagLabels.scale(EqFlagLabels.RANGE) - EqFlagLabels.MIN_SCALE) < 1e-9
        and EqFlagLabels.scale(1000) == EqFlagLabels.MIN_SCALE)
end
dofile("scripts/facilities/EqXcCorners.lua")
do
    check("the corners are found by their xml", EqXcCorners.isCorner("C:\\mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcCornerLog.xml")
        and EqXcCorners.isCorner(modsDir .. "FS25_RealisticEquestrian/placeables/xcJumps/xcCornerPlank.xml")
        and not EqXcCorners.isCorner(modsDir .. "FS25_RealisticEquestrian/placeables/xcJumps/xcTable.xml")
        and not EqXcCorners.isCorner(modsDir .. "FS25_OtherMod/placeables/xcJumps/xcCornerLog.xml") and not EqXcCorners.isCorner(nil))
    local rx, rry, wx, wry = EqXcCorners.flagPlaces(nil, 1.85)
    local lx, lry, lwx, lwry = EqXcCorners.flagPlaces(EqXcCorners.LEFT, -1.85)
    check("Point right keeps red at the point (+x), Point left swaps the flags and turns them round",
        rx == 1.85 and rry == 0 and wx == -1.85 and wry == 0 and EqXcCorners.flagPlaces(EqXcCorners.RIGHT, 1.85) == 1.85
        and lx == -1.85 and lwx == 1.85 and math.abs(lry - math.pi) < 1e-9 and math.abs(lwry - math.pi) < 1e-9)
    local en = io.open("translations/translation_en.xml"):read("*a")
    for _, name in ipairs({ "xcCornerPlank", "xcCornerLog", "xcRollTopQuarter", "xcRollTopHalf", "xcTable", "xcBigLog" }) do
        local xml = io.open("placeables/xcJumps/" .. name .. ".xml"):read("*a")
        local i3d = io.open("placeables/xcJumps/" .. name .. ".i3d"):read("*a")
        local corner = name:find("Corner", 1, true) ~= nil
        check(name .. " has flag groups holding their flags, collision" .. (corner and " and the Corner choice" or ""),
            i3d:find('<TransformGroup name="eqFlagsRed" translation="[%d.]+ 0 0"') ~= nil
            and i3d:find('<TransformGroup name="eqFlagsWhite" translation="%-[%d.]+ 0 0"') ~= nil
            and i3d:find('name="pennantRed"', 1, true) ~= nil and i3d:find('name="col"', 1, true) ~= nil
            and (xml:find("<eqCornerSide>", 1, true) ~= nil) == corner)
    end
    -- the placed corners are looked over each second (onPostLoad never came for the choice in game)
    -- the flags sit under the i3d's top node, a level below the placeable's root
    local nodes = { root = { "top" }, top = { "red", "white" }, red = { x = 2.45, ry = 0 }, white = { x = -2.45, ry = 0 } }
    local saved = { getNumOfChildren, getChildAt, getName, getTranslation, setTranslation, setRotation, g_currentMission, g_time, g_gui }
    getNumOfChildren = function(n) return (n == "root" and 1) or (n == "top" and 2) or 0 end
    getChildAt = function(n, i) return nodes[n][i + 1] end
    getName = function(n) return ({ red = "eqFlagsRed", white = "eqFlagsWhite" })[n] or n end
    getTranslation = function(n) return nodes[n].x, 0, 0 end
    setTranslation = function(n, x) nodes[n].x = x end
    setRotation = function(n, _, ry) nodes[n].ry = ry end
    local corner = { rootNode = "root", configFileName = modsDir .. "FS25_RealisticEquestrian/placeables/xcJumps/xcCornerLog.xml",
        configurations = { eqCornerSide = EqXcCorners.LEFT } }
    g_currentMission, g_time, g_gui = { placeableSystem = { placeables = { corner } } }, 5000, nil
    EqXcCorners.scannedAt = nil
    EqXcCorners.update()
    check("a placed Point left corner gets its flags swapped by the scan", nodes.red.x == -2.45 and nodes.white.x == 2.45
        and math.abs(nodes.red.ry - math.pi) < 1e-9 and corner.eqCornerSide == EqXcCorners.LEFT)
    getNumOfChildren, getChildAt, getName, getTranslation, setTranslation, setRotation, g_currentMission, g_time, g_gui = unpack(saved, 1, 9)
    EqXcCorners.scannedAt = nil
    check("the Corner choice has its texts", en:find('name="eq_config_corner"', 1, true) ~= nil
        and en:find('name="eq_config_cornerRight"', 1, true) ~= nil and en:find('name="eq_config_cornerLeft"', 1, true) ~= nil)
end
dofile("scripts/facilities/EqPlaceAnywhere.lua")
check("only our cross country pieces skip the land rule",
    EqPlaceAnywhere.isOurs("C:\\mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\courseFlags.xml")
    and EqPlaceAnywhere.isOurs(modsDir .. "FS25_RealisticEquestrian/placeables/xcJumps/xcDropWall12.xml")
    and not EqPlaceAnywhere.isOurs(modsDir .. "FS25_RealisticEquestrian/placeables/dressageArena/dressageArena20x40.xml")
    and not EqPlaceAnywhere.isOurs("data/placeables/brandless/fences/US/fence05/fence05.xml")
    and not EqPlaceAnywhere.isOurs(modsDir .. "FS25_OtherMod/placeables/xcJumps/xcLogPile.xml")
    and not EqPlaceAnywhere.isOurs(nil))
do
    local land = EqPlaceAnywhere.landErrors({ NOT_OWNED_FARMLAND = 3, STORE_PLACE = 4, RESTRICTED_ZONE = 5, NO_ACCESS = 6, UNKNOWN = 7, LANDSCAPING = 8 })
    check("land ownership errors are picked out by name", land[3] == "NOT_OWNED_FARMLAND" and land[4] == nil and land[5] == nil and land[6] == nil and land[7] == nil and land[8] == nil)
end
check("height guides show in construction mode and while editing a course only",
    EqXcFlags.wantGuides(true, false) and EqXcFlags.wantGuides(false, true) and not EqXcFlags.wantGuides(false, false))
dofile("scripts/facilities/EqXcHide.lua")
do
    local S, G, H = EqXcHide.SHOWN, EqXcHide.GHOST, EqXcHide.HIDDEN
    check("cross country pieces hide unless building, editing a course or in a round",
        EqXcHide.wantMode({}) == H and EqXcHide.wantMode({ construction = true }) == S
        and EqXcHide.wantMode({ editing = true }) == G and EqXcHide.wantMode({ round = true }) == EqXcHide.RIDER
        and EqXcHide.wantMode({ construction = true, editing = true }) == S and EqXcHide.wantMode({ multiplayer = true }) == S)
    check("pieces show only from a round's countdown to its result, not on the way to the start",
        not EqXcHide.roundShows(nil) and not EqXcHide.roundShows("approach")
        and EqXcHide.roundShows("countdown") and EqXcHide.roundShows("running") and EqXcHide.roundShows("done"))
    check("the rider bit is the first one no collision flag uses, bit 31 last",
        EqXcHide.pickRiderBit({ DEFAULT = 1, STATIC_OBJECT = 2 }) == 30
        and EqXcHide.pickRiderBit({ A = 2 ^ 30, B = 2 ^ 29 + 1 }) == 28
        and EqXcHide.pickRiderBit({ ALL = 2 ^ 32 - 1 }) == 30
        and EqXcHide.pickRiderBit(nil) == 30 and EqXcHide.hasBit(0x1034, 4) and not EqXcHide.hasBit(0x1034, 3))
    do
        local saved = { CollisionFlag, EqXcHide.riderBit }
        CollisionFlag, EqXcHide.riderBit = { ANIMAL = 2 ^ 20 }, nil
        local horse = { spec_cctdrivable = { movementCollisionGroup = 2 ^ 20 } }
        local given = EqXcHide.setRider(horse)
        local inRound = horse.spec_cctdrivable.movementCollisionGroup == 2 ^ 20 + 2 ^ 30
        EqXcHide.setRider(horse)
        local once = horse.spec_cctdrivable.movementCollisionGroup == 2 ^ 20 + 2 ^ 30
        EqXcHide.setRider(nil)
        check("only the horse in a round gets the rider bit, and gives it back after",
            given and inRound and once and horse.spec_cctdrivable.movementCollisionGroup == 2 ^ 20 and EqXcHide.riderVehicle == nil)
        local saidOld = EqXcHide.loggedRider
        EqXcHide.loggedRider = true
        check("a horse without a CCT group can't take the bit, so the pieces stay solid for everyone",
            EqXcHide.setRider({}) == false and EqXcHide.setRider(nil) == true)
        EqXcHide.loggedRider = saidOld
        CollisionFlag, EqXcHide.riderBit = saved[1], saved[2]
    end
    local xc = EqCourse.CROSS_COUNTRY
    check("traffic is off only while a cross country round runs",
        EqXcHide.wantsTrafficOff(xc, "running") and not EqXcHide.wantsTrafficOff(xc, "countdown") and not EqXcHide.wantsTrafficOff(xc, "go")
        and not EqXcHide.wantsTrafficOff(xc, "approach") and not EqXcHide.wantsTrafficOff(xc, "done")
        and not EqXcHide.wantsTrafficOff(nil, "running") and not EqXcHide.wantsTrafficOff(xc, nil))
    check("Disappearing: No is a cross country piece's second choice, stored as always visible",
        EqXcHide.isAlwaysVisible({ eqAlwaysVisible = 2 }) and not EqXcHide.isAlwaysVisible({ eqAlwaysVisible = 1 })
        and not EqXcHide.isAlwaysVisible({}) and not EqXcHide.isAlwaysVisible(nil))
    local mod = "C:/mods/FS25_RealisticEquestrian/placeables/"
    check("cross country pieces disappear by default, our show jumps only when bought Disappearing",
        EqXcHide.disappears(mod .. "xcJumps/xcLogPile.xml", {}) and not EqXcHide.disappears(mod .. "xcJumps/xcLogPile.xml", { eqAlwaysVisible = 2 })
        and EqXcHide.disappears(mod .. "xcJumps/courseFlags.xml", { eqAlwaysVisible = 2 })
        and not EqXcHide.disappears(mod .. "showJumps/showJumpOxer.xml", {}) and not EqXcHide.disappears(mod .. "showJumps/showJumpOxer.xml", { eqDisappearing = 1 })
        and EqXcHide.disappears(mod .. "showJumps/showJumpUpright.xml", { eqDisappearing = 2 }))
    local flags = io.open("placeables/xcJumps/courseFlags.xml"):read("*a")
    check("the flag fence always hides: no Always visible choice", flags:find("eqAlwaysVisible", 1, true) == nil
        and flags:find("eq_shop_xcFlagsHidden_function", 1, true) ~= nil)
    check("the flag fence has one guide line segment, kept as BAR_90 for saved fences",
        select(2, flags:gsub("<segment ", "")) == 3 and flags:find('id="BAR_90"', 1, true) ~= nil
        and flags:find('id="BAR_60"', 1, true) == nil and flags:find('id="BAR_120"', 1, true) == nil)
    local i3d = io.open("placeables/xcJumps/courseFlags.i3d"):read("*a")
    check("the guide line lies on the ground", i3d:find('name="eqXcLine"', 1, true) ~= nil and i3d:find("eqXcBar", 1, true) == nil)
    local construction, round = { construction = true }, { round = true }
    check("in a round the flag fence is ridden through, other pieces are solid",
        EqXcHide.modeFor(S, true, round) == G and EqXcHide.modeFor(S, false, round) == S
        and EqXcHide.modeFor(EqXcHide.RIDER, true, round) == G and EqXcHide.modeFor(EqXcHide.RIDER, false, round) == EqXcHide.RIDER
        and EqXcHide.modeFor(S, true, construction) == S and EqXcHide.modeFor(S, true, { multiplayer = true }) == S
        and EqXcHide.modeFor(H, true, {}) == H and EqXcHide.modeFor(G, true, { editing = true }) == G)
    do
        local saved = EqPlinths
        local onDeck = true
        EqPlinths = { holdsMachine = function() return onDeck end }
        check("a machine on its deck keeps a shown drop wall, never brings a hidden one back",
            EqXcHide.keepsForMachine({ eqXcMode = S }) and EqXcHide.keepsForMachine({ eqXcMode = EqXcHide.RIDER }) and EqXcHide.keepsForMachine({})
            and not EqXcHide.keepsForMachine({ eqXcMode = H }) and not EqXcHide.keepsForMachine({ eqXcMode = G }))
        onDeck = false
        check("nothing on the deck: the drop wall hides as usual", not EqXcHide.keepsForMachine({ eqXcMode = S }))
        EqPlinths = saved
    end
    for _, name in ipairs({ "xcLogPile", "xcLogPileSmall", "xcDropWall08", "xcDropWall12", "xcDropWall16",
        "xcCornerPlank", "xcCornerLog", "xcRollTopQuarter", "xcRollTopHalf", "xcTable", "xcBigLog" }) do
        local text = io.open("placeables/xcJumps/" .. name .. ".xml"):read("*a")
        local choices = select(2, text:gsub("<eqAlwaysVisibleConfiguration ", ""))
        check(name .. " offers Disappearing, Yes first", choices == 2
            and text:find('<eqAlwaysVisibleConfiguration name="$l10n_ui_yes"', 1, true) < text:find('<eqAlwaysVisibleConfiguration name="$l10n_ui_no"', 1, true)
            and text:find("eq_shop_xcHidden_function", 1, true) ~= nil)
    end
    for _, name in ipairs({ "showJumpUpright", "showJumpOxer" }) do
        local text = io.open("placeables/showJumps/" .. name .. ".xml"):read("*a")
        local choices = select(2, text:gsub("<eqDisappearingConfiguration ", ""))
        check(name .. " offers Disappearing, No first", choices == 2
            and text:find('<eqDisappearingConfiguration name="$l10n_ui_no"', 1, true) < text:find('<eqDisappearingConfiguration name="$l10n_ui_yes"', 1, true)
            and text:find("eq_shop_showJumpHidden_function", 1, true) ~= nil)
    end
end
do
    -- Every shop item is in the mod, with its i3d, shop image and name.
    local modDesc = io.open("modDesc.xml"):read("*a")
    local en = io.open("translations/translation_en.xml"):read("*a")
    local items = 0
    for xml in modDesc:gmatch('<storeItem xmlFilename="([^"]+)"') do
        items = items + 1
        local file = io.open(xml)
        local text = file ~= nil and file:read("*a") or ""
        if file ~= nil then file:close() end
        local i3d = text:match("<filename>([^<]+)</filename>")
        local image = text:match("<image>([^<]+)</image>")
        local name = text:match("<name>%$l10n_([^<]+)</name>")
        local function exists(path) local f = path and io.open(path) if f then f:close() return true end return false end
        check("shop item " .. xml .. " is complete", exists(i3d) and exists(image) and name ~= nil
            and en:find('name="' .. name .. '"', 1, true) ~= nil)
    end
    check("the shop items are listed", items >= 8)
end

local points = EqFacility.dedupe({
    { kind = "jumps", x = 0, z = 0 }, { kind = "jumps", x = 0.5, z = 0 }, { kind = "jumps", x = 0, z = 12 },
}, 2)
check("a prefab and its model count as one fence", #points == 2)

local noneOwned, noneRidden = EqFacility.boosts(facilities, {}, nil)
check("no facilities, no boost", noneOwned.agility == 0 and noneRidden.agility == 0)
local hallOwned, hallRidden = EqFacility.boosts(facilities, { indoorArena = 1 }, { indoorArena = 0.5 })
check("an owned hall speeds staff up", math.abs(hallOwned.agility - 0.10) < 1e-9 and hallOwned.speed == 0)
check("riding half the day in it adds half its ridden share", math.abs(hallRidden.agility - 0.175) < 1e-9)
local threeJumps = EqFacility.boosts(facilities, { jumps = 3 }, nil)
check("half a jump course gives half the bonus", math.abs(threeJumps.agility - 0.05) < 1e-9)
local everything = EqFacility.boosts(facilities, { indoorArena = 2, ridingCentre = 1, outdoorArena = 1, roundPen = 1, jumps = 20 },
    { indoorArena = 1, ridingCentre = 1, jumps = 1 })
check("owned shares are capped", everything.agility <= facilities.ownedCap + 1e-9 and everything.temperament <= facilities.ownedCap + 1e-9)
local _, everythingRidden = EqFacility.boosts(facilities, { indoorArena = 1, ridingCentre = 1, jumps = 6 }, { indoorArena = 1, ridingCentre = 1, jumps = 1 })
check("ridden shares are capped", everythingRidden.agility <= facilities.riddenCap + 1e-9)
check("a jump course helps show jumping", EqFacility.eventBonus(facilities, { jumps = 6 }, "showJumping") > 0
    and EqFacility.eventBonus(facilities, { jumps = 6 }, "raceShort") == 0)
check("event bonus is capped", EqFacility.eventBonus(facilities, { indoorArena = 1, ridingCentre = 1, jumps = 6 }, "showJumping") <= facilities.eventCap + 1e-9)
local hall = facilities.kindByName.indoorArena
local improved = EqFacility.improvedStats(hall)
check("a hall improves agility and temperament first", (improved[1] == "agility" or improved[1] == "temperament") and #improved == 3)

local insideSheet = ridden("canter", 100000)
EqTraining.addInside(insideSheet, "indoorArena", 25000)
check("inside share is time inside over time ridden", math.abs(EqFacility.insideShares(insideSheet).indoorArena - 0.25) < 1e-9)

-- A facility speeds training up; riding inside speeds the player's riding up more.
local plain, faster, inside = horse("balanced", 10), horse("balanced", 10), horse("balanced", 10)
local day = { riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1 }
EqTraining.applyDay(plain, cap70, day)
EqTraining.applyDay(faster, cap70, { riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1, facilityOwned = hallOwned })
check("an owned facility speeds staff training", faster.trained.agility > plain.trained.agility
    and faster.trained.speed == plain.trained.speed)
local riddenPlain, riddenInside = horse("balanced", 10), horse("balanced", 10)
local function jumpedDay()
    local sheet = ridden("canter", 100000)
    sheet.focused.agility = 1.5
    return sheet
end
EqTraining.applyDay(riddenPlain, cap70, { sheet = jumpedDay(), riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1, facilityOwned = hallOwned })
EqTraining.applyDay(riddenInside, cap70, { sheet = jumpedDay(), riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1,
    facilityOwned = hallOwned, facilityRidden = hallRidden })
check("riding inside trains faster still", riddenInside.trained.agility > riddenPlain.trained.agility)


-- Feeds: the map's horse groups are rewritten from data/feeds.xml.
local feeds = EqFeed.read(TestXML.load("data/feeds.xml"))
local function namesOf(group)
    local set = {}
    for _, name in ipairs(group.names) do set[name] = true end
    return set
end
local function groupWith(groups, name)
    for _, group in ipairs(groups) do if namesOf(group)[name] then return group end end
end

-- Geistal's horse groups. Geistal calls its apples APPLE_GT; there is no plain APPLE.
local geistalKnown = {}
for name in ("OAT SORGHUM BARLEY WINTERBARLEY MAIZE WHEAT WINTERWHEAT SPELT TRITICALE RYE CARROT PARSNIP BEETROOT APPLE_GT "
    .. "DRYGRASS_WINDROW GRASS_WINDROW ALFALFA_WINDROW DRYALFALFA_WINDROW CLOVER_WINDROW DRYCLOVER_WINDROW ALFALFA_CHAFF CLOVER_CHAFF"):gmatch("%S+") do
    geistalKnown[name] = true
end
local geistal = EqFeed.planGroups({
    { names = { "OAT", "SORGHUM" } },
    { names = { "DRYGRASS_WINDROW", "GRASS_WINDROW", "ALFALFA_WINDROW", "DRYALFALFA_WINDROW", "CLOVER_WINDROW", "DRYCLOVER_WINDROW" } },
    { names = { "CARROT", "PARSNIP", "BEETROOT" } },
}, feeds, function(name) return geistalKnown[name] == true end)
check("sorghum is no longer a horse feed", groupWith(geistal, "SORGHUM") == nil)
check("barley joins the oats", groupWith(geistal, "BARLEY") == geistal[1] and groupWith(geistal, "MAIZE") == geistal[1])
check("winter crops join too", groupWith(geistal, "WINTERBARLEY") == geistal[1] and groupWith(geistal, "WINTERWHEAT") == geistal[1])
check("Geistal's apples are a treat", groupWith(geistal, "APPLE_GT") == geistal[3])
check("an unknown fill type is not added", groupWith(geistal, "APPLE") == nil)
check("chaff goes with the hay", groupWith(geistal, "ALFALFA_CHAFF") == geistal[2])
check("no group is invented when the map has all three", #geistal == 3)

-- A map whose horses only eat sorghum and hay: the emptied group goes, a treat group is made.
local sparse = EqFeed.planGroups({ { names = { "SORGHUM" } }, { names = { "DRYGRASS_WINDROW" } } }, feeds,
    function(name) return name == "OAT" or name == "CARROT" or name == "APPLE" or name == "DRYGRASS_WINDROW" end)
local oatGroup, appleGroup = groupWith(sparse, "OAT"), groupWith(sparse, "APPLE")
check("a map without the kind gets a new group", oatGroup ~= nil and oatGroup.isNew and oatGroup.group.name == "grain")
check("the emptied sorghum group is dropped", #sparse == 3, tostring(#sparse))
check("Orchards and Greenhouses apples are a treat", appleGroup ~= nil and appleGroup == groupWith(sparse, "CARROT"))

-- Boosts: hay gives nothing, every feed in the trough adds its full boost, carrots and apples count once.
local function near(a, b) return math.abs(a - b) < 1e-9 end
local hayOnly = EqFeed.dietBoost({ DRYGRASS_WINDROW = 5000 }, feeds)
check("hay gives no boost", hayOnly.stamina == 0 and hayOnly.speed == 0 and hayOnly.agility == 0 and hayOnly.temperament == 0)
local oats = EqFeed.dietBoost({ DRYGRASS_WINDROW = 5000, OAT = 100 }, feeds)
check("oats: small stamina and temperament", near(oats.stamina, 0.10) and near(oats.temperament, 0.10) and oats.speed == 0)
local barley = EqFeed.dietBoost({ BARLEY = 100 }, feeds)
check("barley: moderate agility and stamina", near(barley.agility, 0.20) and near(barley.stamina, 0.20))
check("corn: strong speed", near(EqFeed.dietBoost({ MAIZE = 1 }, feeds).speed, 0.30))
check("carrots: strong temperament", near(EqFeed.dietBoost({ CARROT = 1 }, feeds).temperament, 0.30))
check("apples match carrots", near(EqFeed.dietBoost({ APPLE_GT = 1 }, feeds).temperament, 0.30))
local mixed = EqFeed.dietBoost({ OAT = 50, BARLEY = 10, MAIZE = 50, CARROT = 10 }, feeds)
check("oats, barley and corn stack", near(mixed.speed, 0.30) and near(mixed.stamina, 0.30) and near(mixed.agility, 0.20))
check("grain and treats add up", near(mixed.temperament, 0.10 + 0.30))
local sweet = EqFeed.dietBoost({ CARROT = 10, APPLE = 10, APPLE_GT = 10 }, feeds)
check("carrots and apples do not stack", near(sweet.temperament, 0.30), string.format("%.2f", sweet.temperament))
check("an empty trough gives nothing", EqFeed.dietBoost({ MAIZE = 0 }, feeds).speed == 0)

-- The boost speeds training up, and gives nothing on a day without work.
local function trainedSpeed(feedBoost, sheet)
    local record = { trained = { stamina = 30, speed = 30, agility = 30, temperament = 30 }, focus = "balanced", idleDays = 0 }
    local ceilings = { stamina = 80, speed = 80, agility = 80, temperament = 80 }
    EqTraining.applyDay(record, ceilings, { sheet = sheet, riding = 0, ageMonths = 60, timeAdjustment = 1 / 30, feedBoost = feedBoost })
    return record.trained.speed
end
-- Riding trains no speed while the exertion system is tested, so jumping and barley stand in.
do
    local function jumped()
        local sheet = ridden("canter", 100000)
        sheet.focused.agility = 1
        return sheet
    end
    local function trainedAgility(feedBoost, sheet)
        local record = { trained = { stamina = 30, speed = 30, agility = 30, temperament = 30 }, focus = "balanced", idleDays = 0 }
        local ceilings = { stamina = 80, speed = 80, agility = 80, temperament = 80 }
        EqTraining.applyDay(record, ceilings, { sheet = sheet, riding = 0, ageMonths = 60, timeAdjustment = 1 / 30, feedBoost = feedBoost })
        return record.trained.agility
    end
    local plain, barley = trainedAgility(nil, jumped()), trainedAgility(EqFeed.dietBoost({ BARLEY = 1 }, feeds), jumped())
    check("barley makes jumping train agility faster", barley > plain and near((barley - 30) / (plain - 30), 1.20),
        string.format("%.4f vs %.4f", barley, plain))
end
check("feed alone trains nothing", trainedSpeed(EqFeed.dietBoost({ MAIZE = 1 }, feeds), nil) == 30)

-- Pen food rows: each group is named for what it mostly holds, and lists the stats it can boost.
check("Geistal's groups are hard feed, hay and treats", EqFeed.groupKind(geistal[1].names, feeds) == "grain"
    and EqFeed.groupKind(geistal[2].names, feeds) == "hay" and EqFeed.groupKind(geistal[3].names, feeds) == "treat")
check("a map's own extra feed does not decide the group", EqFeed.groupKind({ "MINERAL_FEED", "OAT" }, feeds) == "grain")
check("hard feed can boost every stat", #EqFeed.boostedStats(geistal[1].names, feeds) == 4)
check("hay boosts nothing", #EqFeed.boostedStats(geistal[2].names, feeds) == 0)
local treatStats = EqFeed.boostedStats(geistal[3].names, feeds)
check("treats boost temperament", #treatStats == 1 and treatStats[1] == "temperament")
check("strength marks: small, moderate, strong", EqFeed.strengthMarks(0.10) == "+" and EqFeed.strengthMarks(0.20) == "++"
    and EqFeed.strengthMarks(0.30) == "+++" and EqFeed.strengthMarks(0.40) == "+++")
check("no boost, no marks", EqFeed.strengthMarks(0) == "" and EqFeed.strengthMarks(nil) == "")
local grainBest = EqFeed.bestBoost(geistal[1].names, feeds)
check("hard feed's best: corn's speed, barley's stamina and agility, oats' temperament", near(grainBest.speed, 0.30)
    and near(grainBest.stamina, 0.20) and near(grainBest.agility, 0.20) and near(grainBest.temperament, 0.10))

-- Pen food rows: oats, barley and corn get a row each; the rest of the grain only while it is fed.
local function rowNames(rows)
    local out = {}
    for _, row in ipairs(rows) do table.insert(out, (row.row or "rest") .. "=" .. row.value) end
    return table.concat(out, " ")
end
local grainRows = EqFeed.splitRows(geistal[1].names, { OAT = 100, MAIZE = 50, WINTERBARLEY = 5 }, feeds)
check("oats, barley and corn get a row each", rowNames(grainRows) == "eq_feedRow_oats=100 eq_feedRow_barley=5 eq_feedRow_corn=50",
    rowNames(grainRows))
local withWheat = EqFeed.splitRows(geistal[1].names, { WHEAT = 20 }, feeds)
check("other grain shows while it is fed", rowNames(withWheat) == "eq_feedRow_oats=0 eq_feedRow_barley=0 eq_feedRow_corn=0 rest=20",
    rowNames(withWheat))
local hayRows = EqFeed.splitRows(geistal[2].names, {}, feeds)
check("a group without rows stays one row", #hayRows == 1 and hayRows[1].row == nil)

-- RLRM's message log: our ids go into RLRM's real RLMessage, and lines land in the horse's husbandry.
-- In its own function: the main chunk is close to Lua's 200-local limit.
local function messageLogTests()
    local rlrmEnv = { RLConstants = { SEVERITY = { INFO = "info", SUCCESS = "success", NOTICE = "notice", WARNING = "warning" } } }
    RLConstants = rlrmEnv.RLConstants
    dofile(rlrmPath .. "/scripts/messaging/RLMessage.lua")
    rlrmEnv.RLMessage = RLMessage

    local texts = { rl_message_eqText = "%s", rl_messageTitle_eqCompetition = "Competition" }
    local savedI18n, savedMission, savedEnv = g_i18n, g_currentMission, EqRLRM.env
    g_i18n = { texts = {}, hasText = function(_, key) return texts[key] ~= nil end, getText = function(_, key) return texts[key] end }
    _G.g_i18n = g_i18n
    EqRLRM.env = rlrmEnv
    dofile("scripts/core/EqMessages.lua")

    local function husbandry(animals)
        local logged = {}
        return { logged = logged, spec_husbandryAnimals = { getClusters = function() return animals end },
            addRLMessage = function(_, id, animal, args) table.insert(logged, { id = id, animal = animal, args = args }) end }
    end
    local horse = { isHorse = function() return true end, getIdentifiers = function() return "GB 1 42" end }
    local cow = { isHorse = function() return false end }
    local cows, stable = husbandry({ cow }), husbandry({ horse })
    rlrmEnv.RLAnimalQuery = { listHusbandriesForFarm = function() return { cows, stable } end }

    g_currentMission = { getIsServer = function() return true end }
    EqMessages.post(1, "EQ_PLACED", "Not yet installed", horse)
    check("nothing is logged before install", #stable.logged == 0)

    check("message ids install", EqMessages.install())
    local placed = RLMessage.EQ_PLACED
    check("a placing is a success line in the Competition group",
        placed ~= nil and placed.severity == "success" and placed.title == "eqCompetition" and placed.text == "eqText")
    check("RLRM's own ids are untouched", RLMessage.DEATH ~= nil and RLMessage.DEATH.text == "death")
    check("every id has a real severity", (function()
        for id in pairs(EqMessages.TYPES) do
            if RLMessage[id] == nil or RLMessage[id].severity == nil then return false end
        end
        return true
    end)())
    check("our texts reach the global table", g_i18n.texts.rl_message_eqText == "%s")

    EqMessages.post(1, "EQ_PLACED", "Star finished 1 of 8 in Dressage, winning $500.", horse)
    check("an unhoused horse's line goes in the farm's pen with horses", #stable.logged == 1 and #cows.logged == 0)
    check("the line carries the sentence and the horse",
        stable.logged[1] ~= nil and stable.logged[1].args[1] == "Star finished 1 of 8 in Dressage, winning $500."
            and stable.logged[1].animal == "GB 1 42")

    local home = husbandry({})
    horse.clusterSystem = { owner = home }
    EqMessages.post(1, "EQ_INJURED", "Star was injured.", horse)
    check("a horse's line goes in its own husbandry", #home.logged == 1 and home.logged[1].id == "EQ_INJURED")

    EqMessages.post(1, "NOT_OURS", "x", horse)
    check("unknown ids are not logged", #home.logged == 1)

    g_currentMission = { getIsServer = function() return false end }
    EqMessages.post(1, "EQ_INJURED", "Star was injured.", horse)
    check("clients don't log; the server's line syncs to them", #home.logged == 1)

    g_i18n, g_currentMission, EqRLRM.env = savedI18n, savedMission, savedEnv
    _G.g_i18n = savedI18n
end
messageLogTests()

-- Texts looked up without a mod name: the money popup and Finances page ask the game's I18N
-- for "eq_money_*" and "finance_eq*" with no mod name, while our texts live under our mod name.
-- A stand-in for the game's I18N, a mod proxy, and a mod environment whose _G is its own table.
EqTestI18N = function()
    local savedI18N, savedI18n, savedMod = I18N, g_i18n, EqI18N.MOD_NAME
    I18N = {}
    I18N.__index = I18N
    function I18N:getText(text, modEnv)
        local env = modEnv ~= nil and self.modEnvironments[modEnv] or nil
        if env ~= nil and env.texts[text] ~= nil then return env.texts[text] end
        return self.texts[text] or string.format("Missing '%s' in l10n_en.xml", text)
    end
    function I18N:hasText(text, modEnv)
        local env = modEnv ~= nil and self.modEnvironments[modEnv] or nil
        return (env ~= nil and env.texts[text] ~= nil) or self.texts[text] ~= nil
    end
    local hadUtils = Utils
    Utils = Utils or {}
    local hadOverwritten = Utils.overwrittenFunction
    Utils.overwrittenFunction = hadOverwritten or function(old, new)
        return function(self, ...) return new(self, old, ...) end
    end

    local game = setmetatable({ texts = { ok = "OK" }, modEnvironments = {} }, I18N)
    local proxy = { texts = { eq_money_entryFees = "Competition Entry Fees", eq_money_transport = "Horse Transport" } }
    game.modEnvironments.FS25_RealisticEquestrian = proxy
    proxy.hasText = function(_, key) return game:hasText(key, "FS25_RealisticEquestrian") end
    proxy.getText = function(_, key) return game:getText(key, "FS25_RealisticEquestrian") end

    check("without the fix, a modless lookup is missing", game:getText("eq_money_entryFees"):find("Missing") ~= nil)

    -- The mod sees its proxy as g_i18n and as _G.g_i18n; the real global sits behind __index.
    local modEnv = setmetatable({ g_i18n = proxy }, { __index = setmetatable({ g_i18n = game }, { __index = _G }) })
    modEnv._G = modEnv
    setfenv(EqI18N.globalI18N, modEnv)
    check("the real global I18N is found past the mod proxy", EqI18N.globalI18N() == game)

    g_i18n = proxy
    EqI18N.MOD_NAME = "FS25_RealisticEquestrian"
    EqI18N.isInstalled = false
    check("the I18N hook installs", EqI18N.install())
    EqI18N.share({ "eq_money_entryFees", "eq_money_transport" }, { finance_eqEntryFees = "eq_money_entryFees" })
    check("the popup finds the entry fee title", game:getText("eq_money_entryFees") == "Competition Entry Fees")
    check("the popup finds the transport title", game:getText("eq_money_transport") == "Horse Transport")
    check("the Finances row finds its title", game:getText("finance_eqEntryFees") == "Competition Entry Fees")
    check("the text is in the real global table", game.texts.eq_money_transport == "Horse Transport")

    -- The hook alone, as when our texts load after the copy: clear the copy and look again.
    game.texts.eq_money_entryFees, game.texts.finance_eqEntryFees = nil, nil
    check("the hook alone finds the title", game:getText("eq_money_entryFees") == "Competition Entry Fees")
    check("the hook alone finds the Finances key", game:getText("finance_eqEntryFees") == "Competition Entry Fees")
    check("hasText sees routed keys", game:hasText("finance_eqEntryFees"))
    check("other keys are untouched", game:getText("ok") == "OK" and game:getText("nope"):find("Missing") ~= nil)

    setfenv(EqI18N.globalI18N, _G)
    I18N, g_i18n, EqI18N.MOD_NAME = savedI18N, savedI18n, savedMod
    Utils.overwrittenFunction = hadOverwritten
    Utils = hadUtils
    EqI18N.routed, EqI18N.isInstalled = {}, false
end
EqTestI18N()
EqTestI18N = nil

-- Menu paging reset. A minimal paging element with the base game's updatePageMapping logic.
local function newPaging(n)
    local paging = { pages = {}, idPageHash = {}, currentPageIndex = 1, currentPageMappingIndex = 1 }
    for i = 1, n do
        local page = { id = "P" .. i, disabled = false, mappingIndex = i }
        paging.pages[i] = page
        paging.idPageHash[page.id] = page
    end
    function paging:updatePageMapping()
        self.pageMapping = {}
        for i, page in ipairs(self.pages) do
            if not page.disabled then
                table.insert(self.pageMapping, i)
                page.mappingIndex = #self.pageMapping
            else
                page.mappingIndex = 1
            end
        end
    end
    function paging:setPageIdDisabled(id, disabled)
        self.idPageHash[id].disabled = disabled
        self:updatePageMapping()
    end
    return paging
end
-- The Transfer view left only page 9 enabled and current.
local stale = newPaging(10)
for i = 1, 10 do stale.pages[i].disabled = (i ~= 9) end
stale.currentPageIndex = 9
stale:updatePageMapping()
local menu = { pagingElement = stale, openMode = "full", eqLastPagingMode = "trailer", restorePageScrollOffset = 3 }
EqMenuPaging.beforeUpdatePages(menu)
check("paging reset enables every page", #stale.pageMapping == 10)
check("paging reset moves to page 1", stale.currentPageIndex == 1 and stale.currentPageMappingIndex == 1)
check("paging reset unmutes updates", stale.neuterPageUpdates == false)
check("paging reset clears the tab scroll", menu.restorePageScrollOffset == 0)
check("paging remembers the mode", menu.eqLastPagingMode == "full")
-- Same mode again: left alone.
stale.pages[3].disabled = true
stale.currentPageIndex = 4
EqMenuPaging.beforeUpdatePages(menu)
check("same mode leaves paging alone", stale.pages[3].disabled and stale.currentPageIndex == 4)
-- First open after load: nothing to reset.
local fresh = { pagingElement = newPaging(3), openMode = "trailer" }
fresh.pagingElement.currentPageIndex = 2
EqMenuPaging.beforeUpdatePages(fresh)
check("first open leaves paging alone", fresh.pagingElement.currentPageIndex == 2 and fresh.eqLastPagingMode == "trailer")
check("reset refuses a missing paging element", EqMenuPaging.reset({}) == false)
-- Transfer's single tab was centred; the full tab list must not keep that offset.
local tabbed = { pagingElement = newPaging(3), openMode = "full", eqLastPagingMode = "full",
    pagingTabList = { listItemAlignmentOffset = 0.35 } }
EqMenuPaging.beforeUpdatePages(tabbed)
check("tab list centring offset cleared before updatePages", tabbed.pagingTabList.listItemAlignmentOffset == 0)
check("clearing the tab offset copes with no tab list", EqMenuPaging.clearTabOffset({}) == false)


-- Injuries as RLRM conditions: data/injuries.xml in RLRM's own format, run through RLRM's parser
-- and its progression driver from the checkout, with only its logger and string.split stubbed.
local function injuryTests()
    local injuryXML = TestXML.load("data/injuries.xml")
    local info = EqInjury.readInfo(injuryXML)
    local translations = io.open("translations/translation_en.xml"):read("*a")
    for _, injury in ipairs(config.injuries) do
        local title = EqInjury.titleFor(injury.name)
        check("injury " .. injury.name .. " has healing times", info[injury.name] ~= nil and info[injury.name].title == title)
        check("injury " .. injury.name .. " has its texts", translations:find('name="eq_injury_' .. injury.name .. '"', 1, true) ~= nil
            and translations:find('name="rl_disease_' .. title .. '"', 1, true) ~= nil)
        check("injury title round trip " .. injury.name, EqInjury.nameFor(title) == injury.name)
        local i = info[injury.name]
        if i ~= nil then
            check("treating " .. injury.name .. " is quicker than resting", (i.treatDays ~= nil and 1 or i.treatMonths) < i.restMonths
                or (i.treatDays ~= nil and i.restMonths >= 1))
        end
    end
    check("RLRM's own diseases are not injuries", EqInjury.nameFor("colic") == nil and EqInjury.nameFor("eqInjury") == nil)
    check("the day courses", info.bruisedSole.treatDays == 1 and info.abscess.treatDays == 1 and info.overreach.treatDays == 1
        and info.tendon.treatDays == nil)

    -- Clock maths.
    check("an injury on our clock lasts its months in days", EqInjury.clockFor(2, 100, 28) == 156 and EqInjury.clockFor(1.5, 10, 1) == 12)
    check("months left on our clock", EqInjury.monthsLeftOnClock(156, 128, 28) == 1 and EqInjury.monthsLeftOnClock(10, 20, 28) == 0)
    check("resting takes at least two days", EqInjury.restFor(1, 1) == 2 and EqInjury.restFor(1.5, 1) == 2
        and EqInjury.restFor(1, 2) == 1 and EqInjury.restFor(9, 1) == 9 and EqInjury.restFor(1, 28) == 1)
    check("whole months shown", EqInjury.wholeMonths(0.2) == 1 and EqInjury.wholeMonths(2) == 2 and EqInjury.wholeMonths(2.01) == 3)
    check("a retired horse pays 40%", EqInjury.fee(4000, true) == 1600 and EqInjury.fee(4000, false) == 4000)
    check("the Retire warnings say it is permanent, and there is no way back in game",
        translations:match('name="eq_ui_retireConfirm" text="[^"]*permanent') ~= nil
        and translations:match('name="eq_ui_retireConfirmInjured" text="[^"]*permanent') ~= nil
        and translations:find('eq_ui_unretire', 1, true) == nil)
    check("the event colic chance follows RLRM's age bands",
        EqInjury.monthlyChance({ { ageMonths = 11, perMonth = 0.003 }, { ageMonths = 12, perMonth = 0.006 } }, 6) == 0.003
        and EqInjury.monthlyChance({ { ageMonths = 11, perMonth = 0.003 }, { ageMonths = 12, perMonth = 0.006 } }, 60) == 0.006)

    -- Our own clock, with RLRM's diseases off: the injury heals on its day, whatever the date it began.
    local day = 40
    g_currentMission = { environment = { currentMonotonicDay = day, daysPerPeriod = 3 } }
    local record = { injury = { name = "soreBack", untilDay = 49 } }
    local healedOn
    for d = 40, 60 do
        g_currentMission.environment.currentMonotonicDay = d
        if EqInjury.daily(record, {}) then healedOn = d break end
    end
    check("a rest on our clock heals on its day", healedOn == 49 and record.injury == nil, tostring(healedOn))
    local old = { injury = { name = "tendon", monthsLeft = 2 } }
    g_currentMission.environment.currentMonotonicDay = 100
    EqInjury.daily(old, {})
    check("an old save's months turn into days", old.injury.untilDay == 106 and old.injury.monthsLeft == nil)
    check("months left while resting", EqInjury.monthsLeft(old, {}) == 2)
    g_currentMission = nil

    -- RLRM's parser and progression, from the checkout.
    RmLogging = { LOG_LEVEL = { TRACE = 5 }, getLogger = function()
        local quiet = function() end
        return { trace = quiet, debug = quiet, info = quiet, warning = quiet, error = quiet, level = 0 }
    end }
    string.split = string.split or function(text, sep)
        local parts = {}
        for part in (text .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do table.insert(parts, part) end
        return parts
    end
    for _, file in ipairs({ "RLDiseaseRecord", "RLDiseaseEffects", "RLDiseaseRates", "RLDiseaseFatality",
        "RLDiseaseProgression", "RLDiseaseDefinition", "RLDiseaseTransmission" }) do
        dofile(rlrmPath .. "/scripts/disease/" .. file .. ".lua")
    end
    local registry, warnings = RLDiseaseDefinition.parse(TestXML.load("data/injuries.xml"),
        { animalTypes = { HORSE = 7 }, i18n = { getText = function(_, key) return key end } })
    local list = {}
    for _, w in ipairs(warnings) do table.insert(list, tostring(w.title) .. ":" .. tostring(w.rule)) end
    check("RLRM's parser takes every injury without a warning", #warnings == 0, table.concat(list, " "))
    local count = 0
    for title, model in pairs(registry) do
        count = count + 1
        check(title .. " cannot spread", RLDiseaseTransmission.betaMonthly(model, 360, 0, 1) == 0
            and RLDiseaseTransmission.betaMonthly(model, 360, 0, 28) == 0)
        check(title .. " never kills", model.caseFatality == 0)
        check(title .. " never starts on its own", EqInjury.monthlyChance(model.infection, 60) == 0)
        check(title .. " is treatable", model.treatment ~= nil and model.treatment.outcome == "cure")
    end
    check("RLRM builds all eight injuries", count == 8, tostring(count))

    -- Tick a record through RLRM's driver: untreated it heals when its months are up; treated
    -- it heals when the course ends; a day course ends the next day. Every day count.
    local function heal(title, dpp, treat, dayCourse)
        local model = registry[title]
        local disease = RLDiseaseRecord.new(model, title)
        disease.state = RLDiseaseRecord.STATE.INFECTIOUS
        local running = false
        if treat then
            RLDiseaseRecord.enrolTreatment(disease, model.treatment)
            running = true
            if dayCourse then disease.treatmentMonthsRemaining = 1 / dpp end
        end
        local billed = 0
        for tick = 1, 400 do
            local _, detail = RLDiseaseProgression.advance(disease, model,
                { daysPerPeriod = dpp, vulnerability = 1, treatmentRunning = running, rng = function() return 0.5 end })
            if detail.served then
                local cost = model.treatment.cost
                if dayCourse then cost = cost * dpp end
                billed = billed + cost / dpp
            end
            if disease.state == RLDiseaseRecord.STATE.RECOVERED then return tick, billed end
        end
        return nil, billed
    end
    for _, dpp in ipairs({ 1, 3, 28 }) do
        local ticks = heal("eqInjuryTendon", dpp, false)
        check("an untreated tendon strain heals in 9 months at " .. dpp .. " day(s) a month", ticks == 9 * dpp, tostring(ticks))
        local treated, bill = heal("eqInjuryTendon", dpp, true)
        check("a treated tendon strain heals in 4 months at " .. dpp, treated == 4 * dpp, tostring(treated))
        check("and costs 4 x $4,000 at " .. dpp, math.abs(bill - 16000) < 1, tostring(bill))
        local dayTicks, dayBill = heal("eqInjuryBruisedSole", dpp, true, true)
        check("a bruised sole's day course takes one day at " .. dpp, dayTicks == 1, tostring(dayTicks))
        check("and costs a flat $400 at " .. dpp, math.abs(dayBill - 400) < 1e-6, tostring(dayBill))
        local abscess = heal("eqInjuryAbscess", dpp, false)
        check("an untreated abscess takes its month and a half at " .. dpp, abscess == math.ceil(1.5 * dpp - 1e-9), tostring(abscess))
    end

    -- The hook on RLRM's Disease.onDayChanged, at one day a month: no tick on the day it
    -- happened, healed the next day, and removed rather than left showing as immune.
    local fakeDisease = {}
    function fakeDisease.onDayChanged(disease, animal, deathEnabled, dpp)
        local instruction, detail = RLDiseaseProgression.advance(disease, disease.model,
            { daysPerPeriod = dpp, vulnerability = 1, treatmentRunning = disease.treatmentRunning, rng = function() return 0.5 end })
        return instruction, detail.served and disease.model.treatment.cost / dpp or 0, detail.treatment
    end
    Utils = Utils or { appendedFunction = function(a, b) return function(...) a(...) b(...) end end }
    local savedEnv, savedInstalled = EqRLRM.env, EqInjury.installed
    EqRLRM.env = { Disease = fakeDisease, DiseaseManager = { loadDiseases = function() end },
        RLDiseaseProgression = RLDiseaseProgression, RLDiseaseRecord = RLDiseaseRecord }
    EqInjury.installed = false
    EqInjury.install(function(_, fn) fn() end)
    g_currentMission = { environment = { currentMonotonicDay = 10, daysPerPeriod = 1 } }
    local sole = RLDiseaseRecord.new(registry.eqInjuryBruisedSole, "eqInjuryBruisedSole")
    sole.model = registry.eqInjuryBruisedSole
    sole.state = RLDiseaseRecord.STATE.INFECTIOUS
    sole.eqStartDay = 10
    local first = fakeDisease.onDayChanged(sole, {}, true, 1)
    check("an injury isn't ticked on the day it happened", first == "KEEP" and sole.state == "INFECTIOUS" and sole.monthsElapsed == 0)
    g_currentMission.environment.currentMonotonicDay = 11
    local second = fakeDisease.onDayChanged(sole, {}, true, 1)
    check("at one day a month a one-month rest still takes two days", second == "KEEP" and sole.state == "INFECTIOUS", tostring(second))
    check("the model keeps its authored month", registry.eqInjuryBruisedSole.durationMonths == 1)
    g_currentMission.environment.currentMonotonicDay = 12
    local third = fakeDisease.onDayChanged(sole, {}, true, 1)
    check("a healed injury is removed, not left immune", third == "REMOVE" and sole.state == "RECOVERED", tostring(third))
    -- RLRM's own Contracted and Cured lines are dropped for injuries, kept for its diseases.
    local posted = {}
    local fakeAnimal = { addMessage = function(_, id, args) table.insert(posted, id .. " " .. args[1]) end }
    EqRLRM.env.Animal = fakeAnimal
    local savedModels = EqInjury.models
    EqInjury.models = { bruisedSole = { name = "Bruised sole" } }
    EqInjury.installed = false
    EqInjury.install(function(_, fn) fn() end)
    fakeAnimal.addMessage({}, "DISEASE_CONTRACTED", { "Bruised sole" })
    fakeAnimal.addMessage({}, "DISEASE_CURED", { "Bruised sole" })
    fakeAnimal.addMessage({}, "DISEASE_CONTRACTED", { "Colic" })
    EqInjury.catching = true
    fakeAnimal.addMessage({}, "DISEASE_CONTRACTED", { "Colic" })
    EqInjury.catching = false
    check("RLRM's injury lines are dropped, its disease lines kept", #posted == 1 and posted[1] == "DISEASE_CONTRACTED Colic",
        table.concat(posted, ", "))
    EqInjury.models = savedModels
    g_currentMission = nil
    EqRLRM.env, EqInjury.installed = savedEnv, savedInstalled
end
injuryTests()
-- Animals page: RLRM's Manage Animals button for horse pens.
local function testAnimalsPageButton()
g_i18n = g_i18n or { getText = function(_, key) return key end }
local savedGet = EqRLRM.get
EqRLRM.get = function(name) if name == "RLMenu" then return { MODE_FULL = "full" } end return savedGet(name) end
local RL_ACTION = 77
local horsePen = { spec_husbandryAnimals = {}, getName = function() return "Horse Barn" end }
local cowPen = { spec_husbandryAnimals = {} }
local opened
local function openMenu(page, mode, context) opened = { page = page, mode = mode, context = context } end
-- RLRM already added it: left alone.
local cowFrame = { selectedHusbandry = cowPen, menuButtonInfo = { { inputAction = 1 }, { inputAction = RL_ACTION } } }
check("button kept when RLRM added it", EqAnimalsPageButton.ensureButton(cowFrame, cowFrame.menuButtonInfo, RL_ACTION, openMenu) == false
    and #cowFrame.menuButtonInfo == 2)
-- Horse selected, no selectedHusbandry: found through the horse's pen.
local horseFrame = {
    menuButtonInfo = { { inputAction = 1 } },
    list = { selectedSectionIndex = 1, selectedIndex = 2 },
    husbandrySubTypes = { 5 },
    subTypeIndexToClusters = { [5] = { {}, { clusterSystem = { owner = horsePen } } } },
}
check("button added for a horse pen", EqAnimalsPageButton.ensureButton(horseFrame, horseFrame.menuButtonInfo, RL_ACTION, openMenu) == true
    and #horseFrame.menuButtonInfo == 2 and horseFrame.menuButtonInfo[2].inputAction == RL_ACTION)
local dirtyFrame = { selectedHusbandry = horsePen, setMenuButtonInfoDirty = function(f) f.dirty = true end }
EqAnimalsPageButton.ensureButton(dirtyFrame, {}, RL_ACTION, openMenu)
check("adding the button redraws the bar", dirtyFrame.dirty == true)
local fullBar = { { inputAction = 1 }, { inputAction = 2 }, { inputAction = 3 } }
EqAnimalsPageButton.ensureButton(horseFrame, fullBar, RL_ACTION, openMenu, nil, 3)
check("full bar: button moves just after Back", fullBar[2].inputAction == RL_ACTION and #fullBar == 4)
local horseBar = { { inputAction = "BACK" }, { inputAction = "NEXT" }, { inputAction = "PREV" },
    { inputAction = "TAG" }, { inputAction = "RENAME" }, { inputAction = "WORKERS" } }
EqAnimalsPageButton.ensureButton(horseFrame, horseBar, RL_ACTION, openMenu, nil, 6, { NEXT = true, PREV = true })
check("full horse bar: page buttons make room, Workers kept", #horseBar == 5 and horseBar[2].inputAction == RL_ACTION
    and horseBar[5].inputAction == "WORKERS")
local roomyBar = { { inputAction = 1 }, { inputAction = 2 } }
EqAnimalsPageButton.ensureButton(horseFrame, roomyBar, RL_ACTION, openMenu, nil, 6)
check("bar with room: button goes last", roomyBar[3].inputAction == RL_ACTION)
local lateBar = { { inputAction = 1 }, { inputAction = 2 }, { inputAction = 3 }, { inputAction = RL_ACTION } }
check("button past the slots is moved", EqAnimalsPageButton.ensureButton(horseFrame, lateBar, RL_ACTION, openMenu, nil, 3) == true
    and lateBar[2].inputAction == RL_ACTION)
horseFrame.menuButtonInfo[2].callback()
check("button opens the Manage tab on that pen", opened.page == 4 and opened.mode == "full"
    and opened.context.husbandry == horsePen and opened.context.fromInGameMenu == true)
-- Empty stable: found through the page selector.
local emptyFrame = { menuButtonInfo = {}, husbandries = { cowPen, horsePen },
    subCategorySelector = { getState = function() return 2 end } }
check("selector finds the pen", EqAnimalsPageButton.findHusbandry(emptyFrame) == horsePen)
local noPens = function() return {} end
check("no pen, no button", EqAnimalsPageButton.ensureButton({}, {}, RL_ACTION, openMenu, noPens) == false)
-- Only the selector's text to go on: matched against the farm's pens by name.
local namedFrame = { subCategorySelector = { texts = { "Cow Barn", "Horse Barn" }, getState = function() return 2 end } }
local pens = function() return { { spec_husbandryAnimals = {}, getName = function() return "Cow Barn" end }, horsePen } end
check("selector name finds the pen", EqAnimalsPageButton.findHusbandry(namedFrame, pens) == horsePen)
EqRLRM.get = savedGet
end
testAnimalsPageButton()

-- Loose horses go home to their own staffed pen, else the nearest staffed pen with room.
;(function()
    local p = {
        home = { farmId = 1, hasRoom = true, x = 500, z = 0 },
        near = { farmId = 1, hasRoom = true, x = 10, z = 0 },
        full = { farmId = 1, hasRoom = false, x = 0, z = 0 },
        other = { farmId = 2, hasRoom = true, x = 1, z = 0 },
    }
    p.all = { p.home, p.near, p.full, p.other }
    check("loose horse goes to its own pen", EqLooseHorses.choosePen(p.home, p.all, 1, 0, 0) == p.home)
    check("loose horse from an unstaffed pen goes to the nearest staffed one",
        EqLooseHorses.choosePen(nil, p.all, 1, 0, 0) == p.near)
    p.home.hasRoom = false
    check("full home pen sends the horse to the nearest with room", EqLooseHorses.choosePen(p.home, p.all, 1, 0, 0) == p.near)
    check("no staffed pen on the farm leaves the horse out", EqLooseHorses.choosePen(nil, { p.other, p.full }, 1, 0, 0) == nil)
    check("loose horse with no position still finds a pen", EqLooseHorses.choosePen(nil, { p.other, p.near }, 1, nil, nil) == p.near)
end)()

-- Settings page rows and the training rate.
;(function()
    local rate = EqSettings.BY_ID.trainingRate
    check("training rate texts", rate.texts[1].text == "0.25x" and rate.texts[2].text == "0.5x" and rate.texts[4].text == "1x")
    check("training rate state of 1", rate.values[EqSettings.stateOf(rate, 1)] == 1)
    check("console rate shows as nearest choice", rate.values[EqSettings.stateOf(rate, 1.1)] == 1)
    check("unset rate shows the default", rate.values[EqSettings.stateOf(rate, nil)] == 1)
    local limits = EqSettings.BY_ID.entriesPerMonth
    check("entries default is 3", limits.values[EqSettings.stateOf(limits, nil)] == 3)
    check("no limit is the first entry choice", limits.values[1] == 0 and limits.texts[1].key == "eq_settings_noLimit")
    local fewest, most = EqSettings.BY_ID.eventsMin, EqSettings.BY_ID.eventsMax
    check("events shown default to 3 to 8", fewest.values[EqSettings.stateOf(fewest, nil)] == 3
        and most.values[EqSettings.stateOf(most, nil)] == 8)
    local cadence = EqSettings.BY_ID.cadence
    check("cadence state", EqSettings.stateOf(cadence, "month") == 2)
    local onOff = EqSettings.BY_ID.racing
    check("racing off state", EqSettings.stateOf(onOff, false) == 1 and EqSettings.stateOf(onOff, true) == 2)

    local settings = { trainingRate = 1, racing = true }
    check("apply changes a value", EqSettings.apply(settings, "trainingRate", 7) and settings.trainingRate == 2)
    check("apply of the same value reports no change", not EqSettings.apply(settings, "trainingRate", 7))
    check("apply turns racing off", EqSettings.apply(settings, "racing", 1) and settings.racing == false)
    check("apply ignores unknown rows and states", not EqSettings.apply(settings, "nope", 1)
        and not EqSettings.apply(settings, "racing", 9))
    check("trainingRate falls back to 1", EqSettings.trainingRate(nil) == 1 and EqSettings.trainingRate({ trainingRate = 0 }) == 1)

    for _, id in ipairs({ "entryFeeScale", "prizeScale" }) do
        local row = EqSettings.BY_ID[id]
        check(id .. " runs 0.5x to 2x", row.values[1] == 0.5 and row.values[#row.values] == 2
            and row.texts[1].text == "0.5x" and row.texts[#row.texts].text == "2x")
        check(id .. " defaults to 1x", row.values[EqSettings.stateOf(row, nil)] == 1)
        check(id .. " falls back to 1", EqSettings.multiplier({}, id) == 1)
    end

    local event = { fee = 250, prize = 1000 }
    EqCompetition.scaleMoney(event, 2, 0.5)
    check("fee and prize scales apply to an event", event.fee == 500 and event.prize == 500)
    event = { fee = 250, prize = 1000 }
    EqCompetition.scaleMoney(event, 0.75, 1.25)
    check("scaled money keeps the draw's rounding", event.fee == 190 and event.prize == 1250)

    local translations = {}
    for _, lang in ipairs({ "en", "de" }) do
        local file = io.open("translations/translation_" .. lang .. ".xml")
        translations[lang] = file:read("*a")
        file:close()
    end
    for _, row in ipairs(EqSettings.ROWS) do
        for _, key in ipairs({ "eq_settings_" .. row.id, "eq_settings_" .. row.id .. "_tooltip" }) do
            check("settings text " .. key, translations.en:find('name="' .. key .. '"', 1, true) ~= nil)
        end
        for _, entry in ipairs(row.texts) do
            if entry.key ~= nil then
                check("settings text " .. entry.key, translations.en:find('name="' .. entry.key .. '"', 1, true) ~= nil)
            end
        end
    end

    local ceilings = { stamina = 90, speed = 90, agility = 90, temperament = 90 }
    local function trainedWith(r)
        local horse = { trained = { stamina = 40, speed = 40, agility = 40, temperament = 40 }, focus = "balanced", idleDays = 0 }
        local deltas = EqTraining.applyDay(horse, ceilings, { riding = 100, dirt = 50, ageMonths = 60, timeAdjustment = 1 / 30, rate = r })
        return deltas.stamina
    end
    local normal, double, quarter = trainedWith(nil), trainedWith(2), trainedWith(0.25)
    check("training rate 2 doubles a day's gain", normal > 0 and math.abs(double - 2 * normal) < 1e-9, string.format("%.4f vs %.4f", double, normal))
    check("training rate 0.25 quarters a day's gain", math.abs(quarter - normal / 4) < 1e-9)

    local function boostedWith(r)
        local horse = { trained = { stamina = 40, speed = 40, agility = 40, temperament = 40 } }
        return EqTraining.applyBoost(horse, ceilings, { stamina = 1, speed = 1 }, 0.5, 60, 1 / 30, r).speed
    end
    check("training rate scales event boosts", math.abs(boostedWith(3) - 3 * boostedWith(nil)) < 1e-9)
end)()

-- Recent stat gains: summed per in-game month, this month and the one before kept, saved with the horse.
;(function()
    local horse = EqHorseRecord.new("DE 1 9")
    horse:addGains(3, { stamina = 0.5, speed = 0.1 })
    horse:addGains(3, { stamina = 0.25 })
    horse:addGains(4, { stamina = 1, agility = -0.3 })
    check("same-month gains share an entry", #horse.gains == 2)
    local gains = horse:getRecentGains(3)
    check("a month's gains are summed", math.abs(gains.stamina - 0.75) < 1e-9 and math.abs(gains.speed - 0.1) < 1e-9)
    check("only the asked month counts", math.abs(horse:getRecentGains(4).stamina - 1) < 1e-9
        and math.abs(horse:getRecentGains(4).agility + 0.3) < 1e-9)
    check("a month with nothing shows nothing", horse:getRecentGains(5).stamina == 0)
    horse:addGains(3, { stamina = 0.25 })
    check("a late day of the month before still adds to it", #horse.gains == 2 and math.abs(horse:getRecentGains(3).stamina - 1) < 1e-9)
    horse:addGains(5, { stamina = 0.1 })
    check("older months are dropped", #horse.gains == 2 and horse.gains[1].month == 4)
    horse:addGains(6, nil)
    check("no deltas adds nothing", #horse.gains == 2)
    local x = memoryXML()
    horse:saveToXMLFile(x, "h")
    local back = EqHorseRecord.loadFromXMLFile(x, "h")
    check("gains survive a save", #back.gains == 2 and math.abs(back:getRecentGains(4).stamina - 1) < 1e-9
        and math.abs(back:getRecentGains(5).stamina - 0.1) < 1e-9)
    check("an old save loads with no gains", #EqHorseRecord.loadFromXMLFile((function()
        local y = memoryXML(); EqHorseRecord.new("DE 1 10"):saveToXMLFile(y, "h"); return y end)(), "h").gains == 0)

    dofile("scripts/gui/EqInfoDisplay.lua")
    check("gain to one decimal", EqInfoDisplay.gainText(2.84) == "(+2.8)")
    check("gain rounds", EqInfoDisplay.gainText(2.86) == "(+2.9)" and EqInfoDisplay.gainText(12.96) == "(+13.0)")
    check("a loss shows a minus", EqInfoDisplay.gainText(-0.45) == "(-0.5)" or EqInfoDisplay.gainText(-0.45) == "(-0.4)")
    check("tiny changes are not shown", EqInfoDisplay.gainText(0.049) == nil and EqInfoDisplay.gainText(-0.04) == nil
        and EqInfoDisplay.gainText(0) == nil and EqInfoDisplay.gainText(nil) == nil)
    check("0.05 shows as 0.1", EqInfoDisplay.gainText(0.051) == "(+0.1)")
    local white, full, half = EqInfoDisplay.skillColor(0, "speed"), EqInfoDisplay.skillColor(100, "speed"), EqInfoDisplay.skillColor(50, "speed")
    check("skill shades white to the stat colour", white[1] == 1 and white[2] == 1 and white[3] == 1
        and full[1] == 1 and math.abs(full[2] - 0.45) < 1e-9 and full[3] == 0 and math.abs(half[3] - 0.5) < 1e-9)
end)()

-- The look-at Skills box draws the skill and the potential in their own colours.
;(function()
    local overlay = function() return { x = 0, y = 0, width = 0, height = 0.01,
        setDimension = function() end, setPosition = function(o, x, y) o.x, o.y = x, y end, render = function() end } end
    local Base = {}
    -- Like the game's Class(): the instance's metatable is protected.
    function Base.new() return setmetatable({ lines = {}, title = "", currentLineIndex = 0, bgScale = overlay(), bgTop = overlay(), bgBottom = overlay() },
        { __index = Base, __metatable = false }) end
    function Base:storeScaledValues() end
    function Base:clear() for _, l in ipairs(self.lines) do l.isActive = false end self.currentLineIndex = 0 end
    local savedEnv = EqRLRM.env
    EqRLRM.env = { RL_InfoDisplayKeyValueBox = Base }
    dofile("scripts/gui/EqSkillsHudBox.lua")
    check("skills box available with RLRM's box", EqSkillsHudBox.isAvailable())

    local rendered = {}
    local current
    _G.setTextColor = function(r, g, b, a) current = { r, g, b, a } end
    _G.setTextAlignment = function() end
    _G.setTextBold = function() end
    _G.renderText = function(_, _, _, text) rendered[text] = current end
    _G.getTextWidth = function(_, text) return #text * 0.01 end
    _G.drawDashedLine = function() end
    _G.g_pixelSizeX = 0.001
    _G.RenderText = { ALIGN_LEFT = 0, ALIGN_RIGHT = 2 }
    _G.HUD = { COLOR = { INACTIVE = { 0.5, 0.5, 0.5, 1 } } }

    local box = EqSkillsHudBox.new({}, 1)
    for k, v in pairs({ boxWidth = 0.2, titleAndBoxHeight = 0.05, lineHeight = 0.02, titleOffsetX = 0, titleOffsetY = 0,
        titleTextSize = 0.01, titleToLineOffsetY = -0.02, keyOffsetX = 0, valueOffsetX = 0, keyTextSize = 0.01,
        valueTextSize = 0.01, lineToLineOffsetY = -0.02, dashedLineHeight = 0.001, dashWidth = 0.005, dashGapWidth = 0.002 }) do
        box[k] = v
    end
    box:clear()
    box:addLine("Stamina", "72 - Competitor", { 0, 1, 0, 1 }, "(Very high)", { 0.2, 1, 0, 1 })
    box:addLine("Favourite event", "None yet")
    box:addLine("Speed", "54 - Amateur (+2.8)", { 1, 1, 0, 1 }, "(High)", { 0.5, 1, 0, 1 }, { 1, 0.55, 0.15, 1 })
    local widths = {}
    box.bgTop.setDimension = function(_, w) if w ~= nil then table.insert(widths, w) end end
    box:draw(0.9, 0.1)
    check("stat title in its own colour", rendered["Speed"] ~= nil and rendered["Speed"][2] == 0.55)
    check("value keeps the skill colour beside a stat colour", rendered["54 - Amateur (+2.8)"] ~= nil
        and rendered["54 - Amateur (+2.8)"][2] == 1)
    check("box grows to fit a long line", widths[1] ~= nil and widths[1] > 0.2, tostring(widths[1]))
    check("skill value in skill colour", rendered["72 - Competitor"] ~= nil and rendered["72 - Competitor"][1] == 0)
    check("stat title in skill colour", rendered["Stamina"] ~= nil and rendered["Stamina"][2] == 1 and rendered["Stamina"][1] == 0)
    check("potential in potential colour", rendered[" (Very high)"] ~= nil and rendered[" (Very high)"][1] == 0.2)
    check("uncoloured line is white", rendered["None yet"] ~= nil and rendered["None yet"][1] == 1 and rendered["None yet"][3] == 1)

    EqRLRM.env = {}
    check("skills box unavailable without RLRM's box", not EqSkillsHudBox.isAvailable())
    EqRLRM.env = savedEnv
end)()

-- The maker's mark agrees everywhere it is kept
;(function()
    check("mark reads Jasta007", EqRandom.mark() == "Jasta007")
    check("mark matches the author constant", EqRandom.mark() == EqConstants.AUTHOR)
    local file = io.open("modDesc.xml", "r")
    local author = file ~= nil and file:read("*a"):match("<author>(.-)</author>") or ""
    if file ~= nil then file:close() end
    check("modDesc names the maker", string.find(author, EqRandom.mark(), 1, true) ~= nil)
end)()

-- Horse roles: cycling, staff profiles and the Info tab's role groups
;(function()
    g_i18n = g_i18n or { getText = function(_, key) return key end }
    check("new horse has no role", EqRole.get(EqHorseRecord.new("X 1 1")) == EqRole.NONE
        and not EqRole.has(EqHorseRecord.new("X 1 1")))
    check("unknown focus reads as no role", EqRole.get({ focus = "bogus" }) == EqRole.NONE)
    local role, seen = EqRole.NONE, 0
    repeat role, seen = EqRole.next(role), seen + 1 until role == EqRole.NONE or seen > 20
    check("Role button cycles every role and back to none", seen == #EqRole.ORDER)
    for _, name in ipairs(EqRole.ORDER) do
        check("staff train to role " .. name, EqTraining.FOCUS[name] ~= nil)
    end

    local function item(name, focus) return { cluster = { name = name, focus = focus } } end
    local roleOf = function(cluster) return cluster.focus and EqRole.get({ focus = cluster.focus }) or nil end
    local a, b, c, d = item("a", "balanced"), item("b", "racing"), item("c", "dressage"), item("d", "racing")
    local items = { a, b, c, d }
    local order, byKey, titles = { "subtype_1" }, { subtype_1 = items }, { subtype_1 = "Brown horse" }
    local o, k, t = EqRole.groupSections(items, order, byKey, titles, roleOf)
    check("roles group in role order, no role last", #o == 3 and o[1] == "eqRole_dressage" and o[2] == "eqRole_racing"
        and o[3] == "eqRole_balanced", table.concat(o, ","))
    check("a group keeps RLRM's order", k.eqRole_racing[1] == b and k.eqRole_racing[2] == d)
    check("a group is titled by its role", t.eqRole_dressage == "eq_role_dressage")
    local plain = { item("a", "balanced"), item("b", "balanced") }
    local o2 = EqRole.groupSections(plain, order, byKey, titles, roleOf)
    check("no roles: RLRM's groups kept", o2 == order)
    local cow = { cluster = { name = "cow" } }
    local o3 = EqRole.groupSections({ b, cow }, order, byKey, titles, roleOf)
    check("not all horses: RLRM's groups kept", o3 == order)
    local sickOrder = { "__diseased__", "subtype_1" }
    local sickBy = { __diseased__ = { c }, subtype_1 = { a, b, d } }
    local o4, k4 = EqRole.groupSections(items, sickOrder, sickBy, { __diseased__ = "Diseased" }, roleOf)
    local retired = item("r", "dressage")
    local retiredRoleOf = function(cluster)
        return cluster == retired.cluster and EqRole.RETIRED or roleOf(cluster)
    end
    local o5, k5, t5 = EqRole.groupSections({ a, retired, b }, order, { subtype_1 = { a, retired, b } }, titles, retiredRoleOf)
    check("retired horses get the last group", o5[#o5] == "eqRole_retired" and k5.eqRole_retired[1] == retired
        and t5.eqRole_retired == "eq_role_retired", table.concat(o5, ","))
    check("retired shows over a horse's role", EqRole.shown({ focus = "dressage", retired = true }) == EqRole.RETIRED
        and EqRole.get({ focus = "dressage", retired = true }) == "dressage")
    local cycled, guard = EqRole.NONE, 0
    repeat cycled, guard = EqRole.next(cycled), guard + 1 until cycled == EqRole.NONE or cycled == EqRole.RETIRED or guard > 20
    check("the Role button never gives Retired", cycled == EqRole.NONE)
    check("diseased horses stay first", o4[1] == "__diseased__" and k4.__diseased__[1] == c and k4.eqRole_dressage == nil
        and o4[2] == "eqRole_racing", table.concat(o4, ","))
end)()

-- Ride horse on RLRM's Info tab
;(function()
    g_i18n = g_i18n or { getText = function(_, key) return key end }
    InputAction = InputAction or {}
    local savedAway = EqAway
    local away = false
    EqAway = { rideBlock = function() return away and "away" or nil end }
    local horse = { getRidableFilename = function() return "horse.xml" end }
    local cow = { getRidableFilename = function() return nil end }
    check("horse is rideable", EqRideButton.isRideable(horse))
    check("cow is not rideable", not EqRideButton.isRideable(cow) and not EqRideButton.isRideable(nil))

    local function frameWith(animal, buttons)
        local frame = { menuButtonInfo = buttons, selectedHusbandry = {}, dirty = 0 }
        frame.getSelectedAnimal = function() return animal end
        frame.setMenuButtonInfoDirty = function(self) self.dirty = self.dirty + 1 end
        return frame
    end
    local back = { name = "back" }
    local frame = frameWith(horse, { back, {}, {}, {}, {}, {}, {}, {} })
    EqRideButton.updateButtons(frame)
    check("ride button right after Back", frame.menuButtonInfo[1] == back and frame.menuButtonInfo[2] == frame.eqRideButtonInfo
        and #frame.menuButtonInfo == 9 and frame.dirty == 1)
    check("ride button enabled", frame.eqRideButtonInfo.disabled == false)
    away = true
    frame.menuButtonInfo = { back }
    EqRideButton.updateButtons(frame)
    check("ride button greyed out while away", frame.menuButtonInfo[2] == frame.eqRideButtonInfo and frame.eqRideButtonInfo.disabled == true)
    local cowFrame = frameWith(cow, { back })
    EqRideButton.updateButtons(cowFrame)
    check("no ride button for a cow", #cowFrame.menuButtonInfo == 1 and cowFrame.dirty == 0)
    local empty = frameWith(nil, { back })
    EqRideButton.updateButtons(empty)
    check("no ride button without a selection", #empty.menuButtonInfo == 1)
    EqAway = savedAway
end)()

-- Horses that can't be ridden: in quarantine, away at an event, or injured
;(function()
    local saved = { EqAway = EqAway, EqRegistry = EqRegistry, EqCompetitionManager = EqCompetitionManager }
    dofile("scripts/competition/EqAway.lua")
    local records = {
        q = { quarantine = 2 },
        hurt = { injury = { name = "tendon" } },
        fine = {},
        both = { quarantine = 1, injury = { name = "sole" } },
    }
    EqRegistry = { records = records, getId = function(animal) return animal.eqId end,
        getById = function(id) return records[id] end }
    EqCompetitionManager = { events = { e1 = { entries = { { horseId = "fine" } } } },
        isDelivered = function() return true end }
    local function horse(id) return { eqId = id, isHorse = function() return true end } end
    check("quarantined horse can't be ridden", EqAway.rideBlock(horse("q")) == "quarantine")
    check("injured horse can't be ridden", EqAway.rideBlock(horse("hurt")) == "injured")
    check("horse at an event can't be ridden", EqAway.rideBlock(horse("fine")) == "away")
    check("quarantine named before injury", EqAway.rideBlock(horse("both")) == "quarantine")
    EqCompetitionManager.events = {}
    check("healthy horse at home can be ridden", EqAway.rideBlock(horse("fine")) == nil)
    check("a cow is never blocked", EqAway.rideBlock({ isHorse = function() return false end }) == nil and EqAway.rideBlock(nil) == nil)
    local foal = { eqId = "fine", age = 11, isHorse = function() return true end }
    withMaturing("realistic", function()
        check("horse under 1 can't be ridden", EqAway.rideBlock(foal) == "tooYoung")
        foal.eqId = "q"
        check("too young named first", EqAway.rideBlock(foal) == "tooYoung")
        foal.eqId, foal.age = "fine", 12
        check("yearling can be ridden", EqAway.rideBlock(foal) == nil)
    end)
    withMaturing("accelerated", function()
        foal.age = 5
        check("accelerated: under 6 months can't be ridden", EqAway.rideBlock(foal) == "tooYoung")
        foal.age = 6
        check("accelerated: ridden from 6 months", EqAway.rideBlock(foal) == nil)
    end)
    EqAway, EqRegistry, EqCompetitionManager = saved.EqAway, saved.EqRegistry, saved.EqCompetitionManager
end)()

-- Starved map horses get a fresh start; real horses are never touched
;(function()
    local function horse(fields)
        local animal = { isHorse = function() return true end, birthday = { day = 1, month = 1, year = 1, country = 1 },
            age = 0, health = 0, motherId = "-1", fitness = 0, riding = 0, weight = 0.001, targetWeight = 500 }
        for k, v in pairs(fields or {}) do animal[k] = v end
        animal.getIdentifiers = function() return animal.id or "UK 1 1" end
        return animal
    end
    check("a map placeholder is spotted", EqFreshStart.isMapPlaceholder(horse()))
    check("a foal with a mother is not", not EqFreshStart.isMapPlaceholder(horse({ motherId = "UK 4 7" })))
    check("a healthy newborn is not", not EqFreshStart.isMapPlaceholder(horse({ health = 80 })))
    check("a sick adult is not", not EqFreshStart.isMapPlaceholder(horse({ age = 60 })))
    check("a ridden horse is not", not EqFreshStart.isMapPlaceholder(horse({ fitness = 15 })))
    check("a dead horse is not", not EqFreshStart.isMapPlaceholder(horse({ isDead = true })))
    check("a cow is not", not EqFreshStart.isMapPlaceholder({ isHorse = function() return false end, age = 0, health = 0 }))

    EqRegistry.reset()
    local placeholder = horse({ id = "UK 9 9" })
    local before = EqRegistry.getOrCreate(placeholder)
    local foalStats = before.trained.speed + before.trained.agility + before.trained.stamina + before.trained.temperament
    EqFreshStart.repair(placeholder, EqRandom.new("fresh start test"))
    local after = EqRegistry.getById("UK 9 9")
    local adultStats = after.trained.speed + after.trained.agility + after.trained.stamina + after.trained.temperament
    check("repaired horse is an adult", placeholder.age >= EqFreshStart.MIN_AGE_MONTHS and placeholder.age <= EqFreshStart.MAX_AGE_MONTHS)
    check("repaired horse is healthy and a normal weight", placeholder.health == 100 and placeholder.weight >= 460)
    check("repaired horse keeps its record, redrawn for its age", after == before and adultStats > foalStats,
        string.format("foal %.1f adult %.1f", foalStats, adultStats))
    check("a repaired horse no longer matches", not EqFreshStart.isMapPlaceholder(placeholder))
    EqRegistry.reset()
end)()

-- HUD wrapping: at spaces, and between Chinese and Japanese characters, which have none.
;(function()
    local oldBold, oldWidth = setTextBold, getTextWidth
    setTextBold = function() end
    getTextWidth = function(size, text)
        local count = 0
        for _ in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do count = count + 1 end
        return count * size
    end
    dofile("scripts/gui/EqTrainingHud.lua")
    local english = EqTrainingHud.wrap("Your horses now have skills", 1, 12)
    check("English wraps at spaces", #english == 3 and english[1] == "Your horses" and english[3] == "skills", table.concat(english, "|"))
    local japanese = EqTrainingHud.wrap("馬に鍛えるスキルと出場する大会ができました", 1, 10)
    check("Japanese wraps between characters", #japanese == 3 and japanese[1] == "馬に鍛えるスキルと出", table.concat(japanese, "|"))
    local mixed = EqTrainingHud.wrap("すべてRealistic Livestockメニュー", 1, 13)
    check("a Latin name inside Japanese stays whole", mixed[1] == "すべてRealistic" and mixed[2] == "Livestockメニュー", table.concat(mixed, "|"))
    local function arrowPoint(rows)
        local tip, widest = nil, nil
        for _, r in ipairs(rows) do
            if tip == nil or r.w < tip.w then tip = r end
            if widest == nil or r.w > widest.w then widest = r end
        end
        return tip, widest
    end
    local upTip, upWide = arrowPoint(EqTrainingHud.arrowRows(true))
    local downTip, downWide = arrowPoint(EqTrainingHud.arrowRows(false))
    local red, mid, green = EqTrainingHud.markColour(1), EqTrainingHud.markColour(6), EqTrainingHud.markColour(9.5)
    check("marks go red to orange to yellow to green", red[1] > red[2] * 3 and mid[1] > 0.9 and mid[2] > 0.6 and mid[2] < 0.9
        and green[2] > green[1] * 2)
    check("a gait change arrow points up or down, head wider than its stem", upTip.y > upWide.y and downTip.y < downWide.y
        and upWide.w == 1 and #EqTrainingHud.arrowRows(true) == EqTrainingHud.ARROW.rows and #EqTrainingHud.arrowRows(true, 30) == 30)
    -- Hidden game HUD (filming): the method wins, the field is the fallback, no HUD means shown.
    local oldMission = g_currentMission
    g_currentMission = nil
    check("no mission: HUD not hidden", not EqTrainingHud.gameHudHidden())
    g_currentMission = { hud = { getIsVisible = function() return false end } }
    check("HUD hidden through getIsVisible", EqTrainingHud.gameHudHidden())
    g_currentMission = { hud = { getIsVisible = function() return true end, isVisible = false } }
    check("getIsVisible true wins over the field", not EqTrainingHud.gameHudHidden())
    g_currentMission = { hud = { isVisible = false } }
    check("HUD hidden through the isVisible field", EqTrainingHud.gameHudHidden())
    g_currentMission = { hud = { getIsVisible = function() error("broken") end } }
    check("a broken getIsVisible counts as shown", not EqTrainingHud.gameHudHidden())
    g_currentMission = oldMission
    -- A finished test's score has its own big place in the middle, in any view (James 2026-10-31).
    local oldView = EqTrainingHud.view
    EqTrainingHud.view, EqTrainingHud.sideState, EqTrainingHud.scoreState = "freestyle", nil, nil
    EqTrainingHud.pop("routineScore", 72.46)
    local scoreText, scoreColour = EqTrainingHud.scoreText(72.46)
    check("test score: shown big in the middle, not on the side line", EqTrainingHud.scoreState ~= nil
        and EqTrainingHud.scoreState.percent == 72.46 and EqTrainingHud.sideState == nil)
    local markC = EqTrainingHud.markColour(72.46 / 10)
    check("test score: one decimal, coloured as a mark out of 10", scoreText == "72.5%"
        and scoreColour[1] == markC[1] and scoreColour[2] == markC[2] and scoreColour[3] == markC[3], scoreText)
    EqTrainingHud.view, EqTrainingHud.scoreState = oldView, nil
    setTextBold, getTextWidth = oldBold, oldWidth
end)()

-- Welcome popups: which menu series shows, and the horse pen check.
;(function()
    EqTrainingHud = EqTrainingHud or {}
    dofile("scripts/gui/EqWelcome.lua")
    local seen = {}
    local function state(t)
        t.seen = function(series) return seen[series] == true end
        return t
    end
    check("no menu welcome without horses", EqWelcome.menuSeries(state({ hasHorses = false, infoOpen = true })) == nil)
    check("menu welcome first", EqWelcome.menuSeries(state({ hasHorses = true, infoOpen = true })) == "menu")
    seen.menu = true
    check("info welcome on the Information tab", EqWelcome.menuSeries(state({ hasHorses = true, infoOpen = true })) == "info")
    check("events welcome even without horses", EqWelcome.menuSeries(state({ hasHorses = false, eventsOpen = true })) == "events")
    seen.info, seen.events = true, true
    check("staff welcome on the Equestrian Staff tab", EqWelcome.menuSeries(state({ hasHorses = false, staffOpen = true })) == "staff")
    seen.staff = true
    check("nothing once all are seen",
        EqWelcome.menuSeries(state({ hasHorses = true, infoOpen = true, eventsOpen = true, staffOpen = true })) == nil)

    local oldAnimalType = AnimalType
    AnimalType = { HORSE = 4, COW = 1 }
    local horsePen = { spec_husbandryAnimals = { animalTypeIndex = 4 }, x = 100, z = 0 }
    local cowPen = { spec_husbandryAnimals = { animalTypeIndex = 1 }, x = 0, z = 0 }
    local positionOf = function(p) return p.x, p.z end
    check("a cow pen is not a horse pen", not EqWelcome.nearHorsePen({ cowPen }, 0, 0, 35, positionOf))
    check("near a horse pen", EqWelcome.nearHorsePen({ cowPen, {}, horsePen }, 80, 10, 35, positionOf))
    check("too far from a horse pen", not EqWelcome.nearHorsePen({ horsePen }, 50, 0, 35, positionOf))
    AnimalType = oldAnimalType
end)()

-- Stats a horse joined the farm with, for eqChanges "since joined"
;(function()
    EqRegistry.reset()
    local animal = { isHorse = function() return true end, birthday = { day = 1, month = 1, year = 1, country = 1 },
        age = 60, motherId = "-1", getIdentifiers = function() return "UK 7 77" end }
    local record = EqRegistry.getOrCreate(animal)
    check("a new horse notes its starting stats", record.start ~= nil and record.start.stamina == record.trained.stamina)
    local stamina = record.start.stamina
    record.trained.stamina = record.trained.stamina + 5
    EqRegistry.getOrCreate(animal)
    check("starting stats are noted once", record.start.stamina == stamina)

    local x = memoryXML()
    record:saveToXMLFile(x, "h")
    local back = EqHorseRecord.loadFromXMLFile(x, "h")
    check("starting stats survive a save", back.start ~= nil and math.abs(back.start.stamina - stamina) < 0.001)
    check("an old save loads with no starting stats", EqHorseRecord.loadFromXMLFile((function()
        local y = memoryXML(); EqHorseRecord.new("DE 1 11"):saveToXMLFile(y, "h"); return y end)(), "h").start == nil)
    EqRegistry.reset()
end)()

;(function()
    -- Dressage markers: a standard 20 x 40 m arena.
    local arena = {}
    for _, m in ipairs({ { "A", 10, 0 }, { "K", 0, 6 }, { "E", 0, 20 }, { "H", 0, 34 }, { "C", 10, 40 }, { "M", 20, 34 },
        { "B", 20, 20 }, { "F", 20, 6 }, { "D", 10, 6 }, { "X", 10, 20 }, { "G", 10, 34 } }) do
        table.insert(arena, { letter = m[1], x = m[2], z = m[3] })
    end
    local far = { letter = "Q", x = 500, z = 500 }
    local all = { far }
    for _, m in ipairs(arena) do table.insert(all, m) end
    local course = EqDressage.findCourse(all, 12, 3)
    check("the whole arena is a course", course ~= nil and #course == #arena and course[1].letter == "D")
    check("no markers within 100 m: no course", EqDressage.findCourse(all, 300, 300) == nil)
    check("markers in a line are no course", EqDressage.findCourse({ { letter = "A", x = 0, z = 0 }, { letter = "X", x = 0, z = 20 },
        { letter = "C", x = 0.5, z = 40 } }, 0, 0) == nil)
    check("two markers are no course", EqDressage.findCourse({ arena[1], arena[2] }, 10, 0) == nil)
    check("a marker's letter comes from its configuration", EqDressage.letterFor(2, nil) == "B" and EqDressage.letterFor(26, "letter_Z") == "Z"
        and EqDressage.letterFor(1, "Letter K") == "K" and EqDressage.letterFor(nil, nil) == "?")
    check("Riding Hall 2k26 markers are recognised", EqDressage.isMarkerXml("C:\\mods\\FS25_RidingHall\\objekt.xml")
        and not EqDressage.isMarkerXml("FS25_RidingHall/props01.xml"))
    check("our dressage arenas are recognised", EqDressage.isArenaXml("C:\\mods\\FS25_RealisticEquestrian\\placeables\\dressageArena\\dressageArena20x40.xml")
        and EqDressage.isArenaXml("FS25_RealisticEquestrian/placeables/dressageArena/dressageArena15x30.xml")
        and not EqDressage.isArenaXml("FS25_RidingHall/objekt.xml") and not EqDressage.isArenaXml(nil))
    check("arena marker nodes give their letter", EqDressage.arenaLetter("eqMarker_X") == "X"
        and EqDressage.arenaLetter("eqMarkers") == nil and EqDressage.arenaLetter("arena") == nil)
    check("Riding Hall 2k26's hall is a lettered arena", EqDressage.isHallXml("C:\\mods\\FS25_RidingHall\\ReitHalle.xml")
        and not EqDressage.isHallXml("FS25_RidingHall/objekt.xml") and not EqDressage.isHallXml(nil)
        and EqDressage.hallLetter("normalLetter_F") == "F" and EqDressage.hallLetter("normalLettersDecal") == nil)
    -- The hall's boards as measured from its model (2026-11-04), turned and moved on the map.
    local HALL = { A = { -6.91, 0.22 }, F = { -0.41, 11.49 }, K = { -0.41, -11.32 }, B = { 10.9, 11.49 }, E = { 10.9, -11.33 },
        M = { 21.19, 11.49 }, H = { 21.19, -11.32 }, C = { 27.11, 0 } }
    local hall, ca, sa = {}, math.cos(0.7), math.sin(0.7)
    for letter, at in pairs(HALL) do
        table.insert(hall, { letter = letter, x = 500 + at[1] * ca - at[2] * sa, z = -200 + at[1] * sa + at[2] * ca })
    end
    local lettered = EqDressage.withCentreLine(hall)
    local centre = {}
    for _, l in ipairs(lettered or {}) do centre[l.letter] = l end
    local function across(l)
        local a, c = centre.A, centre.C
        local len = math.sqrt((c.x - a.x) ^ 2 + (c.z - a.z) ^ 2)
        return math.abs((l.x - a.x) * (c.z - a.z) - (l.z - a.z) * (c.x - a.x)) / len
    end
    check("a hall gets D, X and G on its centre line", lettered ~= nil and #lettered == 11 and centre.D ~= nil and centre.X ~= nil
        and centre.G ~= nil and across(centre.D) < 1e-6 and across(centre.X) < 1e-6 and across(centre.G) < 1e-6)
    check("a hall without its C has no arena", EqDressage.withCentreLine({ { letter = "A", x = 0, z = 0 }, { letter = "E", x = 5, z = 5 } }) == nil)

    -- A rider who does what is asked, ridden frame by frame.
    local SPEED = { walk = 1.7, trot = 3.5, canter = 5.5 }
    local function ride(rng, ms, markers, log)
        local sheet, x, z = EqTraining.newSheet(), 12, 3
        local spin = 0
        local events = {}
        for _ = 1, ms / 50 do
            local r = sheet.routine
            local task, move, steer = r.task, "walk", nil
            if task ~= nil then
                if task.kind == "go" then
                    move = r.bonus ~= nil and r.bonus.gait or task.gait
                    local dx, dz = task.marker.x - x, task.marker.z - z
                    local d = math.sqrt(dx * dx + dz * dz)
                    local step = math.min(d, SPEED[move] * 0.05)
                    if d > 0 then x, z = x + dx / d * step, z + dz / d * step end
                elseif task.kind == "reverse" then move = "reverse"
                elseif task.kind == "turn" then move, steer = "halt", task.side
                elseif task.kind == "circle" then
                    -- A 3 m circle at a walk.
                    move, steer = "walk", task.side
                    spin = spin + 0.03
                    x, z = x + math.sin(spin) * 0.09, z + math.cos(spin) * 0.09
                else move = "halt" end
            end
            local event = EqTraining.routineStep(sheet, move, steer, 50, false, rng, markers and { x = x, z = z, markers = markers } or nil)
            if event ~= nil then events[event] = (events[event] or 0) + 1 end
            if log and task ~= nil and r.task ~= task then log[task.kind] = (log[task.kind] or 0) + 1 end
        end
        return sheet, events
    end
    local seed = 7
    local function rng(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n + 1 end
    local kinds = {}
    local danced, events = ride(rng, 600000, course, kinds)
    check("a rider who follows the markers keeps the routine going", danced.routine.active and danced.routine.mult == EqTraining.ROUTINE_MAX
        and (events.lost or 0) == 0, string.format("mult %d, lost %d", danced.routine.mult, events.lost or 0))
    check("legs are the most common command, backing up the rarest", (kinds.go or 0) > (kinds.halt or 0)
        and (kinds.reverse or 0) < (kinds.halt or 0) and (kinds.reverse or 0) > 0,
        string.format("go %d halt %d turn %d reverse %d", kinds.go or 0, kinds.halt or 0, kinds.turn or 0, kinds.reverse or 0))
    check("passing other markers sometimes earns a bonus", (events.bonus or 0) > 0)
    seed = 7
    local free = ride(rng, 600000, nil)
    check("without markers there is no routine and no routine training", not free.routine.active
        and free.focused.temperament == 0 and danced.focused.temperament > 0)

    local sheet = EqTraining.newSheet()
    local here = { x = 12, z = 3, markers = course }
    local one = function() return 1 end
    for _ = 1, 50 do EqTraining.routineStep(sheet, "walk", nil, 50, false, one, here) end
    local r = sheet.routine
    check("coming to markers starts a marker routine with a leg", r.kind == "markers" and r.request == "go" and r.task.marker ~= nil)
    check("the first leg goes to a marker at least 8 m away", math.sqrt((r.task.marker.x - 12) ^ 2 + (r.task.marker.z - 3) ^ 2) >= 8)
    local deadline = r.deadline
    check("a leg gets plenty of time", deadline - r.clock > 6000)
    r.task.gait = "canter"
    EqTraining.routineStep(sheet, "canter", nil, 50, false, one, here)
    check("a canter asked for keeps the routine", r.active)
    r.mult = 5
    local faults = 0
    for _ = 1, 40 do
        if EqTraining.routineStep(sheet, "gallop", nil, 50, false, one, here) == "fault" then faults = faults + 1 end
    end
    check("galloping is a fault, not the end", r.active and faults == 1 and r.faults == 1 and r.mult == 3 and r.task.kind == "go",
        string.format("faults %d mult %d", faults, r.mult))
    for _ = 1, 400 do
        EqTraining.routineStep(sheet, "halt", nil, 50, false, one, here)
        if not r.active then break end
    end
    check("three faults end it", not r.active)
    for _ = 1, EqDressage.BREAK_REST_MS / 50 - 2 do EqTraining.routineStep(sheet, "halt", nil, 50, false, one, here) end
    check("a broken test waits a moment before the next", not r.active)
    for _ = 1, 50 do EqTraining.routineStep(sheet, "walk", nil, 50, false, one, here) end
    EqTraining.routineStep(sheet, "walk", nil, 50, false, one, nil)
    check("riding away from the markers ends the routine", not r.active and r.task == nil)
    local far = EqTraining.newSheet()
    for _ = 1, 100 do EqTraining.routineStep(far, "walk", nil, 50, false, one, { x = 12 + EqDressage.ARENA_NEAR + 40, z = 3, markers = course }) end
    check("walking with markers in sight but not near them starts nothing", not far.routine.active)

    -- In one of our arenas the routine is a test of figures (EqDressagePath).
    local ours = {}
    for _, m in ipairs(course) do ours[#ours + 1] = { letter = m.letter, x = m.x, z = m.z, arena = true } end
    local at = { x = 12, z = 8, markers = ours }
    local near = EqTraining.newSheet()
    EqTraining.routineStep(near, "trot", nil, 50, false, one, at)
    check("coming up to our arena starts its test at once", near.routine.active and near.routine.kind == "path"
        and near.routine.path ~= nil and not near.routine.path.started)
    for _ = 1, 100 do EqTraining.routineStep(near, "walk", nil, 50, false, one, at) end
    check("the test waits at A, untimed, without faults", near.routine.active and not near.routine.path.started and near.routine.path.errors == 0)
    -- Far from our arena (past C at the far end): no test, and no "Move to A" from 80 m off.
    local beyond = { x = 10, z = 40 + 50, markers = ours }
    check("not near an arena 50 m past its end", not EqDressage.nearArena(beyond))
    check("near an arena 10 m past its end", EqDressage.nearArena({ x = 10, z = 40 + 10, markers = ours }))
    local away = EqTraining.newSheet()
    for _ = 1, 50 do EqTraining.routineStep(away, "walk", nil, 50, false, one, beyond) end
    check("walking far from our arena starts nothing", not away.routine.active)
    for _ = 1, 3 do EqTraining.routineStep(away, "walk", nil, 50, false, one, at) end
    check("riding up to the arena starts the test", away.routine.kind == "path")
    check("the test starts from the arena's distance", EqDressage.startDistance(at) == 0 and EqDressage.startDistance(beyond) > EqDressage.ARENA_NEAR
        and EqDressage.atMarkers(at) and not EqDressage.atMarkers(beyond))
    local walks = 0
    for _ = 1, 200 do
        local leg = EqDressage.planLeg({ from = nil }, { x = 10, z = 0, markers = ours }, rng)
        if leg.gait == "walk" and math.sqrt((leg.marker.x - 10) ^ 2 + leg.marker.z ^ 2) > EqDressage.GO_MAX_DISTANCE.walk then walks = walks + 1 end
    end
    check("no long walks", walks == 0)
    local badHalt = 0
    for _ = 1, 300 do
        local from = ours[rng(#ours)]
        local nextTask = EqDressage.plan({ from = from }, { x = from.x, z = from.z, markers = ours }, "go", rng)
        if nextTask.kind == "halt" and not EqDressage.HALT_LETTERS[from.letter] then badHalt = badHalt + 1 end
    end
    check("halts only at the middle and end letters", badHalt == 0)
    local bounds = EqDressage.arenaBounds({ markers = ours }, ours[10])
    check("an arena's bounds come from its letters", bounds ~= nil and EqDressage.inArena(bounds, 10, 20)
        and EqDressage.inArena(bounds, 0.5, 39) and not EqDressage.inArena(bounds, -5, 20) and not EqDressage.inArena(bounds, 10, 45))
    check("a change from a walk to a canter is a flying change", EqDressage.changeKey({ gait = "canter", from = "walk" }) == "eq_dressage_flying"
        and EqDressage.changeKey({ gait = "trot", from = "walk" }) == "eq_dressage_change"
        and EqDressage.changeKey({ gait = "walk", from = "canter" }) == "eq_dressage_change")

    check("Riding Hall markers ride legs, not figures", (function()
        local legs = EqTraining.newSheet()
        EqTraining.routineStep(legs, "walk", nil, 50, false, one, here)
        return legs.routine.kind == "markers" and legs.routine.path == nil
    end)())
end)()

-- Riding modifiers as actions (EqRidingInput): held while reported lately; stick picks a side.
do
    check("a riding modifier counts as held only while reported within HOLD_MS",
        EqRidingInput.isFresh(1000, 1050) and not EqRidingInput.isFresh(1000, 1000 + EqRidingInput.HOLD_MS + 1)
        and not EqRidingInput.isFresh(nil, 1000))
    check("the stick past half way or A/D picks the side", (function()
        local a, b = EqRidingInput.sides(0.8, false, false)
        local c, d = EqRidingInput.sides(-0.6, false, false)
        local e, f = EqRidingInput.sides(0.3, false, false)
        local g, h = EqRidingInput.sides(0, true, false)
        return not a and b and c and not d and not e and not f and g and not h
    end)())
end

-- Lateral work (EqLateral): Shift + A/D drifts sideways, facing forwards.
;(function()
    check("lateral work needs Shift, one side and a riding gait", EqLateral.side(true, false, true, true) == 1
        and EqLateral.side(true, true, false, true) == -1 and EqLateral.side(false, false, true, true) == 0
        and EqLateral.side(true, true, true, true) == 0 and EqLateral.side(true, false, true, false) == 0)
    local eased = EqLateral.ease(0, 1, EqLateral.RAMP_MS / 2)
    check("lateral work eases in", math.abs(eased - 0.5) < 1e-9 and EqLateral.ease(eased, 0, EqLateral.RAMP_MS) == 0)
    -- Facing +z (turn angle 0) the rider's right is -x, facing +x (pi/2) it is +z: the dressage
    -- frame's right (-uz, ux).
    local dx, dz = EqLateral.move(1, 4, 0, 1000)
    local ex, ez = EqLateral.move(1, 4, math.pi / 2, 1000)
    check("drifting right moves to the rider's right", math.abs(dx + 2) < 1e-9 and math.abs(dz) < 1e-9
        and math.abs(ex) < 1e-9 and math.abs(ez - 2) < 1e-9)
    -- The head bend holds while the button is held and springs back once let go.
    check("the head bend holds, then springs back", EqLateral.relax(0.6, true, 1000) == 0.6
        and math.abs(EqLateral.relax(0.6, false, EqLateral.BEND_BACK_MS / 2) - 0.1) < 1e-9
        and EqLateral.relax(-0.6, false, EqLateral.BEND_BACK_MS) == 0)
    -- Left is positive in the animation: drifting or bending right tilts it negative, clamped.
    check("the tilt follows the drift and the bend", EqLateral.weight(1, 0) < 0 and EqLateral.weight(0, -1) > 0
        and EqLateral.weight(1, 1) >= -1 and EqLateral.weight(0, 0) == 0)
    -- Stickiness turns the body at most rate rad/s, the short way round.
    local turned = EqLateral.turnToward(0, 1, 0.5, 1000)
    local wrapped = EqLateral.turnToward(3, -3, 10, 1000)
    -- Holding the bend, the camera eases to the way the horse goes: straight on, or off to the drift.
    -- (measured in the world: the view's heading against the horse's, plus the drift).
    local cam = EqLateral.snap(1, 1, 0, 0, EqLateral.SNAP_MS / 2)
    local drifted = EqLateral.snap(0, 0, 0, 1, EqLateral.SNAP_MS)
    local camWrapped = EqLateral.snap(5, 2 * math.pi - 0.2, 0, 0, EqLateral.SNAP_MS)
    check("the camera eases to the way the horse goes", math.abs(cam - 0.5) < 1e-9
        and math.abs(drifted + math.atan(EqLateral.SHARE)) < 1e-9 and math.abs(camWrapped - 5.2) < 1e-9)
    -- Mouse steering: the right button (no Shift) steers like a wheel, Shift + right bends the head.
    local saved = Input
    local down = { KEY_lshift = false }
    Input = { KEY_lshift = 1, KEY_rshift = 2, MOUSE_BUTTON_RIGHT = 3,
        isKeyPressed = function(k) return k == 1 and down.KEY_lshift end,
        isMouseButtonPressed = function(b) return b == 3 end }
    EqLateral.vehicle, EqLateral.steer, EqLateral.bend = { getIsEntered = function() return true end }, 0, 0
    EqLateral.onLook(30, true, true)
    local steered, bentBy = EqLateral.steer, EqLateral.bend
    down.KEY_lshift = true
    EqLateral.onLook(30, true, true)
    local passes = EqLateral.onLook(30, true, false)
    check("the right button steers with the mouse, Shift + right button bends the head", steered < 0 and bentBy == 0
        and EqLateral.bend > 0 and EqLateral.steer == steered and passes == false)
    Input, EqLateral.vehicle, EqLateral.steer, EqLateral.bend = saved, nil, 0, 0
    -- Mouse steering: nothing in the dead zone, full turn at the end; the head eased to it.
    -- The movement named under the panel (James, 2026-11-01).
    local function nowName(t) return EqLateral.movementName(t) end
    check("the movement under the panel is named from Ctrl, the drift, the bend and the rail",
        nowName({ gait = "TROT", spot = true }) == "piaffe" and nowName({ gait = "CANTER", spot = true, turning = true }) == "volte"
        and nowName({ gait = "CANTER", spot = true, turning = true, pirouette = true }) == "pirouette"
        and nowName({ gait = "TROT", spot = true, turning = true, pirouette = true }) == "pirouette"
        and nowName({ gait = "WALK", spot = true }) == "collected" and nowName({ gait = "TROT", spot = true, passage = true }) == "passage"
        and nowName({ gait = "TROT", side = 1, bend = 0 }) == "legYield" and nowName({ gait = "TROT", side = 1, bend = 0.8 }) == "halfPass"
        and nowName({ gait = "TROT", side = 1, bend = -0.8, rail = "in" }) == "shoulderIn"
        and nowName({ gait = "TROT", side = 1, bend = 0.8, rail = "in" }) == "renvers"
        and nowName({ gait = "TROT", side = -1, bend = -0.8, rail = "out" }) == "travers"
        and nowName({ gait = "TROT", side = -1, bend = 0, rail = "out" }) == "legYieldRail"
        and nowName({ gait = "TROT", side = 0, bend = 0.8 }) == nil)
    check("mouse steering has a dead zone in the middle", EqLateral.deadZone(EqLateral.DEAD_ZONE * 0.9) == 0
        and EqLateral.deadZone(1) == 1 and EqLateral.deadZone(-1) == -1 and EqLateral.deadZone(0.8) > 0.7
        and EqLateral.curve(0.5) < 0.5 and EqLateral.curve(-1) == -1 and EqLateral.curve(1) == 1
        and math.abs(EqLateral.turnSpeedToward(-1, 1, 100) - (-1 + EqLateral.TURN_ACCEL * 0.1)) < 1e-9
        and EqLateral.turnSpeedToward(0.9, 1, 1000) == 1
        -- Only coming off a hard turn (James, 2026-10-31): a slight turn the other way gets none, hard over all
        -- of it, turning harder into it none, less at a gallop.
        and EqLateral.turnSpeedToward(-0.1, 0.1, 100, 1) == -0.1
        and math.abs(EqLateral.turnSpeedToward(-1, 1, 100, 1) - (-1 + EqLateral.TURN_ACCEL * 0.1)) < 1e-9
        and EqLateral.turnSpeedToward(-0.5, -1, 100, 1) == -0.5
        and EqLateral.turnSpeedToward(-1, 1, 100, 1, true) < EqLateral.turnSpeedToward(-1, 1, 100, 1)
        and math.abs(EqLateral.towards(0, 1, EqLateral.HEAD_MS / 2, EqLateral.HEAD_MS) - 0.5) < 1e-9)
    -- Ctrl + W: a passage at the walk's top speed, a collected canter between walk and trot.
    local tops = { WALK = 1.5, TROT = 3, CANTER = 5 }
    check("Ctrl + W is a passage at a walk's speed, a collected canter a little faster", EqLateral.passageShare("TROT", tops) == 0.5
        and math.abs(EqLateral.passageShare("CANTER", tops) * 5 - 2.25) < 1e-9 and EqLateral.passageShare("WALK", tops) == nil
        and math.abs(EqLateral.keep(1, "TROT", 0.5) - 0.5) < 1e-9)
    -- Ctrl collects to the spot and eases back; Ctrl + A turns left (positive), D right.
    local held = EqLateral.collect(0, true, EqLateral.COLLECT_MS / 2)
    check("Ctrl collects the horse on the spot and lets it go", math.abs(held - 0.5) < 1e-9
        and EqLateral.collect(1, true, 100) == 1 and EqLateral.collect(held, false, EqLateral.COLLECT_MS) == 0)
    check("on the spot the horse creeps a little, more at a canter", EqLateral.keep(0, "TROT") == 1
        and math.abs(EqLateral.keep(1, "TROT") - 0.08) < 1e-9 and EqLateral.keep(1, "CANTER") > EqLateral.keep(1, "TROT")
        and EqLateral.keep(1, "WALK") == 0)
    check("on the spot the animation slows but stays in the gait", EqLateral.shownSpeed(4, 2, 0) == 4
        and math.abs(EqLateral.shownSpeed(4, 2, 1) - 3.2) < 1e-9 and EqLateral.shownSpeed(4, 2, 1) > 2)
    -- Ctrl + A/D a volte sized by temperament, Ctrl + Shift + A/D a pirouette round the hind feet (James, 2026-11-23).
    check("Ctrl + A/D is a pirouette at a walk or trot and a volte at a canter, Ctrl + Shift + A/D a canter pirouette",
        EqLateral.spotMode("CANTER", true, false, false) == "volte" and EqLateral.spotMode("TROT", true, false, false) == "pirouette"
        and EqLateral.spotMode("WALK", true, false, false) == "pirouette" and EqLateral.spotMode("CANTER", true, true, false) == "pirouette"
        and EqLateral.spotMode("CANTER", false, true, false) == nil
        and EqLateral.spotMode("CANTER", true, false, true) == nil and EqLateral.spotMode(nil, true, false, false) == nil)
    local trotSpec = { currentTurnSpeed = 0.9, maxTurnSpeed = 1 }
    check("a hard turn at a trot, ridden free, is a trot volte", EqLateral.trotVolte(trotSpec, "TROT", false)
        and not EqLateral.trotVolte(trotSpec, "TROT", true) and not EqLateral.trotVolte(trotSpec, "CANTER", false)
        and not EqLateral.trotVolte({ currentTurnSpeed = -0.5, maxTurnSpeed = 1 }, "TROT", false)
        and EqLateral.trotVolte({ currentTurnSpeed = -0.9, maxTurnSpeed = 1 }, "TROT", false)
        and not EqLateral.trotVolte({ currentTurnSpeed = 0.9, maxTurnSpeed = 1, eqCollect = 1 }, "TROT", false))
    check("a level asks for its own volte size, a player's own test only the usual ones",
        EqDressagePath.volteFits({ name = "volte", gait = "canter", size = 6, levelVolte = true }, { voltes = { canter = 6 } })
        and not EqDressagePath.volteFits({ name = "volte", gait = "canter", size = 15 }, { voltes = { canter = 6 } })
        and not EqDressagePath.volteFits({ name = "volte", gait = "canter", size = 6, levelVolte = true }, nil)
        and EqDressagePath.volteFits({ name = "volte", gait = "canter", size = 15 }, nil)
        and EqDressagePath.volteFits({ name = "circle", gait = "canter", size = 20 }, { voltes = { canter = 6 } })
        and EqDressageLevels.LEVELS.grandPrix.voltes.canter == 6 and EqDressageLevels.LEVELS.medium.voltes.canter == 10
        and EqDressageLevels.LEVELS.advanced.voltes.canter == 9 and EqDressageLevels.LEVELS.novice.voltes == nil
        and not EqDressageLevels.forBuild("elementary", { halfW = 10, halfL = 20 }).pool["volte/canter"]
        and EqDressageLevels.forBuild("elementary", { halfW = 10, halfL = 20 }).pool["volte/trot"]
        and EqDressageLevels.LEVELS.elementary.voltes.trot == 10 and EqDressageLevels.LEVELS.intermediate.voltes.trot == 6
        and not EqDressageLevels.forBuild("grandPrix", { halfW = 10, halfL = 30 }).pool["volte/trot"])
    check("a volte is 6 m across from temperament 70, widening evenly to 10 m at 0", EqLateral.volteDiameter(70) == 6
        and EqLateral.volteDiameter(100) == 6 and EqLateral.volteDiameter(0) == 10 and EqLateral.volteDiameter(nil) == 10
        and math.abs(EqLateral.volteDiameter(35) - 8) < 1e-9)
    check("a volte goes at the collected pace and turns only as hard as its circle needs", EqLateral.volteShare("WALK", tops) == 1
        and EqLateral.volteShare("CANTER", tops) == EqLateral.passageShare("CANTER", tops)
        and math.abs(EqLateral.volteSteer(1, 3, 6, 2) - 0.5) < 1e-9 and math.abs(EqLateral.volteSteer(-1, 3, 6, 2) + 0.5) < 1e-9
        and EqLateral.volteSteer(1, 9, 6, 2) == 1 and EqLateral.volteSteer(0, 3, 6, 2) == 0)
    -- Its speed follows the turn: speed / turn = the radius, within creep..share.
    check("a volte's speed keeps the circle's size as the turn eases in", math.abs(EqLateral.volteKeep(1, 6, 6, 0.9, 0.1) - 0.5) < 1e-9
        and EqLateral.volteKeep(0, 6, 6, 0.9, 0.1) == 0.1 and EqLateral.volteKeep(5, 6, 6, 0.9, 0.1) == 0.9
        and EqLateral.volteKeep(1, 0, 6, 0.9, 0.1) == 0.1)
    -- The hind feet sit back metres behind the middle, against the heading (dir = sin, cos).
    local back, from, to = 0.9, 0.2, 0.5
    local px, pz = EqLateral.pivot(from, to, back)
    local hindX, hindZ = -back * math.sin(from), -back * math.cos(from)
    local nowHindX, nowHindZ = px - back * math.sin(to), pz - back * math.cos(to)
    local jx, jz = EqLateral.pivot(0, EqLateral.PIVOT_JUMP + 0.1, back)
    check("a pirouette turns round the hind feet, and a jump in heading moves nothing",
        math.abs(nowHindX - hindX) < 1e-9 and math.abs(nowHindZ - hindZ) < 1e-9 and (px ~= 0 or pz ~= 0) and jx == 0 and jz == 0)
    check("Ctrl + A/D turns on the spot at a riding gait", EqLateral.spotSteer(true, false, "TROT") > 0
        and EqLateral.spotSteer(false, true, "CANTER") < 0 and EqLateral.spotSteer(true, false, "WALK") > 0
        and EqLateral.spotSteer(true, false, nil) == 0
        and EqLateral.spotSteer(true, true, "TROT") == 0 and EqLateral.spotSteer(false, false, "TROT") == 0)
    check("the body turns towards the asked angle, the short way", math.abs(turned - 0.5) < 1e-9
        and math.abs(wrapped - (-3 + 2 * math.pi)) < 1e-9)
end)()


-- Lateral pieces show the horse's body: facing the heading across a diagonal line, the head turned
-- to the bend side (facing +z, the right is -x).
;(function()
    local piece = { 0, 0, 0, 0.5, 0, 0.5 }
    local size = math.sqrt(0.5)
    local straight = EqCourseGlow.body(piece, 0, 1, 0)
    local bent = EqCourseGlow.body(piece, 0, 1, 1)
    local b = straight[1]
    check("a lateral piece faces the heading, centred on the line", #straight == 1 and math.abs(b[1] - 0.25) < 1e-9
        and math.abs(b[4] - 0.25) < 1e-9 and math.abs(b[6] - b[3] - size) < 1e-9)
    local h = bent[#bent]
    local joined, curving, lastA = true, true, nil
    for k, piece in ipairs(bent) do
        if k > 1 and (piece[1] ~= bent[k - 1][4] or piece[3] ~= bent[k - 1][6]) then joined = false end
        local a = math.atan2(-(piece[4] - piece[1]), piece[6] - piece[3])
        if lastA ~= nil and a < lastA then curving = false end
        lastA = a
    end
    check("the dash curves smoothly to the bend side, one joined shape", #bent >= 4 and h[4] < h[1] and h[6] > h[3]
        and joined and curving)
end)()


-- A canter dash is pointed: a chevron whose arms meet at its front (facing +z).
;(function()
    local strips = EqCourseGlow.pointed({ 0, 0, 0, 0, 0, 0.9 })
    local a, b = strips[1], strips[2]
    check("a canter dash is a chevron: two arms meeting at its front, one each side, overlapping at the tip",
        #strips == 2 and a[3] > 0.9 and b[3] > 0.9 and a[6] < 0.9 and b[6] < 0.9 and a[4] * b[4] < 0 and a[1] * a[4] < 0)
end)()


-- Symbols on the dressage line: a bar across for a halt, two for a piaffe, a ring with an
-- arrowhead for a pirouette (facing +z the line's right is -x).
;(function()
    local halt = EqCourseGlow.symbol("halt", 0, 0, 0, 0, 1)
    local piaffe = EqCourseGlow.symbol("piaffe", 0, 0, 0, 0, 1)
    local left = EqCourseGlow.symbol("pirouette", 0, 0, 0, 0, 1, 1)
    local right = EqCourseGlow.symbol("pirouette", 0, 0, 0, 0, 1, -1)
    check("a halt is a bar across the line", #halt == 1 and math.abs(halt[1][3] - halt[1][6]) < 1e-9
        and math.abs(math.abs(halt[1][4] - halt[1][1]) - EqCourseGlow.SYMBOL.bar) < 1e-9)
    -- A piaffe creeps forward: a short stretch of trot and walk dashes in turn along the line (James, 2026-11-01).
    check("a piaffe is trot and walk dashes in turn along the line", #piaffe == 4 and piaffe[1][1] == 0 and piaffe[1][4] == 0
        and piaffe[1][6] - piaffe[1][3] > piaffe[2][6] - piaffe[2][3] and piaffe[2][3] > piaffe[1][6])
    local ring = EqCourseGlow.SYMBOL.ringPieces - 1
    -- Turning left (the heading growing) goes round towards +x first; right towards -x.
    check("a pirouette is a ring round the point, starting off the way to turn", #left == ring + 2 and #right == ring + 2
        and left[1][4] > 0 and right[1][4] < 0 and math.abs(math.sqrt(left[3][1] ^ 2 + left[3][3] ^ 2) - EqCourseGlow.SYMBOL.ring) < 1e-9)
end)()


-- Path guides (EqCourseGlow.pieces): pieces a step apart with gaps, held still as the path is cut.
;(function()
    local line = { { x = 0, y = 0, z = 0 }, { x = 3.2, y = 0, z = 0 }, { x = 3.2, y = 0, z = 5 } }
    local pieces = EqCourseGlow.pieces(line)
    local step, gap = EqCourseGlow.SEGMENT, EqCourseGlow.GAP
    local spaced = #pieces == 8
    for i, p in ipairs(pieces) do
        local length = math.sqrt((p[4] - p[1]) ^ 2 + (p[6] - p[3]) ^ 2)
        if length > step - gap + 1e-6 then spaced = false end
        if i > 1 then
            local q = pieces[i - 1]
            if math.sqrt((p[1] - q[4]) ^ 2 + (p[3] - q[6]) ^ 2) < gap * 0.5 then spaced = false end
        end
    end
    check("a path guide is pieces with gaps between, never end to end", spaced, tostring(#pieces))
    -- Cut 0.4 m in: the pieces still start at whole metres along the line.
    local cut = EqCourseGlow.pieces({ { x = 0.4, y = 0, z = 0 }, { x = 3.2, y = 0, z = 0 } }, 0.4)
    check("a path guide's pieces stay put as the line ahead is cut shorter", #cut >= 2 and math.abs(cut[1][1] - 1) < 1e-6
        and math.abs(cut[2][1] - 2) < 1e-6)
    check("only the pieces near the horse are drawn", #EqCourseGlow.pieces(line, nil, 0, 0, 2) == 2)
    -- A break (a dressage change) starts the pieces afresh right there, and stays put as the line is cut.
    local broken = EqCourseGlow.pieces({ { x = 0, y = 0, z = 0 }, { x = 4, y = 0, z = 0 } }, nil, nil, nil, nil, { 1.5 })
    local starts = {}
    for _, p in ipairs(broken) do table.insert(starts, p.s) end
    check("a gait's dashes start right at its change", table.concat(starts, " ") == "0 1 1.5 2.5 3.5", table.concat(starts, " "))
    local shorter = EqCourseGlow.pieces({ { x = 0.6, y = 0, z = 0 }, { x = 4, y = 0, z = 0 } }, 0.6, nil, nil, nil, { 1.5 })
    check("dashes after a change stay put as the line is cut", shorter[1] ~= nil and shorter[1].s == 1 and shorter[2].s == 1.5
        and math.abs(shorter[2][1] - 1.5) < 1e-9)
    local short = EqCourseGlow.shorten({ 0, 0, 0, 1, 0, 0, s = 3 }, 0.3)
    check("a dash can be cut shorter", math.abs(short[4] - 0.3) < 1e-9 and short.s == 3)
    check("the dressage line goes green to red as the horse wanders off it", EqDressagePath.colourFor(0.2) == "green"
        and EqDressagePath.colourFor(1.3) == "yellow" and EqDressagePath.colourFor(5) == "red")
end)()


-- Dressage tests of figures (EqDressagePath) in the shop's three arenas.
;(function()
    -- A walk lasts until the figure it is in ends.
    local WALK_LONGEST = 80
    local SHOP = {
        { 15, 30, { { "K", 4.5 }, { "E", 15 }, { "H", 25.5 } }, { { "F", 4.5 }, { "B", 15 }, { "M", 25.5 } }, { { "D", 4.5 }, { "X", 15 }, { "G", 25.5 } } },
        { 20, 40, { { "K", 6 }, { "E", 20 }, { "H", 34 } }, { { "F", 6 }, { "B", 20 }, { "M", 34 } }, { { "D", 6 }, { "X", 20 }, { "G", 34 } } },
        { 20, 60, { { "K", 6 }, { "V", 18 }, { "E", 30 }, { "S", 42 }, { "H", 54 } }, { { "F", 6 }, { "P", 18 }, { "B", 30 }, { "R", 42 }, { "M", 54 } },
            { { "D", 6 }, { "L", 18 }, { "X", 30 }, { "I", 42 }, { "G", 54 } } },
    }
    -- As art/source/dressage_arenas.py lays them out (A at +z), turned and moved on the map.
    local function shopMarkers(arena, ox, oz, angle)
        local w, l = arena[1], arena[2]
        local out, list = w / 2 + 0.6, {}
        local c, sn = math.cos(angle), math.sin(angle)
        local function add(letter, x, z)
            table.insert(list, { letter = letter, x = ox + x * c - z * sn, z = oz + x * sn + z * c, arena = true, arenaId = 7 })
        end
        add("A", 0, l / 2 + 0.6)
        add("C", 0, -l / 2 - 0.6)
        for _, p in ipairs(arena[3]) do add(p[1], -out, l / 2 - p[2]) end
        for _, p in ipairs(arena[4]) do add(p[1], out, l / 2 - p[2]) end
        for _, p in ipairs(arena[5]) do add(p[1], 0, l / 2 - p[2]) end
        return list
    end
    local function xOf(markers)
        for _, m in ipairs(markers) do if m.letter == "X" then return m end end
    end
    local SPEED = { walk = 1.6, trot = 3.2, canter = 5 }
    -- A rider who follows the line, wobbling off it by up to `wobble` metres, and changes `late`
    -- metres after each point.
    local function ride(test, frame, wobble, late)
        local run = EqDressagePath.newRun(test, 50)
        local pts, s, gait, ev, holdUntil, t, backUntil = test.pts, 0, "trot", 1, nil, 0, nil
        local k = 2
        local spotting, turned, look = nil, 0, nil
        for _ = 1, 100000 do
            t = t + 33
            local e = test.events[ev]
            local move = gait
            look = nil
            if spotting ~= nil then
                -- On the spot (Ctrl): a piaffe held, a pirouette turned round at 1.5 rad/s.
                local a = turned * spotting.turn
                look = { dirX = math.sin(a), dirZ = math.cos(a), spot = true }
                if spotting.style == "pirouette" then turned = turned + 1.5 * 0.033 end
                if spotting.style == "pirouette" and turned > 2 * math.pi + 0.1 or spotting.style == "piaffe" and t >= spotting.untilT then
                    spotting, ev = nil, ev + 1
                end
            elseif backUntil ~= nil then
                move = "reverse"
                if t >= backUntil then backUntil, gait, ev = nil, e.gait, ev + 1 end
            elseif holdUntil ~= nil then
                move = "halt"
                if t >= holdUntil then
                    holdUntil = nil
                    if e.reinBack then backUntil = t + EqDressagePath.REIN_BACK_MS + 200 else gait, ev = e.gait, ev + 1 end
                end
            elseif e ~= nil and s >= e.s + late then
                if e.kind == "halt" then
                    holdUntil, move = t + 2600, "halt"
                elseif e.kind == "spot" then
                    spotting, turned = { style = e.style, turn = e.turn, untilT = t + EqDressagePath.SPOT_MS + 300 }, 0
                    look = { dirX = 0, dirZ = 1, spot = true }
                else gait, move, ev = e.gait, e.gait, ev + 1 end
            end
            if move == "reverse" then s = s - 0.5 * 0.033 elseif move ~= "halt" and look == nil then s = s + SPEED[move] * 0.033 end
            while k < #pts and pts[k].s < s do k = k + 1 end
            local a, b = pts[k - 1], pts[k]
            local f = math.min(1, math.max(0, (s - a.s) / math.max(0.001, b.s - a.s)))
            local dx, dy = b.x - a.x, b.y - a.y
            local len = math.max(0.001, math.sqrt(dx * dx + dy * dy))
            local off = wobble * math.sin(s / 6)
            local wx, wz = EqDressagePath.toWorld(frame, a.x + dx * f + dy / len * off, a.y + dy * f - dx / len * off)
            local event = EqDressagePath.step(run, move, wx, wz, 33, look)
            if event == "test" or event == "lost" then return run, event end
        end
        return run, "timeout"
    end

    do
        local HALL = { A = { -6.91, 0.22 }, F = { -0.41, 11.49 }, K = { -0.41, -11.32 }, B = { 10.9, 11.49 }, E = { 10.9, -11.33 },
            M = { 21.19, 11.49 }, H = { 21.19, -11.32 }, C = { 27.11, 0 } }
        local list = {}
        for letter, at in pairs(HALL) do table.insert(list, { letter = letter, x = 40 + at[1], z = 90 + at[2] }) end
        local markers = {}
        for _, l in ipairs(EqDressage.withCentreLine(list)) do
            table.insert(markers, { letter = l.letter, x = l.x, z = l.z, arena = true, arenaId = 77 })
        end
        local frame = EqDressagePath.frameFor(markers, xOf(markers))
        check("the riding hall's ring is an arena frame about 22 x 33 m", frame ~= nil and frame.halfW > 10 and frame.halfW < 12
            and frame.halfL > 16 and frame.halfL < 17.5)
        local rolls = EqRandom.new(5)
        local built = frame ~= nil and EqDressagePath.build(frame, EqDressagePath.TRAINING_FIGURES, function(k) return math.min(k, 1 + math.floor(rolls:next() * k)) end) or nil
        check("a test can be built in the riding hall", built ~= nil and built.pts ~= nil and #built.pts > 10)
        local venue = EqHosting.arenasFromMarkers(markers)
        check("the riding hall counts as a 30 m arena for hosting", #venue == 1 and venue[1].length == 30)
    end

    for n, arena in ipairs(SHOP) do
        local name = arena[1] .. "x" .. arena[2]
        local markers = shopMarkers(arena, 300 * n, -50, 0.4 * n)
        local frame = EqDressagePath.frameFor(markers, xOf(markers))
        check(name .. ": the arena's frame comes from its letters", frame ~= nil and math.abs(frame.halfW - arena[1] / 2) < 0.01
            and math.abs(frame.halfL - arena[2] / 2) < 0.01)
        local library, _, g = EqDressagePath.library(frame)
        local keys, tight, canters = {}, 0, {}
        for _, figure in ipairs(library) do
            keys[figure.key] = true
            -- Lateral work drifts without turning, so its kinks are not turns.
            -- A level's volte is as tight as its level asks (James, 2026-11-23).
            if figure.sections == nil and not figure.levelVolte and EqDressagePath.tightest(figure.pts) < g.minR[figure.gait] * 0.9 then tight = tight + 1 end
            if figure.gait == "canter" then canters[figure.key] = true end
        end
        -- Each figure is ridden at one gait, its turns sized for it (James 2026-10-29); a
        -- canter keeps to wide circles, diagonals, shallow loops and figures of eight.
        check(name .. ": no figure turns tighter than its gait allows", tight == 0, tostring(tight))
        check(name .. ": a canter only on wide figures", canters.circle and not canters.serpentine and not canters.across
            and not canters.halfVolte and not canters.centre and not canters.throughCircle)
        check(name .. ": circles, diagonals, serpentines, loops and figures of eight fit", keys.circle and keys.longDiagonal
            and keys.shortDiagonal and keys.serpentine and keys.shallowLoop and keys.eight and keys.across and keys.centre)
        local x, y = EqDressagePath.toLocal(frame, xOf(markers).x, xOf(markers).z)
        check(name .. ": X is the arena's middle", math.abs(x) < 1e-6 and math.abs(y) < 1e-6)
        local gaps, outs, unsorted, walks, finals, jumps, kinks = 0, 0, 0, 0, 0, 0, 0
        local lateralChanges, softKinks, LATERAL_CLEAR = 0, 0, EqDressagePath.LATERAL_CLEAR
        local spots = { piaffe = 0, pirouette = 0 }
        for seed = 1, 30 do
            local rolls = EqRandom.new(seed)
            local test = EqDressagePath.build(frame, EqDressagePath.TRAINING_FIGURES, function(k) return math.min(k, 1 + math.floor(rolls:next() * k)) end)
            -- No sudden bends where the line goes from one gait's track to another's (James's
            -- screenshot, 2026-10-30): lateral figures' diagonals are left out.
            for i = 3, #test.pts do
                local a, b, c = test.pts[i - 2], test.pts[i - 1], test.pts[i]
                local move = test.moves[b.m]
                local lateral = move ~= nil and (move.key == "legYield" or move.key == "halfPass" or move.key == "legYieldRail" or move.key == "shoulderIn" or move.key == "renvers" or move.key == "travers" or move.key == "halfPassCentre" or move.key == "legYieldCentre")
                local ux, uy, vx, vy = b.x - a.x, b.y - a.y, c.x - b.x, c.y - b.y
                local lu, lv = math.sqrt(ux * ux + uy * uy), math.sqrt(vx * vx + vy * vy)
                if not lateral and lu > 0.2 and lv > 0.2 then
                    local turn = math.abs(math.atan2(ux * vy - uy * vx, ux * vx + uy * vy))
                    if turn > math.rad(30) then kinks = kinks + 1 end
                end
            end
            for i = 2, #test.pts do
                local p, q = test.pts[i - 1], test.pts[i]
                if math.sqrt((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2) > 1.2 then gaps = gaps + 1 end
                if q.s > 3 and (math.abs(q.x) > frame.halfW - 0.5 or math.abs(q.y) > frame.halfL - 0.5) then outs = outs + 1 end
            end
            local walkFrom, gait = nil, EqDressagePath.PROCEED
            for _, e in ipairs(test.events) do
                if e.kind == "spot" then spots[e.style] = spots[e.style] + 1 end
                -- Lateral work never comes just after a change (James, 2026-10-31).
                for _, sec in ipairs(test.sections) do
                    if e.kind == "change" and e.s <= sec.s0 and e.s > sec.s0 - LATERAL_CLEAR then lateralChanges = lateralChanges + 1 end
                end
            end
            for i = 3, #test.pts do
                local a, b, c = test.pts[i - 2], test.pts[i - 1], test.pts[i]
                local move = test.moves[b.m]
                local lateral = move ~= nil and (move.key == "legYield" or move.key == "halfPass" or move.key == "legYieldRail" or move.key == "shoulderIn" or move.key == "renvers" or move.key == "travers" or move.key == "halfPassCentre" or move.key == "legYieldCentre")
                local ux, uy, vx, vy = b.x - a.x, b.y - a.y, c.x - b.x, c.y - b.y
                local lu, lv = math.sqrt(ux * ux + uy * uy), math.sqrt(vx * vx + vy * vy)
                if not lateral and lu > 0.2 and lv > 0.2 then
                    local turn = math.abs(math.atan2(ux * vy - uy * vx, ux * vx + uy * vy))
                    if turn > math.rad(14) then softKinks = softKinks + 1 end
                end
            end
            for i, e in ipairs(test.events) do
                if i > 1 and e.s < test.events[i - 1].s then unsorted = unsorted + 1 end
                if walkFrom ~= nil and e.s - walkFrom > WALK_LONGEST then walks = walks + 1 end
                -- One gait at a time: never walk to canter or back.
                if e.kind == "change" and (gait == "walk" and e.gait == "canter" or gait == "canter" and e.gait == "walk") then jumps = jumps + 1 end
                walkFrom = e.gait == "walk" and (walkFrom or e.s) or nil
                if e.kind == "change" or not e.final then gait = e.gait end
            end
            local last = test.events[#test.events]
            if last.kind == "halt" and last.final and #test.moves == EqDressagePath.TRAINING_FIGURES + 3 then finals = finals + 1 end
        end
        check(name .. ": a test's line has no gaps", gaps == 0, tostring(gaps))
        check(name .. ": a test's line has no kinks", kinks == 0, tostring(kinks))
        check(name .. ": no lateral work just after a change of gait", lateralChanges == 0, tostring(lateralChanges))
        check(name .. ": no slight kinks where figures meet the track either", softKinks == 0, tostring(softKinks))
        local dashRolls = EqRandom.new(3)
        local lastTest = EqDressagePath.build(frame, EqDressagePath.TRAINING_FIGURES, function(k) return math.min(k, 1 + math.floor(dashRolls:next() * k)) end)
        local firstChange = nil
        for _, e in ipairs(lastTest.events) do if e.kind == "change" then firstChange = e break end end
        check(name .. ": the line's dashes follow the gait asked, starting afresh at each change", firstChange ~= nil
            and EqDressagePath.gaitAt(lastTest, firstChange.s) == firstChange.gait
            and EqDressagePath.gaitAt(lastTest, firstChange.s - 0.01) ~= firstChange.gait
            and #EqDressagePath.breaks(lastTest) == #lastTest.events + 2 * #(lastTest.sections or {}) + 2 * #(lastTest.passages or {})
            and EqDressagePath.DASH.walk < EqDressagePath.DASH.canter)
        -- Lateral work: one body size at every gait, spaced by gait (James 2026-10-31).
        local withLateral, sec = nil, nil
        for k = 1, 40 do
            local rolls = EqRandom.new("lateral dash " .. k)
            local t = EqDressagePath.build(frame, EqDressagePath.TRAINING_FIGURES, function(n) return math.min(n, 1 + math.floor(rolls:next() * n)) end)
            if t.sections ~= nil and #t.sections > 0 then withLateral, sec = t, t.sections[1] break end
        end
        check(name .. ": a training test with lateral work turns up", sec ~= nil)
        if sec ~= nil then
            lastTest = withLateral
            local mid = (sec.s0 + sec.s1) / 2
            check(name .. ": lateral dashes are one body size, spaced by gait", EqDressagePath.dashLength(lastTest, mid) == EqDressagePath.LATERAL_DASH
                and EqDressagePath.dashStep(lastTest, mid) == EqDressagePath.LATERAL_STEP[EqDressagePath.gaitAt(lastTest, mid)]
                and EqDressagePath.LATERAL_STEP.walk > EqDressagePath.LATERAL_DASH)
        end
        check(name .. ": tests ask for piaffes and pirouettes", spots.piaffe > 0 and spots.pirouette > 0, spots.piaffe .. " " .. spots.pirouette)
        check(name .. ": a test's line stays inside the rail", outs == 0, tostring(outs))
        check(name .. ": changes come in order and walks are short", unsorted == 0 and walks == 0, unsorted .. " " .. walks)
        check(name .. ": a change is one gait at a time", jumps == 0, tostring(jumps))
        check(name .. ": every test opens and ends at X, with its figures between", finals == 30, tostring(finals))

        local rolls = EqRandom.new(5)
        local test = EqDressagePath.build(frame, EqDressagePath.TRAINING_FIGURES, function(k) return math.min(k, 1 + math.floor(rolls:next() * k)) end)
        local run, event = ride(test, frame, 0, 0)
        check(name .. ": a rider on the line, on time, scores 100%", event == "test" and run.percent == 100 and run.errors == 0,
            string.format("%s %s%%", event, tostring(run.percent)))
        -- A test with a piaffe or pirouette in it, ridden on the spot as asked, still scores 100%;
        -- riding straight past them costs marks.
        for seed = 1, 40 do
            local spotRolls = EqRandom.new(seed)
            local spotTest = EqDressagePath.build(frame, EqDressagePath.TRAINING_FIGURES, function(k) return math.min(k, 1 + math.floor(spotRolls:next() * k)) end)
            local styles = {}
            for _, e in ipairs(spotTest.events) do if e.kind == "spot" then styles[e.style] = true end end
            if styles.pirouette or styles.piaffe then
                local spotRun, spotEvent = ride(spotTest, frame, 0, 0)
                check(name .. ": piaffes and pirouettes ridden on the spot score 100%", spotEvent == "test" and spotRun.percent == 100,
                    string.format("seed %d %s %s%%", seed, spotEvent, tostring(spotRun.percent)))
                break
            end
        end
        run, event = ride(test, frame, 1, 0)
        check(name .. ": wandering 1 m either side scores much less", event == "test" and run.percent < 50 and run.percent > 0,
            string.format("%s %s%%", event, tostring(run.percent)))
        run, event = ride(test, frame, 0, 6)
        check(name .. ": late changes and halts cost marks", event == "test" and run.percent < 100 and run.percent > 50,
            string.format("%s %s%%", event, tostring(run.percent)))
    end

    -- The same seed rides the same test; a horse that stops on the line is eliminated.
    local markers = shopMarkers(SHOP[2], 0, 0, 0)
    local frame = EqDressagePath.frameFor(markers, xOf(markers))
    local function seeded(seed)
        local rolls = EqRandom.new(seed)
        return function(k) return math.min(k, 1 + math.floor(rolls:next() * k)) end
    end
    -- A pirouette is placed by its hind feet, a piaffe by the horse's middle.
    do
        local look = { dirX = 0.6, dirZ = 0.8 }
        local mx, my = EqDressagePath.spotPos(frame, "piaffe", 3, 4, look)
        local rx, ry = EqDressagePath.toLocal(frame, 3, 4)
        local hx, hy = EqDressagePath.spotPos(frame, "pirouette", 3, 4, look)
        local bx, by = EqDressagePath.toLocal(frame, 3 - 0.6 * EqDressagePath.PIROUETTE_BACK, 4 - 0.8 * EqDressagePath.PIROUETTE_BACK)
        check("a pirouette is placed by its hind feet", mx == rx and my == ry and math.abs(hx - bx) < 1e-9 and math.abs(hy - by) < 1e-9
            and math.abs(math.sqrt((hx - rx) ^ 2 + (hy - ry) ^ 2) - EqDressagePath.PIROUETTE_BACK) < 1e-6)
    end
    -- A wrong gait in lateral work costs more than elsewhere.
    check("a moment at the wrong gait in lateral work costs at least a mark", EqDressagePath.markOf({ devSum = 0, len = 10, wrongMs = 700 * EqDressagePath.LATERAL_WRONG, pen = 0 }) <= 9)
    local one, two = EqDressagePath.build(frame, 8, seeded("dressage 4 novice")), EqDressagePath.build(frame, 8, seeded("dressage 4 novice"))
    local same = #one.pts == #two.pts and #one.events == #two.events
    for i, m in ipairs(one.moves) do same = same and m.key == two.moves[i].key end
    check("a hosted event's seed rides the same test every time", same and one.length == two.length)

    -- The player's own tests (EqDressageTests, James 2026-10-31): built step by step in the editor.
    for _, arena in ipairs(SHOP) do
        local name = arena[1] .. "x" .. arena[2] .. " own test"
        local ownMarkers = shopMarkers(arena, 40, -12, 0.7)
        local ownFrame = EqDressagePath.frameFor(ownMarkers, xOf(ownMarkers))
        local ed = EqDressageTests.newEditor(ownFrame, nil, seeded("editor " .. name))
        local turns = {}
        for _, option in ipairs(ed.options.figure) do turns[option.turn] = true end
        check(name .. ": the first step offers figures tracking left and right at C", turns[1] and turns[-1] and #ed.options.spot > 0,
            string.format("%d figures, %d on the spot", #ed.options.figure, #ed.options.spot))
        local preview = EqDressageTests.preview(ed)
        check(name .. ": the first preview shows the opening and the option from its end", preview ~= nil and preview.fromS > 10
            and preview.length > preview.fromS and preview.moves[1].key == "enter")
        -- Built at random across all three modes (James 2026-10-31): walks stay short, and lateral
        -- work is on offer whatever gait the horse is in.
        for round = 1, 3 do
            local roam = EqDressageTests.newEditor(ownFrame, nil, seeded("roam " .. round .. " " .. name))
            local lateralMissing, longWalk, picks = 0, 0, 0
            for k = 1, 24 do
                roam.mode = EqDressageTests.MODES[k % 3 + 1]
                if roam.mode == "lateral" and #EqDressageTests.view(roam) == 0 then lateralMissing = lateralMissing + 1 end
                if #EqDressageTests.view(roam) > 0 or roam.mode == "spot" then
                    EqDressageTests.random(roam)
                    if EqDressageTests.accept(roam) ~= nil then picks = picks + 1 end
                end
            end
            local _, built = EqDressageTests.finished(roam)
            local walkFrom, haltThenChange = nil, 0
            for k, e in ipairs(built ~= nil and built.events or {}) do
                local before = built.events[k - 1]
                if e.kind == "change" and before ~= nil and before.kind == "halt" and not before.final and e.s - before.s <= EqDressagePath.MOVE_OFF then haltThenChange = haltThenChange + 1 end
                if (e.kind == "change" or e.kind == "halt") and walkFrom ~= nil then
                    if e.s - walkFrom > EqDressagePath.WALK_MAX + 12 then longWalk = longWalk + 1 end
                    walkFrom = nil
                end
                if (e.kind == "change" or e.kind == "halt") and e.gait == "walk" then walkFrom = e.s end
            end
            check(name .. ": lateral work is on offer at every gait", lateralMissing == 0 and picks > 10,
                string.format("missing %d, %d picks", lateralMissing, picks))
            check(name .. ": walks in a player's test stay short", longWalk == 0, string.format("%d long walks", longWalk))
            check(name .. ": a halt moves off in the next gait, no change straight after it", haltThenChange == 0,
                string.format("%d changes after a halt", haltThenChange))
        end
        -- Next and back round the ends.
        local count = #EqDressageTests.view(ed)
        EqDressageTests.cycle(ed, -1)
        local wrapped = ed.index == count
        EqDressageTests.cycle(ed, 1)
        check(name .. ": N and M step round the options", wrapped and ed.index == 1 and count > 0)
        -- Figures show at one gait at a time; G goes round walk, trot, canter.
        local oneGait = true
        for _, option in ipairs((EqDressageTests.view(ed))) do oneGait = oneGait and option.figure.gait == "trot" end
        local trotShown = EqDressageTests.current(ed)
        EqDressageTests.cycleGait(ed)
        local canterShown = EqDressageTests.current(ed)
        local canters = EqDressageTests.view(ed)
        local allCanter = #canters > 0
        for _, option in ipairs(canters) do allCanter = allCanter and option.figure.gait == "canter" end
        EqDressageTests.cycleGait(ed)
        EqDressageTests.cycleGait(ed)
        check(name .. ": figures show at the gait picked with G", oneGait and allCanter and EqDressageTests.gaitOf(ed) == "trot")
        check(name .. ": G keeps the same kind of figure when it has one at the new gait", canterShown ~= nil
            and (canterShown.figure.key == trotShown.figure.key or not (function()
                for _, o in ipairs(canters) do if o.figure.key == trotShown.figure.key then return true end end
                return false
            end)()), trotShown.id .. " -> " .. tostring(canterShown and canterShown.id))
        -- ...and round all three back to the trot, the very same one.
        EqDressageTests.cycleGait(ed)
        EqDressageTests.cycleGait(ed)
        EqDressageTests.cycleGait(ed)
        local back = EqDressageTests.current(ed)
        check(name .. ": G round to the same gait comes back to the same figure", back ~= nil and back.id == trotShown.id,
            trotShown.id .. " -> " .. tostring(back and back.id))
        -- F goes round figures, on the spot and lateral work; lateral options are only lateral work.
        local modes = { ed.mode }
        for _ = 1, 3 do
            EqDressageTests.toggle(ed)
            table.insert(modes, ed.mode)
        end
        local lateralOk = #ed.options.lateral > 0
        for _, option in ipairs(ed.options.lateral) do lateralOk = lateralOk and option.figure.sections ~= nil end
        for _, option in ipairs(ed.options.figure) do lateralOk = lateralOk and option.figure.sections == nil end
        check(name .. ": F goes round figures, on the spot and lateral work", modes[1] == "figure" and modes[2] == "spot"
            and modes[3] == "lateral" and modes[4] == "figure" and lateralOk, table.concat(modes, " "))
        -- On the spot: N and M go through every movement at one letter, Shift+N/M through the letters.
        EqDressageTests.toggle(ed)
        local styles, letter = {}, EqDressageTests.current(ed).letter
        for _ = 1, 3 do
            for _ = 1, #EqDressageTests.view(ed) do
                local option = EqDressageTests.current(ed)
                styles[option.style] = (styles[option.style] ~= false) and option.letter == letter
                    and (option.style ~= "piaffe" or option.gait == "trot") and (option.style:sub(1, 9) ~= "pirouette" or option.gait ~= "trot")
                EqDressageTests.cycle(ed, 1)
            end
            -- G on the spot stays on the spot, with the movements ridden from the new gait.
            EqDressageTests.cycleGait(ed)
            styles.stayed = styles.stayed ~= false and ed.mode == "spot"
        end
        local all = styles.stayed
        for _, style in ipairs(EqDressagePath.SPOT_STYLES) do all = all and styles[style] == true end
        EqDressageTests.cycle(ed, 2)
        local style = EqDressageTests.current(ed).style
        EqDressageTests.cycleLetter(ed, 1)
        local moved = EqDressageTests.current(ed)
        check(name .. ": on the spot N/M go through every movement at a letter, Shift moves the letter", all
            and moved.style == style and (moved.letter ~= letter or moved.turn ~= nil), tostring(letter))
        EqDressageTests.toggle(ed)
        -- Six figures (random), a halt and a piaffe or pirouette on the spot, one undone.
        local kept = {}
        for i = 1, 8 do
            if i == 3 or i == 6 then
                if not EqDressageTests.toggle(ed) then break end
            end
            EqDressageTests.random(ed)
            local step = EqDressageTests.accept(ed)
            if step == nil then break end
            table.insert(kept, step)
        end
        local before = #ed.plan.steps
        local undone = ed.plan.steps[before]
        EqDressageTests.undo(ed)
        local shown = EqDressageTests.current(ed)
        check(name .. ": undo takes the last step back and shows it again", #ed.plan.steps == before - 1 and shown ~= nil
            and (shown.id == undone.id or shown.style == undone.style), string.format("%d steps", before))
        local plan, built = EqDressageTests.finished(ed)
        local spots, last = 0, built ~= nil and built.events[#built.events] or nil
        for _, move in ipairs(built ~= nil and built.moves or {}) do
            if move.key == "halt" or move.key == "reinBack" or move.key == "piaffe" or move.key:sub(1, 9) == "pirouette" then spots = spots + 1 end
        end
        check(name .. ": saving adds the final centre line to a halt at X", plan ~= nil and built.steps == #plan.steps and built.broken == nil
            and built.moves[#built.moves].key == "final" and last.final and #built.moves == #plan.steps + 3 and spots >= 1,
            string.format("%d steps, %d moves, %d on the spot", plan ~= nil and #plan.steps or 0, built ~= nil and #built.moves or 0, spots))
        -- Saved, loaded and ridden: the same test every time.
        local again = EqDressagePath.build(ownFrame, nil, nil, EqDressageTests.decode(EqDressageTests.encode(plan)))
        local same2 = #again.pts == #built.pts and #again.events == #built.events and again.length == built.length
        check(name .. ": a saved test reads back and rides the same", same2)
        local run, event = ride(built, ownFrame, 0, 0)
        check(name .. ": a rider on the line scores well on the player's test", event == "test" and run.percent >= 80,
            string.format("%s %s%%", event, tostring(run.percent)))
        -- Kept with its arena, not another.
        EqDressageTests.reset()
        EqDressageTests.set(ownFrame, plan)
        local otherMarkers = shopMarkers(arena, 140, -12, 0.7)
        local otherFrame = EqDressagePath.frameFor(otherMarkers, xOf(otherMarkers))
        check(name .. ": a test belongs to its own arena", EqDressageTests.planFor(ownFrame) == plan and EqDressageTests.planFor(otherFrame) == nil)
        -- In your hosted event your own test counts only when it is as long as the event's.
        local function started(steps)
            local routine = {}
            EqDressage.start(routine, { x = ownFrame.cx, z = ownFrame.cz, markers = ownMarkers,
                test = { seed = "h", moves = 15, counts = true, status = "counts", event = {}, steps = steps } }, function(n) return 1 end)
            return routine
        end
        local longEnough, tooShort = started(#plan.steps), started(#plan.steps + 1)
        check(name .. ": own test counts in a hosted event only when long enough", longEnough.kind == "path" and longEnough.competing == true
            and longEnough.hosted.status == "counts" and tooShort.competing == nil and tooShort.hosted.status == "short")
        local store = memoryXML()
        EqDressageTests.saveToXMLFile(store, "t")
        EqDressageTests.loadFromXMLFile(store, "t")
        local loaded = EqDressageTests.planFor(ownFrame)
        check(name .. ": an arena's test survives a save", #EqDressageTests.list == 1 and loaded ~= nil
            and EqDressageTests.encode(loaded) == EqDressageTests.encode(plan))
        plan = loaded
        -- Editing it carries on from its last step; undoing everything and saving deletes it.
        local edit = EqDressageTests.newEditor(ownFrame, plan, seeded("edit " .. name))
        local steps = #edit.plan.steps
        while EqDressageTests.undo(edit) do end
        check(name .. ": editing starts from the saved steps, and all undone saves nothing", steps == #plan.steps
            and EqDressageTests.finished(edit) == nil and edit.plan.turn == nil)
        EqDressageTests.set(ownFrame, nil)
        check(name .. ": a deleted test is gone", EqDressageTests.planFor(ownFrame) == nil and #EqDressageTests.list == 0)
    end
    -- A player's test opens with a plain halt at X, never a rein back (James 2026-10-31).
    local plainOpening = true
    for seed = 1, 200 do
        local own = EqDressagePath.build(frame, nil, nil, { turn = seed % 2 == 0 and 1 or -1, seed = seed, steps = {} })
        for _, e in ipairs(own.events) do
            if e.kind == "halt" and e.letter == "X" and not e.final and e.reinBack then plainOpening = false end
        end
    end
    check("own test: no rein back at the opening halt", plainOpening)
    -- A step that no longer fits (the arena's size changed) ends the plan there.
    local broken = EqDressagePath.build(frame, nil, nil, { turn = 1, seed = 3, steps = { { kind = "figure", id = "nothing/trot/1/1", seed = 1 } } })
    check("a saved step that no longer fits is left out", broken.broken == 1 and broken.moves[#broken.moves].key == "final")
    -- On the spot from the wrong gait: the horse changes before the letter; pirouettes either way.
    local base = EqDressagePath.build(frame, nil, nil, { turn = 1, seed = 2, steps = {} }, true)
    local letterAt = base.options.spot[1].letter
    local function spotTest(style)
        return EqDressagePath.build(frame, nil, nil, { turn = 1, seed = 2, steps = { { kind = "spot", style = style, letter = letterAt, seed = 1 } } }, true)
    end
    local function eventOf(test, kind)
        for _, e in ipairs(test.events) do if e.kind == kind and e.m == 3 then return e end end
    end
    local right, left = eventOf(spotTest("pirouetteRight"), "spot"), eventOf(spotTest("pirouetteLeft"), "spot")
    local toWalk = eventOf(spotTest("pirouetteRight"), "change")
    check("a pirouette either way, from a trot via a walk", right ~= nil and right.turn == -1 and left.turn == 1 and right.gait == "walk"
        and toWalk ~= nil and toWalk.gait == "walk" and toWalk.s < right.s)
    check("an empty saved test reads as none", EqDressageTests.decode("1 5") == nil and EqDressageTests.decode(nil) == nil)
    local stuck = EqDressagePath.newRun(one, 50)
    local sx, sz = EqDressagePath.toWorld(frame, one.pts[1].x, one.pts[1].y)
    -- At A: 3, 2, 1, then marking starts only on crossing into the arena (James, 2026-10-31).
    local inside = nil
    for _, p in ipairs(one.pts) do if p.s >= stuck.inFrom + 2 then inside = p break end end
    local ix, iz = EqDressagePath.toWorld(frame, inside.x, inside.y)
    local waited = nil
    for _ = 1, 100 do waited = EqDressagePath.step(stuck, "halt", sx, sz, 50) or waited end
    check("waiting at A counts down and says go, but marks nothing until the horse is in", waited == nil and stuck.go
        and not stuck.started)
    local events = { begin = EqDressagePath.step(stuck, "trot", ix, iz, 50) == "begin" and 1 or nil }
    check("crossing into the arena starts the marking from the nearest point", stuck.started and math.abs(stuck.s - inside.s) < 1)
    local early = EqDressagePath.newRun(one, 50)
    EqDressagePath.step(early, "trot", sx, sz, 50)
    check("crossing in before the countdown is over doesn't start it", EqDressagePath.step(early, "trot", ix, iz, 50) == nil
        and not early.started)
    for _ = 1, 2000 do
        local e = EqDressagePath.step(stuck, "halt", ix, iz, 50)
        if e ~= nil then events[e] = (events[e] or 0) + 1 end
        if e == "lost" then break end
    end
    check("leaving on the entry cancels the test at once", events.begin == 1 and events.fault == nil and events.lost == 1
        and stuck.cancelled and not stuck.eliminated)
    stuck = EqDressagePath.newRun(one, 50)
    stuck.started, stuck.lastX, stuck.lastY = true, one.pts[1].x, one.pts[1].y
    stuck.cur = 2
    events = {}
    for _ = 1, 2000 do
        local e = EqDressagePath.step(stuck, "halt", sx, sz, 50)
        if e ~= nil then events[e] = (events[e] or 0) + 1 end
        if e == "lost" then break end
    end
    check("standing still is no error of course, but 30 s of it cancels the test", events.fault == nil and events.lost == 1
        and stuck.cancelled and not stuck.eliminated)
    -- A halt made at the gold bar counts however short the horse's warning (James, 2026-10-31).
    local haltEvent = nil
    for _, e in ipairs(one.events) do if e.kind == "halt" then haltEvent = e break end end
    local early = EqDressagePath.newRun(one, 0)
    early.started = true
    for k, p in ipairs(one.pts) do if p.s >= haltEvent.s - 6 then early.i, early.s = k, p.s break end end
    local hp = one.pts[early.i]
    early.lastX, early.lastY = hp.x, hp.y
    local hx, hz = EqDressagePath.toWorld(frame, hp.x, hp.y)
    EqDressagePath.step(early, "halt", hx, hz, 50)
    check("a halt 6 m early counts as the halt, with 3 m of warning", early.warn < 6 and early.hold ~= nil)
    local backed = EqDressagePath.newRun(one, 50)
    backed.started, backed.i, backed.s, backed.lastX, backed.lastY = true, early.i, early.s, hp.x, hp.y
    EqDressagePath.step(backed, "reverse", hx, hz, 50)
    local held = backed.hold ~= nil
    EqDressagePath.step(backed, "reverse", hx, hz, 50)
    check("backing up at a halt counts as the halt, then as moving during it", held and backed.hold == nil and backed.ev > early.ev - 0
        and backed.acc[haltEvent.m].pen >= EqDressagePath.HALT_MOVED)
    -- Passage (James, 2026-10-31): along a long side and across the diagonal, a trot collected
    -- with Ctrl + W; not collected in it costs marks.
    local passKeys, passTest = {}, nil
    for _, figure in ipairs(EqDressagePath.library(frame)) do
        if figure.passage ~= nil then passKeys[figure.key] = figure.gait end
    end
    check("passages along the long side and on the diagonal, at a trot only", passKeys.passageRail == "trot" and passKeys.passageDiagonal == "trot")
    for seed = 1, 80 do
        local t = EqDressagePath.build(frame, 10, seeded("passage " .. seed))
        if #t.passages > 0 then passTest = t break end
    end
    local function passRun(collected)
        local p = passTest.passages[1]
        local r = EqDressagePath.newRun(passTest, 50)
        local k = 1
        while passTest.pts[k].s < p.s0 + EqDressagePath.PASSAGE_GRACE + 0.5 do k = k + 1 end
        r.started, r.i, r.s, r.gait = true, k, passTest.pts[k].s, "trot"
        r.lastX, r.lastY = passTest.pts[k].x, passTest.pts[k].y
        for _ = 1, 30 do
            local a, b = passTest.pts[r.i], passTest.pts[math.min(#passTest.pts, r.i + 1)]
            local wx, wz = EqDressagePath.toWorld(frame, b.x, b.y)
            local ax, az = EqDressagePath.toWorld(frame, a.x, a.y)
            local d = math.max(0.001, math.sqrt((wx - ax) ^ 2 + (wz - az) ^ 2))
            EqDressagePath.step(r, "trot", wx, wz, 100, { dirX = (wx - ax) / d, dirZ = (wz - az) / d, bend = 0, spot = collected, passage = collected })
        end
        return r.acc[p.m]
    end
    check("a passage knows its letters, and says trot on just past its end", passTest ~= nil and passTest.passages[1].from ~= nil
        and passTest.passages[1].to ~= nil and EqDressagePath.passageJustDone({ test = passTest, s = passTest.passages[1].s1 + 1 }) ~= nil
        and EqDressagePath.passageJustDone({ test = passTest, s = passTest.passages[1].s1 - 1 }) == nil)
    check("tests ask for passages, and not collecting in one costs marks", passTest ~= nil and passRun(false).passMs > 0 and passRun(true).passMs == 0
        and EqDressagePath.markOf({ devSum = 0, len = 10, wrongMs = 0, pen = 0, passMs = 5000 }) == 7
        -- Trotted through, little time out of it but most of its line (James's hosted test, 2026-11-01).
        and EqDressagePath.markOf({ devSum = 0, len = 10, wrongMs = 0, pen = 0, passMs = 2700, passSpan = 10, passOut = 9 }) <= 5)
    check("plain figures: strict near the line, gentler further off", EqDressagePath.markOf({ devSum = 1, len = 10, wrongMs = 0, pen = 0, plain = true }) == 8.5
        and EqDressagePath.markOf({ devSum = 3.3, len = 10, wrongMs = 0, pen = 0, plain = true }) == 6
        and EqDressagePath.markOf({ devSum = 5, len = 10, wrongMs = 0, pen = 0, plain = true }) == 5)
    check("figures that only follow the line mark harder: 0.15 m off on average is a 7.5",
        EqDressagePath.markOf({ devSum = 1.5, len = 10, wrongMs = 0, pen = 0, plain = true }) == 7.5
        and EqDressagePath.markOf({ devSum = 1.5, len = 10, wrongMs = 0, pen = 0 }) == 9)
    -- Way off the line for a stretch costs more than the horse's form (James, 2026-10-31).
    local base = { devSum = 0, len = 20, wrongMs = 0, pen = 0, angleMs = 0, bendMs = 0, farLen = 0 }
    local far = { devSum = 0.5 * 20, len = 20, wrongMs = 0, pen = 0, angleMs = 0, bendMs = 0, farLen = 8 }
    local formOff = { devSum = 0.1 * 20, len = 20, wrongMs = 0, pen = 0, angleMs = 3000, bendMs = 3000, farLen = 0 }
    check("half a lateral way off the line marks lower than a neat one with the form a little off",
        EqDressagePath.markOf(far) <= 3 and EqDressagePath.markOf(formOff) >= 7 and EqDressagePath.markOf(base) == 10,
        EqDressagePath.markOf(far) .. " " .. EqDressagePath.markOf(formOff))
    local entry = { devSum = 0, len = 20, wrongMs = 8000, pen = 0, angleMs = 0, bendMs = 0, farLen = 0, opening = true }
    check("the opening is marked gently: 8 s at the wrong gait loses 2, not 4", EqDressagePath.markOf(entry) == 8)
    check("a pirouette or piaffe gets 4 s to get going before it is given up",
        EqDressagePath.SPOT_GRACE_MS >= 4000)
    check("a temperamental horse sees less of the line and less warning", EqDressagePath.newRun(one, 10).look < EqDressagePath.newRun(one, 90).look
        and EqDressagePath.newRun(one, 10).warn < EqDressagePath.newRun(one, 90).warn)
    check("a hosted test's length: 15, 20, 25 make 8, 10, 13 figures", EqDressagePath.figuresFor(15) == 8 and EqDressagePath.figuresFor(20) == 10
        and EqDressagePath.figuresFor(25) == 13 and EqDressagePath.figuresFor(nil) == EqDressagePath.TRAINING_FIGURES)
    check("the test's payoff grows with its score", EqDressagePath.payoffShare(70) == 1 and EqDressagePath.payoffShare(30) == EqDressagePath.PAYOFF_MIN
        and EqDressagePath.payoffShare(55) > EqDressagePath.PAYOFF_MIN and EqDressagePath.payoffShare(55) < 1)
    check("marks: 10 on the line, less off it and at the wrong gait", EqDressagePath.markOf({ devSum = 0, len = 10, wrongMs = 0, pen = 0 }) == 10
        -- 0.4 m off on average is a 6 (James 2026-10-30: 0.3-0.4 m was scoring 8s and 9s).
        and EqDressagePath.markOf({ devSum = 4, len = 10, wrongMs = 0, pen = 0 }) == 6
        and EqDressagePath.markOf({ devSum = 0, len = 10, wrongMs = 4000, pen = 1 }) == 7)
    -- Lateral work (James 2026-10-30): sections judge the body's angle and the head bend.
    local library = EqDressagePath.library(frame)
    local lateral = {}
    for _, figure in ipairs(library) do
        if figure.sections ~= nil then lateral[figure.key .. (figure.sections[1].bend == 1 and "R" or figure.sections[1].bend == -1 and "L" or "")] = true end
    end
    -- Leg yields ask for no bend (James, 2026-10-31); the rest are bent both ways.
    local legBent = false
    for _, figure in ipairs(library) do
        for _, sec in ipairs(figure.sections or {}) do
            if (figure.key == "legYield" or figure.key == "legYieldRail" or figure.key == "legYieldCentre") and sec.bend ~= nil then legBent = true end
        end
    end
    check("leg yields, half passes and shoulder-ins are in the library, bent both ways but leg yields not at all", lateral.legYield
        and lateral.halfPassL and lateral.halfPassR and lateral.shoulderInL and lateral.shoulderInR and lateral.legYieldRail and lateral.renversR
        and lateral.traversL and not legBent)
    local found = nil
    for seed = 1, 60 do
        local t = EqDressagePath.build(frame, 10, seeded("lateral " .. seed))
        if #t.sections > 0 then found = t break end
    end
    check("tests have lateral sections", found ~= nil)
    if found ~= nil then
        local sec = found.sections[1]
        local run = EqDressagePath.newRun(found, 100)
        run.started, run.s, run.sec = true, sec.s0 + 2, 1
        local wantX, wantZ = sec.hx * frame.vx + sec.hy * frame.ux, sec.hx * frame.vz + sec.hy * frame.uz
        check("a body facing the way the section asks is on", EqDressagePath.angleOff(frame, sec, wantX, wantZ) < 1e-6
            and EqDressagePath.angleOff(frame, sec, -wantX, -wantZ) > 3)
        -- Off the line to its side: the assist pulls back towards it, harder with temperament.
        for k, p in ipairs(found.pts) do if p.s >= run.s then run.i = k break end end
        local p = found.pts[run.i]
        local wx, wz = EqDressagePath.toWorld(frame, p.x + 1, p.y)
        local dx, dz, hx = EqDressagePath.assist(run, wx, wz, true, 1000)
        local lx = dx * frame.vx + dz * frame.vz
        check("a calm horse is pulled back onto the line and into the asked angle", lx < -0.5 and hx ~= nil)
        run.temper = 0
        local cx, cz = EqDressagePath.assist(run, wx, wz, true, 1000)
        check("a horse with no temperament gets no pull", math.abs(cx) + math.abs(cz) < 1e-9)
        run.temper = 1
        local fx, fz = EqDressagePath.toWorld(frame, p.x + EqDressagePath.STICK_RANGE + 3, p.y)
        local gx, gz = EqDressagePath.assist(run, fx, fz, true, 1000)
        check("a horse ridden away from the line is not held back", math.abs(gx) + math.abs(gz) < 1e-9)
        local rx, rz = EqDressagePath.assist(run, wx, wz, true, 1000, true)
        check("a horse backing up gets no pull (the stuck check took it for a crash)", math.abs(rx) + math.abs(rz) < 1e-9)
        -- Behind the start of the piece: no pull along the line, only sideways onto it.
        local a, b = found.pts[math.max(1, run.i - 1)], found.pts[math.min(#found.pts, run.i + 1)]
        local ux, uy = b.x - a.x, b.y - a.y
        local ul = math.sqrt(ux * ux + uy * uy)
        ux, uy = ux / ul, uy / ul
        local bx, bz = EqDressagePath.toWorld(frame, a.x - ux * 1 + uy * 0.5, a.y - uy * 1 - ux * 0.5)
        local px, pz = EqDressagePath.assist(run, bx, bz, true, 1000)
        local lx2, ly2 = px * frame.vx + pz * frame.vz, px * frame.ux + pz * frame.uz
        check("the pull onto the line is sideways only, never along it", math.abs(lx2 * ux + ly2 * uy) < 1e-6 and math.abs(lx2) + math.abs(ly2) > 1e-4)
        local m = run.cur
        local pen = run.acc[m].pen
        local paused = EqTraining.newSheet()
        paused.routine.active, paused.routine.kind, paused.routine.path = true, "path", run
        EqTraining.rest(paused, 30000, 50, true)
        local kept = paused.routine.active and paused.routine.path == run
        EqTraining.rest(paused, 30000, 50)
        check("a pause in the saddle keeps a test going; resting off the horse ends it", kept and not paused.routine.active)
        check("a crash in a test costs marks on the movement and the test goes on", EqDressagePath.crash(run) == 1
            and math.abs(run.acc[m].pen - pen - EqDressagePath.CRASH_PEN) < 1e-9 and run.errors == 0 and not run.eliminated)
    end

    check("a canter counts when the horse goes fast", EqDressagePath.matches("fast", "canter") and not EqDressagePath.matches("gallop", "canter"))
    -- TEST LEVELS (EqDressageLevels, James 2026-11-22/23): own / random / set tests at seven levels.
    do
        local frames = {}
        for n, arena in ipairs(SHOP) do
            local markers = shopMarkers(arena, 500 + 200 * n, 30, 0.3 * n)
            frames[n] = { frame = EqDressagePath.frameFor(markers, xOf(markers)), markers = markers }
        end
        check("levels: the shop's arenas are first, second and third", EqDressageLevels.arenaOf(frames[1].frame) == 1
            and EqDressageLevels.arenaOf(frames[2].frame) == 2 and EqDressageLevels.arenaOf(frames[3].frame) == 3)
        local LATERAL = { shoulderIn = true, travers = true, renvers = true, legYieldRail = true, halfPass = true, halfPassCentre = true,
            passageRail = true, passageDiagonal = true }
        local ABOVE = { novice = { shoulderIn = true, travers = true, renvers = true, halfPass = true, halfPassCentre = true, passageRail = true, passageDiagonal = true },
            elementary = { renvers = true, halfPass = true, halfPassCentre = true, passageRail = true, passageDiagonal = true },
            medium = { passageRail = true, passageDiagonal = true }, advanced = { passageRail = true, passageDiagonal = true },
            prixStGeorges = { passageRail = true, passageDiagonal = true }, intermediate = { passageDiagonal = true }, grandPrix = {} }
        for _, name in ipairs(EqDressageLevels.ORDER) do
            for n = 1, 3 do
                local frame = frames[n].frame
                local allowed = EqDressageLevels.allowed(name, n)
                local plan = EqDressageLevels.setPlan(name, n)
                check(string.format("levels: %s has a set test in arena %d exactly when it is ridden there", name, n), (plan ~= nil) == allowed)
                if allowed then
                    local lv = EqDressageLevels.forBuild(name, frame)
                    -- The set test builds every step, and rides the same each time (never saved).
                    local set = EqDressagePath.build(frame, nil, nil, plan, nil, lv)
                    local again = EqDressagePath.build(frame, nil, nil, EqDressageLevels.setPlan(name, n), nil, lv)
                    check(string.format("levels: %s set test builds in arena %d", name, n), set.broken == nil and set.steps == #plan.steps
                        and #set.moves == #plan.steps + 3 and set.length == again.length,
                        string.format("broken at %s of %d", tostring(set.broken), #plan.steps))
                    -- A canter half pass to the centre line turns onto the track no tighter than a
                    -- canter's corners (James, 2026-11-23: about 4 m was "incredibly hard").
                    local tight = nil
                    for _, sec in ipairs(set.sections) do
                        local move = set.moves[sec.m] or {}
                        if move.key == "halfPassCentre" and move.gait == "canter" then
                            local pts = set.pts
                            for i = 4, #pts - 3 do
                                local a, b, c = pts[i - 3], pts[i], pts[i + 3]
                                if b.s > sec.s1 + 2 and b.s < sec.s1 + 40 then
                                    local ab = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
                                    local bc = math.sqrt((c.x - b.x) ^ 2 + (c.y - b.y) ^ 2)
                                    local ac = math.sqrt((c.x - a.x) ^ 2 + (c.y - a.y) ^ 2)
                                    local cross = math.abs((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x))
                                    local r = cross > 1e-6 and ab * bc * ac / (2 * cross) or 1e9
                                    if r < EqDressagePath.MIN_RADIUS.canter - 0.2 and (tight == nil or r < tight) then tight = r end
                                end
                            end
                        end
                    end
                    check(string.format("levels: %s canter half passes in arena %d turn onto the track wide enough", name, n), tight == nil,
                        string.format("%.1f m", tight or 0))
                    local run, event = ride(set, frame, 0, 0)
                    check(string.format("levels: a rider on the line finishes the %s set test in arena %d", name, n), event == "test" and run.percent >= 70,
                        string.format("%s %s%%", event, tostring(run.percent)))
                    -- Random tests: only the level's figures and movements, canter on straights in the first arena.
                    local ok, why = true, ""
                    for seed = 1, 25 do
                        local test = EqDressagePath.build(frame, EqDressageLevels.figuresOf(name), seeded(name .. n .. seed), nil, nil, lv)
                        for _, move in ipairs(test.moves) do
                            if ABOVE[name][move.key] then ok, why = false, "figure " .. move.key end
                        end
                        for _, e in ipairs(test.events) do
                            local move = test.moves[e.m] or {}
                            if e.reinBack and name == "novice" then ok, why = false, "rein back" end
                            if e.kind == "spot" then
                                local kind = e.style == "piaffe" and "piaffe" or (e.gait == "canter" and "canterPirouette" or "walkPirouette")
                                if not lv.spots[kind] then ok, why = false, "spot " .. kind end
                            end
                            if n == 1 and e.kind == "change" and e.gait == "canter" and move.key ~= "canterSide" and move.key ~= "canterDiagonal" then
                                ok, why = false, "canter in " .. tostring(move.key)
                            end
                        end
                        if #test.moves < 3 + math.min(3, EqDressageLevels.figuresOf(name)) then ok, why = false, "short test" end
                    end
                    check(string.format("levels: %s random tests in arena %d keep to the level", name, n), ok, why)
                else
                    check(string.format("levels: %s is never fitted to arena %d", name, n), EqDressageLevels.fit(name, n) ~= name)
                end
            end
        end
        -- The first arena's canter only ever comes on a straight, and turns before the corner.
        local cantered = 0
        for seed = 1, 60 do
            local test = EqDressagePath.build(frames[1].frame, 6, seeded("straight " .. seed), nil, nil, EqDressageLevels.forBuild("novice", frames[1].frame))
            for m, move in ipairs(test.moves) do
                if move.key == "canterSide" or move.key == "canterDiagonal" then
                    cantered = cantered + 1
                    -- Canter, then trot, both inside the straight's own movement.
                    local up, down = nil, nil
                    for _, e in ipairs(test.events) do
                        if e.m == m and e.kind == "change" and e.gait == "canter" then up = e.s end
                        if e.m == m and e.kind == "change" and e.gait == "trot" and up ~= nil then down = e.s end
                    end
                    if up == nil or down == nil or down > move.s1 or EqDressagePath.gaitAt(test, move.s1 + 0.5) == "canter" then cantered = -1000 end
                end
            end
        end
        check("levels: the first arena canters on straights and trots again before the turn", cantered > 0, tostring(cantered))
        -- A player's own test never gets the level-only straights, and random tests without a level keep every figure.
        local plain = EqDressagePath.build(frames[1].frame, 7, seeded("plain"), { turn = 1, seed = 1, steps = {} }, true)
        local straightOffered = false
        for _, option in ipairs(plain.options.figure) do
            if option.figure.levelOnly then straightOffered = true end
        end
        check("levels: the editor never offers the level-only canter straights", not straightOffered)

        -- The choice per arena: own when there is one, else random at Elementary; the keys cycle it.
        EqDressageLevels.reset()
        local f1, f3 = frames[1].frame, frames[3].frame
        local kind, level = EqDressageLevels.choiceFor(f1, false)
        local kindOwn = EqDressageLevels.choiceFor(f1, true)
        check("levels: first time it rides random at Elementary, or your own test", kind == "random" and level == "elementary" and kindOwn == "own")
        local types = { EqDressageLevels.cycleType(f1, false), EqDressageLevels.cycleType(f1, false) }
        check("levels: Ctrl+N skips own when there is none", types[1] == "set" and types[2] == "random")
        local withOwn = { EqDressageLevels.cycleType(f1, true), EqDressageLevels.cycleType(f1, true), EqDressageLevels.cycleType(f1, true) }
        check("levels: Ctrl+N goes round own, random and set", withOwn[1] == "set" and withOwn[2] == "own" and withOwn[3] == "random")
        local seen1 = {}
        for _ = 1, 4 do seen1[#seen1 + 1] = (EqDressageLevels.cycleLevel(f1, false)) end
        check("levels: Ctrl+M in the first arena goes between Novice and Elementary", seen1[1] == "novice" and seen1[2] == "elementary"
            and seen1[3] == "novice" and seen1[4] == "elementary", table.concat(seen1, ","))
        local seen3 = {}
        for _ = 1, 6 do seen3[#seen3 + 1] = (EqDressageLevels.cycleLevel(f3, false)) end
        check("levels: Ctrl+M in the third arena skips Novice", table.concat(seen3, ",") == "medium,advanced,prixStGeorges,intermediate,grandPrix,elementary",
            table.concat(seen3, ","))
        local _, kept = EqDressageLevels.choiceFor(f1, false)
        check("levels: each arena keeps its own choice", kept == "elementary" and select(2, EqDressageLevels.choiceFor(f3, false)) == "elementary")
        EqDressageLevels.setChoice(f3, "set", "grandPrix")
        local store = memoryXML()
        EqDressageLevels.saveToXMLFile(store, "c")
        EqDressageLevels.loadFromXMLFile(store, "c")
        local k3, l3 = EqDressageLevels.choiceFor(f3, false)
        check("levels: the choice survives a save", #EqDressageLevels.choices == 2 and k3 == "set" and l3 == "grandPrix")
        -- A test waiting at A rides the choice.
        local function startAt(n, test)
            local routine = {}
            EqDressage.start(routine, { x = frames[n].frame.cx, z = frames[n].frame.cz, markers = frames[n].markers, test = test }, seeded("start " .. n))
            return routine
        end
        local r3 = startAt(3)
        check("levels: a waiting test is the arena's set test at its level", r3.kind == "path" and r3.path.choice.type == "set"
            and r3.path.choice.level == "grandPrix" and r3.path.test.steps == #EqDressageLevels.setPlan("grandPrix", 3).steps)

        -- Your own events: a random test at a level from the rating, the same all month.
        local hostedOk = true
        for _, case in ipairs({ { "novice", 1, { novice = true, elementary = true } }, { "novice", 3, { elementary = true } },
            { "intermediate", 2, { medium = true, advanced = true } }, { "championship", 3, { prixStGeorges = true, intermediate = true, grandPrix = true } },
            { "championship", 2, { advanced = true } } }) do
            for seed = 1, 10 do
                local lvl = EqDressageLevels.hostedLevel(case[1], frames[case[2]].frame, seeded("host " .. seed))
                if not case[3][lvl] then hostedOk = false end
            end
        end
        check("levels: your own event draws its level from its rating and the arena", hostedOk)
        check("levels: an unknown rating has no level", EqDressageLevels.hostedLevel(nil, f1, seeded("x")) == nil)
        local fixed = { seed = "dressage 7 championship", moves = 25, counts = true, status = "counts", event = {}, steps = 13, rating = "championship" }
        local a, b = startAt(3, fixed), startAt(3, fixed)
        check("levels: your own event's random test is fixed for the month", a.path.choice.hosted and a.path.choice.type == "random"
            and a.path.choice.level == b.path.choice.level and a.path.test.length == b.path.test.length and a.competing == true
            and #a.path.test.moves == EqDressageLevels.figuresOf(a.path.choice.level) + 3)
        EqDressageLevels.reset()
    end
end)()

-- Show jump poles that fall when hit (EqPoles): a scripted fall, then back up. A function, not a
-- do block: the main chunk is at Lua's 200 locals.
;(function()
    -- Every knock, hit and land sound ships, mono so the game places it in 3D.
    for _, list in ipairs({ EqPoles.SOUNDS, EqPoles.BLOCK_HIT, EqPoles.BLOCK_LAND }) do
        for _, file in ipairs(list) do
            local f = io.open(file, "rb")
            local head = f ~= nil and f:read(80) or ""
            if f ~= nil then f:close() end
            local at = head:find("\1vorbis", 1, true)
            check("pole sounds: " .. file .. " ships, mono", at ~= nil and head:byte(at + 11) == 1)
        end
    end
    local function level(lead, push, restA)
        return { a = { 1.75, 0.95, 0 }, b = { -1.75, 0.95, 0 }, restA = restA or 0.05, restB = 0.05, lead = lead, push = push }
    end
    local fall = level(1, 1)
    local pose = EqPoles.fallPose(fall, 0)
    check("a pole starts in its cups", math.abs(pose.y - 0.95) < 1e-9 and pose.z == 0 and pose.rz == 0 and pose.ry == 0 and not pose.still)
    pose = EqPoles.fallPose(fall, EqPoles.LAG)
    check("the leading end drops first", pose.rz < 0 and pose.y < 0.95, string.format("tilt %.3f", pose.rz))
    check("the other end can lead", EqPoles.fallPose(level(-1, 1), EqPoles.LAG).rz > 0)
    local slide = EqPoles.PUSH * EqPoles.PUSH / (2 * EqPoles.PUSH_DRAG)
    pose = EqPoles.fallPose(fall, 3)
    check("a fallen pole lies flat on the ground", math.abs(pose.y - 0.05) < 1e-9 and math.abs(pose.rz) < 1e-9 and pose.still)
    check("it slid the horse's way", math.abs(pose.z - slide) < 1e-9)
    check("it slides the other way for a horse going the other way", math.abs(EqPoles.fallPose(level(1, -1), 3).z + slide) < 1e-9)
    check("on a slope it lies along the ground", math.abs(EqPoles.fallPose(level(1, 1, 0.15), 3).rz - math.atan2(0.1, 3.5)) < 1e-9)
    local frames, last, lowest = 0, 0.95, 0.95
    for t = 0, 2, 1 / 60 do
        local fy = EqPoles.fallPose(fall, t).y
        lowest = math.min(lowest, fy)
        if fy > last + 1e-9 then frames = frames + 1 end
        last = fy
    end
    check("a falling pole never bounces up or goes under the ground", frames == 0 and lowest >= 0.05 - 1e-9)
    local cross = { a = { 1.7, 0.73, -0.06 }, b = { -1.7, 0.25, -0.06 }, restA = 0.05, restB = 0.05, lead = 1, push = 1 }
    pose = EqPoles.fallPose(cross, 0)
    check("a crossrail's pole starts tilted in its cups", math.abs(pose.rz - math.atan2(0.48, 3.4)) < 1e-9 and math.abs(pose.y - 0.49) < 1e-9)
    pose = EqPoles.fallPose(cross, 3)
    check("and lies flat once down", math.abs(pose.rz) < 1e-9 and pose.still)
    local fan = { a = { 1.68, 0.95, 0.7 }, b = { -1.68, 0.95, 0.055 }, restA = 0.05, restB = 0.05, lead = -1, push = -1 }
    pose = EqPoles.fallPose(fan, 0)
    check("a fan's pole starts turned", math.abs(pose.ry - math.atan2(-0.645, 3.36)) < 1e-9 and pose.ry < 0)
    pose = EqPoles.fallPose(fan, 3)
    check("and stays turned as it lies", math.abs(pose.ry - math.atan2(-0.645, 3.36)) < 1e-9 and math.abs(pose.z - (0.3775 - slide)) < 1e-9)

    -- The shop's colour options: the same list, in the same order, as the generator writes.
    local source = io.open("art/source/show_jumps.py"):read("*a")
    local listed, same = 0, true
    for name, r, g, b in source:gmatch('%("(%w+)", %(([%d.]+), ([%d.]+), ([%d.]+)%)%)') do
        listed = listed + 1
        local entry = EqJumpColours.LIST[listed]
        if entry == nil or entry[1] ~= name or math.abs(entry[2] - tonumber(r)) > 1e-9
            or math.abs(entry[3] - tonumber(g)) > 1e-9 or math.abs(entry[4] - tonumber(b)) > 1e-9 then same = false end
    end
    check("jump colours match the generator's list", same and listed == #EqJumpColours.LIST, listed .. " listed")
    local red = EqJumpColours.colour(3)
    check("an option's index gives its colour", red ~= nil and red[1] == 0.55 and EqJumpColours.colour(99) == nil and EqJumpColours.colour(nil) == nil)
    check("a jump's colour key changes with its options",
        EqJumpColours.key({ eqPoleColour = 3 }) ~= EqJumpColours.key({ eqPoleColour = 4 }) and EqJumpColours.key(nil) == EqJumpColours.key({}))

    local down = { state = EqPoles.DOWN, downAt = 1000 }
    check("a dropped pole stays down a while", not EqPoles.mayReset(down, 1000 + EqPoles.RESET_MS - 1, false, false))
    check("then goes back up", EqPoles.mayReset(down, 1000 + EqPoles.RESET_MS, false, false))
    check("not while a round is under way", not EqPoles.mayReset(down, 1000 + EqPoles.RESET_MS, true, false))
    check("not while a rider is at the jump", not EqPoles.mayReset(down, 1000 + EqPoles.RESET_MS, false, true))
    check("a pole up or falling is left alone", not EqPoles.mayReset({ state = EqPoles.FALLING, downAt = 0 }, 99999, false, false))
    check("a clock gone back (new game) puts it up", EqPoles.mayReset(down, 500, false, false))
    local oxer = { { state = EqPoles.UP, home = { 0, 0.4, -0.55 } }, { state = EqPoles.UP, home = { 0, 0.9, -0.55 } },
        { state = EqPoles.UP, home = { 0, 0.95, 0.55 } } }
    check("running into an oxer's front knocks its front top pole", EqPoles.crashPole(oxer, -1.5) == oxer[2])
    check("from behind, its back pole", EqPoles.crashPole(oxer, 1.5) == oxer[3])
    oxer[2].state = EqPoles.DOWN
    check("with the top pole down, the one under it", EqPoles.crashPole(oxer, -1.5) == oxer[1])
    oxer[1].state, oxer[3].state = EqPoles.DOWN, EqPoles.DOWN
    check("nothing left up, nothing falls", EqPoles.crashPole(oxer, -1.5) == nil)
    check("our show jumps carry poles", EqPoles.isOurs("C:\\mods\\FS25_RealisticEquestrian\\placeables\\showJumps\\showJumpOxer.xml"))
    check("other jumps don't", not EqPoles.isOurs("FS25_RidingHall/props01.xml") and not EqPoles.isOurs(nil))

    -- A jumping horse's legs through a pole (EqPoles.legThrough): a pole along x at 1 m.
    local pa, pb = { 1.75, 1.0, 0 }, { -1.75, 1.0, 0 }
    check("a leg crossing the pole low knocks it", EqPoles.legThrough(pa, pb, { 0.3, 0.2 }, { 0.3, -0.2 }, 0.9))
    check("a leg crossing over the top doesn't", not EqPoles.legThrough(pa, pb, { 0.3, 0.2 }, { 0.3, -0.2 }, 1.1))
    check("a leg past the pole's end doesn't", not EqPoles.legThrough(pa, pb, { 2.2, 0.2 }, { 2.2, -0.2 }, 0.5))
    check("a leg landing on the pole knocks it", EqPoles.legThrough(pa, pb, { 0.3, 0.08 }, { 0.3, 0.12 }, 1.02))
    check("a leg landing beside it doesn't", not EqPoles.legThrough(pa, pb, { 0.3, 0.5 }, { 0.3, 0.6 }, 0.2))
    local hit, t = EqPoles.legThrough(pa, pb, { 1.0, 0.2 }, { 1.0, -0.2 }, 0.5)
    check("where along the pole: near its +x end", hit and t < 0.5, tostring(t))
    local low = { 1.7, 0.73, 0 }
    check("a crossrail's low end is lower", EqPoles.legThrough(low, { -1.7, 0.25, 0 }, { -1.5, 0.1 }, { -1.5, -0.1 }, 0.45) == false
        and EqPoles.legThrough(low, { -1.7, 0.25, 0 }, { 1.5, 0.1 }, { 1.5, -0.1 }, 0.45))
end)()

-- Sponsors for hosted events: data/sponsors.xml, brand sizes, offers, terms, fees and contracts.
;(function()
    local sp = EqSponsorship.read(TestXML.load("data/sponsors.xml"))
    check("sponsors: three sizes, shares add to 1", #sp.sizes == 3
        and math.abs(sp.sizes[1].share + sp.sizes[2].share + sp.sizes[3].share - 1) < 1e-9)
    check("sponsors: 12 offers a year (3 big, 4 moderate, 5 small)", sp.sizeByName.big.offers == 3
        and sp.sizeByName.moderate.offers == 4 and sp.sizeByName.small.offers == 5)
    check("sponsors: big contracts always 3 years", sp.sizeByName.big.yearsMin == 3 and sp.sizeByName.big.yearsMax == 3)
    check("sponsors: Lizard and no brand never offered", sp.skipBrands.LIZARD and sp.skipBrands.NONE)
    check("sponsors: animals, objects, hand tools and misc are no machines", sp.skipCategoryTypes.ANIMALS and sp.skipCategoryTypes.OBJECTS
        and sp.skipCategoryTypes.HANDTOOLS and sp.skipCategoryTypes.MISC and not sp.skipCategoryTypes.DRIVABLES)
    check("sponsors: cancel 15%, miss fee 75%, two misses leave", sp.cancelShare == 0.15 and sp.missFactor == 0.75 and sp.missesToLeave == 2)
    check("sponsors: price bands", EqSponsorship.bandOf(sp, 5000) == 1 and EqSponsorship.bandOf(sp, 50000) == 3
        and EqSponsorship.bandOf(sp, 5000000) == #sp.bands + 1)

    -- A made-up shop: A everywhere, B in two categories, C one, D and E too few machines.
    local items = {}
    local function add(brand, category, price) table.insert(items, { brand = brand, categories = { category }, price = price, name = brand .. category .. price }) end
    for i, category in ipairs({ "tractorsL", "tractorsM", "harvesters", "plows", "trailers" }) do
        add("A", category, 20000 * i)
        add("A", category, 260000)
        add("A", category, 500000)
    end
    add("B", "tractorsM", 260000); add("B", "trailers", 30000)
    for i = 1, 6 do add("B", "trailers", 30000 + i * 1000) end
    add("C", "plows", 8000); add("C", "plows", 9000); add("C", "plows", 9500)
    add("D", "plows", 4000); add("D", "plows", 750000)
    add("E", "forestry", 750000)
    add("LIZARD", "tractorsL", 1000); add("LIZARD", "plows", 2000)
    local profiles = EqSponsorship.profiles(sp, items)
    check("sponsors: Lizard left out of the shop", profiles.LIZARD == nil)
    check("sponsors: profile counts categories, bands, machines", profiles.A.categories == 5 and profiles.A.items == 15
        and profiles.B.categories == 2 and profiles.C.items == 3 and profiles.C.bands == 1)
    local ranked = EqSponsorship.rank(sp, profiles)
    check("sponsors: brands with under 3 machines are no sponsors", #ranked == 3 and profiles.D.size == nil and profiles.E.size == nil)
    check("sponsors: ranked by categories, then bands, then machines", ranked[1].brand == "A" and ranked[2].brand == "B"
        and ranked[3].brand == "C")
    check("sponsors: biggest brand is big, smallest small", ranked[1].size == "big" and ranked[3].size == "small")
    check("sponsors: too few machines for its place drops a size", (function()
        local few = EqSponsorship.rank(sp, { X = { brand = "X", categories = 9, bands = 3, items = 4, byCategory = {} },
            Y = { brand = "Y", categories = 1, bands = 1, items = 3, byCategory = {} } })
        return few[1].brand == "X" and few[1].size == "small"
    end)())

    local offers = EqSponsorship.makeOffers(sp, ranked, "sponsors 1 1 1")
    local again = EqSponsorship.makeOffers(sp, ranked, "sponsors 1 1 1")
    check("sponsors: never more offers than brands", #offers == 3)
    local same = #offers == #again
    for i, offer in ipairs(offers) do
        same = same and again[i].brand == offer.brand and again[i].fee == offer.fee and again[i].strictness == offer.strictness
    end
    check("sponsors: same seed, same offers", same)
    local seen, sane = {}, true
    for _, offer in ipairs(offers) do
        if seen[offer.brand] then sane = false end
        seen[offer.brand] = true
        local size = sp.sizeByName[offer.size]
        if offer.years < size.yearsMin or offer.years > size.yearsMax or offer.fee <= 0 or offer.fee % 500 ~= 0
            or offer.machines < 1 or offer.machines > sp.machinesMax or offer.window <= 0 or offer.brandingNeed < 1 or offer.brandingNeed > #sp.branding
            or math.abs(offer.window * 20 - math.floor(offer.window * 20 + 0.5)) > 1e-9 then sane = false end
    end
    check("sponsors: offers are sane, each brand once", sane)

    -- Loans (James, 2026-11-01): some sponsors lend a machine for each event month, Lizard always.
    check("sponsor loans: chance by size, Lizard always lends", sp.sizeByName.big.loan == 0.6 and sp.sizeByName.moderate.loan == 0.4
        and sp.sizeByName.small.loan == 0.25 and sp.loanBrands.LIZARD and math.abs(sp.loanTop - 0.34) < 1e-9)
    check("sponsor loans: roll", EqSponsorship.rollLoan({ loan = 1 }, nil) and not EqSponsorship.rollLoan({ loan = 0 }, EqRandom.new(1))
        and not EqSponsorship.rollLoan({ loan = 0.5 }, nil))
    check("sponsor loans: every offer says yes or no", (function()
        for _, o in ipairs(offers) do if type(o.loan) ~= "boolean" then return false end end
        return true
    end)())
    check("sponsor loans: some offers lend, not all", (function()
        local yes, no = 0, 0
        for seed = 1, 40 do
            for _, o in ipairs(EqSponsorship.makeOffers(sp, ranked, "loans " .. seed)) do
                if o.loan then yes = yes + 1 else no = no + 1 end
            end
        end
        return yes > 0 and no > 0
    end)())
    check("sponsor loans: who lends", EqSponsorship.lends(sp, "A", { loan = true }) and not EqSponsorship.lends(sp, "A", { loan = false })
        and not EqSponsorship.lends(sp, "A", nil) and EqSponsorship.lends(sp, "LIZARD", nil) and EqSponsorship.lends(sp, "Lizard", nil))
    local fleet = { { key = "cheapTractor", price = 30000, drivable = true }, { key = "plough", price = 900000, drivable = false },
        { key = "bigTractor", price = 400000, drivable = true }, { key = "midTractor", price = 120000, drivable = true },
        { key = "loader", price = 90000, drivable = true }, { key = "pickup", price = 50000, drivable = true },
        { key = "truck", price = 200000, drivable = true } }
    check("sponsor loans: one of the dearest that drives itself", EqSponsorship.pickLoan(fleet, 0, 0.34).key == "bigTractor"
        and EqSponsorship.pickLoan(fleet, 0.99, 0.34).key == "midTractor" and EqSponsorship.pickLoan(fleet, 0.5, 0.34).key == "truck")
    check("sponsor loans: never anything outside the top share", (function()
        for i = 0, 100 do
            local key = EqSponsorship.pickLoan(fleet, i / 100, 0.34).key
            if key ~= "bigTractor" and key ~= "truck" and key ~= "midTractor" then return false end
        end
        return true
    end)())
    check("sponsor loans: implements when the brand makes nothing that drives",
        EqSponsorship.pickLoan({ { key = "x", price = 5, drivable = false }, { key = "y", price = 9, drivable = false } }, 0, 0.34).key == "y")
    check("sponsor loans: nothing to lend", EqSponsorship.pickLoan({}, 0.5) == nil and EqSponsorship.pickLoan(nil, 0.5) == nil)
    check("sponsor loans: a small brand still lends its dearest", EqSponsorship.pickLoan({ { key = "only", price = 1, drivable = true } }, 0.9).key == "only")
    check("sponsor loans: kept in the save", (function()
        local xml = memoryXML()
        EqSponsorship.saveOffer(xml, "o", { brand = "A", size = "big", loan = true })
        EqSponsorship.saveOffer(xml, "p", { brand = "B", size = "small", loan = false })
        return EqSponsorship.loadOffer(xml, "o").loan == true and EqSponsorship.loadOffer(xml, "p").loan == false
    end)())

    -- Strictness: hard bargains ask more and give more.
    local relaxedFee, strictFee = EqSponsorship.term(sp, "fee", 0), EqSponsorship.term(sp, "fee", 1)
    check("sponsors: strict deals pay more (80% to 130%)", math.abs(relaxedFee - 0.8) < 1e-9 and math.abs(strictFee - 1.3) < 1e-9)
    check("sponsors: strict deals ask for more machines", EqSponsorship.term(sp, "budget", 1) > EqSponsorship.term(sp, "budget", 0))
    check("sponsors: deal words", EqSponsorship.word(sp, 0.1) == "relaxed" and EqSponsorship.word(sp, 0.3) == "fair"
        and EqSponsorship.word(sp, 0.6) == "demanding" and EqSponsorship.word(sp, 0.9) == "hardBargain")
    -- Machines to own by price (James, 2026-11-19): about what the budget buys at the brand's
    -- median price, never none, never 4 or more.
    check("sponsors: machines to own by price", EqSponsorship.machinesNeeded(300000, 150000) == 2
        and EqSponsorship.machinesNeeded(300000, 120000) == 3 and EqSponsorship.machinesNeeded(60000, 500000) == 1
        and EqSponsorship.machinesNeeded(60000, 0) == 1)
    check("sponsors: machines to own capped by size: small 1, moderate 2, big 3",
        EqSponsorship.machinesMaxFor(sp, sp.sizeByName.small) == 1 and EqSponsorship.machinesMaxFor(sp, sp.sizeByName.moderate) == 2
        and EqSponsorship.machinesMaxFor(sp, sp.sizeByName.big) == 3)
    check("sponsors: never more than 3 machines to own", sp.machinesMax == 3
        and EqSponsorship.machinesNeeded(1000000, 2000, sp.machinesMax) == 3)
    check("sponsors: median price", EqSponsorship.median({ 5, 1, 3 }) == 3 and EqSponsorship.median({ 4, 1, 2, 3 }) == 2.5
        and EqSponsorship.median({}) == 0)
    check("sponsors: dear tractors ask for fewer than cheap implements", (function()
        local dear, cheap = { median = 152000 }, { median = 65000 }
        for i = 0, 10 do
            local strictness = i / 10
            local big = EqSponsorship.machinesFor(sp, sp.sizeByName.big, dear, strictness)
            local moderate = EqSponsorship.machinesFor(sp, sp.sizeByName.moderate, cheap, strictness)
            if big < 1 or big > 2 or moderate ~= 2 then return false end
        end
        return EqSponsorship.machinesFor(sp, sp.sizeByName.small, dear, 1) == 1
            and EqSponsorship.machinesFor(sp, sp.sizeByName.small, { median = 500 }, 1) == 1
    end)())
    check("sponsors: old offers asked for machines by price, never more", (function()
        local old = { brand = "F", size = "big", machines = 4, strictness = 0 }
        local kept = { brand = "F", size = "big", machines = 1, strictness = 1 }
        local new = { brand = "F", size = "big", machines = 3, strictness = 1, machineRule = EqSponsorship.MACHINE_RULE }
        local profile = { median = 152000 }
        return EqSponsorship.rescaleMachines(sp, old, profile) and old.machines == 1 and old.machineRule == EqSponsorship.MACHINE_RULE
            and EqSponsorship.rescaleMachines(sp, kept, profile) and kept.machines == 1
            and not EqSponsorship.rescaleMachines(sp, new, profile) and new.machines == 3
            and not EqSponsorship.rescaleMachines(sp, { size = "big", machines = 4 }, nil)
    end)())
    check("sponsors: shares on 5% steps", EqSponsorship.round5(0.37) == 0.35 and EqSponsorship.round5(0.38) == 0.4
        and EqSponsorship.round5(0.6) == 0.6)
    local old = EqSponsorship.tidy(sp, { size = "big", machines = 11, window = 0.43, repair = 0.21, repaint = 0.52, purchase = 0.07, strictness = 1 })
    check("sponsors: old saved offers tidied", old.machines == 3 and old.brandingNeed == 3 and old.window == 0.45 and old.repair == 0.2
        and old.repaint == 0.5 and old.purchase == 0.05)

    -- Competitor clause: B's 260k tractor sits within 30% of A's 260k tractor.
    local offer = { brand = "A", size = "big", window = 0.3, machines = 2, fee = 150000, brandingNeed = 1, popularity = 10, target = 70, years = 3 }
    local owned = { { brand = "A", categories = { "tractorsL" }, price = 20000 }, { brand = "B", categories = { "tractorsM" }, price = 300000, name = "Big B" },
        { brand = "C", categories = { "balers" }, price = 50000 } }
    local clashes = EqSponsorship.clashes(offer, profiles.A, owned)
    check("sponsors: a rival machine near a sponsor price clashes", #clashes == 1 and clashes[1].name == "Big B")
    owned[2].price = 120000
    check("sponsors: outside the window, no clash", #EqSponsorship.clashes(offer, profiles.A, owned) == 0)
    owned[2].price = 300000
    local checks = EqSponsorship.signChecks(sp, offer, { owned = owned, profile = profiles.A, boards = 0 })
    check("sponsors: can't sign with a rival, too few machines and no board", not checks.ok)
    owned[2] = { brand = "A", categories = { "plows" }, price = 60000 }
    checks = EqSponsorship.signChecks(sp, offer, { owned = owned, profile = profiles.A, boards = 1 })
    check("sponsors: two of theirs, no rivals, one board: can sign", checks.ok)
    offer.exclusive = true
    checks = EqSponsorship.signChecks(sp, offer, { owned = owned, profile = profiles.A, boards = 1, contract = { brand = "Z" } })
    check("sponsors: an exclusive sponsor wants no other", not checks.ok)

    -- Several sponsors (James, 2026-10-31): up to three, big always exclusive, moderate maybe,
    -- small never, and never two in the same shop category.
    check("sponsors: up to three at once", sp.maxSponsors == 3)
    check("sponsors: big always exclusive, small never", EqSponsorship.rollExclusive(sp.sizeByName.big, EqRandom.new(1))
        and not EqSponsorship.rollExclusive(sp.sizeByName.small, EqRandom.new(1)))
    check("sponsors: moderate sometimes exclusive", (function()
        local rng, yes = EqRandom.new("moderate"), 0
        for _ = 1, 200 do if EqSponsorship.rollExclusive(sp.sizeByName.moderate, rng) then yes = yes + 1 end end
        return yes > 60 and yes < 140
    end)())
    local function offerOf(list, size)
        for _, o in ipairs(list) do if o.size == size then return o end end
    end
    check("sponsors: offers carry exclusivity", offerOf(offers, "big").exclusive == true and offerOf(offers, "small").exclusive == false)
    local shop2 = {}
    local function add2(brand, category, price) table.insert(shop2, { brand = brand, categories = { category }, price = price, name = brand .. category }) end
    add2("ZETOR", "tractorsS", 30000); add2("ZETOR", "tractorsM", 60000)
    add2("STEYR", "tractorsM", 70000); add2("STEYR", "tractorsL", 150000)
    add2("KRONE", "balers", 40000); add2("KRONE", "mowers", 20000); add2("KRONE", "tedders", 15000)
    add2("POTT", "plows", 9000); add2("POTT", "cultivators", 8000); add2("POTT", "plows", 9500)
    add2("BUCK", "trailers", 9000); add2("BUCK", "trailers", 9100); add2("BUCK", "trailers", 9200)
    add2("TREE", "forestry", 9000)
    local p2 = EqSponsorship.profiles(sp, shop2)
    check("sponsors: tractors are easy kit, plows are not", p2.ZETOR.easy and p2.STEYR.easy and not p2.POTT.easy)
    local r2 = EqSponsorship.rank(sp, p2)
    check("sponsors: two tractors are enough for a small sponsor (easy kit)", p2.ZETOR.size == "small" and p2.STEYR.size == "small")
    check("sponsors: one forestry machine still no sponsor", p2.TREE.size == nil and #r2 == 5)
    check("sponsors: one car is enough", (function()
        local p = EqSponsorship.profiles(sp, { { brand = "CAR", categories = { "cars" }, price = 40000 } })
        EqSponsorship.rank(sp, p)
        return p.CAR.size == "small"
    end)())
    check("sponsors: Zetor and Steyr share medium tractors", table.concat(EqSponsorship.sharedCategories(p2.ZETOR, p2.STEYR), ",") == "tractorsM")
    local function small(brand) return { brand = brand, size = "small", machines = 1, window = 0.2, brandingNeed = 1, exclusive = false, fee = 4000 } end
    local mine = { { brand = "ZETOR", categories = { "tractorsS" }, price = 30000 }, { brand = "STEYR", categories = { "tractorsL" }, price = 150000 },
        { brand = "KRONE", categories = { "balers" }, price = 40000 }, { brand = "POTT", categories = { "plows" }, price = 9000 },
        { brand = "BUCK", categories = { "trailers" }, price = 9000 } }
    local zetor = EqSponsorship.contractFrom(small("ZETOR"), 0)
    local function checksFor(brand, contracts)
        return EqSponsorship.signChecks(sp, small(brand), { owned = mine, profile = p2[brand], boards = 1, contracts = contracts, profiles = p2 })
    end
    local function failed(c, id)
        for _, check in ipairs(c) do if check.id == id then return not check.ok end end
    end
    local c = checksFor("STEYR", { zetor })
    check("sponsors: no Steyr next to Zetor (same category)", not c.ok and failed(c, "overlap") and not failed(c, "exclusive"))
    check("sponsors: overlap names the sponsor and category", c[#c].brands[1].brand == "ZETOR" and c[#c].brands[1].categories[1] == "tractorsM")
    c = checksFor("KRONE", { zetor })
    check("sponsors: Krone next to Zetor is fine", c.ok)
    local krone = EqSponsorship.contractFrom(small("KRONE"), 0)
    check("sponsors: a third non-exclusive sponsor", checksFor("POTT", { zetor, krone }).ok)
    local pott = EqSponsorship.contractFrom(small("POTT"), 0)
    c = checksFor("BUCK", { zetor, krone, pott })
    check("sponsors: never a fourth", not c.ok and failed(c, "slots"))
    local big = { brand = "STEYR", size = "big", fee = 150000, exclusive = true }
    c = checksFor("KRONE", { big })
    check("sponsors: nothing beside an exclusive sponsor", not c.ok and failed(c, "exclusive"))
    check("sponsors: other sponsors' machines are no rivals", #EqSponsorship.clashes({ brand = "KRONE", window = 1 },
        { byCategory = { tractorsS = { 30000 } } }, mine, { ZETOR = true }) == 0
        and #EqSponsorship.clashes({ brand = "KRONE", window = 1 }, { byCategory = { tractorsS = { 30000 } } }, mine) == 1)
    check("sponsors: the biggest sponsor names the event", EqSponsorship.lead({ zetor, { brand = "M", size = "moderate", fee = 30000 }, krone }).brand == "M"
        and EqSponsorship.lead({ zetor, EqSponsorship.contractFrom(small("KRONE"), 1) }).brand == "ZETOR" and EqSponsorship.lead({}) == nil)
    -- Very cheap kit (James, 2026-11-19): under a quarter of the brand's median price counts half.
    check("sponsors: very cheap machines count half", sp.cheapWeight == 0.5
        and EqSponsorship.ownedOf("F", { { brand = "F" }, { brand = "F", cheap = true }, { brand = "F", cheap = true } }, sp.cheapWeight) == 2
        and EqSponsorship.ownedOf("F", { { brand = "F", cheap = true } }) == 1
        and EqSponsorship.isCheap(sp, { median = 65000 }, 14000) and not EqSponsorship.isCheap(sp, { median = 65000 }, 20000)
        and not EqSponsorship.isCheap(sp, nil, 1))
    check("sponsors: discounts start 3 months after signing, on the sponsor's brand only", (function()
        local c = { { brand = "M", signedMonth = 10, repair = 0.15, repaint = 0.35, purchase = 0.05 } }
        return EqSponsorship.discount(c, "M", "purchase", 12, sp.discountMonths) == 0
            and sp.discountMonths == 3
            and EqSponsorship.discount(c, "M", "purchase", 13, sp.discountMonths) == 0.05
            and EqSponsorship.discount(c, "M", "repaint", 20, 3) == 0.35
            and EqSponsorship.discount(c, "Z", "repair", 20, 3) == 0
            and EqSponsorship.discount({}, "M", "repair", 20, 3) == 0
            and EqSponsorship.discount({ c[1], { brand = "M", signedMonth = 0, repair = 0.3 } }, "M", "repair", 20, 3) == 0.3
    end)())
    check("sponsors: two tractors and a cheap weight is not 3", not EqSponsorship.signChecks(sp,
        { brand = "F", size = "big", machines = 3, window = 0.1, brandingNeed = 1, exclusive = true },
        { owned = { { brand = "F" }, { brand = "F" }, { brand = "F", cheap = true } }, profile = { byCategory = {} }, boards = 1 }).ok)
    local oldBig = EqSponsorship.tidy(sp, { size = "big", strictness = 0.5 })
    local oldSmall = EqSponsorship.tidy(sp, { size = "small", strictness = 0.5, exclusive = true })
    check("sponsors: old saves: big exclusive, small not", oldBig.exclusive == true and oldSmall.exclusive == false)

    local order = { novice = 1, intermediate = 2, championship = 3 }
    check("sponsors: big pays full at Championship, 25% at Intermediate, none at Novice",
        EqSponsorship.feeShare(sp, offer, "championship", order) == 1 and EqSponsorship.feeShare(sp, offer, "intermediate", order) == 0.25
        and EqSponsorship.feeShare(sp, offer, "novice", order) == 0)
    check("sponsors: moderate from Intermediate, small everything",
        EqSponsorship.feeShare(sp, { size = "moderate" }, "novice", order) == 0 and EqSponsorship.feeShare(sp, { size = "moderate" }, "intermediate", order) == 1
        and EqSponsorship.feeShare(sp, { size = "small" }, "novice", order) == 1)
    check("sponsors: branding levels Low 1, Medium 5, High 10 boards", #sp.branding == 3 and EqSponsorship.brandingLevel(sp, 0) == 0
        and EqSponsorship.brandingLevel(sp, 4) == 1 and EqSponsorship.brandingLevel(sp, 5) == 2 and EqSponsorship.brandingLevel(sp, 12) == 3)
    check("sponsors: branding pays half at Low, full at High", EqSponsorship.brandingFactor(sp, offer, 0) == 0
        and EqSponsorship.brandingFactor(sp, offer, 2) == 0.5 and EqSponsorship.brandingFactor(sp, offer, 6) == 0.75
        and EqSponsorship.brandingFactor(sp, offer, 10) == 1)
    check("sponsors: below the required branding pays nothing", EqSponsorship.brandingFactor(sp, { brandingNeed = 2 }, 4) == 0
        and EqSponsorship.brandingFactor(sp, { brandingNeed = 2 }, 5) == 0.75)
    check("sponsors: strict offers need more branding", EqSponsorship.brandingNeed(sp, EqSponsorship.term(sp, "branding", 0)) == 1
        and EqSponsorship.brandingNeed(sp, EqSponsorship.term(sp, "branding", 1)) == 3)
    local contract = EqSponsorship.contractFrom(offer, 24)
    check("sponsors: contract runs its years", contract.endMonth == 60 and contract.yearEnd == 36 and contract.feeFactor == 1 and offer.endMonth == nil)
    check("sponsors: event fee", EqSponsorship.eventFee(sp, contract, "championship", order, 10, true) == 150000
        and EqSponsorship.eventFee(sp, contract, "intermediate", order, 10, true) == 37500
        and EqSponsorship.eventFee(sp, contract, "championship", order, 5, true) == 112500)
    check("sponsors: a 3 Day Event pays 1.5 times", sp.eventingFactor == 1.5
        and EqSponsorship.eventFee(sp, contract, "championship", order, 10, true, "eventing") == 225000
        and EqSponsorship.eventFee(sp, contract, "championship", order, 10, true, "showJumping") == 150000
        and EqSponsorship.eventFee(sp, contract, "intermediate", order, 5, true, "eventing") == 42200)
    check("sponsors: no fee reasons", select(2, EqSponsorship.eventFee(sp, contract, "novice", order, 10, true)) == "rating"
        and select(2, EqSponsorship.eventFee(sp, contract, "championship", order, 10, false)) == "machines"
        and select(2, EqSponsorship.eventFee(sp, contract, "championship", order, 0, true)) == "boards")
    check("sponsors: yearly target", EqSponsorship.meetsTarget(sp, contract, "intermediate", order, 70, nil)
        and not EqSponsorship.meetsTarget(sp, contract, "intermediate", order, 69, nil)
        and not EqSponsorship.meetsTarget(sp, contract, "novice", order, 90, nil))
    contract.top3 = true
    check("sponsors: strict targets need a top 3", not EqSponsorship.meetsTarget(sp, contract, "championship", order, 80, 4)
        and EqSponsorship.meetsTarget(sp, contract, "championship", order, 80, 3))
    contract.met = false
    check("sponsors: a miss cuts next year's fee", EqSponsorship.closeYear(sp, contract) == false and contract.feeFactor == 0.75
        and contract.misses == 1)
    check("sponsors: missed fee", EqSponsorship.eventFee(sp, contract, "championship", order, 10, true) == 112500)
    check("sponsors: two misses and it leaves", EqSponsorship.closeYear(sp, contract) == true)
    contract.misses, contract.met = 1, true
    check("sponsors: a met year resets", EqSponsorship.closeYear(sp, contract) == false and contract.misses == 0 and contract.feeFactor == 1)
    local cost, yearsLeft = EqSponsorship.cancelCost(sp, { fee = 150000, endMonth = 42 }, 24)
    check("sponsors: cancel 18 months early costs 2 years at 15%", cost == 45000 and yearsLeft == 2)
    check("sponsors: cancelling at the end costs nothing", EqSponsorship.cancelCost(sp, { fee = 150000, endMonth = 24 }, 24) == 0)
end)()

-- Hosting your own event: data/hosting.xml, the requirement checks, popularity and takings.
;(function()
    local host = EqHosting.read(TestXML.load("data/hosting.xml"))
    check("hosting: three ratings", #host.ratings == 3 and host.ratingByName.championship ~= nil)
    for _, rating in ipairs(host.ratings) do
        check("hosting: rating " .. rating.name .. " uses a known tier", config.tierByName[rating.tier] ~= nil)
    end
    check("hosting: fields 8/16/32", host.ratingByName.novice.field == 8 and host.ratingByName.intermediate.field == 16
        and host.ratingByName.championship.field == 32)
    check("hosting: bleachers match by keyword", EqHosting.isSeatingXml(host, "C:/mods/FS25_BleachersPack/xml/bleachers5Row.xml"))
    check("hosting: our bleachers match", EqHosting.isSeatingXml(host, "mods/FS25_RealisticEquestrian/placeables/bleachers/bleachers8x16.xml"))
    check("hosting: a shed is not a bleacher", not EqHosting.isSeatingXml(host, "$data/placeables/sheds/shed01.xml"))

    check("hosting: arena sizes", EqHosting.arenaLength(31.2) == 30 and EqHosting.arenaLength(41.2) == 40
        and EqHosting.arenaLength(61.2) == 60 and EqHosting.arenaLength(12) == 0)
    local arenas = EqHosting.arenasFromMarkers({
        { letter = "A", x = 0, z = 0, arena = true, arenaId = 7 }, { letter = "C", x = 0, z = 41.2, arena = true, arenaId = 7 },
        { letter = "X", x = 0, z = 20.6, arena = true, arenaId = 7 },
        { letter = "A", x = 200, z = 0 }, { letter = "C", x = 200, z = 61 }, { letter = "C", x = 500, z = 0 },
    })
    check("hosting: our arena and a loose pair make two arenas", #arenas == 2, tostring(#arenas))
    check("hosting: arena lengths read", arenas[1].length == 40 and arenas[2].length == 60)

    local feedNeedEach = 1000
    local venue = {
        courses = {
            { name = "SJ small", kind = "showJumping", jumps = 7, length = 400, seating = 0, indoor = false },
            { name = "SJ big", kind = "showJumping", jumps = 13, length = 500, seating = 1, indoor = true },
            { name = "XC", kind = "crossCountry", jumps = 32, length = 2600, seating = 0, indoor = false },
        },
        arenas = { { name = "20x40", length = 40, seating = 1, indoor = false } },
        freePlaces = 14, feed = 14000, feedPerHorse = feedNeedEach, facilityKinds = 1,
    }
    local result = EqHosting.check(host, "showJumping", "championship", venue)
    check("hosting: championship show jumping passes with 13 jumps, a bleacher and indoors (stables aside)",
        result.picks.showJumping.name == "SJ big")
    local failed = {}
    for _, c in ipairs(result.checks) do if not c.ok then failed[c.id] = c end end
    check("hosting: 30 visitors need 30 places", failed.stables ~= nil and failed.stables.need == 30 and failed.feed ~= nil)
    check("hosting: only stables and feed fail", failed.showJumps == nil and failed.showJumpingSeating == nil)

    result = EqHosting.check(host, "eventing", "intermediate", venue)
    check("hosting: intermediate 3 Day Event passes", result.ok, (function()
        local t = {}
        for _, c in ipairs(result.checks) do if not c.ok then table.insert(t, c.id) end end
        return table.concat(t, " ")
    end)())
    check("hosting: 3 Day Event setup fee 1.5x", result.setupFee == 33000)
    check("hosting: visitors = field less own places", result.visitors == 14 and result.feedNeed == 14000)

    result = EqHosting.check(host, "crossCountry", "championship", venue)
    check("hosting: 2600 m falls short of 3000", not result.ok and result.checks[1].id == "xcLength" and not result.checks[1].ok)
    result = EqHosting.check(host, "dressage", "novice", { courses = {}, arenas = {}, freePlaces = 0, feed = 0, feedPerHorse = 0 })
    check("hosting: no arena fails dressage", not result.ok and result.checks[1].id == "arena" and result.checks[1].have == 0)

    local novice = EqHosting.check(host, "showJumping", "novice", venue)
    local score, parts = EqHosting.popularity(host, "showJumping", novice, { facilityKinds = 1, reputation = 0 })
    -- 13 jumps against 6 is far over the minimum: full course points; 1 bleacher + indoor over 0 needed.
    check("hosting: popularity adds base, course, seating and facilities", score == 30 + 15 + 15 + 5, tostring(score))
    check("hosting: popularity parts listed", parts[1].id == "base" and #parts == 4)
    -- More variables (James, 2026-11-01): stars by skill word, booking ahead, advertising, shops, buzz, weather.
    check("hosting: star points by skill word", EqHosting.starPoints(host, 79) == 0 and EqHosting.starPoints(host, 80) == 3
        and EqHosting.starPoints(host, 92) == 6 and EqHosting.starPoints(host, 99) == 10 and EqHosting.starPoints(host, nil) == 0)
    check("hosting: booking ahead +2 a month beyond the first, at most 10", EqHosting.aheadPoints(host, 1) == 0
        and EqHosting.aheadPoints(host, 3) == 4 and EqHosting.aheadPoints(host, 6) == 10 and EqHosting.aheadPoints(host, 12) == 10)
    check("hosting: advertising costs by rating", EqHosting.advertCost(host, "local", "novice") == 250
        and EqHosting.advertCost(host, "national", "championship") == 15000 and EqHosting.advertCost(host, nil, "novice") == 0)
    check("hosting: shop points", EqHosting.shopPoints(host, { sources = 1, goods = 0 }) == 2
        and EqHosting.shopPoints(host, { sources = 2, goods = 3 }) == 5 and EqHosting.shopPoints(host, { sources = 1, goods = 12 }) == 6
        and EqHosting.shopPoints(host, nil) == 0)
    local plain = EqHosting.popularity(host, "showJumping", novice, {})
    local extras, extraParts = EqHosting.popularity(host, "showJumping", novice, { monthsAhead = 6, advert = "national",
        shops = { sources = 1, goods = 1 }, buzz = -2, starRating = 95 })
    check("hosting: ahead, advert, shops, buzz and star add up", extras == plain + 10 + 8 + 3 - 2 + 6, tostring(extras))
    local ids = {}
    for _, part in ipairs(extraParts) do ids[part.id] = part.points end
    check("hosting: new parts listed", ids.ahead == 10 and ids.advert == 8 and ids.shops == 3 and ids.buzz == -2 and ids.star == 6)
    for _ = 1, 50 do
        local roll = EqHosting.rollBuzz(host)
        if roll < -5 or roll > 5 then check("hosting: buzz in -5..5", false, tostring(roll)) end
    end

    -- Weather, hour by hour: hail worst, then snow, then rain; tornado a one-off; indoors stays dry.
    local tally = {}
    for _ = 1, 10 do EqHosting.countWeather(host, tally, "SUN", 1) end
    check("hosting: sunny hours cost nothing", EqHosting.weatherLoss(host, tally) == 0 and tally.hours == 10)
    local rain, snow, hail = {}, {}, {}
    for i = 1, 10 do
        EqHosting.countWeather(host, rain, i <= 2 and "RAIN" or "SUN", 1)
        EqHosting.countWeather(host, snow, i <= 2 and "SNOW" or "SUN", 1)
        EqHosting.countWeather(host, hail, i <= 2 and "HAIL" or "SUN", 1)
    end
    local lostRain, lostSnow, lostHail = EqHosting.weatherLoss(host, rain), EqHosting.weatherLoss(host, snow), EqHosting.weatherLoss(host, hail)
    check("hosting: hail worse than snow worse than rain", lostHail > lostSnow and lostSnow > lostRain and lostRain == 8,
        string.format("%d %d %d", lostRain, lostSnow, lostHail))
    local indoors = {}
    for _ = 1, 10 do EqHosting.countWeather(host, indoors, "HAIL", 0) end
    check("hosting: indoors the weather costs nothing", EqHosting.weatherLoss(host, indoors) == 0)
    local twister = {}
    check("hosting: first tornado hour reported", EqHosting.countWeather(host, twister, "TWISTER", 1) == true)
    check("hosting: once only", EqHosting.countWeather(host, twister, "TWISTER", 1) == false)
    for _ = 1, 100 do EqHosting.countWeather(host, twister, "SUN", 1) end
    check("hosting: a tornado costs 15 on top", EqHosting.weatherLoss(host, twister) == 15 + math.floor(40 * 8 / 102 + 0.5),
        tostring(EqHosting.weatherLoss(host, twister)))
    local storm = { hours = 10, bad = 100, flat = 15 }
    check("hosting: weather loss capped", EqHosting.weatherLoss(host, storm) == 25)
    local withRain = EqHosting.popularity(host, "showJumping", novice, { weather = rain })
    check("hosting: weather part", withRain == plain - 8)
    local dryGate = EqHosting.takings(host, "showJumping", host.ratingByName.championship, 100, 2)
    local wetGate = EqHosting.takings(host, "showJumping", host.ratingByName.championship, 100, 2, { hours = 10, bad = 5 })
    check("hosting: wet hours cut the gate", wetGate.gate == math.floor(dryGate.gate * 0.7 + 0.5) and wetGate.entries == dryGate.entries)
    local soaked = EqHosting.takings(host, "showJumping", host.ratingByName.championship, 100, 2, { hours = 10, bad = 10 })
    check("hosting: gate never below 40%", soaked.gate == math.floor(dryGate.gate * 0.4 + 0.5))

    -- Outdoors: indoor show jumping and dressage stay dry; cross country counts its jumps outdoors.
    check("hosting: indoor show jumping is dry", EqHosting.outdoorShare("showJumping", { showJumping = { indoor = true } }) == 0)
    check("hosting: outdoor dressage is wet", EqHosting.outdoorShare("dressage", { dressage = { indoor = false } }) == 1)
    check("hosting: 3 Day Event averages its phases", math.abs(EqHosting.outdoorShare("eventing",
        { dressage = { indoor = true }, showJumping = { indoor = true }, crossCountry = { outdoor = 0.4 } }) - 0.4 / 3) < 1e-9)

    -- Course quality: different obstacles and a mix of jump types, subtle.
    local same = {}
    for i = 1, 10 do table.insert(same, { x = (i % 2) * 10, z = 0, type = "oxer" }) end
    local varied = {}
    for i = 1, 10 do table.insert(varied, { x = i * 10, z = 0, type = "type" .. (i % 5) }) end
    check("hosting: jumping the same two jumps is poor", math.abs(EqHosting.courseQuality(host, same) - (0.5 * 0.2 + 0.5 * 0.2)) < 1e-9)
    check("hosting: ten jumps of five types is full", EqHosting.courseQuality(host, varied) == 1)
    check("hosting: no jumps no quality", EqHosting.courseQuality(host, {}) == 0)
    local qualityVenue = { courses = { { name = "SJ", kind = "showJumping", jumps = 7, length = 400, seating = 0, quality = 0.5 } },
        arenas = {}, freePlaces = 0, feed = 0, feedPerHorse = 0 }
    local qualityResult = EqHosting.check(host, "showJumping", "novice", qualityVenue)
    check("hosting: quality read from the picked course", qualityResult.quality == 0.5)
    local _, qParts = EqHosting.popularity(host, "showJumping", qualityResult, {})
    local qPoints = 0
    for _, part in ipairs(qParts) do if part.id == "quality" then qPoints = part.points end end
    check("hosting: quality worth up to 5", qPoints == 3, tostring(qPoints))

    -- Souvenirs and refreshments: a few hundred litres, shared out, at the best price + 25%.
    local sale = EqHosting.goodsSale(host, "intermediate", 100, { { name = "BREAD", litres = 1000, price = 2 },
        { name = "CHEESE", litres = 50, price = 4 }, { name = "CAKE", litres = 0, price = 3 } })
    local soldOf = {}
    for _, item in ipairs(sale.items) do soldOf[item.name] = item end
    check("hosting: goods sale shares 250 l", sale.litres == 250 and soldOf.CHEESE.litres == 50 and soldOf.BREAD.litres == 200
        and soldOf.CAKE == nil, tostring(sale.litres))
    check("hosting: goods sell at +25%", sale.total == 200 * 2 * 1.25 + 50 * 4 * 1.25, tostring(sale.total))
    local quiet = EqHosting.goodsSale(host, "novice", 0, { { name = "BREAD", litres = 1000, price = 1 } })
    check("hosting: half as much at popularity 0", quiet.litres == 50)
    check("hosting: nothing to sell", EqHosting.goodsSale(host, "novice", 100, {}).total == 0)
    check("hosting: popularity stays in 0..100", EqHosting.popularity(host, "dressage", novice, { reputation = -1000 }) >= 0)
    check("hosting: reputation range", EqHosting.nextReputation(host, 18, true) == 20 and EqHosting.nextReputation(host, -20, false) == -25)
    -- every popularity part the Host page names has an English text (other languages: the parity check)
    do
        local source = io.open("scripts/hosting/EqHosting.lua"):read("*a")
        local body = source:match("function EqHosting%.popularity%(.-\nend\n")
        local en = io.open("translations/translation_en.xml"):read("*a")
        local ids = 0
        for id in (body or ""):gmatch('add%("([%w_]+)"') do
            ids = ids + 1
            check("hosting: eq_host_part_" .. id .. " has a text", en:find('name="eq_host_part_' .. id .. '"', 1, true) ~= nil)
        end
        check("hosting: popularity parts found", ids >= 10, ids)
    end

    local champ = host.ratingByName.championship
    local low = EqHosting.takings(host, "showJumping", champ, 50, 2)
    local high = EqHosting.takings(host, "showJumping", champ, 100, 2)
    check("hosting: turnout 75% at 50", low.competitors == 23 and low.visitors == 30, tostring(low.competitors))
    check("hosting: full turnout at 100", high.competitors == 30 and high.entries == 105000 and high.gate == 24000)
    local three = EqHosting.takings(host, "eventing", host.ratingByName.novice, 100, 0)
    check("hosting: 3 Day Event visitors pay double", three.entryFee == 1200 and three.total == 6 * 1200)

    -- Booking months: from next month, at least the interval after the last event, up to a year ahead.
    local months = EqHostManager.choices(10, nil, 6)
    check("host booking: first choice is next month", months[1] == 11 and months[#months] == 22 and #months == 12)
    months = EqHostManager.choices(10, 8, 6)
    check("host booking: waits the interval after the last event", months[1] == 14 and months[#months] == 22)
    check("host booking: nothing within a year of a far booking", #EqHostManager.choices(10, 20, 12) == 0)
    check("host booking: refund half two months ahead", EqHostManager.refundFor({ month = 12, setupFee = 20000 }, 10) == 10000)
    check("host booking: no refund the month before", EqHostManager.refundFor({ month = 12, setupFee = 20000 }, 11) == 0)

    -- The event month: a day's feed, and the checks a running event can fail.
    check("host month: a day's feed for the visitors", EqHostManager.dailyFeed(3000, 14, 3) == 14000)
    do
        local event = { discipline = "crossCountry", venue = "My farm", hosted = { rating = "novice", popularity = 60, setupFee = 5000, feedEaten = 4200,
            takings = { competitors = 5, visitors = 6, entries = 3000, gate = 0, total = 3000 },
            report = { podium = { "A", "B", "C" }, field = 7, placings = { { name = "Tango", place = 2 } } } } }
        local report = EqHostManager.report(event, 40)
        check("host report: turnout, money and podium", report.competitors == 5 and report.visitors == 6 and report.total == 3000
            and report.setupFee == 5000 and report.podium[1] == "A" and report.field == 7 and report.day == 40)
        check("host report: the feed the visitors ate", report.feed == 4200)
        check("host report: your horses' places", report.mine[1].name == "Tango" and report.mine[1].place == 2)
        local saved = EqHostManager.history
        EqHostManager.history = {}
        for i = 1, EqHostManager.HISTORY_KEPT + 2 do EqHostManager.keepReport(1, { day = i }) end
        check("host report: newest first, a few kept", #EqHostManager.history[1] == EqHostManager.HISTORY_KEPT
            and EqHostManager.history[1][1].day == EqHostManager.HISTORY_KEPT + 2)
        EqHostManager.history = saved
    end
    check("host month: no visitors eat nothing", EqHostManager.dailyFeed(3000, 0, 3) == 0)
    local short = EqHosting.check(host, "dressage", "novice", { courses = {}, arenas = {}, freePlaces = 0, feed = 0, feedPerHorse = 100 })
    local failed = EqHostManager.failedChecks(short, true)
    local hasFeed = false
    for _, id in ipairs(failed) do if id == "feed" then hasFeed = true end end
    check("host month: daily checks leave the month's feed out", #failed > 0 and failed[1] == "stables" and not hasFeed)
    local onlyFarm = true
    for _, id in ipairs(failed) do onlyFarm = onlyFarm and (id == "stables" or id == "feed") end
    check("host month: a running event is never stopped by its courses or arena", onlyFarm, table.concat(failed, " "))
    local all = EqHostManager.failedChecks(short, false)
    check("host month: the opening check counts the feed", all[#all] == "feed")

    -- The dressage test at A says whether it counts for a horse entered in your event.
    do
        local hadVenue = EqHostVenue
        EqHostVenue = EqHostVenue or {}
        local hadManager = EqCompetitionManager
        EqCompetitionManager = EqCompetitionManager or {}
        local savedConfig, savedLive, savedArenas, savedEvents = EqHostVenue.config, EqHostManager.liveEventFor,
            EqHosting.arenasFromMarkers, EqCompetitionManager.events
        local event = { id = 35, discipline = "dressage", hosted = { rating = "intermediate" } }
        local arenaLength = 40
        EqHostVenue.config = host
        EqCompetitionManager.events = { event }
        EqHostManager.liveEventFor = function(id) return id == "mine" and event or nil end
        EqHosting.arenasFromMarkers = function() return { { length = arenaLength } } end
        local test = EqHostManager.dressageTestFor("mine", {})
        check("hosted test: counts in a big enough arena", test.counts and test.status == "counts" and test.event == event)
        arenaLength = 30
        test = EqHostManager.dressageTestFor("mine", {})
        check("hosted test: too small an arena is practice", not test.counts and test.status == "small")
        arenaLength = 40
        event.hosted.ridden = { mine = { dressage = {} } }
        test = EqHostManager.dressageTestFor("mine", {})
        check("hosted test: ridden already is practice", not test.counts and test.status == "ridden")
        test = EqHostManager.dressageTestFor("other", {})
        check("hosted test: a horse not entered is told it's practice", test ~= nil and not test.counts and test.status == "notEntered" and test.event == event)
        EqHostVenue.config, EqHostManager.liveEventFor, EqHosting.arenasFromMarkers, EqCompetitionManager.events =
            savedConfig, savedLive, savedArenas, savedEvents
        EqHostVenue, EqCompetitionManager = hadVenue, hadManager
    end

    -- Courses and tests are set before the event month (James, 2026-11-01): during it one big
    -- enough can't be deleted, and a test of your own made too short is practice only.
    do
        local hadVenue, hadManager, hadMission = EqHostVenue, EqCompetitionManager, g_currentMission
        EqHostVenue = EqHostVenue or {}
        EqCompetitionManager = EqCompetitionManager or {}
        local savedConfig, savedEvents, savedBookings = EqHostVenue.config, EqCompetitionManager.events, EqHostManager.bookings
        local savedTitle = EqCompetitionManager.eventTitle
        EqHostVenue.config = host
        g_currentMission = { getFarmId = function() return 1 end }
        EqCompetitionManager.eventTitle = function() return "Novice 3 Day Event" end
        local event = { id = 40, discipline = "eventing", hosted = { farmId = 1, rating = "novice" }, entries = {} }
        EqCompetitionManager.events = { [40] = event }
        EqHostManager.bookings = {}
        local sjCourse = { kind = "showJumping", jumps = { 1, 2, 3, 4, 5, 6 }, length = 400 }
        local smallSj = { kind = "showJumping", jumps = { 1, 2, 3, 4, 5 }, length = 300 }
        local xcCourse = { kind = "crossCountry", jumps = {}, length = 1200 }
        for i = 1, 20 do xcCourse.jumps[i] = i end
        check("lock: a course big enough for the running event can't be deleted", EqHostManager.courseLocked(sjCourse) == event
            and EqHostManager.courseLocked(xcCourse) == event and EqHostManager.courseLocked(smallSj) == nil)
        local need = EqHosting.testSteps(host.ratingByName.novice)
        local frame = { halfL = 15, halfW = 7.5 }
        local longPlan, shortPlan = { steps = {} }, { steps = {} }
        for i = 1, need do longPlan.steps[i] = {} end
        for i = 1, need - 1 do shortPlan.steps[i] = {} end
        check("lock: a long enough test can't be deleted, a short one can", need == 8 and EqHostManager.testLocked(frame, longPlan) == event
            and EqHostManager.testLocked(frame, shortPlan) == nil and EqHostManager.testLocked({ halfL = 10 }, longPlan) == nil)
        local title, needed = EqHostManager.testTooShort(need - 1)
        check("lock: saving a short test warns, a long one doesn't", title == "Novice 3 Day Event" and needed == need
            and EqHostManager.testTooShort(need) == nil)
        EqCompetitionManager.events = {}
        check("lock: nothing is locked without a running event", EqHostManager.courseLocked(sjCourse) == nil
            and EqHostManager.testLocked(frame, longPlan) == nil and EqHostManager.testTooShort(1) == nil)
        EqHostManager.bookings = { [1] = { type = "dressage", rating = "intermediate", month = 20 } }
        local bookedTitle, bookedNeed = EqHostManager.testTooShort(need)
        check("lock: a booked event warns about a short test too", bookedTitle ~= nil and bookedNeed == 10)
        EqHostVenue.config, EqCompetitionManager.events, EqHostManager.bookings = savedConfig, savedEvents, savedBookings
        EqCompetitionManager.eventTitle = savedTitle
        EqHostVenue, EqCompetitionManager, g_currentMission = hadVenue, hadManager, hadMission
    end

    -- Ridden rounds in your own event.
    local novice = host.ratingByName.novice
    check("ridden: a course with enough jumps qualifies", EqHosting.courseQualifies(novice, "showJumping", { kind = "showJumping", jumps = 6 })
        and not EqHosting.courseQualifies(novice, "showJumping", { kind = "showJumping", jumps = 5 })
        and not EqHosting.courseQualifies(novice, "showJumping", { kind = "crossCountry", jumps = 30, length = 4000 }))
    check("ridden: cross country needs length and jumps", EqHosting.courseQualifies(novice, "crossCountry", { kind = "crossCountry", jumps = 20, length = 1000 })
        and not EqHosting.courseQualifies(novice, "crossCountry", { kind = "crossCountry", jumps = 25, length = 900 }))
    local sheet = EqHosting.roundSheet({ faults = 8, timeFaults = 2, total = 10 }, 1)
    check("ridden: show jumping sheet splits rails and refusals", sheet.penalties == 10 and sheet.down == 1 and sheet.refusals == 1 and sheet.time == 2)
    sheet = EqHosting.roundSheet({ faults = 20, timeFaults = 1.2, total = 21.2, xc = true }, 1)
    check("ridden: cross country sheet", sheet.penalties == 21.2 and sheet.down == 0 and sheet.refusals == 1)
    check("ridden: eliminated round", EqHosting.roundSheet({ eliminated = "refusals" }, 2).eliminated == true)
    check("ridden: dressage penalties on the simulated scale", EqHosting.testSheet(75, false).penalties == 22
        and EqHosting.testSheet(70, false).penalties == 26 and EqHosting.testSheet(60, false).penalties == 34
        and EqHosting.testSheet(80, false).penalties == 18 and EqHosting.testSheet(100, false).penalties == 2
        and EqHosting.testSheet(60, true).eliminated and EqHosting.testSheet(nil, false).eliminated)
    local rode = { h = { dressage = { penalties = 22 }, showJumping = { penalties = 0 } } }
    check("ridden: some phases leave it to the simulation", EqHosting.riddenFate(rode, "h", "eventing") == nil
        and EqHosting.riddenFate(rode, "h", "showJumping") == "finished" and EqHosting.riddenFate(rode, "x", "dressage") == nil)
    rode.h.crossCountry = { eliminated = true, penalties = 0 }
    check("ridden: an eliminated phase is out", EqHosting.riddenFate(rode, "h", "eventing") == "eliminated")

    -- A weak horse ridden clear beats every rival with penalties.
    local better, worse, mineSj = 0, 0, nil
    for i = 1, 50 do
        local hostedEvent = { discipline = "showJumping", tier = "novice", prize = 1000,
            hosted = { ridden = { me = { showJumping = { penalties = 0, down = 0, refusals = 0, time = 0 } } } } }
        local field = EqCompetition.run(hostedEvent, config, { { key = "me", rating = 15, condition = 1, stats = stats } }, EqRandom.new("ridden " .. i), 8)
        for _, r in ipairs(field) do
            if r.key == "me" then mineSj = r end
        end
        for _, r in ipairs(field) do
            if r.key ~= "me" and r.run.penalties > 0 then
                if r.place > mineSj.place then better = better + 1 else worse = worse + 1 end
            end
        end
    end
    check("ridden: clear round placed by its real penalties", better > 0 and worse == 0 and mineSj.run.phases[1].sheet.ridden
        and mineSj.phasePlaces ~= nil, string.format("%d ahead, %d behind", better, worse))

    -- Rivals answer your round by how much better their horses are (James, 2026-12-23): a Shire
    -- ridden clear at a championship is beaten by the better horses; a top horse ridden clear wins.
    local function championshipPlace(rating)
        local sum, wins = 0, 0
        for i = 1, 200 do
            local ev = { discipline = "showJumping", tier = "championship", prize = 1000,
                hosted = { ridden = { me = { showJumping = { penalties = 0, down = 0, refusals = 0, time = 0 } } } } }
            for _, r in ipairs(EqCompetition.run(ev, config, { { key = "me", rating = rating, condition = 1, stats = stats } }, EqRandom.new("answer " .. i), 12)) do
                if r.key == "me" then
                    sum = sum + r.place
                    if r.place == 1 then wins = wins + 1 end
                end
            end
        end
        return sum / 200, wins
    end
    local shirePlace, shireWins = championshipPlace(62)
    local starPlace, starWins = championshipPlace(97)
    check("ridden: a clear Shire at a championship places low and never wins", shirePlace > 8 and shireWins == 0,
        string.format("average place %.1f, %d wins", shirePlace, shireWins))
    check("ridden: a clear top horse at a championship mostly wins", starWins > 100 and starPlace < 2.5,
        string.format("average place %.1f, %d wins", starPlace, starWins))
    local cut = EqHosting.answerSheet("showJumping", { penalties = 13, down = 2, refusals = 0, time = 5 }, 6)
    check("ridden: an answering rival keeps a rail and is a little slow", cut.penalties == 6 and cut.down == 1 and cut.time == 2, string.format("%d down, %.1f time", cut.down, cut.time))
    cut = EqHosting.answerSheet("showJumping", { penalties = 8, down = 1, refusals = 1, time = 0 }, 0)
    check("ridden: an answering rival can go clear", cut.penalties == 0 and cut.down == 0 and cut.refusals == 0 and cut.time == 0)
    check("ridden: an answering dressage rival is only marks", EqHosting.answerSheet("dressage", { penalties = 30 }, 18).penalties == 18)

    -- A three-day event: every ridden phase is on the scoresheet with the penalties the rider
    -- was told (James, 2026-11-01: a clear round showed 4 faults at the results).
    local function threeDay(ridden, label)
        local sum, mine = 0, nil
        for i = 1, 200 do
            local ev = { discipline = "eventing", tier = "novice", prize = 1000, hosted = { ridden = { me = ridden } } }
            for _, r in ipairs(EqCompetition.run(ev, config, { { key = "me", rating = 45, condition = 1, stats = stats } }, EqRandom.new(label .. i), 8)) do
                if r.key == "me" then mine, sum = r, sum + r.place end
            end
        end
        return mine, sum / 200
    end
    local clearSj = EqHosting.roundSheet({ seconds = 40, faults = 0, timeFaults = 0, total = 0 }, 0)
    local xcRound = EqHosting.roundSheet({ xc = true, seconds = 130, faults = 20, timeFaults = 4, total = 24 }, 1)
    local all3 = { dressage = EqHosting.testSheet(70, false), showJumping = clearSj, crossCountry = xcRound }
    local three = threeDay(all3, "3de all ")
    local byName = {}
    for _, phase in ipairs(three.run.phases) do byName[phase.name] = phase.sheet end
    check("3 day event: each ridden phase keeps the rider's penalties", byName.dressage.penalties == 26 and byName.dressage.ridden
        and byName.showJumping.penalties == 0 and byName.showJumping.ridden and byName.crossCountry.penalties == 24
        and byName.crossCountry.refusals == 1 and three.run.penalties == 50, string.format("%.1f total", three.run.penalties))
    -- The report of your own 3 Day Event: overall and each phase's top three, your horse's
    -- place in each phase (James, 2026-11-01).
    do
        local ev = { discipline = "eventing", tier = "novice", prize = 1000, hosted = { ridden = { me = all3 } } }
        local field = EqCompetition.run(ev, config, { { key = "me", rating = 45, condition = 1, stats = stats } }, EqRandom.new("3de report"), 8)
        local hadManager, hadView = EqCompetitionManager, EqHostView
        dofile("scripts/competition/EqCompetitionManager.lua")
        dofile("scripts/gui/EqHostView.lua")
        EqCompetitionManager.config, EqCompetitionManager.rivalSeed = config, 1234
        local byKey = { me = { entry = { name = "Massive Tango" } } }
        local rng = EqRandom.new("podium")
        local podium = EqCompetitionManager.podiumNames(field, byKey, "eventing", rng)
        local phased = EqCompetitionManager.phaseReport(field, byKey, "eventing", podium, rng)
        local okPhases, seenMine, distinct = #phased.phases == 3 and #phased.totals == 3, false, true
        for _, phase in ipairs(phased.phases) do
            okPhases = okPhases and #phase.top == 3 and phase.top[1].penalties <= phase.top[2].penalties
            local names = {}
            for _, entry in ipairs(phase.top) do
                if entry.name == "Massive Tango" then seenMine = true end
                distinct = distinct and not names[entry.name]
                names[entry.name] = true
            end
        end
        check("3 day report: top three in each phase, named, best first", okPhases and distinct and phased.totals[1] <= phased.totals[3]
            and (seenMine or field[1].key ~= "me"))
        local report = { day = 3, field = 8, podium = podium, totals = phased.totals, phases = phased.phases,
            mine = { { name = "Massive Tango", place = 5, penalties = 50, phases = { { name = "dressage", place = 5, penalties = 26 } } } } }
        local store = memoryXML()
        EqHostManager.saveReport(store, "r", report)
        local back = EqHostManager.loadReport(store, "r")
        check("3 day report: survives a save", #back.phases == 3 and back.phases[2].top[1].name == phased.phases[2].top[1].name
            and back.totals[1] == phased.totals[1] and back.mine[1].penalties == 50 and back.mine[1].phases[1].place == 5)
        local lines = EqHostView.phaseLines(back)
        check("3 day report: an overall line and one per phase", lines ~= nil and #lines == 4)
        check("3 day report: older reports without phases keep the podium line", EqHostView.phaseLines({ podium = podium }) == nil)
        EqCompetitionManager, EqHostView = hadManager, hadView
    end
    local _, simulated = threeDay({}, "3de none ")
    local _, good = threeDay({ dressage = EqHosting.testSheet(70, false) }, "3de d70 ")
    local _, poor = threeDay({ dressage = EqHosting.testSheet(55, false) }, "3de d55 ")
    check("3 day event: a 70% test keeps a good horse near the front", good < simulated + 0.6 and good < poor,
        string.format("%.2f ridden vs %.2f simulated, %.2f at 55%%", good, simulated, poor))

    -- Sponsor boards: the farm's own brands first, most owned first, then the rest in a fixed order.
    local names = { "ALPHA", "BRAVO", "CHARLIE", "DELTA", "NONE", "ECHO" }
    local order = EqSponsors.order({ CHARLIE = 3, ECHO = 5, BRAVO = 3 }, names, 1)
    check("sponsors: owned brands first", order[1] == "ECHO" and order[2] == "BRAVO" and order[3] == "CHARLIE" and #order == 5)
    local again = EqSponsors.order({ CHARLIE = 3, ECHO = 5, BRAVO = 3 }, names, 1)
    check("sponsors: the same order for the same farm", table.concat(order, " ") == table.concat(again, " "))
    for _, name in ipairs(order) do check("sponsors: the placeholder brand is never shown", name ~= "NONE") end
    check("sponsors: our bleachers are known", EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\bleachers\\bleachers5x10.xml")
        and EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcTable.xml")
        and not EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcBigLog.xml")
        and not EqSponsors.isBleacherXml("data/placeables/fences/fence01.xml"))
    check("sponsors: the plank corner, big drop wall and show jumps carry boards",
        EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcCornerPlank.xml")
        and EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcDropWall16.xml")
        and not EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcDropWall12.xml")
        and EqSponsors.isBleacherXml("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\showJumps\\showJumpOxer.xml"))
    check("sponsor boards: a board's back and pieces are the same board", string.match("eqSponsor_2b", EqSponsors.NODE) == "2"
        and string.match("eqSponsor_12", EqSponsors.NODE) == "12" and string.match("eqSponsor_2c", EqSponsors.NODE) == nil
        and string.match("eqSponsor_1f3", EqSponsors.NODE) == "1" and string.match("eqSponsor_2f12", EqSponsors.NODE) == "2")
    -- The wall (James, 2026-10-31): two boards (front, back) cut along its five falling blocks.
    do
        local text = io.open("placeables/showJumps/showJumpWall.i3d"):read("*a")
        local numbers, pieces = {}, 0
        for n in text:gmatch('name="eqSponsor_(%d+)f?%d*"') do numbers[n] = true; pieces = pieces + 1 end
        local blocks = 0
        for _ in text:gmatch('name="eqBlock"') do blocks = blocks + 1 end
        check("sponsor wall: two boards in pieces, five blocks", numbers["1"] and numbers["2"] and pieces == 12 and blocks == 5,
            pieces .. " pieces " .. blocks .. " blocks")
        check("sponsor wall: always has its boards", EqSponsorBoards.isOn({ configFileName = "x/placeables/showJumps/showJumpWall.xml" }))
        check("sponsor gates: always have their boards, in the shop, no flags (not fences)",
            EqSponsorBoards.isOn({ configFileName = "x/placeables/xcJumps/xcGateArch.xml" })
            and EqSponsorBoards.isOn({ configFileName = "x/placeables/xcJumps/xcGateSimple.xml" })
            and io.open("modDesc.xml"):read("*a"):find("placeables/xcJumps/xcGateSimple.xml", 1, true) ~= nil
            and io.open("placeables/xcJumps/xcGateArch.i3d"):read("*a"):find("eqFlags", 1, true) == nil
            and EqSponsors.isBleacherXml("C:/m/FS25_RealisticEquestrian/placeables/xcJumps/xcGateArch.xml"))
        local modDesc = io.open("modDesc.xml"):read("*a")
        check("sponsor wall: in the shop", modDesc:find("placeables/showJumps/showJumpWall.xml", 1, true) ~= nil)
        local fall = { a = { 0.35, 1.0, 0 }, b = { -0.35, 1.0, 0 }, restA = 0.2, restB = 0.2, push = 1, block = true }
        local p0 = EqPoles.blockPose(fall, 0.1)
        check("a knocked block slides off the wall before it drops", p0.y == 1.0 and p0.z > 0 and p0.rx > 0)
        local p1 = EqPoles.fallPose(fall, 5)
        check("and lies a quarter turn over on the ground", p1.still and math.abs(p1.y - 0.2) < 1e-9
            and math.abs(p1.rx - math.pi / 2) < 1e-9 and p1.z > 0.6)
        local back = EqPoles.blockPose({ a = fall.a, b = fall.b, restA = 0.2, restB = 0.2, push = -1, block = true }, 5)
        check("pushed from behind it goes the other way", back.z < -0.6 and back.rx < 0)
        local slow = { a = fall.a, b = fall.b, restA = 0.2, restB = 0.2, push = 1, block = true,
            speedScale = 0.7, tipScale = 1.3, delay = 0.15, turn = 0.3 }
        local early, late = EqPoles.blockPose(slow, 0.1), EqPoles.blockPose(slow, 5)
        check("blocks vary: one starts late, slides slower and lands turned and nearer", early.z == 0 and late.still
            and late.z < p1.z and math.abs(late.ry - p1.ry - 0.3) < 1e-9 and not EqPoles.blockPose(slow, 0.6).still)
        local row = { { state = EqPoles.UP, home = { -1.4, 1.0, 0 } }, { state = EqPoles.UP, home = { 0, 1.0, 0 } }, { state = EqPoles.UP, home = { 1.4, 1.0, 0 } } }
        check("running into the wall knocks the block in the horse's way", EqPoles.crashPole(row, 0.3, 1.2) == row[3]
            and EqPoles.crashPole(row, 0.3, -0.1) == row[2])
        check("a leg under a block's top knocks it, over it doesn't",
            EqPoles.legThrough({ 0.35, 1.0, 0 }, { -0.35, 1.0, 0 }, { 0, 0.1 }, { 0, -0.1 }, 1.15, nil, 0.2, 0.2)
            and not EqPoles.legThrough({ 0.35, 1.0, 0 }, { -0.35, 1.0, 0 }, { 0, 0.1 }, { 0, -0.1 }, 1.25, nil, 0.2, 0.2))
    end

    -- Every board-carrying piece's i3d has the boards the shop line counts (front faces by number).
    local function boardNumbers(path)
        local f = io.open(path)
        if f == nil then return -1 end
        local text = f:read("*a")
        f:close()
        local numbers, count = {}, 0
        for n in text:gmatch('name="eqSponsor_(%d+)b?"') do
            if not numbers[n] then numbers[n], count = true, count + 1 end
        end
        return count, text
    end
    for suffix, boards in pairs(EqSponsors.SHOP_BOARDS) do
        local files = { ["placeables/xcjumps/xctable.xml"] = "placeables/xcJumps/xcTable.i3d",
            ["placeables/xcjumps/xccornerplank.xml"] = "placeables/xcJumps/xcCornerPlank.i3d",
            ["placeables/xcjumps/xcdropwall16.xml"] = "placeables/xcJumps/xcDropWall16.i3d",
            ["placeables/xcjumps/xcgatearch.xml"] = "placeables/xcJumps/xcGateArch.i3d",
            ["placeables/xcjumps/xcgatesimple.xml"] = "placeables/xcJumps/xcGateSimple.i3d" }
        local file = files[suffix] or ""
        if file:find("xcJumps") then
            local count = boardNumbers(file)
            check("sponsor boards: " .. file .. " has " .. boards, count == boards, tostring(count))
        end
    end
    for suffix, boards in pairs(EqSponsors.SHOP_OPTION_BOARDS) do
        local name = suffix:match("showjumps/(%w+)%.xml$")
        local real
        for _, n in ipairs({ "showJumpUpright", "showJumpOxer", "showJumpTripleBar", "showJumpHogsback", "showJumpFan3", "showJumpLiverpool" }) do
            if n:lower() == name then real = n end
        end
        local count, text = boardNumbers("placeables/showJumps/" .. tostring(real) .. ".i3d")
        check("sponsor boards: " .. tostring(real) .. " has " .. boards .. " boards, hidden until bought",
            count == boards and text:find('name="eqSponsorOn" visibility="false"', 1, true) ~= nil, tostring(count))
        local xml = io.open("placeables/showJumps/" .. tostring(real) .. ".xml"):read("*a")
        check("sponsor boards: " .. tostring(real) .. " offers the choice", xml:find("<eqSponsorBoardsConfiguration", 1, true) ~= nil)
        check("sponsor boards: " .. tostring(real) .. " is a jump with the choice",
            EqSponsorBoards.isJump("C:\\Mods\\FS25_RealisticEquestrian\\placeables\\showJumps\\" .. real .. ".xml"))
    end
    for _, n in ipairs({ "showJumpCrossrail", "showJumpCavaletti", "showJumpAscendingOxer", "showJumpFan2" }) do
        local xml = io.open("placeables/showJumps/" .. n .. ".xml"):read("*a")
        check("sponsor boards: " .. n .. " stays plain", xml:find("eqSponsorBoards", 1, true) == nil
            and not EqSponsorBoards.isJump("placeables/showJumps/" .. n .. ".xml"))
    end
    check("sponsor boards: bought only with Yes", EqSponsorBoards.isOn({ configurations = { eqSponsorBoards = 2 } })
        and not EqSponsorBoards.isOn({ configurations = { eqSponsorBoards = 1 } }) and not EqSponsorBoards.isOn({}) and not EqSponsorBoards.isOn(nil))

    -- Rope marker: signs are a tiny bit of branding, capped (James, 2026-10-31).
    check("rope marker: known, its signs count a tenth each", EqSponsors.isRope("C:\\m\\FS25_RealisticEquestrian\\placeables\\xcJumps\\xcRope.xml")
        and EqSponsors.isBleacherXml("x/placeables/xcJumps/xcRope.xml") and not EqSponsors.isRope("x/placeables/xcJumps/xcTable.xml")
        and math.abs(EqSponsors.total(2, 3) - 2.3) < 1e-9)
    check("rope marker: all ropes together give one board at most", EqSponsors.total(0, 40) == 1 and EqSponsors.total(3, 11) == 4)
    do
        local rope = io.open("placeables/xcJumps/xcRope.xml"):read("*a")
        local i3d = io.open("placeables/xcJumps/xcRope.i3d"):read("*a")
        check("rope marker: a fence with plain and signed rope, in the shop", rope:find('type="newFence"', 1, true) ~= nil
            and rope:find('id="ROPE_SIGN"', 1, true) ~= nil and i3d:find('name="eqSponsor_1"', 1, true) ~= nil
            and i3d:find('name="eqSponsor_1b"', 1, true) ~= nil
            and io.open("modDesc.xml"):read("*a"):find("placeables/xcJumps/xcRope.xml", 1, true) ~= nil)
    end

    -- Sponsor plinths: the sponsor's machines parked on a deck count (James, 2026-10-31).
    do
        local drive = EqPlinths.areasFor("C:\\m\\FS25_RealisticEquestrian\\placeables\\sponsorPlinths\\plinthDrive.xml")
        check("plinths: known by their xml, drop walls too, other pieces not", drive ~= nil
            and EqPlinths.areasFor("x/placeables/xcJumps/xcDropWall08.xml") ~= nil
            and EqPlinths.areasFor("x/placeables/xcJumps/xcTable.xml") == nil and EqPlinths.areasFor(nil) == nil)
        local deck = drive[1]
        check("plinths: a machine on the deck counts", EqPlinths.inArea(deck, 0.3, 0.8, -2.5))
        check("plinths: not one on the ground beside it, nor off its end", not EqPlinths.inArea(deck, 0.3, 0.0, -2.5)
            and not EqPlinths.inArea(deck, 2.5, 0.8, 0) and not EqPlinths.inArea(deck, 0, 0.8, 3.6))
        local ramp = EqPlinths.areasFor("x/placeables/sponsorPlinths/plinthRamp.xml")[1]
        check("plinths: on a display ramp the surface rises to the front", EqPlinths.inArea(ramp, 0, 1.0, -1.6)
            and EqPlinths.inArea(ramp, 0, 0.25, 1.6) and not EqPlinths.inArea(ramp, 0, -0.3, -1.6))
        local bank = EqPlinths.areasFor("x/placeables/sponsorPlinths/plinthProductRamp.xml")
        check("plinths: a product ramp is one bank, 2 m up at its short top, down its ramp", #bank == 1
            and EqPlinths.inArea(bank[1], 0, 2.0, 1.5) and EqPlinths.inArea(bank[1], 1.5, 0.3, 8.5)
            and not EqPlinths.inArea(bank[1], 0, 0.0, 1.5) and not EqPlinths.inArea(bank[1], 0, 2.0, -1))
        check("plinths: a machine on the ground between two facing product ramps stands in the gap",
            EqPlinths.between({ 0.5, 0.1, -2.4 }, { -0.5, 0.1, -2.4 })
            and EqPlinths.between({ 1.8, 0.0, -1.5 }, { -1.8, 0.0, -1.5 }))
        check("plinths: not beside the gap, up on a bank, nor between ramps too far apart or back to back",
            not EqPlinths.between({ 3.0, 0.1, -2.4 }, { -3.0, 0.1, -2.4 })
            and not EqPlinths.between({ 0, 0.1, 2.0 }, { 0, 0.1, -9.0 })
            and not EqPlinths.between({ 0, 0.1, -6.0 }, { 0, 0.1, -6.0 })
            and not EqPlinths.between({ 0, 0.1, -0.5 }, { 0, 0.1, -0.5 })
            and not EqPlinths.between({ 0, 2.0, -2.4 }, { 0, 2.0, -2.4 }))
        local a, b, c = { k = 1 }, { k = 2 }, { k = 3 }
        local on = function(place, machine) return place[machine] == true end
        local paired = EqPlinths.match({ { [a] = true, [b] = true }, { [a] = true }, { [c] = true } }, { a, b, c }, on)
        check("plinths: each machine counts once, each place once", #paired == 2 and paired[1].machine == a
            and paired[2].machine == c)
        check("plinths: other brands on show cost a tenth of the fee each, at most half", EqPlinths.penalty(0) == 0
            and math.abs(EqPlinths.penalty(2) - 0.2) < 1e-9 and EqPlinths.penalty(9) == 0.5 and EqPlinths.penalty(nil) == 0)
        check("sponsor pieces: a parked sponsor's machine picks the brand, else a piece keeps its own, else in turn",
            EqSponsors.pickBrand({ "CANCELA", "MCCORMICK" }, 0, "MCCORMICK", "CANCELA") == "MCCORMICK"
            and EqSponsors.pickBrand({ "CANCELA", "MCCORMICK" }, 0, "FENDT", "MCCORMICK") == "MCCORMICK"
            and EqSponsors.pickBrand({ "CANCELA", "MCCORMICK" }, 1, nil, "CLAAS") == "MCCORMICK"
            and EqSponsors.pickBrand({}, 0, "FENDT", "FENDT") == nil)
        check("plinths: no sponsor, nothing counted", EqPlinths.count(1, {}) == 0 and EqPlinths.count(1, nil) == 0)
        do
            local savedMission, savedTranslation, savedTime = g_currentMission, getWorldTranslation, g_time
            local woken = {}
            local near, far = { rootNode = 11, components = { { node = 11 } } }, { rootNode = 12, components = { { node = 12 } } }
            near.raiseActive = function(v) woken[v] = (woken[v] or 0) + 1 end
            far.raiseActive = near.raiseActive
            g_currentMission = { vehicleSystem = { vehicles = { near, far } } }
            local spots = { [10] = { 0, 0, 0 }, [11] = { 3, 1, 4 }, [12] = { 40, 0, 0 } }
            getWorldTranslation = function(node) return unpack(spots[node]) end
            g_time = 1000
            EqPlinths.waking = {}
            EqPlinths.wakeNear({ rootNode = 10 })
            EqPlinths.wakeUpdate()
            g_time = 1000 + EqPlinths.WAKE_MS + 1
            EqPlinths.wakeUpdate()
            g_currentMission, getWorldTranslation, g_time = savedMission, savedTranslation, savedTime
            check("plinths: a plinth going wakes the machines near it for a while, not far ones", woken[near] == 1
                and woken[far] == nil and next(EqPlinths.waking) == nil)
        end
        check("plinths: a parked sponsor machine is worth two boards", EqPlinths.MACHINE == 2)
        do
            local saved = EqSponsorManager
            EqSponsorManager = { contracts = { [1] = { brand = "FENDT" }, [2] = { { brand = "CLAAS" }, { brand = "KUHN" } } } }
            local one, many, none = EqSponsors.signedBrands(1), EqSponsors.signedBrands(2), EqSponsors.signedBrands(3)
            EqSponsorManager = saved
            check("plinths: one sponsor or several (PR #137), every sponsor's machines count", one[1] == "FENDT" and #one == 1
                and many[1] == "CLAAS" and many[2] == "KUHN" and #none == 0)
        end
        local modDesc = io.open("modDesc.xml"):read("*a")
        for _, n in ipairs({ "plinthDrive", "plinthRamp", "plinthRampLarge", "plinthProductRamp", "plinthTurntable" }) do
            local path = "placeables/sponsorPlinths/" .. n
            local i3d = io.open(path .. ".i3d"):read("*a")
            local numbers, count = {}, 0
            for k in i3d:gmatch('name="eqSponsor_(%d+)b?"') do
                if not numbers[k] then numbers[k], count = true, count + 1 end
            end
            check("plinths: " .. n .. " in the shop, boards as counted, sponsor colours",
                modDesc:find(path .. ".xml", 1, true) ~= nil and count == EqSponsors.shopBoards(path .. ".xml")
                and EqSponsorBoards.isOn({ configFileName = path .. ".xml" }) and EqSponsors.isBleacherXml(path .. ".xml")
                and EqPlinths.areasFor(path .. ".xml") ~= nil, tostring(count))
        end
        local disc = EqPlinths.areasFor("x/placeables/sponsorPlinths/plinthTurntable.xml")[1]
        check("turntable: a round deck, a machine there worth three boards", EqPlinths.inArea(disc, 2.0, 0.75, -2.0)
            and not EqPlinths.inArea(disc, 2.5, 0.75, -2.5) and not EqPlinths.inArea(disc, 0, 0.0, 0)
            and EqPlinths.inArea(disc, 0, 0.75, 3.3) and EqPlinths.value({ area = disc }) == 3
            and EqPlinths.value({ a = 1, b = 2 }) == EqPlinths.MACHINE)
        do
            local saved = AttacherJoints
            AttacherJoints = { jointTypeNameToInt = { implement = 1, trailer = 2, trailerLow = 3, semitrailer = 4, wheelLoader = 5 } }
            check("turntable: trailer hitches are told from a loader's bucket or a tool", EqTurntable.isTrailerJoint(4)
                and EqTurntable.isTrailerJoint(3) and EqTurntable.isTrailerJoint(2) and not EqTurntable.isTrailerJoint(5)
                and not EqTurntable.isTrailerJoint(1) and not EqTurntable.isTrailerJoint(nil))
            AttacherJoints = saved
        end
        check("turntable: known by its xml", EqTurntable.isTurntable("C:\\m\\FS25_RealisticEquestrian\\placeables\\sponsorPlinths\\plinthTurntable.xml")
            and not EqTurntable.isTurntable("x/placeables/sponsorPlinths/plinthDrive.xml"))
        local quarter = EqTurntable.advance(0, EqTurntable.TURN_MS / 4)
        check("turntable: one slow turn every two minutes", math.abs(quarter - math.pi / 2) < 1e-9
            and math.abs(EqTurntable.advance(6.2, EqTurntable.TURN_MS / 4) - (6.2 + math.pi / 2 - 2 * math.pi)) < 1e-9
            and EqTurntable.TURN_MS >= 60000)
        check("turntable: its disc is a node of its own", io.open("placeables/sponsorPlinths/plinthTurntable.i3d"):read("*a")
            :find('<TransformGroup name="' .. EqTurntable.DISC .. '"', 1, true) ~= nil)
        check("plinths: the product ramp has no flags of its own (players set them) and its board is on its face",
            io.open("placeables/sponsorPlinths/plinthProductRamp.i3d"):read("*a"):find('eqFlags', 1, true) == nil
            and io.open("modDesc.xml"):read("*a"):find("plinthProductJump", 1, true) == nil)

        -- Lizard's free one-off sponsorship (James, 2026-11-01): 25%, a constructible plinth, no penalty.
        local lz = EqLizard.read(TestXML.load("data/sponsors.xml"))
        check("lizard: a 25% chance, three bulk materials, wood and planks for every plinth", lz.chance == 0.25
            and #lz.materials == 3 and #lz.parts == 2 and EqLizard.material(lz, "STRAW").amount == 10000
            and EqLizard.material(lz, "STONE").amount == 1200 and EqLizard.material(lz, "WOODCHIPS").amount == 1000)
        check("lizard: the offer lists all three bulk materials to choose from", (function()
            local saved = g_i18n
            local texts = { eq_lizard_or = "%s or %s", eq_lizard_and = "%s and %s", eq_lizard_needs = "%s (your choice), plus %s" }
            g_i18n = { getText = function(_, key) return texts[key] or key end,
                formatVolume = function(_, amount) return string.format("%d l", amount) end }
            local needs = EqLizard.needsText(lz)
            local choices = EqLizard.choicesText(lz, false)
            g_i18n = saved
            return needs == "1200 l STONE, 1000 l WOODCHIPS or 10000 l STRAW (your choice), plus 10000 l WOOD and 1000 l BOARDS"
                and choices == "STONE, WOODCHIPS or STRAW", needs
        end)())
        check("lizard: an offer below the chance, none at or above it", EqLizard.roll(lz, 0.2) == true
            and EqLizard.roll(lz, 0.25) == false and EqLizard.roll(lz, 0.9) == false and EqLizard.roll(nil, 0) == false)
        local fee = lz.ratings.intermediate.fee
        check("lizard: pays when the plinth is built and the branding is there, else nothing (no penalty)",
            EqLizard.payFor(lz, "intermediate", true, 2) == fee and EqLizard.payFor(lz, "intermediate", true, 3) == fee
            and select(2, EqLizard.payFor(lz, "intermediate", false, 3)) == "plinth"
            and select(2, EqLizard.payFor(lz, "intermediate", true, 1)) == "branding"
            and EqLizard.payFor(lz, "intermediate", true, 1) == 0 and EqLizard.payFor(lz, "nope", true, 3) == 0)
        check("lizard: 6,000 / 18,000 / 45,000, and 1.5 times for a 3 Day Event (James)",
            EqLizard.feeFor(lz, "novice") == 6000 and EqLizard.feeFor(lz, "intermediate", "dressage") == 18000
            and EqLizard.feeFor(lz, "championship") == 45000 and EqLizard.feeFor(lz, "novice", "eventing") == 9000
            and EqLizard.payFor(lz, "championship", true, 3, "eventing") == 67500)
        check("lizard: smaller fees than the yearly sponsors, more branding at higher ratings",
            lz.ratings.novice.fee < lz.ratings.intermediate.fee and lz.ratings.intermediate.fee < lz.ratings.championship.fee
            and lz.ratings.championship.fee < 120000 and lz.ratings.novice.branding == 1 and lz.ratings.championship.branding == 3)
        for _, material in ipairs(lz.materials) do
            local path = material.xml
            local xml = io.open(path):read("*a")
            local i3d = io.open((path:gsub("%.xml$", ".i3d"))):read("*a")
            local function amount(fillType)
                return tonumber(xml:match('<input fillType="' .. fillType .. '" amount="(%d+)"'))
            end
            check("lizard: " .. path .. " in the shop (hidden until a deal), a constructible with the deal's amounts",
                modDesc:find(path, 1, true) ~= nil and xml:find('type="constructible"', 1, true) ~= nil
                and xml:find("<showInStore>false</showInStore>", 1, true) ~= nil
                and amount(material.fillType) == material.amount and amount("WOOD") == lz.parts[1].amount
                and amount("BOARDS") == lz.parts[2].amount)
            check("lizard: " .. path .. " is a plinth with one Lizard board and a log deck", EqLizard.isPlinthXml(path)
                and EqSponsors.isBleacherXml(path) and EqSponsors.shopBoards(path) == 1 and EqPlinths.areasFor(path) ~= nil
                and select(2, i3d:gsub('name="eqSponsor_%d+"', "")) == 1)
            local ids, unique = {}, true
            for id in xml:gmatch('<i3dMapping id="([^"]+)"') do
                if ids[id] then unique = false end
                ids[id] = true
            end
            local named = true
            for node in xml:gmatch('node="([%a][%w]*)"') do
                if not ids[node] then named = false end
            end
            check("lizard: " .. path .. " names every node it uses, once", unique and named and ids.lizard and ids.sellingStation)
        end
        local deck = EqPlinths.areasFor("x/placeables/sponsorPlinths/lizardPlinthStraw.xml")[1]
        check("lizard: a machine on the log deck counts, not one on the ground", EqPlinths.inArea(deck, 1.0, 1.15, 0.5)
            and not EqPlinths.inArea(deck, 1.0, 0.0, 0.5) and not EqPlinths.inArea(deck, 3.5, 0.6, 0))
        check("lizard: no deal, no Lizard brand among the farm's sponsors", not EqLizard.active(1))
        do
            local saved = EqSponsorManager
            EqSponsorManager = { contracts = { [1] = { brand = "FENDT" } } }
            EqLizard.deals[1] = { month = 3, state = "accepted" }
            EqLizard.deals[2] = { month = 3, state = "offered" }
            local one, two = EqSponsors.signedBrands(1), EqSponsors.signedBrands(2)
            EqLizard.deals[1], EqLizard.deals[2] = nil, nil
            EqSponsorManager = saved
            check("lizard: an accepted deal adds Lizard's machines to the plinths, after the yearly sponsors",
                one[1] == "FENDT" and one[2] == "LIZARD" and #one == 2 and #two == 0)
        end
        check("lizard: everything delivered but not yet built counts as built (James)", (function()
            local levels = { [1] = 0, [2] = 2000, [3] = 1000 }
            local storage = { getFillLevel = function(_, f) return levels[f] end }
            local machine = { { inputs = { { fillType = { index = 1 }, remainingAmount = 0 } } },
                { inputs = { { fillType = { index = 2 }, remainingAmount = 2000 } } },
                { inputs = { { fillType = { index = 3 }, remainingAmount = 1000 } } }, {}, {} }
            local spec = { storage = storage, stateMachine = machine, stateIndex = 2, stateNameToIndex = { FINALIZE = 4, DONE = 5 } }
            local all = EqLizard.isBuilt({ spec_constructible = spec })
            levels[3] = 600
            local short = EqLizard.isBuilt({ spec_constructible = spec })
            spec.stateIndex = 4
            local done = EqLizard.isBuilt({ spec_constructible = spec })
            return all and not short and done
        end)())
        check("lizard: its event is known by the deal's event id", (function()
            EqLizard.deals[4] = { month = 1, state = "accepted", eventId = 9 }
            local yes = EqLizard.isLizardEvent({ id = 9, hosted = { farmId = 4 } })
            local no = EqLizard.isLizardEvent({ id = 8, hosted = { farmId = 4 } }) or EqLizard.isLizardEvent({ id = 9 })
            EqLizard.deals[4] = nil
            return yes and not no
        end)())
        check("lizard: each plinth's mound is its own material (for the game's heap look)", (function()
            local saved = EqLizard.config
            EqLizard.config = lz
            local ok = EqLizard.moundFillType("C:\\mods\\FS25_RealisticEquestrian\\placeables\\sponsorPlinths\\lizardPlinthStone.xml") == "STONE"
                and EqLizard.moundFillType("/x/placeables/sponsorPlinths/lizardPlinthWoodChips.xml") == "WOODCHIPS"
                and EqLizard.moundFillType("/x/placeables/sponsorPlinths/lizardPlinthStraw.xml") == "STRAW"
                and EqLizard.moundFillType("/x/placeables/sponsorPlinths/plinthTurntable.xml") == nil
            EqLizard.config = saved
            return ok
        end)())
        check("lizard: eqLizard makes an open hosted event Lizard's, even over a yearly sponsor", (function()
            local savedManager = EqCompetitionManager
            EqCompetitionManager = EqCompetitionManager or { eventTitle = function() return "the event" end }
            local savedConfig, savedEvents, savedMonth = EqLizard.config, EqCompetitionManager.events, EqCompetitionManager.month
            local savedBookings = EqHostManager.bookings
            EqLizard.config = lz
            EqHostManager.bookings = {}
            EqCompetitionManager.events = {}
            local none = EqLizard.force(6, false)
            local event = { id = 41, discipline = "dressage", hosted = { farmId = 6, rating = "novice", sponsor = "Someone" } }
            EqCompetitionManager.events = { event }
            EqCompetitionManager.month = 5
            local ok = pcall(EqLizard.force, 6, false)
            local result = ok and EqLizard.isLizardEvent(event) and event.hosted.lizard == true and EqLizard.deals[6].material == nil
            EqLizard.deals[6] = nil
            EqLizard.config, EqCompetitionManager.events, EqCompetitionManager.month = savedConfig, savedEvents, savedMonth
            EqHostManager.bookings = savedBookings
            EqCompetitionManager = savedManager
            return result and string.find(none, "Book", 1, true) ~= nil
        end)())
    end

    -- Sponsor colours: the brand's most colourful paint, our list, else none.
    local paints = { fendtNatureGreen = { 0.05, 0.20, 0.03 }, fendtGrey = { 0.2, 0.2, 0.2 }, ["FENDT_BLACK"] = { 0.01, 0.01, 0.01 },
        claasSeedGreen = { 0.45, 0.55, 0.02 }, deutzFahrGreen = { 0.15, 0.45, 0.05 } }
    local c, from = EqSponsorBoards.pickPaint("FENDT", paints)
    check("sponsor colours: a brand's own coloured paint", c == paints.fendtNatureGreen and from == "fendtNatureGreen")
    check("sponsor colours: names match without case or punctuation", EqSponsorBoards.pickPaint("DEUTZFAHR", paints) == paints.deutzFahrGreen)
    check("sponsor colours: no grey or black, no other brand's", EqSponsorBoards.pickPaint("FENDT", { fendtGrey = { 0.2, 0.2, 0.2 } }) == nil
        and EqSponsorBoards.pickPaint("KUHN", paints) == nil and EqSponsorBoards.pickPaint("", paints) == nil)
    check("sponsor colours: read from the shapes the game keeps them in",
        EqSponsorBoards.readColour("0.1 0.2 0.3")[3] == 0.3 and EqSponsorBoards.readColour({ r = 1, g = 0, b = 0 })[1] == 1
        and EqSponsorBoards.readColour({ 0.5, 0.5, 0.5, 1 })[2] == 0.5 and EqSponsorBoards.readColour("x") == nil and EqSponsorBoards.readColour(nil) == nil)
    local lin = EqSponsorBoards.linear({ 255, 128, 0 })
    check("sponsor colours: our list is made linear", math.abs(lin[1] - 1) < 1e-9 and math.abs(lin[2] - 0.2158605) < 1e-6 and lin[3] == 0)
    do
        local saved = EqSponsorBoards.brandColour
        EqSponsorBoards.brandColour = function(brand)
            if brand == "KRONE" then return { 0.01, 0.15, 0.01 } end
            if brand == "CHALLENGER" then return { 0.9, 0.5, 0 } end
            return nil
        end
        local white, krone, pale = EqSponsorBoards.faceColour("CLAAS"), EqSponsorBoards.faceColour("KRONE"), EqSponsorBoards.faceColour("CHALLENGER")
        EqSponsorBoards.brandColour = saved
        check("sponsor boards: a white logo gets a dark board (its own colour if dark enough), others white",
            white == EqSponsorBoards.FACE_WHITE and krone[2] == 0.15 and pale == EqSponsorBoards.FACE_DARK
            and EqSponsorBoards.faceColour(nil) == EqSponsorBoards.FACE_WHITE and EqSponsorBoards.LIGHT_LOGOS.KRONE)
    end
    EqSponsorBoards.paints, EqSponsorBoards.paintSource, EqSponsorBoards.cache = {}, nil, nil
    local fc, fsrc = EqSponsorBoards.brandColour("FENDT")
    check("sponsor colours: our list when the game has none", fc ~= nil and fsrc == "list")
    check("sponsor colours: Lizard is Lizard green, boards and faces, whatever the game's paint (James)",
        EqSponsorBoards.brandColour("LIZARD") ~= nil and select(2, EqSponsorBoards.brandColour("LIZARD")) == "own"
        and EqSponsorBoards.faceColour("LIZARD")[2] > EqSponsorBoards.faceColour("LIZARD")[1]
        and EqSponsorBoards.faceColour("LIZARD")[2] > 0.3)
    check("sponsor colours: none for an unknown brand", EqSponsorBoards.brandColour("NOBRANDATALL") == nil and EqSponsorBoards.brandColour(nil) == nil)
    EqSponsorBoards.paints, EqSponsorBoards.cache = nil, nil
    check("sponsor colours: plain jumps keep the shop colour",
        EqSponsorBoards.colourFor({ configFileName = "x/placeables/showJumps/showJumpOxer.xml", configurations = { eqSponsorBoards = 1 } }) == nil)
    check("hosting: our bleachers count as seating", EqHosting.isSeatingXml(host, "mods/FS25_RealisticEquestrian/placeables/bleachers/bleachers8x16.xml"))

    EqHostManager.reset()
    EqHostManager.bookings[3] = { type = "eventing", rating = "championship", month = 15, setupFee = 120000, previousLast = 4 }
    EqHostManager.lastMonth[3] = 15
    EqHostManager.reputation[3] = -7.5
    EqHostManager.lastMonth[5] = 2
    local store = memoryXML()
    EqHostManager.saveToXMLFile(store, "hosting")
    EqHostManager.loadFromXMLFile(store, "hosting")
    local booking = EqHostManager.bookings[3]
    check("host booking: survives a save", booking ~= nil and booking.type == "eventing" and booking.rating == "championship"
        and booking.month == 15 and booking.setupFee == 120000 and booking.previousLast == 4)
    check("host booking: last month and reputation saved", EqHostManager.lastMonth[3] == 15 and EqHostManager.reputation[3] == -7.5
        and EqHostManager.lastMonth[5] == 2 and EqHostManager.bookings[5] == nil)
    EqHostManager.reset()
end)()

;(function()
    EqHostManager.reset()
    EqHostManager.lastMonth[3] = 15
    EqHostManager.bookings[3] = { type = "dressage", rating = "novice", month = 15, previousLast = 9 }
    check("host wait: clearing reports a wait", EqHostManager.clearWait(3) == true)
    check("host wait: last month and booking's previous month forgotten",
        EqHostManager.lastMonth[3] == nil and EqHostManager.bookings[3].previousLast == nil)
    check("host wait: any month free after clearing", #EqHostManager.choices(16, EqHostManager.lastMonth[3], 6) > 0
        and EqHostManager.choices(16, EqHostManager.lastMonth[3], 6)[1] == 17)
    check("host wait: nothing to clear twice", EqHostManager.clearWait(3) == false)

    -- Month names come from the game's own I18N (through our proxy another mod's hook overflowed).
    local savedManager = EqCompetitionManager
    EqCompetitionManager = EqCompetitionManager or {}
    local savedMission, savedGlobal, savedMonth = g_currentMission, EqI18N.globalI18N, EqCompetitionManager.month
    EqCompetitionManager.month = 10
    g_currentMission = { environment = { currentPeriod = 11 } }
    EqI18N.globalI18N = function() return { formatPeriod = function(_, period) return "P" .. period end } end
    local text, named = EqHostManager.monthText(12)
    check("host month: named by the game's period", text == "P1" and named == true, tostring(text))
    EqI18N.globalI18N = function() return { formatPeriod = function() error("stack overflow") end } end
    text, named = EqHostManager.monthText(12)
    local nowText = EqHostManager.monthText(10)
    check("host month: falls back to months ahead, and now", named == false and text ~= nowText
        and nowText == g_i18n:getText("eq_host_monthNow"), tostring(text) .. " / " .. tostring(nowText))
    g_currentMission, EqI18N.globalI18N, EqCompetitionManager.month = savedMission, savedGlobal, savedMonth
    EqCompetitionManager = savedManager
    EqHostManager.reset()
end)()

-- JUMPS: gravity, the push-off and the collected jump (EqJump).
;(function()
    local J = EqJump
    check("jump: rising pull on the ground and going up", J.gravity(-1, true) == -J.GRAVITY * J.RISE_SHARE
        and J.gravity(J.BLEND_SPEED + 1, false) == -J.GRAVITY * J.RISE_SHARE)
    local prev, smooth = nil, true
    for vy = J.BLEND_SPEED + 1, -J.FALL_MAX - 1, -0.05 do
        local pull = J.gravity(vy, false)
        if prev ~= nil and math.abs(pull - prev) > 1.2 then smooth = false end
        prev = pull
    end
    check("jump: the pull changes smoothly over the top and fades to FALL_MAX", smooth
        and J.gravity(-J.FALL_MAX, false) == 0)
    J.CLOSE_MODE = 1
    check("jump pose: close to the ground held while rising (mode 1)", J.closeToGround(false, 3)
        and not J.closeToGround(false, -1) and J.closeToGround(true, -1))
    J.CLOSE_MODE = 3
    check("jump pose: landing pose once falling faster than CLOSE_FALL_SPEED (mode 3)", not J.closeToGround(false, 3)
        and not J.closeToGround(false, -J.CLOSE_FALL_SPEED / 2) and J.closeToGround(false, -J.CLOSE_FALL_SPEED - 0.1))
    check("jump pose: off a high drop the landing pose waits till CLOSE_LEAD_S from the ground",
        J.closeToGround(false, -2, J.CLOSE_DROP_M) and not J.closeToGround(false, -2, 3)
        and J.closeToGround(false, -6, 6 * J.CLOSE_LEAD_S - 0.01) and J.closeToGround(false, -2, nil))
    local carried = J.newLaunch(7, 5, false, nil, 0, nil, "canter")
    check("carry: none before the launch", J.carrySpeed(carried, 0) == nil)
    carried.launched, carried.launchedAt = true, 1000
    check("carry: eased in, then AIR_CARRY times the take-off speed at a canter",
        J.carrySpeed(carried, 1000) == 5 and math.abs(J.carrySpeed(carried, 1000 + J.CARRY_EASE_MS) - 5 * J.AIR_CARRY) < 1e-9)
    check("carry: dropped once the rider asks for a slower gait", J.carrySpeed(carried, 5000, 3) == nil
        and J.carrySpeed(carried, 5000, 6) ~= nil)
    local gallopJump = J.newLaunch(7, 11, false, nil, 0, nil, "gallop")
    gallopJump.launched, gallopJump.launchedAt = true, 0
    local ctrlJump = J.newLaunch(7, 5, true, 7, 0, 3, "canter")
    ctrlJump.launched = true
    local trotJump = J.newLaunch(7, 3, true, 7, 0, 3, "trot")
    trotJump.launched, trotJump.launchedAt = true, 0
    check("carry: gallop GALLOP_CARRY, trot TROT_CARRY and keeps its pace, none in a Ctrl jump",
        J.carrySpeed(gallopJump, 5000) == 11 * J.GALLOP_CARRY and J.carrySpeed(ctrlJump, 5000) == nil
        and math.abs(J.carrySpeed(trotJump, 5000) - 3 * J.TROT_CARRY) < 1e-9 and trotJump.targetSpeed == nil)
    local g = J.gravity(0, true)
    local v = J.launchSpeed(1.6, g)
    check("jump: launch speed reaches the height", math.abs(v * v / (2 * math.abs(g)) - 1.6) < 1e-9)
    local before = 2 * math.sqrt(2 * 1.85 / (9.81 * 1.65))
    local after = J.airtime(2 * 0.925 * J.HEIGHT_SHARE)
    check("jump: a mid-agility gallop jump is shorter in the air than before", after < before * 0.85,
        string.format("%.2f s vs %.2f s", after, before))

    -- Push-off (a setting, off by default): a small lift, then the rest of the jump's lift.
    check("jump: push-off longer at a gallop, a collected jump gathers without lift",
        J.newLaunch(v, 10, false, nil, 0, nil, "canter").pushMs == J.PUSH_MS
        and J.newLaunch(v, 10, false, nil, 0, nil, "gallop").pushMs == J.GALLOP_PUSH_MS
        and J.newLaunch(v, 10, false, nil, 0).lift == J.PUSH_SPEED and J.newLaunch(v, 10, true, 7, 0).lift == 0)
    local savedPush, savedLift = J.PUSH_MS, J.PUSH_SPEED
    J.PUSH_MS, J.PUSH_SPEED = 180, 0.5
    local launch = J.newLaunch(v, 10, false, nil, 1000)
    local speedY, cap = J.step(launch, 1016, 16, g)
    check("jump: push-off lifts slowly first", math.abs(speedY - (J.PUSH_SPEED - g * 0.016)) < 1e-9 and cap == nil
        and not launch.launched)
    local now = 1016
    while not launch.launched do
        now = now + 16
        speedY = J.step(launch, now, 16, g)
    end
    check("jump: launches once the push-off is over", now - 1000 >= J.PUSH_MS and now - 1000 < J.PUSH_MS + 16)
    local up = speedY + g * 0.016
    check("jump: apex still the jump's height", math.abs(launch.rise + up * up / (2 * math.abs(g)) - 1.6) < 1e-6,
        string.format("rise %.3f", launch.rise))
    check("jump: nothing more to set after the launch", J.step(launch, now + 16, 16, g) == nil)
    J.PUSH_MS, J.PUSH_SPEED = savedPush, savedLift

    -- Collected: Ctrl held or just let go.
    check("collected: from a trot", J.isCollected(false, nil, 0, "trot") and not J.isCollected(false, nil, 0, "canter")
        and J.newLaunch(7, 3, true, 7, 0, 3, "trot").pushMs == J.TROT_PUSH_MS)
    check("collected: Ctrl held", J.isCollected(true, nil, 0))
    check("collected: Ctrl just let go", J.isCollected(false, 1000, 1000 + J.COLLECT_WINDOW_MS))
    check("collected: Ctrl too long ago", not J.isCollected(false, 1000, 1001 + J.COLLECT_WINDOW_MS)
        and not J.isCollected(false, nil, 5000))
    local collected = J.newLaunch(v, 10, true, 7, 0)
    local _, half = J.step(collected, J.COLLECT_PUSH_MS / 2, 16, g)
    check("collected: slows over the gather", math.abs(half - (10 + (10 * J.COLLECT_SPEED_SHARE - 10) / 2)) < 1e-9)
    local _, slow = J.step(collected, J.COLLECT_PUSH_MS + 100, 16, g)
    check("collected: stays slow in the air", slow == 10 * J.COLLECT_SPEED_SHARE and collected.speedY == 7)

    check("collected: slows to about a trot", J.collectedSpeed(10, 3) == 3 * J.COLLECT_TROT_SHARE
        and J.collectedSpeed(2, 3) == 2 and J.collectedSpeed(10, nil) == 10 * J.COLLECT_SPEED_SHARE)
    -- James's angles: gallop 30-40 degrees, canter 45-60, collected 65-80 (agility 50, base speeds 10/5/3).
    local gallopH = 2 * 0.925 * J.HEIGHT_SHARE
    local function angleAt(height, speed) return J.angle(J.launchSpeed(height, g), speed) end
    local gallopA, canterA = angleAt(gallopH, 10.3 * J.GALLOP_CARRY), angleAt(gallopH * 1.8 * 0.5, 5.15 * J.AIR_CARRY)
    local collectA = angleAt(gallopH * J.COLLECT_HEIGHT_SHARE, J.collectedSpeed(5.15, 3.1))
    check("jump angles: gallop 30-48 (no carry since James found it snapped), canter 45-60, collected 65-80", gallopA >= 30 and gallopA <= 48
        and canterA >= 45 and canterA <= 60 and collectA >= 65 and collectA <= 80,
        string.format("%.0f / %.0f / %.0f", gallopA, canterA, collectA))

    -- The fall is held to FALL_MAX (the base game's landing speed), after this frame's gravity.
    local fallG = J.gravity(-1, false)
    check("fall cap: only when it would pass FALL_MAX", J.fallCap(-1, false, fallG, 16) == nil
        and J.fallCap(-20, true, fallG, 16) == nil)
    local held = J.fallCap(-20, false, fallG, 16)
    check("fall cap: lands at FALL_MAX after gravity", math.abs(held + fallG * 0.016 + J.FALL_MAX) < 1e-9)
    check("fall cap: airtime counts the held fall", J.airtime(1.6) > math.sqrt(2 * 1.6 / (9.81 * J.RISE_SHARE))
        + math.sqrt(2 * 1.6 / (9.81 * J.FALL_SHARE)))

    -- Temperament's aim: a 4 m jump 10 m ahead, square on; +x is the horse's left.
    local function jumpAt(centreX) return { { ax = centreX - 2, az = 10, bx = centreX + 2, bz = 10 } } end
    check("aim: none below AIM_FROM, full at 100", J.aimStrength(J.AIM_FROM - 5) == 0 and J.aimStrength(100) == 1
        and J.aim(jumpAt(1.6), J.AIM_FROM - 5) == 0)
    check("aim: pointed near the middle the horse goes where it is pointed", J.aim(jumpAt(0.5), 100) == 0)
    local _, _, offset = J.aim(jumpAt(1.6), 100)
    local left = J.aim(jumpAt(1.6), 100)
    local right = J.aim(jumpAt(-1.6), 100)
    check("aim: off centre it turns toward the middle", left > 0 and right < 0 and near(left, -right),
        string.format("left %s right %s offset %s", tostring(left), tostring(right), tostring(offset)))
    check("aim: at most AIM_RATE, weaker with less temperament", left <= J.AIM_RATE + 1e-9 and J.aim(jumpAt(1.6), 75) < left)
    check("aim: pointed far past the end it lets the rider go round", J.aim(jumpAt(2 * (J.AIM_WIDE + 0.1)), 100) == 0)
    check("aim: the rider steering away wins, steering in is fine", J.aim(jumpAt(1.6), 100, 1) == 0
        and J.aim(jumpAt(1.6), 100, -1) == left)
    check("aim: jumps behind, too far or side on are left alone",
        J.aim({ { ax = -0.4, az = -10, bx = 3.6, bz = -10 } }, 100) == 0
        and J.aim({ { ax = -0.4, az = J.AIM_REACH + 5, bx = 3.6, bz = J.AIM_REACH + 5 } }, 100) == 0
        and J.aim({ { ax = 1, az = 8, bx = 1.5, bz = 12 } }, 100) == 0)
    local nearest = J.jumpAhead({ { ax = -2, az = 15, bx = 2, bz = 15 }, { ax = -2, az = 6, bx = 2, bz = 6 } })
    check("aim: the nearest jump ahead counts", nearest ~= nil and nearest.az == 6)
end)()

-- Dressage outfit: which player styles get it, and where its files load from.
;
(function()
    check("attire: female and male base styles", EqAttire.bodyOf("dataS/character/playerF/playerF.xml") == "female"
        and EqAttire.bodyOf("C:\\game\\dataS\\character\\playerM\\playerM.xml") == "male")
    check("attire: other mods' player models left alone", EqAttire.bodyOf("mods/x/character/playerM_bmp.xml") == nil
        and EqAttire.bodyOf(nil) == nil)
    local dir = "C:/mods/FS25_RealisticEquestrian/"
    check("attire: the game's files lose the $", EqAttire.resolve("$dataS/character/playerF/pants/botEquestrian.i3d", dir)
        == "dataS/character/playerF/pants/botEquestrian.i3d" and EqAttire.resolve("$data/x.dds", dir) == "data/x.dds")
    check("attire: already resolved game paths kept", EqAttire.resolve("dataS/character/a.i3d", dir) == "dataS/character/a.i3d")
    check("attire: our files under the mod", EqAttire.resolve("data/attire/plainCloth_diffuse.dds", dir)
        == dir .. "data/attire/plainCloth_diffuse.dds" and EqAttire.resolve(dir .. "a.dds", dir) == dir .. "a.dds")
    check("attire: nothing to resolve", EqAttire.resolve(nil, dir) == nil and EqAttire.resolve("", dir) == nil)
    local fx, fy, fz, ux, uy, uz = EqAttire.hatAxes(0)
    check("attire: an untilted hat faces forward and stands up", fx == 0 and fy == 0 and fz == 1 and ux == 0 and uy == 1 and uz == 0)
    check("attire: boots sized to end below the knee", math.abs(EqAttire.bootScale(0.47) - 1) < 1e-9
        and EqAttire.bootScale(0.2) == EqAttire.BOOT_SCALE_MIN and EqAttire.bootScale(1) == EqAttire.BOOT_SCALE_MAX
        and EqAttire.bootScale(nil) == 1 and EqAttire.bootScale(0) == 1)
    fx, fy, fz, ux, uy, uz = EqAttire.hatAxes(30)
    check("attire: a tilted hat leans its top back, axes square", uz < 0 and fy > 0
        and math.abs(fx * ux + fy * uy + fz * uz) < 1e-9 and math.abs(fy * fy + fz * fz - 1) < 1e-9)
    -- A head joint whose up is its +x and forward its -y, seen while the head is nodded and turned.
    local hux, huy, huz, hfx, hfy, hfz, hlx, hly, hlz = EqAttire.headAxes(0.9, 0.3, -0.2, 0.25, -0.85, 0.3)
    check("attire: hat axes snap to the head joint's own, whatever its pose",
        hux == 1 and huy == 0 and huz == 0 and hfx == 0 and hfy == -1 and hfz == 0 and hlx == 0 and hly == 0 and hlz == -1)
    local ax2 = { EqAttire.headAxes(0.6, 0.6, 0, 0.7, 0.7, 0.1) }
    check("attire: hat forward never the same axis as up", math.abs(ax2[1] * ax2[4] + ax2[2] * ax2[5] + ax2[3] * ax2[6]) < 1e-9)
    local dx, dy, dz, vx, vy, vz = EqAttire.footAxes(0, -0.5, 0.866, 2, 0, 0, 30)
    check("attire: boot foot laid level along a toe line 30 deg down",
        math.abs(dx) < 1e-4 and math.abs(dy) < 1e-4 and math.abs(dz - 1) < 1e-4 and math.abs(vy - 1) < 1e-4 and math.abs(vz) < 1e-4)
    local lfx, lfy, lfz, lux, luy, luz = EqAttire.lean(0, 0, 1, 0, 1, 0, 90)
    check("attire: a leaning shaft tips its top back", math.abs(lfy - 1) < 1e-9 and math.abs(luz + 1) < 1e-9
        and math.abs(lfx) < 1e-9 and math.abs(lux) < 1e-9)
    local sux, suy, suz = EqAttire.splay(0, 0, 1, 0, 1, 0, 90)
    check("attire: a splayed shaft tips its top to the character's left", math.abs(sux - 1) < 1e-9 and math.abs(suy) < 1e-9)
    sux = EqAttire.splay(0, 0, 1, 0, 1, 0, -3)
    check("attire: negative splay tips right", sux < 0)
    check("attire: riding boots in every colour", EqAttire.isRidingBoots("eqRidingBoots")
        and EqAttire.isRidingBoots("eqRidingBootsRedBrown") and not EqAttire.isRidingBoots("eqDressageBoots")
        and not EqAttire.isRidingBoots(nil))
    local navy = EqAttire.parseColour("0.008 0.011 0.035 1")
    check("attire: colours read from the xml", navy ~= nil and navy[3] == 0.035 and navy[4] == 1
        and EqAttire.parseColour("1 1 1")[4] == 1 and EqAttire.parseColour("1 x") == nil and EqAttire.parseColour(nil) == nil)
    local list = { { primary = "a" }, { primary = "b" } }
    check("attire: picked colour, first when unknown", EqAttire.pickColour(list, 2).primary == "b"
        and EqAttire.pickColour(list, 9).primary == "a" and EqAttire.pickColour(list, nil).primary == "a"
        and EqAttire.pickColour({}, 1) == nil)
    check("attire: no toe line, no foot axes", EqAttire.footAxes(0, 0, 0, 1, 0, 0, 25) == nil
        and EqAttire.footAxes(1, 0, 0, 1, 0, 0, 25) == nil)
end)()

-- Spectators at hosted events (EqSpectators): pure planning only.
;(function()
    check("spectators: density defaults to medium", EqSpectators.density(nil) == "medium"
        and EqSpectators.density({ crowdDensity = "bogus" }) == "medium" and EqSpectators.density({ crowdDensity = "off" }) == "off")
    check("spectators: off brings nobody", EqSpectators.COUNTS.off.seated == 0 and EqSpectators.COUNTS.off.standing == 0)
    check("spectators: medium seats five to ten (James)", EqSpectators.COUNTS.medium.seated >= 5 and EqSpectators.COUNTS.medium.seated <= 10)
    check("spectators: more for each step up", EqSpectators.COUNTS.low.seated < EqSpectators.COUNTS.medium.seated
        and EqSpectators.COUNTS.medium.seated < EqSpectators.COUNTS.high.seated)
    local rows, length = EqSpectators.bleacherSize("C:/mods/FS25_RealisticEquestrian/placeables/bleachers/bleachers5x10.xml")
    check("spectators: bleacher size from its xml", rows == 5 and length == 10)
    check("spectators: other placeables aren't bleachers", EqSpectators.bleacherSize("placeables/xcJumps/xcTable.xml") == nil
        and EqSpectators.bleacherSize(nil) == nil and EqSpectators.bleacherSize("otherMod/bleachers5x10.xml") == nil)
    local seats = EqSpectators.seatsOf(3, 6)
    local perRow = #seats / 3
    check("spectators: seats on every row of a 3x6", #seats > 0 and perRow == math.floor(perRow) and perRow >= 7)
    local back = seats[#seats]
    check("spectators: back row's bench on its tread", back.row == 2
        and math.abs(back.y - (0.3 + 2 * 0.42 + 0.42)) < 1e-9 and math.abs(back.floorY - (0.3 + 2 * 0.42)) < 1e-9)
    local inside = true
    for _, seat in ipairs(seats) do
        if math.abs(seat.x) > 3 - EqSpectators.SEAT_END + 1e-9 then inside = false end
    end
    check("spectators: seats stay off the bleacher's ends", inside)
    local stable = EqSpectators.builtInFor("C:\\mods\\FS25_RidingStable\\XML\\horseBarnBig.xml")
    check("spectators: the Riding Stable has a built-in stand", stable ~= nil
        and EqSpectators.builtInFor("FS25_horsePack/xml/ridingHall.xml") == nil and EqSpectators.builtInFor(nil) == nil)
    local stableSeats = EqSpectators.builtInSeats(stable)
    local inAisle, facing, dropOk = false, true, true
    for _, seat in ipairs(stableSeats) do
        for _, aisle in ipairs({ { -9.48, -8.81 }, { -3.32, -2.65 }, { 2.85, 3.51 }, { 9.01, 9.67 } }) do
            if seat.frontZ > aisle[1] - 0.2 and seat.frontZ < aisle[2] + 0.2 then inAisle = true end
        end
        if seat.yaw ~= math.pi / 2 then facing = false end
        if math.abs(seat.y - seat.floorY - 0.49) > 1e-9 then dropOk = false end
    end
    check("spectators: the stable's 8 rows seat a crowd, none in its aisles", #stableSeats == 8 * 37 and not inAisle)
    check("spectators: the stable's seats face its arena (+x), feet on the step below", facing and dropOk)
    local top = stableSeats[#stableSeats]
    check("spectators: the stable's back row is highest and furthest back", top.row == 7 and math.abs(top.y - (0.89 + 7 * 0.4)) < 1e-9
        and math.abs(top.x - (-18.81 - 7)) < 1e-9)
    local spots = EqSpectators.builtInStands(stable)
    local behind = true
    for _, spot in ipairs(spots) do
        if math.abs(spot.z) < 16.4 or math.abs(spot.z) > 17.8 then behind = false end
    end
    check("spectators: standing room behind the stable's blue boards", #spots >= 50 and behind)
    local list = {}
    for i = 1, 20 do list[i] = i end
    local a = EqSpectators.pick(list, 5, EqRandom.new(42))
    local b = EqSpectators.pick(list, 5, EqRandom.new(42))
    local same, unique, seen = true, true, {}
    for i = 1, 5 do
        if a[i] ~= b[i] then same = false end
        if seen[a[i]] then unique = false end
        seen[a[i]] = true
    end
    check("spectators: the same seed picks the same places, each once", #a == 5 and same and unique)
    check("spectators: never more than the places there are", #EqSpectators.pick({ 1, 2 }, 5, EqRandom.new(1)) == 2)
    check("spectators: there from 08:00 to 19:00", EqSpectators.inHours(8) and EqSpectators.inHours(18.9)
        and not EqSpectators.inHours(7.9) and not EqSpectators.inHours(19))
    check("spectators: rope box matches the rope's art", EqSpectators.ROPE_BOX[1] == 0.6 and EqSpectators.ROPE_BOX[2] == 1.8)
    -- a sold bleacher or deleted rope segment takes its people away, the rest stay
    local alive = { [1] = true, [2] = true, [10] = true, [11] = true, [20] = true }
    local oldExists, oldDelete = entityExists, delete
    entityExists = function(node) return alive[node] == true end
    delete = function(node) alive[node] = nil end
    EqSpectators.people = {
        { holder = 1, seat = { parent = 10 } },                -- bleacher still there
        { holder = 3, seat = { parent = 11 } },                -- holder gone with a sold bleacher
        { holder = 2, stand = { box = 21, root = 20 } },       -- rope segment deleted
    }
    EqSpectators.key = "x"
    local dropped = EqSpectators.dropGone()
    check("spectators: people on sold bleachers and deleted rope go, others stay", dropped and #EqSpectators.people == 1
        and EqSpectators.people[1].holder == 1 and EqSpectators.key == nil and alive[2] == nil)
    EqSpectators.people = { { holder = 1, seat = { parent = 10 } }, { holder = 2, stand = { box = 21, root = 20 } } }
    alive[2], alive[21] = true, true
    EqSpectators.onPlaceableDeleted({ rootNode = 20 })
    check("spectators: selling a rope takes its standing people first", #EqSpectators.people == 1 and alive[2] == nil)
    EqSpectators.people = {}
    entityExists, delete = oldExists, oldDelete
    check("spectators: the animal dealer and fisherman faces are named characters (once per crowd)", EqSpectators.namedCharacter("headNPCQG01") == "npc"
        and EqSpectators.namedCharacter("bodyFisherman01") == "fisherman" and EqSpectators.namedCharacter("head03") == nil)
    check("spectators: finger joints found by name", EqSpectators.isFinger("LeftHandIndex1") and EqSpectators.isFinger("RightHandThumb3")
        and EqSpectators.isFinger("rightFinger02") and not EqSpectators.isFinger("LeftHand") and not EqSpectators.isFinger("LeftForeArm")
        and not EqSpectators.isFinger("Spine2"))
    check("spectators: hand joints by side", EqSpectators.handSide("RightHand") == "rightArm" and EqSpectators.handSide("LeftHand") == "leftArm"
        and EqSpectators.handSide("r_hand") == "rightArm" and EqSpectators.handSide("Spine") == nil)
    check("spectators: three foot positions, all forward", #EqSpectators.FEET == 3 and EqSpectators.FEET[1] == 1
        and EqSpectators.FEET[3] > 0 and EqSpectators.FEET[3] < EqSpectators.FEET[2])
    check("spectators: beards are made per face", EqSpectators.beardFits("goatee01_head02", "head02")
        and not EqSpectators.beardFits("goatee01_head02", "head01") and not EqSpectators.beardFits("stubble_head01", nil))
    check("spectators: women in the crowd from the female player", EqSpectators.FEMALE_SHARE > 0 and EqSpectators.FEMALE_SHARE < 1
        and string.find(EqSpectators.FEMALE_XML, "playerF", 1, true) ~= nil)
    check("spectators: no bike helmets, masks or chainsaw kit (James)", EqSpectators.unwearable("motocrossHelmet01")
        and EqSpectators.unwearable("FaceMask") and EqSpectators.unwearable("forestryPreset") and EqSpectators.unwearable("chainsawJacket")
        and not EqSpectators.unwearable("cowboyHat") and not EqSpectators.unwearable("rancher") and not EqSpectators.unwearable(nil))
    local row = EqSettings.BY_ID.crowdDensity
    check("spectators: Crowd density setting Off/Low/Medium/High", row ~= nil and #row.values == 4 and row.values[1] == "off"
        and row.default == "medium" and EqSettings.stateOf(row, "high") == 4)
    local rope = io.open("placeables/xcJumps/xcRope.xml"):read("*a")
    local i3d = io.open("placeables/xcJumps/xcRope.i3d"):read("*a")
    check("spectators: the rope has a spectator segment with its box", rope:find('id="ROPE_CROWD"', 1, true) ~= nil
        and i3d:find('name="' .. EqSpectators.BOX_NODE .. '"', 1, true) ~= nil)
end)()

-- International quarantine (James, 2026-11-02): rounds away after an event abroad, a home
-- region setting for a map in the wrong region.
;
(function()
    check("quarantine: none at home, 1 round overseas, 2 long-haul",
        EqQuarantine.roundsFor(config, "local") == 0 and EqQuarantine.roundsFor(config, "near") == 1
        and EqQuarantine.roundsFor(config, "far") == 2 and EqQuarantine.roundsFor(config, nil) == 0)
    check("quarantine: the setting turns it off", EqQuarantine.roundsFor(config, "far", { quarantine = false }) == 0
        and EqQuarantine.roundsFor(config, "far", { quarantine = true }) == 2)
    check("quarantine: shown in days or months by the cadence, never rounds",
        EqQuarantine.timeKey(1, "day") == "eq_ui_time_day" and EqQuarantine.timeKey(2, "day") == "eq_ui_time_days"
        and EqQuarantine.timeKey(1, "month") == "eq_ui_time_month" and EqQuarantine.timeKey(3, "month") == "eq_ui_time_months"
        and EqQuarantine.timeKey(2, nil) == "eq_ui_time_days")

    local record = EqHorseRecord.new("DE 1 77")
    check("quarantine: a new horse is home", not EqQuarantine.isIn(record) and EqQuarantine.roundsLeft(record) == 0
        and not EqQuarantine.tick(record))
    check("quarantine: nothing starts for 0 rounds", not EqQuarantine.start(record, 0) and not EqQuarantine.isIn(record))
    EqQuarantine.start(record, 2)
    EqQuarantine.start(record, 1)
    check("quarantine: a longer stay is kept", EqQuarantine.roundsLeft(record) == 2)
    local x = memoryXML()
    record:saveToXMLFile(x, "h")
    check("quarantine: survives a save", EqQuarantine.roundsLeft(EqHorseRecord.loadFromXMLFile(x, "h")) == 2)
    check("quarantine: one round passes, still away", not EqQuarantine.tick(record) and EqQuarantine.isIn(record))
    check("quarantine: the last round sends it home", EqQuarantine.tick(record) and not EqQuarantine.isIn(record)
        and record.quarantine == nil)
    local y = memoryXML()
    record:saveToXMLFile(y, "h")
    check("quarantine: a horse at home saves none", EqHorseRecord.loadFromXMLFile(y, "h").quarantine == nil)

    check("home region setting offers From map and the four regions", #EqSettings.BY_ID.homeRegion.values == 5
        and EqSettings.BY_ID.homeRegion.default == "auto" and EqSettings.isHomeRegion("europe")
        and not EqSettings.isHomeRegion("mars"))
    for _, region in ipairs(config.regions) do
        check("home region setting has " .. region.name, EqSettings.isHomeRegion(region.name))
    end

    -- The manager: a chosen region wins over the map; quarantine follows the distance.
    local hadManager, hadMission = EqCompetitionManager, g_currentMission
    dofile("scripts/competition/EqCompetitionManager.lua")
    EqCompetitionManager.config = config
    g_currentMission = { missionInfo = { mapTitle = "Riverbend Springs", mapId = "MapUS" } }
    local mapHome = EqCompetitionManager.homeRegion()
    EqCompetitionManager.settings.homeRegion = "europe"
    local chosen = EqCompetitionManager.homeRegion()
    local abroad = EqCompetitionManager.quarantineRounds({ region = "asiaOceania" })
    local hosted = EqCompetitionManager.quarantineRounds({ region = "asiaOceania", hosted = {} })
    local here = EqCompetitionManager.quarantineRounds({ region = "europe" })
    EqCompetitionManager.settings.homeRegion = "mars"
    local unknown = EqCompetitionManager.homeRegion()
    check("home region: the map's when From map", mapHome == EqCompetitionManager.mapHomeRegion())
    check("home region: the setting wins", chosen == "europe" and EqCompetitionManager.chosenHomeRegion() == nil)
    check("home region: an unknown choice falls back to the map", unknown == mapHome)
    check("quarantine: 2 rounds from Europe to Asia, none at home or at your own event", abroad == 2 and here == 0 and hosted == 0)
    EqCompetitionManager, g_currentMission = hadManager, hadMission
end)()

-- SETTLING IN AND REST DAYS: a horse can always enter, but in its first month from the dealer, or
-- with no day off since its last start in the same month, it competes at 90% (both: 81%).
;(function()
    local hadManager, hadMission = EqCompetitionManager, g_currentMission
    dofile("scripts/competition/EqCompetitionManager.lua")
    EqCompetitionManager.config = config
    local environment = { currentMonotonicDay = 10, daysPerPeriod = 5, currentDayInPeriod = 2 }
    g_currentMission = { environment = environment }
    EqCompetitionManager.month = 4
    local round = { kind = EqCompetition.KIND_ROUND }
    local monthly = { kind = EqCompetition.KIND_MONTH }

    local bought = EqHorseRecord.new("DE 1 77")
    bought.ownedMonths = 0
    check("settling in: no longer keeps a horse out of events",
        EqCompetitionManager.unavailableReason(bought, EqCompetition.KIND_ROUND, nil) == nil)
    local factor, settling, tired = EqCompetitionManager.freshness(bought, round)
    check("settling in: first month at 90%", math.abs(factor - 0.9) < 1e-9 and settling and not tired)
    bought.ownedMonths = EqConstants.SETTLE_MONTHS
    check("settling in: full strength after a month", EqCompetitionManager.freshness(bought, round) == 1)
    check("settling in: a bred horse is never settling", EqCompetitionManager.freshness(EqHorseRecord.new("DE 1 78"), round) == 1)

    local horse = EqHorseRecord.new("DE 1 79")
    -- Ran at today's day change (day 10) in month 4; the Events tab looks at tonight's run (day 11).
    horse.lastEvent = { day = 10, month = 4 }
    local f1, _, t1 = EqCompetitionManager.freshness(horse, round)
    check("rest day: the next day in the same month is at 90%", math.abs(f1 - 0.9) < 1e-9 and t1)
    check("rest day: resolving the same night again is tired", EqCompetitionManager.isTired(horse, 10, 4))
    check("rest day: a day off in between is full strength", not EqCompetitionManager.isTired(horse, 12, 4))
    check("rest day: the next day in a new month is fine", not EqCompetitionManager.isTired(horse, 11, 5))
    -- A month event runs at the month's end (3 days on), by then rested.
    check("rest day: a month event at the month's end is rested", EqCompetitionManager.freshness(horse, monthly) == 1)
    environment.currentDayInPeriod = 5
    check("rest day: but not when the month ends tonight", EqCompetitionManager.freshness(horse, monthly) < 1)

    bought.ownedMonths = 0
    bought.lastEvent = { day = 10, month = 4 }
    environment.currentDayInPeriod = 2
    local both, s2, t2 = EqCompetitionManager.freshness(bought, round)
    check("settling in and no rest multiply", math.abs(both - 0.81) < 1e-9 and s2 and t2)

    local x = memoryXML()
    horse:saveToXMLFile(x, "h")
    local loaded = EqHorseRecord.loadFromXMLFile(x, "h")
    check("rest day: the last event survives a save", loaded.lastEvent ~= nil and loaded.lastEvent.day == 10
        and loaded.lastEvent.month == 4)
    local y = memoryXML()
    EqHorseRecord.new("DE 1 80"):saveToXMLFile(y, "h")
    check("rest day: an old save has no last event and is rested", EqHorseRecord.loadFromXMLFile(y, "h").lastEvent == nil)
    EqCompetitionManager, g_currentMission = hadManager, hadMission
end)()

-- SPONSOR YEAR: offers come in January, whichever period that is (FS25 period 1 is March on a
-- northern map, September on a southern one), and the offers' year is the calendar year.
;(function()
    local hadManager, hadMission, hadLog, hadGlobal = EqSponsorManager, g_currentMission, Log, EqI18N.globalI18N
    Log = Log or { info = function() end }
    dofile("scripts/sponsors/EqSponsorManager.lua")
    local M = EqSponsorManager
    local NAMES = { "January", "February", "March", "April", "May", "June", "July", "August",
        "September", "October", "November", "December" }
    local function gameI18N(shift)
        return { getText = function(_, key) return key == "ui_month1" and "January" or key end,
            hasText = function(_, key) return key == "ui_month1" end,
            formatPeriod = function(_, period) return NAMES[(period + 1 + shift) % 12 + 1] end }
    end
    local function run(environment, i18n)
        EqI18N.globalI18N = function() return i18n end
        M.reset()
        local starts, years = {}, {}
        for period = 1, 12 do
            environment.currentPeriod, environment.currentYear = period, 3
            g_currentMission = { environment = environment }
            if M.isYearStart(period) then table.insert(starts, period) end
            years[period] = M.year()
        end
        return starts, years
    end
    local starts, years = run({}, gameI18N(0))
    check("sponsor year: northern map, offers only in January (period 11)", #starts == 1 and starts[1] == 11)
    check("sponsor year: March to December keep the game's year", years[1] == 3 and years[10] == 3)
    check("sponsor year: January and February are the next calendar year", years[11] == 4 and years[12] == 4)
    starts, years = run({}, gameI18N(6))
    check("sponsor year: southern map (period 1 = September), offers in period 5", #starts == 1 and starts[1] == 5)
    check("sponsor year: southern calendar year turns in January", years[4] == 3 and years[5] == 4 and years[12] == 4)
    starts = run({ daylight = { latitude = -15 } }, {})
    check("sponsor year: no month names, a southern latitude gives period 5", #starts == 1 and starts[1] == 5)
    starts = run({}, {})
    check("sponsor year: nothing known, period 11", #starts == 1 and starts[1] == 11)
    EqSponsorManager, g_currentMission, Log, EqI18N.globalI18N = hadManager, hadMission, hadLog, hadGlobal
end)()

-- BODY PITCH off a ledge (EqJump.pitch).
;(function()
    local J, deg = EqJump, math.rad
    local first = J.pitch(nil, deg(-70), true, nil, 16)
    check("pitch: ground tilt held to PITCH_MAX", math.abs(first + deg(J.PITCH_MAX)) < 1e-9)
    local one = J.pitch(0, deg(-70), true, nil, 100)
    check("pitch: turns at most PITCH_RATE", math.abs(one + deg(J.PITCH_RATE) * 0.1) < 1e-9)
    check("pitch: an ordinary slope passes", math.abs(J.pitch(deg(10), deg(10), true, nil, 16) - deg(10)) < 1e-9)
    local p = 0
    for _ = 1, 200 do p = J.pitch(p, 0, false, math.huge, 16) end
    check("pitch: off a ledge eases to LEDGE_PITCH nose down", math.abs(p + deg(J.LEDGE_PITCH)) < 1e-9)
    local steep = J.pitch(deg(-25), deg(-25), false, 5, 100)
    check("pitch: steeper than the ledge tilt comes back up", steep > deg(-25))
    check("pitch: a normal jump keeps its tilt", math.abs(J.pitch(deg(-8), deg(-8), false, 1, 16) + deg(8)) < 1e-9)
    check("pitch: air tilt held to AIR_PITCH_MAX", J.pitch(nil, deg(-60), false, 1, 16) >= -deg(J.AIR_PITCH_MAX) - 1e-9)
    check("pitch: just mounted, no ground found is not a ledge", J.airDistance(false, 5, 5) == nil)
    check("pitch: after standing once, no ground found is a ledge", J.airDistance(true, 5, 5) == math.huge
        and J.airDistance(true, 1.2, 5) == 1.2 and J.airDistance(true, nil, 5) == nil)
    local mounted = 0
    for _ = 1, 30 do mounted = J.pitch(mounted, mounted, false, J.airDistance(false, 5, 5), 16) end
    check("pitch: first frames of a mounted horse stay level", math.abs(mounted) < 1e-9)
    local settle = deg(-15)
    for _ = 1, 30 do settle = J.pitch(settle, 0, true, nil, 16) end
    check("pitch: a tipped horse standing still settles on the ground's slope", math.abs(settle) < 1e-9)
end)()

-- TEMPERAMENT COMBO (EqTemperament, James 2026-11-03): new moves build it, repeats don't.
;(function()
    local T = EqTemperament
    local function ride(state, input, ms)
        local event, key
        for _ = 1, math.floor(ms / 100) do
            local e, k = T.step(state, input, 100)
            if e ~= nil then event, key = e, k end
        end
        return event, key
    end
    local s = T.new()
    check("temperament: getting on is no move", ride(s, { gait = "halt" }, 3000) == nil and s.count == 0)
    local e, k = ride(s, { gait = "walk" }, 1000)
    check("temperament: a gait change held GAIT_HOLD_MS starts the combo", e == "move" and k == "gait:walk" and T.mult(s) == 1)
    check("temperament: a short blip is no move", ride(s, { gait = "trot" }, 500) == nil and ride(s, { gait = "walk" }, 500) == nil and s.count == 1)
    ride(s, { gait = "trot" }, 1000)
    ride(s, { gait = "canter" }, 1000)
    check("temperament: each new gait raises it", T.mult(s) == 3)
    s.timer = 5
    e = ride(s, { gait = "trot" }, 1000)
    check("temperament: a gait done recently neither raises it nor refills the bar", e == "stale" and T.mult(s) == 3 and s.timer < 5)
    e = ride(s, { gait = "trot", lateral = "halfPass" }, 1000)
    check("temperament: lateral work is a new move", e == "move" and T.mult(s) == 4 and s.timer == T.COMBO_SECONDS)
    ride(s, { gait = "trot" }, 1000)
    -- A big turn: a half circle steered one way at one gait.
    local turned = T.TURN_ANGLE / 20 + 1e-6
    e, k = ride(s, { gait = "trot", steer = "left", turned = turned }, 2000)
    check("temperament: a big turn is a move by gait and direction", e == "move" and k == "turn:trot:left" and T.mult(s) == 5)
    e, k = ride(s, { gait = "trot", steer = "left", turned = turned }, 2000)
    check("temperament: the same turn again is done recently", e == "stale" and k == "turn:trot:left")
    check("temperament: a quarter turn is no move", ride(s, { gait = "trot", steer = "right", turned = turned }, 1000) == nil)
    ride(s, { gait = "trot" }, 1500)
    check("temperament: letting the steering go starts the turn count again", ride(s, { gait = "trot", steer = "right", turned = turned }, 1000) == nil)
    ride(s, { gait = "trot" }, 1500)
    e = ride(s, { gait = "canter", steer = "right", turned = turned }, 1000)
    e, k = ride(s, { gait = "canter", steer = "right", turned = turned }, 2000)
    check("temperament: a turn at another gait is its own move", k == "turn:canter:right" and s.count >= 6 and T.mult(s) == T.COMBO_MAX)
    -- Jumps don't count, and the bar can't run out mid-air.
    s.timer = 0.05
    check("temperament: no loss in the air", ride(s, { gait = "canter", jumping = true }, 1000) == nil and s.count > 0)
    -- Galloping and crashing lose it.
    check("temperament: galloping loses it", T.step(s, { gait = "gallop" }, 16) == "lost" and s.count == 0 and #s.recent == 0)
    check("temperament: no new combo straight after", ride(s, { gait = "canter" }, 1000) == nil and s.count == 0)
    ride(s, { gait = "canter" }, T.LOCK_MS)
    ride(s, { gait = "halt" }, T.HALT_HOLD_MS)
    check("temperament: standing still is a move", s.count == 1 and s.last == "halt")
    check("temperament: a crash loses it", T.step(s, { gait = "halt", crashed = true }, 16) == "lost")
    s.lock = 0
    ride(s, { gait = "walk" }, 1000)
    check("temperament: the bar running out loses it", ride(s, { gait = "walk" }, T.COMBO_SECONDS * 1000 + 200) == "lost" and s.count == 0)
    -- Training: RATE a second per step, nothing when worn.
    local sheet = EqTraining.newSheet()
    local c = T.new()
    c.count = 3
    T.train(c, sheet, false, 1000)
    local worn = EqTraining.newSheet()
    T.train(c, worn, true, 1000)
    check("temperament: the combo trains RATE a second per step", math.abs(sheet.focused.temperament - 3 * T.RATE) < 1e-12
        and worn.focused.temperament == 0 and math.abs(sheet.quality.temperament - 3 / T.COMBO_MAX) < 1e-12)
    check("temperament: x5 trains less than a dressage test at x8", T.RATE * T.COMBO_MAX
        < EqTraining.TEMPERAMENT_RATE * EqTraining.TEST_TEMPERAMENT_FACTOR * (EqTraining.ROUTINE_MAX - 1))
    local a, b = T.nameKeys("turn:canter:left")
    check("temperament: move names", T.nameKeys("halt") == "eq_temper_halt" and T.nameKeys("lateral:piaffe") == "eq_now_piaffe"
        and a == "eq_temper_turn_left" and b == "eq_dressage_gait_canter" and T.nameKeys("gait:reverse") == "eq_temper_gait_reverse")
    check("temperament: a new sheet has a combo", EqTraining.newSheet().temper ~= nil)
end)()

-- Help key names (EqHelpKeys): tokens fill from the lookup, unknown ones show bare, and every
-- token in any language names an action modDesc.xml binds, with a default key to fall back on.
;(function()
    dofile("scripts/gui/EqHelpKeys.lua")
    local filled = EqHelpKeys.fill("Press [[EQ_TRAINING_VIEW]] or [[NOPE]].", function(a) return a == "EQ_TRAINING_VIEW" and "Y" or nil end)
    check("help keys: a token becomes its key, an unknown one its bare name", filled == "Press Y or NOPE.", filled)
    local modDesc = io.open("modDesc.xml"):read("*a")
    local tokens = 0
    for _, lang in ipairs({ "en", "de", "fr", "es", "br", "pt", "ru", "pl", "it", "nl", "cz", "jp", "cs", "ct", "uk" }) do
        local text = io.open("translations/translation_" .. lang .. ".xml"):read("*a")
        for action in text:gmatch("%[%[([%w_]+)%]%]") do
            tokens = tokens + 1
            check("help keys: " .. lang .. " " .. action .. " is bound and has a default",
                modDesc:find('actionBinding action="' .. action .. '"', 1, true) ~= nil and EqHelpKeys.KEYBOARD[action] ~= nil)
        end
        local en = io.open("translations/translation_en.xml"):read("*a")
        for _, view in ipairs({ "lateral", "collect", "rein", "courseEdit", "dressageEdit" }) do
            check("help keys: popup " .. view .. " has its texts in " .. lang,
                text:find('name="eq_help_' .. view .. '_title"', 1, true) ~= nil and text:find('name="eq_help_' .. view .. '_1"', 1, true) ~= nil)
        end
    end
    check("help keys: the texts use tokens", tokens > 100, tostring(tokens))
end)()

-- SHOP DISCOUNT: used machines (sale items) get no sponsor purchase discount; new ones do.
;(function()
    local had = { EconomyManager, BuyVehicleData, ShopConfigScreen, FSBaseMission, EqMain, g_currentMission,
        g_brandManager, EqSponsorManager, EqCompetitionManager, Utils, Log }
    Log = Log or { info = function() end }
    Utils = Utils or {}
    Utils.appendedFunction = Utils.appendedFunction or function(a, b) return function(...) a(...) b(...) end end
    Utils.prependedFunction = Utils.prependedFunction or function(a, b) return function(...) b(...) a(...) end end
    EconomyManager = { getBuyPrice = function(_, storeItem, configurations, saleItem)
        return saleItem ~= nil and saleItem.price or storeItem.price end }
    BuyVehicleData, ShopConfigScreen = nil, nil
    FSBaseMission = { update = function() end, delete = function() end }
    EqMain = { isActive = true }
    g_currentMission = { getFarmId = function() return 1 end }
    g_brandManager = { getBrandByIndex = function(_, index) return { name = index == 1 and "SPONSOR" or "RIVAL" } end }
    EqSponsorManager = { config = { discountMonths = 3 },
        contractsFor = function() return { { brand = "SPONSOR", purchase = 0.2, signedMonth = 0 } } end }
    EqCompetitionManager = { month = 5 }
    dofile("scripts/sponsors/EqSponsorDiscounts.lua")
    EqSponsorDiscounts.install(function(_, fn) return fn() end)
    local sponsorItem, rivalItem = { brandIndex = 1, price = 1000 }, { brandIndex = 2, price = 1000 }
    local economy = EconomyManager
    check("shop discount: a new sponsor machine is 20% off", economy.getBuyPrice(economy, sponsorItem) == 800)
    check("shop discount: a rival machine is full price", economy.getBuyPrice(economy, rivalItem) == 1000)
    check("shop discount: a used sponsor machine keeps its sale price", economy.getBuyPrice(economy, sponsorItem, nil, { price = 600 }) == 600)
    local function element(name, children) return { name = name, elements = children or {}, visible = false,
        setVisible = function(self, v) self.visible = v end } end
    local function cellWith()
        local text = element("priceTagText")
        text.setText = function(self, t) self.text = t end
        local box = element("priceTag", { text })
        return element("cell", { element("title"), box }), box, text
    end
    local frame = { displayItems = { sponsorItem, rivalItem } }
    local cell, box, text = cellWith()
    EqSponsorDiscounts.decorateTile(frame, 1, cell)
    check("shop tile: a sponsor machine gets a -20% badge", box.visible and text.text == "-20%")
    frame.displayItems[1] = rivalItem
    EqSponsorDiscounts.resetTile(cell)
    EqSponsorDiscounts.decorateTile(frame, 1, cell)
    check("shop tile: the reused tile loses it for a rival machine", not box.visible)
    frame.displayItems[1] = sponsorItem
    EqSponsorDiscounts.decorateTile(frame, 1, cell)
    EqSponsorDiscounts.resetTile(cell)
    box.visible, text.text = true, "-35%"   -- the game fills the reused tile with a used machine
    EqSponsorDiscounts.decorateTile(frame, 1, cell)
    check("shop tile: a reused tile shows a used machine's own badge", box.visible and text.text == "-35%")
    local used, usedBox, usedText = cellWith()
    usedBox.visible, usedText.text = true, "-35%"
    EqSponsorDiscounts.decorateTile({ displayItems = { sponsorItem } }, 1, used)
    check("shop tile: a used machine keeps the game's own badge", usedBox.visible and usedText.text == "-35%")
    check("shop discount: the buy screen share is 20% new, 0 used",
        EqSponsorDiscounts.shopShare(sponsorItem, nil) == 0.2 and EqSponsorDiscounts.shopShare(sponsorItem, { price = 600 }) == 0)
    EconomyManager, BuyVehicleData, ShopConfigScreen, FSBaseMission, EqMain, g_currentMission,
        g_brandManager, EqSponsorManager, EqCompetitionManager, Utils, Log = unpack(had, 1, 11)
end)()

-- CONSOLE: every command registered is also unregistered, and the dev tools are gone (1.0 trim).
;(function()
    local function source(path)
        local f = assert(io.open(path, "r")); local text = f:read("*a"); f:close(); return text
    end
    local console = source("scripts/console/EqConsole.lua")
    local listed = {}
    local list = console:match("EqConsole%.COMMANDS = (%b{})")
    for name in (list or ""):gmatch('"(eq%w+)"') do listed[name] = true end
    local registered, missing = 0, {}
    for name in console:gmatch('addConsoleCommand%("(eq%w+)"') do
        registered = registered + 1
        if not listed[name] then table.insert(missing, name) end
    end
    local count = 0
    for _ in pairs(listed) do count = count + 1 end
    check("console: every registered command is unregistered (" .. table.concat(missing, ", ") .. ")",
        registered > 0 and #missing == 0 and count == registered)
    local removed = { "eqProbe", "eqBreath", "eqJump", "eqDeliver", "eqExperience", "eqSponsorColours", "eqBootFit", "eqHatFit", "eqUvGrid" }
    local found = {}
    for _, path in ipairs({ "scripts/console/EqConsole.lua", "scripts/attire/EqAttire.lua", "scripts/training/EqFeedHooks.lua" }) do
        local text = source(path)
        for _, name in ipairs(removed) do
            if text:find('addConsoleCommand("' .. name .. '"', 1, true) then table.insert(found, name) end
        end
    end
    check("console: dev tuning commands stay out of 1.0 (" .. table.concat(found, ", ") .. ")", #found == 0)
    check("console: eqSpectators only shows, hides and counts", EqSpectators.console("pose", "x", "1") ~= nil
        and EqSpectators.EXPLORE == nil and EqSpectators.exploreStep == nil and EqSpectators.repose == nil)
end)()

-- Zzz status icon on the animal cards (EqListBadge): a tired horse gets it at the right end.
;(function()
    EqLog = EqLog or { info = function() end, debug = function() end }
    dofile("scripts/gui/EqListBadge.lua")
    check("listbadge: full riding bar is tired", EqListBadge.isTired({ riding = 100 }) and not EqListBadge.isTired({ riding = 99.9 })
        and not EqListBadge.isTired({}))
    local icons = EqListBadge.addStatusIcons({ { slice = "rlStatus.baby" } }, { eqTired = true })
    check("listbadge: Zzz goes after RLRM's icons", #icons == 2 and icons[2].slice == "eqMenu.zzz")
    check("listbadge: no Zzz for a rested horse", #EqListBadge.addStatusIcons({}, { eqTired = false }) == 0)
    local atlas = io.open("gui/eqMenuIcons.xml"):read("*a")
    check("listbadge: atlas has the zzz slice", atlas:find('id="zzz"', 1, true) ~= nil)
end)()

-- A horse RLRM already prices near its minimum isn't cut to a third of that (2026-12-23).
;(function()
    local ceilings = { dressage = 50, showJumping = 50, crossCountry = 50, raceShort = 50, raceLong = 50, stamina = 50, speed = 50, agility = 50, temperament = 50 }
    local trained = { stamina = 10, speed = 10, agility = 10, temperament = 10 }
    local cheap = EqDealer.price(510, 6200, ceilings, trained, 60)
    check("price: a near-worthless horse keeps RLRM's own price", math.abs(cheap - 510) < 1, tostring(cheap))
    check("price: a normal poor horse can still be discounted", EqDealer.price(4000, 6200, ceilings, trained, 60) < 4000)
end)()

-- Foals in the pen (EqFoalVisuals): foal config shape and the 0-6 month foal stage.
;(function()
    EqLog = EqLog or { info = function() end, debug = function() end, warning = function() end }
    string.startsWith = string.startsWith or function(s, p) return s:sub(1, #p) == p end
    dofile("scripts/training/EqFoalVisuals.lua")
    local cfg = io.open("data/foals/horseAnimals.xml"):read("*a")
    local _, animals = cfg:gsub("<animal ", "")
    check("foals: config has 8 adults and 8 foals", animals == 16)
    local _, base = cfg:gsub('filename="%$dataS/character/animals/domesticated/horse/horse.i3d"', "")
    check("foals: adults are the base horse", base == 8)
    local anim = io.open("data/foals/animation.xml"):read("*a")
    check("foals: no base clip names left", anim:find("Source\"", 1, true) == nil)

    local function system(config)
        local s = { subTypes = {}, nameToType = {} }
        local horse = { configFilename = config, animals = { "a1", "a2" }, subTypes = {} }
        for i = 1, 2 do
            s.subTypes[i] = { visuals = { { minAge = 0, visualAnimalIndex = i, image = "img" .. i,
                store = { imageFilename = "adult" .. i, canBeBought = true } } } }
            horse.subTypes[i] = i
        end
        s.nameToType.HORSE = horse
        s.loadAnimalConfig = function(_, t)
            for i = 1, 16 do t.animals[i] = "m" .. i end
            return true
        end
        return s, horse
    end
    local outerExists = fileExists
    fileExists = function() return true end
    local s, horse = system("dataS/character/animals/domesticated/horse/animals.xml")
    EqFoalVisuals.apply(s, "mod/")
    local v = s.subTypes[2].visuals
    check("foals: foal stage from 0, adult from 6 months by default", #v == 2 and v[1].minAge == 0 and v[1].visualAnimalIndex == 10
        and v[1].visualAnimal == "m10" and v[1].image == "img2" and v[2].minAge == 6 and v[2].visualAnimal == "m2")
    withMaturing("realistic", function()
        EqFoalVisuals.sync()
        check("foals: realistic maturing shows the foal until 1 year", v[2].minAge == 12 and s.subTypes[1].visuals[2].minAge == 12)
    end)
    EqFoalVisuals.sync()
    check("foals: foal has its own store table and icon", v[1].store ~= v[2].store and v[2].store.imageFilename == "adult2"
        and v[1].store.canBeBought == true and v[1].store.imageFilename == "mod/data/foals/icons/store_foal_pinto.dds")
    check("foals: horse type uses our config", horse.configFilename == "mod/data/foals/horseAnimals.xml")
    local s2, horse2 = system("mods/someMap/horse/animals.xml")
    EqFoalVisuals.apply(s2, "mod/")
    check("foals: a map's own horse config is left alone", #s2.subTypes[1].visuals == 1 and horse2.animals[1] == "a1")
    EqFoalVisuals.apply(s, "mod/")
    check("foals: applying twice adds no second foal stage", #s.subTypes[2].visuals == 2)

    -- The Horse Breeds pack: our foal in place of its reshaped adult (James, 2026-12-23).
    check("foals: the pack's config is recognised", EqFoalVisuals.isPackConfig("C:/x/mods/FS25_HorseBreedsRLRM/models/horse/animals.xml", 32)
        and not EqFoalVisuals.isPackConfig("C:/x/mods/FS25_HorseBreedsRLRM/models/horse/animals.xml", 24)
        and not EqFoalVisuals.isPackConfig("mods/someMap/horse/animals.xml", 32))
    check("foals: pack paths made whole", EqFoalVisuals.wholePath("horseStandard.i3d", "C:/m/hb/models/horse/") == "C:/m/hb/models/horse/horseStandard.i3d"
        and EqFoalVisuals.wholePath("$dataS/a.i3d", "x/") == "$dataS/a.i3d" and EqFoalVisuals.wholePath("C:/a.i3d", "x/") == "C:/a.i3d"
        and EqFoalVisuals.wholePath("sounds/b.wav", "/p/") == "/p/sounds/b.wav")
    local model = { filename = "f", variations = { "v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8" } }
    local linked = EqFoalVisuals.linkModel({ textureIndexes = { 5, 6 } }, model)
    check("foals: a breed's foal keeps only its coats", linked ~= model and #linked.variations == 2 and linked.variations[1] == "v5"
        and linked.filename == "f" and #model.variations == 8)
    local packSystem = { subTypes = {} }
    local packHorse = { animals = {}, subTypes = { 1, 2, 3 } }
    for i = 1, 41 do packHorse.animals[i] = { index = i, variations = { 1, 2, 3, 4, 5, 6, 7, 8 } } end
    packSystem.subTypes[1] = { name = "HORSE_GRAY", visuals = { { minAge = 0, visualAnimalIndex = 1, store = { imageFilename = "g", canBeBought = false } } } }
    packSystem.subTypes[2] = { name = "HORSE_SHIRE", visuals = {
        { minAge = 0, visualAnimalIndex = 16, textureIndexes = { 6, 5 }, store = { imageFilename = "nb" } },
        { minAge = 4, visualAnimalIndex = 20, textureIndexes = { 6, 5 }, store = { imageFilename = "fo" } },
        { minAge = 12, visualAnimalIndex = 24, textureIndexes = { 6, 5 } },
        { minAge = 24, visualAnimalIndex = 12, textureIndexes = { 6, 5 } } } }
    packSystem.subTypes[3] = { name = "JENNY_IRISH", visuals = { { minAge = 0, visualAnimalIndex = 25 }, { minAge = 24, visualAnimalIndex = 28 } } }
    local changed = EqFoalVisuals.redirectPack(packSystem, packHorse, "mod/", 6)
    local gray, shire, jenny = packSystem.subTypes[1].visuals, packSystem.subTypes[2].visuals, packSystem.subTypes[3].visuals
    check("foals: a plain-colour horse gets its coat's foal", changed == 2 and #gray == 2 and gray[1].visualAnimalIndex == 33
        and gray[2].minAge == 6 and gray[1].store.imageFilename == "mod/data/foals/icons/store_foal_grey.dds")
    check("foals: a pack breed's newborn and foal are ours in its coats", shire[1].visualAnimalIndex == 41 and shire[2].visualAnimalIndex == 41
        and #shire[1].visualAnimal.variations == 2 and shire[1].visualAnimal.variations[1] == 6
        and shire[1].store.imageFilename == "mod/data/foals/icons/store_foal_black.dds")
    check("foals: the pack's yearling starts at the riding age", shire[3].minAge == 6 and shire[3].visualAnimalIndex == 24 and shire[4].minAge == 24)
    check("foals: donkeys keep their own young", jenny[1].visualAnimalIndex == 25 and #jenny == 2)
    withMaturing("realistic", function()
        EqFoalVisuals.sync()
        check("foals: realistic maturing moves the pack's yearling to a year", shire[3].minAge == 12 and gray[2].minAge == 12)
    end)
    EqFoalVisuals.sync()

    -- The extended config, written from the pack's real file when it is around.
    local packFile = "/mnt/user-data/uploads/mods/FS25_HorseBreedsRLRM/models/horse/animals.xml"
    if io.open(packFile, "r") ~= nil then
        local written, savedTo = {}, nil
        local savedXMLFile = XMLFile
        XMLFile = { load = function(_, path)
            local base = TestXML.load(path)
            local file = {}
            function file:getString(key) if written[key] ~= nil then return written[key] end return base:getString(key) end
            function file:setString(key, v) written[key] = v end
            file.setInt, file.setBool, file.setFloat = file.setString, file.setString, file.setString
            function file:iterator(path2)
                local keys = {}
                base:iterate(path2, function(_, key) table.insert(keys, key) end)
                local i = 0
                return function() i = i + 1; if keys[i] then return i, keys[i] end end
            end
            function file:saveTo(p) savedTo = p; return true end
            function file:delete() end
            return file
        end }
        local ok = EqFoalVisuals.writePackConfig(packFile, "C:/mods/req/", "C:/settings/hb.xml")
        XMLFile = savedXMLFile
        local folder = "/mnt/user-data/uploads/mods/FS25_HorseBreedsRLRM/models/horse/"
        check("foals: extended config written", ok and savedTo == "C:/settings/hb.xml")
        check("foals: the pack's own models get whole paths", written["animalHusbandry.animals.animal(8).assets#filename"] == folder .. "horseStandard.i3d"
            and written["animalHusbandry.animals.animal(12).locomotion#filename"] == folder .. "locomotionStandardNewborn.xml"
            and written["animalHusbandry.animals.animal(0).assets#filename"] == "$dataS/character/animals/domesticated/horse/horse.i3d")
        check("foals: our foals follow its 32 models", written["animalHusbandry.animals.animal(32)#visualAnimalIndex"] == 33
            and written["animalHusbandry.animals.animal(40)#visualAnimalIndex"] == 41
            and written["animalHusbandry.animals.animal(40).assets.texture(7)#tileUIndex"] == 3
            and written["animalHusbandry.animals.animal(40).assets.texture(7)#tileVIndex"] == 1
            and written["animalHusbandry.animals.animal(32).assets.texture(1)#tileUIndex"] == nil
            and written["animalHusbandry.animals.animal(32).assets#filename"] == "C:/mods/req/data/foals/foal.i3d")
        local sampled = false
        for key, v in pairs(written) do
            if key:find("soundGroup", 1, true) and type(v) == "string" and v == folder .. "sounds/donkeyBray_01.wav" then sampled = true end
        end
        check("foals: the pack's sounds get whole paths", sampled)
    end

    -- Plain-colour horses off the dealer with the pack (James, 2026-12-23); donkeys and breeds stay.
    local dealerSystem = { subTypes = {
        { name = "HORSE_GRAY", visuals = { { store = { canBeBought = true } } } },
        { name = "HORSE_SHIRE", visuals = { { store = { canBeBought = true } } } },
        { name = "JENNY_IRISH", visuals = { { store = { canBeBought = true } } } } } }
    local hiddenKinds = EqBreedPack.hidePlain(dealerSystem, { subTypes = { 1, 2, 3 } }, { subTypes = { HORSE_SHIRE = "heavy" }, breedOf = { HORSE_SHIRE = "SHIRE" } })
    check("breed pack: plain-colour horses are no longer sold", hiddenKinds == 1 and not dealerSystem.subTypes[1].visuals[1].store.canBeBought
        and dealerSystem.subTypes[2].visuals[1].store.canBeBought and dealerSystem.subTypes[3].visuals[1].store.canBeBought)

    -- RLRM sources after us and overwrites AnimalSystem.loadMapData without calling the original,
    -- so the hook goes in at activation, on top of RLRM's version.
    local savedAS, savedUtils, savedExists = AnimalSystem, Utils, fileExists
    local rlrmRan = false
    AnimalSystem = { loadMapData = function() end }
    Utils = Utils or {}
    local savedAppended = Utils.appendedFunction
    Utils.appendedFunction = function(a, b) return function(...) a(...); b(...) end end
    fileExists = function() return true end
    AnimalSystem.loadMapData = function() rlrmRan = true end -- RLRM's overwrite, already in place
    local s3 = system("dataS/character/animals/domesticated/horse/animals.xml")
    EqFoalVisuals.installed = false
    EqFoalVisuals.install(function(_, fn) fn() end, "mod/")
    EqFoalVisuals.install(function(_, fn) fn() end, "mod/")
    AnimalSystem.loadMapData(s3)
    check("foals: hook runs after RLRM's loadMapData, once", rlrmRan and #s3.subTypes[1].visuals == 2)
    AnimalSystem, fileExists = savedAS, outerExists
    Utils.appendedFunction = savedAppended
    if savedUtils == nil then Utils = nil end
    local main = io.open("scripts/main.lua"):read("*a")
    local activateAt = main:find("function EqMain.activate", 1, true)
    local installAt = main:find("EqFoalVisuals.install", 1, true)
    check("foals: hook installed from EqMain.activate, not at source time",
        activateAt ~= nil and installAt ~= nil and installAt > activateAt and installAt < main:find("Realistic Equestrian by %s active", 1, true))
end)()

-- Foals: no riding under 1 year
;(function()
    local function horse(age) return { age = age, isHorse = function() return true end } end
    withMaturing("realistic", function()
        check("11 months too young to ride", EqFoals.isTooYoungToRide(horse(11)))
        check("12 months can be ridden", not EqFoals.isTooYoungToRide(horse(12)))
    end)
    check("accelerated by default: 6 months can be ridden", EqFoals.maturing() == "accelerated"
        and EqFoals.isTooYoungToRide(horse(5)) and not EqFoals.isTooYoungToRide(horse(6)))
    check("age from getAge", EqFoals.isTooYoungToRide({ isHorse = function() return true end, getAge = function() return 3 end }))
    check("a calf is not a foal", not EqFoals.isTooYoungToRide({ age = 1, isHorse = function() return false end })
        and not EqFoals.isTooYoungToRide(nil))

end)()

-- EqLog.guard works without coroutine: FS25 leaves it out of the mod environment, and a nil
-- coroutine stopped main.lua at its first hook in 1.0.0.1/1.0.0.2 (the mod never switched on).
;(function()
    local saved, savedLog = coroutine, EqLog
    coroutine = nil
    EqLog = nil
    dofile("scripts/core/EqLog.lua")
    EqLog.info, EqLog.warning, EqLog.error, EqLog.debug = function() end, function() end, function() end, function() end
    local ok, value = EqLog.guard("no coroutine", function() return 7 end)
    local bad = EqLog.guard("no coroutine error", function() error("boom") end)
    coroutine = saved
    EqLog = savedLog
    check("eqlog: guard runs without coroutine", ok == true and value == 7 and bad == false)
end)()


-- DEALER HORSE STOCK (EqDealerStock, James 2026-11-23): 0 to 3 of each colour and gender a
-- month, at least 12 in all, and a full kind is hidden from RLRM's pick.
;(function()
    local kinds = {}
    for _, colour in ipairs({ "GRAY", "PINTO", "PALOMINO", "CHESTNUT", "BAY", "BLACK", "SEAL_BROWN", "DUN" }) do
        table.insert(kinds, "HORSE_" .. colour)
        table.insert(kinds, "STALLION_" .. colour)
    end

    local inRange, minOk, sumAll, empties, months = true, true, 0, 0, 400
    for m = 1, months do
        local shelves = EqDealerStock.rollShelves(kinds, "2026:" .. m)
        local total = 0
        for _, name in ipairs(kinds) do
            local n = shelves[name]
            if n == nil or n < 0 or n > 3 or n ~= math.floor(n) then inRange = false end
            total = total + (n or 0)
            if n == 0 then empties = empties + 1 end
        end
        if total < 12 then minOk = false end
        sumAll = sumAll + total
    end
    check("dealer shelves are 0 to 3 each", inRange)
    check("dealer shelves add up to at least 12", minOk)
    local mean = sumAll / months
    check("dealer stock averages about 24 horses", mean > 21 and mean < 27, tostring(mean))
    check("some kinds are sold out", empties > months, tostring(empties))

    local a, b = EqDealerStock.rollShelves(kinds, "5:3"), EqDealerStock.rollShelves(kinds, "5:3")
    local reversed = {}
    for i = #kinds, 1, -1 do table.insert(reversed, kinds[i]) end
    local c = EqDealerStock.rollShelves(reversed, "5:3")
    local same = true
    for _, name in ipairs(kinds) do
        if a[name] ~= b[name] or a[name] ~= c[name] then same = false end
    end
    check("dealer shelves are the same for the same month, whatever the order", same)

    local zeroes = EqDealerStock.rollShelves({ "A", "B", "C", "D", "E" }, "x", 3, 12)
    local zTotal = 0
    for _, n in pairs(zeroes) do zTotal = zTotal + n end
    check("dealer minimum tops up when the rolls fall short", zTotal == 12, tostring(zTotal))
    local tiny = EqDealerStock.rollShelves({ "A", "B" }, "x", 3, 12)
    check("dealer minimum stops at every shelf full", tiny.A == 3 and tiny.B == 3)

    local kindOf = function(animal) return animal.kind end
    local listing = function(kind) return { kind = kind, sale = { day = 1 } } end
    local shelf = { listing("A"), listing("B"), listing("A"), { kind = "A" }, listing("A"), listing("C") }
    local excess = EqDealerStock.excess(shelf, { A = 1, B = 0 }, kindOf)
    check("dealer trim drops the newest over the shelf and leaves unknown kinds",
        #excess == 3 and excess[1] == 2 and excess[2] == 3 and excess[3] == 5, table.concat(excess, ","))
    local counts = EqDealerStock.countKinds(shelf, kindOf)
    check("dealer counts only listings", counts.A == 3 and counts.B == 1 and counts.C == 1)

    -- createHorse with a stand-in animal system: full kinds are hidden for the call only.
    local savedType, savedMission = AnimalType, g_currentMission
    AnimalType = { HORSE = 7 }
    g_currentMission = { environment = { currentYear = 3, currentPeriod = 2 } }
    local subTypes = {}
    local function addSub(index, name)
        subTypes[index] = { name = name, visuals = { { store = { canBeBought = true } }, { store = { canBeBought = false } } } }
    end
    addSub(1, "A"); addSub(2, "B"); addSub(3, "C")
    local system = {
        animals = { [7] = {} },
        getTypeByIndex = function(_, i) return i == 7 and { subTypes = { 1, 2, 3 } } or nil end,
        getSubTypeByIndex = function(_, i) return subTypes[i] end,
    }
    EqDealerStock.cache = { key = "3:2", shelves = { A = 1, B = 0, C = 2 } }
    local seen = {}
    local original = function(self, typeIndex)
        local open = {}
        for i = 1, 3 do
            if subTypes[i].visuals[1].store.canBeBought then table.insert(open, i) end
        end
        seen = open
        return { subTypeIndex = open[1], sale = { day = 1 } }
    end
    local horse = EqDealerStock.createHorse(original, system, 7)
    check("dealer hides a sold-out kind", #seen == 2 and seen[1] == 1 and seen[2] == 3 and horse.subTypeIndex == 1)
    table.insert(system.animals[7], horse)
    horse = EqDealerStock.createHorse(original, system, 7)
    check("dealer hides a kind once its shelf is full", #seen == 1 and seen[1] == 3 and horse.subTypeIndex == 3)
    check("dealer puts the hidden kinds back", subTypes[1].visuals[1].store.canBeBought and subTypes[2].visuals[1].store.canBeBought
        and not subTypes[1].visuals[2].store.canBeBought)
    table.insert(system.animals[7], horse)
    table.insert(system.animals[7], { subTypeIndex = 3, sale = { day = 1 } })
    local called = false
    local none = EqDealerStock.createHorse(function() called = true end, system, 7)
    check("dealer adds nothing when every shelf is full", none == nil and not called
        and subTypes[1].visuals[1].store.canBeBought and subTypes[2].visuals[1].store.canBeBought)
    local failed = pcall(EqDealerStock.createHorse, function() error("boom") end,
        { animals = { [7] = {} }, getTypeByIndex = system.getTypeByIndex, getSubTypeByIndex = system.getSubTypeByIndex }, 7)
    check("dealer puts the hidden kinds back after an error", not failed and subTypes[2].visuals[1].store.canBeBought)

    AnimalType, g_currentMission = savedType, savedMission
    EqDealerStock.cache = nil
end)()

-- Without Realistic Livestock: our own horse ids, our own message log and plain breeding.
;(function()
    EqBase.known, EqBase.highest = {}, 0
    check("base: id numbers parse", EqBase.idNumber("EQ-12") == 12 and EqBase.idNumber("GB 1 42") == nil
        and EqBase.idNumber(nil) == nil)
    local records = { ["EQ-3"] = { name = "Star" }, ["EQ-7"] = { name = "Bramble" }, ["GB 1 4"] = { name = "Old" } }
    local id = EqBase.newId(records)
    check("base: a new id follows the highest saved one", id == "EQ-8")
    check("base: new ids never repeat", EqBase.newId(records) == "EQ-9")
    EqBase.remember("EQ-40")
    check("base: a remembered id raises the counter", EqBase.newId(records) == "EQ-41")
    check("base: a lost id is matched by name", EqBase.matchByName("Star", records, {}) == "EQ-3")
    check("base: a name carried by another horse is not matched", EqBase.matchByName("Star", records, { ["EQ-3"] = true }) == nil)
    records["EQ-20"] = { name = "Star" }
    check("base: two horses with one name are not guessed", EqBase.matchByName("Star", records, {}) == nil)
    check("base: no name, no match", EqBase.matchByName(nil, records, {}) == nil)
    EqBase.known, EqBase.highest = {}, 0

    local savedMission, savedFSBase = g_currentMission, FSBaseMission
    local shown = {}
    FSBaseMission = { INGAME_NOTIFICATION_OK = "ok", INGAME_NOTIFICATION_INFO = "info", INGAME_NOTIFICATION_CRITICAL = "critical" }
    g_currentMission = { getIsServer = function() return true end, getFarmId = function() return 1 end,
        environment = { currentMonotonicDay = 5, currentPeriod = 2, currentDayInPeriod = 1, currentYear = 1 },
        addIngameNotification = function(_, kind, text) table.insert(shown, { kind = kind, text = text }) end }
    local wasOwn, wasInstalled, wasLines = EqMessages.ownLog, EqMessages.isInstalled, EqMessages.lines
    EqMessages.installOwn()
    EqMessages.post(1, "EQ_PLACED", "Star won.", nil, "EQ-3")
    EqMessages.post(2, "EQ_INJURED", "Other farm's horse.", nil)
    EqMessages.post(1, "NOT_OURS", "x", nil)
    local mine = EqMessages.linesFor(1)
    check("base: our own log keeps a farm's lines", #mine == 1 and mine[1].text == "Star won." and mine[1].horseId == "EQ-3"
        and mine[1].day == 5 and mine[1].year == 1)
    check("base: only the local farm gets a notification", #shown == 1 and shown[1].kind == "ok")
    EqMessages.post(1, "EQ_INJURED", "Star was hurt.", nil)
    check("base: newest line first", EqMessages.linesFor(1)[1].text == "Star was hurt." and shown[2].kind == "critical")

    local store = {}
    local xml = {
        setInt = function(_, k, v) store[k] = v end, setString = function(_, k, v) store[k] = v end,
        hasProperty = function(_, k) for key in pairs(store) do if key:sub(1, #k) == k then return true end end return false end,
        getString = function(_, k, d) local v = store[k]; if v == nil then return d end return v end,
        getInt = function(_, k, d) local v = store[k]; if v == nil then return d end return v end,
    }
    EqMessages.saveToXMLFile(xml, "m")
    EqMessages.loadFromXMLFile(xml, "m")
    local loaded = EqMessages.linesFor(1)
    check("base: the log saves and loads", #EqMessages.lines == 3 and #loaded == 2 and loaded[2].horseId == "EQ-3"
        and loaded[1].period == 2)
    for i = 1, EqMessages.MAX_LINES + 5 do EqMessages.addOwn(1, "EQ_FINISHED", "line " .. i) end
    check("base: the log keeps its newest lines", #EqMessages.lines == EqMessages.MAX_LINES
        and EqMessages.lines[#EqMessages.lines].text == "line " .. (EqMessages.MAX_LINES + 5))
    EqMessages.ownLog, EqMessages.isInstalled, EqMessages.lines = wasOwn, wasInstalled, wasLines
    g_currentMission, FSBaseMission = savedMission, savedFSBase

    local breed = EqRegistry.plainBreeder(EqRandom.new("foal"))
    local inRange, total, n = true, 0, 400
    for _ = 1, n do
        local child = breed(1.2, 1.4, { min_val = 0.25, max_val = 1.75 })
        if child < 0.25 or child > 1.75 then inRange = false end
        total = total + child
    end
    check("base: plain breeding stays in range", inRange)
    check("base: plain breeding centres on the parents", math.abs(total / n - 1.3) < 0.05)
    check("base: plain breeding is the same on every machine",
        EqRegistry.plainBreeder(EqRandom.new("x"))(1, 1, {}) == EqRegistry.plainBreeder(EqRandom.new("x"))(1, 1, {}))
end)()

-- Horse ages read as years and months (James, 2026-11-22), in each language's own words.
;(function()
    local savedI18n = g_i18n
    local function load(lang)
        local texts = {}
        local xml = io.open("translations/translation_" .. lang .. ".xml"):read("*a")
        for name, text in xml:gmatch('<text name="([^"]+)" text="([^"]*)"/>') do
            texts[name] = text:gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&")
        end
        g_i18n = { getText = function(_, key) return texts[key] or ("Missing " .. key) end }
    end
    load("en")
    check("age: months under a year", EqAge.long(8) == "8 months" and EqAge.long(1) == "1 month" and EqAge.long(0) == "0 months")
    check("age: years and months", EqAge.long(40) == "3 years, 4 months", EqAge.long(40))
    check("age: one year, one month", EqAge.long(13) == "1 year, 1 month", EqAge.long(13))
    check("age: a birthday is years only", EqAge.long(36) == "3 years" and EqAge.long(12) == "1 year")
    check("age: short forms", EqAge.short(40) == "3y 4m" and EqAge.short(36) == "3y" and EqAge.short(8) == "8m",
        EqAge.short(40) .. " / " .. EqAge.short(36) .. " / " .. EqAge.short(8))
    check("age: fractions and nil round down to whole months", EqAge.long(40.9) == "3 years, 4 months" and EqAge.long(nil) == "0 months")
    check("age: whole-year event range", EqAge.range(24, 35) == "ages 2 to 3 years", EqAge.range(24, 35))
    check("age: open-ended event range", EqAge.range(36, 0) == "from 3 years", EqAge.range(36, 0))
    check("age: uneven event range", EqAge.range(18, 30) == "ages 1 year, 6 months to 2 years, 6 months", EqAge.range(18, 30))
    check("age: few form for 2-4 years", EqAge.yearsKey(2) == "eq_age_yearsFew" and EqAge.yearsKey(4) == "eq_age_yearsFew"
        and EqAge.yearsKey(5) == "eq_age_years" and EqAge.yearsKey(12) == "eq_age_years" and EqAge.yearsKey(22) == "eq_age_yearsFew"
        and EqAge.yearsKey(1) == "eq_age_year")
    load("pl")
    check("age: Polish years", EqAge.long(24) == "2 lata" and EqAge.long(60) == "5 lat", EqAge.long(24) .. " / " .. EqAge.long(60))
    load("de")
    check("age: German", EqAge.long(40) == "3 Jahre, 4 Monate" and EqAge.short(40) == "3 J. 4 M.", EqAge.long(40))
    for _, lang in ipairs({ "en", "de", "fr", "es", "br", "pt", "ru", "pl", "it", "nl", "cz", "jp", "cs", "ct", "uk" }) do
        load(lang)
        local all = EqAge.long(40) .. EqAge.long(26) .. EqAge.long(1) .. EqAge.short(40) .. EqAge.short(5) .. EqAge.short(24)
            .. EqAge.range(24, 35) .. EqAge.range(36, 0) .. EqAge.range(18, 30)
        check("age: " .. lang .. " texts all resolve", not all:find("Missing") and not all:find("%%"), all)
    end

    local horseAnimal = { age = 40, isHorse = function() return true end }
    local cow = { age = 40, isHorse = function() return false end }
    load("en")
    g_i18n.getText = (function(get) return function(self, key) if key == "ui_age" then return "Age" end return get(self, key) end end)(g_i18n.getText)
    local rows = { { title = "Age", valueText = "40 months" }, { title = "Health", valueText = "90%" } }
    EqAge.relabelRows(rows, horseAnimal, "valueText")
    check("age: a horse's Age row is rewritten", rows[1].valueText == "3 years, 4 months" and rows[2].valueText == "90%")
    local cowRows = { { title = "Age", value = "40 months" } }
    EqAge.relabelRows(cowRows, cow, "value")
    check("age: other animals keep months", cowRows[1].value == "40 months")
    g_i18n = savedI18n
end)()


-- Breeds (Horse Breeds pack support, 2026-12-23)
;(function()
    -- Donkeys are horses to the game but not to us; every RLRM horse still is.
    local savedMission, savedType = g_currentMission, AnimalType
    AnimalType = AnimalType or { HORSE = 7 }
    local horseType = AnimalType.HORSE
    local subTypes = {
        { name = "HORSE_BAY", typeIndex = horseType, rideableFilename = "horse.xml" },
        { name = "HORSE_THOROUGHBRED", typeIndex = horseType, rideableFilename = "horseStandard.xml", breed = "THOROUGHBRED" },
        { name = "JENNY_IRISH", typeIndex = horseType, breed = "IRISH_DONKEY" },
        { name = "STALLION_CLYDESDALE", typeIndex = horseType, rideableFilename = "horseHeavy.xml", breed = "CLYDESDALE" },
    }
    g_currentMission = { animalSystem = { subTypes = subTypes, getSubTypeByIndex = function(_, i) return subTypes[i] end } }
    EqBreeds.rideableKnown = nil
    local function animal(i) return { subTypeIndex = i, isHorse = function() return true end, getSubType = function() return subTypes[i] end } end
    check("breeds: an RLRM horse is a horse", EqBreeds.isHorse(animal(1)))
    check("breeds: a breed pack horse is a horse", EqBreeds.isHorse(animal(2)))
    check("breeds: a donkey (no ridden horse) is not", not EqBreeds.isHorse(animal(3)))
    check("breeds: a cow is not", not EqBreeds.isHorse({ isHorse = function() return false end }))
    check("breeds: a base cluster without subtype still counts", EqBreeds.isHorse({ isHorse = function() return true end }))
    check("breeds: breed read from the subtype", EqBreeds.breedOf(animal(2)) == "THOROUGHBRED" and EqBreeds.breedOf(animal(1)) == nil)
    HorseBreedsData = { subTypes = { STALLION_CLYDESDALE = "heavy" } }
    check("breeds: size from the Horse Breeds pack", EqBreeds.sizeOf(animal(4)) == "heavy" and EqBreeds.sizeOf(animal(1)) == "standard")
    HorseBreedsData = nil
    g_currentMission, AnimalType = savedMission, savedType
    EqBreeds.rideableKnown = nil

    -- Rolled genes sit around the breed's means; an average breed rolls exactly as before.
    local function averageGenes(breed, n)
        local sums = { stamina = 0, speed = 0, agility = 0, temperament = 0 }
        for i = 1, n do
            local genes = EqStats.rollGenes(EqRandom.new("breed test " .. i), EqBreeds.means(breed))
            for k in pairs(sums) do sums[k] = sums[k] + genes[k] / n end
        end
        return sums
    end
    local tb, shire, plain = averageGenes("THOROUGHBRED", 400), averageGenes("SHIRE", 400), averageGenes(nil, 400)
    check("breeds: Thoroughbreds roll fast", tb.speed > 1.3 and tb.temperament < 0.85, string.format("%.2f %.2f", tb.speed, tb.temperament))
    check("breeds: Shires are slow, calm stayers", shire.speed < 0.6 and shire.agility < 0.6 and shire.stamina > 1.35 and shire.temperament > 1.3)
    check("breeds: average horses unchanged", math.abs(plain.speed - 1) < 0.05)
    local a1, b1 = EqStats.rollGenes(EqRandom.new("same"))
    local a2, b2 = EqStats.rollGenes(EqRandom.new("same"), nil)
    check("breeds: no breed rolls the same genes as before", a1.speed == a2.speed and b1 == b2)

    -- A record remembers its breed and rolls by it; foals regress to their breed.
    local record = EqRegistry.rollRecord("XX 1 99", 48, nil, false, "EQ_ZANGERSHEIDE")
    check("breeds: record keeps its breed", record.breed == "EQ_ZANGERSHEIDE")
    local warm = EqStats.computeCeilings({ stamina = 1.1, speed = 1.2, agility = 1.6, temperament = 1.15 }, 1.6)
    check("breeds: a typical Zangersheide jumps in the 90s", warm.agility > 90, string.format("%.1f", warm.agility))
    local mean = EqBreeds.blend("SHIRE", "THOROUGHBRED")
    check("breeds: a cross regresses to the middle", math.abs(mean.speed - 0.9) < 1e-9 and math.abs(mean.budget - 0.85) < 1e-9)
    check("breeds: a cross varies like any horse, a pure breed less",
        mean.spread == 1 and EqBreeds.blend("SHIRE", "SHIRE").spread == EqBreeds.PURE_SPREAD and EqBreeds.means("SHIRE").spread == EqBreeds.PURE_SPREAD)

    -- James, 2026-12-23: a maxed-out Shire or Haflinger can't place well at the top, from its
    -- numbers alone. Fully trained, even the best in 1000 rolled heavies rates below a
    -- championship's rivals (80-97), before experience and form (+8 each at most).
    local function topRating(breed, weights)
        local rng, ratings = EqRandom.new(99), {}
        for i = 1, 4000 do
            local genes, budgetGene = EqStats.rollGenes(rng, EqBreeds.means(breed))
            local c = EqStats.computeCeilings(genes, budgetGene)
            local total, sum = 0, 0
            for key, w in pairs(weights) do total = total + w * c[key]; sum = sum + w end
            ratings[i] = total / sum
        end
        table.sort(ratings)
        return ratings[math.floor(#ratings * 0.999)]
    end
    local jumping, race = { speed = 1, agility = 3, temperament = 2 }, { stamina = 2, speed = 3 }
    for _, breed in ipairs({ "SHIRE", "CLYDESDALE", "PERCHERON" }) do
        local sj, rc = topRating(breed, jumping), topRating(breed, race)
        check("breeds: the best of 1000 " .. breed .. "s rates under 73 jumping, 77 racing", sj < 73 and rc < 77,
            string.format("jumping %.1f, race %.1f", sj, rc))
    end
    for _, breed in ipairs({ "HAFLINGER", "IRISH_COB" }) do
        local rc = topRating(breed, race)
        check("breeds: a top " .. breed .. " is no racehorse", rc < 77, string.format("race %.1f", rc))
    end
    -- Our own breeds join the Horse Breeds pack's tables, and only on the layout they were made for.
    local horseType = { animals = {} }
    for i = 1, 32 do horseType.animals[i] = {} end
    local packData = { subTypes = { HORSE_IRISH_SPORT_HORSE = "standard" },
        breedOf = { HORSE_IRISH_SPORT_HORSE = "IRISH_SPORT_HORSE", HORSE_QUARTER_HORSE = "QUARTER_HORSE" } }
    check("breed pack: fits the pack's layout", EqBreedPack.layoutOk(horseType, packData))
    check("breed pack: an older pack with 12 models is refused", not EqBreedPack.layoutOk({ animals = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 } }, packData))
    check("breed pack: no pack tables, refused", not EqBreedPack.layoutOk(horseType, nil))
    EqBreedPack.joinPack(packData, { HORSE_EQ_HANOVERIAN = true, STALLION_EQ_HANOVERIAN = true, HORSE_EQ_STOCK_HORSE = true })
    check("breed pack: a Hanoverian borrows the Sport Horse look",
        packData.breedOf.STALLION_EQ_HANOVERIAN == "IRISH_SPORT_HORSE" and packData.subTypes.HORSE_EQ_HANOVERIAN == "standard")
    check("breed pack: a Stock Horse is small and looks like a Quarter Horse",
        packData.breedOf.HORSE_EQ_STOCK_HORSE == "QUARTER_HORSE" and EqBreeds.ownSizes.HORSE_EQ_STOCK_HORSE == "small")
    check("breed pack: a subtype that didn't load stays out", packData.breedOf.HORSE_EQ_TRAKEHNER == nil)
    for name in pairs(EqBreedPack.BREEDS) do
        check("breed pack: " .. name .. " has gene means", EqBreeds.means(name) ~= nil)
    end
    local en = io.open("translations/translation_en.xml"):read("*a")
    for _, key in ipairs(EqBreedPack.textKeys()) do
        check("breed pack: English has " .. key, en:find('name="' .. key .. '"', 1, true) ~= nil)
    end
    local animalsXml = io.open("data/breeds/animals.xml"):read("*a")
    local fillXml = io.open("data/breeds/fillTypes.xml"):read("*a")
    for name in pairs(EqBreedPack.BREEDS) do
        for _, prefix in ipairs(EqBreedPack.PREFIXES) do
            check("breed pack: " .. prefix .. name .. " is a subtype with a fill type",
                animalsXml:find('subType="' .. prefix .. name .. '"', 1, true) ~= nil and fillXml:find('name="' .. prefix .. name .. '"', 1, true) ~= nil)
        end
    end

    check("breeds: the best Thoroughbreds outrace the best Shires by 12+", topRating("THOROUGHBRED", race) > topRating("SHIRE", race) + 12)
    check("breeds: two plain parents blend to nothing", EqBreeds.blend(nil, nil) == nil)
    check("breeds: regress toward a breed mean", math.abs(EqStats.regress(1.6, 1.5) - (1.5 + EqConstants.REGRESSION * 0.1)) < 1e-9)
    local sumSpeed = 0
    for i = 1, 200 do
        local genes = EqStats.breedGenes({ genes = { speed = 1.4 }, budgetGene = 1 }, { genes = { speed = 1.4 }, budgetGene = 1 },
            EqRegistry.plainBreeder(EqRandom.new("foal " .. i)), 0.15, EqBreeds.means("THOROUGHBRED"))
        sumSpeed = sumSpeed + genes.speed / 200
    end
    check("breeds: Thoroughbred lines keep their speed", sumSpeed > 1.35, string.format("%.2f", sumSpeed))

    -- The dealer: stats set the price, a fancy breed's name adds a little.
    check("breeds: no name premium for plain horses", EqBreeds.brandFactor(nil) == 1 and EqBreeds.brandFactor("SHIRE") == 1)
    check("breeds: warmbloods carry a name premium", EqBreeds.brandFactor("EQ_HANOVERIAN") > EqBreeds.brandFactor("THOROUGHBRED"))

    -- Priced on the best event type: tanks are not champions, warmbloods are dear.
    local function typicalScore(breed)
        local m = EqBreeds.means(breed)
        local genes = { stamina = m.stamina, speed = m.speed, agility = m.agility, temperament = m.temperament }
        return EqDealer.talentScore(EqStats.computeCeilings(genes, m.budget or 1))
    end
    check("breeds: a typical Hanoverian outscores a typical Shire", typicalScore("EQ_HANOVERIAN") > typicalScore("SHIRE") + 8)
    check("breeds: an even horse scores 70 + shift", math.abs(EqDealer.talentScore({ stamina = 70, speed = 70, agility = 70, temperament = 70 }) - 71.5) < 1e-9)

    -- Riding by size.
    local std, heavy, pony = EqTraining.handling(50, 50, 50), EqTraining.handling(50, 50, 50, "heavy"), EqTraining.handling(50, 50, 50, "pony")
    check("breeds: heavy horses are slower and turn slower", heavy.speed < std.speed and heavy.turn < std.turn and heavy.acceleration < std.acceleration and heavy.jump == std.jump)
    check("breeds: ponies jump lower", pony.jump < std.jump and pony.speed == std.speed)
    check("breeds: small horses jump a little lower", EqTraining.handling(50, 50, 50, "small").jump > pony.jump)

    -- Dealer shelves shrink with many kinds.
    check("breeds: 16 kinds keep 3 each", EqDealerStock.maxEach(16) == 3)
    check("breeds: 52 kinds get 1 each", EqDealerStock.maxEach(52) == 1)
    local kinds = {}
    for i = 1, 52 do table.insert(kinds, "K" .. i) end
    local shelves, total = EqDealerStock.rollShelves(kinds, "2:3"), 0
    for _, n in pairs(shelves) do total = total + n end
    check("breeds: a 52-kind dealer stays modest", total >= EqConstants.DEALER_SHELF_MIN_TOTAL and total <= 52, tostring(total))
    local elite, eliteKinds = {}, {}
    for i = 1, 11 do elite["W" .. i] = true; table.insert(kinds, "W" .. i) end
    local function stock(broker)
        local all, warm = 0, 0
        for month = 1, 60 do
            local shelves = EqDealerStock.rollShelves(kinds, "1:" .. month, nil, nil, broker, elite)
            for name, n in pairs(shelves) do all = all + n; if elite[name] then warm = warm + n end end
        end
        return all / 60, warm / 60
    end
    local plainAll, plainWarm = stock(0)
    local brokerAll, brokerWarm = stock(1)
    check("breeds: a broker brings more horses", brokerAll > plainAll + 8, string.format("%.1f vs %.1f", brokerAll, plainAll))
    check("breeds: a broker brings the warmbloods", brokerWarm > 2.5 * plainWarm, string.format("%.1f vs %.1f", brokerWarm, plainWarm))
    local prospects = { [0] = 0, [1] = 0 }
    for _, broker in ipairs({ 0, 1 }) do
        for i = 1, 2000 do
            local genes = { stamina = 1, speed = 1, agility = 1, temperament = 1 }
            local _, prospect = EqDealer.maybeProspect(genes, 1, EqRandom.new("p" .. i), broker)
            if prospect then prospects[broker] = prospects[broker] + 1 end
        end
    end
    check("breeds: a broker finds more prospects", prospects[1] > 2 * prospects[0], prospects[0] .. " vs " .. prospects[1])
end)()

-- RLRM 1.5's pooled-row details pane: our Skills band, the status row, a full riding bar, Meat Quality.
;(function()
    local savedDisplay = EqInfoDisplay
    dofile("scripts/gui/EqInfoDisplay.lua")
    check("display: helpers EqPane uses are exported", type(EqInfoDisplay.statusText) == "function"
        and type(EqInfoDisplay.isRidingFull) == "function" and type(EqInfoDisplay.statTitle) == "function"
        and type(EqInfoDisplay.recentGains) == "function" and type(EqInfoDisplay.isUnvetted) == "function"
        and type(EqInfoDisplay.skillValue) == "function" and type(EqInfoDisplay.potentialText) == "function")
    EqInfoDisplay = savedDisplay
end)()
;(function()
    local saved = { g_i18n = g_i18n, EqInfoDisplay = EqInfoDisplay, EqPane = EqPane, isHorse = EqBreeds.isHorse,
        getOrCreate = EqRegistry.getOrCreate, specialty = EqCompetitionManager and EqCompetitionManager.specialtyText,
        env = EqRLRM.env, Utils = Utils }
    g_i18n = { getText = function(_, key) return ({ eq_ui_ridingFullValue = "%s - full",
        ui_horseDailyRiding = "Daily riding", eq_status_title = "Competition" })[key] or key end }
    EqInfoDisplay = { MEAT_LABEL_KEY = "rl_ui_meat", hideMeatQuality = true, STAT_COLOR = {}, NO_ROLE_COLOR = { 0.6, 0.6, 0.6, 1 },
        statTitle = function(stat) return "T:" .. stat end, recentGains = function() return {} end,
        isUnvetted = function() return false end, potentialText = function(c) return "P" .. tostring(c) end,
        skillValue = function(v) return "S" .. tostring(v), { 1, 1, 1, 1 } end, skillColor = function() return { 1, 1, 1, 1 } end,
        statusText = function(record) return record.eqTestStatus end,
        isRidingFull = function(animal) return (animal.riding or 0) >= 100 end }
    EqCompetitionManager = EqCompetitionManager or {}
    EqCompetitionManager.specialtyText = function() return "Dressage" end
    dofile("scripts/gui/EqPane.lua")

    local record = EqHorseRecord.new("DE 1 77")
    record.trained = { stamina = 10, speed = 20, agility = 30, temperament = 40 }
    record.eqTestStatus = "Injured, 2 month(s)"
    EqBreeds.isHorse = function(animal) return animal ~= nil and animal.horse == true end
    EqRegistry.getOrCreate = function(animal) return animal.horse and record or nil end
    local horse, cow = { horse = true, riding = 100 }, { horse = false }

    local condition, production = {}, { { label = "Daily riding", valueText = "100 %" }, { label = "Fitness", valueText = "80 %" } }
    EqPane.addPaneRows(horse, condition, production)
    check("pane: status row in Condition", #condition == 1 and condition[1].valueText == "Injured, 2 month(s)"
        and condition[1].levelRule == EqPane.ALERT_RULE and condition[1].levelValue == 0)
    check("pane: full riding bar reads full, in the alert level", production[1].valueText == "100 % - full"
        and production[1].levelRule == EqPane.ALERT_RULE and production[2].levelRule == nil)
    local cowCondition = {}
    EqPane.addPaneRows(cow, cowCondition, {})
    check("pane: nothing added for other animals", #cowCondition == 0)

    local facts = { geneticsRows = { { labelKey = "rl_ui_health" }, { labelKey = "rl_ui_meat" } } }
    EqPane.filterFacts(horse, facts)
    check("pane: Meat Quality left out for a horse", #facts.geneticsRows == 1 and facts.geneticsRows[1].labelKey == "rl_ui_health")
    local cowFacts = { geneticsRows = { { labelKey = "rl_ui_meat" } } }
    EqPane.filterFacts(cow, cowFacts)
    check("pane: Meat Quality kept for other animals", #cowFacts.geneticsRows == 1)

    -- Fake GUI elements: a pool row of six texts in a layout.
    local function text()
        local t = { visible = true, text = "" }
        function t:setVisible(v) self.visible = v end
        function t:setText(v) self.text = v end
        function t:setTextColor(...) self.color = { ... } end
        return t
    end
    local layout = { elements = {}, invalidations = 0 }
    function layout:invalidateLayout() self.invalidations = self.invalidations + 1 end
    local function poolRow()
        local row = { visible = true, parent = layout, elements = { text(), text(), text(), text(), text(), text() } }
        function row:setVisible(v) self.visible = v end
        function row:delete() end
        function row:clone(parent)
            local copy = poolRow()
            copy.parent = parent
            table.insert(parent.elements, copy)
            return copy
        end
        return row
    end
    local frame = { paneRow = { poolRow(), poolRow() }, animalScrollLayout = layout }
    EqPane.render(frame, horse)
    local rows = frame.eqPaneRows
    check("pane: our band has gap, header, four stats and role", type(rows) == "table" and #rows == 7, rows and #rows)
    check("pane: rows added to the end of the layout", #layout.elements == 7 and layout.elements[7] == rows[7].row)
    check("pane: header names both columns", rows[2].leftHeader.text == "eq_ui_skillPotential" and rows[2].rightHeader.text == "eq_ui_skills"
        and rows[2].leftHeader.visible and not rows[2].leftLabel.visible)
    check("pane: stat rows show potential and skill", rows[3].leftLabel.text == "T:stamina" and rows[3].rightValue.text == "S10"
        and rows[6].rightValue.text == "S40")
    check("pane: last row is role and favourite event", rows[7].rightValue.text == "Dressage" and rows[7].leftLabel.text == "eq_role_title")
    check("pane: gap row is empty", rows[1].row.visible and not rows[1].leftHeader.visible and not rows[1].leftLabel.visible)
    check("pane: layout redone", layout.invalidations > 0)
    EqPane.render(frame, cow)
    local anyShown = false
    for _, slot in ipairs(rows) do anyShown = anyShown or slot.row.visible end
    check("pane: band hidden for other animals", not anyShown and frame.eqPaneRows == rows)
    EqPane.render(frame, horse)
    check("pane: band reused for the next horse", frame.eqPaneRows == rows and #layout.elements == 7 and rows[4].row.visible)
    -- With a gap row known, our band moves in front of it, between RLRM's bands.
    layout.elements = {}
    local placed = { paneRow = { poolRow(), poolRow(), poolRow() }, animalScrollLayout = layout }
    for _, row in ipairs(placed.paneRow) do table.insert(layout.elements, row) end
    placed.eqFirstGap = EqPane.firstGap({ { kind = "row" }, { kind = "blank" }, { kind = "header" } })
    check("pane: first gap found", placed.eqFirstGap == 2)
    EqPane.render(placed, horse)
    check("pane: band sits after Condition, before RLRM's gap", layout.elements[1] == placed.paneRow[1]
        and layout.elements[2] == placed.eqPaneRows[1].row and layout.elements[8] == placed.eqPaneRows[7].row
        and layout.elements[9] == placed.paneRow[2] and #layout.elements == 10)
    EqPane.render(placed, horse)
    check("pane: placing again keeps one copy", #layout.elements == 10 and layout.elements[9] == placed.paneRow[2])
    check("pane: no gap means no move", EqPane.firstGap({ { kind = "row" } }) == nil and EqPane.firstGap(nil) == nil)
    -- Per day: drawn at the very end of the layout in our own rows, hidden for other animals.
    local savedEnv = EqRLRM.env
    EqRLRM.env = { RLDetailPaneHelper = { renderRowLabel = function(c) return c.labelKey end,
        renderRowValue = function(c) return c.valueText end, rowValueColor = function() return { 1, 1, 1, 1 } end } }
    placed.eqPerDay = { { labelKey = "rl_ui_input_food", valueText = "12 l" }, { labelKey = "rl_ui_input_water", valueText = "30 l" } }
    EqPane.render(placed, horse)
    local perDay = placed.eqPerDayRows
    check("pane: per day rows made", type(perDay) == "table" and #perDay == EqPane.PER_DAY_ROWS)
    check("pane: per day at the very end", layout.elements[#layout.elements] == perDay[#perDay].row
        and layout.elements[2] == placed.eqPaneRows[1].row)
    check("pane: per day header and lines", perDay[2].leftHeader.text == "rl_ui_pane_perDay"
        and perDay[3].leftLabel.text == "rl_ui_input_food" and perDay[4].leftValue.text == "30 l"
        and not perDay[5].row.visible and not perDay[3].rightLabel.visible)
    EqPane.render(placed, cow)
    check("pane: per day hidden for other animals", not perDay[2].row.visible and not perDay[3].row.visible)
    EqRLRM.env = savedEnv

    -- The horse table: Condition | Production + Diseases, gap, Genetics | Value as, note.
    local pane = { condition = { { labelKey = "a" }, { labelKey = "b" }, { labelKey = "c" }, { labelKey = "d" }, { labelKey = "e" } },
        production = { { labelKey = "breeding" }, { labelKey = "riding" } }, diseaseVisible = true,
        diseaseRows = { { nameKey = "rl_ui_none" } }, genetics = { { labelKey = "g1" }, { labelKey = "g2" } },
        values = { { labelKey = "v1" }, { labelKey = "v2" }, { labelKey = "v3" } }, monitorNote = { labelKey = "note", isNote = true } }
    local tableOut, headerAt = EqPane.horseTableRows(pane)
    check("horse table: diseases under production", headerAt == 3 and tableOut[3].right.eqHeader ~= nil
        and tableOut[4].right.labelKey == "rl_ui_none" and tableOut[4].left.labelKey == "d")
    check("horse table: condition band as long as the longer side", tableOut[5].kind == "row" and tableOut[6].kind == "blank")
    check("horse table: genetics beside value as", tableOut[7].kind == "header" and tableOut[7].left == "rl_menu_info_genetics_header"
        and tableOut[7].right == "rl_ui_pane_valueAs" and tableOut[10].right.labelKey == "v3" and tableOut[10].left == nil)
    check("horse table: monitor note last", tableOut[12].kind == "note" and #tableOut == 12)
    check("horse table: first gap after Condition", EqPane.firstGap(tableOut) == 6)
    local noDisease = EqPane.horseTableRows({ condition = {}, production = {}, productionEmptyKey = "x", genetics = {}, values = {} })
    check("horse table: no diseases, no note", select(2, EqPane.horseTableRows({ condition = {}, production = {}, genetics = {}, values = {} })) == nil
        and noDisease[1].right.labelKey == "x" and #noDisease == 3)

    -- The Diseases header goes on the right half of its pool row.
    local hf = { paneRightHeader = { text(), text(), text() }, paneRightLabel = { text(), text(), text() }, paneRightValue = { text(), text(), text() } }
    EqPane.showDiseaseHeader(hf, 2)
    check("horse table: diseases header drawn", hf.paneRightHeader[2].visible and hf.paneRightHeader[2].text ~= ""
        and not hf.paneRightLabel[2].visible and not hf.paneRightValue[2].visible)
    local plain = { paneRow = { poolRow() } }
    EqPane.render(plain, cow)
    check("pane: no rows made until a horse is shown", plain.eqPaneRows == nil)

    EqRLRM.env = {}
    check("pane: old RLRM layout is not the pooled pane", not EqPane.isAvailable())
    EqRLRM.env = { RLAnimalPaneRows = { tableRows = function() end },
        RLDetailPaneHelper = { renderPane = function() end, updateAnimalDisplay = function() end },
        RLAnimalInfoService = { getPaneFacts = function() end } }
    check("pane: RLRM 1.5 layout found", EqPane.isAvailable())

    g_i18n, EqInfoDisplay, EqPane, EqBreeds.isHorse = saved.g_i18n, saved.EqInfoDisplay, saved.EqPane, saved.isHorse
    EqRegistry.getOrCreate, EqRLRM.env = saved.getOrCreate, saved.env
    if saved.specialty ~= nil then EqCompetitionManager.specialtyText = saved.specialty end
end)()

-- RLRM 1.5 horse prices: the base we value a horse from never falls with age, and plain horses keep RLRM 1.4 prices.
;(function()
    local new15 = { { 0, 400 }, { 6, 1750 }, { 24, 2350 }, { 36, 2950 }, { 60, 4000 }, { 120, 4000 }, { 144, 3350 },
        { 180, 2350 }, { 216, 1350 }, { 240, 870 }, { 300, 400 } }
    local function curve15(age) return EqDealer.keysAt(new15, age) end
    check("prices: keys interpolate", EqDealer.keysAt(EqDealer.PLAIN_PRICE_KEYS.female, 48) == 5250)
    check("prices: keys flat after the last", EqDealer.keysAt(EqDealer.PLAIN_PRICE_KEYS.male, 200) == 6000)
    check("prices: plain mare uses 1.4 keys", EqDealer.plainKeys("HORSE_SEAL_BROWN") == EqDealer.PLAIN_PRICE_KEYS.female)
    check("prices: plain stallion uses 1.4 keys", EqDealer.plainKeys("STALLION_DUN") == EqDealer.PLAIN_PRICE_KEYS.male)
    check("prices: breed horses keep their own curve", EqDealer.plainKeys("HORSE_THOROUGHBRED") == nil
        and EqDealer.plainKeys(nil) == nil and EqDealer.plainKeys("JENNY_POITOU") == nil)
    check("prices: plain 8 year old mare back at 5500", EqDealer.referenceBase(curve15, 96, "HORSE_BAY") == 5500)
    check("prices: plain 18 year old mare not cut", EqDealer.referenceBase(curve15, 216, "HORSE_BAY") == 5500)
    check("prices: plain foal keeps RLRM 1.5's higher foal price", EqDealer.referenceBase(curve15, 6, "HORSE_BAY") == 1750)
    check("prices: a breed's curve holds its peak", EqDealer.referenceBase(curve15, 216, "HORSE_ARABIAN") == 4000)
    check("prices: a rising curve is unchanged", EqDealer.referenceBase(curve15, 30, "HORSE_ARABIAN") == curve15(30))
    local old14 = function(age) return EqDealer.keysAt(EqDealer.PLAIN_PRICE_KEYS.female, age) end
    check("prices: RLRM 1.4 plain prices unchanged", EqDealer.referenceBase(old14, 150, "HORSE_GRAY") == 5500
        and EqDealer.referenceBase(old14, 20, "HORSE_GRAY") == old14(20))
end)()

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)


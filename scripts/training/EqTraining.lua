--[[
    EqTraining.lua
    The training maths: pure functions with no game or RLRM calls, so they run headless.

    A day's work comes from two places:
    - The player's own riding. EqTrainingHooks records milliseconds spent in each gait and
      jumps taken into a "sheet" per horse. Each gait trains a different mix of stats.
    - Helpers. Whatever share of RLRM's riding value the player's sheet does not explain was put
      there by someone else: the base game's animal worker, or RLRM's herdsman horse-care rule.
      They are stable kids keeping horses active (James, 2026-10-27): HELPER_EFFORT in every
      stat, up to HELPER_CAP of each ceiling.
    - Hired staff (EqStaff): grooms and event trainers, each with their own effort and cap.
    Each of those is worked out on its own and stacked with diminishing returns (EqStaff.stack);
    then the bigger of the player's gain and the staff's counts in full and the smaller at
    MIXED_SHARE, so riding a horse that has a groom and a trainer is best.

    Agility and temperament are focused work (jump combos, the temperament combo and dressage
    tests); just riding the gaits
    trains them at UNFOCUSED_SHARE of the gait weights below. Stamina and speed come only from
    riding the gallop well (EqExertion's Pushing, Recovering and Sprinting): a live stamina
    multiplier and a speed multiplier banked when a Sprint ends (James, 2026-10-27).

    Each stat closes a share of the gap to its cap every month (scaled to the day with the
    game's timeAdjustment), so gains slow as a horse nears its ceiling. Idle horses fade.
    The farm's horse facilities (EqFacility.boosts) and what the horse is fed (EqFeed.dietBoost)
    speed that up per stat, adding together; riding inside a facility speeds the player's own work
    up more. They never add work.
]]

EqTraining = {}

-- SPEED: every second of a Sprint banks SPEED_RATE, times a multiplier from how high the Sprint
-- took exertion when it ended: 1 + (SPRINT_MULT_MAX - 1) * share ^ SPRINT_MULT_POWER, so 2x
-- half way to the Fatigued line and 10x just short of it. A Sprint that ends at or past the
-- line banks only 1x. (James, 2026-10-27: get the Sprint as high as you dare.)
EqTraining.SPEED_RATE = 0.0065
EqTraining.SPRINT_MULT_MAX = 10
EqTraining.SPRINT_MULT_POWER = math.log(9) / math.log(2)

-- STAMINA: Pushing and Recovering earn STAMINA_RATE per second times a live multiplier, x1 to
-- STAMINA_MULT_MAX, built by turning the bar round inside a target band (James, 2026-11-03):
-- - The band sits near the top of the gallop (somewhere random) when a gallop starts. Switch
--   from Pushing (or a Sprint) to Recovering with the bar inside it: the multiplier rises by
--   PACE_STEP and the band jumps to a random place near the bottom. Switch from Recovering to
--   Pushing inside that: the multiplier rises again and the band jumps back up, and so on.
-- - The band is PACE_WIDTH[1] points of exertion wide at x1, narrowing to PACE_WIDTH[2] at x5.
--   Where it may sit (PACE_HIGH, PACE_LOW, each { range at x1, range at x5 }) climbs with the
--   multiplier, so a good run keeps the horse high on the bar.
-- - A hit makes the way to the next band easier (ex.recoverShare, ex.pushShare): after a hit at
--   the top Recovering falls PACE_RECOVER_BONUS times as fast, after a hit at the bottom Pushing
--   climbs at PACE_PUSH_EASE of its rate, each { just after x1, at x5 }. So hits help you stay
--   in Push. A miss takes the help away.
-- - Going past the band (Pushing above a top band, Recovering below a bottom one) or switching
--   before reaching it drops the multiplier to x1 and puts a full-width band on the other side.
-- - Dropping to a canter or slower loses the multiplier at once (it still rests the horse
--   fastest, which suits Speed training). Fatigued (or a Sprint that ends past the
--   line) drops it to x1 and stops stamina training until exertion is empty again.
EqTraining.STAMINA_RATE = 0.0045
EqTraining.STAMINA_MULT_MAX = 5
EqTraining.PACE_STEP = 0.5
EqTraining.PACE_WIDTH = { 15, 6 }
EqTraining.PACE_HIGH = { { 100 * 2 / 3, 97 }, { 78, 97 } }
EqTraining.PACE_LOW = { { 12, 100 / 3 }, { 38, 58 } }
EqTraining.PACE_RECOVER_BONUS = { 1.3, 1.8 }
EqTraining.PACE_PUSH_EASE = { 0.9, 0.7 }
-- Random numbers 0..1 for the band's place (tests replace it).
EqTraining.paceRandom = math.random

-- Effort each gait gives per full day of training (TRAINING_FULL_MS in that gait), by stat.
EqTraining.GAIT_WEIGHTS = {
    walk = { temperament = 1.0 },
    trot = { temperament = 0.6, agility = 0.3 },
    canter = { agility = 0.8, temperament = 0.3 },
    gallop = {},
    -- Backing up is slow, fiddly schooling: a little of it does a lot for balance and manners.
    reverse = { agility = 2.0, temperament = 2.0 },
}

-- Stats trained by focused work; their gait weights count at UNFOCUSED_SHARE.
EqTraining.UNFOCUSED_SHARE = { agility = 0.15, temperament = 0.08 }

-- The most effort a day can give each stat. Good focused work goes past the old full day (1).
EqTraining.EFFORT_CAP = { stamina = 2, speed = 2, agility = 2, temperament = 2 }

-- AGILITY: jumps that clear something (EqTrainingHooks checks under the horse in the air).
-- Each clear in a row raises the combo, worth up to COMBO_MAX times AGILITY_PER_JUMP. The
-- combo is lost COMBO_SECONDS after the last clear, a clock that runs COMBO_SLOW_DRAIN times as
-- fast at a halt, a walk or backing up, so slowing to a trot for a tight fence is fine.
EqTraining.AGILITY_PER_JUMP = 0.015
-- A cleared show jump (a Riding Hall 2k26 jump or a map's jump course, the "jumps" kind in
-- data/facilities.xml) trains this many times as much agility as a fence or a bale.
EqTraining.SHOW_JUMP_FACTOR = 1.5
-- A jump over nothing still trains a little, without touching the combo.
EqTraining.AGILITY_PER_EMPTY_JUMP = 0.004
EqTraining.COMBO_MAX = 5
EqTraining.COMBO_SECONDS = 10
EqTraining.COMBO_SLOW_DRAIN = 10
-- After a combo is lost, jumps start no new one for this long (so a late 'Clear!' can't follow).
EqTraining.COMBO_LOCK_MS = 2500
-- Hitting something (a crash, or a jump that hits or lands on the obstacle) takes this much
-- off the combo clock rather than ending the combo, at most once every COMBO_KNOCK_GAP_MS.
EqTraining.COMBO_KNOCK_SECONDS = 3
EqTraining.COMBO_KNOCK_GAP_MS = 3000

-- TEMPERAMENT: focused work is a dressage test, ridden round markers (EqDressage): one of our
-- arenas, or Riding Hall's letter boards. It starts only when the rider comes to the markers
-- (EqDressage.ARENA_NEAR), never just from walking somewhere: the old free routine, which gave
-- orders whenever the horse walked for a moment, is gone (James, 2026-10-29: "nasty"; the arena
-- is opt in). Each command done raises the multiplier, up to ROUTINE_MAX, and temperament builds
-- at TEMPERAMENT_RATE per second for each step above x1. Walking and backing up still train a
-- little temperament anywhere (GAIT_WEIGHTS).
-- James (2026-10-26): it felt too easy and a chore, so it goes to x8, not the jump combo's x5.
EqTraining.ROUTINE_MAX = 8
EqTraining.TEMPERAMENT_RATE = 0.0022
-- A test of figures on one of our arenas (EqDressagePath) is harder work than the marker
-- routine: temperament builds TEST_TEMPERAMENT_FACTOR times as fast (its payoff at the end too),
-- and the riding bar fills at TEST_BAR_SHARE of the usual rate from the first movement, however
-- low the multiplier (James, 2026-11-01: a full 20x60 test on a green horse gave 10 temperament
-- and 67% of the bar; it should not take one and a half tests to fill it).
EqTraining.TEST_TEMPERAMENT_FACTOR = 2
EqTraining.TEST_BAR_SHARE = 1.5
-- Away from an arena, the temperament combo (EqTemperament) trains it: new gaits, halts, big
-- turns and lateral work strung together (James, 2026-11-03). It replaced free lateral work,
-- which trained quietly with nothing on screen to say so.

-- A fit horse's riding bar fills more slowly: up to BAR_FIT_SHARE times longer at stamina 100,
-- from no change at BAR_FROM_STAMINA and below.
EqTraining.BAR_FROM_STAMINA = 50
EqTraining.BAR_FIT_SHARE = 1.4

-- Riding that trains little (getting to a facility, hacking about) costs much less of the riding
-- bar: it fills at CRUISE_BAR_SHARE of the usual rate when the horse's focused work (stamina,
-- speed, jump combos, routines) is earning nothing, rising to the full rate at WORK_FULL_RATE
-- effort a second (stamina at about x2, a x5 jump combo, a x8 routine). The rate is averaged
-- over about WORK_WINDOW_MS, so a jump or two keeps it up for a while.
EqTraining.CRUISE_BAR_SHARE = 0.25
EqTraining.WORK_FULL_RATE = 0.01
EqTraining.WORK_WINDOW_MS = 20000

-- How fast each gait fills the riding bar. The base game's factors (Rideable:updateRiding),
-- except backing up: the base game counts it like a walk, and EqTrainingHooks tops it up to
-- this, because it is hard mental work: it tires a horse nearly as fast as a gallop.
EqTraining.GAIT_SPEED_FACTOR = { reverse = 2.5, walk = 1, trot = 1, canter = 2, gallop = 3 }

-- What the base game already credits for backing up; the rest of reverse's factor is ours.
EqTraining.BASE_REVERSE_FACTOR = 1

-- Role profiles: what each role's work is about (EqRole). Hired staff no longer train to these
-- (EqStaff decides by job and skill); the eqFocus console command and the role list still use them.
EqTraining.FOCUS = {
    balanced = { stamina = 0.6, speed = 0.6, agility = 0.6, temperament = 0.6 },
    showJumping = { stamina = 0.3, speed = 0.4, agility = 1.0, temperament = 0.7 },
    dressage = { stamina = 0.2, speed = 0.2, agility = 0.7, temperament = 1.0 },
    crossCountry = { stamina = 1.0, speed = 0.6, agility = 0.6, temperament = 0.5 },
    racing = { stamina = 0.9, speed = 1.0, agility = 0.1, temperament = 0.1 },
    eventing = { stamina = 0.8, speed = 0.6, agility = 0.8, temperament = 0.8 },
    breeding = { stamina = 0.6, speed = 0.6, agility = 0.6, temperament = 0.6 },
    sale = { stamina = 0.6, speed = 0.6, agility = 0.6, temperament = 0.6 },
}

-- The base game's riding worker and RLRM's horse care rule (James, 2026-10-27): the most basic
-- training there is, HELPER_EFFORT in every stat on a day they fill the whole riding bar, up to
-- HELPER_CAP of each ceiling. A groomed horse (cleaned by anyone) gets GROOMED_TEMPERAMENT more
-- temperament, up to the same cap.
EqTraining.HELPER_EFFORT = 0.08
EqTraining.HELPER_CAP = 0.6

-- When the player and staff both train a stat, the bigger gain counts in full and the smaller
-- at this share.
EqTraining.MIXED_SHARE = 0.5

EqTraining.FOCUS_ORDER = { "balanced", "showJumping", "dressage", "crossCountry", "eventing", "racing", "breeding", "sale" }


--- @return table sheet One horse's riding since its last daily tick
function EqTraining.newSheet()
    return { ms = { reverse = 0, walk = 0, trot = 0, canter = 0, gallop = 0 }, jumps = 0, inside = {},
        exertion = EqExertion.new(),
        focused = { stamina = 0, speed = 0, agility = 0, temperament = 0 },
        quality = { stamina = 0, speed = 0, agility = 0, temperament = 0 },
        stamina = { mult = 1 }, sprint = { ms = 0 },
        combo = { count = 0, timer = 0, best = 0 },
        temper = EqTemperament.new(),
        routine = { active = false, mult = 0, clock = 0, current = nil, request = nil, deadline = 0 } }
end


--- Word for how fast a stat is training this moment.
--- @param quality number 0..1
--- @return string|nil band fast, steady or slow; nil when it is not training
function EqTraining.qualityBand(quality)
    if quality >= 0.75 then return "fast" end
    if quality >= 0.35 then return "steady" end
    if quality > 0 then return "slow" end
    return nil
end


--- A jump that cleared something: raise the combo and train agility.
--- @param sheet table
--- @param worn boolean true when the riding bar is full: the combo counts, nothing trains
--- @param showJump boolean|nil true when it was a proper show jump: SHOW_JUMP_FACTOR as much agility
--- @return number|nil multiplier this jump was worth, nil just after a combo was lost
function EqTraining.clearJump(sheet, worn, showJump)
    local combo = sheet.combo
    if (combo.lock or 0) > 0 then
        EqTraining.emptyJump(sheet, worn)
        return nil
    end
    combo.count = combo.count + 1
    combo.timer = EqTraining.COMBO_SECONDS
    combo.best = math.max(combo.best, combo.count)
    local mult = math.min(combo.count, EqTraining.COMBO_MAX)
    local factor = showJump and EqTraining.SHOW_JUMP_FACTOR or 1
    if not worn then sheet.focused.agility = sheet.focused.agility + EqTraining.AGILITY_PER_JUMP * mult * factor end
    return mult
end


--- A jump that cleared nothing: a little agility, no combo.
--- @param sheet table
--- @param worn boolean
function EqTraining.emptyJump(sheet, worn)
    if not worn then sheet.focused.agility = sheet.focused.agility + EqTraining.AGILITY_PER_EMPTY_JUMP end
end


--- End the jump combo, and start no new one for COMBO_LOCK_MS.
--- @param sheet table
--- @return boolean true when there was a combo to lose
function EqTraining.loseCombo(sheet)
    local combo = sheet.combo
    local had = combo.count > 0
    combo.count, combo.timer = 0, 0
    if had then combo.lock = EqTraining.COMBO_LOCK_MS end
    return had
end


--- The horse hit something: take time off the combo clock.
--- @param sheet table
--- @return string|nil "knocked", "lost" when that ran the clock out, nil when there was no
--- combo or it was knocked moments ago
function EqTraining.knockCombo(sheet)
    local combo = sheet.combo
    if combo.count == 0 or (combo.knockLock or 0) > 0 then return nil end
    combo.knockLock = EqTraining.COMBO_KNOCK_GAP_MS
    combo.timer = combo.timer - EqTraining.COMBO_KNOCK_SECONDS
    if combo.timer > 0 then return "knocked" end
    EqTraining.loseCombo(sheet)
    return "lost"
end


--- Run the jump combo's clock.
--- @param sheet table
--- @param gait string
--- @param dt number milliseconds
--- @param jumping boolean|nil true while a jump is in the air or not yet judged: the combo
---     can't run out until it lands and is judged
--- @return boolean true when the combo was lost this frame
function EqTraining.comboTick(sheet, gait, dt, jumping)
    local combo = sheet.combo
    combo.lock = math.max(0, (combo.lock or 0) - dt)
    combo.knockLock = math.max(0, (combo.knockLock or 0) - dt)
    sheet.quality.agility = combo.count > 0 and math.min(combo.count, EqTraining.COMBO_MAX) / EqTraining.COMBO_MAX or 0
    if combo.count == 0 then return false end
    local slow = gait == "halt" or gait == "walk" or gait == "reverse"
    combo.timer = combo.timer - dt / 1000 * (slow and EqTraining.COMBO_SLOW_DRAIN or 1)
    if combo.timer > 0 then return false end
    if jumping then
        combo.timer = 0
        return false
    end
    return EqTraining.loseCombo(sheet)
end


--- @param range table { min, max } milliseconds
--- @param rng function (n) -> 1..n
--- End the temperament routine.
--- @param sheet table
--- @return boolean true when one was running
function EqTraining.breakRoutine(sheet)
    local routine = sheet.routine
    local was = routine.active
    routine.active, routine.mult, routine.request, routine.current = false, 0, nil, nil
    routine.shown = nil
    routine.steerMs, routine.driftMs = 0, 0
    routine.kind, routine.task, routine.preview, routine.bonus, routine.pending, routine.from = nil, nil, nil, nil, nil, nil
    routine.path, routine.competing, routine.hosted = nil, nil, nil
    return was
end


--- One frame of the temperament routine: the dressage test round the markers near the horse.
--- @param sheet table
--- @param move string walk, trot, halt, reverse, canter, gallop, or fast (canter or gallop)
--- @param steer string|nil left or right while the rider holds that steering key
--- @param dt number milliseconds
--- @param worn boolean true when the riding bar is full: the routine runs, nothing trains
--- @param rng function (n) -> 1..n
--- @param course table|nil { x, z, markers } dressage markers round the horse (EqDressage)
--- @return string|nil event "start", "request", "done", "bonus", "fault", "test", "lost", or nil
function EqTraining.routineStep(sheet, move, steer, dt, worn, rng, course)
    local routine = sheet.routine
    routine.clock = routine.clock + dt
    sheet.quality.temperament = routine.active and (routine.mult - 1) / (EqTraining.ROUTINE_MAX - 1) or 0

    if routine.active then
        -- Away from the markers: the test is over.
        if course == nil then return EqTraining.breakRoutine(sheet) and "lost" or nil end
        local event = EqDressage.step(sheet, move, steer, dt, rng, course)
        if event == "test" then
            -- An arena test ridden to the end: a big payoff at once, by its score, then a rest.
            if not worn then
                local share = routine.path ~= nil and EqDressagePath.payoffShare(routine.path.percent) or 1
                if routine.path ~= nil then share = share * EqTraining.TEST_TEMPERAMENT_FACTOR end
                sheet.focused.temperament = sheet.focused.temperament
                    + EqTraining.TEMPERAMENT_RATE * (EqTraining.ROUTINE_MAX - 1) * EqDressage.TEST_BONUS_SECONDS * share
            end
            EqTraining.breakRoutine(sheet)
            routine.restUntil = routine.clock + EqDressage.TEST_REST_MS
            return "test"
        end
        if routine.active then
            EqTraining.routineTrain(sheet, worn, dt)
        else
            -- Broken: a moment's pause before the markers start a new one.
            routine.restUntil = routine.clock + EqDressage.BREAK_REST_MS
        end
        return event
    end

    -- Coming up to the markers starts a test at once, at any pace short of a gallop.
    local resting = routine.clock < (routine.restUntil or 0)
    if not resting and course ~= nil and move ~= "gallop" and move ~= "fast" and EqDressage.atMarkers(course) then
        routine.active, routine.mult, routine.current = true, 1, "walk"
        routine.request, routine.pending = nil, nil
        EqDressage.start(routine, course, rng)
        return "start"
    end
    return nil
end


--- @param value number exertion when the Sprint ended
--- @param over boolean|nil true when it ended at or past the Fatigued line
--- @return number speed multiplier, 1..SPRINT_MULT_MAX
function EqTraining.sprintMultiplier(value, over)
    if over or value >= EqExertion.LINE then return 1 end
    local share = math.min(math.max(value / EqExertion.LINE, 0), 1)
    return 1 + (EqTraining.SPRINT_MULT_MAX - 1) * share ^ EqTraining.SPRINT_MULT_POWER
end


--- One frame of speed training, after EqExertion.step: Sprint time earns 1x as it goes, and the
--- rest of the multiplier is banked once the Sprint is over.
--- @param sheet table
--- @param dt number milliseconds
--- @param worn boolean true when the riding bar is full: nothing more trains, and a Sprint
---   running when it fills is banked at once
--- @return number|nil mult, number gain when a Sprint was banked this frame
function EqTraining.speedStep(sheet, dt, worn)
    local ex, sprint = sheet.exertion, sheet.sprint
    if ex.mode == "sprint" then
        if worn then
            -- The riding bar filled mid-Sprint (James): what it earned so far is paid out now,
            -- at the multiplier it had reached, and nothing more builds.
            sheet.quality.speed = 0
            if sprint.ms <= 0 then return nil end
            local mult = EqTraining.sprintMultiplier(ex.value)
            local gain = EqTraining.SPEED_RATE * sprint.ms / 1000 * mult
            sheet.focused.speed = sheet.focused.speed + gain - EqTraining.SPEED_RATE * sprint.ms / 1000
            sprint.ms, sprint.last, sprint.cashed = 0, mult, true
            return mult, gain
        end
        -- The 1x part counts as it is earned (so the riding bar sees steady work), the rest of
        -- the multiplier when the Sprint ends.
        sprint.ms = sprint.ms + dt
        sheet.focused.speed = sheet.focused.speed + EqTraining.SPEED_RATE * dt / 1000
        sheet.quality.speed = (EqTraining.sprintMultiplier(ex.value) - 1) / (EqTraining.SPRINT_MULT_MAX - 1)
        return nil
    end
    sheet.quality.speed = 0
    sprint.cashed = nil
    if sprint.ms <= 0 then return nil end
    local last = ex.lastSprint or { value = ex.value }
    local mult = EqTraining.sprintMultiplier(last.value, last.over)
    local gain = EqTraining.SPEED_RATE * sprint.ms / 1000 * mult
    sheet.focused.speed = sheet.focused.speed + gain - EqTraining.SPEED_RATE * sprint.ms / 1000
    sprint.ms, sprint.last = 0, mult
    return mult, gain
end


--- The band's width for a multiplier, in points of exertion.
--- @param mult number
--- @return number
local function multShare(mult)
    return (math.min(math.max(mult, 1), EqTraining.STAMINA_MULT_MAX) - 1) / (EqTraining.STAMINA_MULT_MAX - 1)
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

function EqTraining.paceWidth(mult)
    return lerp(EqTraining.PACE_WIDTH[1], EqTraining.PACE_WIDTH[2], multShare(mult))
end


--- Where a band may sit on one side for a multiplier, in points of exertion.
--- @param side string "high" or "low"
--- @param mult number
--- @return number from, number to
function EqTraining.paceRange(side, mult)
    local ranges = side == "high" and EqTraining.PACE_HIGH or EqTraining.PACE_LOW
    local t = multShare(mult)
    return lerp(ranges[1][1], ranges[2][1], t), lerp(ranges[1][2], ranges[2][2], t)
end


--- Put the stamina band somewhere random on one side, sized for the multiplier.
--- @param st table sheet.stamina
--- @param side string "high" or "low"
function EqTraining.placeBand(st, side)
    local width = EqTraining.paceWidth(st.mult)
    local low, high = EqTraining.paceRange(side, st.mult)
    local from = low + (high - low - width) * EqTraining.paceRandom()
    st.side, st.from, st.to = side, from, from + width
end


--- @param sheet table
--- @return boolean true while the bar is inside the stamina band
function EqTraining.inBand(sheet)
    local st, v = sheet.stamina, sheet.exertion.value
    return st.from ~= nil and v >= st.from and v <= st.to
end


-- Missed: x1, and a full-width band on the other side.
local function missBand(st)
    st.mult, st.hit = 1, false
    EqTraining.placeBand(st, st.side == "high" and "low" or "high")
end


--- One frame of the stamina multiplier and stamina training, after EqExertion.step.
--- @param sheet table
--- @param dt number milliseconds
--- @param worn boolean true when the riding bar is full: the multiplier runs, nothing trains
--- @return string|nil "hit", "early" (turned before the band), "past" (went past it) or "lost"
---     (dropped out of the gallop with a combo) when something happened this frame
function EqTraining.staminaStep(sheet, dt, worn)
    local ex, st = sheet.exertion, sheet.stamina
    local seconds = dt / 1000
    local galloping = ex.mode == "push" or ex.mode == "recover"
    -- Rising (Pushing or Sprinting) or falling (Recovering), nil off the gallop.
    local dir = (ex.mode == "push" or ex.mode == "sprint") and "up" or ex.mode == "recover" and "down" or nil
    local judged = nil
    if ex.lock ~= nil then
        st.mult, st.dir, st.from, st.to, st.side, st.hit = 1, nil, nil, nil, nil, false
    elseif dir == nil then
        -- Out of the gallop: the bonus is gone (a canter still rests the horse fastest).
        if st.mult > 1 then judged = "lost" end
        st.mult, st.dir, st.from, st.to, st.side, st.hit = 1, nil, nil, nil, nil, false
    else
        if st.side == nil then EqTraining.placeBand(st, "high") end
        local v = ex.value
        if st.dir ~= nil and dir ~= st.dir then
            -- Turned round away from the band's side (down from a top band, up from a bottom one):
            -- inside the band is a hit, short of it a miss. Turning towards the band is free.
            local away = (st.side == "high" and dir == "down") or (st.side == "low" and dir == "up")
            if away and EqTraining.inBand(sheet) then
                st.mult = math.min(st.mult + EqTraining.PACE_STEP, EqTraining.STAMINA_MULT_MAX)
                EqTraining.placeBand(st, st.side == "high" and "low" or "high")
                st.hit = true
                judged = "hit"
            elseif away then
                missBand(st)
                judged = "early"
            end
        elseif (st.side == "high" and dir == "up" and v > st.to) or (st.side == "low" and dir == "down" and v < st.from) then
            -- Went straight past it.
            missBand(st)
            judged = "past"
        end
        st.dir = dir
    end
    st.mult = math.min(math.max(st.mult, 1), EqTraining.STAMINA_MULT_MAX)
    -- A hit eases the way to the next band, more at a higher multiplier: Recovering falls faster
    -- after a hit at the top, Pushing climbs more slowly after a hit at the bottom.
    local t = multShare(st.mult)
    local eased = dir ~= nil and ex.lock == nil and st.hit
    ex.recoverShare = eased and st.side == "low" and lerp(EqTraining.PACE_RECOVER_BONUS[1], EqTraining.PACE_RECOVER_BONUS[2], t) or 1
    ex.pushShare = eased and st.side == "high" and lerp(EqTraining.PACE_PUSH_EASE[1], EqTraining.PACE_PUSH_EASE[2], t) or 1
    sheet.quality.stamina = galloping and (st.mult - 1) / (EqTraining.STAMINA_MULT_MAX - 1) or 0
    if not worn and galloping then
        sheet.focused.stamina = sheet.focused.stamina + EqTraining.STAMINA_RATE * st.mult * seconds
    end
    return judged
end


--- Temperament from a running routine: TEMPERAMENT_RATE for each step above x1.
--- @param sheet table
--- @param worn boolean
--- @param dt number milliseconds
function EqTraining.routineTrain(sheet, worn, dt)
    local routine = sheet.routine
    if not worn and routine.mult > 1 then
        local factor = routine.kind == "path" and EqTraining.TEST_TEMPERAMENT_FACTOR or 1
        sheet.focused.temperament = sheet.focused.temperament + EqTraining.TEMPERAMENT_RATE * factor * (routine.mult - 1) * dt / 1000
    end
end


--- Time out of the saddle rests the horse like standing still.
--- @param sheet table
--- @param ms number milliseconds since the sheet was last ridden
--- @param stamina number|nil the horse's trained stamina
--- @param keepRoutine boolean|nil true keeps a dressage test or routine going (a pause or menu
---     while still in the saddle: James, 2026-11-19 "people will want to pause")
function EqTraining.rest(sheet, ms, stamina, keepRoutine)
    if ms <= 0 then return end
    EqExertion.rest(sheet.exertion, ms, stamina)
    sheet.stamina.mult = 1
    sheet.exertion.pushShare, sheet.exertion.recoverShare = 1, 1
    sheet.sprint.ms = 0
    for stat in pairs(sheet.quality) do sheet.quality[stat] = 0 end
    sheet.combo.count, sheet.combo.timer = 0, 0
    if sheet.temper ~= nil then EqTemperament.reset(sheet.temper) end
    sheet.workRate = 0
    if not keepRoutine then EqTraining.breakRoutine(sheet) end
end


--- @param sheet table
--- @param kind string an EqFacility kind name the horse is being ridden inside
--- @param dt number milliseconds
function EqTraining.addInside(sheet, kind, dt)
    if dt <= 0 then return end
    sheet.inside[kind] = (sheet.inside[kind] or 0) + dt
end


--- @param sheet table
--- @param gait string reverse, walk, trot, canter or gallop; anything else is ignored
--- @param dt number milliseconds
--- @param share number|nil how much of the time counts (workShare), 1 when nil
function EqTraining.addRiding(sheet, gait, dt, share)
    if sheet.ms[gait] == nil or dt <= 0 then return end
    sheet.ms[gait] = sheet.ms[gait] + dt * (share or 1)
end


--- Follow how fast the horse's focused work is earning effort, and say how much of the riding
--- bar's usual rate this riding costs.
--- @param sheet table
--- @param dt number milliseconds
--- @return number share CRUISE_BAR_SHARE..1
function EqTraining.workStep(sheet, dt)
    local total = 0
    for _, value in pairs(sheet.focused) do total = total + value end
    local gained = math.max(0, total - (sheet.workTotal or total))
    sheet.workTotal = total
    if dt > 0 then
        -- An average over WORK_WINDOW_MS: each frame's gain counts in full, then fades.
        local keep = math.exp(-dt / EqTraining.WORK_WINDOW_MS)
        sheet.workRate = (sheet.workRate or 0) * keep + gained * 1000 / EqTraining.WORK_WINDOW_MS
    else
        sheet.workRate = (sheet.workRate or 0) + gained * 1000 / EqTraining.WORK_WINDOW_MS
    end
    local work = EqStats.clamp(sheet.workRate / EqTraining.WORK_FULL_RATE, 0, 1)
    sheet.workShare = EqTraining.CRUISE_BAR_SHARE + (1 - EqTraining.CRUISE_BAR_SHARE) * work
    return sheet.workShare
end


--- How much of the riding bar's usual rate this frame's riding costs: workStep's share, or
--- TEST_BAR_SHARE while a test of figures is under way.
--- @param sheet table
--- @param share number from workStep
--- @return number bar share
function EqTraining.barShare(sheet, share)
    local routine = sheet.routine
    if routine ~= nil and routine.active and routine.kind == "path" then return EqTraining.TEST_BAR_SHARE end
    return share
end


--- How many times longer than the base game a horse's riding bar takes to fill.
--- A horse too young for training events (EqFoals.groundworkAge) fills it YOUNG_BAR_SPEED times as fast.
--- @param stamina number|nil trained stamina
--- @param ageMonths number|nil
--- @return number factor 1 or more for a grown horse, under 1 for a young one
function EqTraining.ridingBarFactor(stamina, ageMonths)
    local above = EqStats.clamp(((stamina or 0) - EqTraining.BAR_FROM_STAMINA) / (100 - EqTraining.BAR_FROM_STAMINA), 0, 1)
    local factor = 1 + (EqTraining.BAR_FIT_SHARE - 1) * above
    if ageMonths ~= nil and ageMonths >= 0 and ageMonths < (EqFoals ~= nil and EqFoals.groundworkAge() or EqConstants.AGE_GROUNDWORK) then
        factor = factor / EqConstants.YOUNG_BAR_SPEED
    end
    return factor
end


-- Handling: a horse's trained stats change how it rides. Each is a multiplier on the base
-- game's value, linear in the stat between the two limits (stat 0 to stat 100), so a horse
-- never gets too slow or too wild to steer.
EqTraining.HANDLING = {
    -- Top speed of every forward gait. James, after riding: speed 10 about 10% slower, 100 about 20% faster.
    speed = { 0.87, 1.2 },
    -- Jump height (and so time in the air and length), by agility. Lowered after James found
    -- jumps too high and too long at agility 10 and 100.
    jump = { 0.8, 1.05 },
    turn = { 1, 1.65 },      -- turn rate, by agility
    -- ...and more from a calm, attentive horse (James, 2026-10-27; raised from 1.2 on 2026-11-03).
    turnTemperament = { 1, 1.4 },
    -- By temperament, kept subtle: how quickly the horse picks up speed between gaits, and how
    -- long it stands after running into something (a share of EqTrainingHooks.CRASH_HALT_MS).
    acceleration = { 0.85, 1.15 },
    crashHalt = { 1.3, 0.7 },
    -- Brakes: how quickly the horse slows when you drop a gait (the base game's maxDeceleration,
    -- 10 m/s2), by agility and again by temperament (James, 2026-11-03), so up to 1.82x at 100/100.
    brake = { 1, 1.4 },
    brakeTemperament = { 1, 1.3 },
}

--- @param limits table { at 0, at 100 }
--- @param stat number|nil trained stat; nil reads as 50
--- @return number
local function handlingShare(limits, stat)
    local t = EqStats.clamp((stat or 50) / 100, 0, 1)
    return limits[1] + (limits[2] - limits[1]) * t
end


--- How a horse's stats change its riding.
--- @param speed number|nil trained speed
--- @param agility number|nil trained agility
--- @param temperament number|nil trained temperament
--- @param size string|nil the horse's size class (EqBreeds.sizeOf): heavy horses ride heavier,
---   ponies and small horses jump lower (EqBreeds.SIZE_HANDLING)
--- @return table { speed, jump, turn, acceleration, brake, crashHalt } multipliers on the base game's
---   top speeds, jump height, turn rate, acceleration and deceleration, and on our crash halt
function EqTraining.handling(speed, agility, temperament, size)
    local limits = EqTraining.HANDLING
    local bySize = EqBreeds ~= nil and EqBreeds.sizeHandling(size) or {}
    return {
        speed = handlingShare(limits.speed, speed) * (bySize.speed or 1),
        jump = handlingShare(limits.jump, agility) * (bySize.jump or 1),
        turn = handlingShare(limits.turn, agility) * handlingShare(limits.turnTemperament, temperament) * (bySize.turn or 1),
        acceleration = handlingShare(limits.acceleration, temperament) * (bySize.acceleration or 1),
        brake = handlingShare(limits.brake, agility) * handlingShare(limits.brakeTemperament, temperament) * (bySize.brake or 1),
        crashHalt = handlingShare(limits.crashHalt, temperament),
    }
end


--- Riding points to add to (or, when negative, take off) what the base game credits this frame:
--- backing up counts extra, and a fit horse's (or an easy ride's, see workStep) bar fills more slowly.
--- @param timer number weighted milliseconds carried over from earlier frames
--- @param dt number milliseconds ridden this frame
--- @param gait string
--- @param factor number from ridingBarFactor
--- @param fullMs number weighted milliseconds that fill riding from 0 to 100
--- @return number points whole points, number timer what is carried to the next frame
function EqTraining.ridingAdjust(timer, dt, gait, factor, fullMs)
    local base = gait == "reverse" and EqTraining.BASE_REVERSE_FACTOR or (EqTraining.GAIT_SPEED_FACTOR[gait] or 0)
    local wanted = (EqTraining.GAIT_SPEED_FACTOR[gait] or 0) / (factor or 1)
    timer = (timer or 0) + math.max(dt, 0) * (wanted - base)
    local perPoint = fullMs / 100
    local points = timer >= 0 and math.floor(timer / perPoint) or -math.floor(-timer / perPoint)
    return points, timer - points * perPoint
end


--- Extra riding points for backing up, on top of what the base game credits.
--- @param timer number weighted milliseconds carried over from earlier frames
--- @param dt number milliseconds spent backing up this frame
--- @param fullMs number weighted milliseconds that fill riding from 0 to 100
--- @return number points whole points to add, number timer what is carried to the next frame
function EqTraining.reverseExtraRiding(timer, dt, fullMs)
    return EqTraining.ridingAdjust(timer, dt, "reverse", 1, fullMs)
end


--- @param sheet table
function EqTraining.addJump(sheet)
    sheet.jumps = sheet.jumps + 1
end


--- Riding points (0-100) the base game credited for this sheet, so the rest of RLRM's riding
--- value can be put down to staff.
--- @param sheet table|nil
--- @return number points
function EqTraining.playerRidingPoints(sheet)
    if sheet == nil then return 0 end
    local weighted = 0
    for gait, ms in pairs(sheet.ms) do
        weighted = weighted + ms * EqTraining.GAIT_SPEED_FACTOR[gait]
    end
    return math.min(100, weighted / (sheet.barFactor or 1) / EqConstants.RIDING_FULL_MS * 100)
end


--- @param sheet table|nil
--- @return table effort stat -> 0..EFFORT_CAP
function EqTraining.playerEffort(sheet)
    local effort = {}
    for _, stat in ipairs(EqConstants.STAT_KEYS) do effort[stat] = 0 end
    if sheet == nil then return effort end

    for gait, ms in pairs(sheet.ms) do
        local share = ms / EqConstants.TRAINING_FULL_MS
        for stat, weight in pairs(EqTraining.GAIT_WEIGHTS[gait]) do
            effort[stat] = effort[stat] + share * weight * (EqTraining.UNFOCUSED_SHARE[stat] or 1)
        end
    end
    for stat, value in pairs(sheet.focused or {}) do effort[stat] = effort[stat] + value end

    for _, stat in ipairs(EqConstants.STAT_KEYS) do effort[stat] = EqStats.clamp(effort[stat], 0, EqTraining.EFFORT_CAP[stat]) end
    return effort
end


--- The helpers' work (the base game's worker, RLRM's horse care) on one day.
--- @param riding number RLRM's riding value (0-100) at the day's end
--- @param playerPoints number from playerRidingPoints
--- @param groomed boolean
--- @return table effort stat -> 0..1
function EqTraining.helperEffort(riding, playerPoints, groomed)
    local share = EqStats.clamp(((riding or 0) - playerPoints) / 100, 0, 1)
    local effort = {}
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        effort[stat] = share * EqTraining.HELPER_EFFORT
    end
    if groomed then
        effort.temperament = math.min(1, effort.temperament + EqConstants.GROOMED_TEMPERAMENT)
    end
    return effort
end


--- A stat's gain from all staff: each worker's gain toward their own cap, stacked with
--- diminishing returns.
--- @param level number
--- @param ceiling number
--- @param monthly number
--- @param workers table list of { effort, cap }
--- @param ageFactor number
--- @param timeAdjustment number
--- @return number gain
function EqTraining.staffGain(level, ceiling, monthly, workers, ageFactor, timeAdjustment)
    local gains = {}
    for _, worker in ipairs(workers) do
        table.insert(gains, EqTraining.gain(level, ceiling * worker.cap, monthly, worker.effort, ageFactor, timeAdjustment))
    end
    return EqStaff.stack(gains)
end


--- Put the player's and the staff's gains together: the bigger in full, the smaller at MIXED_SHARE.
--- @param fromPlayer number
--- @param fromStaff number
--- @return number gain
function EqTraining.mixGains(fromPlayer, fromStaff)
    return math.max(fromPlayer, fromStaff) + EqTraining.MIXED_SHARE * math.min(fromPlayer, fromStaff)
end


--- Points gained toward a cap in one day.
--- @param level number
--- @param cap number
--- @param monthly number percent of the gap closed per month at full effort
--- @param effort number 0..1
--- @param ageFactor number
--- @param timeAdjustment number share of a month this day is
--- @return number gain
function EqTraining.gain(level, cap, monthly, effort, ageFactor, timeAdjustment)
    if effort <= 0 or level >= cap then return 0 end
    local share = math.min(1, monthly / 100 * effort * ageFactor * timeAdjustment * EqTraining.lowSkillFactor(level))
    return (cap - level) * share
end


-- A green horse learns the basics fast (James, 2026-10-26): below LOW_SKILL_UNTIL a stat trains
-- faster, up to LOW_SKILL_MAX times at 0, easing back to normal at LOW_SKILL_UNTIL.
EqTraining.LOW_SKILL_MAX = 3
EqTraining.LOW_SKILL_UNTIL = 40

--- @param level number trained stat
--- @return number factor 1..LOW_SKILL_MAX
function EqTraining.lowSkillFactor(level)
    local low = EqStats.clamp((EqTraining.LOW_SKILL_UNTIL - (level or 0)) / EqTraining.LOW_SKILL_UNTIL, 0, 1)
    return 1 + (EqTraining.LOW_SKILL_MAX - 1) * low
end


--- Lower a level by loss, but never below floor, and never raise it to meet the floor.
local function fadeToward(level, loss, floor)
    if level <= floor then return level end
    return math.max(floor, level - loss)
end


--- Apply one day of training to a record.
--- @param record table EqHorseRecord (uses trained, focus, idleDays)
--- @param ceilings table stat -> ceiling
--- @param day table { sheet, riding, dirt, ageMonths, timeAdjustment, facilityOwned, facilityRidden,
---     feedBoost, rate, staff }; each boost table is stat -> share (EqFacility.boosts, EqFeed.dietBoost), or nil;
---     rate is the Training rate setting (1 when nil); staff is EqStaff.workOn's stat -> list of
---     { effort, cap }, or nil with no hired staff
--- @return table deltas stat -> change, for logging
--- @return table detail why: { player, helper (effort stat -> 0..1), staff, groomed, ageFactor, idleDays,
---     fading, old, stats = stat -> { fromPlayer, fromStaff, faded, aged } } for EqStatLog
function EqTraining.applyDay(record, ceilings, day)
    local timeAdjustment = day.timeAdjustment or 1
    local rate = day.rate or 1
    local ageFactor = EqStats.ageTrainingFactor(day.ageMonths or 0)
    local groomed = day.dirt ~= nil and day.dirt <= EqConstants.GROOMED_DIRT

    local player = EqTraining.playerEffort(day.sheet)
    local helper = EqTraining.helperEffort(day.riding, EqTraining.playerRidingPoints(day.sheet), groomed)
    local staff = {}
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        staff[stat] = {}
        if helper[stat] > 0 then table.insert(staff[stat], { effort = helper[stat], cap = EqTraining.HELPER_CAP }) end
        for _, worker in ipairs(day.staff ~= nil and day.staff[stat] or {}) do
            if worker.effort > 0 then table.insert(staff[stat], worker) end
        end
    end

    local worked = false
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        if player[stat] > 0 or #staff[stat] > 0 then worked = true end
    end
    record.idleDays = worked and 0 or (record.idleDays or 0) + 1
    local fading = record.idleDays >= EqConstants.FADE_GRACE_DAYS
        and record.idleDays * timeAdjustment >= EqConstants.FADE_GRACE_MONTHS
    local old = (day.ageMonths or 0) > EqConstants.AGE_DECLINE

    local deltas = {}
    local detail = { player = player, helper = helper, staff = staff, groomed = groomed, ageFactor = ageFactor,
        idleDays = record.idleDays, fading = fading, old = old, stats = {} }
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        local ceiling = ceilings[stat]
        local before = record.trained[stat] or 0
        local level = before
        local owned = day.facilityOwned ~= nil and day.facilityOwned[stat] or 0
        local ridden = day.facilityRidden ~= nil and day.facilityRidden[stat] or 0
        local fed = day.feedBoost ~= nil and day.feedBoost[stat] or 0
        local monthly = EqConstants.TRAIN_MONTHLY[stat] * (1 + owned + fed) * rate
        local monthlyRidden = EqConstants.TRAIN_MONTHLY[stat] * (1 + owned + fed + ridden) * rate

        local fromPlayer = EqTraining.gain(level, ceiling, monthlyRidden, player[stat], ageFactor, timeAdjustment)
        local fromStaff = EqTraining.staffGain(level, ceiling, monthly, staff[stat], ageFactor, timeAdjustment)
        level = level + EqTraining.mixGains(fromPlayer, fromStaff)

        local trainedTo = level
        if fading then
            level = fadeToward(level, EqConstants.FADE_MONTHLY[stat] * timeAdjustment, ceiling * EqConstants.FADE_FLOOR)
        end
        local fadedTo = level
        if old then
            level = fadeToward(level, EqConstants.OLD_DECLINE_MONTHLY * timeAdjustment, ceiling * EqConstants.OLD_FLOOR)
        end

        record.trained[stat] = EqStats.clamp(level, 0, ceiling)
        deltas[stat] = record.trained[stat] - before
        detail.stats[stat] = { fromPlayer = fromPlayer, fromStaff = fromStaff, faded = fadedTo - trainedTo,
            aged = level - fadedTo }
    end

    return deltas, detail
end


-- Words for how much an event would teach a horse, best first.
EqTraining.BENEFIT_BANDS = {
    { from = 0.5, name = "high" },
    { from = 0.25, name = "medium" },
    { from = 0.08, name = "low" },
    { from = -math.huge, name = "none" },
}


--- How much an event would teach a horse, for the Events tab: the room left below staff level in
--- the discipline's stats, weighted like the boost, times the age factor and the tier's boost.
--- @param trained table
--- @param ceilings table stat -> ceiling (the shown ones, so this tells nothing the words don't)
--- @param weights table stat -> discipline weight
--- @param ageMonths number
--- @param boost number|nil the tier's share of a full day (1 for a young horse class)
--- @return number benefit 0..1
--- @return string band a BENEFIT_BANDS name
function EqTraining.boostBenefit(trained, ceilings, weights, ageMonths, boost)
    local room, total = 0, 0
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        local weight = weights[stat] or 0
        local cap = ceilings[stat] * EqConstants.STAFF_CAP
        if weight > 0 and cap > 0 then
            room = room + weight * EqStats.clamp((cap - (trained[stat] or 0)) / cap, 0, 1)
            total = total + weight
        end
    end
    local benefit = total > 0 and room / total * EqStats.ageTrainingFactor(ageMonths) * (boost or 1) or 0
    for _, band in ipairs(EqTraining.BENEFIT_BANDS) do
        if benefit >= band.from then return benefit, band.name end
    end
end


--- An event's training boost: a share of a full day's work spread over the discipline's stats,
--- counted at staff level (it is not the player's own riding).
--- @param record table EqHorseRecord
--- @param ceilings table stat -> ceiling
--- @param weights table stat -> discipline weight
--- @param boost number share of a full day
--- @param ageMonths number
--- @param timeAdjustment number
--- @param rate number|nil the Training rate setting (1 when nil)
--- @return table deltas stat -> change
function EqTraining.applyBoost(record, ceilings, weights, boost, ageMonths, timeAdjustment, rate)
    local maxWeight = 0
    for _, stat in ipairs(EqConstants.STAT_KEYS) do maxWeight = math.max(maxWeight, weights[stat] or 0) end

    local ageFactor = EqStats.ageTrainingFactor(ageMonths)
    local deltas = {}
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        local effort = maxWeight > 0 and boost * (weights[stat] or 0) / maxWeight or 0
        local before = record.trained[stat] or 0
        local gained = EqTraining.gain(before, ceilings[stat] * EqConstants.STAFF_CAP, EqConstants.TRAIN_MONTHLY[stat] * (rate or 1),
            effort, ageFactor, timeAdjustment)
        record.trained[stat] = EqStats.clamp(before + gained, 0, ceilings[stat])
        deltas[stat] = record.trained[stat] - before
    end
    return deltas
end


-- Peak form (James, 2026-10-26): the player's own riding is mostly pre-contest prep. A month's
-- best minigame session in each stat lifts that stat by up to FORM_MAX points for the month's
-- events, at FORM_FULL focused effort. Plain gait riding gives none. Sessions on several days of
-- a month never add up: each stat keeps its best. It clears when the month's events have run.
EqTraining.FORM_MAX = 8
EqTraining.FORM_FULL = 1.5

--- @param sheet table|nil
--- @return table points stat -> 0..FORM_MAX from this sheet's minigame work
function EqTraining.formFrom(sheet)
    local points = {}
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        local focused = sheet ~= nil and sheet.focused ~= nil and sheet.focused[stat] or 0
        points[stat] = EqTraining.FORM_MAX * EqStats.clamp(focused / EqTraining.FORM_FULL, 0, 1)
    end
    return points
end


--- Fold one session into a horse's form: a new month starts afresh, the same month keeps the best.
--- @param form table|nil { month, stat -> points }
--- @param month number the month the session was ridden in
--- @param points table from formFrom
--- @return table form
function EqTraining.mergeForm(form, month, points)
    if form ~= nil and (form.month or 0) > month then return form end
    local merged = { month = month }
    local same = form ~= nil and form.month == month
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        merged[stat] = math.max(same and form[stat] or 0, points[stat] or 0)
    end
    return merged
end


--- A horse's form for a month's events: what it kept from earlier days, and today's riding if
--- the day has not been counted yet.
--- @param form table|nil record.form
--- @param month number
--- @param sheet table|nil today's sheet, not yet applied; sheet.month says when it was ridden
--- @return table points stat -> points (all 0 when out of form)
function EqTraining.formFor(form, month, sheet)
    local points = EqTraining.mergeForm(form ~= nil and form.month == month and form or nil, month, {})
    if sheet ~= nil and (sheet.month or 0) == month then
        points = EqTraining.mergeForm(points, month, EqTraining.formFrom(sheet))
    end
    points.month = nil
    return points
end


--- @param form table stat -> points
--- @return boolean true when any stat has at least half a point of form
function EqTraining.hasForm(form)
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        if (form[stat] or 0) >= 0.5 then return true end
    end
    return false
end


--- Stats as the horse competes: trained levels plus form, at most 100. Form may pass the
--- ceiling: it is sharpness on the day, not training.
--- @param trained table stat -> level
--- @param form table|nil stat -> points
--- @return table stats
function EqTraining.withForm(trained, form)
    local stats = {}
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        stats[stat] = math.min(100, (trained[stat] or 0) + (form ~= nil and form[stat] or 0))
    end
    return stats
end

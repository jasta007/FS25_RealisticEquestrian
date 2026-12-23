--[[
    EqTrainingHooks.lua
    Wires EqTraining into the game.

    - Rideable.updateRiding and Rideable.jump (base game) record the player's riding into a sheet
      per horse. Vehicle functions are copied into each vehicle type when types are registered,
      so these two are patched at source time, before that happens; the hook bodies stay idle
      until EqMain is active. Both run on the server only, which is where riding is counted.
    - Rideable.updateRiding also steps the exertion system (EqExertion), at a halt too, and keeps
      the base game's gait in line with it: a blown horse can't gallop, and slowing from a
      gallop to a canter takes what EqExertion.allowGait says. The forward and back keys
      (Rideable.actionEventAccelerate and actionEventBrake) pick the gallop's pace.
    - Rideable.onDraw shows the training panel while riding (EqTrainingHud): the exertion bar
      and a line per stat for today's training; the farm's facility the horse is
      inside (EqFacilityHooks) and the boost its feed gives (EqFeedHooks) in the help panel. The
      training view key (Y, Rideable.onRegisterActionEvents) switches to a focused view for one
      stat; H, and the first time each view opens, shows its help popups.
    - RLRM's AnimalHorse.processRidingUpdate is the daily horse tick. A prepend runs our day
      just before RLRM grades fitness and zeroes riding, so the day's riding value is still there
      to read.

    Sheets live in memory only: a save and reload mid-day drops that day's player riding (staff
    work is read from RLRM's saved riding value, so it survives).
]]

EqTrainingHooks = {}
EqTrainingHooks.sheets = {}

local Log = EqLog

local gaitNames = nil
local gaitTypes = nil


--- @param cluster table|nil RLRM Animal being ridden
--- @return boolean true once its riding bar is full: the horse is tired and trains no more today
local function isTired(cluster)
    return cluster ~= nil and (cluster.riding or 0) >= 100
end


--- Map Rideable.GAITTYPES values to EqTraining's gait names. Built on first use.
--- @return table
local function getGaitNames()
    if gaitNames == nil then
        local types = Rideable.GAITTYPES
        gaitNames = {
            [types.WALK] = "walk",
            [types.TROT] = "trot",
            [types.CANTER] = "canter",
            [types.GALLOP] = "gallop",
        }
        if types.BACKWARDS ~= nil then gaitNames[types.BACKWARDS] = "reverse" end
        gaitTypes = {}
        for value, name in pairs(gaitNames) do gaitTypes[name] = value end
    end
    return gaitNames
end


--- @param spec table spec_rideable
--- @return string|nil the gait the rider has asked for (not "halt" when it stands still)
local function inputGait(spec)
    return getGaitNames()[spec.inputValues.currentGait]
end


--- @param spec table spec_rideable
--- @param name string canter or gallop
local function setInputGait(spec, name)
    getGaitNames()
    if gaitTypes[name] ~= nil then spec.inputValues.currentGait = gaitTypes[name] end
end


--- @param id string
--- @return table sheet, created on first use
function EqTrainingHooks.getSheet(id)
    local sheet = EqTrainingHooks.sheets[id]
    if sheet == nil then
        sheet = EqTraining.newSheet()
        -- The month the riding happens in, for peak form (EqTraining.formFor).
        sheet.month = EqCompetitionManager.month or 0
        EqTrainingHooks.sheets[id] = sheet
    end
    return sheet
end


function EqTrainingHooks.reset()
    EqTrainingHooks.sheets = {}
    EqTrainingHooks.showJumpNodes = {}
    EqDressageHooks.reset()
    EqCourseHooks.reset()
    EqDressageEditor.reset()
    EqPoles.reset()
end


--- The RLRM identifier of the horse a rideable carries, cached until its cluster changes.
--- @param spec table spec_rideable
--- @return string|nil id
local function getRiddenId(spec)
    local cluster = spec.cluster
    if cluster == nil then return nil end
    if spec.eqCluster ~= cluster then
        spec.eqCluster = cluster
        spec.eqSize = nil
        spec.eqId = EqBreeds.isHorse(cluster) and EqRegistry.getId(cluster) or nil
    end
    return spec.eqId
end


--- Backing up tires a horse faster than the base game counts, a fit horse's bar fills more
--- slowly, and riding that trains little costs less: add the difference to (or take it off) its
--- riding bar.
--- @param spec table spec_rideable
--- @param gait string
--- @param factor number EqTraining.ridingBarFactor over EqTraining.workStep's share
--- @param dt number milliseconds
local function adjustRiding(spec, gait, factor, dt)
    local cluster = spec.cluster
    if cluster.changeRiding == nil then return end
    local fullMs = cluster.getDailyRidingTime ~= nil and cluster:getDailyRidingTime() or EqConstants.RIDING_FULL_MS
    local points
    points, spec.eqReverseTimer = EqTraining.ridingAdjust(spec.eqReverseTimer, dt, gait, factor, fullMs)
    if points ~= 0 then cluster:changeRiding(points) end
end


-- Jumps: while the horse is in the air we look down from a row of points along its body (and
-- either side) for anything with a collision that is not the ground. A jump is judged
-- JUMP_SETTLE_MS after landing: it counts as cleared when something at least JUMP_MIN_HEIGHT
-- tall was under the horse in the air, it did not end up standing on it, and it did not hit
-- anything on the way (a crash, or losing most of its take-off speed). A clear over a proper
-- show jump (a "jumps" facility: Riding Hall 2k26's shop jumps, a map's jump course) trains
-- more agility than one over a fence, a bale or a parked tractor.
EqTrainingHooks.JUMP_MIN_HEIGHT = 0.25
EqTrainingHooks.JUMP_RAY_UP = 0.3
EqTrainingHooks.JUMP_RAY_LENGTH = 6
-- Ray offsets in metres: along the horse (forward is positive) and across it.
EqTrainingHooks.JUMP_RAYS_ALONG = { -1.2, -0.6, 0, 0.6, 1.2 }
EqTrainingHooks.JUMP_RAYS_ACROSS = { -0.4, 0.4 }
EqTrainingHooks.JUMP_TIMEOUT_MS = 3000
EqTrainingHooks.JUMP_SETTLE_MS = 600
-- A jump that ends with less than this share of the take-off speed hit something.
EqTrainingHooks.JUMP_KNOCK_SPEED_SHARE = 0.4
-- Clipping the jump (James, 2026-10-28: a show jump drops a pole when the horse just clips the
-- jump model): in the air, rays from CLIP_RAY_UP above the horse's hooves (its root) down
-- through where its legs are look for the jump's top. A top less than CLIP_CLEARANCE under the
-- hooves, on anything at least JUMP_MIN_HEIGHT tall, is a clip. Only rays this near the middle of
-- the horse count: past the legs its body is well above the hooves.
EqTrainingHooks.CLIP_RAY_UP = 1.0
EqTrainingHooks.CLIP_CLEARANCE = 0.0
EqTrainingHooks.CLIP_REACH = 0.6
-- On the ground after a jump, hooves less than this over the top of one of our show jump poles
-- knock it too (in the air a near miss stays clear): a horse landing on top of a pole stands on its collision, level with its top, so it never dips below
-- (James, 2026-10-29: landing on top only knocked it about half the time).
EqTrainingHooks.POLE_STAND = 0.15
-- Without a ground flag a jump is judged this long after take-off.
EqTrainingHooks.JUMP_FALLBACK_MS = 1500
-- The base game halts a horse that runs into something for 900 ms; we cut that to this.
EqTrainingHooks.CRASH_HALT_MS = 350
-- For this long after a crash the jump combo clock runs at the normal rate, not ten times
-- faster for the stop and the walk back up to speed.
EqTrainingHooks.CRASH_GRACE_MS = 2000

-- Turns for the routine come from the rider's steering key, not the horse's heading (which
-- is unclear when backing up). Steering is taken as negative for left.
EqTrainingHooks.STEER_MIN = 0.3

local probe = { vehicle = nil, height = nil, name = nil, showJump = false, node = nil, x = nil, z = nil }
-- How many parents up from the hit collision we look for a show jump's placeable or map node.
EqTrainingHooks.SHOW_JUMP_DEPTH = 12
-- Hit node -> true/false, so each collision is only looked up once (emptied with the mission).
EqTrainingHooks.showJumpNodes = {}


--- Whether a node the jump ray hit belongs to a show jump: a placeable or a map node of the
--- "jumps" facility kind, found by walking up from the collision.
--- @param node number
--- @return boolean
function EqTrainingHooks.isShowJump(node)
    local known = EqTrainingHooks.showJumpNodes[node]
    if known ~= nil then return known end
    local config = EqFacilityHooks.config
    if config == nil then return false end
    local roots = {}
    for _, entry in ipairs(EqFacilityHooks.listPlaceables()) do
        if entry.kind == "jumps" and entry.placeable.rootNode ~= nil then roots[entry.placeable.rootNode] = true end
    end
    local found, current = false, node
    for _ = 1, EqTrainingHooks.SHOW_JUMP_DEPTH do
        if current == nil or current == 0 then break end
        if roots[current] or EqFacility.kindForNode(config, getName(current)) == "jumps" then
            found = true
            break
        end
        current = getParent(current)
    end
    EqTrainingHooks.showJumpNodes[node] = found
    return found
end


--- raycastAll callback: skip the horse itself, keep the first thing below it.
function EqTrainingHooks:jumpRaycastCallback(hitObjectId, x, y, z, distance)
    if hitObjectId == nil or hitObjectId == 0 then return true end
    if g_currentMission.terrainRootNode ~= nil and hitObjectId == g_currentMission.terrainRootNode then return true end
    local object = g_currentMission.getNodeObject ~= nil and g_currentMission:getNodeObject(hitObjectId) or nil
    if object ~= nil and object == probe.vehicle then return true end
    probe.height, probe.node, probe.x, probe.z = y, hitObjectId, x, z
    probe.name = getName ~= nil and getName(hitObjectId) or tostring(hitObjectId)
    local ok, showJump = EqLog.try("EqTrainingHooks.jumpRaycastCallback isShowJump", EqTrainingHooks.isShowJump, hitObjectId)
    probe.showJump = ok and showJump or false
    return false
end


--- @return number collision mask for things a horse can jump: anything but the ground
local function jumpMask()
    local mask = 0
    for _, name in ipairs({ "DEFAULT", "STATIC_OBJECT", "BUILDING", "DYNAMIC_OBJECT", "TREE", "PLACEMENT_BLOCKING" }) do
        if CollisionFlag ~= nil and CollisionFlag[name] ~= nil then mask = mask + CollisionFlag[name] end
    end
    return mask
end


--- How tall the thing under one point is, if there is one.
--- @param up number|nil metres above y the ray starts (JUMP_RAY_UP)
--- @return number|nil height above the ground in metres, string|nil name, boolean show jump,
---   number|nil the top's world height, number|nil the collision hit
local function obstacleAt(vehicle, x, y, z, up)
    local ground = getTerrainHeightAtWorldPos(g_currentMission.terrainRootNode, x, y, z)
    up = up or EqTrainingHooks.JUMP_RAY_UP
    probe.vehicle, probe.height, probe.name, probe.showJump, probe.node = vehicle, nil, nil, false, nil
    raycastAll(x, y + up, z, 0, -1, 0, EqTrainingHooks.JUMP_RAY_LENGTH + up - EqTrainingHooks.JUMP_RAY_UP,
        "jumpRaycastCallback", EqTrainingHooks, jumpMask())
    probe.vehicle = nil
    if probe.height == nil then return nil end
    return probe.height - ground, probe.name, probe.showJump, probe.height, probe.node
end


--- The tallest thing under the horse's body, if there is one.
--- @param vehicle table
--- @return number|nil height above the ground in metres, string|nil name, boolean show jump
---   (any ray over a show jump at least JUMP_MIN_HEIGHT tall)
local function obstacleBelow(vehicle)
    if raycastAll == nil or vehicle.rootNode == nil then return nil end
    local best, bestName, showJump = nil, nil, false
    local function look(along, across)
        local x, y, z = localToWorld(vehicle.rootNode, across, 0, along)
        local height, name, isShowJump = obstacleAt(vehicle, x, y, z)
        if height ~= nil and (best == nil or height > best) then best, bestName = height, name end
        if isShowJump and height ~= nil and height >= EqTrainingHooks.JUMP_MIN_HEIGHT then showJump = true end
    end
    for _, along in ipairs(EqTrainingHooks.JUMP_RAYS_ALONG) do look(along, 0) end
    for _, across in ipairs(EqTrainingHooks.JUMP_RAYS_ACROSS) do look(0, across) end
    return best, bestName, showJump
end


--- How far the horse's hooves are above the top of what is under its legs: negative when its
--- legs are down in it. Nil with nothing JUMP_MIN_HEIGHT tall under them.
--- @param vehicle table
--- @return number|nil metres, number|nil the collision it is over the least, number|nil world x
---   and number|nil z of that ray
local function legClearance(vehicle)
    if raycastAll == nil or vehicle.rootNode == nil then return nil end
    local _, hoof, _ = getWorldTranslation(vehicle.rootNode)
    local least, leastNode, leastX, leastZ = nil, nil, nil, nil
    local function look(along, across)
        local x, y, z = localToWorld(vehicle.rootNode, across, 0, along)
        local height, _, _, top, node = obstacleAt(vehicle, x, y, z, EqTrainingHooks.CLIP_RAY_UP)
        if height ~= nil and height >= EqTrainingHooks.JUMP_MIN_HEIGHT and (least == nil or hoof - top < least) then
            least, leastNode, leastX, leastZ = hoof - top, node, x, z
        end
    end
    for _, along in ipairs(EqTrainingHooks.JUMP_RAYS_ALONG) do
        if math.abs(along) <= EqTrainingHooks.CLIP_REACH then look(along, 0) end
    end
    for _, across in ipairs(EqTrainingHooks.JUMP_RAYS_ACROSS) do look(0, across) end
    return least, leastNode, leastX, leastZ
end


--- @param clearance number|nil from legClearance
--- @return boolean true when the legs clip the jump
function EqTrainingHooks.isClip(clearance)
    return clearance ~= nil and clearance < EqTrainingHooks.CLIP_CLEARANCE
end


--- @param clearance number|nil from legClearance
--- @return boolean true when the hooves are on (or just over) the top: a pole there falls
---   (EqPoles.onClip leaves anything that isn't one of our poles alone)
function EqTrainingHooks.isOnPole(clearance)
    return clearance ~= nil and clearance < EqTrainingHooks.POLE_STAND
end


--- @param result string|nil from EqTraining.knockCombo
local function popKnock(result)
    -- A knock only shows as the combo bar dropping: a "-3 s" popup read like losing stats.
    if result == "lost" then EqTrainingHud.pop("jumpLost") end
end


local judgeJump

--- Follow a jump through the air and judge it once the horse has landed and settled.
--- @param vehicle table
--- @param spec table spec_rideable
--- @param sheet table
--- @param worn boolean
local function trackJump(vehicle, spec, sheet, worn)
    local jump = spec.eqJump
    if jump == nil then return end
    local now = g_time or 0
    local age = now - jump.startedAt
    if (spec.haltTimer or 0) > 0 then jump.crashed = true end
    -- A jumping horse flies through our show jumps' poles, knocking off each one its legs pass
    -- through (EqPoles). Its poles' collision is off then, so the jump rays miss them: the jump
    -- reports its own height.
    local okFly, _, poleHeight = EqLog.try("EqTrainingHooks.trackJump EqPoles.flyThrough", EqPoles.flyThrough, vehicle)
    if okFly and poleHeight ~= nil and jump.landedAt == nil and poleHeight > jump.best then
        jump.best, jump.over, jump.showJump = poleHeight, "show jump", true
    end

    local height, name, showJump = obstacleBelow(vehicle)
    if jump.landedAt == nil then
        local inAir
        if spec.isOnGround ~= nil then
            inAir = not spec.isOnGround
        else
            inAir = age < EqTrainingHooks.JUMP_FALLBACK_MS
        end
        if inAir then
            jump.airborne = true
            -- Over (or by) one of our show jumps: only its poles falling make a rail (judgeJump).
            if jump.ours == nil then
                local ok, ours = EqLog.try("EqTrainingHooks.trackJump EqPoles.nearest", EqPoles.nearest, vehicle)
                if ok and ours ~= nil then jump.ours = ours end
            end
            if height ~= nil and height > jump.best then jump.best, jump.over = height, name end
            if showJump then jump.showJump = true end
            local clearance, node, hitX, hitZ = legClearance(vehicle)
            if clearance ~= nil and (jump.clearance == nil or clearance < jump.clearance) then jump.clearance = clearance end
            if EqTrainingHooks.isClip(clearance) then
                jump.clipped = true
                -- One of our show jumps' poles falls as it is hit (EqPoles).
                EqLog.try("EqTrainingHooks.trackJump EqPoles.onClip", EqPoles.onClip, node, vehicle, hitX, hitZ)
            end
            if age < EqTrainingHooks.JUMP_TIMEOUT_MS then return end
        elseif not jump.airborne and age < 500 then
            return
        end
        jump.landedAt = now
    end

    -- Settling: standing on the obstacle or stopping dead after landing spoils the jump. Only
    -- on the ground: in the air again, the horse is over the next obstacle, not on this one.
    if spec.isOnGround ~= false and height ~= nil and height >= EqTrainingHooks.JUMP_MIN_HEIGHT then
        jump.onTop = true
        -- Landed on one of our show jumps' poles: it falls under the horse (EqPoles).
        local clearance, node, hitX, hitZ = legClearance(vehicle)
        if EqTrainingHooks.isClip(clearance) or EqTrainingHooks.isOnPole(clearance) then
            EqLog.try("EqTrainingHooks.trackJump EqPoles.onClip landed", EqPoles.onClip, node, vehicle, hitX, hitZ)
        end
    end
    local speed = math.abs(spec.currentSpeed or 0)
    if jump.speed > 0 and speed < jump.speed * EqTrainingHooks.JUMP_KNOCK_SPEED_SHARE then jump.knocked = true end
    if now - jump.landedAt < EqTrainingHooks.JUMP_SETTLE_MS then return end

    judgeJump(spec, sheet, worn, jump, speed, now, vehicle)
end


--- Score a landed jump: cleared, cleared with a knock, landed on top, or nothing under it.
--- @param spec table
--- @param sheet table
--- @param worn boolean
--- @param jump table spec.eqJump
--- @param speed number current speed, m/s
--- @param now number g_time
--- @param vehicle table
judgeJump = function(spec, sheet, worn, jump, speed, now, vehicle)
    local age = now - jump.startedAt
    spec.eqJump = nil
    local high = jump.best >= EqTrainingHooks.JUMP_MIN_HEIGHT
    local cleared = high and not jump.onTop and not jump.crashed and not jump.knocked
    local why = ""
    if high and not cleared then
        why = jump.crashed and ", crashed" or jump.knocked and ", hit it (slowed from %.1f to %.1f m/s)" or ", landed on top of it"
        why = string.format(why, jump.speed, speed)
    end
    local legs = jump.clearance ~= nil and string.format(", hooves %.2f m over its top%s", jump.clearance, jump.clipped and ": clipped" or "") or ""
    Log:info("Jump: %s (tallest thing under the horse %.2f m '%s'%s%s%s, %d ms, ground flag %s, take-off at a %s)",
        cleared and "cleared" or (high and not jump.onTop) and "cleared with a knock" or "nothing cleared", jump.best, tostring(jump.over),
        jump.showJump and ", a show jump" or "", why, legs, age, tostring(spec.isOnGround ~= nil), tostring(jump.gait))
    -- A show jumping round (EqCourseHooks) hears how the fence went: the horse's legs clipping
    -- the jump, knocking it or landing on top of it is a rail, whatever the jump is (a show jump
    -- or anything flagged). A crash (into the arena wall, say) is no rail unless the legs
    -- clipped the jump on the way: running into things is penalty enough (James, 2026-10-27).
    -- Over one of our show jumps only a pole falling is a rail, as in a real round (James,
    -- 2026-10-29: poles knocked with no fault, faults with no pole down): the pole tells the
    -- round itself (EqPoles.knock), so the jump only says the fence is done.
    local rail = high and (jump.clipped or (not jump.crashed and (jump.knocked or jump.onTop)))
    if jump.ours ~= nil then rail = false end
    EqCourseHooks.onJumpJudged(cleared and "clear" or rail and "knock" or "nothing")
    if cleared then
        local mult = EqTraining.clearJump(sheet, worn, jump.showJump)
        if mult ~= nil then EqTrainingHud.pop("jump", mult) end
    elseif high and not jump.onTop then
        -- Hitting the obstacle on the way over costs combo time, but the jump still counts
        -- unless that ran the combo out (clearJump then refuses it).
        local knock = EqTraining.knockCombo(sheet)
        local mult = knock ~= "lost" and EqTraining.clearJump(sheet, worn, jump.showJump) or nil
        if mult ~= nil then EqTrainingHud.pop("jump", mult) else popKnock(knock) end
    elseif high then
        -- Landing on top of the obstacle doesn't count, and costs combo time.
        popKnock(EqTraining.knockCombo(sheet))
    else
        EqTraining.emptyJump(sheet, worn)
    end
end


--- The routine's name for what the horse is doing: a gait, a halt, or a turn at a walk or trot.
--- @param vehicle table
--- @param spec table
--- @return string|nil steer left or right while the rider holds a steering key
local function steerInput(spec)
    -- axisSteer is the local rider's key; on a server the remote rider's comes as axisSteerSend.
    -- The base game may clear both once it has used them, so fall back on the turn rate it set
    -- from them (currentTurnSpeed, positive turning left; it follows the key, not the heading).
    local values = spec.inputValues
    local axis, source = values.axisSteer or 0, "axisSteer"
    if axis == 0 then axis, source = values.axisSteerSend or 0, "axisSteerSend" end
    if axis == 0 and type(spec.currentTurnSpeed) == "number" and (spec.maxTurnSpeed or 0) > 0 then
        axis, source = -spec.currentTurnSpeed / spec.maxTurnSpeed, "currentTurnSpeed"
    end
    local steer = nil
    if axis <= -EqTrainingHooks.STEER_MIN then steer = "left" elseif axis >= EqTrainingHooks.STEER_MIN then steer = "right" end
    if steer ~= spec.eqSteer and steer ~= nil then
        Log:info("Steer: %s from %s (axisSteer %s, axisSteerSend %s, currentTurnSpeed %s)", steer, source,
            tostring(values.axisSteer), tostring(values.axisSteerSend), tostring(spec.currentTurnSpeed))
    end
    if not EqTrainingHooks.loggedInputs then
        EqTrainingHooks.loggedInputs = true
        for key, value in pairs(values) do Log:info("Rideable input %s = %s", tostring(key), tostring(value)) end
    end
    spec.eqSteer = steer
    return steer
end


--- @return boolean true when the routine runs: it only asks for moves where the rider sees them
--- Log a dressage test or routine that just ended early, and why (James, 2026-11-19: a test
--- ended with nothing in the log). breakRoutine has already cleared the routine, so the test's
--- run is passed in from before.
--- @param routine table sheet.routine
--- @param run table|nil the test's run, if it was a test of figures
--- @param why string
local function logLost(routine, run, why)
    if run ~= nil then
        Log:info("Dressage test: lost (%s), movement %d/%d, errors %d", why, (run.cur or 1) - 1, #run.test.moves, run.errors or 0)
    else
        Log:info("Dressage routine: lost (%s)", why)
    end
end


local function routineShown()
    local view = EqTrainingHooks.getView()
    return view == "freestyle" or view == "temperament" or view == "condensed"
end


-- A jump (and the stumble after landing) can knock the gait or speed down for a moment. A
-- rider sometimes has to jump to keep the pace, so exertion (and the jump combo clock) carry on
-- at the gait from before take-off until this long after landing.
EqTrainingHooks.JUMP_PACE_HOLD_MS = 1500

local PACE_GAITS = { trot = true, canter = true, gallop = true }

--- @param spec table
--- @param gait string the gait this frame
--- @param now number g_time
--- @return string gait for exertion and the jump combo
local function paceGait(spec, gait, now)
    local held = spec.eqJumpGait
    if held == nil or not PACE_GAITS[held] then return gait end
    if spec.eqJump == nil and now > (spec.eqJumpHoldUntil or 0) then
        spec.eqJumpGait = nil
        return gait
    end
    return held
end


-- The base game's jump has the same lift (spec_rideable.jumpHeight, 2 m) at every gait, so a
-- canter (top speed 5 m/s against the gallop's 10) covers about half the distance and often
-- lands on the obstacle. A canter jumps CANTER_JUMP_SHARE higher, for longer in the air, and
-- the horse speeds up ACCELERATION_SHARE faster (maxAcceleration, 5 m/s2 in the base game) so
-- switching between canter and gallop is quicker. On top of that the horse's stats change how
-- it rides (EqTraining.handling): speed sets its top speeds, agility its jump and turn rate,
-- temperament its acceleration and how long it stands after a crash.
-- Raised from 1.65 when every jump was lowered (EqJump.HEIGHT_SHARE), so the canter, the show
-- jumping gait, loses less height than the gallop.
EqTrainingHooks.CANTER_JUMP_SHARE = 1.8
EqTrainingHooks.ACCELERATION_SHARE = 1.6
-- Gravity, the push-off before a jump and the collected (Ctrl) jump: EqJump.
-- A real horse picks where to land: in the air it turns this many times as fast as on the ground.
EqTrainingHooks.AIR_TURN_SHARE = 1.6
-- The base game hardly turns a horse in the air however fast it may (James, 2026-10-27: still
-- super sluggish), so while A or D is held in the air we turn it ourselves as well, at this
-- share of its ground turn rate.
EqTrainingHooks.AIR_TURN_EXTRA = 1.2

--- Turn the horse in the air from the steering keys (A left, D right), on top of the base game.
--- @param spec table spec_rideable
--- @param dt number ms
function EqTrainingHooks.airTurn(spec, dt)
    if type(spec.currentTurnAngle) ~= "number" or spec.eqBaseTurnSpeed == nil then return end
    local axis = spec.inputValues ~= nil and (spec.inputValues.axisSteer or 0) or 0
    if axis == 0 and Input ~= nil and Input.isKeyPressed ~= nil and Input.KEY_a ~= nil and Input.KEY_d ~= nil then
        axis = (Input.isKeyPressed(Input.KEY_d) and 1 or 0) - (Input.isKeyPressed(Input.KEY_a) and 1 or 0)
    end
    if axis == 0 then return end
    -- currentTurnAngle grows turning left; a right axis is positive.
    spec.currentTurnAngle = spec.currentTurnAngle - axis * spec.eqBaseTurnSpeed * EqTrainingHooks.AIR_TURN_EXTRA * dt / 1000
    if not spec.eqAirTurnLogged then
        spec.eqAirTurnLogged = true
        Log:info("Air turn: steering %s in the air (axisSteer %s)", axis > 0 and "right" or "left", tostring(spec.inputValues.axisSteer))
    end
end

-- Only jumps within this many metres are turned into the horse's space each frame.
EqTrainingHooks.AIM_LIST_RADIUS = 45

--- The jump temperament aims for: a round's next fence (fence 1 in its countdown), and nothing
--- outside a round (James, 2026-10-31: hard to tell what you're aiming for otherwise, and it
--- pulled him toward another jump).
--- @return table { fence } or {}
local function aimJumps()
    local round = EqCourseHooks ~= nil and EqCourseHooks.round or nil
    local sj = round ~= nil and round.sj or nil
    if sj ~= nil and (sj.state == "countdown" or sj.state == "go" or sj.state == "running") then
        local jumps = round.course ~= nil and round.course.jumps or nil
        local fence = jumps ~= nil and jumps[sj.state == "running" and (sj.next or 1) or 1] or nil
        if fence ~= nil and fence.ax ~= nil and fence.bx ~= nil then return { fence } end
    end
    return {}
end

--- Temperament aims the horse at the middle of the jump ahead when it is pointed off centre
--- (EqJump.aim). On the ground at a trot, canter or gallop, never in a dressage test.
--- @param vehicle table
--- @param spec table spec_rideable
--- @param record table|nil
--- @param sheet table
--- @param gait string
--- @param dt number ms
function EqTrainingHooks.aimAtJump(vehicle, spec, record, sheet, gait, dt)
    if gait ~= "trot" and gait ~= "canter" and gait ~= "gallop" then return end
    if type(spec.currentTurnAngle) ~= "number" or vehicle.rootNode == nil then return end
    local routine = sheet.routine
    if routine ~= nil and routine.active and routine.kind == "markers" then return end
    local temperament = record ~= nil and record.trained ~= nil and record.trained.temperament or nil
    if EqJump.aimStrength(temperament) <= 0 then return end
    local x, _, z = getWorldTranslation(vehicle.rootNode)
    local radius = EqTrainingHooks.AIM_LIST_RADIUS
    local near = {}
    for _, jump in ipairs(aimJumps()) do
        local jx, jz = jump.x or jump.ax, jump.z or jump.az
        if math.abs(jx - x) < radius and math.abs(jz - z) < radius then
            local ax, _, az = worldToLocal(vehicle.rootNode, jump.ax, 0, jump.az)
            local bx, _, bz = worldToLocal(vehicle.rootNode, jump.bx, 0, jump.bz)
            table.insert(near, { ax = ax, az = az, bx = bx, bz = bz })
        end
    end
    if #near == 0 then spec.eqAiming = nil return end
    local values = spec.inputValues or {}
    local axis = values.axisSteer or 0
    if axis == 0 then axis = values.axisSteerSend or 0 end
    if axis == 0 and Input ~= nil and Input.isKeyPressed ~= nil and Input.KEY_a ~= nil and Input.KEY_d ~= nil then
        axis = (Input.isKeyPressed(Input.KEY_d) and 1 or 0) - (Input.isKeyPressed(Input.KEY_a) and 1 or 0)
    end
    local rate, _, offset = EqJump.aim(near, temperament, axis)
    if rate == 0 then spec.eqAiming = nil return end
    -- currentTurnAngle grows turning left, as rate does.
    spec.currentTurnAngle = spec.currentTurnAngle + rate * dt / 1000
    if not spec.eqAiming then
        spec.eqAiming = true
        Log:info("Jump aim: temperament %.0f turns %s toward the middle (offset %.2f of half the jump, %.0f deg/s)",
            temperament or 50, rate > 0 and "left" or "right", offset or 0, math.deg(math.abs(rate)))
    end
end

--- Set the base game's jump height, acceleration, top speeds and turn rate for the gait and
--- the horse, before it jumps. The base values are kept on the spec the first time.
--- @param spec table spec_rideable
--- @param gait string
--- @param record table|nil the ridden horse's EqHorseRecord
--- @param sheet table the horse's training sheet (its exertion sets the gallop's pace)
local function tuneRiding(spec, gait, record, sheet)
    local trained = record ~= nil and record.trained or {}
    if spec.eqSize == nil then
        spec.eqSize = EqBreeds.sizeOf(spec.cluster)
        Log:info("Riding size: %s", spec.eqSize)
    end
    local handling = EqTraining.handling(trained.speed, trained.agility, trained.temperament, spec.eqSize)
    if type(spec.jumpHeight) == "number" then
        spec.eqBaseJumpHeight = spec.eqBaseJumpHeight or spec.jumpHeight
        -- The gallop's jump, which a collected jump is measured against.
        spec.eqGallopJumpHeight = spec.eqBaseJumpHeight * handling.jump * EqJump.HEIGHT_SHARE
        spec.jumpHeight = spec.eqGallopJumpHeight * (gait == "canter" and EqTrainingHooks.CANTER_JUMP_SHARE or 1)
    end
    if type(spec.maxAcceleration) == "number" then
        spec.eqBaseAcceleration = spec.eqBaseAcceleration or spec.maxAcceleration
        spec.maxAcceleration = spec.eqBaseAcceleration * EqTrainingHooks.ACCELERATION_SHARE * handling.acceleration
    end
    if type(spec.maxDeceleration) == "number" then
        spec.eqBaseDeceleration = spec.eqBaseDeceleration or spec.maxDeceleration
        spec.maxDeceleration = spec.eqBaseDeceleration * handling.brake
    end
    spec.eqCrashHaltMs = EqTrainingHooks.CRASH_HALT_MS * handling.crashHalt

    if type(spec.maxTurnSpeed) == "number" then
        spec.eqBaseTurnSpeed = spec.eqBaseTurnSpeed or spec.maxTurnSpeed
        spec.maxTurnSpeed = spec.eqBaseTurnSpeed * handling.turn
    end
    -- Above a walk the base game turns no tighter than each gait's minimum radius, so the turn
    -- rate alone hardly shows (James, 2026-10-27): the radii shrink by the same factor.
    if type(spec.minTurnRadius) == "table" then
        if spec.eqBaseTurnRadius == nil then
            spec.eqBaseTurnRadius, spec.minTurnRadius = spec.minTurnRadius, {}
            local listed = {}
            for key, value in pairs(spec.eqBaseTurnRadius) do
                spec.minTurnRadius[key] = value
                table.insert(listed, string.format("%s=%s", tostring(key), tostring(value)))
            end
            Log:info("Base turn radii: %s", table.concat(listed, ", "))
        end
        for key, value in pairs(spec.eqBaseTurnRadius) do
            if type(value) == "number" then spec.minTurnRadius[key] = value / handling.turn end
        end
    end
    if type(spec.topSpeeds) == "table" then
        if spec.eqBaseTopSpeeds == nil then
            -- Our own table, in case the base game shares one between horses.
            spec.eqBaseTopSpeeds, spec.topSpeeds = spec.topSpeeds, {}
            for key, value in pairs(spec.eqBaseTopSpeeds) do spec.topSpeeds[key] = value end
        end
        -- Forward gaits only: backing up stays at the base game's pace. The gallop's pace
        -- (Recovering, Pushing, Sprinting) sets its share of the gallop's speed.
        local pace = EqExertion.speedShare(sheet.exertion, trained.speed)
        local gallop = Rideable.GAITTYPES ~= nil and Rideable.GAITTYPES.GALLOP or nil
        for key, value in pairs(spec.eqBaseTopSpeeds) do
            if type(value) == "number" then
                local share = key == gallop and pace or 1
                spec.topSpeeds[key] = value > 0 and value * handling.speed * share or value
            end
        end
    end
    local shown = string.format("%s/%s/%s", tostring(trained.speed), tostring(trained.agility), tostring(trained.temperament))
    if spec.eqHandlingFor ~= shown then
        spec.eqHandlingFor = shown
        Log:info("Handling: speed %.0f (top speeds x%.2f), agility %.0f (jump x%.2f, turn rate x%.2f), "
            .. "temperament %.0f (acceleration x%.2f, crash stop %d ms), brakes x%.2f (maxDeceleration %s)",
            trained.speed or 50, handling.speed, trained.agility or 50, handling.jump, handling.turn,
            trained.temperament or 50, handling.acceleration, math.floor(spec.eqCrashHaltMs), handling.brake,
            tostring(spec.maxDeceleration))
    end
end


--- Appended to Rideable:updateRiding (server, every frame while ridden).
--- The horse's heading (radians) from its root node, or nil.
local function headingOf(vehicle)
    if vehicle.rootNode == nil or localDirectionToWorld == nil then return nil end
    local dirX, _, dirZ = localDirectionToWorld(vehicle.rootNode, 0, 0, 1)
    if dirX == nil or (dirX == 0 and dirZ == 0) then return nil end
    return math.atan2(dirX, dirZ)
end


--- A temperament combo move's name: "Trot", "Piaffe", "Big turn left (Canter)".
--- @param key string EqTemperament move key
--- @return string
function EqTrainingHooks.temperMoveName(key)
    local textKey, gaitKey = EqTemperament.nameKeys(key)
    local text = g_i18n:getText(textKey)
    if gaitKey ~= nil then text = string.format(text, g_i18n:getText(gaitKey)) end
    return text
end


-- How long "Done recently: Trot" shows on the panel after a repeated move.
EqTrainingHooks.STALE_SHOW_MS = 2500

--- The temperament combo's rows (like the jump combo's): the multiplier and its bar in
--- Freestyle and Temperament; in Temperament also the moves done recently (which won't count
--- again yet), or how to start one and where a dressage test is.
--- @param rows table
--- @param state table EqTemperament state
--- @param view string
function EqTrainingHooks.temperRows(rows, state, view)
    local color = EqTrainingHud.STAT_COLOR.temperament
    local focused = view == "temperament"
    if state ~= nil and state.count > 0 and (view == "freestyle" or focused) then
        table.insert(rows, { left = string.format(g_i18n:getText("eq_train_temperCombo"), EqTemperament.mult(state)), leftColor = color,
            right = focused and string.format("%d s", math.ceil(state.timer)) or nil })
        table.insert(rows, { bar = state.timer / EqTemperament.COMBO_SECONDS, color = color })
        if focused then
            if state.stale ~= nil and (g_time or 0) - (state.staleAt or 0) < EqTrainingHooks.STALE_SHOW_MS then
                table.insert(rows, { left = string.format(g_i18n:getText("eq_train_temperStale"), EqTrainingHooks.temperMoveName(state.stale)),
                    leftColor = EqTrainingHud.COLOR.grey })
            end
            -- The last moves, newest first: none of them counts again yet. One per line, as the
            -- panel doesn't wrap.
            for i, key in ipairs(state.recent) do
                table.insert(rows, { left = EqTrainingHooks.temperMoveName(key), leftColor = EqTrainingHud.COLOR.grey,
                    right = i == 1 and g_i18n:getText("eq_train_temperRecent") or nil, rightColor = EqTrainingHud.COLOR.grey })
            end
        end
    elseif focused then
        table.insert(rows, { left = g_i18n:getText("eq_train_temperNone"), leftColor = EqTrainingHud.COLOR.grey })
        table.insert(rows, { left = g_i18n:getText("eq_train_routine_none"), leftColor = EqTrainingHud.COLOR.grey })
    end
end


--- One frame of the temperament combo (EqTemperament): what the horse does now in, its pops out.
--- A dressage test (or the test editor) owns temperament while it runs, so the combo stops.
--- @param pace string the gait, held through a jump (paceGait)
--- @param crashed boolean true the frame the horse ran into something
function EqTrainingHooks.temperamentStep(vehicle, spec, sheet, pace, worn, crashed, dt, now)
    local state = sheet.temper
    if sheet.routine.active or EqDressageEditor.isEditing() then
        EqTemperament.reset(state)
        spec.eqHeading = nil
        return
    end
    local heading = headingOf(vehicle)
    local turned = 0
    if heading ~= nil and spec.eqHeading ~= nil then
        turned = heading - spec.eqHeading
        if turned > math.pi then turned = turned - 2 * math.pi elseif turned < -math.pi then turned = turned + 2 * math.pi end
    end
    spec.eqHeading = heading
    local okKey, lateral = EqLog.try("EqTrainingHooks lateralNow", EqTrainingHooks.lateralNow, vehicle, spec)
    local event, key = EqTemperament.step(state, { gait = pace, lateral = okKey and lateral or nil, steer = steerInput(spec),
        turned = turned, crashed = crashed, jumping = spec.eqJump ~= nil, now = now }, dt)
    if event == "move" then
        local mult = EqTemperament.mult(state)
        local okName, name = EqLog.try("EqTrainingHooks temperMoveName", EqTrainingHooks.temperMoveName, key)
        EqTrainingHud.pop("temper", mult, okName and name or nil)
        Log:info("Temperament combo: %s, x%d", key, mult)
    elseif event == "stale" then
        Log:info("Temperament combo: %s done recently, no change (x%d)", key, EqTemperament.mult(state))
    elseif event == "lost" then
        EqTrainingHud.pop("temperLost")
        Log:info("Temperament combo lost (%s)", crashed and "crash" or pace == "gallop" and "gallop" or "bar ran out")
    end
    EqTemperament.train(state, sheet, worn, dt)
end


function EqTrainingHooks.onUpdateRiding(vehicle, dt)
    local spec = vehicle.spec_rideable
    if spec == nil then return end
    -- Dressage markers lose their collision while anyone rides.
    EqDressageHooks.ridingSeen = g_time

    local id = getRiddenId(spec)
    if id == nil then return end
    local record = EqRegistry.getById(id)
    local sheet = EqTrainingHooks.getSheet(id)
    -- Nobody in the saddle (the rider got off or switched to another horse or vehicle; the
    -- base game still updates a horse left out): a routine or test ends at once, the jump
    -- combo goes and nothing trains (James, 2026-10-27: a test ran on, faulting, while he was
    -- on another horse).
    if vehicle.getIsControlled ~= nil and not vehicle:getIsControlled() then
        -- Left in the air, our pull stays on until it lands: the jump's lift was worked out for it,
        -- and the base game's weaker pull sent a horse left mid-jump sky high (James, 2026-10-31).
        if spec.eqBaseGravity ~= nil then
            if spec.isOnGround == false and type(spec.currentSpeedY) == "number" then
                spec.gravity = EqJump.gravity(spec.currentSpeedY, false)
                local capped = EqJump.fallCap(spec.currentSpeedY, false, spec.gravity, dt)
                if capped ~= nil then spec.currentSpeedY = capped end
                if not spec.eqLeftInAir then
                    spec.eqLeftInAir = true
                    Log:info("Jump: rider left in the air (rising at %.1f m/s), our pull kept till it lands", spec.currentSpeedY)
                end
            else
                spec.gravity = spec.eqBaseGravity
                spec.eqLeftInAir = nil
            end
        end
        spec.eqLaunch = nil
        EqLog.try("EqBreath stop", EqBreath.stop, vehicle)
        -- A dressage test that counts in your own event: "GET ON YOUR HORSE" for a few seconds,
        -- back on carries on, else it is eliminated and can't be ridden again (James, 2026-11-01).
        local routine = sheet.routine
        if routine ~= nil and routine.active and routine.kind == "path" and routine.competing and routine.path ~= nil and routine.path.started then
            local now = g_time or 0
            if routine.offAt == nil or now < routine.offAt then
                routine.offAt = now
                EqTrainingHud.getOn = { at = now, ms = EqCourseHooks.OFF_GRACE_MS }
                Log:info("Dressage test: rider off in a test that counts, %d s to get back on", EqCourseHooks.OFF_GRACE_MS / 1000)
            end
            if now - routine.offAt < EqCourseHooks.OFF_GRACE_MS then return end
            routine.offAt, EqTrainingHud.getOn = nil, nil
            Log:info("Dressage test: rider stayed off, the test is eliminated")
            if EqHostManager ~= nil then EqLog.try("EqTrainingHooks hosted test", EqHostManager.onTestDone, vehicle, nil, true) end
        end
        local ended = EqTraining.breakRoutine(sheet)
        if EqTemperament.reset(sheet.temper) then ended = true end
        spec.eqHeading = nil
        if EqTraining.loseCombo(sheet) or ended then Log:info("Rider left the horse: routine and jump combo ended") end
        return
    end
    -- Back on in time during a counted test (above): it carries on.
    if sheet.routine ~= nil and sheet.routine.offAt ~= nil then
        Log:info("Dressage test: back on after %.1f s, the test carries on", ((g_time or 0) - sheet.routine.offAt) / 1000)
        sheet.routine.offAt, EqTrainingHud.getOn = nil, nil
    end
    -- Editing a dressage test: the horse stands while the rider picks the figures.
    if EqDressageEditor.holds(vehicle) and spec.inputValues ~= nil and Rideable.GAITTYPES ~= nil then
        spec.inputValues.currentGait = Rideable.GAITTYPES.STILL or spec.inputValues.currentGait
        spec.inputValues.axisSteer = 0
    end
    -- First undo a gait change the exertion system doesn't allow (the base game may have made
    -- it this frame), so the gait below is the one the horse keeps.
    EqTrainingHooks.keepGait(spec, sheet.exertion)

    local gait = getGaitNames()[spec.inputValues.currentGait]
    if gait == nil or math.abs(spec.currentSpeed or 0) < 0.05 then gait = "halt" end
    -- Not while airborne, so the lift a jump started with stays put.
    if spec.eqJump == nil then tuneRiding(spec, gait, record, sheet) end
    -- A harder pull down (EqJump.gravity), the push-off and a collected jump's gather (EqJump.step),
    -- and snappier turning in the air (AIR_TURN_SHARE).
    local airborne = spec.isOnGround == false
    EqTrainingHooks.stepJump(vehicle, spec, dt)
    if spec.eqBaseTurnSpeed ~= nil and airborne ~= spec.eqAirborne then
        local trained = record ~= nil and record.trained or {}
        local handling = EqTraining.handling(trained.speed, trained.agility, trained.temperament, spec.eqSize)
        spec.maxTurnSpeed = spec.eqBaseTurnSpeed * handling.turn * (airborne and EqTrainingHooks.AIR_TURN_SHARE or 1)
    end
    -- After a drop, does the horse leave the ground again (a bounce that replays the landing)?
    if airborne and spec.eqAirborne == false and spec.eqDropLandedAt ~= nil and (g_time or 0) - spec.eqDropLandedAt < 1500 then
        Log:info("Jump: off the ground again %d ms after landing a drop", (g_time or 0) - spec.eqDropLandedAt)
        spec.eqDropLandedAt = nil
    end
    spec.eqAirborne = airborne
    EqExertion.setAir(sheet.exertion, airborne)
    if airborne then
        EqTrainingHooks.airTurn(spec, dt)
    else
        EqLog.try("EqTrainingHooks.aimAtJump", EqTrainingHooks.aimAtJump, vehicle, spec, record, sheet, gait, dt)
    end

    local now = g_time or 0
    local stamina = record ~= nil and record.trained.stamina or nil
    if sheet.clock ~= nil and now - sheet.clock > 1000 then
        -- A pause or a menu while in the saddle: the horse rests, a dressage test waits.
        local routine = sheet.routine
        if routine ~= nil and routine.active then
            Log:info("Dressage %s: %.1f s without a riding update (paused?), it carries on",
                routine.kind == "path" and "test" or "routine", (now - sheet.clock) / 1000)
        end
        EqTraining.rest(sheet, now - sheet.clock, stamina, true)
    end
    sheet.clock = now

    local worn = isTired(spec.cluster)
    local pace = paceGait(spec, gait, now)
    local ex = sheet.exertion
    local wasGalloping = EqExertion.isGalloping(ex)
    local event = EqExertion.step(ex, pace, dt, stamina)
    if event ~= nil then EqTrainingHooks.onExertionEvent(event, ex) end
    if not wasGalloping and EqExertion.isGalloping(ex) then Log:info("Exertion: galloping, pushing (exertion %.0f%%)", ex.value) end
    -- Stamina and speed train from how well the gallop is ridden.
    local speedMult, speedGain = EqTraining.speedStep(sheet, dt, worn)
    if speedMult ~= nil and ex.mode == "sprint" then
        Log:info("Speed: riding bar full mid-Sprint, banked at x%.1f (at %.0f%%), +%.3f effort", speedMult, ex.value, speedGain)
        EqTrainingHud.pop("speedBank", speedMult)
    elseif speedMult ~= nil then
        local last = ex.lastSprint or {}
        Log:info("Speed: Sprint banked at x%.1f (ended at %.0f%%%s), +%.3f effort", speedMult, last.value or 0,
            last.over and ", Fatigued" or "", speedGain)
        if not last.over then EqTrainingHud.pop("speedBank", speedMult) end
    end
    local staminaJudged = EqTraining.staminaStep(sheet, dt, worn)
    -- The horse's breath shows while the band waits at the bottom, and hard while Fatigued.
    local breath = ex.lock ~= nil and "hard" or (ex.mode ~= nil and sheet.stamina.side == "low") and "band" or nil
    EqLog.try("EqBreath", EqBreath.update, vehicle, breath, dt)
    if staminaJudged ~= nil then
        EqTrainingHud.pop("stamina_" .. staminaJudged, sheet.stamina.mult)
        local st = sheet.stamina
        Log:info("Stamina: band %s at %.0f%%, now x%.1f, next band %s %.0f-%.0f%%", staminaJudged, ex.value, st.mult,
            st.side or "-", st.from or 0, st.to or 0)
    end
    -- Blown or exhausted: down to a canter now, not next frame.
    EqTrainingHooks.keepGait(spec, ex)
    spec.eqLastGait = gait

    local wasJumping = spec.eqJump ~= nil
    EqPoles.noteRider(vehicle)
    trackJump(vehicle, spec, sheet, worn)
    if wasJumping and spec.eqJump == nil then spec.eqJumpHoldUntil = now + EqTrainingHooks.JUMP_PACE_HOLD_MS end

    -- The base game stops a horse that runs into something and counts its haltTimer down; we
    -- cut that stop short. A crash costs jump combo time and breaks a routine.
    local halted = (spec.haltTimer or 0) > 0
    local crashedNow = halted and not spec.eqHalted
    if crashedNow then
        local was = spec.haltTimer
        spec.haltTimer = math.min(spec.haltTimer, spec.eqCrashHaltMs or EqTrainingHooks.CRASH_HALT_MS)
        -- A jump still in the air or settling when the horse crashes did not clear.
        if spec.eqJump ~= nil then spec.eqJump.crashed = true end
        Log:info("Crash: the horse ran into something at a %s (haltTimer %s, cut to %s)", gait, tostring(was), tostring(spec.haltTimer))
        spec.eqCrashGraceUntil = now + EqTrainingHooks.CRASH_GRACE_MS
        -- Running into one of our show jumps knocks a pole off it (EqPoles). Without jumping that
        -- is a refusal, not a rail (James, 2026-10-29); in the air it is a rail.
        local refusal = spec.eqJump == nil
        local ok, fell = EqLog.try("EqTrainingHooks crash EqPoles.onCrash", EqPoles.onCrash, vehicle, refusal)
        -- Running into the next fence of a show jumping round is a refusal (EqCourseHooks).
        if refusal or not (ok and fell) then EqCourseHooks.onCrash() end
        local knock = EqTraining.knockCombo(sheet)
        local routine = sheet.routine
        local run = routine.active and routine.kind == "path" and routine.path or nil
        if run ~= nil and run.started then
            -- A dressage test carries on: marks off the movement under way (James, 2026-11-19).
            local crashes = EqDressagePath.crash(run)
            Log:info("Dressage test: crash in movement %d/%d, -%s marks (%d on it)", run.cur, #run.test.moves,
                tostring(EqDressagePath.CRASH_PEN), crashes)
        elseif EqTraining.breakRoutine(sheet) then
            logLost(routine, run, "crash")
            if knock == nil then EqTrainingHud.pop("routineLost") end
        end
        popKnock(knock)
    end
    spec.eqHalted = halted
    -- Getting going again after a crash doesn't drain the combo at the slow-gait rate.
    local comboGait = now < (spec.eqCrashGraceUntil or 0) and "trot" or pace
    if EqTraining.comboTick(sheet, comboGait, dt, spec.eqJump ~= nil) then EqTrainingHud.pop("jumpLost") end
    local coursing = EqCourseHooks.isBusy() or EqDressageEditor.isEditing()
    if routineShown() and not coursing then
        -- Near dressage markers the routine rides between them (EqDressage).
        local okCourse, course = EqLog.try("EqTrainingHooks.onUpdateRiding courseFor", EqDressageHooks.courseFor, vehicle, spec)
        course = okCourse and course or nil
        -- Before a test starts, a course's start line nearer than the arena wins: one prompt
        -- at a time, the nearest (James, 2026-10-29).
        if course ~= nil and not sheet.routine.active then
            local startDistance = EqCourseHooks.beginDistance()
            if startDistance ~= nil and startDistance < EqDressage.startDistance(course) then course = nil end
        end
        -- Ctrl+N / Ctrl+M changed the test waiting at its start: build it again (EqDressageEditor).
        if EqDressageHooks.restartTest then
            EqDressageHooks.restartTest = nil
            local r = sheet.routine
            if course ~= nil and r.active and r.kind == "path" and r.path ~= nil and not r.path.started then
                EqLog.try("EqTrainingHooks restart dressage test", EqDressage.start, r, course, math.random)
            end
        end
        -- A competition test (in your own event) counts when it ends, with its score.
        local before = sheet.routine
        local path = before ~= nil and before.active and before.kind == "path" and before.path or nil
        local competing = path ~= nil and before.competing
        local event = EqTraining.routineStep(sheet, gait, steerInput(spec), dt, worn, math.random, course)
        if competing and (event == "test" or event == "lost") and EqHostManager ~= nil then
            EqLog.try("EqTrainingHooks hosted test", EqHostManager.onTestDone, vehicle, path.percent, event == "lost")
        end
        if path ~= nil then
            -- A test of figures: each movement's mark, errors of course, the score at the end.
            -- The mark with the movement's name under it (James, 2026-11-01: he took the mark
            -- before a passage for the passage's own).
            if event == "done" then
                local move = path.test.moves[path.lastMove or 0]
                local ok, name = false, nil
                if move ~= nil and EqTrainingHooks.figureText ~= nil then ok, name = EqLog.try("EqTrainingHooks mark name", EqTrainingHooks.figureText, move) end
                EqTrainingHud.pop("routineMark", path.lastMark, ok and name or nil)
            elseif event == "fault" then EqTrainingHud.pop("routineError", path.errors)
            elseif event == "test" then EqTrainingHud.pop("routineScore", path.percent)
            elseif event == "lost" then EqTrainingHud.pop("routineLost") end
            if event == "lost" then
                logLost(before, path, path.lostWhy or "away from the arena's markers")
            elseif event ~= nil and event ~= "request" then
                Log:info("Dressage test: %s, movement %d/%d, mark %s, errors %d, %s%%", event, path.cur - 1, #path.test.moves,
                    tostring(path.lastMark), path.errors, tostring(path.percent or EqDressagePath.percent(path)))
            end
            if event == "done" and path.lastDetail ~= nil then Log:info("Dressage mark %s: %s", tostring(path.lastMark), path.lastDetail) end
        elseif event == "done" or event == "bonus" then EqTrainingHud.pop("routine", sheet.routine.mult)
        elseif event == "fault" then EqTrainingHud.pop("routineFault", sheet.routine.faults)
        elseif event == "test" then EqTrainingHud.pop("routineTest")
        elseif event == "lost" then EqTrainingHud.pop("routineLost") end
        if event ~= nil and sheet.routine.kind == "markers" then
            local task = sheet.routine.task
            Log:info("Dressage routine: %s x%d, now %s%s", event, sheet.routine.mult, tostring(sheet.routine.request),
                task ~= nil and task.marker ~= nil and string.format(" %s to %s", task.gait, task.marker.letter) or "")
        end
    elseif not coursing then
        local before = sheet.routine
        local path = before.active and before.kind == "path" and before.path or nil
        if EqTraining.breakRoutine(sheet) then
            logLost(before, path, "training panel switched to a view without the routine")
            EqTrainingHud.pop("routineLost")
        end
    end
    -- A dressage test under way keeps the courses quiet: no start line, hint or countdown.
    EqCourseHooks.dressageActive = sheet.routine.active or EqDressageEditor.isEditing()
    -- Its line on the ground (EqDressageHooks.drawPath).
    EqDressageHooks.pathRun = sheet.routine.active and sheet.routine.kind == "path" and sheet.routine.path or nil
    EqDressageHooks.pathAt = g_time or 0

    -- The temperament combo, anywhere outside a dressage test (EqTemperament, James 2026-11-03):
    -- new gaits, halts, big turns and lateral work strung together; galloping or a crash loses it.
    EqTrainingHooks.temperamentStep(vehicle, spec, sheet, pace, worn, crashedNow, dt, now)

    local share = EqTraining.workStep(sheet, dt)
    if (share < 0.5) ~= (spec.eqCruising == true) then
        spec.eqCruising = share < 0.5
        Log:info("Riding bar: %s (%.0f%% of the usual rate)", spec.eqCruising and "easy riding" or "training", share * 100)
    end
    if worn or gait == "halt" then return end

    sheet.barFactor = EqTraining.ridingBarFactor(stamina, spec.cluster ~= nil and spec.cluster.age or nil)
    EqTraining.addRiding(sheet, gait, dt, share)
    adjustRiding(spec, gait, sheet.barFactor / EqTraining.barShare(sheet, share), dt)
    for kind in pairs(EqFacilityHooks.insideKinds(vehicle)) do EqTraining.addInside(sheet, kind, dt * share) end
end


--- Log, once a game, the base game's riding numbers that look like jump, speed or gait
--- settings, so canter jumps and gait changes can be tuned once we know their names.
local function logRideableFields(spec)
    if EqTrainingHooks.loggedRideable then return end
    EqTrainingHooks.loggedRideable = true
    local function dump(prefix, t, depth)
        local keys = {}
        for key in pairs(t) do if type(key) == "string" or type(key) == "number" then table.insert(keys, key) end end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, key in ipairs(keys) do
            local value, name = t[key], prefix .. tostring(key)
            local lower = name:lower()
            -- Every number straight on the spec (looking for a gravity or fall speed for jumps),
            -- and the riding-looking ones in its tables.
            local wanted = depth == 0 or lower:find("jump") or lower:find("speed") or lower:find("gait") or lower:find("accel")
                or lower:find("decel") or lower:find("velocity") or lower:find("force") or lower:find("grav")
                or lower:find("fall") or lower:find("vertical")
            if (type(value) == "number" or type(value) == "boolean") and wanted then
                Log:info("Rideable field %s = %s", name, tostring(value))
            elseif type(value) == "table" and depth < 2 and key ~= "cluster" and key ~= "actionEvents" then
                dump(name .. ".", value, depth + 1)
            end
        end
    end
    dump("spec_rideable.", spec, 0)
end


--- The base game's gait, kept in line with the exertion system: down to a canter while the
--- horse is blown or exhausted, and back to the gait it had when a change isn't allowed (a gallop
--- that drops to a canter without a double tap, say). Called every frame and after every press.
--- @param spec table spec_rideable
--- @param ex table EqExertion state
function EqTrainingHooks.keepGait(spec, ex)
    local now = inputGait(spec)
    local last = spec.eqInputGait
    spec.eqInputGait = now
    if now == nil then return end
    local forced = EqExertion.forcedGait(ex)
    if forced ~= nil and now == "gallop" then
        setInputGait(spec, forced)
        spec.eqInputGait = forced
        return
    end
    if last ~= nil and last ~= now and not EqExertion.allowGait(ex, last, now) then
        setInputGait(spec, last)
        spec.eqInputGait = last
        Log:info("Gait: kept at %s (asked for %s, exertion %.0f%%, %s)", last, now, ex.value, tostring(ex.mode or ex.lock))
    end
end


--- Popups and log lines for what the exertion system did.
--- @param event string from EqExertion.step or EqExertion.press
--- @param ex table
function EqTrainingHooks.onExertionEvent(event, ex)
    Log:info("Exertion: %s (exertion %.0f%%)", event, ex.value)
    if event == "blown" or event == "spent" or event == "sprint" or event == "fresh" or event == "sprintOver" then
        EqTrainingHud.pop("ex_" .. event)
    end
end


-- The action and the key poll can both see one press, and an action may report a held key
-- every frame: a report of the same key this soon after the last one is the same press.
EqTrainingHooks.KEY_REPEAT_MS = 80
EqTrainingHooks.keyAt = {}

--- The base game ignores gait changes in the air, so a rider tapping to slow down after a jump
--- had to wait for the landing and then overshot (James, 2026-10-27). A forward or back press in
--- the air is queued instead, shown lit on the gait bar, and made the moment the horse lands
--- (applyQueuedGait). Not while galloping, where the keys set the pace, except in a jump from
--- the bottom third of the gallop (EqExertion.airQueue): then a slower gait is queued too, and
--- made on landing once exertion is down to the canter line.
--- @param spec table spec_rideable
--- @param key string "forward" or "back"
--- @param ex table|nil the horse's exertion
function EqTrainingHooks.queueGait(spec, key, ex)
    local types = Rideable.GAITTYPES
    local current = spec.inputValues.currentGait
    if types == nil or current == nil then return end
    if current == types.GALLOP and (ex == nil or not EqExertion.airQueue(ex)) then return end
    local queued = spec.eqQueuedGait
    if queued == nil then
        queued = { from = current, steps = 0 }
        spec.eqQueuedGait = queued
    end
    queued.steps = queued.steps + (key == "forward" and 1 or -1)
    local low = types.STILL or types.WALK
    queued.target = math.max(low, math.min(types.GALLOP, queued.from + queued.steps))
    Log:info("Gait: %s in the air, %s on landing", key, tostring(getGaitNames()[queued.target] or queued.target))
end


--- Make a queued gait change once the horse is on the ground. Called every frame while drawing.
--- @param spec table spec_rideable
function EqTrainingHooks.applyQueuedGait(spec, ex)
    local queued = spec.eqQueuedGait
    if queued == nil or spec.isOnGround == false then return end
    local types = Rideable.GAITTYPES
    if types ~= nil and queued.from == types.GALLOP and queued.target < types.GALLOP and ex ~= nil then
        -- Out of a gallop only once exertion is at the canter line; else the queue goes after
        -- AIR_CANTER_MS and the horse gallops on.
        local now = g_time or 0
        queued.landedAt = queued.landedAt or now
        if ex.value > 0 or ex.clock > ex.dropUntil then
            if now - queued.landedAt > EqExertion.AIR_CANTER_MS then
                spec.eqQueuedGait = nil
                Log:info("Gait: landed at exertion %.0f%%, still galloping", ex.value)
            end
            return
        end
    end
    spec.eqQueuedGait = nil
    if spec.inputValues.currentGait ~= queued.target then
        spec.inputValues.currentGait = queued.target
        Log:info("Gait: landed, now %s", tostring(getGaitNames()[queued.target] or queued.target))
    end
end


--- Forward (W) or back (S): the gallop's pace. Every other key is none of its business.
--- @param vehicle table
--- @param key string "forward" or "back"
--- @param source string what saw it, for the log
function EqTrainingHooks.onGaitKey(vehicle, key, source)
    local now = g_time or 0
    local last = EqTrainingHooks.keyAt[key]
    EqTrainingHooks.keyAt[key] = now
    if last ~= nil and now - last < EqTrainingHooks.KEY_REPEAT_MS then return end
    local spec = vehicle.spec_rideable
    local id = spec ~= nil and getRiddenId(spec) or nil
    local sheet = id ~= nil and EqTrainingHooks.getSheet(id) or nil
    if spec ~= nil and spec.inputValues ~= nil and spec.isOnGround == false then
        EqTrainingHooks.queueGait(spec, key, sheet ~= nil and sheet.exertion or nil)
    end
    if sheet == nil then return end
    local event = EqExertion.press(sheet.exertion, key)
    if event == "tap" then return end
    if event ~= nil then
        Log:info("Gallop key: %s from %s", key, source)
        EqTrainingHooks.onExertionEvent(event, sheet.exertion)
    end
end


--- The sprint key (EQ_SPRINT, left mouse button by default): taps start and keep up a Sprint,
--- so the rider can steer with A/D while sprinting (James, 2026-10-31). A click that turns a
--- help popup's page is not a sprint tap. The left button is also polled (pollSprintButton)
--- until the action has been seen to fire, in case the binding never reaches us.
--- @param vehicle table
--- @param source string what saw it, for the log
function EqTrainingHooks.onSprintAction(vehicle, source)
    if source == "sprint action" then EqTrainingHooks.sprintActionSeen = true end
    local now = g_time or 0
    local last = EqTrainingHooks.sprintAt
    EqTrainingHooks.sprintAt = now
    if last ~= nil and now - last < EqTrainingHooks.KEY_REPEAT_MS then return end
    if EqTrainingHud.isHelpShowing() then
        -- A gamepad's sprint button turns the page (a left click already does, by itself).
        local mouse = Input ~= nil and Input.isMouseButtonPressed ~= nil and Input.MOUSE_BUTTON_LEFT ~= nil
            and Input.isMouseButtonPressed(Input.MOUSE_BUTTON_LEFT) == true
        if source == "sprint action" and not mouse then EqTrainingHud.nextPage() end
        return
    end
    local spec = vehicle.spec_rideable
    local id = spec ~= nil and getRiddenId(spec) or nil
    local sheet = id ~= nil and EqTrainingHooks.getSheet(id) or nil
    if sheet == nil then return end
    local event = EqExertion.sprintTap(sheet.exertion)
    if event ~= nil and event ~= "tap" then
        Log:info("Gallop key: sprint from %s", source)
        EqTrainingHooks.onExertionEvent(event, sheet.exertion)
    end
end


--- The left mouse button itself, polled while drawing until the sprint action is seen to fire.
--- Only a fresh press counts.
--- @param vehicle table
local function pollSprintButton(vehicle)
    if EqTrainingHooks.sprintActionSeen then return end
    if g_gui ~= nil and g_gui:getIsGuiVisible() then return end
    if Input == nil or Input.isMouseButtonPressed == nil or Input.MOUSE_BUTTON_LEFT == nil then return end
    local down = Input.isMouseButtonPressed(Input.MOUSE_BUTTON_LEFT) == true
    if down and not EqTrainingHooks.lmbWasDown then EqTrainingHooks.onSprintAction(vehicle, "left mouse button") end
    EqTrainingHooks.lmbWasDown = down
end


-- Wrapped round the base game's forward and back key actions: the press picks the gallop's pace
-- first (beforeGaitAction), then the base game changes gait, and keepGait undoes a change that
-- isn't allowed (afterGaitAction).

--- @param vehicle table
--- @param key string "forward" or "back"
--- @param inputValue number|nil
function EqTrainingHooks.beforeGaitAction(vehicle, key, inputValue)
    local spec = vehicle.spec_rideable
    if spec == nil or spec.inputValues == nil then return end
    if (inputValue or 0) > 0 then EqTrainingHooks.onGaitKey(vehicle, key, key .. " action") end
    spec.eqInputGait = inputGait(spec)
end


--- @param vehicle table
function EqTrainingHooks.afterGaitAction(vehicle)
    local spec = vehicle.spec_rideable
    if spec == nil or spec.inputValues == nil then return end
    local id = getRiddenId(spec)
    local sheet = id ~= nil and EqTrainingHooks.sheets[id] or nil
    if sheet ~= nil then EqTrainingHooks.keepGait(spec, sheet.exertion) end
end


--- The W and S keys themselves, polled while drawing, in case the actions don't reach us at
--- every gait. Only a fresh press counts.
--- @param vehicle table
local function pollGaitKeys(vehicle)
    local spec = vehicle.spec_rideable
    if spec ~= nil and spec.inputValues ~= nil then
        local id = getRiddenId(spec)
        local sheet = id ~= nil and EqTrainingHooks.sheets[id] or nil
        EqTrainingHooks.applyQueuedGait(spec, sheet ~= nil and sheet.exertion or nil)
    end
    if Input == nil or Input.isKeyPressed == nil or Input.KEY_w == nil then return end
    local down = Input.isKeyPressed(Input.KEY_w) == true
    if down and not EqTrainingHooks.wWasDown then EqTrainingHooks.onGaitKey(vehicle, "forward", "W key") end
    EqTrainingHooks.wWasDown = down
    if Input.KEY_s == nil then return end
    down = Input.isKeyPressed(Input.KEY_s) == true
    if down and not EqTrainingHooks.sWasDown then EqTrainingHooks.onGaitKey(vehicle, "back", "S key") end
    EqTrainingHooks.sWasDown = down
end


--- @return boolean collect (Ctrl / L1 by default, EqRidingInput) held
local function ctrlDown()
    return EqRidingInput.collect()
end


-- Jumps logged with what the horse's animation was given, so James can see what starts the
-- push-off clip (the animation reads the vertical speed and the ground flag, nothing else).
EqTrainingHooks.JUMP_TRACE_COUNT = 6
-- If the jump key doesn't reach the base game while Ctrl is held, Space is read from the key and
-- the jump started by us, when none started this long after the press.
EqTrainingHooks.CTRL_SPACE_WAIT_MS = 120

--- @return string what the animation sees: ground flag and vertical speed
local function animationSeen(spec)
    local params = spec.animationParameters or {}
    local ground = params.onGround ~= nil and tostring(params.onGround.value) or "?"
    local vertical = params.verticalVelocity ~= nil and tonumber(params.verticalVelocity.value) or nil
    return string.format("anim onGround %s, verticalVelocity %s", ground,
        vertical ~= nil and string.format("%.2f", vertical) or "?")
end


--- Turn the base game's jump into a push-off and a launch (EqJump.newLaunch). Called from onJump,
--- after the base game set the launch speed.
--- @param spec table spec_rideable
function EqTrainingHooks.startLaunch(spec)
    if type(spec.currentSpeedY) ~= "number" then return end
    local now = g_time or 0
    spec.eqJumpAt = now
    local collected = EqJump.isCollected(ctrlDown(), spec.eqCtrlAt, now, spec.eqLastGait)
    local collectedSpeedY = nil
    if collected then
        local gallop = spec.eqGallopJumpHeight or spec.jumpHeight or 2
        local share = spec.eqLastGait == "trot" and EqJump.TROT_HEIGHT_SHARE or EqJump.COLLECT_HEIGHT_SHARE
        collectedSpeedY = EqJump.launchSpeed(gallop * share, spec.gravity or -EqJump.GRAVITY)
    end
    local trot = Rideable.GAITTYPES ~= nil and type(spec.topSpeeds) == "table" and spec.topSpeeds[Rideable.GAITTYPES.TROT] or nil
    spec.eqLaunch = EqJump.newLaunch(spec.currentSpeedY, math.abs(spec.currentSpeed or 0), collected, collectedSpeedY, now,
        type(trot) == "number" and trot or nil, spec.eqLastGait)
    if collected then spec.eqCtrlAt = nil end
    spec.eqJumpTraces = (spec.eqJumpTraces or 0) + 1
    spec.eqLaunch.trace = spec.eqJumpTraces <= EqTrainingHooks.JUMP_TRACE_COUNT
    if spec.eqLaunch.trace then
        Log:info("Jump: %s, base lift %.2f m/s, launch %.2f m/s after a %d ms push-off at %.2f m/s, speed %.1f%s (%s)",
            collected and "collected" or "normal", spec.currentSpeedY, spec.eqLaunch.speedY, spec.eqLaunch.pushMs,
            spec.eqLaunch.lift, math.abs(spec.currentSpeed or 0),
            spec.eqLaunch.targetSpeed ~= nil and string.format(" -> %.1f m/s", spec.eqLaunch.targetSpeed) or "", animationSeen(spec))
        Log:info("Jump: take-off angle about %.0f degrees", EqJump.angle(spec.eqLaunch.speedY,
            spec.eqLaunch.targetSpeed or EqJump.carrySpeed({ launched = true, collected = spec.eqLaunch.collected,
                trot = spec.eqLaunch.trot, gait = spec.eqLaunch.gait, startSpeed = math.abs(spec.currentSpeed or 0) }, 0, nil) or 0))
    end
    if not spec.eqLaunch.launched then spec.currentSpeedY = spec.eqLaunch.lift end
end


--- Each ridden frame: gravity, the take-off in progress, and Ctrl + Space read from the keys.
--- @param vehicle table
--- @param spec table spec_rideable
--- @param dt number ms
function EqTrainingHooks.stepJump(vehicle, spec, dt)
    local now = g_time or 0
    local ctrl = ctrlDown()
    if ctrl then spec.eqCtrlAt = now end
    -- Ctrl + Space read from the keys (only if the jump key didn't fire, see CTRL_SPACE_WAIT_MS).
    local space = Input ~= nil and Input.isKeyPressed ~= nil and Input.KEY_space ~= nil and Input.isKeyPressed(Input.KEY_space) == true
    if space and ctrl and not spec.eqSpaceWasDown then spec.eqCtrlSpaceAt = now end
    spec.eqSpaceWasDown = space
    if spec.eqCtrlSpaceAt ~= nil and now - spec.eqCtrlSpaceAt >= EqTrainingHooks.CTRL_SPACE_WAIT_MS then
        local pressed = spec.eqCtrlSpaceAt
        spec.eqCtrlSpaceAt = nil
        local entered = vehicle.getIsEntered == nil or vehicle:getIsEntered()
        if entered and (spec.eqJumpAt or -math.huge) < pressed and vehicle.getIsRideableJumpAllowed ~= nil
            and vehicle:getIsRideableJumpAllowed() then
            Log:info("Jump: Ctrl + Space read from the keys (the jump key didn't fire with Ctrl held)")
            spec.eqCtrlAt = now
            vehicle:jump()
        end
    end

    if type(spec.currentSpeedY) ~= "number" then return end
    if type(spec.gravity) == "number" then
        spec.eqBaseGravity = spec.eqBaseGravity or spec.gravity
        spec.gravity = EqJump.gravity(spec.currentSpeedY, spec.isOnGround ~= false)
        local capped = EqJump.fallCap(spec.currentSpeedY, spec.isOnGround ~= false, spec.gravity, dt)
        if capped ~= nil then spec.currentSpeedY = capped end
    end
    local launch = spec.eqLaunch
    if launch == nil then return end
    if launch.trace then
        -- What the animation sees on the way down, for the landing line below.
        local params = spec.animationParameters or {}
        local vertical = params.verticalVelocity ~= nil and tonumber(params.verticalVelocity.value) or nil
        if vertical ~= nil and vertical < (launch.lowestVertical or math.huge) then launch.lowestVertical = vertical end
    end
    if spec.isCloseToGround and launch.closeAt == nil and launch.launched and (spec.currentSpeedY or 0) < 0 then
        launch.closeAt = now
    end
    local wasLaunched = launch.launched
    local speedY, cap = EqJump.step(launch, now, dt, spec.gravity or -EqJump.GRAVITY)
    if speedY ~= nil then spec.currentSpeedY = speedY end
    if cap ~= nil and type(spec.currentSpeed) == "number" and spec.currentSpeed > cap then spec.currentSpeed = cap end
    local gaitTop = type(spec.topSpeeds) == "table" and spec.inputValues ~= nil and spec.topSpeeds[spec.inputValues.currentGait] or nil
    local carry = EqJump.carrySpeed(launch, now, type(gaitTop) == "number" and gaitTop or nil)
    if carry ~= nil and spec.isOnGround == false and type(spec.currentSpeed) == "number" and spec.currentSpeed < carry then
        spec.currentSpeed = carry
    end
    if launch.trace and launch.launched and not wasLaunched then
        Log:info("Jump: launched after %d ms, %.2f m up, horse on the ground %s (%s)", now - launch.startedAt,
            launch.rise, tostring(spec.isOnGround), animationSeen(spec))
    end
    -- Done once it has launched and come back down (or a collected jump's slow stays on till then).
    if launch.launched and spec.isOnGround ~= false and now - launch.startedAt > launch.pushMs + 200 then
        local drop = (launch.highest or 0) > EqJump.CLOSE_DROP_M
        if launch.trace or drop then
            Log:info("Jump: landed after %d ms, close to the ground %s ms before, fastest fall the animation saw %s m/s, "
                .. "highest above the ground %.1f m%s",
                now - launch.startedAt, launch.closeAt ~= nil and tostring(math.floor(now - launch.closeAt)) or "?",
                launch.lowestVertical ~= nil and string.format("%.1f", launch.lowestVertical) or "?",
                launch.highest or 0, drop and " (a drop)" or "")
            spec.eqDropLandedAt = drop and now or nil
        end
        spec.eqLaunch = nil
    end
end


--- Appended to Rideable:jump (the server branch: in multiplayer a client's JumpEvent calls it
--- on the server). The jump is judged in the air by trackJump; any jump ends a routine, but the
--- gallop keeps its pace through it (paceGait).
function EqTrainingHooks.onJump(vehicle)
    local spec = vehicle.spec_rideable
    if spec == nil then return end

    local id = getRiddenId(spec)
    if id == nil then return end

    local sheet = EqTrainingHooks.getSheet(id)
    -- Jumping again before the last jump has settled: judge that one now, so a quick double
    -- counts both.
    local last = spec.eqJump
    if last ~= nil and last.landedAt ~= nil then
        judgeJump(spec, sheet, isTired(spec.cluster), last, math.abs(spec.currentSpeed or 0), g_time or 0, vehicle)
    end
    EqTraining.addJump(sheet)
    local routine = sheet.routine
    local run = routine.active and routine.kind == "path" and routine.path or nil
    if EqTraining.breakRoutine(sheet) then
        logLost(routine, run, "jumped")
        EqTrainingHud.pop("routineLost")
    end
    spec.eqJump = { startedAt = g_time or 0, best = 0, airborne = false, speed = math.abs(spec.currentSpeed or 0), gait = spec.eqLastGait }
    spec.eqJumpGait, spec.eqJumpHoldUntil = spec.eqLastGait, nil
    EqTrainingHooks.startLaunch(spec)
    EqLog.try("EqTrainingHooks.onJump logRideableFields", logRideableFields, spec)
end


-- Riding HUD views, switched with the training view key (Y). Freestyle shows every stat; a
-- focused view shows only its own stat's training (Stamina and Speed the gallop's multipliers
-- and keys, Agility the jump combo, Temperament the routine); Condensed shows just the bar, with
-- news in a small line above it (James, 2026-10-27: the panel was too busy). Every view trains
-- everything. Help popups (H, and the first time a view opens) explain each view in HELP_PAGES pages.
EqTrainingHooks.VIEWS = { "freestyle", "stamina", "speed", "agility", "temperament", "condensed" }
-- "gallop" pops up the first time the horse gallops, and on H while it gallops. The rest pop up
-- once each (James, 2026-11-04): lateral, collect and rein the first time that key is held while
-- riding, courseEdit the first time a course is recorded or edited, dressageEdit the first time
-- a dressage test is built or edited.
EqTrainingHooks.HELP_PAGES = { freestyle = 5, stamina = 2, speed = 2, agility = 2, temperament = 2, gallop = 1,
    lateral = 1, collect = 1, rein = 1, courseEdit = 1, dressageEdit = 1 }
-- The stat colour of popups that aren't a stat's own view.
EqTrainingHooks.HELP_COLOR = { lateral = "temperament", collect = "temperament", rein = "temperament",
    courseEdit = "agility", dressageEdit = "temperament" }
-- The one-off popups and what shows each: a riding key held (EqRidingInput) or an editor open.
EqTrainingHooks.FIRST_TIME_HELP = {
    { key = "lateral", shown = function() return EqRidingInput ~= nil and EqRidingInput.lateral() end },
    { key = "collect", shown = function() return EqRidingInput ~= nil and EqRidingInput.collect() end },
    { key = "rein", shown = function() return EqRidingInput ~= nil and EqRidingInput.rein() end },
    { key = "courseEdit", shown = function() return EqCourseHooks ~= nil and EqCourseHooks.isEditing() end },
    { key = "dressageEdit", shown = function() return EqDressageEditor ~= nil and EqDressageEditor.isEditing() end },
}
-- Views that show the gallop's training rows and keys under the bar.
EqTrainingHooks.GALLOP_VIEWS = { freestyle = true, stamina = true, speed = true }
-- The stats the player's riding trains.
EqTrainingHooks.TRAINED_STATS = { "stamina", "speed", "agility", "temperament" }
EqTrainingHooks.viewIndex = 1


--- @return string view a VIEWS name
function EqTrainingHooks.getView()
    return EqTrainingHooks.VIEWS[EqTrainingHooks.viewIndex] or "freestyle"
end


--- @return string text for the action in the help panel
local function viewActionText()
    return string.format(g_i18n:getText("eq_train_viewAction"), g_i18n:getText("eq_train_view_" .. EqTrainingHooks.getView()))
end


--- Show a view's help popups.
--- @param view string
function EqTrainingHooks.showHelp(view)
    local pages = {}
    local title = g_i18n:getText("eq_help_" .. view .. "_title")
    for i = 1, EqTrainingHooks.HELP_PAGES[view] or 0 do
        table.insert(pages, { title = title, text = g_i18n:getText(string.format("eq_help_%s_%d", view, i)),
            color = EqTrainingHud.STAT_COLOR[EqTrainingHooks.HELP_COLOR[view] or view] or EqTrainingHud.COLOR.white })
    end
    EqTrainingHud.showHelp(pages, nil, view)
end


--- The help key was pressed: the gallop's help while galloping, else the view's.
--- @param vehicle table
function EqTrainingHooks.onHelpAction(vehicle)
    local spec = vehicle.spec_rideable
    local id = spec ~= nil and getRiddenId(spec) or nil
    local sheet = id ~= nil and EqTrainingHooks.sheets[id] or nil
    local ex = sheet ~= nil and sheet.exertion or nil
    local galloping = ex ~= nil and (EqExertion.isGalloping(ex) or ex.lock ~= nil)
    EqTrainingHooks.showHelp(galloping and "gallop" or EqTrainingHooks.getView())
end


--- The training view key was pressed.
function EqTrainingHooks.onViewAction(vehicle)
    EqTrainingHooks.viewIndex = EqTrainingHooks.viewIndex % #EqTrainingHooks.VIEWS + 1
    local spec = vehicle.spec_rideable
    local event = spec ~= nil and spec.eqViewEventId or nil
    if event ~= nil then g_inputBinding:setActionEventText(event, viewActionText()) end
    EqTrainingHud.closeHelp()
end


--- Appended to Rideable:onRegisterActionEvents: the training view and help keys while riding.
function EqTrainingHooks.onRegisterActionEvents(vehicle, isActiveForInputIgnoreSelection)
    local spec = vehicle.spec_rideable
    if spec == nil or spec.actionEvents == nil or InputAction.EQ_TRAINING_VIEW == nil then return end
    spec.eqViewEventId = nil
    if not isActiveForInputIgnoreSelection then
        EqTrainingHud.closeHelp()
        return
    end
    local _, id = vehicle:addActionEvent(spec.actionEvents, InputAction.EQ_TRAINING_VIEW, vehicle,
        function() EqTrainingHooks.onViewAction(vehicle) end, false, true, false, true, nil)
    if id ~= nil then
        spec.eqViewEventId = id
        g_inputBinding:setActionEventText(id, viewActionText())
        g_inputBinding:setActionEventTextPriority(id, GS_PRIO_NORMAL)
    end
    -- Show jumping course keys (EqCourseHooks), and the dressage test editor's (EqDressageEditor).
    EqCourseHooks.registerActions(vehicle, spec)
    EqDressageEditor.registerActions(vehicle, spec)
    -- The held riding modifiers: lateral, collect and rein (EqRidingInput).
    EqRidingInput.registerActions(vehicle, spec)
    if InputAction.EQ_TRAINING_HELP ~= nil then
        local _, helpId = vehicle:addActionEvent(spec.actionEvents, InputAction.EQ_TRAINING_HELP, vehicle,
            function() EqTrainingHooks.onHelpAction(vehicle) end, false, true, false, true, nil)
        if helpId ~= nil then
            g_inputBinding:setActionEventText(helpId, g_i18n:getText("input_EQ_TRAINING_HELP"))
            g_inputBinding:setActionEventTextPriority(helpId, GS_PRIO_LOW)
        end
    end
    if InputAction.EQ_SPRINT ~= nil then
        local _, sprintId = vehicle:addActionEvent(spec.actionEvents, InputAction.EQ_SPRINT, vehicle,
            function() EqTrainingHooks.onSprintAction(vehicle, "sprint action") end, false, true, false, true, nil)
        if sprintId ~= nil then
            g_inputBinding:setActionEventText(sprintId, g_i18n:getText("input_EQ_SPRINT"))
            g_inputBinding:setActionEventTextVisibility(sprintId, false)
        end
    end
end


local COLOR = EqTrainingHud.COLOR
-- Status colours never borrow a stat's colour (EqTrainingHud.STAT_COLOR): white is good,
-- yellow a warning, red bad, grey idle.
local STAT_COLOR = EqTrainingHud.STAT_COLOR


--- A dressage command as text: "Trot: Marker B", "Stop!", "Turn left on the spot!".
--- @param task table
--- @return string
local function dressageText(task)
    if task.kind == "go" then
        return string.format(g_i18n:getText("eq_dressage_go"), g_i18n:getText("eq_dressage_gait_" .. task.gait), task.marker.letter)
    end
    if task.kind == "reverse" then return g_i18n:getText("eq_dressage_reinBack") end
    if task.kind == "circle" then return g_i18n:getText("eq_dressage_circle_" .. task.side) end
    return g_i18n:getText("eq_move_" .. EqDressage.requestName(task))
end


--- The routine round dressage markers: its panel rows and the command in the middle.
--- @param rows table panel rows to add to
--- @param routine table
--- @param vehicle table the ridden horse
local function dressageRows(rows, routine, vehicle)
    local color = STAT_COLOR.temperament
    local task = routine.task
    local row = { left = string.format(g_i18n:getText("eq_train_routine"), routine.mult), leftColor = color }
    table.insert(rows, row)
    if task == nil then return end
    if task.kind == "hold" then
        row.right, row.rightColor = g_i18n:getText("eq_dressage_stand"), COLOR.grey
        return
    end
    local share = math.max(0, routine.deadline - routine.clock) / (routine.reactMs or EqDressage.REACT_MS)
    if task.kind == "reverse" and (task.backMs or 0) > 0 then share = 1 - task.backMs / EqDressage.REVERSE_MS end
    local text = dressageText(task)
    if task.kind == "go" then
        row.right, row.rightColor = task.marker.letter, color
        if vehicle.rootNode ~= nil then
            local x, _, z = getWorldTranslation(vehicle.rootNode)
            row.right = string.format("%s  %.0f m", task.marker.letter, math.sqrt((task.marker.x - x) ^ 2 + (task.marker.z - z) ^ 2))
        end
    end
    if task.kind == "reverse" then
        row.right, row.rightColor = g_i18n:getText("eq_dressage_backwards"), color
    elseif task.kind == "circle" then
        row.right, row.rightColor = string.format("%d°", math.floor(math.deg(task.turned or 0))), color
    end
    table.insert(rows, { bar = share, color = color })
    if routine.preview ~= nil then
        table.insert(rows, { left = string.format(g_i18n:getText("eq_dressage_next"), dressageText(routine.preview)), leftColor = color })
    end
    -- A quick gait change on the way, while it lasts.
    if routine.bonus ~= nil then
        EqTrainingHud.drawPrompt(string.format(g_i18n:getText(EqDressage.changeKey(routine.bonus)), g_i18n:getText("eq_dressage_gait_" .. routine.bonus.gait)),
            math.max(0, routine.bonus.deadline - routine.clock) / EqDressage.PASS_REACT_MS, color)
    else
        EqTrainingHud.drawPrompt(text, share, color)
    end
end



--- A test movement's name: "20 m circle at B", "Change rein F-X-H".
--- @param move table EqDressagePath test move { key, labels, size, loops, turn }
--- @return string
local function figureText(move)
    local l = move.labels or {}
    local key, args = "eq_fig_" .. move.key, l
    if move.key == "circle" then
        args = { math.floor((move.size or 20) + 0.5), l[1] }
    elseif move.key == "serpentine" then
        args = { move.loops or 3, l[1], l[2] }
    elseif move.key == "shallowLoop" then
        args = { math.floor((move.size or 5) + 0.5), l[1], l[2], l[3] }
    elseif move.key == "proceed" then
        key = move.turn == 1 and "eq_fig_trackLeft" or "eq_fig_trackRight"
    elseif move.key == "centre" then
        key = move.turn == 1 and "eq_fig_centreLeft" or "eq_fig_centreRight"
    elseif move.key == "acrossChange" then
        key = "eq_fig_shortDiagonal"
    end
    return string.format(g_i18n:getText(key), unpack(args))
end
EqTrainingHooks.figureText = figureText
EqTrainingHooks.figureText = figureText


--- A change or halt as the rider is told it: "Canter: M", "Change: Trot", "Halt at X".
--- @param event table EqDressagePath test event
--- @return string
-- Slow to fast, for the arrow on a coming change of gait.
local GAIT_RANK = { halt = 0, walk = 1, trot = 2, canter = 3 }


local function pathEventText(event)
    if event.kind == "halt" then return string.format(g_i18n:getText("eq_dressage_haltAt"), event.letter or "X") end
    if event.kind == "spot" then
        local gaitName = g_i18n:getText("eq_dressage_gait_" .. event.gait)
        if event.style == "piaffe" then return string.format(g_i18n:getText("eq_dressage_piaffeAt"), gaitName, event.letter or "X") end
        local key = (event.turn or 1) > 0 and "eq_dressage_pirouetteLeftAt" or "eq_dressage_pirouetteRightAt"
        -- A canter pirouette is Ctrl + Shift + A/D.
        if event.gait == "canter" then key = key:gsub("At$", "ShiftAt") end
        return string.format(g_i18n:getText(key), gaitName, event.letter or "X")
    end
    local gait = g_i18n:getText("eq_dressage_gait_" .. event.gait)
    if event.letter ~= nil then return string.format(g_i18n:getText("eq_dressage_go"), gait, event.letter) end
    return string.format(g_i18n:getText("eq_dressage_change"), gait)
end


--- What a lateral section asks: "Leg yield: drift left, bend right".
--- @param sec table EqDressagePath test section { kind, drift, bend }
--- @return string
local function sectionText(sec)
    local function side(v) return g_i18n:getText((v or 0) > 0 and "eq_lat_right" or "eq_lat_left") end
    local key = "eq_lat_" .. sec.kind
    -- Leg yields ask for no bend: "Leg yield: drift left".
    if sec.bend == nil then return string.format(g_i18n:getText(key), side(sec.drift)) end
    return string.format(g_i18n:getText(key), side(sec.drift), side(sec.bend))
end


--- A test in the month of your own event, for a horse entered in it: announce once whether it
--- counts (as a course's start line does, EqCourseHooks.hostedNote) and give the note at A.
--- @param routine table
--- @return string|nil note
local function hostedTestNote(routine)
    local hosted = routine.hosted
    if hosted == nil or hosted.event == nil then return nil end
    local title = EqCompetitionManager.eventTitle(hosted.event)
    if not hosted.announced then
        hosted.announced = true
        if hosted.status == "counts" then
            EqTrainingHud.announce(title, g_i18n:getText("eq_host_ann_test"))
        elseif hosted.status == "ridden" then
            EqTrainingHud.announce(title, g_i18n:getText("eq_host_ann_ridden"), COLOR.grey)
        elseif hosted.status == "short" then
            EqTrainingHud.announce(title, g_i18n:getText("eq_host_ann_testShort"), COLOR.orange)
        elseif hosted.status == "notEntered" then
            EqTrainingHud.announce(title, g_i18n:getText("eq_host_ann_notEntered"), COLOR.grey)
        else
            EqTrainingHud.announce(title, g_i18n:getText("eq_host_ann_smallArena"), COLOR.orange)
        end
    end
    local key = hosted.status == "counts" and "eq_host_note_testCounts" or hosted.status == "ridden" and "eq_host_note_ridden"
        or hosted.status == "short" and "eq_host_note_testShort" or hosted.status == "notEntered" and "eq_host_note_notEntered" or "eq_host_note_testSmall"
    return string.format(g_i18n:getText(key), title)
end


-- The movement shown under the panel: on a long side within RAIL_NEAR metres of the track's
-- line, the body turned RAIL_ANGLE (sine) or more off the rail makes it a rail movement.
EqTrainingHooks.RAIL_NEAR = 2.5
EqTrainingHooks.RAIL_ANGLE = 0.2
-- A test's lateral kinds by the name shown (EqLateral.movementName).
local KIND_NOW = { legYield = "legYield", halfPass = "halfPass", shoulderIn = "shoulderIn", renvers = "renvers", travers = "travers",
    legYieldRail = "legYieldRail" }


--- The arena frame round the horse (cached per set of markers), for rail movements.
local function arenaFrame(spec, x, z)
    if spec.eqCourse == nil then return nil end
    if spec.eqNowMarkers ~= spec.eqCourse then
        spec.eqNowMarkers, spec.eqNowFrame = spec.eqCourse, nil
        local marker = EqDressage.arenaX({ x = x, z = z, markers = spec.eqCourse })
        if marker ~= nil then spec.eqNowFrame = EqDressagePath.frameFor(spec.eqCourse, marker) end
    end
    return spec.eqNowFrame
end


--- The movement the horse is doing now ("Piaffe", "Travers (haunches in)") and its colour
--- (green when a test asks for it now, red when it asks for something else), else nil.
--- The movement the horse is doing now, as an EqLateral.movementName key ("piaffe", "travers"), else nil.
function EqTrainingHooks.lateralNow(vehicle, spec)
    if EqLateral == nil or EqLateral.vehicle ~= vehicle or EqLateral.movementName == nil then return nil end
    local gait = EqLateral.gaitName(spec)
    if gait == nil then return nil end
    local spot = (spec.eqCollect or 0) >= 0.8
    local side = spec.eqLateralSide or 0
    local rail = nil
    local x, _, z = getWorldTranslation(vehicle.rootNode)
    local frame = side ~= 0 and arenaFrame(spec, x, z) or nil
    if frame ~= nil then
        local lx, ly = EqDressagePath.toLocal(frame, x, z)
        local dirX, _, dirZ = localDirectionToWorld(vehicle.rootNode, 0, 0, 1)
        local hx = dirX * frame.vx + dirZ * frame.vz
        if math.abs(lx) >= frame.halfW - EqTrainingHooks.RAIL_NEAR and math.abs(lx) <= frame.halfW + 1 and math.abs(ly) < frame.halfL then
            local out = hx * (lx > 0 and 1 or -1)
            if out <= -EqTrainingHooks.RAIL_ANGLE then rail = "in" elseif out >= EqTrainingHooks.RAIL_ANGLE then rail = "out" end
        end
    end
    -- The turn asked on the spot as EqLateral read it (the base game clears axisSteer before the
    -- draw, so a turn read from it showed "Collected").
    local key = EqLateral.movementName({ gait = gait, spot = spot, passage = spot and spec.eqPassage == true,
        turning = (spec.eqSpotTurn or 0) ~= 0, pirouette = spec.eqSpotMode == "pirouette", side = side, bend = EqLateral.bend, rail = rail })
    return key
end


local function nowDoing(vehicle, spec)
    local key = EqTrainingHooks.lateralNow(vehicle, spec)
    local run = EqDressageHooks.testOn ~= nil and EqDressageHooks.testOn() or nil
    if key == nil and EqLateral ~= nil and EqLateral.vehicle == vehicle
        and EqLateral.trotVolte(spec, (EqLateral.gaitName(spec)), run ~= nil) then key = "volte" end
    if key == nil then return nil end
    -- What a test asks for now, if anything.
    local color = COLOR.white
    if run ~= nil then
        local asked = nil
        local sec, inside = EqDressagePath.section(run)
        if sec ~= nil and inside then asked = KIND_NOW[sec.kind] end
        local pass, inPass = EqDressagePath.passage(run)
        if pass ~= nil and inPass then asked = "passage" end
        if run.spot ~= nil then asked = run.spot.event.style end
        if asked ~= nil then color = asked == key and COLOR.green or COLOR.red end
    end
    return g_i18n:getText("eq_now_" .. key), color
end


--- A test of figures (EqDressagePath): the movement and score by the panel, and only what to do
--- now in the middle (changes, halts, getting back on the line or into the arena).
--- @param rows table panel rows to add to
--- @param routine table
local function pathRows(rows, routine)
    local color = STAT_COLOR.temperament
    local run = routine.path
    local moves = run.test.moves
    local marked = run.cur > 1
    table.insert(rows, { left = string.format(g_i18n:getText("eq_train_routine"), routine.mult), leftColor = color,
        right = marked and string.format("%.1f%%", EqDressagePath.percent(run)) or nil, rightColor = color })
    if not run.started then
        local note = hostedTestNote(routine)
        if run.go then
            -- Counted down: in through the gold bar at A and the marking starts.
            EqTrainingHud.drawPrompt(string.format(g_i18n:getText("eq_dressage_enter"), "A"), nil, color)
        elseif run.countMs ~= nil then
            local left = math.max(1, math.ceil((EqDressagePath.COUNT_MS - run.countMs) / 1000))
            EqTrainingHud.drawPrompt(tostring(left), 1 - run.countMs / EqDressagePath.COUNT_MS, color)
        else
            -- "Move to A to begin": not an alert, so beside the panel, not in the middle. In your
            -- own event it says whether this test counts, gold like a course's start line.
            EqTrainingHud.drawPanelNote(note or string.format(g_i18n:getText("eq_dressage_begin"), "A"),
                note ~= nil and EqTrainingHud.GOLD or color, true)
            -- Which test it is (own, random or set, and its level) and the keys to change it.
            local ok, choice = EqLog.try("EqTrainingHooks dressage choice", EqDressageEditor.choiceText, run.choice)
            if ok and choice ~= nil then EqTrainingHud.drawPanelNote(choice, nil, false) end
        end
        return
    end
    -- The movement the horse is riding now, on the panel only (James 2026-10-30: the line on the
    -- ground is enough to follow; the middle is for orders, changes and movements).
    local m = math.min(run.test.pts[run.i].m or run.cur, #moves)
    table.insert(rows, { left = figureText(moves[m]), leftColor = color, right = string.format("%d/%d", m, #moves), rightColor = COLOR.grey })
    if run.lastMark ~= nil then
        table.insert(rows, { left = string.format(g_i18n:getText("eq_dressage_mark"), string.format("%.1f", run.lastMark)), leftColor = COLOR.grey })
    end
    if run.outMs > 0 then
        EqTrainingHud.drawPrompt(g_i18n:getText("eq_dressage_out"), 1 - run.outMs / EqDressagePath.OUT_MS, COLOR.red or color)
    elseif run.lostMs > 0 then
        EqTrainingHud.drawPrompt(g_i18n:getText("eq_dressage_line"), 1 - run.lostMs / EqDressagePath.LOST_MS, COLOR.red or color)
    elseif run.back ~= nil then
        EqTrainingHud.drawPrompt(g_i18n:getText("eq_dressage_reinBack"), 1 - run.back.ms / EqDressagePath.REIN_BACK_MS, color)
    elseif run.spot ~= nil then
        -- On the spot: a piaffe held, a pirouette turned, the bar filling as it goes.
        local event = run.spot.event
        local gaitName = g_i18n:getText("eq_dressage_gait_" .. event.gait)
        local key = "eq_dressage_piaffe"
        if event.style == "pirouette" then
            key = (event.turn or 1) > 0 and "eq_dressage_pirouetteLeft" or "eq_dressage_pirouetteRight"
            if event.gait == "canter" then key = key .. "Shift" end
        end
        local text = string.format(g_i18n:getText(key), gaitName)
        EqTrainingHud.drawPrompt(text, 1 - EqDressagePath.spotShare(run.spot), color)
    elseif run.hold ~= nil then
        EqTrainingHud.drawPrompt(g_i18n:getText("eq_dressage_stand"), math.max(0, run.hold.untilMs - run.clock) / EqDressagePath.HOLD_MS, color)
    else
        local event, dist = EqDressagePath.upcoming(run)
        local sec, inside = EqDressagePath.section(run)
        local pass, inPass = EqDressagePath.passage(run)
        if sec ~= nil then
            -- The keys beside the panel while lateral work is asked for or coming up.
            EqTrainingHud.drawPanelNote(g_i18n:getText("eq_lat_keys"), COLOR.grey or color, true)
        end
        if (run.wrongNowMs or 0) >= EqDressagePath.WRONG_TELL_MS and (event == nil or event.kind ~= "change") then
            -- At the wrong gait (and no change coming that would fix it): the gait asked, in red.
            EqTrainingHud.drawPrompt(string.format(g_i18n:getText("eq_dressage_now"), g_i18n:getText("eq_dressage_gait_" .. run.gait)), nil, COLOR.red or color)
        elseif event ~= nil and event.kind == "change" then
            -- "Gait change" and an arrow up or down while it comes, then "Trot!" once it is due
            -- (James, 2026-10-31: the gait's name straight away made him press it early).
            local share = math.max(0, math.min(1, dist / run.warn))
            if dist > run.tolerance then
                local key = event.letter ~= nil and "eq_dressage_gaitChangeAt" or "eq_dressage_gaitChange"
                local up = (GAIT_RANK[event.gait] or 0) > (GAIT_RANK[run.gait] or 0)
                EqTrainingHud.drawPrompt(string.format(g_i18n:getText(key), event.letter or ""), share, color, up and 1 or -1)
            else
                EqTrainingHud.drawPrompt(string.format(g_i18n:getText("eq_dressage_now"), g_i18n:getText("eq_dressage_gait_" .. event.gait)), share, color)
            end
        elseif event ~= nil then
            EqTrainingHud.drawPrompt(pathEventText(event), math.max(0, math.min(1, dist / run.warn)), color)
        elseif sec ~= nil then
            -- Red while the body's angle or the bend is off (a mark lost each second of it).
            local wrong = inside and (run.angleWrong or run.bendWrong)
            local share = not inside and math.max(0, math.min(1, (sec.s0 - run.s) / run.warn)) or nil
            EqTrainingHud.drawPrompt(sectionText(sec), share, wrong and (COLOR.red or color) or color)
        elseif pass ~= nil then
            -- "Passage H-B: Ctrl + W" (James, 2026-11-01: where it starts and stops was unclear): the
            -- bar counts down to its start, then empties as it goes to the gold pole at its end; red
            -- while not collected in it.
            local share
            if not inPass then
                share = math.max(0, math.min(1, (pass.s0 - run.s) / run.warn))
            else
                share = math.max(0, math.min(1, (pass.s1 - run.s) / math.max(0.1, pass.s1 - pass.s0)))
            end
            local text = string.format(g_i18n:getText("eq_dressage_passageAt"), pass.from or "?", pass.to or "?")
            EqTrainingHud.drawPrompt(text, share, run.passageWrong and (COLOR.red or color) or color)
        elseif EqDressagePath.passageJustDone(run) ~= nil then
            -- Past its end: on at a working trot ("Trot!").
            EqTrainingHud.drawPrompt(string.format(g_i18n:getText("eq_dressage_now"), g_i18n:getText("eq_dressage_gait_trot")), nil, color)
        elseif run.stallMs >= EqDressagePath.STALL_TELL_MS then
            -- Standing still with nothing to do: say which gait to go on in ("Trot!").
            EqTrainingHud.drawPrompt(string.format(g_i18n:getText("eq_dressage_now"), g_i18n:getText("eq_dressage_gait_" .. run.gait)),
                1 - run.stallMs / EqDressagePath.STALL_MS, color)
        elseif run.proceedMs ~= nil and run.clock - run.proceedMs < 2500 then
            EqTrainingHud.drawPrompt(string.format(g_i18n:getText("eq_dressage_change"), g_i18n:getText("eq_dressage_gait_" .. run.gait)), nil, color)
        end
    end
end


-- The exertion bar's sections (James's drawing, 2026-10-27), each { from, to, colour when dim,
-- colour when lit }. A gait's section lights while the horse is in it; the gallop's lights in
-- every pace; Fatigued lights while the horse is blown or exhausted.
local BAR = EqExertion.BAR
EqTrainingHooks.BAR_SECTIONS = {
    halt = { BAR.reverse, BAR.halt, { 0.6, 0.8, 0.98 }, { 0.45, 0.75, 1 } },
    walk = { BAR.halt, BAR.walk, { 0.92, 0.98, 0.92 }, { 1, 1, 1 } },
    trot = { BAR.walk, BAR.trot, { 0.75, 1, 0.78 }, { 0.6, 1, 0.65 } },
    canter = { BAR.trot, BAR.canter, { 0.6, 0.98, 0.66 }, { 0, 1, 0 } },
    gallop = { BAR.canter, BAR.line, { 0.91, 0.95, 0.6 }, { 0.97, 0.97, 0.25 } },
    blown = { BAR.line, BAR.finish, { 0.8, 0.62, 0.62 }, { 0.85, 0.18, 0.18 } },
}
EqTrainingHooks.BAR_ORDER = { "halt", "walk", "trot", "canter", "gallop", "blown" }
EqTrainingHooks.BAR_DIM_ALPHA = 0.4
-- A Sprint lights the gallop amber.
EqTrainingHooks.BAR_SPRINT = { 1, 0.72, 0.2 }
-- Pushing warns by the time left before the horse is Fatigued, not by the bar, so a Push started
-- part way up still gets the whole warning (James, 2026-10-29): a yellow "Tiring..." from
-- PUSH_TIRING_S seconds out, a red flashing "Caution" from PUSH_CAUTION_S.
EqTrainingHooks.PUSH_TIRING_S = 3
EqTrainingHooks.PUSH_CAUTION_S = 1.5

--- How hard the Push warning is: nil, "tiring" or "caution".
--- @param ex table
--- @param stamina number|nil trained stamina
--- @return string|nil
function EqTrainingHooks.pushWarning(ex, stamina)
    if ex.mode ~= "push" or ex.value >= EqExertion.LINE then return nil end
    local left = EqExertion.pushSecondsLeft(ex, stamina)
    if left <= EqTrainingHooks.PUSH_CAUTION_S then return "caution" end
    if left <= EqTrainingHooks.PUSH_TIRING_S then return "tiring" end
    return nil
end
-- How quickly the marker slides to where it should be, in milliseconds.
EqTrainingHooks.MARKER_EASE_MS = 120

--- The exertion rows: what the horse is doing and how hard it's working, then the bar.
--- @param spec table spec_rideable
--- @param sheet table the horse's training sheet
--- @param view string
--- @return table rows
local function exertionRows(spec, sheet, view, stamina)
    local ex = sheet.exertion
    local gait = spec.eqLastGait or "halt"
    local state = EqExertion.state(ex, gait)
    -- Standing lights nothing; backing up lights the first section.
    local lit = { [gait == "reverse" and "halt" or gait] = gait ~= "halt" }
    if ex.mode ~= nil then lit.gallop = true end
    if ex.lock ~= nil or ex.value > EqExertion.LINE then lit.blown = true end
    -- A gait change asked for in the air lights the gait the horse will land into.
    local queued = spec.eqQueuedGait
    local queuedName = queued ~= nil and getGaitNames()[queued.target] or nil
    if queuedName ~= nil and EqTrainingHooks.BAR_SECTIONS[queuedName] ~= nil then lit[queuedName] = true end

    local color = COLOR.grey
    if ex.lock ~= nil or ex.value > EqExertion.LINE then
        color = COLOR.red
    elseif EqTrainingHooks.pushWarning(ex, stamina) ~= nil then
        color = COLOR.yellow
    elseif ex.mode ~= nil then
        color = COLOR.white
    end
    local words = { left = g_i18n:getText("eq_ex_" .. state), leftColor = color,
        right = string.format("%s %d%%", g_i18n:getText("eq_train_tiredness"), math.floor(ex.value + 0.5)), rightColor = color }

    local sections = {}
    for _, name in ipairs(EqTrainingHooks.BAR_ORDER) do
        local section = EqTrainingHooks.BAR_SECTIONS[name]
        local rgb = lit[name] and section[4] or section[3]
        if lit[name] and name == "gallop" and ex.mode == "sprint" then rgb = EqTrainingHooks.BAR_SPRINT end
        table.insert(sections, { section[1], section[2], { rgb[1], rgb[2], rgb[3], lit[name] and 1 or EqTrainingHooks.BAR_DIM_ALPHA } })
    end

    -- The marker slides rather than jumps between the gait lines.
    local target = EqExertion.marker(ex, gait)
    local now = g_time or 0
    local step = math.min(1, math.max(0, now - (spec.eqMarkerAt or now)) / EqTrainingHooks.MARKER_EASE_MS)
    spec.eqMarker = spec.eqMarker == nil and target or spec.eqMarker + (target - spec.eqMarker) * step
    spec.eqMarkerAt = now

    local bar = { sections = sections, lines = { BAR.reverse, BAR.halt, BAR.walk, BAR.trot, BAR.canter, BAR.line, BAR.finish },
        marker = spec.eqMarker }
    -- The stamina band on the gallop while galloping (not in the Speed view): turn the bar round
    -- inside it to raise the multiplier (EqTraining.staminaStep). Brighter while the bar is in it.
    local st = sheet.stamina
    if view ~= "speed" and ex.mode ~= nil and ex.lock == nil and st.from ~= nil then
        local gallop = BAR.line - BAR.canter
        bar.band = { BAR.canter + gallop * st.from / EqExertion.LINE, BAR.canter + gallop * st.to / EqExertion.LINE,
            STAT_COLOR.stamina, EqTraining.inBand(sheet) }
    end
    if view == "condensed" then return { bar } end
    local rows = { words, bar }
    if EqTrainingHooks.GALLOP_VIEWS[view] then
        for _, row in ipairs(EqTrainingHooks.gallopTrainingRows(sheet, view)) do table.insert(rows, row) end
        local hint = EqTrainingHooks.exertionHints(ex)
        if hint ~= nil then table.insert(rows, hint) end
    end
    return rows
end


--- What the gallop is training, in one row: the stamina multiplier, and in a Sprint the speed
--- multiplier and what it will bank (EqTraining.staminaStep and speedStep). The Stamina and Speed
--- views always show their own, with the last Sprint's multiplier between Sprints.
--- @param sheet table
--- @param view string
--- @return table rows
function EqTrainingHooks.gallopTrainingRows(sheet, view)
    local ex, st = sheet.exertion, sheet.stamina
    local row = {}
    if view ~= "speed" and (view == "stamina" or ex.mode ~= nil or ex.lock ~= nil or st.mult > 1) then
        local training = ex.mode == "push" or ex.mode == "recover" or ex.mode == "sprint"
        row.left = ex.lock ~= nil and string.format("%s: %s", g_i18n:getText("eq_stat_stamina"), g_i18n:getText("eq_train_staminaStopped"))
            or string.format(g_i18n:getText("eq_train_staminaMult"), st.mult)
        row.leftColor = ex.lock ~= nil and COLOR.red or training and STAT_COLOR.stamina or COLOR.grey
    end
    -- The Stamina view says where the band wants the bar next.
    local nextRow = nil
    if view == "stamina" and ex.lock == nil and ex.mode ~= nil and ex.mode ~= "sprint" and st.side ~= nil then
        nextRow = { left = g_i18n:getText(st.side == "high" and "eq_train_staminaNextHigh" or "eq_train_staminaNextLow"),
            leftColor = COLOR.grey }
    end
    -- Once a Sprint is paid out (the riding bar filled), its multiplier is no longer shown.
    if ex.mode == "sprint" and not sheet.sprint.cashed then
        local over = ex.value >= EqExertion.LINE
        local mult = EqTraining.sprintMultiplier(ex.value)
        local gain = EqTraining.SPEED_RATE * sheet.sprint.ms / 1000 * mult / EqTraining.EFFORT_CAP.speed * 100
        local color = over and COLOR.red or STAT_COLOR.speed
        local text = string.format(g_i18n:getText("eq_train_speedMult"), mult)
        if view == "speed" then
            row.left, row.leftColor = text, color
            row.right, row.rightColor = over and g_i18n:getText("eq_ex_fatigued") or string.format("+%d%%", math.floor(gain + 0.5)), color
        else
            row.right, row.rightColor = string.format("%s +%d%%", text, math.floor(gain + 0.5)), color
        end
    elseif view == "speed" then
        local last = sheet.sprint.last
        row.left = last ~= nil and string.format(g_i18n:getText("eq_train_lastSprint"), last) or g_i18n:getText("eq_train_sprintToTrain")
        row.leftColor = last ~= nil and STAT_COLOR.speed or COLOR.grey
    end
    local rows = {}
    if row.left ~= nil or row.right ~= nil then table.insert(rows, row) end
    if nextRow ~= nil then table.insert(rows, nextRow) end
    return rows
end


--- What the rider can press now, in one row under the bar: Sprint on the left, canter on the right.
--- @param ex table
--- @return table|nil row
function EqTrainingHooks.exertionHints(ex)
    local left, leftColor, right = nil, COLOR.grey, nil
    if ex.mode == "push" or ex.mode == "recover" then
        if EqExertion.canSprint(ex) then
            left, leftColor = "eq_ex_hint_sprint", COLOR.white
        else
            left = "eq_ex_hint_sprintRest"
        end
    elseif ex.lock ~= nil then
        left = "eq_ex_hint_locked"
    end
    if ex.mode ~= nil then
        right = EqExertion.canterOnOneTap(ex) and "eq_ex_hint_canterOne" or "eq_ex_hint_canterDouble"
    end
    if left == nil and right == nil then return nil end
    return { left = left ~= nil and g_i18n:getText(left) or nil, leftColor = leftColor,
        right = right ~= nil and g_i18n:getText(right) or nil, rightColor = COLOR.grey }
end


--- The middle of the screen: keep tapping during a Sprint, ease off near the line.
--- @param ex table
-- For this long after a Sprint starts the middle says "Keep tapping!"; then just its bar.
EqTrainingHooks.SPRINT_INTRO_MS = 1250
-- A Sprint climbs fast, so its warnings come early (James): a yellow "Tiring..." from
-- SPRINT_CAREFUL_FROM, a red flashing "Caution" from SPRINT_DANGER_FROM. Pushing warns by time
-- left (PUSH_TIRING_S, PUSH_CAUTION_S).
EqTrainingHooks.SPRINT_CAREFUL_FROM = 50
EqTrainingHooks.SPRINT_DANGER_FROM = 75

--- @param small boolean the Condensed view: a smaller bar, no words
--- @param stamina number|nil trained stamina
local function exertionPrompt(ex, small, stamina)
    local label, labelColor, pulse = nil, COLOR.yellow, false
    local push = EqTrainingHooks.pushWarning(ex, stamina)
    if ex.value > EqExertion.LINE then
        label, labelColor = g_i18n:getText("eq_ex_overExerted"), COLOR.red
    elseif ex.mode == "sprint" and ex.value >= EqTrainingHooks.SPRINT_DANGER_FROM then
        label, labelColor, pulse = g_i18n:getText("eq_ex_careful"), COLOR.red, true
    elseif ex.mode == "sprint" and ex.value >= EqTrainingHooks.SPRINT_CAREFUL_FROM then
        label = g_i18n:getText("eq_ex_tiring")
    elseif push == "caution" then
        label, labelColor, pulse = g_i18n:getText("eq_ex_careful"), COLOR.red, true
    elseif push == "tiring" then
        label = g_i18n:getText("eq_ex_tiring")
    end
    local warned = label ~= nil
    if small then label = nil end
    if ex.mode == "sprint" then
        local left = 1 - (ex.clock - ex.tapAt) / EqExertion.SPRINT_KEEP_MS
        local color = warned and labelColor or COLOR.white
        if ex.sprintMs < EqTrainingHooks.SPRINT_INTRO_MS and not small then
            EqTrainingHud.drawPrompt(g_i18n:getText("eq_ex_prompt_tap"), left, color)
        else
            EqTrainingHud.drawCentreBar(left, color, label, labelColor, pulse, small)
        end
    elseif ex.mode == "push" and warned then
        EqTrainingHud.drawCentreBar(EqExertion.pushSecondsLeft(ex, stamina) / EqTrainingHooks.PUSH_TIRING_S,
            labelColor, label, labelColor, pulse, small)
    end
end


--- The top of the riding panel: the horse's skills, two to a line, "Stamina: 34 (+1)" with any
--- Peak form this month in brackets, so the rider remembers what this horse is being trained for
--- (its role is in the title). James (2026-10-27): no separate Peak form or effort lines.
--- @param cluster table|nil RLRM Animal being ridden
--- @return table rows
function EqTrainingHooks.horseRows(cluster)
    local rows = {}
    local record = cluster ~= nil and EqRegistry.getOrCreate(cluster) or nil
    if record == nil then return rows end
    -- Peak form comes with the Peak form feature (EqCompetitionManager.formFor), when it is there.
    local form = nil
    if EqCompetitionManager ~= nil and EqCompetitionManager.formFor ~= nil and EqTraining.hasForm ~= nil then
        form = EqCompetitionManager.formFor(record)
        if not EqTraining.hasForm(form) then form = nil end
    end
    local segments
    for i, stat in ipairs(EqConstants.STAT_KEYS) do
        if i % 2 == 1 then
            segments = {}
            table.insert(rows, { segments = segments })
        end
        local boost = form ~= nil and math.floor((form[stat] or 0) + 0.5) or 0
        table.insert(segments, { g_i18n:getText("eq_stat_" .. stat) .. ":", STAT_COLOR[stat], at = i % 2 == 1 and 0 or 0.5, tight = true })
        table.insert(segments, { tostring(math.floor(record.trained[stat] or 0)), STAT_COLOR[stat], bold = true, tight = boost > 0 })
        if boost > 0 then table.insert(segments, { string.format("(+%d)", boost), STAT_COLOR[stat] }) end
    end
    return rows
end


--- Appended to Rideable:onDraw: the training panel, from the server's sheet, and the help popups.
function EqTrainingHooks.onDraw(vehicle, isActiveForInputIgnoreSelection)
    if not isActiveForInputIgnoreSelection then return end
    local spec = vehicle.spec_rideable
    if spec == nil then return end
    EqTrainingHud.newFrame()
    pollGaitKeys(vehicle)
    pollSprintButton(vehicle)

    local view = EqTrainingHooks.getView()
    local hudHidden = EqTrainingHud.gameHudHidden()
    -- A first ride starts with the welcome; the view's help follows once it closes. Not while the
    -- HUD is hidden: nobody could read it.
    if not hudHidden and EqTrainingHooks.HELP_PAGES[view] ~= nil and not EqTrainingHud.isHelpShowing() and not EqWelcome.onRide()
        and not EqTrainingHud.hasSeen(view) then
        EqTrainingHooks.showHelp(view)
    end
    if not hudHidden and not EqTrainingHud.isHelpShowing() and EqWelcome.hasSeen("welcome") then
        for _, help in ipairs(EqTrainingHooks.FIRST_TIME_HELP) do
            if not EqTrainingHud.hasSeen(help.key) and help.shown() then
                EqTrainingHud.markSeen(help.key)
                EqTrainingHooks.showHelp(help.key)
                break
            end
        end
    end
    EqTrainingHud.drawHelp()
    -- Editing a show jumping course: recording, its line and the course keys (EqCourseHooks).
    EqCourseHooks.onDraw(vehicle)
    EqDressageEditor.updateActions(vehicle)
    EqDressageEditor.drawHint(vehicle)

    local id = getRiddenId(spec)
    local sheet = id ~= nil and EqTrainingHooks.sheets[id] or nil
    if sheet == nil then return end

    local condensed = view == "condensed"
    local rows = condensed and {} or EqTrainingHooks.horseRows(spec.cluster)
    EqTrainingHud.view = view
    -- The exertion bar shows in every view: it says what gait the horse is in, too.
    local ex = sheet.exertion
    local record = spec.cluster ~= nil and EqRegistry.getOrCreate(spec.cluster) or nil
    local stamina = record ~= nil and record.trained.stamina or nil
    for _, row in ipairs(exertionRows(spec, sheet, view, stamina)) do table.insert(rows, row) end
    exertionPrompt(ex, condensed, stamina)
    if not hudHidden and EqExertion.isGalloping(ex) and not EqTrainingHud.isHelpShowing() and not EqTrainingHud.hasSeen("gallop") then
        EqTrainingHud.markSeen("gallop")
        EqTrainingHooks.showHelp("gallop")
    end

    local combo = sheet.combo
    if combo.count > 0 and (view == "freestyle" or view == "agility") then
        local mult = math.min(combo.count, EqTraining.COMBO_MAX)
        local color = STAT_COLOR.agility
        table.insert(rows, { left = string.format(g_i18n:getText("eq_train_combo"), mult), leftColor = color,
            right = view == "agility" and string.format("%d s", math.ceil(combo.timer)) or nil })
        table.insert(rows, { bar = combo.timer / EqTraining.COMBO_SECONDS, color = color })
    elseif view == "agility" then
        table.insert(rows, { left = g_i18n:getText("eq_train_combo_none"), leftColor = COLOR.grey })
    end

    local routine = sheet.routine
    local onCourse = routineShown() and routine.active and (routine.kind == "markers" or routine.kind == "path")
    -- The dressage test tags its next marker. A course's start line gets no tag: it came and went
    -- at 30 m from the line, and each time the map drew the hotspot let go for a moment and broke
    -- the HUD's draw ("PlaceableHotspot.lua:225: attempt to index nil with 'width'", James's log
    -- 2026-10-29, a burst after each "round on"). The glowing line and the hint show the way.
    EqDressageHooks.setTag(onCourse and routine.task ~= nil and routine.task.marker or nil)
    -- A finished show jumping round pays agility training, unless the horse is worn out.
    local roundEffort = EqCourseHooks.takePayoff()
    if roundEffort > 0 and not isTired(spec.cluster) then sheet.focused.agility = sheet.focused.agility + roundEffort end
    EqCourseHooks.roundRows(rows)
    if onCourse then
        -- Condensed: no panel rows, but the rider still needs the commands.
        if routine.path ~= nil then
            pathRows(condensed and {} or rows, routine)
        else
            dressageRows(condensed and {} or rows, routine, vehicle)
        end
    else
        EqTrainingHooks.temperRows(rows, sheet.temper, view)
    end
    EqTrainingHud.drawPops()

    if isTired(spec.cluster) then table.insert(rows, { left = g_i18n:getText("eq_train_worn"), leftColor = COLOR.red }) end

    -- The ridden horse's name and role head the panel, the view on the right: Condensed has no title.
    local title, titleRight = nil, nil
    if not condensed then
        local cluster = spec.cluster
        local horseName = cluster ~= nil and cluster.getName ~= nil and cluster:getName() or nil
        title = (horseName ~= nil and horseName ~= "") and horseName or g_i18n:getText("eq_train_titlePlain")
        local record = cluster ~= nil and EqRegistry.getOrCreate(cluster) or nil
        if record ~= nil and EqRole.isShown(record) then
            title = string.format("%s (%s)", title, EqRole.text(EqRole.shown(record)))
        end
        titleRight = g_i18n:getText("eq_train_view_" .. view)
    end
    EqTrainingHud.drawPanel(title, rows, STAT_COLOR[view], titleRight)
    if not hudHidden then
        local ok, text, color = EqLog.try("EqTrainingHooks nowDoing", nowDoing, vehicle, spec)
        if ok and text ~= nil then EqTrainingHud.drawNowDoing(text, color) end
    end

    -- "Training in: Outdoor arena", then one line per bonus, in the base game's help panel.
    local inside = {}
    local farmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or nil
    for kind in pairs(EqFacilityHooks.insideKinds(vehicle)) do
        local facilityTitle, bonuses = EqFacilityHooks.insideText(kind, farmId)
        table.insert(inside, {title = facilityTitle, bonuses = bonuses})
    end
    table.sort(inside, function(x, y) return x.title < y.title end)
    for _, facility in ipairs(inside) do
        g_currentMission:addExtraPrintText(string.format(g_i18n:getText("eq_facility_inside"), facility.title))
        for _, bonus in ipairs(facility.bonuses) do g_currentMission:addExtraPrintText(bonus) end
    end
    local feedLine = EqFeedHooks.formatBoost(EqFeedHooks.getBoost(spec.cluster))
    if feedLine ~= nil then g_currentMission:addExtraPrintText(feedLine) end
end


--- Prepended to RLRM's AnimalHorse.processRidingUpdate: one day of training for one horse.
--- @param animal table RLRM Animal (a horse, not a sale animal)
function EqTrainingHooks.onHorseDay(animal)
    if g_currentMission == nil or not g_currentMission:getIsServer() then return end

    local record = EqRegistry.getOrCreate(animal)
    if record == nil then return end

    local sheet = EqTrainingHooks.sheets[record.id]
    EqTrainingHooks.sheets[record.id] = nil

    -- On box rest nothing trains: the day counts as idle, so the stats fade as they would.
    local resting = record.injury ~= nil
    local farmId = EqFacilityHooks.farmOfAnimal(animal)
    local owned, ridden = EqFacilityHooks.boostsFor(farmId, sheet)
    local day = {
        sheet = not resting and sheet or nil,
        riding = not resting and animal.riding or 0,
        dirt = animal.dirt,
        ageMonths = animal.age or 0,
        timeAdjustment = g_currentMission.environment.timeAdjustment or 1,
        facilityOwned = owned,
        facilityRidden = ridden,
        feedBoost = EqFeedHooks.getBoost(animal),
        rate = EqSettings.trainingRate(EqCompetitionManager.settings),
        staff = not resting and EqStaffManager.workFor(record, farmId) or nil,
    }
    local deltas, detail = EqTraining.applyDay(record, record:getCeilings(), day)
    if day.sheet ~= nil then
        record.form = EqTraining.mergeForm(record.form, day.sheet.month or 0, EqTraining.formFrom(day.sheet))
    end

    local notes = EqStatLog.explainDay(detail, day, { resting = resting, focus = record.focus, sheet = day.sheet,
        playerPoints = EqTraining.playerRidingPoints(day.sheet) })
    if record.form ~= nil and EqTraining.hasForm(record.form) then
        table.insert(notes, string.format("Peak form for month %d: sta +%.1f spd +%.1f agi +%.1f tem +%.1f", record.form.month or 0,
            record.form.stamina or 0, record.form.speed or 0, record.form.agility or 0, record.form.temperament or 0))
    end
    table.insert(notes, string.format("RLRM before its daily update: fitness %s health %s dirt %s riding %s",
        tostring(animal.fitness), tostring(animal.health), tostring(animal.dirt), tostring(animal.riding)))
    local today = g_currentMission.environment.currentMonotonicDay or 0
    EqStatLog.add(record.id, today, "daily training", deltas, notes, record.trained)
    -- The day that just ended: after a month change it still belongs to the month before.
    record:addGains(EqCompetitionManager.endedMonth(), deltas)

    Log:debug("EqTraining: %s riding=%s dirt=%s idle=%d -> sta %+.2f spd %+.2f agi %+.2f tem %+.2f",
        record.id, tostring(animal.riding), tostring(animal.dirt), record.idleDays,
        deltas.stamina, deltas.speed, deltas.agility, deltas.temperament)
end


--- The ground's slope along the horse, from the ground under its front and back hooves (the base
--- game's own two rays, which it only casts while the horse moves).
--- @param self table the horse
--- @param spec table spec_rideable
--- @param dx number heading x (flat, unit)
--- @param dz number heading z
--- @return number|nil radians, nose up positive; nil when a ray finds no ground
local function groundSlope(self, spec, dx, dz)
    local result = spec.groundRaycastResult
    local front, back = spec.frontCheckDistance, spec.backCheckDistance
    if raycastAll == nil or result == nil or type(front) ~= "number" or type(back) ~= "number" or front == back then
        return nil
    end
    local offset, reach = Rideable.GROUND_RAYCAST_OFFSET or 1, Rideable.GROUND_RAYCAST_MAXDISTANCE or 5
    local savedY, savedDistance, savedObject = result.y, result.distance, result.object
    local x, y, z = getWorldTranslation(self.rootNode)
    local function groundAt(along)
        result.distance = nil
        raycastAll(x + dx * along, y + offset, z + dz * along, 0, -1, 0, reach, "groundRaycastCallback", self,
            Rideable.GROUND_RAYCAST_COLLISIONMASK)
        return result.distance ~= nil and result.y or nil
    end
    local frontY, backY = groundAt(front), groundAt(back)
    result.y, result.distance, result.object = savedY, savedDistance, savedObject
    if frontY == nil or backY == nil then return nil end
    return math.atan2(frontY - backY, front - back)
end


--- Hold the body's tilt to EqJump.pitch, keeping its heading.
--- @param self table the horse
--- @param spec table spec_rideable
--- @param dt number ms
function EqTrainingHooks.limitPitch(self, spec, dt)
    local dx, dy, dz = localDirectionToWorld(self.rootNode, 0, 0, 1)
    local flat = math.sqrt(dx * dx + dz * dz)
    if flat < 1e-4 then
        local angle = spec.currentTurnAngle or 0
        dx, dz, flat = math.sin(angle), math.cos(angle), 1
    end
    local target = math.atan2(dy, flat)
    local onGround = spec.isOnGround ~= false
    local moving = math.abs(spec.currentSpeed or 0) > 0.001 or math.abs(spec.currentTurnSpeed or 0) > 0.001
    -- Standing still the base game leaves the tilt as it was: settle it on the ground under the
    -- hooves, measured once each time the horse comes to a stand.
    if onGround and not moving then
        if spec.eqStandSlope == nil then
            spec.eqStandSlope = groundSlope(self, spec, dx / flat, dz / flat) or false
        end
        if spec.eqStandSlope then target = spec.eqStandSlope end
    else
        spec.eqStandSlope = nil
    end
    if onGround then spec.eqPitchGrounded = true end
    local distance
    if not onGround then
        local ground = spec.groundRaycastResult
        distance = EqJump.airDistance(spec.eqPitchGrounded == true, ground ~= nil and ground.distance or nil,
            Rideable.GROUND_RAYCAST_MAXDISTANCE)
    end
    local pitch = EqJump.pitch(spec.eqPitch, target, onGround, distance, dt or 0)
    spec.eqPitch = pitch
    if math.abs(pitch - math.atan2(dy, flat)) < 1e-4 then return end
    local c = math.cos(pitch) / flat
    setDirection(self.rootNode, dx * c, math.sin(pitch), dz * c, 0, 1, 0)
end


--- Patch the base Rideable functions. Call at source time.
--- @param guarded function main.lua's error guard
function EqTrainingHooks.installRideable(guarded)
    Rideable.updateRiding = Utils.appendedFunction(Rideable.updateRiding, function(self, dt)
        if not EqMain.isActive or not self.isServer then return end
        guarded("riding tracker", function() EqTrainingHooks.onUpdateRiding(self, dt) end)
    end)

    -- The pose the animation picks in a jump (EqJump.closeToGround): the base game works out
    -- isCloseToGround just before this.
    if Rideable.updateAnimation ~= nil then
        Rideable.updateAnimation = Utils.prependedFunction(Rideable.updateAnimation, function(self)
            local spec = self.spec_rideable
            if not EqMain.isActive or spec == nil or spec.eqLaunch == nil or spec.isOnGround ~= false then return end
            guarded("jump pose", function()
                local ground = spec.groundRaycastResult
                local distance = ground ~= nil and type(ground.distance) == "number" and ground.distance or nil
                spec.isCloseToGround = EqJump.closeToGround(spec.isCloseToGround == true, spec.currentSpeedY or 0, distance)
                local launch = spec.eqLaunch
                if distance ~= nil and distance > (launch.highest or 0) then launch.highest = distance end
            end)
        end)
    end

    -- The body's tilt (EqJump.pitch): the base game sets it here from the ground under the hooves,
    -- and off a ledge pitched the horse nearly vertical. Only the look changes, on every machine.
    if Rideable.onUpdateInterpolation ~= nil then
        Rideable.onUpdateInterpolation = Utils.appendedFunction(Rideable.onUpdateInterpolation, function(self, dt)
            local spec = self.spec_rideable
            if not EqMain.isActive or spec == nil or self.rootNode == nil then return end
            guarded("body pitch", function() EqTrainingHooks.limitPitch(self, spec, dt) end)
        end)
    else
        Log:warning("EqTrainingHooks: Rideable.onUpdateInterpolation missing; body pitch not limited")
    end

    -- Jumps from a trot too (a collected jump, EqJump): the base game allows them from a canter.
    if Rideable.getIsRideableJumpAllowed ~= nil then
        Rideable.getIsRideableJumpAllowed = Utils.overwrittenFunction(Rideable.getIsRideableJumpAllowed,
            function(self, superFunc, allowWhileJump, ...)
                if superFunc(self, allowWhileJump, ...) then return true end
                local spec = self.spec_rideable
                if not EqMain.isActive or spec == nil or self.isBroken or Rideable.GAITTYPES == nil then return false end
                return spec.inputValues.currentGait == Rideable.GAITTYPES.TROT and (spec.isOnGround or allowWhileJump == true)
            end)
    end
    if Rideable.updateInputText ~= nil then
        Rideable.updateInputText = Utils.appendedFunction(Rideable.updateInputText, function(self)
            local spec = self.spec_rideable
            if not EqMain.isActive or spec == nil or spec.jumpEventId == nil or Rideable.GAITTYPES == nil then return end
            if spec.inputValues.currentGait ~= Rideable.GAITTYPES.TROT then return end
            guarded("trot jump key", function()
                g_inputBinding:setActionEventText(spec.jumpEventId, g_i18n:getText("input_JUMP"))
                g_inputBinding:setActionEventActive(spec.jumpEventId, true)
                g_inputBinding:setActionEventTextVisibility(spec.jumpEventId, true)
            end)
        end)
    end

    Rideable.jump = Utils.appendedFunction(Rideable.jump, function(self)
        if not EqMain.isActive or not self.isServer then return end
        guarded("jump tracker", function() EqTrainingHooks.onJump(self) end)
    end)

    -- The forward and back keys pick the gallop's pace, and a change the exertion system doesn't
    -- allow is undone (EqTrainingHooks.gaitAction).
    for name, key in pairs({ actionEventAccelerate = "forward", actionEventBrake = "back" }) do
        if type(Rideable[name]) == "function" then
            Rideable[name] = Utils.overwrittenFunction(Rideable[name], function(self, superFunc, actionName, inputValue, ...)
                if not EqMain.isActive then return superFunc(self, actionName, inputValue, ...) end
                -- The horse stands while its rider edits a dressage test (EqDressageEditor).
                if EqDressageEditor.holds(self) then return end
                guarded("gallop key", function() EqTrainingHooks.beforeGaitAction(self, key, inputValue) end)
                local result = superFunc(self, actionName, inputValue, ...)
                guarded("gallop key", function() EqTrainingHooks.afterGaitAction(self) end)
                return result
            end)
            Log:info("Gallop keys: wrapped Rideable.%s", name)
        else
            Log:warning("EqTrainingHooks: Rideable.%s missing; the gallop keys only work through the key poll", name)
        end
    end

    if Rideable.onRegisterActionEvents ~= nil then
        Rideable.onRegisterActionEvents = Utils.appendedFunction(Rideable.onRegisterActionEvents,
            function(self, isActiveForInput, isActiveForInputIgnoreSelection)
                if not EqMain.isActive or not self.isClient then return end
                guarded("training view key", function() EqTrainingHooks.onRegisterActionEvents(self, isActiveForInputIgnoreSelection) end)
            end)
    else
        Log:warning("EqTrainingHooks: Rideable.onRegisterActionEvents missing; no training view key")
    end

    -- The riding draw also runs the gait keys, rounds and course recording. While the HUD is
    -- hidden the game may stop calling the vehicle's draw, so then the same work runs from the
    -- update instead, with nothing drawn (EqTrainingHud.gameHudHidden), and rounds keep going.
    Rideable.onDraw = Utils.appendedFunction(Rideable.onDraw, function(self, isActiveForInput, isActiveForInputIgnoreSelection)
        if not EqMain.isActive or EqTrainingHud.gameHudHidden() then return end
        guarded("training overlay", function() EqTrainingHooks.onDraw(self, isActiveForInputIgnoreSelection) end)
    end)
    if Rideable.onUpdate ~= nil then
        Rideable.onUpdate = Utils.appendedFunction(Rideable.onUpdate, function(self, dt, isActiveForInput, isActiveForInputIgnoreSelection)
            if not EqMain.isActive or not self.isClient or not EqTrainingHud.gameHudHidden() then return end
            guarded("training overlay (HUD hidden)", function() EqTrainingHooks.onDraw(self, isActiveForInputIgnoreSelection) end)
        end)
    else
        Log:warning("EqTrainingHooks: Rideable.onUpdate missing; rounds may stop while the HUD is hidden")
    end
    -- Dressage markers lose their collision as they are found; the tag comes down once nobody
    -- rides to it.
    -- "GET ON YOUR HORSE" is drawn by the mission: the rider is off, so no horse draws it.
    local missionClass = FSBaseMission ~= nil and FSBaseMission.draw ~= nil and FSBaseMission or BaseMission
    if missionClass ~= nil and missionClass.draw ~= nil then
        missionClass.draw = Utils.appendedFunction(missionClass.draw, function()
            if not EqMain.isActive or EqTrainingHud.gameHudHidden() then return end
            guarded("get on your horse", EqTrainingHud.drawGetOn)
        end)
    end
    FSBaseMission.update = Utils.appendedFunction(FSBaseMission.update, function()
        if not EqMain.isActive then return end
        guarded("dressage markers", EqDressageHooks.update)
        guarded("course recording", EqCourseHooks.update)
        guarded("dressage test editor", EqDressageEditor.update)
        guarded("show jump poles", EqPoles.update)
    end)
end


--- Hook RLRM's daily horse tick. Call once, after EqRLRM.init succeeded.
--- @param guarded function main.lua's error guard
function EqTrainingHooks.installDaily(guarded)
    local animalHorse = EqRLRM.get("AnimalHorse")
    animalHorse.processRidingUpdate = Utils.prependedFunction(animalHorse.processRidingUpdate, function(animal)
        guarded("daily training", function() EqTrainingHooks.onHorseDay(animal) end)
    end)
    Log:debug("EqTrainingHooks: hooked AnimalHorse.processRidingUpdate")
end

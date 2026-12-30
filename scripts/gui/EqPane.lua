--[[
    EqPane.lua
    Our horse rows in the animal details pane of Realistic Livestock 1.5 and later.

    RLRM 1.5.0.0 replaced its old detail pane (Pedigree/Genetics columns and a stat grid, which
    EqInfoDisplay.renderSkills clones) with one table of pooled rows (paneRow[1..27]) that
    RLDetailPaneHelper.renderPane fills from RLAnimalPaneRows. With that pane:

    - Skill potential / Skills: a band of our own rows right under RLRM's Condition / Production
      band, so it shows without scrolling (James 2026-12-30). The rows are clones of a pool row,
      moved within the pane's ScrollingLayout to sit before RLRM's first gap row, so RLRM's pool
      and its row count stay untouched. Hidden for any other animal.
    - Status (injured, in quarantine, retired, settling in): a horse row in RLRM's Condition column,
      in RLRM's warning colour. Being a type row it also shows on the Esc > Animals page.
    - A full riding bar: Daily riding reads "100 % - full" in the warning colour.
    - A horse's table is laid out to James's sketch (EqPane.horseTableRows): Condition | Production
      with Diseases under it, Skills, Genetics | Value as; Per day (food, water, straw, manure)
      moves to the very bottom in our own rows, the only part below the scroll.
    - Hide meat quality: the Meat Quality genetics row is left out of the pane's facts.

    Older RLRM builds keep EqInfoDisplay's own path; EqPane.isAvailable() tells them apart.
]]

EqPane = {}

local Log = EqLog

-- Our level rule in RLRM's PANE_LEVEL_THRESHOLDS: a row with levelValue 0 reads as a warning.
EqPane.ALERT_RULE = "eqAlert"

-- Rows in our band: a gap, the header, one per stat, then Role | Favourite event.
EqPane.GAP_ROWS = 1
EqPane.SKILL_ROWS = EqPane.GAP_ROWS + 1 + #EqConstants.STAT_KEYS + 1

-- RLRM's Per day block (food, water, straw, manure) moves for horses to the bottom of the pane,
-- below the scroll (James 2026-12-30): a gap, its header, then up to this many lines.
EqPane.PER_DAY_LINES = 5
EqPane.PER_DAY_ROWS = EqPane.GAP_ROWS + 1 + EqPane.PER_DAY_LINES


--- @return boolean true when the running RLRM draws the pooled-row pane (1.5 and later)
function EqPane.isAvailable()
    local paneRows = EqRLRM.get("RLAnimalPaneRows")
    local helper = EqRLRM.get("RLDetailPaneHelper")
    local infoService = EqRLRM.get("RLAnimalInfoService")
    return type(paneRows) == "table" and type(paneRows.tableRows) == "function"
        and type(helper) == "table" and type(helper.renderPane) == "function"
        and type(helper.updateAnimalDisplay) == "function"
        and type(infoService) == "table" and type(infoService.getPaneFacts) == "function"
end


local function isHorse(animal)
    return EqBreeds.isHorse(animal)
end


--- Copy the text style a pool row's element had before RLRM restyled it for a note.
--- @param target table cloned text element
--- @param source table the pool element it was cloned from
local function resetStyle(target, source)
    if source.rlBaseTextSize == nil then return end
    target.textMaxWidth = source.rlBaseTextMaxWidth or nil
    target.textSize = source.rlBaseTextSize
    target.defaultTextSize = source.rlBaseDefaultTextSize
    target.textBold = source.rlBaseTextBold
    target.textUpperCase = source.rlBaseTextUpperCase
    if source.rlBaseTextColor and target.setTextColor ~= nil then target:setTextColor(unpack(source.rlBaseTextColor)) end
end


--- Make one of the frame's own row sets once: clones of its last pool row, at the end of the pane's layout.
--- @param frame table an RLRM menu frame with the pooled pane
--- @param key string|nil the frame field that keeps the set: "eqPaneRows" (Skills, the default) or "eqPerDayRows"
--- @param count number|nil rows in the set, default EqPane.SKILL_ROWS
--- @return table|nil rows { { row, leftHeader, leftLabel, leftValue, rightHeader, rightLabel, rightValue } }
function EqPane.ensureRows(frame, key, count)
    key = key or "eqPaneRows"
    if frame[key] ~= nil then return frame[key] end
    local pool = frame.paneRow
    if type(pool) ~= "table" or #pool == 0 then return nil end
    local source = pool[#pool]
    local parent = source.parent
    if parent == nil or source.clone == nil then return nil end

    count = count or EqPane.SKILL_ROWS
    local rows = {}
    for i = 1, count do
        local row = source:clone(parent, false, true)
        if row == nil or row.elements == nil or #row.elements < 6 then
            Log:warning("EqPane: the pane's pool row has %d parts, not 6; skills rows not added",
                row ~= nil and row.elements ~= nil and #row.elements or 0)
            if row ~= nil and row.delete ~= nil then row:delete() end
            for _, made in ipairs(rows) do made.row:delete() end
            frame[key] = false
            return nil
        end
        for index, element in ipairs(row.elements) do
            if source.elements[index] ~= nil then resetStyle(element, source.elements[index]) end
        end
        local e = row.elements
        rows[i] = { row = row, leftHeader = e[1], leftLabel = e[2], leftValue = e[3],
            rightHeader = e[4], rightLabel = e[5], rightValue = e[6] }
        row:setVisible(false)
    end
    frame[key] = rows
    Log:debug("EqPane: added %d rows (%s) to a details pane", count, key)
    return rows
end


--- @param part table text element
--- @param text string|nil nil hides it
--- @param color table|nil
local function setPart(part, text, color)
    part:setVisible(text ~= nil)
    part:setText(text or "")
    if color ~= nil and part.setTextColor ~= nil then part:setTextColor(unpack(color)) end
end


--- @param slot table one of our rows
--- @param kind string "blank", "header" or "row"
--- @param left table|nil header: { text }; row: { label, value, labelColor, valueColor }
--- @param right table|nil
local function fillRow(slot, kind, left, right)
    slot.row:setVisible(true)
    local header = kind == "header"
    local row = kind == "row"
    setPart(slot.leftHeader, header and left ~= nil and left.text or nil)
    setPart(slot.rightHeader, header and right ~= nil and right.text or nil)
    setPart(slot.leftLabel, row and left ~= nil and left.label or nil, row and left ~= nil and left.labelColor or nil)
    setPart(slot.leftValue, row and left ~= nil and left.value or nil, row and left ~= nil and left.valueColor or nil)
    setPart(slot.rightLabel, row and right ~= nil and right.label or nil, row and right ~= nil and right.labelColor or nil)
    setPart(slot.rightValue, row and right ~= nil and right.value or nil, row and right ~= nil and right.valueColor or nil)
end


--- The band's contents for a horse, in pane order.
--- @param record table EqHorseRecord
--- @return table lines { { kind, left, right } }
function EqPane.lines(record)
    local lines = {}
    for _ = 1, EqPane.GAP_ROWS do table.insert(lines, { kind = "blank" }) end

    local unvetted = EqInfoDisplay.isUnvetted(record)
    table.insert(lines, { kind = "header",
        left = { text = g_i18n:getText(unvetted and "eq_ui_skillPotentialDealer" or "eq_ui_skillPotential") },
        right = { text = g_i18n:getText("eq_ui_skills") } })

    local ceilings, gains = record:getShownCeilings(), EqInfoDisplay.recentGains(record)
    for _, stat in ipairs(EqConstants.STAT_KEYS) do
        local title, statColor = EqInfoDisplay.statTitle(stat), EqInfoDisplay.STAT_COLOR[stat]
        local skill, skillColor = EqInfoDisplay.skillValue(record.trained[stat] or 0, gains[stat], stat)
        table.insert(lines, { kind = "row",
            left = { label = title, labelColor = statColor, value = EqInfoDisplay.potentialText(ceilings[stat], unvetted),
                valueColor = EqInfoDisplay.skillColor(ceilings[stat], stat) },
            right = { label = title, labelColor = statColor, value = skill, valueColor = skillColor } })
    end

    local role = EqRole.shown(record)
    table.insert(lines, { kind = "row",
        left = { label = g_i18n:getText("eq_role_title"), labelColor = EqRole.COLOR, value = EqRole.text(role),
            valueColor = EqRole.isShown(record) and EqRole.COLOR or EqInfoDisplay.NO_ROLE_COLOR },
        right = { label = g_i18n:getText("eq_specialty_title"), value = EqCompetitionManager.specialtyText(record) } })
    return lines
end


--- RLRM's own text for one of its l10n keys (our g_i18n can't read RLRM's texts).
--- @param key string
--- @return string
function EqPane.rlrmText(key)
    local helper = EqRLRM.get("RLDetailPaneHelper")
    if helper ~= nil and type(helper.renderRowLabel) == "function" then
        local ok, text = pcall(helper.renderRowLabel, { labelKey = key })
        if ok and type(text) == "string" then return text end
    end
    return g_i18n:getText(key)
end


--- A disease entry as a table cell, as RLRM's tableRows makes it.
--- @param entry table from the pane's diseaseRows
--- @return table cell
local function diseaseCell(entry)
    local cell = { colorKey = entry.colorKey }
    if entry.name ~= nil then cell.label = entry.name else cell.labelKey = entry.nameKey end
    if entry.statusText ~= nil then
        cell.valueText = entry.statusText
    elseif entry.statusKey ~= nil then
        cell.valueKey = entry.statusKey
    end
    return cell
end


--- A horse's table, laid out to James's sketch (2026-12-30) so all but Per day fits on screen:
--- Condition | Production with Diseases under it, a gap (our Skills band goes in front of it),
--- then Genetics | Value as, then the monitor note. Per day is drawn by EqPane.renderPerDay.
--- @param pane table from RLAnimalPaneRows.build
--- @return table rows RLRM table rows
--- @return number|nil diseaseHeader the row whose right half shows the Diseases header
function EqPane.horseTableRows(pane)
    local out = {}
    local left = pane.condition or {}
    local right = {}
    if pane.productionEmptyKey ~= nil then
        right[1] = { wideLabel = true, labelKey = pane.productionEmptyKey }
    else
        for _, cell in ipairs(pane.production or {}) do table.insert(right, cell) end
    end
    local headerAt
    if pane.diseaseVisible then
        -- A plain cell stands in for the header; EqPane.render turns that half into a header.
        table.insert(right, { label = "", valueText = "", eqHeader = "rl_menu_info_diseases_header" })
        headerAt = #right
        for _, entry in ipairs(pane.diseaseRows or {}) do table.insert(right, diseaseCell(entry)) end
    end
    local diseaseHeader
    for i = 1, math.max(#left, #right) do
        out[#out + 1] = { kind = "row", left = left[i], right = right[i] }
        if i == headerAt then diseaseHeader = #out end
    end

    for _ = 1, EqPane.GAP_ROWS do out[#out + 1] = { kind = "blank" } end
    out[#out + 1] = { kind = "header", left = "rl_menu_info_genetics_header", right = "rl_ui_pane_valueAs" }
    local genetics, values = pane.genetics or {}, pane.values or {}
    for i = 1, math.max(#genetics, #values) do
        out[#out + 1] = { kind = "row", left = genetics[i], right = values[i] }
    end

    if pane.monitorNote ~= nil then
        for _ = 1, EqPane.GAP_ROWS do out[#out + 1] = { kind = "blank" } end
        out[#out + 1] = { kind = "note", left = pane.monitorNote }
    end
    return out, diseaseHeader
end


--- The first gap row in RLRM's table, which ends its Condition / Production band.
--- @param tableRows table|nil RLAnimalPaneRows.tableRows's result
--- @return number|nil index into the frame's paneRow pool
function EqPane.firstGap(tableRows)
    if type(tableRows) ~= "table" then return nil end
    for index, row in ipairs(tableRows) do
        if type(row) == "table" and row.kind == "blank" then return index end
    end
    return nil
end


--- Put our rows just before pool row `before` in the pane's layout (so right under RLRM's
--- Condition / Production band, where they show without scrolling), or at the end.
--- @param rows table our rows
--- @param before table|nil a pool row
function EqPane.place(rows, before)
    local parent = rows[1].row.parent
    local elements = parent ~= nil and parent.elements or nil
    if type(elements) ~= "table" then return end
    local ours = {}
    for _, slot in ipairs(rows) do ours[slot.row] = true end
    for i = #elements, 1, -1 do
        if ours[elements[i]] then table.remove(elements, i) end
    end
    local at = #elements + 1
    if before ~= nil then
        for i, element in ipairs(elements) do
            if element == before then at = i break end
        end
    end
    for i, slot in ipairs(rows) do table.insert(elements, at + i - 1, slot.row) end
end


--- Appended to RLDetailPaneHelper.updateAnimalDisplay: fill our band for a horse, hide it otherwise.
--- @param frame table RLRM menu frame
--- @param animal table|nil
function EqPane.render(frame, animal)
    if type(frame) ~= "table" or frame.paneRow == nil then return end
    local record = animal ~= nil and isHorse(animal) and EqRegistry.getOrCreate(animal) or nil
    local rows = record ~= nil and EqPane.ensureRows(frame) or (frame.eqPaneRows or nil)
    if not rows then return end

    if record ~= nil then
        EqPane.place(rows, frame.eqFirstGap ~= nil and frame.paneRow[frame.eqFirstGap] or nil)
    end
    local lines = record ~= nil and EqPane.lines(record) or {}
    for i, slot in ipairs(rows) do
        local line = lines[i]
        if line == nil then
            slot.row:setVisible(false)
        else
            fillRow(slot, line.kind, line.left, line.right)
        end
    end
    EqPane.showDiseaseHeader(frame, record ~= nil and frame.eqDiseaseHeader or nil)
    EqPane.renderPerDay(frame, record ~= nil and frame.eqPerDay or nil)
    local layout = frame.animalScrollLayout or rows[1].row.parent
    if layout ~= nil and layout.invalidateLayout ~= nil then layout:invalidateLayout() end
end


--- Turn the right half of pool row `index` into RLRM's Diseases header (EqPane.horseTableRows).
--- @param frame table RLRM menu frame
--- @param index number|nil
function EqPane.showDiseaseHeader(frame, index)
    if index == nil then return end
    local header = type(frame.paneRightHeader) == "table" and frame.paneRightHeader[index] or nil
    if header == nil then return end
    header:setText(EqPane.rlrmText("rl_menu_info_diseases_header"))
    header:setVisible(true)
    for _, list in ipairs({ frame.paneRightLabel, frame.paneRightValue }) do
        local part = type(list) == "table" and list[index] or nil
        if part ~= nil then part:setVisible(false) end
    end
end


--- Draw a horse's Per day lines in our own rows at the very end of the pane, or hide them.
--- @param frame table RLRM menu frame
--- @param cells table|nil the pane's perDay cells, taken out of RLRM's table by the renderPane hook
function EqPane.renderPerDay(frame, cells)
    local show = type(cells) == "table" and #cells > 0
    local rows = show and EqPane.ensureRows(frame, "eqPerDayRows", EqPane.PER_DAY_ROWS) or (frame.eqPerDayRows or nil)
    if not rows then return end
    if not show then
        for _, slot in ipairs(rows) do slot.row:setVisible(false) end
        return
    end
    EqPane.place(rows, nil)
    local helper = EqRLRM.get("RLDetailPaneHelper")
    local lines = {}
    for _ = 1, EqPane.GAP_ROWS do table.insert(lines, { kind = "blank" }) end
    table.insert(lines, { kind = "header", left = { text = EqPane.rlrmText("rl_ui_pane_perDay") } })
    for i = 1, math.min(#cells, EqPane.PER_DAY_LINES) do
        local cell = cells[i]
        local label = helper ~= nil and helper.renderRowLabel ~= nil and helper.renderRowLabel(cell) or (cell.label or "")
        local value = helper ~= nil and helper.renderRowValue ~= nil and helper.renderRowValue(cell) or (cell.valueText or "")
        local color = helper ~= nil and helper.rowValueColor ~= nil and helper.rowValueColor(cell, false) or nil
        table.insert(lines, { kind = "row", left = { label = label, value = value, valueColor = color } })
    end
    for i, slot in ipairs(rows) do
        local line = lines[i]
        if line == nil then slot.row:setVisible(false) else fillRow(slot, line.kind, line.left, line.right) end
    end
end


--- After AnimalHorse.addPaneRows has run: the status row and a full riding bar.
--- @param animal table RLRM Animal (a horse)
--- @param condition table Condition column rows, appended
--- @param production table Production column rows
function EqPane.addPaneRows(animal, condition, production)
    if not isHorse(animal) then return end
    local record = EqRegistry.getOrCreate(animal)
    if record == nil then return end

    local status = EqInfoDisplay.statusText(record, animal)
    if status ~= nil and type(condition) == "table" then
        table.insert(condition, { label = g_i18n:getText("eq_status_title"), valueText = status,
            levelRule = EqPane.ALERT_RULE, levelValue = 0 })
    end

    if EqInfoDisplay.isRidingFull(animal) and type(production) == "table" then
        local title = g_i18n:getText("ui_horseDailyRiding")
        for _, row in ipairs(production) do
            if row.label == title and row.valueText ~= nil then
                row.valueText = string.format(g_i18n:getText("eq_ui_ridingFullValue"), row.valueText)
                row.levelRule, row.levelValue = EqPane.ALERT_RULE, 0
            end
        end
    end
end


--- After RLAnimalInfoService.getPaneFacts: drop Meat Quality from a horse's genetics.
--- @param animal table|nil
--- @param facts table|nil changed in place
function EqPane.filterFacts(animal, facts)
    if not EqInfoDisplay.hideMeatQuality or type(facts) ~= "table" or type(facts.geneticsRows) ~= "table" then return end
    if not isHorse(animal) then return end
    for i = #facts.geneticsRows, 1, -1 do
        if facts.geneticsRows[i].labelKey == EqInfoDisplay.MEAT_LABEL_KEY then table.remove(facts.geneticsRows, i) end
    end
end


--- Hook RLRM 1.5's pane. Call once, after EqRLRM.init, when EqPane.isAvailable().
--- @param guarded function main.lua's error guard
function EqPane.install(guarded)
    local constants = EqRLRM.get("RLConstants")
    if type(constants) == "table" and type(constants.PANE_LEVEL_THRESHOLDS) == "table" then
        constants.PANE_LEVEL_THRESHOLDS[EqPane.ALERT_RULE] = { warningBelow = 1 }
    end

    local helper = EqRLRM.get("RLDetailPaneHelper")
    local paneRows = EqRLRM.get("RLAnimalPaneRows")
    helper.renderPane = Utils.prependedFunction(helper.renderPane, function(frame, pane, animal)
        guarded("skills pane place", function()
            frame.eqPerDay, frame.eqDiseaseHeader = nil, nil
            if type(pane) == "table" and isHorse(animal) then
                -- Per day leaves RLRM's table (EqPane.renderPerDay draws it at the bottom), and the
                -- table takes our horse layout (EqPane.horseTableRows).
                frame.eqPerDay, pane.perDay = pane.perDay, {}
                pane.eqHorse = true
            end
            local rows, diseaseHeader = paneRows.tableRows(pane)
            frame.eqFirstGap = EqPane.firstGap(rows)
            frame.eqDiseaseHeader = pane.eqHorse and diseaseHeader or nil
        end)
    end)
    local tableRows = paneRows.tableRows
    paneRows.tableRows = function(pane, ...)
        if type(pane) == "table" and pane.eqHorse then
            local ok, rows, diseaseHeader = pcall(EqPane.horseTableRows, pane)
            if ok then return rows, diseaseHeader end
            Log:error("EqPane: horse table layout failed: %s", tostring(rows))
        end
        return tableRows(pane, ...)
    end
    helper.updateAnimalDisplay = Utils.appendedFunction(helper.updateAnimalDisplay, function(frame, animal)
        guarded("skills pane", function() EqPane.render(frame, animal) end)
    end)

    local infoService = EqRLRM.get("RLAnimalInfoService")
    local getPaneFacts = infoService.getPaneFacts
    infoService.getPaneFacts = function(animal, ...)
        local facts = getPaneFacts(animal, ...)
        guarded("horse pane facts", function()
            EqPane.filterFacts(animal, facts)
            -- The horse's own rows are in the facts by now (AnimalHorse.addPaneRows ran inside), and
            -- RLAnimalPaneRows.build reads them after this returns. Done here rather than by hooking
            -- addPaneRows, which RLRM's per-type table may have captured before we loaded.
            if type(facts) == "table" then EqPane.addPaneRows(animal, facts.typeCondition, facts.typeProduction) end
        end)
        return facts
    end
    Log:debug("EqPane: hooked RLRM's details pane (RLRM 1.5 layout)")
end

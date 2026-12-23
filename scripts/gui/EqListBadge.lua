--[[
    EqListBadge.lua
    Marks a horse waiting for Manual Transport delivery in RLRM's animal lists (Transfer, Move,
    Sell, Animals and the rest), so the player can see which horse to load at the stable without
    remembering it, and a horse in quarantine abroad (EqQuarantine), which isn't in its pasture. Otherwise a horse with a role (EqRole) shows it there, unless RLRM has a mark
    of its own on the horse. Wraps RLAnimalQuery.formatAnimalRow, which every RLRM list frame builds its
    rows through, and fills the row's descriptor badge, the same corner RLRM uses for its marks.
    The badge sits bottom right by default, where RLRM's status icons (pregnant, sick) also go,
    so it is moved to the card's top right corner, above the checkbox, a little smaller.
    A horse whose riding bar is full today (no training left) also gets a Zzz icon in RLRM's
    status icon row (RLAnimalQuery.resolveStatusIcons), at the right end, next to the
    pregnant/sick icons. The row has six slots; a horse uses at most four of RLRM's (three
    disease, one fertility; no production icons), so the Zzz never pushes one off.
    No RLRM file changes.
]]

EqListBadge = {}

local Log = EqLog


--- @param row table RLRM's formatted row
--- @param item table|nil the list item, with .cluster the RLRM Animal
function EqListBadge.apply(row, item)
    local animal = item ~= nil and item.cluster or nil
    if not EqBreeds.isHorse(animal) then return end
    row.eqTired = EqListBadge.isTired(animal)
    if not EqCompetitionManager.awaitingDelivery(animal) then
        -- In quarantine abroad: it isn't in the pasture, so say where it is.
        if EqQuarantine.isIn(EqRegistry.getById(EqRegistry.getId(animal) or "")) then
            row.descriptorVisible = true
            row.descriptorText = g_i18n:getText("eq_ui_status_quarantine")
            return
        end
        local record = not row.descriptorVisible and EqRegistry.getOrCreate(animal) or nil
        if EqRole.isShown(record) then
            row.descriptorVisible = true
            row.descriptorText = EqRole.text(EqRole.shown(record))
        end
        return
    end

    -- Ours beats RLRM's mark text: a delivery has a deadline, a mark does not.
    row.descriptorVisible = true
    row.descriptorText = g_i18n:getText("eq_ui_status_awaitingDelivery")
end


-- The Zzz status icon: our atlas slice (EqEventsFrame.registerIcons) and a soft lavender blue,
-- in the range of RLRM's own status colours. Selected cards turn it dark, as RLRM does.
EqListBadge.TIRED_ICON = { slice = "eqMenu.zzz", r = 0.62, g = 0.68, b = 0.95 }


--- @param animal table RLRM Animal (a horse)
--- @return boolean true once its riding bar is full: no more training today (the same test
--- EqTrainingHooks uses for "worn"); the game empties the bar at the day change
function EqListBadge.isTired(animal)
    return (tonumber(animal.riding) or 0) >= 100
end


--- RLRM's icons for a row, with the Zzz added at the right end for a tired horse.
--- @param icons table from RLAnimalQuery.resolveStatusIcons
--- @param row table the formatted row
--- @return table icons
function EqListBadge.addStatusIcons(icons, row)
    if type(icons) == "table" and type(row) == "table" and row.eqTired then
        icons[#icons + 1] = EqListBadge.TIRED_ICON
    end
    return icons
end


-- RLRM's list frames that show the badge, each with a populateCellForItemInSection.
EqListBadge.FRAMES = { "RLMenuBuyFrame", "RLMenuInfoFrame", "RLMenuMoveFrame", "RLMenuSellFrame", "RLMenuTransferFrame" }

-- How far the badge moves up: the card's height less this much. RLRM places it 17px up from
-- the bottom; card height - 42px puts the text just inside the top edge, above the checkbox
-- (checked in game: 22px left it in the header row above the card, 36px poked over the edge).
EqListBadge.TOP_OFFSET_PX = 42
EqListBadge.TEXT_SCALE = 0.72


--- Move a card's badge from the bottom right to the top right corner. Done once per card;
--- the list reuses its cards, so the badge stays there for every row (RLRM's marks too).
--- Works in the card's own sizes, as laid out by its profile, since a card's screen position
--- isn't settled while the list fills it.
--- @param cell table the list card
function EqListBadge.moveToTop(cell)
    local badge = cell.getAttribute ~= nil and cell:getAttribute("herdsmanPurchase") or nil
    if badge == nil or badge.eqTopRight or badge.position == nil or cell.size == nil or g_pixelSizeScaledY == nil then
        return
    end
    local height = cell.size[2]
    if type(height) ~= "number" or height <= EqListBadge.TOP_OFFSET_PX * g_pixelSizeScaledY then return end
    badge.eqTopRight = true

    if badge.setTextSize ~= nil and badge.textSize ~= nil then
        badge:setTextSize(badge.textSize * EqListBadge.TEXT_SCALE)
    end
    local y = badge.position[2] + height - EqListBadge.TOP_OFFSET_PX * g_pixelSizeScaledY
    if not EqListBadge.logged then
        EqListBadge.logged = true
        Log:info("EqListBadge: badge moved up (card height %.4f, y %.4f -> %.4f)", height, badge.position[2], y)
    end
    badge:setPosition(badge.position[1], y)
end


-- RLRM's insemination (AI) tab: its cards show the stallion's overall RLRM genetics as one big
-- word. For a horse that word becomes a smaller "Bloodline: Very good", with "Talent: Gifted"
-- under it (James, 2026-12-23). The talent is that of the record the stallion's foals inherit
-- from (EqRegistry.getParentGenes: its record, or the one its identifier rolls to).
EqListBadge.AI_TEXT_SCALE = 0.62
EqListBadge.AI_LINE_PX = 17
EqListBadge.aiRecords = {}


--- The record whose genes an AI stallion passes on, cached by id (not stored in the registry).
--- @param cluster table RLRM Animal
--- @return table|nil record
function EqListBadge.aiRecord(cluster)
    local id = EqRegistry.getId(cluster)
    if id == nil then return nil end
    local record = EqRegistry.records[id] or (EqRegistry.dealer[id] ~= nil and EqRegistry.dealer[id].record) or EqListBadge.aiRecords[id]
    if record == nil then
        record = EqRegistry.rollRecord(id, 0, nil, false, EqBreeds.breedOf(cluster))
        EqListBadge.aiRecords[id] = record
    end
    return record
end


--- Restyle an AI tab card after RLRM filled it.
function EqListBadge.aiCard(frame, list, section, index, cell)
    local price = cell.getAttribute ~= nil and cell:getAttribute("price") or nil
    if price == nil or price.position == nil or price.textSize == nil or price.setTextSize == nil then return end
    if price.eqBaseSize == nil then
        price.eqBaseSize, price.eqBaseY = price.textSize, price.position[2]
    end

    local cluster = EqListBadge.cardCluster(frame, list, section, index)
    local record = EqBreeds.isHorse(cluster) and EqListBadge.aiRecord(cluster) or nil

    if record == nil then
        -- another species on a reused card: as RLRM made it
        price:setTextSize(price.eqBaseSize)
        price:setPosition(price.position[1], price.eqBaseY)
        if cell.eqTalent ~= nil then cell.eqTalent:setVisible(false) end
        return
    end

    local line = EqListBadge.AI_LINE_PX * (g_pixelSizeScaledY or 0)
    price:setTextSize(price.eqBaseSize * EqListBadge.AI_TEXT_SCALE)
    price:setPosition(price.position[1], price.eqBaseY + line * 0.35)
    price:setText(string.format(g_i18n:getText("eq_ui_bloodline"), price.text or ""))

    local talent = cell.eqTalent
    if talent == nil and price.clone ~= nil then
        talent = price:clone(cell)
        talent.name = "eqTalent"
        cell.eqTalent = talent
    end
    if talent ~= nil then
        talent:setTextSize(price.eqBaseSize * EqListBadge.AI_TEXT_SCALE)
        talent:setPosition(price.position[1], price.eqBaseY + line * 0.35 - line)
        talent:setText(EqTalent.text(record))
        talent:setVisible(true)
    end
end


-- RLRM's buy list: its cards show the price where the AI tab shows the rating, so for a horse
-- the price gets a little smaller and one small line under it carries both words, "Bloodline:
-- Very good · Talent: Gifted?" (James, 2026-12-23). Bloodline is RLRM's own overall genetics
-- word (RLAIStockService.getQualityLabel, as on the AI tab); talent is the dealer's estimate
-- until revealed, so the list doesn't give the real potential away.
EqListBadge.BUY_PRICE_SCALE = 0.8
EqListBadge.BUY_LINE_SCALE = 0.5
EqListBadge.BUY_LINE_PX = 18
EqListBadge.BUY_SEPARATOR = "  ·  "


--- The item a frame's card shows, as RLRM finds it.
function EqListBadge.cardCluster(frame, list, section, index)
    if list ~= frame.animalList or frame.sectionOrder == nil or frame.itemsBySection == nil then return nil end
    local items = frame.itemsBySection[frame.sectionOrder[section]]
    local item = items ~= nil and items[index] or nil
    return item ~= nil and item.cluster or nil
end


--- RLRM's word for an animal's overall genetics, translated.
--- @param cluster table RLRM Animal
--- @return string|nil text
function EqListBadge.bloodlineWord(cluster)
    local service = EqRLRM.get("RLAIStockService")
    if service == nil or type(service.getQualityLabel) ~= "function" then return nil end
    local key = service.getQualityLabel(cluster)
    local texts = EqRLRM.env ~= nil and EqRLRM.env.g_i18n or g_i18n
    return texts:getText(key)
end


--- Restyle a buy list card after RLRM filled it.
function EqListBadge.buyCard(frame, list, section, index, cell)
    local price = cell.getAttribute ~= nil and cell:getAttribute("price") or nil
    if price == nil or price.position == nil or price.textSize == nil or price.setTextSize == nil then return end
    if price.eqBaseSize == nil then
        price.eqBaseSize, price.eqBaseY = price.textSize, price.position[2]
    end

    local cluster = EqListBadge.cardCluster(frame, list, section, index)
    local record = EqBreeds.isHorse(cluster) and EqRegistry.getOrCreate(cluster) or nil
    if record == nil then
        price:setTextSize(price.eqBaseSize)
        price:setPosition(price.position[1], price.eqBaseY)
        if cell.eqTalent ~= nil then cell.eqTalent:setVisible(false) end
        return
    end

    local px = g_pixelSizeScaledY or 0
    local lift = price.eqBaseSize * (1 - EqListBadge.BUY_PRICE_SCALE) * 0.5
    price:setTextSize(price.eqBaseSize * EqListBadge.BUY_PRICE_SCALE)
    price:setPosition(price.position[1], price.eqBaseY + lift)

    local line = cell.eqTalent
    if line == nil and price.clone ~= nil then
        line = price:clone(cell)
        line.name = "eqTalent"
        cell.eqTalent = line
    end
    if line ~= nil then
        local text = EqTalent.text(record)
        local word = EqListBadge.bloodlineWord(cluster)
        if word ~= nil then
            text = string.format(g_i18n:getText("eq_ui_bloodline"), word) .. EqListBadge.BUY_SEPARATOR .. text
        end
        line:setTextSize(price.eqBaseSize * EqListBadge.BUY_LINE_SCALE)
        line:setPosition(price.position[1], price.eqBaseY + lift - EqListBadge.BUY_LINE_PX * px)
        line:setText(text)
        line:setVisible(true)
    end
end


--- @param guarded function main.lua's error guard
function EqListBadge.install(guarded)
    local query = EqRLRM.get("RLAnimalQuery")
    local original = query.formatAnimalRow
    query.formatAnimalRow = function(item, ...)
        local row = original(item, ...)
        if type(row) == "table" then
            guarded("list delivery badge", function() EqListBadge.apply(row, item) end)
        end
        return row
    end
    Log:debug("EqListBadge: hooked RLAnimalQuery.formatAnimalRow")

    if type(query.resolveStatusIcons) == "function" then
        local resolve = query.resolveStatusIcons
        query.resolveStatusIcons = function(row, ...)
            local icons = resolve(row, ...)
            guarded("list tired icon", function() icons = EqListBadge.addStatusIcons(icons, row) end)
            return icons
        end
    end

    for _, name in ipairs(EqListBadge.FRAMES) do
        local frame = EqRLRM.get(name)
        if frame ~= nil and type(frame.populateCellForItemInSection) == "function" then
            local populate = frame.populateCellForItemInSection
            frame.populateCellForItemInSection = function(self, list, section, index, cell, ...)
                local result = populate(self, list, section, index, cell, ...)
                if type(cell) == "table" then
                    guarded("list badge position", function() EqListBadge.moveToTop(cell) end)
                    if name == "RLMenuBuyFrame" then
                        guarded("buy card talent", function() EqListBadge.buyCard(self, list, section, index, cell) end)
                    end
                end
                return result
            end
        end
    end

    local ai = EqRLRM.get("RLMenuAIFrame")
    if ai ~= nil and type(ai.populateCellForItemInSection) == "function" then
        local populate = ai.populateCellForItemInSection
        ai.populateCellForItemInSection = function(self, list, section, index, cell, ...)
            local result = populate(self, list, section, index, cell, ...)
            if type(cell) == "table" then
                guarded("AI card talent", function() EqListBadge.aiCard(self, list, section, index, cell) end)
            end
            return result
        end
    end
end

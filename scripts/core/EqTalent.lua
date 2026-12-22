--[[
    EqTalent.lua
    A horse's talent in one word, for the list cards (James, 2026-12-23): its potential, not
    its current skill, judged as the dealer prices it, on the event type it suits best
    (EqDealer.talentScore). While the potential is still the dealer's estimate (EqHorseRecord
    advertised and not yet revealed) the word gets a "?", so the list doesn't give the real
    value away.
]]

EqTalent = {}

-- Lowest talent score for each word, from the top. A plain horse is Capable at the median,
-- a Thoroughbred Gifted, a warmblood Exceptional; Generational is the top few percent of the
-- best breeds.
EqTalent.BANDS = {
    { from = 89, key = "eq_talent_generational" },
    { from = 84, key = "eq_talent_exceptional" },
    { from = 79, key = "eq_talent_gifted" },
    { from = 74, key = "eq_talent_capable" },
    { from = 68, key = "eq_talent_ordinary" },
    { from = -math.huge, key = "eq_talent_limited" },
}


--- @param score number from EqDealer.talentScore
--- @return string key the word's l10n key
--- @return number band 1 (Generational) .. 6 (Limited)
function EqTalent.keyFor(score)
    for i, band in ipairs(EqTalent.BANDS) do
        if score >= band.from then return band.key, i end
    end
    return EqTalent.BANDS[#EqTalent.BANDS].key, #EqTalent.BANDS
end


--- @param record table EqHorseRecord
--- @return string key
--- @return boolean estimated true while the potential is still the dealer's estimate
--- @return number band
function EqTalent.of(record)
    local estimated = record.advertised ~= nil and not record.revealed
    local key, band = EqTalent.keyFor(EqDealer.talentScore(record:getDealerCeilings()))
    return key, estimated, band
end


--- @param record table EqHorseRecord
--- @return string text such as "Talent: Gifted" or "Talent: Gifted?"
function EqTalent.text(record)
    local key, estimated = EqTalent.of(record)
    local word = g_i18n:getText(key) .. (estimated and "?" or "")
    return string.format(g_i18n:getText("eq_ui_talent"), word)
end

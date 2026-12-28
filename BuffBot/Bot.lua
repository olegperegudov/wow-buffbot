-- BuffBot/Bot.lua — the one button. Reads what is on the player, asks Logic for the next missing
-- buff of the active preset and casts it on click. Stays on screen whenever something is missing,
-- even when the DeckTweaks screen-clear key (R4) hides the minimap: a hidden reminder is a missed buff.
local ADDON, NS = ...
local Logic, T, S = NS.Logic, NS.T, NS.S

local MAINHAND = 16
local PROFESSIONS = #T.g -- the last default group name; the others keep their index in saved presets

-- Class buffs offered in the editor pool, each with all its ranks; rank 1 comes first and is the key
-- the editor stores. A buff counts as known when any rank is learned: rank 1 alone is not, once a
-- higher rank replaced it (0.1.2: Devotion and Retribution showed grey, the button skipped them).
-- The button casts by name, which the game resolves to the highest learned rank.
-- Ranks: auras from EnhanceQoL stanceTracking, Might/Wisdom/Kings from EnhanceQoL ForeverBuffs_Camelot,
-- chains checked against WhatsTraining Classes/Camelot/Paladin.lua; Light and Sanctuary from its TBC file.
local FAMILIES = {
    PALADIN = {
        { 7294, 10298, 10299, 10300, 10301 },               -- Retribution Aura
        { 465, 10290, 643, 10291, 1032, 10292, 10293 },     -- Devotion Aura
        { 19746 },                                          -- Concentration Aura
        { 20218 },                                          -- Sanctity Aura
        { 19876, 19895, 19896 },                            -- Shadow Resistance Aura
        { 19888, 19897, 19898 },                            -- Frost Resistance Aura
        { 19891, 19899, 19900 },                            -- Fire Resistance Aura
        { 19740, 19834, 19835, 19836, 19837, 19838, 25291 }, -- Blessing of Might
        { 19742, 19850, 19852, 19853, 19854, 25290 },       -- Blessing of Wisdom
        { 20217 },                                          -- Blessing of Kings
        { 1038 },                                           -- Blessing of Salvation
        { 19977, 19978, 19979 },                            -- Blessing of Light
        { 20911, 20912, 20913, 20914 },                     -- Blessing of Sanctuary
        { 25780 },                                          -- Righteous Fury
    },
    -- 24.11.2026, player report: a warrior had no Battle Shout in the list. Ranks: EnhanceQoL SpellRankData_Camelot.lua.
    WARRIOR = {
        { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },   -- Battle Shout
    },
    -- 27.11.2026, player report: a mage had no class spells in the list at all. Every class: the self and party buffs of
    -- EnhanceQoL ClassBuffReminder_Camelot.lua (classicBuffs, PROVIDER_BY_CLASS), split into one spell per row;
    -- rank chains checked against WhatsTraining Classes/Camelot/*.lua (requiredIds). Rank 1 not in a trainer list
    -- (Frost Armor, Demon Skin) is known from the start; Brilliance, Prayers, Gift and Hawk 7 come from books.
    -- Left out: wards, Mana Shield and Ice Barrier (short, in combat), Shaman weapon imbues (weapon enchants, not auras).
    MAGE = {
        { 1459, 1460, 1461, 10156, 10157 },                 -- Arcane Intellect
        { 23028 },                                          -- Arcane Brilliance
        { 168, 7300, 7301 },                                -- Frost Armor
        { 7302, 7320, 10219, 10220 },                       -- Ice Armor
        { 6117, 22782, 22783 },                             -- Mage Armor
        { 604, 8450, 8451, 10173, 10174 },                  -- Dampen Magic
        { 1008, 8455, 10169, 10170 },                       -- Amplify Magic
    },
    PRIEST = {
        { 1243, 1244, 1245, 2791, 10937, 10938 },           -- Power Word: Fortitude
        { 21562, 21564 },                                   -- Prayer of Fortitude
        { 14752, 14818, 14819, 27841 },                     -- Divine Spirit
        { 27681 },                                          -- Prayer of Spirit
        { 976, 10957, 10958 },                              -- Shadow Protection
        { 27683 },                                          -- Prayer of Shadow Protection
        { 588, 7128, 602, 1006, 10951, 10952 },             -- Inner Fire
    },
    DRUID = {
        { 1126, 5232, 6756, 5234, 8907, 9884, 9885 },       -- Mark of the Wild
        { 21849, 21850 },                                   -- Gift of the Wild
        { 467, 782, 1075, 8914, 9756, 9910 },               -- Thorns
    },
    WARLOCK = {
        { 687, 696 },                                       -- Demon Skin
        { 706, 1086, 11733, 11734, 11735 },                 -- Demon Armor
    },
    SHAMAN = {
        { 324, 325, 905, 945, 8134, 10431, 10432 },         -- Lightning Shield
    },
    HUNTER = { -- Forever has its own ranks of Aspect of the Beast and a rank 1 of Trueshot Aura (WhatsTraining)
        { 13165, 14318, 14319, 14320, 14321, 14322, 25296 }, -- Aspect of the Hawk
        { 13163 },                                          -- Aspect of the Monkey
        { 5118 },                                           -- Aspect of the Cheetah
        { 13159 },                                          -- Aspect of the Pack
        { 20043, 20190 },                                   -- Aspect of the Wild
        { 13161, 1299445, 1299446, 1299447 },               -- Aspect of the Beast
        { 1299348, 19506, 20905, 20906 },                   -- Trueshot Aura
    },
}
-- Gathering tracking from professions, offered to any class but only once learned (no profession,
-- no icon). It is minimap tracking, not an aura, so it reads as active from C_Minimap tracking info.
-- Only one runs at a time: put both in one row and the row is done with either. Donor: EnhanceQoL
-- ClassBuffReminder_Camelot.lua gatheringTracking / GetGatheringTrackingState.
local TRACKING = {
    { 2580, 8388 }, -- Find Minerals (Mining)
    { 2383, 8387 }, -- Find Herbs (Herbalism)
}
local RANKS, IS_TRACKING = {}, {} -- rank-1 id -> every rank; rank-1 ids of TRACKING
for _, ranks in ipairs(TRACKING) do RANKS[ranks[1]], IS_TRACKING[ranks[1]] = ranks, true end
NS.CLASS_BUFFS = {}
for class, families in pairs(FAMILIES) do
    NS.CLASS_BUFFS[class] = {}
    for i, ranks in ipairs(families) do
        NS.CLASS_BUFFS[class][i] = ranks[1]
        RANKS[ranks[1]] = ranks
    end
end
-- Era item data carries no consumable subtype, so weapon stones and oils cannot be told apart from
-- elixirs by item class. Donor: EnhanceQoL ForeverBuffs_Camelot.lua F.weaponItems (Forever 1.60.1).
local WEAPON_ITEMS = {}
for _, id in ipairs({ 12404, 7964, 2871, 2863, 2862, 12643, 7965, 3241, 3240, 3239, 18262,
    20749, 20750, 20746, 20744, 20748, 20747, 20745, 3824, 3829 }) do WEAPON_ITEMS[id] = true end
-- Rogue poisons (27.11.2026, player report: "a rogue has knives with poison"): temporary weapon enchants like oils, put on a
-- weapon of the hand its row names. Ids checked on wowhead.com/classic item pages (none of the addons at hand
-- lists them). Highest rank first in each row, so the best one in the bags goes on.
local POISON = {
    instant = { 8928, 8927, 8926, 6950, 6949, 6947 },
    deadly = { 20844, 8985, 8984, 2893, 2892 },
    crippling = { 3776, 3775 },
    mindNumbing = { 9186, 6951, 5237 },
    wound = { 10922, 10921, 10920, 10918 },
}
for _, ids in pairs(POISON) do
    for _, id in ipairs(ids) do WEAPON_ITEMS[id] = true end
end
local OFFHAND = 17
local function Keys(...)
    local out = {}
    for _, ids in ipairs({ ... }) do for _, id in ipairs(ids) do out[#out + 1] = "i" .. id end end
    return out
end

-- First-run content of the default groups (index into T.g), so a new character starts with a working preset.
local FIRST_RUN = {
    PALADIN = { [1] = { "s7294", "s465" }, [2] = { "s19740", "s20217" } },
}
-- 27.11.2026 player report: "default groups for every class, like the paladin's". The paladin keeps Auras and Blessings
-- (index groups above); every other class gets its own named rows in their place, then the same item rows.
-- A row is done when any of its buffs is on, the first castable one left to right is offered (Logic.Pick), so a
-- row holds buffs that replace each other: one armor, one aspect, the single or the group version of a buff.
local CLASS_GROUPS = {
    MAGE = {
        { name = "Intellect", ids = { "s1459", "s23028" } },        -- Arcane Intellect, Arcane Brilliance
        { name = "Armor", ids = { "s7302", "s168", "s6117" } },     -- Ice Armor, Frost Armor, Mage Armor
        { name = "Magic", ids = {} },                               -- Dampen / Amplify Magic: per fight, by hand
    },
    PRIEST = {
        { name = "Fortitude", ids = { "s1243", "s21562" } },        -- Power Word / Prayer of Fortitude
        { name = "Spirit", ids = { "s14752", "s27681" } },          -- Divine Spirit / Prayer of Spirit (talent)
        { name = "Inner Fire", ids = { "s588" } },
        { name = "Shadow Protection", ids = {} },                   -- by hand, for shadow fights
    },
    DRUID = {
        { name = "Mark of the Wild", ids = { "s1126", "s21849" } }, -- Mark / Gift of the Wild
        { name = "Thorns", ids = { "s467" } },
    },
    WARLOCK = {
        { name = "Armor", ids = { "s706", "s687" } },               -- Demon Armor, Demon Skin before it
    },
    SHAMAN = {
        { name = "Shield", ids = { "s324" } },                      -- Lightning Shield
    },
    HUNTER = {
        { name = "Aspect", ids = { "s13165", "s13163" } },          -- Hawk, Monkey before Hawk is learned
        { name = "Trueshot Aura", ids = { "s1299348" } },
    },
    WARRIOR = {
        { name = "Shout", ids = { "s6673" } },                      -- Battle Shout
    },
    -- a row with `hand` puts its weapon item on that hand and is done while that weapon has an enchant
    ROGUE = {
        { name = "Main hand", hand = MAINHAND, ids = Keys(POISON.instant, POISON.deadly) },
        { name = "Off hand", hand = OFFHAND, ids = Keys(POISON.deadly, POISON.instant) },
    },
}


-- Sharpening stones fit sharp weapons, weightstones blunt ones (19.11.2026, player report: both in the Weapon row, a mace in
-- hand, and the button offered the sharpening stone). Weapon subclasses (Enum.ItemWeaponSubclass): sharp = axes,
-- polearms, swords, daggers; blunt = maces, staves. Fist weapons and the rest are left unfiltered: not checked which
-- stone the game takes on them. Oils fit any weapon.
local SHARPENING = { [12404] = true, [7964] = true, [2871] = true, [2863] = true, [2862] = true, [18262] = true }
local WEIGHTSTONE = { [12643] = true, [7965] = true, [3241] = true, [3240] = true, [3239] = true }
local SHARP = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [15] = true }
local BLUNT = { [4] = true, [5] = true, [10] = true }

local function FitsWeapon(id, weapon)
    local class, sub = select(6, C_Item.GetItemInfoInstant(weapon))
    if class ~= Enum.ItemClass.Weapon then return false end -- an off-hand shield or held item takes nothing
    if SHARPENING[id] then return not BLUNT[sub] end
    if WEIGHTSTONE[id] then return not SHARP[sub] end
    return true
end

local FOOD = C_Spell.GetSpellName(433) -- the eating aura: while it is on, the food is being eaten
-- Well Fed comes in many spells with their own names on Forever (0.1.6 matched the name of 19705
-- only and missed Longjaw Mud Snapper), so it is read by id. Donor: EnhanceQoL
-- Modules/Aura/WellFed_Camelot.lua ForeverWellFedSpellIDs.
local WELL_FED_IDS = {}
for _, id in ipairs({ 19705, 19706, 19708, 19709, 19710, 19711, 24799, 24870, 25661, 25694, 25941,
    470361, 470367, 1225778, 1225779, 1225780, 1225782, 1248406, 1248420, 1248421,
    1248422, 1248688, 1249519, 1249520, 1249521, 1249523, 1249907, 1249926, 1249927,
    1294007, 1302064, 1319310 }) do WELL_FED_IDS[id] = true end
local WELL_FED = {} -- key of the Well Fed entry in ScanAuras, whatever its name

local db, profile -- BuffBotDB (account) and BuffBotDB.classes[<class>]

local function Parse(key)
    return key:sub(1, 1), tonumber(key:sub(2))
end

function NS.Name(key)
    local kind, id = Parse(key)
    if kind == "s" then return C_Spell.GetSpellName(id) end
    return C_Item.GetItemInfo(id) or ("item:" .. id)
end

function NS.Icon(key)
    local kind, id = Parse(key)
    if kind == "s" then return C_Spell.GetSpellTexture(id) end
    return select(5, C_Item.GetItemInfoInstant(id))
end

function NS.Known(key)
    local kind, id = Parse(key)
    if kind ~= "s" then return C_Item.GetItemCount(id) > 0 end
    for _, rank in ipairs(RANKS[id] or { id }) do
        if IsPlayerSpell(rank) then return true end
    end
    return false
end

-- Profession tracking this character has learned, by rank-1 id.
function NS.ProfessionBuffs()
    local out = {}
    for _, ranks in ipairs(TRACKING) do
        if NS.Known("s" .. ranks[1]) then out[#out + 1] = ranks[1] end
    end
    return out
end

local function TrackingActive(ranks)
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local info = C_Minimap.GetTrackingInfo(i)
        if info and info.active and tContains(ranks, info.spellID) then return true end
    end
    return false
end

-- No API gives a buff's length, the spell description does ("... for 30 sec."). Read in the English
-- client only; elsewhere short potions still come in and leave with a right click in My items.
local function ShortBuff(spellID)
    if GetLocale():sub(1, 2) ~= "en" or not spellID then return false end
    local desc = C_Spell.GetSpellDescription(spellID)
    return desc ~= nil and desc:find("for %d+ sec") ~= nil
end

-- Scans before 0.1.7 took plain food, drinks, restoring and short potions too: drop them from My items.
function NS.PruneItems()
    for i = #db.items, 1, -1 do
        local id = tonumber(db.items[i]:sub(2))
        if NS.NOT_A_BUFF[id] or ShortBuff(select(2, C_Item.GetItemSpell(id))) then table.remove(db.items, i) end
    end
end

-- Worth a place in My items: a weapon stone / oil, buff food, or a consumable that casts something
-- on use and leaves a buff of a minute or more (no potion that only restores, no plain food).
function NS.IsBuffItem(id)
    if WEAPON_ITEMS[id] or NS.BUFF_FOOD[id] then return true end
    if NS.NOT_A_BUFF[id] or select(6, C_Item.GetItemInfoInstant(id)) ~= Enum.ItemClass.Consumable then return false end
    local name, spellID = C_Item.GetItemSpell(id)
    return name ~= nil and not ShortBuff(spellID)
end

function NS.Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = NS.Copy(v) end
    return out
end

-- Remove and Professions open the list (player report 0.5.0: Find Minerals sat in a row with Righteous Fury and,
-- one per row, was never offered); presets saved before 0.5.0 get both on top once, at login.
local function AddTopRows(preset)
    table.insert(preset.groups, 1, { g = PROFESSIONS, ids = {} })
    table.insert(preset.groups, 1, { remove = true, ids = {} })
end

function NS.NewPreset(name, ids, class)
    local preset = { name = name, groups = {} }
    local own = CLASS_GROUPS[class]
    for i = own and 3 or 1, PROFESSIONS - 1 do preset.groups[#preset.groups + 1] = { g = i, ids = ids and ids[i] or {} } end
    for i = #(own or {}), 1, -1 do table.insert(preset.groups, 1, NS.Copy(own[i])) end
    AddTopRows(preset)
    return preset
end

-- Presets made before 0.10.0 gave every class the paladin's Auras and Blessings rows (empty for most): they turn
-- into the class rows once, at login. Spells the player had put in them stay, in the class row that holds them or,
-- if none does, in a row "other".
local function ClassRows(class, preset)
    local own = CLASS_GROUPS[class]
    if not own then return end
    local at, kept = nil, {}
    for i = #preset.groups, 1, -1 do
        local g = preset.groups[i]
        if not g.name and not g.remove and (g.g == 1 or g.g == 2) then
            for _, k in ipairs(g.ids) do table.insert(kept, 1, k) end
            table.remove(preset.groups, i)
            at = i
        end
    end
    if not at then return end
    local rows, placed = NS.Copy(own), {}
    for _, row in ipairs(rows) do for _, k in ipairs(row.ids) do placed[k] = true end end
    local other = {}
    for _, k in ipairs(kept) do if not placed[k] then other[#other + 1] = k end end
    if #other > 0 then rows[#rows + 1] = { name = "other", ids = other } end
    for i = #rows, 1, -1 do table.insert(preset.groups, at, rows[i]) end
end

function NS.GroupName(group)
    return group.name or (group.remove and T.removeGroup) or T.g[group.g]
end

function NS.DB() return db end
function NS.Profile() return profile end

-- ── reading the player ──────────────────────────────────────────────

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

-- name -> { mine = bool, left = seconds or nil }. Auras turn secret in combat on Forever; the
-- button is frozen in combat anyway, so unreadable entries are simply skipped.
-- Since Forever 1.60.1 (09.12.2026) the list itself throws on a secret aura, out of combat too ("Auras cannot be
-- accessed when secret", x2259 a session): what read before it stays, and out[UNREAD] sends Status to ask by spell id.
local UNREAD = {}
local function ScanAuras()
    local out, now = {}, GetTime()
    for i = 1, 255 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then out[UNREAD] = true break end
        if not aura then break end
        local name, source, expires = Plain(aura.name), Plain(aura.sourceUnit), Plain(aura.expirationTime)
        if WELL_FED_IDS[Plain(aura.spellId)] then name = WELL_FED end
        -- 15.12.2026: around a fight the list reads but an entry comes back secret. Skipped, it made Concentration
        -- look missing and the button asked for Devotion; now it cuts the list short like the error above.
        if not name then out[UNREAD] = true end
        if name then
            local mine = source ~= nil and UnitIsUnit(source, "player")
            if mine or not out[name] then
                out[name] = { mine = mine, left = (expires and expires > 0) and expires - now or nil }
            end
        end
    end
    return out
end

-- The aura a Remove entry drops, by the name /cancelaura takes. Tracking and weapon coatings are no
-- auras, and Well Fed carries many names: those three cannot be removed and are left alone.
local function AuraName(key)
    local kind, id = Parse(key)
    if kind == "s" then return not IS_TRACKING[id] and C_Spell.GetSpellName(id) or nil end
    if WEAPON_ITEMS[id] or NS.BUFF_FOOD[id] then return nil end
    return (C_Item.GetItemSpell(id))
end

-- The list unread: one spell asked by its id over every rank, as EnhanceQoL's buff reminder asks. An aura entry as
-- ScanAuras makes it, false when the game says none, nil when it will not say.
-- 18.12.2026 player report: "Greater Blessing of Kings on me, the bot offers Kings". The Greater blessings have ids of their
-- own, asked after the single one's ranks (EnhanceQoLClassBuffReminder ForeverBuffs_Camelot.lua).
local GREATER = { [19740] = { 25782, 25916 }, [19742] = { 25894, 25918 }, [20217] = { 25898 } }

local function AuraById(id)
    local ask = C_UnitAuras.GetPlayerAuraBySpellID
    if not ask or not id then return nil end
    local ids = {}
    for _, list in ipairs({ RANKS[id] or { id }, GREATER[id] or {} }) do
        for _, rank in ipairs(list) do ids[#ids + 1] = rank end
    end
    -- 15.12.2026, Arathi Basin: with auras secret (battlegrounds, out of combat too) the game answers "none" for an
    -- aura that is on; the bot asked for Devotion with Devotion up. While secret, "none" stays unknown.
    local secret = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() == true
    for _, rank in ipairs(ids) do
        local ok, a = pcall(ask, rank)
        if not ok or (a ~= nil and Plain(a) == nil) then return nil end
        if a then
            local source, expires = Plain(a.sourceUnit), Plain(a.expirationTime)
            return { mine = source ~= nil and UnitIsUnit(source, "player"),
                left = (expires and expires > 0) and expires - GetTime() or nil }
        end
    end
    if secret then return nil end
    return false
end

-- A Greater blessing counts as its single one (15.12.2026 player report: Greater Blessing of Kings on, Kings offered);
-- ours wins over another paladin's.
local function Listed(auras, name)
    if not name then return nil end
    local single = auras[name]
    if type(name) ~= "string" then return single end -- WELL_FED is a table key
    local greater = auras["Greater " .. name]
    if not single or (greater and greater.mine and not single.mine) then return greater end
    return single
end

-- an aura by name from the list, else by id when the list was cut short; "unknown" when neither answers
local function Find(auras, name, id)
    local aura = Listed(auras, name)
    if aura or not auras[UNREAD] then return aura end
    local byId = AuraById(id)
    if byId == nil then return "unknown" end
    return byId or nil
end

-- The single and the group version of one buff, both ways (23.12.2026: another mage's Arcane Brilliance on you, and the
-- button offered your own Arcane Intellect). Either on, from anyone, is the buff itself: nothing to add to it.
local TWIN = {}
for single, whole in pairs({ [1459] = 23028, [1243] = 21562, [14752] = 27681, [976] = 27683, [1126] = 21849 }) do
    TWIN[single], TWIN[whole] = whole, single
end

local function Status(key, auras, group)
    local kind, id = Parse(key)
    -- a Remove entry only asks whether the aura is on, from anyone: the spell need not be known
    if group and group.remove then
        local name = AuraName(key)
        return name and auras[name] and "active" or "unusable"
    end
    if not NS.Known(key) then return "unusable" end
    if kind == "s" and IS_TRACKING[id] then return TrackingActive(RANKS[id]) and "active" or "ready" end
    if kind == "s" then
        local aura = Find(auras, C_Spell.GetSpellName(id), id)
        local twin = TWIN[id]
        if twin and type(aura) ~= "table" then
            aura = Find(auras, C_Spell.GetSpellName(twin), twin) or aura
        end
        if aura == "unknown" then return "unusable" end -- cannot tell: better quiet than nagging for a buff that is on
        if not aura then return "ready" end
        if twin then return "active", aura.left end
        return aura.mine and "active" or "covered", aura.left
    end
    if WEAPON_ITEMS[id] then
        local hand = group and group.hand or MAINHAND
        local weapon = GetInventoryItemID("player", hand)
        if not weapon or not FitsWeapon(id, weapon) then return "unusable" end
        local hasMain, msMain, _, _, hasOff, msOff = GetWeaponEnchantInfo()
        local has, ms = hasMain, msMain
        if hand == OFFHAND then has, ms = hasOff, msOff end
        if not has then return "ready" end
        return "active", ms / 1000
    end
    local spell, spellId = C_Item.GetItemSpell(id)
    if NS.BUFF_FOOD[id] then
        if auras[FOOD] then return "active" end -- eating now: Well Fed is on its way
        spell, spellId = WELL_FED, nil -- Well Fed has many ids: unread, it stays unknown
    end
    local aura = spell and Find(auras, spell, spellId)
    if aura == "unknown" then return "unusable" end
    if not aura then return "ready" end
    return "active", aura.left
end

-- Spec group reading copied from ForeverFishing Systems.lua (ReadSpecGroup): the first API that answers.
local function ReadSpecGroup(getter)
    if type(getter) == "function" then
        local ok, group = pcall(getter)
        if ok and type(group) == "number" and group > 0 then return group end
    end
end

local function SpecKey()
    local group = ReadSpecGroup(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup)
        or ReadSpecGroup(GetActiveSpecGroup) or ReadSpecGroup(GetActiveTalentGroup) or 1
    return group == 2 and "spec2" or "spec1"
end

-- This character's last pick per spec, by preset name, kept in BuffBotDB so a /reload or a restart keeps it
-- (player report 18.12.2026: hybrid spec 1 is prot one day and holy the next; the pick stays until he picks again).
local function Picks()
    db.picked = db.picked or {}
    local key = UnitGUID("player") or "?"
    db.picked[key] = db.picked[key] or {}
    return db.picked[key]
end

-- ── popup list (preset pickers here and in the editor) ──────────────

-- The game's own dropdown menu (MenuUtil, as Panorama's minimap menu), next to the button that opened it.
function NS.Popup(anchor, labels, onPick)
    MenuUtil.CreateContextMenu(anchor, function(_, root)
        for i, label in ipairs(labels) do root:CreateButton(label, function() onPick(i) end) end
    end)
end

-- ── the button ──────────────────────────────────────────────────────

-- Off the screen in combat (player report 22.12.2026: "take it off in combat, it shows wrong anyway"): nothing is readable there.
-- The game hides this parent itself. The alpha of 0.13.0 lost to addons that fade the bars (DeckTweaks raised it back
-- at the pull), and the group sign stayed up with its old answer.
local gate = CreateFrame("Frame", "BuffBotGate", UIParent, "SecureFrameTemplate")
gate:SetAllPoints(UIParent)
RegisterStateDriver(gate, "visibility", "[combat] hide; show")

local holder = CreateFrame("Frame", "BuffBotFrame", gate)
holder:SetSize(64, 74)
holder:SetMovable(true)
holder:SetClampedToScreen(true)
holder:Hide()

-- Faded out by another addon (DeckTweaks: with the bars, and on a cleared screen), the button and the group sign are
-- hidden for real: an unseen button still caught clicks and showed tooltips (player report 29.12.2026).
-- "wanted" is our own wish; what is on screen also needs an alpha. The watch stops with the gate in combat.
local function Place(frame)
    local show = frame.wanted == true and frame:GetAlpha() > 0
    if show ~= frame:IsShown() then frame:SetShown(show) end
end
local watch = CreateFrame("Frame", "BuffBotWatch", gate)

-- dark pill with a gold ring and gold text (ConsolePort look, Style.lua); its width is set in Refresh
local picker = S.Pill(holder, " ", "plate", 46, 18, 11, "BuffBotPicker")
picker:SetPoint("TOP")
picker:RegisterForDrag("LeftButton")
picker:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local button = CreateFrame("Button", "BuffBotButton", holder, "SecureActionButtonTemplate")
button:SetSize(46, 46)
button:SetPoint("TOP", picker, "BOTTOM", 0, -6)
button:RegisterForClicks("LeftButtonUp")
button:SetAttribute("useOnKeyDown", false)
-- the key in Bindings.xml (player report 23.12.2026): the game clicks the button for it, hidden or not
_G["BINDING_NAME_CLICK BuffBotButton:LeftButton"] = "Cast next buff"
button.icon = button:CreateTexture(nil, "ARTWORK")
button.icon:SetAllPoints()
-- a buff to remove: red frame around the icon and a red stroke across it (mock buff-bot-remove.html)
button.ring = button:CreateTexture(nil, "BACKGROUND")
button.ring:SetColorTexture(unpack(S.C.bad))
button.ring:SetPoint("TOPLEFT", -3, 3)
button.ring:SetPoint("BOTTOMRIGHT", 3, -3)
button.strike = button:CreateTexture(nil, "OVERLAY")
button.strike:SetColorTexture(unpack(S.C.bad))
button.strike:SetSize(58, 3)
button.strike:SetPoint("CENTER")
button.strike:SetRotation(-math.pi / 4)
local function RemoveLook(on)
    button.ring:SetShown(on)
    button.strike:SetShown(on)
end
RemoveLook(false)
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
-- the action bar's slot round the icon, so it reads as one of the game's buttons (mock buff-bot-game-style.html)
button.slot = button:CreateTexture(nil, "BACKGROUND", nil, -1)
button.slot:SetTexture("Interface\\Buttons\\UI-Quickslot2")
button.slot:SetPoint("CENTER")
button.slot:SetSize(46 * 64 / 36, 46 * 64 / 36)
-- bare icon: the gold ring and glow of 0.3.0 went in 0.3.3 (player report: no yellow frame around the button)

local currentRemove -- the button drops this buff instead of casting it
local current, held, pending, queued -- what the button casts; spec a preset was picked in this session

-- Partly used oil first (player report 25.11.2026): /use item:<id> takes the first stack the game meets, so a half-spent
-- bottle stayed in the bag. Charges come off the bag tooltip (donors: Baganator GetChargesLine for the pattern,
-- Syndicator DumpClassicTooltip for the scan, as Forever has no C_TooltipInfo for bags).
local CHARGES = "^" .. ITEM_SPELL_CHARGES:gsub("|4[^;]*;", ".+"):gsub("%%d", "(%%d+)") .. "$"
local scan
local function Charges(bag, slot)
    scan = scan or CreateFrame("GameTooltip", "BuffBotScan", nil, "GameTooltipTemplate")
    scan:SetOwner(WorldFrame, "ANCHOR_NONE")
    scan:SetBagItem(bag, slot)
    for i = 1, scan:NumLines() do
        local n = (_G["BuffBotScanTextLeft" .. i]:GetText() or ""):match(CHARGES)
        if n then return tonumber(n) end
    end
    return math.huge -- no charges line: a stone, any stack will do
end

-- "bag slot" of the stack with the fewest charges left, for /use
local function LeastCharged(id)
    local fewest, where = math.huge, "item:" .. id
    for bag = 0, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            if C_Container.GetContainerItemID(bag, slot) == id then
                local n = Charges(bag, slot)
                if n < fewest then fewest, where = n, bag .. " " .. slot end
            end
        end
    end
    return where
end

local function Token(key)
    local kind, id = Parse(key)
    if kind == "s" then return C_Spell.GetSpellName(id) end
    return "item:" .. id
end

-- Out of combat only (player report 13.12.2026: "remove the hints in combat"). Auras are unreadable there, so the combat
-- queue of 0.3.1-0.12.6 was frozen at the pull and kept asking for Devotion Aura that was already on.
-- Nothing missing (first = nil): no action at all, as the key clicks a hidden button too.
local function SetAction(first)
    for _, attr in ipairs({ "type", "spell", "item", "macrotext", "unit" }) do button:SetAttribute(attr, nil) end
    if not first then return end
    local key = first.key
    local kind, id = Parse(key)
    local text
    if first.remove then
        text = "/cancelaura [nocombat] " .. AuraName(key) -- dropping a buff is only offered out of combat
    elseif kind == "s" then
        text = "/cast [nocombat,@player] " .. Token(key)
    elseif WEAPON_ITEMS[id] then
        -- donor: EnhanceQoL ConfigureInteractionButton — use the item, then the weapon slot it targets
        text = "/use [nocombat] " .. LeastCharged(id) .. "\n/use [nocombat] " .. (first.group.hand or MAINHAND)
    else
        text = "/use [nocombat,@player] item:" .. id -- a scroll with someone targeted went to them (0.2.0)
    end
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", text)
end

-- Secure frames cannot be shown, hidden or re-pointed in combat: there the gate hides them all; the real state
-- lands on PLAYER_REGEN_ENABLED.
function NS.Refresh()
    queued = false
    if not profile then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    local spec = SpecKey()
    local preset = Logic.Chosen(profile.presets, Picks()[spec])
    local picked = held == spec -- a pick of this session keeps the name up; a saved one alone does not
    local auras = ScanAuras()
    local todo = preset and Logic.Pick(preset.groups, function(key, group) return Status(key, auras, group) end) or {}
    current = todo[1] and todo[1].key
    if current then held = nil end -- the pick showed itself with a buff to cast: back to hiding when all is up
    currentRemove = todo[1] and todo[1].remove
    -- nothing to cast: nothing on screen, the picker included. A preset picked by hand keeps its name up even when
    -- it lacks nothing (player report 08.12.2026: "profiles do not change on screen": the pick hid everything, the list too,
    -- so the switch looked lost and there was no way back); only the cast button goes.
    if db then local okR, lines = pcall(NS.Report) db.why = okR and lines or { tostring(lines) } end
    holder.wanted = current ~= nil or picked
    Place(holder)
    button:SetShown(current ~= nil)
    if current or picked then
        -- as wide as the longest preset name, never narrower than the button; the list matches it
        local width = button:GetWidth()
        for _, p in ipairs(profile.presets) do
            picker:SetText(p.name)
            width = math.max(width, picker:GetFontString():GetStringWidth() + 24) -- room for the pill ends
        end
        picker:SetWidth(width)
        -- a buff to remove: the pill says so in red instead of the preset name
        picker:SetText(currentRemove and T.removeGroup or preset.name)
        S.SetKind(picker, currentRemove and "bad" or "plate")
    end
    SetAction(todo[1])
    if current then
        button.icon:SetTexture(NS.Icon(current))
        RemoveLook(currentRemove == true)
    end
end

-- UNIT_AURA arrives in bursts; one refresh per burst is enough.
local function Queue()
    if not queued then
        queued = true
        C_Timer.After(0.2, NS.Refresh)
    end
end

button:SetScript("OnEnter", function(self)
    if not current then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(NS.Name(current))
    if currentRemove then GameTooltip:AddLine(T.removeGroup, unpack(S.C.bad)) end
    GameTooltip:Show()
end)
button:SetScript("OnLeave", GameTooltip_Hide)

picker:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then return NS.ToggleEditor() end
    local labels = {}
    for i, p in ipairs(profile.presets) do labels[i] = p.name end
    NS.Popup(self, labels, function(i) held = SpecKey() Picks()[held] = profile.presets[i].name Queue() end)
end)
picker:SetScript("OnDragStart", function() if not InCombatLockdown() then holder:StartMoving() end end)
picker:SetScript("OnDragStop", function()
    holder:StopMovingOrSizing()
    local point, _, relPoint, x, y = holder:GetPoint()
    db.pos = { point, relPoint, x, y }
end)
picker:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(T.dragHint)
    GameTooltip:Show()
end)
picker:SetScript("OnLeave", GameTooltip_Hide)

-- The button's size, set from the editor slider. The holder carries the secure button, so it cannot
-- be rescaled in combat; the editor is not used there anyway.
-- Offsets are in the frame's own scale, so the centre is re-pinned to keep the button in place.
function NS.SetScale(scale)
    db.scale = scale
    if InCombatLockdown() then return end
    local old, x, y = holder:GetScale(), holder:GetCenter()
    holder:SetScale(scale)
    if type(x) ~= "number" then return end -- not laid out yet (login): the saved point is enough
    x, y = x * old / scale, y * old / scale
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    db.pos = { "CENTER", "BOTTOMLEFT", x, y }
end

-- ── minimap button and slash command open the editor ────────────────

local mini = CreateFrame("Button", "BuffBotMinimapButton", Minimap)
mini:SetSize(31, 31)
mini:SetFrameStrata("MEDIUM")
mini:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -4, 4)
mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local miniIcon = mini:CreateTexture(nil, "BACKGROUND")
miniIcon:SetTexture("Interface\\Icons\\Spell_Holy_GreaterBlessingofKings")
miniIcon:SetSize(20, 20)
miniIcon:SetPoint("CENTER")
local miniBorder = mini:CreateTexture(nil, "OVERLAY")
miniBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
miniBorder:SetSize(53, 53)
miniBorder:SetPoint("TOPLEFT")
mini:SetScript("OnClick", function() NS.ToggleEditor() end)
mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Buff Bot")
    GameTooltip:Show()
end)
mini:SetScript("OnLeave", GameTooltip_Hide)

SLASH_BUFFBOT1 = "/buffbot"
-- "/buffbot why": what the bot reads, per buff of the preset now in force, into the chat. player report 10.12.2026 after
-- Forever 1.60.1: the button and its list vanished while the "!" kept working, and the game alone knows why.
-- Also kept in BuffBotDB.why on every refresh out of combat, so a /reload hands it over without a screenshot.
function NS.Report()
    local lines = {}
    local function add(m) lines[#lines + 1] = m end
    local secret = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
    local ok, err = pcall(C_UnitAuras.GetAuraDataByIndex, "player", 1, "HELPFUL")
    add(("BuffBot why: secret=%s list=%s"):format(tostring(secret), ok and "ok" or tostring(err)))
    if not profile then add("BuffBot why: no profile") return lines end
    local spec = SpecKey()
    local preset = Logic.Chosen(profile.presets, Picks()[spec])
    add(("BuffBot why: %s, preset %s"):format(spec, preset and tostring(preset.name) or "none"))
    if not preset then return lines end
    local auras = ScanAuras()
    add("BuffBot why: aura list " .. (auras[UNREAD] and "cut short" or "read"))
    for _, group in ipairs(preset.groups) do
        for _, key in ipairs(group.ids) do
            local okS, status, left = pcall(Status, key, auras, group)
            add(("  %s %s %s"):format(key, okS and tostring(status) or ("error " .. tostring(status)), left and math.floor(left) or ""))
        end
    end
    if NS.GroupReport and NS.GroupReport() then add("BuffBot why: " .. NS.GroupReport()) end
    return lines
end

SlashCmdList.BUFFBOT = function(msg)
    if msg and msg:lower():match("^%s*why") then for _, m in ipairs(NS.Report()) do print(m) end else NS.ToggleEditor() end
end

-- ── group check: Oath of Light and blessings on the party (0.7.0; the Oath solo too since 0.12.1) ────
-- player report after a dungeon (23.11.2026): Oath of Light was on nobody, and someone had no blessing at all. Next to the
-- button: the Oath icon in a red frame when our Oath is on no one, a red "!" when a member has no blessing (hover:
-- who). Its own frame, not a child of the button: the button hides when the player lacks nothing and fades out of
-- combat (DeckTweaks), and a reminder for before the pull has to stay in sight. Read out of combat only: auras turn
-- secret in combat on Forever and a member would read as bare. Unreadable out of combat (battleground): no sign.
local OATH = 1328548 -- Forever's Oath of Light (EnhanceQoL UF_GroupFrames_HealerBuffs_Camelot)
-- What each class watches on the group: the single and the group version, and the classes with no use for it. Forever's
-- Might is melee attack power only. A paladin, shaman or druid may heal or fight, the addon cannot tell: nothing skipped.
local NO_MANA = { WARRIOR = true, ROGUE = true }
local TRACK = {
    PALADIN = {
        { id = 20217, whole = 25898, first = true },                                                     -- Kings
        { id = 19740, whole = 25916, skip = { MAGE = true, PRIEST = true, WARLOCK = true, HUNTER = true } }, -- Might
        { id = 19742, whole = 25918, skip = NO_MANA },                                                   -- Wisdom
    },
    MAGE = { { id = 1459, whole = 23028, skip = NO_MANA } },                                             -- Arcane Intellect
    PRIEST = { { id = 1243, whole = 21562 }, { id = 14752, whole = 27681, skip = NO_MANA } },            -- Fortitude, Spirit
    DRUID = { { id = 1126, whole = 21849 } },                                                            -- Mark of the Wild
}

local alert = CreateFrame("Frame", "BuffBotGroupAlert", gate)
alert:SetSize(30, 30)
alert:SetPoint("RIGHT", button, "LEFT", -6, 0)
alert:Hide()
alert.ring = alert:CreateTexture(nil, "BACKGROUND")
alert.ring:SetColorTexture(unpack(S.C.bad))
alert.ring:SetSize(30, 30)
alert.ring:SetPoint("LEFT")
alert.oath = alert:CreateTexture(nil, "ARTWORK")
alert.oath:SetSize(26, 26)
alert.oath:SetPoint("CENTER", alert.ring)
-- right of the button: "!", the first name in the class colour, the missing buffs under it (mock: buff-bot-two-paladins.html)
local need = CreateFrame("Frame", nil, alert)
alert.need = need
need:SetSize(110, 42)
need:SetPoint("LEFT", button, "RIGHT", 8, 0)
alert.bang = need:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
alert.bang:SetFont(alert.bang:GetFont(), 30, "OUTLINE")
alert.bang:SetTextColor(unpack(S.C.bad))
alert.bang:SetText("!")
alert.bang:SetPoint("LEFT")
need.name = need:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
need.name:SetPoint("TOPLEFT", 18, 0)
need.name:SetShadowOffset(1, -1)
need.icons = {}
watch:SetScript("OnUpdate", function()
    if InCombatLockdown() then return end
    Place(holder)
    Place(alert)
end)
for i = 1, 3 do
    -- a click casts that buff on them (0.17.0, player report). Secure children make the whole sign protected: it is
    -- touched out of combat only, in combat the gate hides it
    local b = CreateFrame("Button", nil, need, "SecureActionButtonTemplate")
    b:SetSize(24, 24)
    b:SetPoint("BOTTOMLEFT", 18 + (i - 1) * 28, -6)
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(need.what[i].name)
        GameTooltip:AddLine(need.who.name)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    need.icons[i] = b
end
alert:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if self.oathMissing then GameTooltip:AddLine((C_Spell.GetSpellName(OATH) or "Oath of Light") .. ": on no one", unpack(S.C.bad)) end
    GameTooltip:Show()
end)
alert:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- one member's buffs, true when ours; nil when any of them reads secret (the list itself may throw too)
local function MemberAuras(unit)
    local auras = {}
    for i = 1, 255 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
        if not ok or (a and not Plain(a)) then return nil end
        if not a then break end
        local name, source = Plain(a.name), Plain(a.sourceUnit)
        if not name then return nil end
        auras[name] = auras[name] or (source ~= nil and UnitIsUnit(source, "player"))
    end
    return auras
end

-- members whose buffs can be read, and the GUIDs of those whose cannot (out of sight or secret): the Oath may sit on
-- one of them. One unreadable member no longer silences the check for all (27.12.2026).
-- Also how many paladins are in the group, in sight or not, and how many are in sight with their buffs hidden by the game.
local function Members()
    local units, paladins, hidden = {}, 0, 0
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    local out, unseen = {}, {}
    for _, unit in ipairs(units) do
        local here = UnitExists(unit) and UnitIsConnected(unit)
        local class = here and Plain((select(2, UnitClass(unit))))
        if class == "PALADIN" then paladins = paladins + 1 end
        if here and not UnitIsDeadOrGhost(unit) then
            local auras, guid = UnitIsVisible(unit) and MemberAuras(unit), Plain(UnitGUID(unit)) or unit
            if auras then
                out[#out + 1] = { unit = unit, name = Plain(UnitName(unit)) or unit, guid = guid, class = class, auras = auras }
            else
                unseen[#unseen + 1] = guid
                if UnitIsVisible(unit) then hidden = hidden + 1 end
            end
        end
    end
    return out, unseen, paladins, hidden
end

-- Who wears our Oath: a GUID, false = no one, nil = not known. One Oath per paladin, cast within 40 yards, so a member far
-- away wears it only if it was seen on them before: anyone else far away does not silence the sign (27 and 28.12.2026, a
-- ten-man dungeon: on no one, and no sign). Saved per character, a /reload does not forget it.
local function Wearer() return db.oathOn and db.oathOn[UnitGUID("player")] end
local function SetWearer(guid)
    db.oathOn = db.oathOn or {}
    db.oathOn[UnitGUID("player")] = guid
end
function NS.GroupReport() return alert.report end -- for "/buffbot why"

function NS.GroupCheck()
    alert.queued = false
    -- solo too (player report 08.12.2026): the Oath can go on yourself, so with the talent it must sit on someone always;
    -- the "!" stays a group thing, your own buff is the button's job
    if InCombatLockdown() then return end
    local mine = TRACK[NS.Class]
    alert.wanted = false
    if not mine then return Place(alert) end
    local ok, members, unseen, paladins, hidden = pcall(Members)
    if not ok or #members == 0 then alert.report = "group: nothing readable" return Place(alert) end
    local track, blessings = {}, NS.Class == "PALADIN"
    for _, b in ipairs(mine) do
        -- a buff you have not learned is asked for only when another paladin may have it
        if NS.Known("s" .. b.id) or (blessings and paladins > 1) then
            track[#track + 1] = { id = b.id, name = C_Spell.GetSpellName(b.id) or "", group = C_Spell.GetSpellName(b.whole) or "",
                skip = b.skip, first = b.first }
        end
    end
    local oath = NS.Known("s" .. OATH) and C_Spell.GetSpellName(OATH) or nil
    local on = Logic.Wearer(members, oath)
    if on then
        SetWearer(on)
    elseif oath and ((not Wearer() and hidden == 0) or (Wearer() and not tContains(unseen, Wearer()))) then
        SetWearer(false) -- not on anyone here, or the one who wore it is here without it (or gone from the group)
    end
    local wearer = Wearer()
    alert.report = ("group: %d read, %d far, %d hidden, Oath %s"):format(#members, #unseen - hidden, hidden, not oath and "not learned" or wearer and "on" or wearer == false and "on no one" or "unknown")
    local who, what
    if IsInGroup() then who, what = Logic.NextBare(members, track, blessings and paladins or nil) end
    alert.oathMissing = oath ~= nil and wearer == false
    alert:EnableMouse(alert.oathMissing)
    alert.oath:SetTexture(C_Spell.GetSpellTexture(OATH))
    alert.ring:SetShown(alert.oathMissing)
    alert.oath:SetShown(alert.oathMissing)
    need:SetShown(who ~= nil)
    if who then
        need.who, need.what = who, what -- for the tooltip
        local c = RAID_CLASS_COLORS[who.class]
        need.name:SetText(who.name:match("^%S+")) -- Forever names are two words
        need.name:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
        for i, icon in ipairs(need.icons) do
            local b = what[i]
            icon:SetShown(b ~= nil)
            if b then
                local can = NS.Known("s" .. b.id) -- another paladin's blessing you have not learned: grey, no click
                icon.icon:SetTexture(C_Spell.GetSpellTexture(b.id))
                icon.icon:SetDesaturated(not can)
                icon:SetAttribute("type", can and "macro" or nil)
                icon:SetAttribute("macrotext", can and ("/cast [nocombat,@%s] %s"):format(who.unit, b.name) or nil)
            end
        end
        alert.report = alert.report .. (", %s lacks %d"):format(who.name, #what)
    end
    alert:SetScale(db.scale or 1) -- the button's own scale (NS.SetScale keeps it in db)
    alert.wanted = alert.oathMissing or who ~= nil
    Place(alert)
    if alert:GetAlpha() == 0 then alert.report = alert.report .. ", faded out by another addon" end
end

local function QueueGroupCheck()
    if not alert.queued then
        alert.queued = true
        C_Timer.After(0.5, NS.GroupCheck)
    end
end
alert:SetScript("OnEvent", function(_, event, _, _, spell)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if Plain(spell) ~= OATH then return end
        SetWearer(nil)
    end
    QueueGroupCheck()
end)
alert:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_AURA", "PLAYER_REGEN_ENABLED",
    "UNIT_CONNECTION", "UNIT_FLAGS", "SPELLS_CHANGED" }) do
    if C_EventUtils.IsEventValid(e) then alert:RegisterEvent(e) end
end
C_Timer.NewTicker(5, QueueGroupCheck) -- members walk in and out of sight without an event

-- ── startup and events ──────────────────────────────────────────────

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" then
        BuffBotDB = BuffBotDB or { items = {}, classes = {} }
        db = BuffBotDB
        NS.SetLocale(db.lang) -- before the first preset takes its group names
        db.fight = nil -- the 0.12.6 fight log, gone with the combat queue
        db.ignored = db.ignored or {} -- items removed from My items by hand: bag scans skip them
        NS.PruneItems()
        if not db.version then
            for _, c in pairs(db.classes) do
                for _, p in ipairs(c.presets) do AddTopRows(p) end
            end
            db.version = 1
        end
        -- 3 (0.11.0): once more for the rogue, made after 2 with the paladin's rows; converted presets have none left
        if db.version < 3 then
            for class, c in pairs(db.classes) do
                for _, p in ipairs(c.presets) do ClassRows(class, p) end
            end
            db.version = 3
        end
        local class = select(2, UnitClass("player"))
        if not db.classes[class] then
            local first = NS.NewPreset(UnitClass("player"), FIRST_RUN[class], class)
            db.classes[class] = { presets = { first } }
        end
        profile = db.classes[class]
        NS.Class = class
        -- Scale first: the saved offsets are in the scaled frame's units. Through NS.SetScale the centre
        -- was re-pinned from the unscaled spot, and the button crept on every /reload (0.3.2, scale 1.2).
        holder:SetScale(db.scale or 1)
        if db.pos then
            holder:ClearAllPoints()
            holder:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
        else
            holder:SetPoint("CENTER", UIParent, "CENTER", 200, -60)
        end
        for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_AURA", "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE",
            "PLAYER_REGEN_ENABLED", "UNIT_INVENTORY_CHANGED", "SPELLS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED",
            "GET_ITEM_INFO_RECEIVED", "MINIMAP_UPDATE_TRACKING" }) do
            -- not every retail event exists in the Forever client; registering an unknown one is an error
            if C_EventUtils.IsEventValid(e) then events:RegisterEvent(e) end
        end
        C_Timer.NewTicker(5, Queue) -- expiring buffs cross the one-minute line without any event
        NS.Refresh()
    elseif event == "PLAYER_REGEN_ENABLED" then
        NS.Refresh()
    elseif (event ~= "UNIT_AURA" and event ~= "UNIT_INVENTORY_CHANGED") or unit == "player" then
        Queue()
    end
end)

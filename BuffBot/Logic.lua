-- BuffBot/Logic.lua — the rules with no game API in them: which preset is on screen and which buff the button offers next. Kept pure so tests/buffbot_test.lua
-- runs it in plain Lua.
local _, NS = ...

local Logic = {
    EXPIRING = 60, -- seconds: a buff of ours with less time left is offered again
}

-- The preset on screen: the one last picked for this spec, by name, else the top one. No content or spec ticks
-- (player report 18.12.2026: "the ticks only confuse" -- specs change roles all the time, the last pick is the truth).
function Logic.Chosen(presets, name)
    for _, p in ipairs(presets) do
        if p.name == name then return p end
    end
    return presets[1]
end

-- status(key, group) -> state, secondsLeft. States:
--   "active"   our buff is on (left = nil for buffs without a timer)
--   "covered"  the same buff is on from someone else (another paladin's aura): skip to the next icon
--   "ready"    missing and castable / usable
--   "unusable" spell not learned, item not in bags
-- A group is done when any of its entries is active and not expiring; otherwise its first ready
-- (or expiring) entry, left to right, goes on the list. Groups keep their top-to-bottom order.
-- A Remove group (group.remove) is the other way round: every entry of it that is on the player,
-- ours or someone else's, goes on the list marked `remove`, and all of those come first, wherever
-- the group sits (a healer drops Righteous Fury before buffing up).
function Logic.Pick(groups, status)
    local drop, todo = {}, {}
    for _, group in ipairs(groups) do
        if group.remove then
            for _, key in ipairs(group.ids) do
                local state = status(key, group)
                if state == "active" or state == "covered" then drop[#drop + 1] = { group = group, key = key, remove = true } end
            end
        else
            local done, first = false, nil
            for _, key in ipairs(group.ids) do
                local state, left = status(key, group)
                if state == "active" and (left == nil or left >= Logic.EXPIRING) then
                    done = true
                    break
                end
                if not first and (state == "ready" or state == "active") then first = key end
            end
            if not done and first then todo[#todo + 1] = { group = group, key = first } end
        end
    end
    for _, t in ipairs(todo) do drop[#drop + 1] = t end
    return drop
end

-- Group check. members: { name, guid, class = "MAGE", auras = { [aura name] = true when it is ours } }, the player too.
-- Returns the guid of the member who wears our Oath of Light, or nil. oath: its name, nil without the talent.
function Logic.Wearer(members, oath)
    for _, m in ipairs(members) do
        if oath and m.auras[oath] then return m.guid end
    end
end

-- The one member to buff next (0.16.0, player report: a list of forty would fill the screen) and the buffs to show under
-- the name. track: { name, group = the group version's name, skip = { classes with no use for it }, first = true: alone
-- until it is on }. need: how many of them each member should have (blessings: as many as there are paladins); nil = all.
-- Fewest buffs goes first, so someone only another paladin can finish does not hold up the rest.
function Logic.NextBare(members, track, need)
    local who, what, fewest
    for _, m in ipairs(members) do
        local on, useful, absent = 0, 0, {}
        for _, b in ipairs(track) do
            local has = m.auras[b.name] ~= nil or m.auras[b.group] ~= nil
            if has then on = on + 1 end
            if not (b.skip and b.skip[m.class]) then
                useful = useful + 1
                if not has then absent[#absent + 1] = b end
            end
        end
        if absent[1] and (not need or on < math.min(need, useful)) and (not fewest or on < fewest) then
            who, what, fewest = m, absent[1].first and { absent[1] } or absent, on
        end
    end
    return who, what
end

NS.Logic = Logic
return Logic

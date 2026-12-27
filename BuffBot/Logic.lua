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

-- Group check (0.7.0, player report after a dungeon: "Oath of Light on nobody", "someone without any blessing").
-- members: { name = "Ann", guid = ..., auras = { [aura name] = true when it is ours } }, the player included.
-- oath: the Oath of Light name when the talent is taken, else nil. blessings: set of blessing names, anyone's counts.
-- Returns the guid of the member who wears our Oath, or nil, and the names of members with no blessing at all.
function Logic.GroupCheck(members, oath, blessings)
    local wearer, bare = nil, {}
    for _, m in ipairs(members) do
        local blessed = false
        for name, mine in pairs(m.auras) do
            if name == oath and mine then wearer = m.guid end
            if blessings[name] then blessed = true end
        end
        if not blessed then bare[#bare + 1] = m.name end
    end
    return wearer, bare
end

NS.Logic = Logic
return Logic

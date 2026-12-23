-- BuffBot/Editor.lua — the settings window (minimap button, /buffbot), two tabs.
-- Settings: buff button scale, language. Presets: preset picker, new / copy / rename / delete; left the class buffs and the account-wide item list with
-- search; right the groups as rows, icons inside a row cast left to right. Preset edits go to a
-- working copy; Save (A) writes it back, Cancel (X) drops it, both leaving the window open (player report 23.11.2026: only
-- the × closes); closing (B, ×, Escape) with edits asks which.
-- Built on first opening, not at load: the language picked in Settings is known only after the
-- saved variables arrive, and every label takes its text when it is created.
local ADDON, NS = ...
-- Look: the game's own window parts, as Panorama and Writ Bot 0.4 (mock buff-bot-game-style.html, 23.11.2026).
local T, S = NS.T, NS.S
local C = S.C

local ICON, GAP, ROW_H, VISIBLE_ROWS, ROW_ICONS = 32, 4, 38, 10, 9
local RM_ROW = { 0.88, 0.38, 0.31, 0.14 } -- background of a Remove row: the row grey tinted red

local work, items, cur, scroll = nil, nil, 1, 0 -- working copy of the class profile, of db.items; selected preset; row scroll
local carry -- icon being dragged: { key, row, idx }; row is nil when it comes from the pool
local tab = "presets" -- open tab, kept between openings
local Open -- set by Build

local function Build()

    local win = CreateFrame("Frame", "BuffBotEditor", UIParent, "BasicFrameTemplate")
    win:SetSize(830, 640)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:Hide()
    if win.TitleText then win.TitleText:SetText("Buff Bot") end
    -- the template's red close button; the ConsolePort cursor clicks the CloseButton of the focused window
    local close = win.CloseButton

    local page = CreateFrame("Frame", "BuffBotEditorPresets", win) -- Presets tab
    page:SetAllPoints()
    local settings = CreateFrame("Frame", "BuffBotEditorSettings", win) -- Settings tab
    settings:SetAllPoints()

    local function Button(parent, text, w, kind) return S.Pill(parent, text, kind or "gold", w) end

    -- text roles of the window, sizes and colours of the mock
    local ROLE = { head = { 13, C.muted }, body = { 12, C.main }, hint = { 12, C.dis }, num = { 17, C.gold },
        small = { 12, C.muted }, title = { 15, C.main } }
    local function Label(parent, role, text)
        local r = ROLE[role or "head"]
        return S.Text(parent, r[1], r[2], text)
    end
    -- row caption at the left of a line: PRESET, USE FOR, SPEC
    local function LineLabel(text, y)
        local fs = S.Text(page, 11, C.subtle, text:upper())
        fs:SetPoint("TOPLEFT", 28, y)
        return fs
    end

    local function Preset() return work.presets[cur] end

    local Render -- forward: every control re-renders the whole window, it is small

    -- ── tabs: Settings, Presets ─────────────────────────────────────────

    -- the game's top tabs (PanelTopTabButtonTemplate, older clients PanelTabButtonTemplate), under the title bar
    local tabs = {}
    win.tabPadding = 12 -- read by PanelTabButtonMixin:OnShow
    local hasTop = C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("PanelTopTabButtonTemplate")
    for i, key in ipairs({ "settings", "presets" }) do
        local b = CreateFrame("Button", nil, win, hasTop and "PanelTopTabButtonTemplate" or "PanelTabButtonTemplate")
        b:SetID(i)
        b:SetText(T[key])
        PanelTemplates_TabResize(b, 12)
        if i == 1 then b:SetPoint("TOPLEFT", 12, -28) else b:SetPoint("LEFT", tabs[i - 1], "RIGHT", 2, 0) end
        b.key = key
        b:SetScript("OnClick", function(self) tab = self.key Render() end)
        tabs[i] = b
    end
    local tabRule = win:CreateTexture(nil, "BORDER")
    tabRule:SetColorTexture(1, 1, 1, 0.15)
    tabRule:SetHeight(1)
    tabRule:SetPoint("TOPLEFT", 12, -60)
    tabRule:SetPoint("TOPRIGHT", -12, -60)

    -- ── top bar ─────────────────────────────────────────────────────────

    LineLabel(T.presets, -80)
    local presetBtn = S.Drop(page, 170)
    presetBtn:SetPoint("TOPLEFT", 108, -74)
    local newBtn = Button(page, T.newPreset)
    newBtn:SetPoint("LEFT", presetBtn, "RIGHT", 6, 0)
    local nameFrame = CreateFrame("Frame", nil, page) -- carries the name box and OK
    nameFrame:SetSize(170, 24)
    nameFrame:SetPoint("LEFT", presetBtn, "RIGHT", 14, 0)
    local nameBox = CreateFrame("EditBox", nil, nameFrame, "InputBoxTemplate")
    nameBox:SetPoint("TOPLEFT", 0, 0)
    nameBox:SetPoint("BOTTOMRIGHT", 0, 0)
    nameBox:SetFontObject(GameFontHighlight)
    nameBox:SetAutoFocus(false)
    nameFrame:Hide() -- the frame carries the box and OK; shown only while naming
    local okBtn = Button(nameBox, T.ok, nil, "solid")
    okBtn:SetPoint("LEFT", nameFrame, "RIGHT", 6, 0)
    local copyBtn = Button(page, T.copy)
    copyBtn:SetPoint("LEFT", newBtn, "RIGHT", 6, 0)
    local renameBtn = Button(page, T.rename)
    renameBtn:SetPoint("LEFT", copyBtn, "RIGHT", 6, 0)
    local delBtn = Button(page, T.delete, nil, "ghost")
    delBtn:SetPoint("LEFT", renameBtn, "RIGHT", 6, 0)
    local barBtns = { newBtn, copyBtn, renameBtn, delBtn } -- the name box covers them while it is open

    presetBtn:SetScript("OnClick", function(self)
        local labels = {}
        for i, p in ipairs(work.presets) do labels[i] = p.name end
        NS.Popup(self, labels, function(i) cur = i Render() end)
    end)

    local renaming -- the name box edits the selected preset's name instead of naming a new one

    local function AskName(text, rename)
        renaming = rename
        for _, b in ipairs(barBtns) do b:Hide() end
        nameBox:SetText(text)
        nameFrame:Show()
        nameBox:Show()
        nameBox:SetFocus()
    end
    local function CloseName()
        nameFrame:Hide()
        for _, b in ipairs(barBtns) do b:Show() end
    end
    local function ApplyName()
        local name = strtrim(nameBox:GetText())
        CloseName()
        if name == "" then return end
        if renaming then
            Preset().name = name
        else
            work.presets[#work.presets + 1] = NS.NewPreset(name, nil, NS.Class)
            cur = #work.presets
        end
        Render()
    end
    newBtn:SetScript("OnClick", function() AskName("", false) end)
    renameBtn:SetScript("OnClick", function() AskName(Preset().name, true) end)
    okBtn:SetScript("OnClick", ApplyName)
    nameBox:SetScript("OnEnterPressed", ApplyName)
    nameBox:SetScript("OnEscapePressed", CloseName)
    copyBtn:SetScript("OnClick", function()
        local copy = NS.Copy(Preset())
        copy.name = copy.name .. " " .. T.copySfx
        work.presets[#work.presets + 1] = copy
        cur = #work.presets
        Render()
    end)
    delBtn:SetScript("OnClick", function()
        if #work.presets < 2 then return end
        table.remove(work.presets, cur)
        cur = math.max(1, cur - 1)
        Render()
    end)

    -- ── icons and drag & drop ───────────────────────────────────────────

    local ghost = CreateFrame("Frame", nil, UIParent)
    ghost:SetSize(ICON, ICON)
    ghost:SetFrameStrata("TOOLTIP")
    ghost.tex = ghost:CreateTexture(nil, "OVERLAY")
    ghost.tex:SetAllPoints()
    ghost:Hide()
    ghost:SetScript("OnUpdate", function(self)
        local x, y = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
    end)

    local pool = CreateFrame("Frame", nil, page, "BackdropTemplate")
    local rowFrames = {}

    -- Released over a row: insert before the icon under the cursor (or at the end); over the pool: remove.
    local function Drop()
        local from = carry.row and Preset().groups[carry.row]
        for _, rf in ipairs(rowFrames) do
            if rf:IsShown() and rf:IsMouseOver() then
                local ids = Preset().groups[rf.index].ids
                local at = #ids + 1
                for i, icon in ipairs(rf.icons) do
                    if icon:IsShown() and icon:IsMouseOver() then at = i end
                end
                if from then
                    table.remove(from.ids, carry.idx)
                    if from == Preset().groups[rf.index] and carry.idx < at then at = at - 1 end
                end
                for i, k in ipairs(ids) do
                    if k == carry.key then
                        table.remove(ids, i)
                        if i < at then at = at - 1 end
                        break
                    end
                end
                table.insert(ids, math.min(at, #ids + 1), carry.key)
                return
            end
        end
        if from and pool:IsMouseOver() then table.remove(from.ids, carry.idx) end
    end

    local function MakeIcon(parent)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(ICON, ICON)
        -- frame: green when already placed in a row of this preset, red when it sits in a Remove group
        b.used = b:CreateTexture(nil, "BACKGROUND")
        b.used:SetPoint("TOPLEFT", -2, 2)
        b.used:SetPoint("BOTTOMRIGHT", 2, -2)
        b.used:Hide()
        b.strike = b:CreateTexture(nil, "OVERLAY") -- red stroke on the icons inside a Remove row
        b.strike:SetColorTexture(unpack(C.bad))
        b.strike:SetSize(40, 2)
        b.strike:SetPoint("CENTER")
        b.strike:SetRotation(-math.pi / 4)
        b.strike:Hide()
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b:RegisterForDrag("LeftButton")
        b:RegisterForClicks("RightButtonUp")
        b:SetScript("OnDragStart", function(self)
            carry = { key = self.key, row = self.row, idx = self.idx }
            ghost.tex:SetTexture(NS.Icon(self.key))
            ghost:Show()
        end)
        b:SetScript("OnDragStop", function()
            ghost:Hide()
            if carry then Drop() end
            carry = nil
            Render()
        end)
        -- Right click. On the right (a row): take it out of the row. On the left: put it at the end of the first
        -- group that is not a Remove group (player report 23.11.2026: dragging across with a track pad is awkward;
        -- he moves it on from there). Shift + right click on an item of My items forgets the item.
        b:SetScript("OnClick", function(self)
            local groups = Preset().groups
            if self.row then
                table.remove(groups[self.row].ids, self.idx)
            elseif self.key:sub(1, 1) == "i" and IsShiftKeyDown() then -- rows keep it until removed there
                for i, k in ipairs(items) do
                    if k == self.key then table.remove(items, i) break end
                end
                NS.DB().ignored[self.key] = true -- or the next bag scan brings it straight back
            else
                local target, placed = nil, false
                for _, g in ipairs(groups) do
                    if not target and not g.remove then target = g end
                    if tContains(g.ids, self.key) and not g.remove then placed = true end
                end
                if not target then
                    target = { name = T.newGroup:gsub("^%+ ", ""), ids = {} }
                    groups[#groups + 1] = target
                end
                if not placed then table.insert(target.ids, self.key) end
            end
            Render()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local kind, id = self.key:sub(1, 1), tonumber(self.key:sub(2))
            if kind == "s" then GameTooltip:SetSpellByID(id) else GameTooltip:SetItemByID(id) end
            if self.row then GameTooltip:AddLine(T.removeHint, 0.6, 0.6, 0.6)
            else
                GameTooltip:AddLine(T.addHint, 0.6, 0.6, 0.6)
                if self.key:sub(1, 1) == "i" then GameTooltip:AddLine(T.forgetHint, 0.6, 0.6, 0.6) end
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        return b
    end

    -- used: true = placed in a row (green), "rm" = in a Remove group (red), nil = not placed
    local function SetIcon(b, key, row, idx, used)
        b.key, b.row, b.idx = key, row or false, idx -- false, not nil: "not in a row" stays a plain value
        b.used:SetShown(used ~= nil)
        if used == "rm" then b.used:SetColorTexture(unpack(C.bad)) else b.used:SetColorTexture(0.25, 0.9, 0.3) end
        b.strike:SetShown(used == "rm" and row ~= nil)
        b.tex:SetTexture(NS.Icon(key))
        b.tex:SetDesaturated(not NS.Known(key))
        b:Show()
    end

    -- Lays `keys` out as a grid of icons from `list` (grown on demand) under `anchor`.
    local function Grid(list, parent, keys, anchor, perRow, used)
        for i, key in ipairs(keys) do
            local b = list[i] or MakeIcon(parent)
            list[i] = b
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", ((i - 1) % perRow) * (ICON + GAP), -6 - math.floor((i - 1) / perRow) * (ICON + GAP))
            SetIcon(b, key, nil, nil, used[key])
        end
        for i = #keys + 1, #list do list[i]:Hide() end
        return math.ceil(#keys / perRow) * (ICON + GAP)
    end

    -- ── left: class buffs, my items, search ─────────────────────────────

    pool:SetPoint("TOPLEFT", 22, -112)
    pool:SetSize(300, 400)
    S.Round(pool, 10, C.side)

    local classHead = S.Caption(pool)
    classHead:SetPoint("TOPLEFT", 12, -12)
    local itemsHead = S.Caption(pool, T.myItems)
    local searchFrame = CreateFrame("Frame", nil, pool) -- places the game's search box
    searchFrame:SetSize(274, 24)
    local search = CreateFrame("EditBox", nil, searchFrame, "SearchBoxTemplate")
    search:SetPoint("TOPLEFT", 6, 0)
    search:SetPoint("BOTTOMRIGHT", 0, 0)
    search:SetAutoFocus(false)
    if search.Instructions then search.Instructions:SetText(T.searchPh) end
    local classIcons, itemIcons, results = {}, {}, {}
    local noResults = Label(pool, "hint", T.none)

    for i = 1, 6 do
        local r = CreateFrame("Button", nil, pool)
        r:SetSize(270, 22)
        r:SetPoint("TOPLEFT", searchFrame, "BOTTOMLEFT", 0, -4 - (i - 1) * 24)
        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        r.tex = r:CreateTexture(nil, "ARTWORK")
        r.tex:SetSize(20, 20)
        r.tex:SetPoint("LEFT", 2, 0)
        r.text = Label(r, "body")
        r.text:SetPoint("LEFT", r.tex, "RIGHT", 6, 0)
        r:SetScript("OnClick", function(self)
            if not tContains(items, self.id) then items[#items + 1] = self.id end
            NS.DB().ignored[self.id] = nil -- added by hand: scans may keep it again
            search:SetText("")
            search:ClearFocus()
        end)
        results[i] = r
    end

    -- Item ids in the bags, each once.
    local function BagItems()
        local out, seen = {}, {}
        for bag = 0, NUM_BAG_SLOTS do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and not seen[itemID] then
                    seen[itemID] = true
                    out[#out + 1] = itemID
                end
            end
        end
        return out
    end

    -- A number is an item id (any item, loaded on demand); text matches item names in the bags.
    local function Search(text)
        local found = {}
        local id = tonumber(text)
        if id then
            if C_Item.GetItemInfoInstant(id) then found[1] = id end
            return found
        end
        text = text:lower()
        for _, itemID in ipairs(BagItems()) do
            local name = C_Item.GetItemInfo(itemID)
            if name and name:lower():find(text, 1, true) then found[#found + 1] = itemID end
        end
        return found
    end

    -- Every opening of the window adds the buff items now in the bags to My items, straight into the
    -- saved list (Cancel does not undo it): no separate button on purpose.
    local function ScanBags()
        NS.PruneItems() -- spell descriptions are loaded by now, short potions show up as such
        local saved = NS.DB().items
        for _, itemID in ipairs(BagItems()) do
            local key = "i" .. itemID
            if NS.IsBuffItem(itemID) and not tContains(saved, key) and not NS.DB().ignored[key] then saved[#saved + 1] = key end
        end
    end

    -- HookScript: the template's own scripts keep its hint text and clear button
    search:HookScript("OnTextChanged", function() Render() end)
    search:HookScript("OnEscapePressed", search.ClearFocus)

    local function RenderPool()
        classHead:SetText(T.classBuffs:upper())
        local keys = {}
        for i, id in ipairs(NS.CLASS_BUFFS[NS.Class] or {}) do keys[i] = "s" .. id end
        for _, id in ipairs(NS.ProfessionBuffs()) do keys[#keys + 1] = "s" .. id end
        for i = #keys, 1, -1 do -- spells this client does not have (Light, Salvation, Sanctuary) left holes
            if not NS.Icon(keys[i]) then table.remove(keys, i) end
        end
        local used = {} -- everything already in a row of the selected preset
        for _, group in ipairs(Preset().groups) do
            for _, k in ipairs(group.ids) do used[k] = (group.remove and used[k] == nil) and "rm" or true end
        end
        local h = Grid(classIcons, pool, keys, classHead.rule, 7, used)
        itemsHead:ClearAllPoints()
        itemsHead:SetPoint("TOPLEFT", classHead, "BOTTOMLEFT", 0, -h - 20)
        searchFrame:ClearAllPoints()
        searchFrame:SetPoint("TOPLEFT", itemsHead.rule, "BOTTOMLEFT", 0, -8)
        local text = strtrim(search:GetText())
        local hits = text ~= "" and Search(text) or {}
        for i, r in ipairs(results) do
            local itemID = hits[i]
            r:SetShown(itemID ~= nil)
            if itemID then
                r.id = "i" .. itemID
                r.tex:SetTexture(NS.Icon(r.id))
                r.text:SetText(NS.Name(r.id) .. "  |cff999999" .. itemID .. "|r")
            end
        end
        noResults:ClearAllPoints()
        noResults:SetPoint("TOPLEFT", searchFrame, "BOTTOMLEFT", 4, -8)
        noResults:SetShown(text ~= "" and #hits == 0)
        -- 27.11.2026 player report: the list is shared by the whole account, and a mage saw the paladin's items. Only what
        -- this character has in the bags now is shown; the rest stays remembered for when it is back in the bags.
        local itemKeys = {}
        if text == "" then
            for _, k in ipairs(items) do
                if C_Item.GetItemCount(tonumber(k:sub(2))) > 0 then itemKeys[#itemKeys + 1] = k end
            end
        end
        Grid(itemIcons, pool, itemKeys, searchFrame, 7, used)
    end
    search:HookScript("OnEditFocusLost", function() Render() end)

    -- ── right: groups as rows ───────────────────────────────────────────

    local rowsHead = S.Caption(page, T.groupsHead)
    rowsHead:SetPoint("TOPLEFT", 336, -116)
    local rowsArea = CreateFrame("Frame", nil, page)
    rowsArea:SetPoint("TOPLEFT", rowsHead, "BOTTOMLEFT", 0, -12)
    rowsArea:SetSize(480, VISIBLE_ROWS * ROW_H)
    rowsArea:EnableMouseWheel(true)
    rowsArea:SetScript("OnMouseWheel", function(_, delta)
        scroll = math.max(0, math.min(scroll - delta, #Preset().groups - VISIBLE_ROWS))
        Render()
    end)
    local addRow = Button(page, T.newGroup)
    addRow:SetPoint("BOTTOMLEFT", 22, 18)
    local addRemove = Button(page, T.newRemove, nil, "bad") -- a group of buffs to take off, not to put on
    addRemove:SetPoint("LEFT", addRow, "RIGHT", 6, 0)

    local function SwapGroups(groups, i, j)
        if groups[i] and groups[j] then groups[i], groups[j] = groups[j], groups[i] end
    end

    local function MakeRow(n)
        local rf = CreateFrame("Frame", nil, rowsArea, "BackdropTemplate")
        rf:SetSize(472, ROW_H - 4)
        rf:SetPoint("TOPLEFT", 0, -(n - 1) * ROW_H)
        S.Round(rf, 8, C.row)
        rf.rule = rf:CreateTexture(nil, "ARTWORK")
        rf.rule:SetWidth(2)
        rf.rule:SetPoint("TOPLEFT")
        rf.rule:SetPoint("BOTTOMLEFT")
        rf.num = Label(rf, "num")
        rf.num:SetPoint("RIGHT", rf, "LEFT", 28, 0)
        rf.name = CreateFrame("EditBox", nil, rf) -- plain text until clicked, like the mock
        rf.name:SetSize(92, 18)
        rf.name:SetPoint("LEFT", 36, 0)
        rf.name:SetFontObject(GameFontHighlight)
        rf.name:SetAutoFocus(false)
        rf.name:SetScript("OnTextChanged", function(self, user)
            if not user then return end
            local group = Preset().groups[rf.index]
            local text = strtrim(self:GetText())
            local default = group.remove and T.removeGroup or T.g[group.g]
            group.name = (text ~= "" and text ~= default) and text or nil
            Render() -- the footer shows the edit; the focused box keeps its text
        end)
        rf.name:SetScript("OnEnterPressed", rf.name.ClearFocus)
        rf.icons = {}
        for i, spec in ipairs({ { "^", -1 }, { "v", 1 }, { "x", 0 } }) do
            local b = S.Pill(rf, spec[1], "ghost", 24, 24)
            b:SetPoint("RIGHT", -6 - (3 - i) * 28, 0)
            b:SetScript("OnClick", function()
                local groups = Preset().groups
                if spec[2] == 0 then table.remove(groups, rf.index) else SwapGroups(groups, rf.index, rf.index + spec[2]) end
                Render()
            end)
        end
        return rf
    end

    local function RenderRows()
        local groups = Preset().groups
        scroll = math.max(0, math.min(scroll, #groups - VISIBLE_ROWS))
        for n = 1, VISIBLE_ROWS do
            local index = n + scroll
            local group = groups[index]
            local rf = rowFrames[n] or MakeRow(n)
            rowFrames[n] = rf
            rf:SetShown(group ~= nil)
            if group then
                rf.index = index
                -- a Remove group: red row, "!" for its number, red name (mock buff-bot-remove.html)
                S.Round(rf, 8, group.remove and RM_ROW or C.row)
                rf.rule:SetColorTexture(unpack(group.remove and C.bad or C.gold))
                rf.num:SetText(group.remove and "!" or index)
                rf.num:SetTextColor(unpack(group.remove and C.bad or C.gold))
                rf.name:SetTextColor(unpack(group.remove and C.bad or C.main))
                if not rf.name:HasFocus() then rf.name:SetText(NS.GroupName(group)) end
                for i = 1, math.max(#group.ids, #rf.icons) do
                    local key = group.ids[i]
                    local b = rf.icons[i]
                    if key and i <= ROW_ICONS then
                        if not b then
                            b = MakeIcon(rf)
                            b:SetPoint("LEFT", 134 + (i - 1) * (ICON + GAP), 0)
                            rf.icons[i] = b
                        end
                        SetIcon(b, key, index, i, group.remove and "rm" or nil)
                    elseif b then
                        b:Hide()
                    end
                end
            end
        end
    end

    addRemove:SetScript("OnClick", function()
        local groups = Preset().groups
        groups[#groups + 1] = { remove = true, ids = {} }
        scroll = math.max(0, #groups - VISIBLE_ROWS)
        Render()
    end)

    addRow:SetScript("OnClick", function()
        local groups = Preset().groups
        groups[#groups + 1] = { name = T.newGroup:gsub("^%+ ", ""), ids = {} }
        scroll = math.max(0, #groups - VISIBLE_ROWS)
        Render()
    end)

    -- ── Settings tab: applied and saved at once, not part of a preset ────

    -- a column in the middle of the tab, 440 px wide
    local scaleLabel = Label(settings, "title", T.scale)
    scaleLabel:SetPoint("TOPLEFT", 195, -96)
    local scaleValue = S.Text(settings, 15, C.gold)
    scaleValue:SetPoint("TOPRIGHT", -195, -96)
    local scaleSlider = CreateFrame("Slider", "BuffBotScaleSlider", settings)
    scaleSlider:SetPoint("TOPLEFT", scaleLabel, "BOTTOMLEFT", 0, -10)
    scaleSlider:SetSize(440, 20)
    scaleSlider:SetOrientation("HORIZONTAL")
    scaleSlider:EnableMouse(true)
    -- built like Panorama's slider (OptionsSliderTemplate is deprecated): dark track, the game's slider knob
    local track = scaleSlider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(6)
    track:SetColorTexture(0, 0, 0, 0.6)
    scaleSlider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    scaleSlider:GetThumbTexture():SetSize(32, 32)
    scaleSlider:SetMinMaxValues(0.5, 2)
    scaleSlider:SetValueStep(0.05)
    scaleSlider:SetObeyStepOnDrag(true)
    local lo, hi = Label(settings, "small", "50%"), Label(settings, "small", "200%")
    lo:SetPoint("TOPLEFT", scaleSlider, "BOTTOMLEFT", 0, -4)
    hi:SetPoint("TOPRIGHT", scaleSlider, "BOTTOMRIGHT", 0, -4)
    scaleSlider:SetScript("OnValueChanged", function(_, value)
        NS.SetScale(value)
        scaleValue:SetFormattedText("%d%%", math.floor(value * 100 + 0.5))
    end)

    -- Language: labels take their text when created, so a new language needs a UI reload.
    local langLabel = Label(settings, "title", T.language)
    langLabel:SetPoint("TOPLEFT", lo, "BOTTOMLEFT", 0, -26)
    local langBtn = S.Drop(settings, 240)
    langBtn:SetPoint("TOPLEFT", langLabel, "BOTTOMLEFT", 0, -10)
    local reloadBtn = Button(settings, T.reload, nil, "solid")
    reloadBtn:SetPoint("LEFT", langBtn, "RIGHT", 8, 0)
    reloadBtn:SetScript("OnClick", ReloadUI)
    local loadedLang = NS.DB().lang -- what the labels are in now

    local function LangName(code)
        for _, l in ipairs(NS.LANGUAGES) do if l[1] == code then return l[2] end end
        return T.gameLanguage
    end
    langBtn:SetScript("OnClick", function(self)
        local labels = { T.gameLanguage }
        for i, l in ipairs(NS.LANGUAGES) do labels[i + 1] = l[2] end
        NS.Popup(self, labels, function(i)
            NS.DB().lang = NS.LANGUAGES[i - 1] and NS.LANGUAGES[i - 1][1] or nil
            Render()
        end)
    end)

    -- ── footer: X Cancel and A Save side by side; B, × and Escape ask first when there are edits ──
    -- (player report 0.6.0: closing the window dropped the edits without a word). Mock buff-bot-save.html.

    local function Pad(button, text) return S.Glyph(button, 18) .. " " .. text end -- no glyph without ConsolePort
    local saveBtn = S.Pill(page, Pad("PAD1", T.save), "solid", nil, nil, nil, "BuffBotSave")
    saveBtn:SetPoint("BOTTOMRIGHT", -24, 18)
    local cancelBtn = S.Pill(page, Pad("PAD3", T.cancel), "ghost", nil, nil, nil, "BuffBotCancel")
    cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -6, 0)
    local unsaved = S.Text(page, 12, C.gold, T.unsaved)
    unsaved:SetPoint("RIGHT", cancelBtn, "LEFT", -14, 0)
    local hintsS = Label(settings, "small", Pad("PAD2", T.close))
    hintsS:SetPoint("BOTTOMRIGHT", -28, 22)

    local function Same(a, b)
        if type(a) ~= "table" or type(b) ~= "table" then return a == b end
        for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
        for k in pairs(b) do if a[k] == nil then return false end end
        return true
    end
    local function Dirty()
        return work ~= nil and not (Same(work.presets, NS.Profile().presets) and Same(items, NS.DB().items))
    end

    -- the question over the whole window; it takes the clicks so nothing under it changes meanwhile
    local ask = CreateFrame("Frame", "BuffBotAsk", win, "BackdropTemplate")
    ask:SetAllPoints()
    ask:SetFrameLevel(win:GetFrameLevel() + 50)
    ask:EnableMouse(true)
    S.Round(ask, 32, { 0, 0, 0, 0.6 })
    local box = CreateFrame("Frame", nil, ask, "BackdropTemplate")
    box:SetSize(400, 160)
    box:SetPoint("CENTER")
    box:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                      tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } }) -- StaticPopup's frame
    S.Text(box, 20, C.gold, T.askSave):SetPoint("TOP", 0, -26)
    local askCancel = Button(box, Pad("PAD3", T.cancel), nil, "ghost")
    askCancel:SetPoint("RIGHT", box, "CENTER", -3, -2)
    local askSave = Button(box, Pad("PAD1", T.save), nil, "solid")
    askSave:SetPoint("LEFT", box, "CENTER", 3, -2)
    local askBack = Button(box, Pad("PAD2", T.back), nil, "ghost")
    askBack:SetPoint("BOTTOM", 0, 18)
    ask:Hide()

    -- a fresh working copy of what is saved; the selected preset stays if it still exists
    local function Fresh()
        work = { presets = NS.Copy(NS.Profile().presets) }
        items = NS.Copy(NS.DB().items)
        cur = math.max(1, math.min(cur, #work.presets))
    end
    local function Save()
        NS.Profile().presets = work.presets
        NS.DB().items = items
        Fresh()
        NS.Refresh()
        Render()
    end
    local function Revert()
        Fresh()
        Render()
    end
    local function Commit() -- the question's Save: save, then close as asked
        Save()
        work = nil
        win:Hide()
    end
    local function Close()
        if Dirty() then ask:Show() else win:Hide() end
    end
    close:SetScript("OnClick", Close)
    cancelBtn:SetScript("OnClick", Revert)
    saveBtn:SetScript("OnClick", Save)
    askCancel:SetScript("OnClick", function() win:Hide() end)
    askSave:SetScript("OnClick", Commit)
    askBack:SetScript("OnClick", function() ask:Hide() end)

    -- A (PAD1) Save, X (PAD3) Cancel, B (PAD2) and Escape close. Returns whether the press was ours;
    -- the rest goes on to the game. Not through UISpecialFrames: DeckTweaks found that list read on
    -- every Escape tainted the game menu and blocked Exit Game.
    local function Press(key)
        if ask:IsShown() then
            if key == "PAD1" then Commit() elseif key == "PAD3" then win:Hide() elseif key == "PAD2" then ask:Hide() else return false end
        elseif key == "PAD2" then Close()
        elseif tab == "presets" and key == "PAD1" then if Dirty() then Save() end
        elseif tab == "presets" and key == "PAD3" then Revert()
        else return false end
        return true
    end
    win:EnableKeyboard(true)
    win:SetScript("OnKeyDown", function(self, key)
        local ours = key == "ESCAPE" and Press("PAD2")
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(not ours) end
    end)
    win:EnableGamePadButton(true)
    win:SetScript("OnGamePadButtonDown", function(self, button)
        local ours = Press(button)
        if not InCombatLockdown() then self:SetPropagateKeyboardInput(not ours) end
    end)

    function Render()
        if not win:IsShown() then return end
        for _, b in ipairs(tabs) do
            if b.key == tab then PanelTemplates_SelectTab(b) else PanelTemplates_DeselectTab(b) end
        end
        settings:SetShown(tab == "settings")
        page:SetShown(tab == "presets")
        langBtn:SetText(LangName(NS.DB().lang))
        reloadBtn:SetShown(NS.DB().lang ~= loadedLang)
        local preset = Preset()
        presetBtn:SetText(preset.name)
        delBtn:SetEnabled(#work.presets > 1)
        S.SetKind(delBtn, #work.presets > 1 and "ghost" or "off")
        RenderPool()
        RenderRows()
        local dirty = Dirty()
        unsaved:SetShown(dirty)
        saveBtn:SetEnabled(dirty)
        S.SetKind(saveBtn, dirty and "solid" or "off")
    end

    Open = function()
        if win:IsShown() then Close() return end
        work = { presets = NS.Copy(NS.Profile().presets) }
        ScanBags()
        items = NS.Copy(NS.DB().items)
        scaleSlider:SetValue(NS.DB().scale or 1)
        cur, scroll = 1, 0
        ask:Hide()
        win:Show()
        Render()
    end

    -- Item names arrive from the server after a search by id or a fresh login.
    win:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    win:SetScript("OnEvent", Render)
end -- Build

function NS.ToggleEditor()
    if not Open then Build() end
    Open()
end

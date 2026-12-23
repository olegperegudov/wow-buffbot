-- BuffBot/Style.lua — the game's own window parts, as Panorama and Writ Bot 0.4 use them (mock:
-- buff-bot-game-style.html, 23.11.2026; player report: "do the same with Buff Bot").
-- Buttons are the game's red UIPanelButtonTemplate; fills are square, like the game's windows; the faces of the
-- preset picker and the dropdowns are dark with the game's tooltip edge. The gamepad glyphs come from ConsolePort
-- when it is installed, and are simply left out without it.
local ADDON, NS = ...

local C = {
    frame  = { 0.035, 0.038, 0.043, 0.96 },
    side   = { 0.000, 0.000, 0.000, 0.45 },
    row    = { 0.120, 0.110, 0.090, 0.70 },
    gold   = { 1.00, 0.82, 0.00 },
    goldL  = { 1.00, 0.82, 0.00, 0.45 },
    line   = { 1, 1, 1, 0.14 },
    main   = { 0.94, 0.91, 0.84 },
    muted  = { 0.72, 0.67, 0.56 },
    subtle = { 0.55, 0.53, 0.48 },
    dis    = { 0.45, 0.42, 0.38 },
    dark   = { 0.10, 0.08, 0.03 },
    good   = { 0.37, 0.83, 0.54 },
    bad    = { 1.00, 0.38, 0.31 },
    focus  = { 0.18, 0.71, 1.00 },
}
local WHITE = "Interface\\Buttons\\WHITE8x8"
local EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"

local S = { C = C, WHITE = WHITE }

-- A square fill of one colour (the radius is kept in the calls, the game's windows have none).
function S.Round(f, _, color)
    f:SetBackdrop({ bgFile = WHITE })
    f:SetBackdropColor(unpack(color))
end

-- The game's font for the client language (CJK needs its own file), at a chosen size.
function S.Font(fs, size)
    fs:SetFont((GameFontNormal:GetFont()), size, "")
    return fs
end

function S.Text(parent, size, color, text)
    local fs = S.Font(parent:CreateFontString(nil, "OVERLAY"), size)
    fs:SetTextColor(unpack(color or C.main))
    if text then fs:SetText(text) end
    return fs
end

-- A dark face with the game's tooltip edge and gold text: the preset picker over the buff button and the
-- dropdowns. "bad" turns edge and text red (the button removes a buff).
local function Face(parent, text, w, h, size, name)
    local b = CreateFrame("Button", name, parent, "BackdropTemplate")
    b:SetBackdrop({ bgFile = WHITE, edgeFile = EDGE, edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    b:SetHeight(h or 22)
    b.label = S.Text(b, size or 12, C.gold, text)
    b.label:SetPoint("CENTER")
    b.fixedW = w
    b.SetText = function(self, t)
        self.label:SetText(t)
        if not self.fixedW then self:SetWidth(self.label:GetStringWidth() + 24) end
    end
    b.GetFontString = function(self) return self.label end
    b:SetText(text)
    if w then b:SetWidth(w) end
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    return b
end

-- Kinds: "plate" the dark face, "bad" the same in red; any other kind is the red game button, "off" disabled.
function S.SetKind(b, kind)
    b.kind = kind
    if b.face then
        local red = kind == "bad"
        b:SetBackdropColor(0.04, 0.035, 0.03, 0.92)
        b:SetBackdropBorderColor(unpack(red and C.bad or { 0.62, 0.58, 0.5, 1 }))
        b.label:SetTextColor(unpack(red and C.bad or C.gold))
        return
    end
    b:SetEnabled(kind ~= "off")
    local fs = b:GetFontString()
    if fs and kind == "bad" then fs:SetTextColor(1, 0.55, 0.45) end -- the Remove group's button
end

-- The game's red button; width follows the text unless `w` is given. `size` and `h` below 22 are the old pill
-- sizes: the game's button keeps its own font and height.
function S.Pill(parent, text, kind, w, h, size, name)
    if kind == "plate" then
        local b = Face(parent, text, w, h, size, name)
        b.face = true
        S.SetKind(b, kind)
        return b
    end
    local b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
    b:SetHeight(math.max(h or 22, 22))
    b.fixedW = w
    b.label = b:GetFontString()
    local setText = b.SetText
    b.SetText = function(self, t)
        setText(self, t)
        if not self.fixedW then self:SetWidth(self:GetFontString():GetStringWidth() + 24) end
    end
    b:SetText(text)
    if w then b:SetWidth(w) end
    S.SetKind(b, kind or "gold")
    return b
end

-- Dropdown face: the dark face, text at the left, the game's down arrow at the right. A click opens the game's
-- own menu (NS.Popup).
function S.Drop(parent, w)
    local b = Face(parent, " ", w, 24, 12)
    b.face = true
    S.SetKind(b, "plate")
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 10, 0)
    b.label:SetPoint("RIGHT", -26, 0)
    b.label:SetJustifyH("LEFT")
    b.label:SetWordWrap(false)
    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
    arrow:SetSize(22, 22)
    arrow:SetPoint("RIGHT", -2, 0)
    return b
end

-- Section caption, gold as the game's headings, with a faint rule under it.
function S.Caption(parent, text)
    local fs = S.Text(parent, 12, C.gold, text and text:upper())
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 1, 1, 0.15)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -5)
    rule:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
    fs.rule = rule
    return fs
end

-- Inline glyph of a gamepad button in ConsolePort's current icon style (DeckTweaks Chrome.lua).
function S.Glyph(button, size)
    local device = ConsolePort and ConsolePort.GetData and ConsolePort:GetData()("Gamepad/Active")
    if not device then return "" end
    local icon, isAtlas = device:GetIconForButton(button, 64)
    if not icon then return "" end
    if isAtlas then return ("|A:%s:%d:%d|a"):format(icon, size, size) end
    return ("|T%s:%d:%d|t"):format(icon, size, size)
end

NS.S = S

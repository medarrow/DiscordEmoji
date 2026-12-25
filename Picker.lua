-- A window with every emoji: click one to put it in the chat box.

local A = DiscordEmojiAddon
local COLS, ROWS, CELL = 10, 8, 30

local picker = CreateFrame("Frame", "DiscordEmojiPicker", UIParent)
picker:SetWidth(COLS * CELL + 52)
picker:SetHeight(ROWS * CELL + 92)
picker:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
picker:SetFrameStrata("FULLSCREEN")  -- over whisper windows (WIM), which are on DIALOG
picker:SetToplevel(true)
picker:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16, insets = {left = 4, right = 4, top = 4, bottom = 4},
})
picker:SetBackdropColor(0.07, 0.07, 0.09, 0.95)
picker:SetBackdropBorderColor(0.5, 0.5, 0.6)
picker:EnableMouse(true)
picker:SetMovable(true)
picker:SetClampedToScreen(true)
picker:RegisterForDrag("LeftButton")
picker:SetScript("OnDragStart", function() this:StartMoving() end)
picker:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
picker:Hide()
table.insert(UISpecialFrames, "DiscordEmojiPicker")  -- Escape closes it

local title = picker:CreateFontString(nil, "ARTWORK", "GameFontNormal")
title:SetPoint("TOPLEFT", picker, "TOPLEFT", 14, -12)
title:SetText("Discord Emoji")

local close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -2, -2)

local gear = CreateFrame("Button", "DiscordEmojiGear", picker)
gear:SetWidth(18)
gear:SetHeight(18)
gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
gear:SetNormalTexture("Interface\\Icons\\INV_Misc_Gear_01")
gear:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
gear:SetScript("OnClick", function() A.ToggleSettings() end)
gear:SetScript("OnEnter", function()
  GameTooltip:SetOwner(this, "ANCHOR_TOP")
  GameTooltip:SetText("Settings")
end)
gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

local search = CreateFrame("EditBox", "DiscordEmojiSearch", picker, "InputBoxTemplate")
search:SetWidth(130)
search:SetHeight(20)
search:SetPoint("TOPLEFT", picker, "TOPLEFT", 20, -32)
search:SetAutoFocus(false)
local hint = search:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
hint:SetPoint("LEFT", search, "LEFT", 2, 0)
hint:SetText("Search")

local packButton = CreateFrame("Button", "DiscordEmojiPackButton", picker, "UIPanelButtonTemplate")
packButton:SetWidth(160)
packButton:SetHeight(21)
packButton:SetPoint("TOPRIGHT", picker, "TOPRIGHT", -14, -32)

local scroll = CreateFrame("ScrollFrame", "DiscordEmojiScroll", picker, "FauxScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", picker, "TOPLEFT", 12, -60)
scroll:SetWidth(COLS * CELL)
scroll:SetHeight(ROWS * CELL)

local footer = picker:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
footer:SetPoint("BOTTOMLEFT", picker, "BOTTOMLEFT", 14, 12)

local shown = {}      -- the emoji that match, in order
local packIndex = 0   -- 0 is every pack
local buttons = {}
local target         -- the message being reacted to, if the picker was opened for that

-- Official emoji come in code order, which starts with letters and flags; put faces first instead.
local function Rank(e)
  local code = e.code
  if not code then return 0 end
  if string.find(code, "^U%+1F6[0-4]") then return 1 end
  if string.find(code, "^U%+1F9") or string.find(code, "^U%+1FA") then return 2 end
  if string.find(code, "^U%+1F1") or string.find(code, "^U%+1F2") then return 4 end
  return 3
end

local function Refresh()
  local offset = FauxScrollFrame_GetOffset(scroll)
  for i, b in ipairs(buttons) do
    local m = shown[offset * COLS + i]
    b.item = m
    if m then
      A.SetTexture(b.icon, m.e, m.pack, m.e.frames and m.e.frames[A.CurrentFrame(m.e)])
      b:Show()
    else
      b:Hide()
    end
  end
  FauxScrollFrame_Update(scroll, math.ceil(table.getn(shown) / COLS), ROWS, CELL)
end

local function Search()
  local order = A.PackOrder()
  local typed = string.lower(search:GetText())
  if typed == "" then hint:Show() else hint:Hide() end
  shown = {}
  for i, key in ipairs(order) do
    if packIndex == 0 or packIndex == i then
      local pack = DiscordEmoji[key]
      for name, e in pairs(pack.emoji) do
        -- Skin tones only show up when searched for; there are about 2,000.
        if not e.nocommand and (typed ~= "" or not string.find(name, "_tone%d")) and
          (typed == "" or string.find(string.lower(name), typed, 1, true)) then
          table.insert(shown, {
            name = name, e = e, pack = pack, order = i, rank = Rank(e),
            cell = e.cell or e.frames[1].cell,
          })
        end
      end
    end
  end
  table.sort(shown, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.cell < b.cell
  end)
  packButton:SetText(packIndex == 0 and "All packs" or DiscordEmoji[order[packIndex]].name)
  title:SetText(target and ("React to " .. target.author) or "Discord Emoji")
  if table.getn(order) == 0 then
    footer:SetText("Every pack is off. The gear has the settings.")
  else
    footer:SetText(table.getn(shown) .. " emoji.  " ..
      (target and "Click one to react." or "Click to add, Shift-click to add and close."))
  end
  FauxScrollFrame_SetOffset(scroll, 0)
  DiscordEmojiScrollScrollBar:SetValue(0)
  Refresh()
end

for i = 1, COLS * ROWS do
  local b = CreateFrame("Button", nil, picker)
  b:SetWidth(CELL)
  b:SetHeight(CELL)
  b:SetPoint("TOPLEFT", scroll, "TOPLEFT", math.mod(i - 1, COLS) * CELL, -math.floor((i - 1) / COLS) * CELL)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetWidth(24)
  b.icon:SetHeight(24)
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  b:SetScript("OnClick", function()
    if target then
      A.React(target, this.item.name)
      picker:Hide()
      return
    end
    A.Insert(this.item.name)
    if IsShiftKeyDown() then picker:Hide() end
  end)
  b:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText(":" .. this.item.name .. ":", 1, 1, 1)
    GameTooltip:AddLine(A.PackLabel(this.item.pack), 0.6, 0.6, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  buttons[i] = b
end

search:SetScript("OnTextChanged", Search)
search:SetScript("OnEscapePressed", function() picker:Hide() end)
search:SetScript("OnEnterPressed", function() this:ClearFocus() end)
packButton:SetScript("OnClick", function()
  packIndex = math.mod(packIndex + 1, table.getn(A.PackOrder()) + 1)
  Search()
end)
packButton:SetScript("OnEnter", function()
  GameTooltip:SetOwner(this, "ANCHOR_TOP")
  GameTooltip:SetText("Click for the next pack")
end)
packButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
scroll:SetScript("OnVerticalScroll", function() FauxScrollFrame_OnVerticalScroll(CELL, Refresh) end)

picker:SetScript("OnShow", Search)
picker:SetScript("OnHide", function() target = nil end)
local wait = 0
picker:SetScript("OnUpdate", function()
  wait = wait - arg1
  if wait > 0 or not A.Get("animate") then return end
  wait = 0.04
  for _, b in ipairs(buttons) do
    local m = b.item
    if m and m.e.frames then A.SetTexture(b.icon, m.e, m.pack, m.e.frames[A.CurrentFrame(m.e)]) end
  end
end)

function A.PacksChanged()
  packIndex = 0
  if picker:IsVisible() then Search() end
end

function A.TogglePicker()
  if picker:IsVisible() then picker:Hide() else picker:Show() end
end

function A.OpenPicker(message)
  picker:Hide()
  target = message
  picker:Show()
end

-- The button in the chat box -------------------------------------------------

local open = CreateFrame("Button", "DiscordEmojiButton", ChatFrameEditBox)
open:SetWidth(18)
open:SetHeight(18)
open:SetPoint("RIGHT", ChatFrameEditBox, "RIGHT", -8, 0)
open:SetFrameLevel(ChatFrameEditBox:GetFrameLevel() + 5)
open.icon = open:CreateTexture(nil, "OVERLAY")
open.icon:SetAllPoints(open)
open:SetAlpha(0.7)
open:SetScript("OnClick", A.TogglePicker)
open:SetScript("OnEnter", function()
  this:SetAlpha(1)
  GameTooltip:SetOwner(this, "ANCHOR_TOP")
  GameTooltip:SetText("Emoji")
end)
open:SetScript("OnLeave", function()
  this:SetAlpha(0.7)
  GameTooltip:Hide()
end)

-- A picture to stand for emoji in general, whichever packs are on.
function A.Sample()
  local pack = DiscordEmoji and DiscordEmoji.discord
  local e = pack and pack.emoji.grinning
  if not e then  -- no official pack: use any emoji
    pack = DiscordEmoji and DiscordEmoji[A.AllPacks()[1]]
    if pack then _, e = next(pack.emoji) end
  end
  return e, pack
end

function A.UpdateButton()
  local e, pack = A.Sample()
  if e and A.Get("button") then
    A.SetTexture(open.icon, e, pack, e.frames and e.frames[1])
    open:Show()
  else
    open:Hide()
  end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", A.UpdateButton)

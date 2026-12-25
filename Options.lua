-- /emoji and the settings panel beside the picker.

local A = DiscordEmojiAddon

local order = {"animate", "suggest", "button", "react", "lft"}
local switches = {
  animate = "Animated emoji",
  suggest = "Suggestions while typing",
  button = "Picker button in the chat box",
  react = "Reactions",
  lft = "Reactions to public messages",
}
local notes = {
  lft = "Say, yell and channel messages have no hidden addon channel, so these reactions go through the LFT channel, as a short line under your name.",
}

local function Status()
  local count = 0
  for _, key in ipairs(A.PackOrder()) do count = count + DiscordEmoji[key].count end
  return count .. " emoji in " .. table.getn(A.PackOrder()) .. " of " .. table.getn(A.AllPacks()) .. " packs, using " .. A.sheetSize .. " pixel textures (" ..
    (A.hasVanillaHelpers and "VanillaHelpers found" or "VanillaHelpers not found") .. ")."
end

-- Panel ----------------------------------------------------------------------

local panel = CreateFrame("Frame", "DiscordEmojiSettings", DiscordEmojiPicker)
panel:SetWidth(250)
-- The pack list shows up to six and scrolls if there are more.
local PACKS_TOP, PACK_HEIGHT = 246, 24
local packRows = math.min(table.getn(A.AllPacks()), 6)
panel:SetHeight(math.max(DiscordEmojiPicker:GetHeight(), PACKS_TOP + packRows * PACK_HEIGHT + 44))
panel:SetBackdrop(DiscordEmojiPicker:GetBackdrop())
panel:SetBackdropColor(0.07, 0.07, 0.09, 0.95)
panel:SetBackdropBorderColor(0.5, 0.5, 0.6)
panel:EnableMouse(true)
panel:Hide()

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
title:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -12)
title:SetText("Settings")

local boxes, packBoxes = {}, {}
local status = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
status:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 14, 12)
status:SetWidth(222)
status:SetJustifyH("LEFT")

local packScroll = CreateFrame("ScrollFrame", "DiscordEmojiPackScroll", panel, "FauxScrollFrameTemplate")
packScroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -PACKS_TOP)
packScroll:SetWidth(204)
packScroll:SetHeight(math.max(packRows, 1) * PACK_HEIGHT)

local function Refresh()
  for key, box in pairs(boxes) do box:SetChecked(A.Get(key)) end
  local all = A.AllPacks()
  FauxScrollFrame_Update(packScroll, table.getn(all), packRows, PACK_HEIGHT)
  local offset = FauxScrollFrame_GetOffset(packScroll)
  for i, box in ipairs(packBoxes) do
    box.key = all[offset + i]
    local pack = DiscordEmoji[box.key]
    getglobal(box:GetName() .. "Text"):SetText(pack.name .. " |cff888888(" .. pack.count .. ")|r")
    box:SetChecked(A.PackOn(box.key))
  end
  status:SetText(Status())
end
packScroll:SetScript("OnVerticalScroll", function() FauxScrollFrame_OnVerticalScroll(PACK_HEIGHT, Refresh) end)

local function SetPack(key, on)
  A.SetPack(key, on)
  Refresh()
end

local function Set(key, value)
  DiscordEmojiDB[key] = value
  if key == "button" then A.UpdateButton() end
  Refresh()
end

for i, key in ipairs(order) do
  local box = CreateFrame("CheckButton", "DiscordEmojiSetting" .. i, panel, "UICheckButtonTemplate")
  box:SetWidth(24)
  box:SetHeight(24)
  box:SetPoint("TOPLEFT", panel, "TOPLEFT", key == "lft" and 28 or 12, -32 - (i - 1) * 24)
  local text = getglobal(box:GetName() .. "Text")
  text:SetFontObject(GameFontHighlightSmall)
  text:SetText(switches[key])
  box.key = key
  box:SetScript("OnClick", function() Set(this.key, this:GetChecked() and true or false) end)
  if notes[key] then
    box.note = notes[key]
    box:SetScript("OnEnter", function()
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetText(switches[this.key], 1, 1, 1)
      GameTooltip:AddLine(this.note, 0.8, 0.8, 0.8, 1)
      GameTooltip:Show()
    end)
    box:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  boxes[key] = box
end

local slider = CreateFrame("Slider", "DiscordEmojiSizeSlider", panel, "OptionsSliderTemplate")
slider:SetWidth(150)
slider:SetHeight(16)
slider:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -174)
slider:SetMinMaxValues(10, 32)
slider:SetValueStep(1)
DiscordEmojiSizeSliderLow:SetText("10")
DiscordEmojiSizeSliderHigh:SetText("32")
local preview = panel:CreateTexture(nil, "ARTWORK")
preview:SetPoint("CENTER", slider, "RIGHT", 34, 0)
slider:SetScript("OnValueChanged", function()
  local size = math.floor(this:GetValue() + 0.5)
  DiscordEmojiSizeSliderText:SetText("Size in chat: " .. size)
  preview:SetWidth(size)
  preview:SetHeight(size)
  if size ~= A.Get("size") then
    DiscordEmojiDB.size = size
    A.SizeChanged()
  end
end)

local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
hint:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -206)
hint:SetWidth(222)
hint:SetJustifyH("LEFT")
hint:SetText("Turning packs on or off applies to new messages.")

local packTitle = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
packTitle:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -230)
packTitle:SetText("Packs")

for i = 1, packRows do
  local box = CreateFrame("CheckButton", "DiscordEmojiPack" .. i, panel, "UICheckButtonTemplate")
  box:SetWidth(24)
  box:SetHeight(24)
  box:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -PACKS_TOP - (i - 1) * PACK_HEIGHT)
  local text = getglobal(box:GetName() .. "Text")
  text:SetFontObject(GameFontHighlightSmall)
  text:SetWidth(170)
  text:SetHeight(12)
  text:SetJustifyH("LEFT")
  box:SetScript("OnClick", function() SetPack(this.key, this:GetChecked() and true or false) end)
  packBoxes[i] = box
end

panel:SetScript("OnShow", function()
  Refresh()
  slider:SetValue(A.Get("size"))
  local e, pack = A.Sample()
  if e then A.SetTexture(preview, e, pack, e.frames and e.frames[1]) end
  -- On whichever side of the picker has room.
  panel:ClearAllPoints()
  if (DiscordEmojiPicker:GetRight() or 0) + panel:GetWidth() > UIParent:GetRight() then
    panel:SetPoint("TOPRIGHT", DiscordEmojiPicker, "TOPLEFT", 2, 0)
  else
    panel:SetPoint("TOPLEFT", DiscordEmojiPicker, "TOPRIGHT", -2, 0)
  end
end)

function A.ToggleSettings()
  if panel:IsVisible() then panel:Hide() else panel:Show() end
end

-- Commands -------------------------------------------------------------------

local function PackCommand(wanted)
  for _, key in ipairs(A.AllPacks()) do
    local pack = DiscordEmoji[key]
    if wanted ~= "" and (string.lower(key) == wanted or string.lower(pack.name) == wanted) then
      SetPack(key, not A.PackOn(key))
      A.Print(pack.name .. ": " .. (A.PackOn(key) and "on" or "off") .. ". This applies to new messages.")
      return
    end
  end
  A.Print(wanted == "" and "Your packs. /emoji pack <name> turns one on or off." or "No pack has that name. Your packs:")
  for _, key in ipairs(A.AllPacks()) do
    DEFAULT_CHAT_FRAME:AddMessage("  " .. key .. " - " .. DiscordEmoji[key].name .. ", " .. (A.PackOn(key) and "on" or "off"))
  end
end

local function Help()
  A.Print(Status())
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji - open the picker; the gear has these settings too")
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji size <10-32> - size in chat, now " .. A.Get("size"))
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji why - if the reaction bar doesn't appear on a message, says what's in the way")
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji pack <name> - turn a pack on or off; without a name, lists them")
  for _, key in ipairs(order) do
    DEFAULT_CHAT_FRAME:AddMessage("  /emoji " .. key .. " - " .. switches[key] .. ", now " .. (A.Get(key) and "on" or "off"))
  end
end

SLASH_DISCORDEMOJI1 = "/emoji"
SLASH_DISCORDEMOJI2 = "/discordemoji"
SlashCmdList["DISCORDEMOJI"] = function(msg)
  local _, _, cmd, rest = string.find(string.lower(msg or ""), "^%s*(%S*)%s*(.-)%s*$")
  if cmd == "" then
    A.TogglePicker()
  elseif cmd == "size" then
    local size = tonumber(rest)
    if size and size >= 10 and size <= 32 then
      DiscordEmojiDB.size = math.floor(size)
      slider:SetValue(DiscordEmojiDB.size)
      A.SizeChanged()
      A.Print("Emoji in chat are now size " .. DiscordEmojiDB.size .. ".")
    else
      A.Print("Give a size from 10 to 32, like /emoji size 20.")
    end
  elseif cmd == "pack" or cmd == "packs" then
    PackCommand(rest)
  elseif cmd == "why" then
    A.Print("Point at a chat message. Checking in 3 seconds.")
    local timer, at = CreateFrame("Frame"), GetTime() + 3
    timer:SetScript("OnUpdate", function()
      if GetTime() < at then return end
      this:SetScript("OnUpdate", nil)
      A.Explain()
    end)
  elseif switches[cmd] then
    Set(cmd, not A.Get(cmd))
    A.Print(switches[cmd] .. ": " .. (A.Get(cmd) and "on" or "off") .. ".")
  else
    Help()
  end
end

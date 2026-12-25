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
  return count .. " emoji in " .. table.getn(A.PackOrder()) .. " pack(s), using " .. A.sheetSize .. " pixel textures (" ..
    (A.hasVanillaHelpers and "VanillaHelpers found" or "VanillaHelpers not found") .. ")."
end

-- Panel ----------------------------------------------------------------------

local panel = CreateFrame("Frame", "DiscordEmojiSettings", DiscordEmojiPicker)
panel:SetWidth(250)
panel:SetHeight(DiscordEmojiPicker:GetHeight())
panel:SetBackdrop(DiscordEmojiPicker:GetBackdrop())
panel:SetBackdropColor(0.07, 0.07, 0.09, 0.95)
panel:SetBackdropBorderColor(0.5, 0.5, 0.6)
panel:EnableMouse(true)
panel:Hide()

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
title:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -12)
title:SetText("Settings")

local boxes = {}

local function Refresh()
  for key, box in pairs(boxes) do box:SetChecked(A.Get(key)) end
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
  box:SetPoint("TOPLEFT", panel, "TOPLEFT", key == "lft" and 28 or 12, -34 - (i - 1) * 26)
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
slider:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, -190)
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
  if size ~= A.Get("size") then DiscordEmojiDB.size = size end
end)

local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
hint:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -224)
hint:SetWidth(222)
hint:SetJustifyH("LEFT")
hint:SetText("A new size applies to new messages.")

local status = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
status:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 14, 12)
status:SetWidth(222)
status:SetJustifyH("LEFT")

panel:SetScript("OnShow", function()
  Refresh()
  slider:SetValue(A.Get("size"))
  status:SetText(Status())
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

local function Help()
  A.Print(Status())
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji - open the picker; the gear has these settings too")
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji size <10-32> - size in chat, now " .. A.Get("size"))
  DEFAULT_CHAT_FRAME:AddMessage("  /emoji why - if the reaction bar doesn't appear on a message, says what's in the way")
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
      A.Print("New messages will show emoji at size " .. DiscordEmojiDB.size .. ".")
    else
      A.Print("Give a size from 10 to 32, like /emoji size 20.")
    end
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

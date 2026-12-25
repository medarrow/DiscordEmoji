-- While you type ":na", lists emoji whose names match. Tab or a click finishes the name.

local A = DiscordEmojiAddon
local MAX_ROWS = 8

local list = CreateFrame("Frame", "DiscordEmojiSuggest", UIParent)
list:SetFrameStrata("DIALOG")
list:SetWidth(230)
list:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 12, insets = {left = 3, right = 3, top = 3, bottom = 3},
})
list:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
list:SetBackdropBorderColor(0.4, 0.4, 0.5)
list:EnableMouse(true)
list:Hide()

local function Accept(name)
  local text = ChatFrameEditBox:GetText()
  local start = string.find(text, ":[^%s:|]+$")
  if start then ChatFrameEditBox:SetText(string.sub(text, 1, start - 1) .. ":" .. name .. ": ") end
  list:Hide()
end

local rows = {}
for i = 1, MAX_ROWS do
  local row = CreateFrame("Button", nil, list)
  row:SetHeight(20)
  row:SetPoint("TOPLEFT", list, "TOPLEFT", 5, -5 - (i - 1) * 20)
  row:SetPoint("RIGHT", list, "RIGHT", -5, 0)
  row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetWidth(18)
  row.icon:SetHeight(18)
  row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)
  row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.text:SetPoint("RIGHT", row, "RIGHT", -2, 0)
  row.text:SetHeight(12)
  row.text:SetJustifyH("LEFT")
  row:SetScript("OnClick", function() Accept(this.name) end)
  rows[i] = row
end

local function Draw(row)
  local e = row.e
  A.SetTexture(row.icon, e, row.pack, e.frames and e.frames[A.Get("animate") and A.CurrentFrame(e) or 1])
end

local wait = 0
list:SetScript("OnUpdate", function()
  wait = wait - arg1
  if wait > 0 or not A.Get("animate") then return end
  wait = 0.04
  for _, row in ipairs(rows) do
    if row:IsVisible() and row.e.frames then Draw(row) end
  end
end)

-- Names that start with what was typed come first, then names that contain it; shorter first.
local function Matches(typed)
  typed = string.lower(typed)
  local starts, contains, seen = {}, {}, {}
  for _, key in ipairs(A.PackOrder()) do
    local pack = DiscordEmoji[key]
    for name, e in pairs(pack.emoji) do
      if not e.nocommand and not seen[name] then
        local at = string.find(string.lower(name), typed, 1, true)
        if at then
          seen[name] = true
          table.insert(at == 1 and starts or contains, {name = name, e = e, pack = pack})
        end
      end
    end
  end
  local function shorter(a, b)
    local la, lb = string.len(a.name), string.len(b.name)
    if la ~= lb then return la < lb end
    return a.name < b.name
  end
  table.sort(starts, shorter)
  if table.getn(starts) < MAX_ROWS then
    table.sort(contains, shorter)
    for _, m in ipairs(contains) do
      if table.getn(starts) >= MAX_ROWS then break end
      table.insert(starts, m)
    end
  end
  return starts
end

local function Update()
  local typed
  if A.Get("suggest") and ChatFrameEditBox:IsVisible() then
    -- At least two letters, so ":)" and ":D" never open the list.
    _, _, typed = string.find(ChatFrameEditBox:GetText(), ":([%w_][^%s:|]+)$")
  end
  local found = typed and Matches(typed)
  local count = found and math.min(table.getn(found), MAX_ROWS) or 0
  if count == 0 then
    list:Hide()
    return
  end
  for i, row in ipairs(rows) do
    local m = i <= count and found[i]
    if m then
      row.name, row.e, row.pack = m.name, m.e, m.pack
      Draw(row)
      row.text:SetText(":" .. m.name .. ":" .. (i == 1 and "  |cff888888Tab|r" or ""))
      row:Show()
    else
      row:Hide()
    end
  end
  list:SetHeight(count * 20 + 10)
  list:ClearAllPoints()
  if (ChatFrameEditBox:GetBottom() or 0) > 200 then
    list:SetPoint("TOPLEFT", ChatFrameEditBox, "BOTTOMLEFT", 0, 0)
  else
    list:SetPoint("BOTTOMLEFT", ChatFrameEditBox, "TOPLEFT", 0, 0)
  end
  list:Show()
end

-- Hooked at login, after other chat addons have set up the chat box.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
  local changed = ChatFrameEditBox:GetScript("OnTextChanged")
  ChatFrameEditBox:SetScript("OnTextChanged", function()
    if changed then changed() end
    Update()
  end)
  local tab = ChatFrameEditBox:GetScript("OnTabPressed")
  ChatFrameEditBox:SetScript("OnTabPressed", function()
    if list:IsVisible() then
      Accept(rows[1].name)
    elseif tab then
      tab()
    end
  end)
  local hide = ChatFrameEditBox:GetScript("OnHide")
  ChatFrameEditBox:SetScript("OnHide", function()
    if hide then hide() end
    list:Hide()
  end)
end)

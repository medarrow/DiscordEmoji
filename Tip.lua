-- The popup for an emoji in chat: its picture at the pack's own size, its name, its pack and one more line.

local A = DiscordEmojiAddon
local MIN_WIDTH, TEXT_WIDTH = 120, 200

local tip = CreateFrame("Frame", "DiscordEmojiTip", UIParent)
tip:SetFrameStrata("TOOLTIP")
tip:SetClampedToScreen(true)
tip:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16, insets = {left = 4, right = 4, top = 4, bottom = 4},
})
tip:SetBackdropColor(0.07, 0.07, 0.09, 0.95)
tip:SetBackdropBorderColor(0.5, 0.5, 0.6)
tip:Hide()

tip.picture = tip:CreateTexture(nil, "ARTWORK")
tip.picture:SetPoint("TOP", tip, "TOP", 0, -10)

local function Line(font)
  local line = tip:CreateFontString(nil, "ARTWORK", font)
  line:SetJustifyH("CENTER")
  return line
end
local name, from, extra = Line("GameFontHighlight"), Line("GameFontDisableSmall"), Line("GameFontHighlightSmall")

-- Room a line needs, wrapped to a width.
local function Height(line, width)
  local _, size = line:GetFont()
  local rows = 1
  local long = line:GetStringWidth()
  if long > width then rows = math.ceil(long * 1.1 / width) end  -- words don't fill every row
  return rows * (size + 2)
end

local function Draw()
  local e = tip.emoji
  local frame = e.frames and e.frames[A.Get("animate") and A.CurrentFrame(e) or 1]
  A.SetTexture(tip.picture, e, tip.pack, frame)
  return e.px or tip.pack.size
end

function A.ShowTip(emojiName, note)
  local e, pack = A.Find(emojiName)
  tip.emoji, tip.pack = e, pack
  name:SetText(":" .. emojiName .. ":")
  from:SetText(A.PackLabel(pack))
  extra:SetText(note or "")

  local width = math.max(MIN_WIDTH, name:GetStringWidth(), from:GetStringWidth(), math.min(TEXT_WIDTH, extra:GetStringWidth()))
  local y = 10
  if e then
    local px = Draw()
    tip.picture:SetWidth(px)
    tip.picture:SetHeight(px)
    tip.picture:Show()
    width = math.max(width, px)
    y = y + px + 6
  else
    tip.picture:Hide()
  end
  for _, line in ipairs({name, from, extra}) do
    if line:GetText() and line:GetText() ~= "" then
      line:ClearAllPoints()
      local height = Height(line, width + 4)  -- a list of names wraps
      line:SetWidth(width + 4)
      line:SetHeight(height)
      line:SetJustifyV("TOP")
      line:SetPoint("TOP", tip, "TOP", 0, -y)
      line:Show()
      y = y + height + 3
    else
      line:Hide()
    end
  end
  tip:SetWidth(width + 24)
  tip:SetHeight(y + 7)

  local cx, cy = GetCursorPosition()
  local scale = tip:GetEffectiveScale()
  tip:ClearAllPoints()
  tip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", cx / scale + 10, cy / scale + 14)
  tip:Show()
end

function A.HideTip() tip:Hide() end

local wait = 0
tip:SetScript("OnUpdate", function()
  wait = wait - arg1
  if wait > 0 or not (tip.emoji and tip.emoji.frames) then return end
  wait = 0.03
  Draw()
end)

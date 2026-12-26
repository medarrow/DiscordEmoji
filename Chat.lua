-- Turns :name: into pictures in chat windows and speech bubbles, and keeps the animated ones moving.

local A = DiscordEmojiAddon
local find, sub, gsub, format = string.find, string.sub, string.gsub, string.format

local animated = {}  -- picture markup -> its emoji, for animated emoji that have been shown

local function Markup(e, pack, frame)
  local path, w, h, x, y, px = A.Spot(e, pack, frame)
  local size = A.Get("size")
  return format("|T%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d|t", path, size, size, w, h, x, x + px, y, y + px)
end

-- The markup for an emoji, or for each frame of an animated one. Made once, and again if the size changes.
function A.Picture(e, pack)
  local size = A.Get("size")
  if e.markupSize ~= size then
    e.markupSize, e.pack = size, pack
    if e.frames then
      e.markup = {}
      for i, frame in ipairs(e.frames) do
        local m = Markup(e, pack, frame)
        e.markup[i] = m
        animated[m] = e
      end
    else
      e.markup = Markup(e, pack)
    end
  end
  if e.frames then return e.markup[A.Get("animate") and A.CurrentFrame(e) or 1] end
  return e.markup
end

-- Text without links or pictures in it. Also returns whether something animated went in.
-- Each picture is a link, so it can be hovered and clicked (Links.lua), unless bare is set.
local function ReplacePlain(text, bare)
  local out, from, pos, moving = "", 1, 1, false
  while true do
    local a, b, name = find(text, ":([^%s:|]+):", pos)
    if not a then break end
    local e, pack, exact = A.Find(name)
    if e and (string.len(name) < 3 or not find(name, "%D")) then
      -- Short names and numbers (:a:, :100:) turn up in times and lists, so they must stand alone.
      if (a > 1 and find(sub(text, a - 1, a - 1), "%w")) or find(sub(text, b + 1, b + 1), "%w") then e = nil end
    end
    if e then
      local picture = A.Picture(e, pack)
      if not bare then picture = "|Hdemote:" .. exact .. "|h" .. picture .. "|h" end
      out = out .. sub(text, from, a - 1) .. picture
      from, pos = b + 1, b + 1
      if e.frames then moving = true end
    else
      pos = b  -- the closing colon may open the next name
    end
  end
  if from == 1 then return text, false end
  return out .. sub(text, from), moving
end

function A.Replace(text, bare)
  if not A.canDraw or type(text) ~= "string" or not find(text, ":[^%s:|]+:") then return text, false end
  text = gsub(text, "<a?(:[^%s:|]+:)%d+>", "%1")  -- Discord's full code, <:name:id>
  local out, pos, moving = "", 1, false
  while true do
    -- Links hold colons of their own (|Hitem:3864:0:0:0|h[Citrine]|h), so step over them whole.
    local a, _, kind = find(text, "|([HTA])", pos)
    if not a then break end
    local b
    if kind == "H" then
      _, b = find(text, "|h.-|h", a)
    else
      _, b = find(text, kind == "T" and "|t" or "|a", a, true)
    end
    if not b then break end
    local plain, m = ReplacePlain(sub(text, pos, a - 1), bare)
    out = out .. plain .. sub(text, a, b)
    moving = moving or m
    pos = b + 1
  end
  local plain, m = ReplacePlain(sub(text, pos), bare)
  return out .. plain, moving or m
end

local OURS = "^(|T[^:]+\\DiscordEmoji\\Packs\\[^:]+):%d+:%d+(:.+)$"

-- The same text whatever size its emoji are and whichever frame they are on, to recognise a line by.
function A.Still(text)
  if not find(text, "|T", 1, true) then return text end
  return (gsub(text, "|T[^|]+|t", function(markup)
    local e = animated[markup]
    if e then return "<" .. tostring(e) .. ">" end
    return (gsub(markup, OURS, "%1%2"))
  end))
end

-- The same text with its emoji at the size set now.
function A.Resize(text)
  if not find(text, "|T", 1, true) then return text end
  local size = A.Get("size")
  return (gsub(text, "|T[^|]+|t", function(markup)
    local e = animated[markup]
    if e then return A.Picture(e, e.pack) end
    return (gsub(markup, OURS, "%1:" .. size .. ":" .. size .. "%2"))
  end))
end

-- Chat windows ---------------------------------------------------------------

local windows = {}  -- chat frame -> its lines (font strings), if it has shown an animated emoji
A.frames = {}       -- every chat frame we show emoji in

function A.CollectLines(owner)
  local lines = {}
  for _, region in ipairs({owner:GetRegions()}) do
    if region:GetObjectType() == "FontString" then table.insert(lines, region) end
  end
  return lines
end

function A.Watch(frame)
  windows[frame] = A.CollectLines(frame)
end

function A.HookFrame(frame)
  if not frame or frame.DiscordEmojiAddMessage then return end
  frame.DiscordEmojiAddMessage = frame.AddMessage
  A.frames[frame] = true
  frame.AddMessage = function(self, text, a1, a2, a3, a4, a5)
    if A.IsWire(text) then return end
    local shown, moving = A.Replace(text)
    local message, chips
    if type(shown) == "string" then
      local alsoMoving
      message, chips, alsoMoving = A.NoteMessage(text)
      moving = moving or alsoMoving
    end
    if message then
      local count = self:GetNumMessages()
      local last = self:GetMessageInfo(count)
      self:DiscordEmojiAddMessage(shown .. chips, a1, a2, a3, a4, a5)
      A.NoteLine(self, message, chips, count, last)
    else
      self:DiscordEmojiAddMessage(shown, a1, a2, a3, a4, a5)
    end
    if moving then A.Watch(self) end
  end
end

-- The game's own AddMessage, from a frame no addon has hooked: a line put back must not get a second timestamp.
local plainAdd = CreateFrame("ScrollingMessageFrame").AddMessage

-- Change lines already in a chat window. change(text, number) returns the new text, or nil to leave a line alone.
function A.EditLines(frame, change)
  if not frame.GetMessageInfo or not frame.RemoveMessagesByPredicate then return end
  local count = frame:GetNumMessages()
  local new, first = {}, nil
  for i = 1, count do
    local text = frame:GetMessageInfo(i)
    local changed = text and change(text, i)
    if changed and changed ~= text then
      new[i] = changed
      first = first or i
    end
  end
  if not first then return end
  -- Take out the first changed line and everything newer, then put them back.
  local kept = {}
  for i = first, count do
    local text, r, g, b, x1, x2, x3, x4 = frame:GetMessageInfo(i)
    table.insert(kept, {new[i] or text or "", r, g, b, x1, x2, x3, x4})
  end
  local offset, n = frame:GetScrollOffset(), 0
  frame:RemoveMessagesByPredicate(function()
    n = n + 1
    return n >= first
  end)
  for _, m in ipairs(kept) do plainAdd(frame, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8]) end
  frame:SetScrollOffset(offset)
end

-- Redraw what is already in chat at a new size. Waits a moment, as the slider sends many sizes in a row.
local resizeAt
function A.SizeChanged() resizeAt = GetTime() + 0.15 end

local function ResizeChat()
  for frame in pairs(A.frames) do A.EditLines(frame, A.Resize) end
end

-- Hooked now. Chat addons may be hooked before or after us (pfUI can be either), so the text can still change on its way in.
for i = 1, NUM_CHAT_WINDOWS do A.HookFrame(getglobal("ChatFrame" .. i)) end

local function NextFrame(markup)
  local e = animated[markup]
  return e and e.markup[A.CurrentFrame(e)]
end

-- Returns whether the line has anything animated.
local function AnimateLine(line)
  local text = line:GetText()
  if not text or not find(text, "|T", 1, true) then return end
  local moving
  local new = gsub(text, "|T[^|]+|t", function(markup)
    local now = NextFrame(markup)
    if now then moving = true end
    return now or markup
  end)
  if new ~= text then line:SetText(new) end
  return moving
end

-- Speech bubbles -------------------------------------------------------------

local bubblesUntil = 0
local hasBubbles = C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles

-- The game's own text is on the bubble itself. pfUI and others hide it and show a copy on a frame of their own inside.
local function UpdateBubble(frame, depth)
  for _, line in ipairs(A.CollectLines(frame)) do
    local text = line:GetText()
    if text then
      local shown = A.Replace(text, true)
      if shown ~= text then line:SetText(shown) end
      if A.Get("animate") then AnimateLine(line) end
    end
  end
  if depth == 0 then return end
  for _, child in ipairs({frame:GetChildren()}) do UpdateBubble(child, depth - 1) end
end

local function UpdateBubbles()
  for _, bubble in ipairs(C_ChatBubbles.GetAllChatBubbles()) do UpdateBubble(bubble, 3) end
end

-- Ticker ---------------------------------------------------------------------

local ticker = CreateFrame("Frame")
local wait, resync = 0, 0
ticker:SetScript("OnUpdate", function()
  wait = wait - arg1
  if wait > 0 then return end
  wait = 0.04
  if resizeAt and GetTime() >= resizeAt then
    resizeAt = nil
    ResizeChat()
  end
  if GetTime() < bubblesUntil then UpdateBubbles() end
  if not next(windows) or not A.Get("animate") then return end
  resync = resync + 1
  local recollect = resync >= 50  -- a resized window gets new lines
  if recollect then resync = 0 end
  for frame, lines in pairs(windows) do
    if frame:IsVisible() then
      if recollect then
        lines = A.CollectLines(frame)
        windows[frame] = lines
      end
      for _, line in ipairs(lines) do
        if line:IsVisible() then AnimateLine(line) end
      end
    end
  end
end)

-- WIM makes its whisper windows as they are needed, and calls WIM_SetWindowProps on each before its first message.
local function HookWIM()
  if not WIM_Windows or not WIM_SetWindowProps then return end
  local function Hook(window)
    local box = window and window:GetName() and getglobal(window:GetName() .. "ScrollingMessageFrame")
    if box then
      A.HookFrame(box)
      A.HookLinks(box)
    end
  end
  for _, info in pairs(WIM_Windows) do Hook(getglobal(info.frame)) end
  local props = WIM_SetWindowProps
  WIM_SetWindowProps = function(window)
    props(window)
    Hook(window)
  end
end

ticker:RegisterEvent("PLAYER_LOGIN")
if hasBubbles and A.canDraw then
  for _, event in ipairs({"SAY", "YELL", "PARTY", "MONSTER_SAY", "MONSTER_YELL"}) do
    ticker:RegisterEvent("CHAT_MSG_" .. event)
  end
end
ticker:SetScript("OnEvent", function()
  if event ~= "PLAYER_LOGIN" then
    if find(arg1 or "", ":[^%s:|]+:") then bubblesUntil = GetTime() + 15 end
    return
  end
  HookWIM()
  if not A.canDraw then
    A.Print("ClassicAPI isn't loaded, so emoji show as plain :names:. Get it from github.com/brues-code/ClassicAPI.")
  end
end)

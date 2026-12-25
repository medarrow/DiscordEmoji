-- Reactions, like Discord's: hover a chat message and pick an emoji; everyone with the addon sees it under that message.
--
-- Messages have no shared ID in this client, so both sides work one out from the sender and the text. If someone says
-- exactly the same thing twice, a reaction goes to the newest one.
--
-- What is sent: "+,<message ID>,<emoji name>" to add and "-,..." to remove. Never the message itself.
--   guild, officer             hidden guild addon message
--   party, raid, battleground  hidden addon message to that group
--   whisper                    Turtle's private addon whisper, to that person only
--   anything else              "DEmoji,+,..." in the LFT channel, which other Turtle addons use the same way

local A = DiscordEmojiAddon
local find, sub, gsub, format, byte, mod = string.find, string.sub, string.gsub, string.format, string.byte, math.mod

local PREFIX = "DEmoji"
local CHANNEL = "LFT"
local WHISPER = "TW_CHAT_MSG_WHISPER"
local MAX_MESSAGES = 300
local MAX_EMOJI = 20          -- different emoji on one message, as on Discord
local FLOOD, FLOOD_TIME = 20, 10  -- reactions taken from one player in this many seconds

local ROUTES = {
  CHAT_MSG_GUILD = "GUILD", CHAT_MSG_OFFICER = "GUILD",
  CHAT_MSG_PARTY = "PARTY",
  CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID", CHAT_MSG_RAID_WARNING = "RAID",
  CHAT_MSG_BATTLEGROUND = "BATTLEGROUND", CHAT_MSG_BATTLEGROUND_LEADER = "BATTLEGROUND",
  CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_WHISPER_INFORM = "WHISPER",
  CHAT_MSG_SAY = "LFT", CHAT_MSG_YELL = "LFT", CHAT_MSG_EMOTE = "LFT", CHAT_MSG_CHANNEL = "LFT",
}

local me = UnitName("player")
local messages = {}   -- oldest first
local byHash = {}     -- ID -> newest message with it
local byNumber = {}   -- our own number, used in links -> message
local lines = {}      -- text as a chat window has it -> {message, text without reactions}
local counter = 0
local dirty = {}      -- messages whose lines need redrawing

-- ClassicAPI can take lines out of a chat window, which is how a shown message gets its reactions.
local canEdit = A.canDraw and ChatFrame1 and ChatFrame1.GetMessageInfo and ChatFrame1.RemoveMessagesByPredicate

local function Enabled() return canEdit and A.Get("react") end

local function Hash(author, text)
  local h = 5381
  local s = author .. "\n" .. text
  for i = 1, string.len(s) do h = mod(h * 131 + byte(s, i), 2147483629) end
  return format("%08x", h)
end

local function Forget(message)
  if byHash[message.hash] == message then byHash[message.hash] = nil end
  byNumber[message.number] = nil
  for key in pairs(message.keys) do
    if lines[key] and lines[key].message == message then lines[key] = nil end
  end
end

-- The message being shown right now, if it's one people can react to.
local latest
local function CurrentMessage(shown)
  local ev, text, author, line = event, arg1, arg2, arg11
  if GetCurrentChatEvent then
    local _
    ev, text, author, _, _, _, _, _, _, _, _, line = GetCurrentChatEvent()
  end
  local route = ev and ROUTES[ev]
  if not route or type(text) ~= "string" or text == "" or not author or author == "" then return end
  -- Addons may print lines of their own while a message comes in.
  if not find(shown, text, 1, true) and not find(shown, author, 1, true) then return end

  local peer
  if route == "WHISPER" then peer = author end
  if ev == "CHAT_MSG_WHISPER_INFORM" then author = me end
  -- Each chat window shows the same message in turn.
  local when = line or GetTime()
  if latest and latest.when == when and latest.author == author and latest.text == text then return latest end

  counter = counter + 1
  latest = {
    number = counter, when = when, author = author, text = text, route = route, peer = peer,
    hash = Hash(author, text), reactions = {}, keys = {}, frames = {},
  }
  table.insert(messages, latest)
  byHash[latest.hash], byNumber[counter] = latest, latest
  if table.getn(messages) > MAX_MESSAGES then Forget(table.remove(messages, 1)) end
  return latest
end

-- Showing --------------------------------------------------------------------

local function Mine(reaction)
  for _, who in ipairs(reaction.who) do
    if who == me then return true end
  end
end

-- "  (heart) 2  (joy) 1", each one a link: click to add or take back your own.
local function Chips(message)
  local out, moving = "", false
  for _, r in ipairs(message.reactions) do
    local e, pack = A.Find(r.name)
    local picture = e and A.Picture(e, pack) or (":" .. r.name .. ":")  -- a pack we don't have
    if e and e.frames then moving = true end
    out = out .. format("  |cff%s|Hdereact:%d:%s|h%s %d|h|r", Mine(r) and "8ea1ff" or "b0b0b0",
      message.number, r.name, picture, table.getn(r.who))
  end
  return out, moving
end

local function Remember(message, shown, base)
  local key = A.Still(shown)
  message.keys[key] = true
  lines[key] = {message = message, base = base}
end

-- Chat.lua calls this for every line on its way into a chat window. Returns the message, its reactions as text,
-- and whether any of them is animated.
function A.NoteMessage(original)
  local message = Enabled() and CurrentMessage(original)
  if message then return message, Chips(message) end
end

-- Then this once the line is in, with how many lines there were before and the last one of them. Other addons may have
-- added a timestamp or colours after us, so what counts is the text the window ended up with.
function A.NoteLine(frame, message, chips, countBefore, lastBefore)
  local count = frame:GetNumMessages()
  local text = frame:GetMessageInfo(count)
  if not text then return end
  if count == countBefore and text == lastBefore then  -- a filter dropped it, unless it repeats the line before
    local line = lines[A.Still(text)]
    if not line or line.message.hash ~= message.hash then return end
  end
  local base = text
  if chips ~= "" then
    local from = string.len(text) - string.len(chips)
    if sub(text, from + 1) ~= chips then return end
    base = sub(text, 1, from)
  end
  message.frames[frame] = true
  Remember(message, text, base)
end

-- Our own lines in LFT are for addons, not for reading.
function A.IsWire(text)
  return type(text) == "string" and event == "CHAT_MSG_CHANNEL" and type(arg1) == "string" and
    sub(arg1, 1, 7) == PREFIX .. "," and find(text, arg1, 1, true)
end

-- Redraw a message with its reactions.
local function Redraw(frame, message)
  local at, base
  for i = frame:GetNumMessages(), 1, -1 do
    local text = frame:GetMessageInfo(i)
    local line = text and lines[A.Still(text)]
    if line and line.message == message then
      at, base = i, line.base
      break
    end
  end
  if not at then
    message.frames[frame] = nil  -- scrolled out of the window's memory
    return
  end
  local chips, moving = Chips(message)
  local text = A.Resize(base) .. chips
  Remember(message, text, base)
  A.EditLines(frame, function(_, i) return i == at and text end)
  if moving then A.Watch(frame) end
end

-- Changing -------------------------------------------------------------------

local function Change(message, who, op, name)
  local reaction, at
  for i, r in ipairs(message.reactions) do
    if r.name == name then reaction, at = r, i end
  end
  local position
  if reaction then
    for i, n in ipairs(reaction.who) do
      if n == who then position = i end
    end
  end
  if op == "+" then
    if position then return end
    if not reaction then
      if table.getn(message.reactions) >= MAX_EMOJI then return end
      reaction = {name = name, who = {}}
      table.insert(message.reactions, reaction)
    end
    table.insert(reaction.who, who)
  else
    if not position then return end
    table.remove(reaction.who, position)
    if table.getn(reaction.who) == 0 then table.remove(message.reactions, at) end
  end
  dirty[message] = true
  return true
end

-- Sending --------------------------------------------------------------------

local queue = {}  -- LFT lines waiting: one a second, so clicking around can't spam the channel

local function Channel()
  local id = GetChannelName(CHANNEL)
  return id and id > 0 and id
end

local function Send(message, op, name)
  local body = op .. "," .. message.hash .. "," .. name
  if message.route == "WHISPER" then
    SendAddonMessage(WHISPER .. "<" .. message.peer .. ">", PREFIX .. "," .. body, "GUILD")
  elseif message.route == "LFT" then
    local undo = (op == "+" and "-" or "+") .. sub(body, 2)
    for i, waiting in ipairs(queue) do
      if waiting == undo then  -- changed their mind before it went out
        table.remove(queue, i)
        return
      end
    end
    table.insert(queue, body)
  else
    SendAddonMessage(PREFIX, body, message.route)
  end
end

-- Add your reaction, or take it back if it's already there.
function A.React(message, name)
  if message.route == "LFT" and not (A.Get("lft") and Channel()) then
    if A.Get("lft") then
      JoinChannelByName(CHANNEL)
      A.Print("Joining the LFT channel, which carries reactions to public messages. Try again in a moment.")
    else
      A.Print("Reactions to public messages are off. /emoji lft turns them on.")
    end
    return
  end
  local op = "+"
  for _, r in ipairs(message.reactions) do
    if r.name == name and Mine(r) then op = "-" end
  end
  if not Change(message, me, op, name) then return end
  Send(message, op, name)
  if op == "+" then
    local used = DiscordEmojiDB.used or {}
    DiscordEmojiDB.used = used
    used[name] = (used[name] or 0) + 1
  end
end

-- The three emoji you react with most, topped up with common ones.
function A.Favorites()
  local list, has = {}, {}
  local used = DiscordEmojiDB.used or {}
  for name in pairs(used) do
    if A.Find(name) then table.insert(list, name) end  -- its pack may be gone or off
  end
  table.sort(list, function(a, b)
    if used[a] ~= used[b] then return used[a] > used[b] end
    return a < b
  end)
  while list[4] do table.remove(list) end
  for _, name in ipairs(list) do has[name] = true end
  for _, name in ipairs({"thumbsup", "heart", "joy"}) do
    if not list[3] and not has[name] and A.Find(name) then
      table.insert(list, name)
      has[name] = true
    end
  end
  local first = DiscordEmoji[A.PackOrder()[1]]
  if not list[3] and first then  -- the official pack is off or missing
    local names = {}
    for name, e in pairs(first.emoji) do
      if not e.nocommand and not has[name] then table.insert(names, name) end
    end
    table.sort(names)
    while not list[3] and names[1] do table.insert(list, table.remove(names, 1)) end
  end
  return list
end

-- Receiving ------------------------------------------------------------------

local senders = {}

local function Flooding(who)
  local now = GetTime()
  local s = senders[who]
  if not s or now - s.start > FLOOD_TIME then
    s = {start = now, count = 0}
    senders[who] = s
  end
  s.count = s.count + 1
  return s.count > FLOOD
end

local function Ignored(who)
  for i = 1, GetNumIgnores() do
    if GetIgnoreName(i) == who then return true end
  end
end

-- route: how it arrived. It has to be the way the message itself would have sent it.
local function Receive(body, who, route)
  if not who or who == "" or who == me then return end  -- our own are already shown
  local _, _, op, hash, name = find(body, "^([+-]),(%x+),([%w_~\128-\255-]+)$")
  if not op or string.len(name) > 64 then return end
  local message = byHash[hash]
  if not message or message.route ~= route then return end
  if route == "WHISPER" and message.peer ~= who then return end
  if Flooding(who) or Ignored(who) then return end
  Change(message, who, op, name)
end

local function OnEvent()
  if not Enabled() then return end
  if event == "CHAT_MSG_CHANNEL" then
    if type(arg1) == "string" and sub(arg1, 1, 7) == PREFIX .. "," and A.Get("lft") and
      string.upper(arg9 or "") == CHANNEL then
      Receive(sub(arg1, 8), arg2, "LFT")
    end
  elseif event == "CHAT_MSG_ADDON" then
    if arg1 == PREFIX then
      Receive(arg2 or "", arg4, arg3)
    elseif arg1 == WHISPER and type(arg2) == "string" and sub(arg2, 1, 7) == PREFIX .. "," then
      Receive(sub(arg2, 8), arg4, "WHISPER")
    end
  end
end

-- The bar that appears on the message under the mouse --------------------------

local bar = CreateFrame("Frame", "DiscordEmojiReactBar", UIParent)
bar:SetFrameStrata("FULLSCREEN_DIALOG")  -- over whisper windows (WIM), which are on DIALOG
bar:SetClampedToScreen(true)
bar:SetWidth(4 * 20 + 6)
bar:SetHeight(24)
bar:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 8, insets = {left = 2, right = 2, top = 2, bottom = 2},
})
bar:SetBackdropColor(0.1, 0.1, 0.13, 0.95)
bar:SetBackdropBorderColor(0.4, 0.4, 0.5)
bar:EnableMouse(true)
bar:Hide()
bar.buttons = {}
for i = 1, 4 do
  local b = CreateFrame("Button", nil, bar)
  b:SetWidth(20)
  b:SetHeight(20)
  b:SetPoint("LEFT", bar, "LEFT", 3 + (i - 1) * 20, 0)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  if i < 4 then
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetWidth(16)
    b.icon:SetHeight(16)
    b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  else
    local plus = b:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    plus:SetPoint("CENTER", b, "CENTER", 0, 0)
    plus:SetText("+")
  end
  b:SetScript("OnClick", function()
    local message = bar.message
    bar.pinned = nil
    bar:Hide()
    if this.name then A.React(message, this.name) else A.OpenPicker(message) end
  end)
  b:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_TOP")
    GameTooltip:SetText(this.name and (":" .. this.name .. ":") or "Add a reaction", 1, 1, 1)
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  bar.buttons[i] = b
end

local function Under(region, x, y)
  local left, right, top, bottom = region:GetLeft(), region:GetRight(), region:GetTop(), region:GetBottom()
  return left and right and top and bottom and x >= left and x <= right and y >= bottom and y <= top
end

local function Fill()
  for i, name in ipairs(A.Favorites()) do
    local b = bar.buttons[i]
    local e, pack = A.Find(name)
    b.name = name
    if e then
      A.SetTexture(b.icon, e, pack, e.frames and e.frames[1])
      b:Show()
    else
      b:Hide()
    end
  end
end

local function ShowBar(frame, line, message)
  if bar.message ~= message or not bar:IsVisible() then Fill() end
  bar.message = message
  bar:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
  bar:ClearAllPoints()
  bar:SetPoint("RIGHT", frame, "BOTTOMRIGHT", 0, (line:GetTop() + line:GetBottom()) / 2 - frame:GetBottom())
  bar:Show()
end

local STRATA = {BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8}

-- Whether another window lies over a chat window, going by what the mouse is on. Chat windows may let the mouse
-- through, and addons lay unseen frames around them or over the whole screen, so only a window on a higher layer counts.
local function Covered(frame, focus)
  if not focus or focus == WorldFrame or focus == UIParent then return false end
  local f = focus
  while f and f ~= UIParent do  -- something inside the chat window
    if f == frame then return false end
    f = f:GetParent()
  end
  f = frame:GetParent()
  while f and f ~= UIParent do  -- what the chat window is inside
    if f == focus then return false end
    f = f:GetParent()
  end
  if (STRATA[focus:GetFrameStrata()] or 0) <= (STRATA[frame:GetFrameStrata()] or 0) then return false end
  local s, screen = focus:GetEffectiveScale(), UIParent:GetEffectiveScale()
  return (focus:GetWidth() or 0) * s < UIParent:GetWidth() * screen * 0.9 or
    (focus:GetHeight() or 0) * s < UIParent:GetHeight() * screen * 0.9
end

-- The line of a chat window under the mouse, and its message if we know it.
local function LineAt(frame, x, y)
  local s = frame:GetEffectiveScale()
  x, y = x / s, y / s
  if not Under(frame, x, y) then return end
  for _, line in ipairs(A.CollectLines(frame)) do
    if line:IsVisible() and Under(line, x, y) then
      local text = line:GetText()
      if text and text ~= "" then
        local known = lines[A.Still(text)]
        return line, known and known.message
      end
    end
  end
end

local function UpdateBar()
  local x, y = GetCursorPosition()
  if bar:IsVisible() then
    local s = bar:GetEffectiveScale()
    if Under(bar, x / s, y / s) then
      bar.pinned = bar.pinned and GetTime() + 1.5
      return
    end
    -- Opened from the menu: stays a moment, so there's time to get to it.
    if bar.pinned and GetTime() < bar.pinned then return end
  end
  bar.pinned = nil
  local focus = GetMouseFocus()
  for frame in pairs(A.frames) do
    if frame:IsVisible() and not Covered(frame, focus) then
      local line, message = LineAt(frame, x, y)
      if message then
        ShowBar(frame, line, message)
        return
      end
    end
  end
  bar:Hide()
end

-- Open the bar at the mouse.
function A.OpenBar(message)
  Fill()
  bar.message = message
  bar.pinned = GetTime() + 4
  bar:SetScale(1)
  local x, y = GetCursorPosition()
  local s = bar:GetEffectiveScale()
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s - 12, y / s - 12)
  bar:Show()
end

-- "React" in the right-click menu of a player's name in chat ---------------------

local MENU = "DISCORDEMOJI_REACT"
local clicked, menuMessage

-- The message whose player name was just right-clicked.
function A.ClickedMessage(link)
  if not Enabled() then return end
  local _, _, who = find(link, "^player:([^:]+)")
  local x, y = GetCursorPosition()
  local function Try(frame)
    local _, message = LineAt(frame, x, y)
    if message and (message.author == who or message.peer == who) then return message end
  end
  if this and A.frames[this] then return Try(this) end
  for frame in pairs(A.frames) do
    local message = frame:IsVisible() and Try(frame)
    if message then return message end
  end
end

-- Calls the game's own handler for a right-clicked name, with React in the menu it opens.
function A.WithMenu(message, call, link, text, button)
  clicked = message
  call(link, text, button)
  clicked = nil
end

local function HookMenu()
  UnitPopupButtons[MENU] = {text = "React", dist = 0}
  table.insert(UnitPopupMenus["FRIEND"], 2, MENU)  -- under Whisper

  -- The same menu opens from the friends and guild lists, where there is no message.
  local hide = UnitPopup_HideButtons
  UnitPopup_HideButtons = function()
    hide()
    local menu = getglobal(UIDROPDOWNMENU_INIT_MENU)
    if not menu or menu.which ~= "FRIEND" then return end
    menuMessage = clicked
    for i, value in ipairs(UnitPopupMenus["FRIEND"]) do
      if value == MENU then UnitPopupShown[UIDROPDOWNMENU_MENU_LEVEL][i] = clicked and 1 or 0 end
    end
  end

  local click = UnitPopup_OnClick
  UnitPopup_OnClick = function()
    local chosen = this.value == MENU
    click()
    if chosen and menuMessage then A.OpenBar(menuMessage) end
  end
end

-- /emoji why: what the bar sees under the mouse, for when it doesn't appear.
function A.Explain()
  local out = function(text) DEFAULT_CHAT_FRAME:AddMessage("  " .. text) end
  local function Name(f) return f and ((f.GetName and f:GetName()) or "a frame with no name") or "nothing" end
  local x, y = GetCursorPosition()
  local focus = GetMouseFocus()
  A.Print("under the mouse: " .. Name(focus) .. (focus and focus.GetFrameStrata and (", layer " .. (focus:GetFrameStrata() or "?")) or ""))
  if not canEdit then return out("ClassicAPI is missing or too old for reactions.") end
  if not Enabled() then return out("Reactions are off.") end
  out(table.getn(messages) .. " messages can be reacted to.")
  local any
  for frame in pairs(A.frames) do
    local s = frame:GetEffectiveScale()
    if frame:IsVisible() and Under(frame, x / s, y / s) then
      any = true
      local line, message = LineAt(frame, x, y)
      out(Name(frame) .. ", layer " .. (frame:GetFrameStrata() or "?") .. ": " .. (Covered(frame, focus) and "covered by another window" or "not covered") ..
        ", " .. (not line and "no line under the mouse" or message and ("message from " .. message.author) or
        ("this line isn't a known message: " .. gsub(sub(line:GetText(), 1, 120), "|", "||"))))
    end
  end
  if not any then out("No chat window of ours is there.") end
end

-- Links ----------------------------------------------------------------------

local function FromLink(data)
  local _, _, number, name = find(data, "^(%d+):(.+)$")
  return number and byNumber[tonumber(number)], name
end

A.links.dereact = {
  enter = function(data)
    local message, name = FromLink(data)
    if not name then return end
    local who
    for _, r in ipairs(message and message.reactions or {}) do
      if r.name == name then who = table.concat(r.who, ", ") end
    end
    A.ShowTip(name, who)
  end,
  click = function(data)
    local message, name = FromLink(data)
    if message and Enabled() then A.React(message, name) end
  end,
}

-- Start ----------------------------------------------------------------------

local driver = CreateFrame("Frame")
local sendWait, tick, joinAt = 0, 0, nil

local function OnUpdate()
  sendWait = sendWait - arg1
  tick = tick - arg1
  if tick > 0 then return end
  tick = 0.1
  if joinAt and GetTime() > joinAt then
    joinAt = nil
    if A.Get("lft") and not Channel() then JoinChannelByName(CHANNEL) end
  end
  if not Enabled() then
    bar:Hide()
    return
  end
  for message in pairs(dirty) do
    dirty[message] = nil
    for frame in pairs(message.frames) do Redraw(frame, message) end
  end
  if queue[1] and sendWait <= 0 and Channel() then
    sendWait = 1
    SendChatMessage(PREFIX .. "," .. table.remove(queue, 1), "CHANNEL", nil, Channel())
  end
  UpdateBar()
end

driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function()
  if event ~= "PLAYER_LOGIN" then return OnEvent() end
  if not canEdit then return end
  me = UnitName("player")
  HookMenu()
  joinAt = GetTime() + 20  -- after the usual channels, so theirs keep their numbers
  driver:RegisterEvent("CHAT_MSG_ADDON")
  driver:RegisterEvent("CHAT_MSG_CHANNEL")
  driver:SetScript("OnUpdate", OnUpdate)
end)

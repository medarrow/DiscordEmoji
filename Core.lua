-- Packs, names and pictures.
-- The pack files (Packs\index_*.lua) fill the global DiscordEmoji; everything else lives in DiscordEmojiAddon.

DiscordEmojiAddon = {}
local A = DiscordEmojiAddon

A.defaults = {
  size = 18,       -- in chat, where the text is 14
  animate = true,
  suggest = true,  -- list of matches while typing
  button = true,   -- picker button in the chat box
  react = true,    -- reactions on messages
  lft = true,      -- send and take reactions to public messages through the LFT channel
}
DiscordEmojiDB = DiscordEmojiDB or {}

function A.Get(key)
  if DiscordEmojiDB[key] == nil then return A.defaults[key] end
  return DiscordEmojiDB[key]
end

function A.Print(text)
  DEFAULT_CHAT_FRAME:AddMessage("|cff7289daDiscord Emoji:|r " .. text)
end

-- ClassicAPI draws |T...|t pictures inside text; the stock client can't.
A.canDraw = CLASSIC_API_VERSION ~= nil

-- VanillaHelpers raises the client's largest texture from 512 to 1024.
A.hasVanillaHelpers = SetUnitBlip ~= nil and RemapDisplayID ~= nil
A.sheetSize = A.hasVanillaHelpers and 1024 or 512

-- Every installed pack's key: server packs first by name, the official emoji last.
function A.AllPacks()
  if A.all then return A.all end
  A.all = {}
  for key in pairs(DiscordEmoji or {}) do table.insert(A.all, key) end
  table.sort(A.all, function(a, b)
    if (a == "discord") ~= (b == "discord") then return b == "discord" end
    return string.lower(a) < string.lower(b)
  end)
  return A.all
end

-- Packs are on unless turned off, so a new one works straight away.
function A.PackOn(key)
  return not (DiscordEmojiDB.packsOff and DiscordEmojiDB.packsOff[key])
end

function A.SetPack(key, on)
  DiscordEmojiDB.packsOff = DiscordEmojiDB.packsOff or {}
  DiscordEmojiDB.packsOff[key] = not on or nil
  A.order = nil
  A.PacksChanged()
end

-- The packs that are on, in the same order. A server emote wins if names clash.
function A.PackOrder()
  if A.order then return A.order end
  A.order, A.lower = {}, {}
  for _, key in ipairs(A.AllPacks()) do
    if A.PackOn(key) then table.insert(A.order, key) end
  end
  for _, key in ipairs(A.order) do
    if key ~= "discord" then  -- official names are all lower case already
      for name in pairs(DiscordEmoji[key].emoji) do
        local l = string.lower(name)
        if not A.lower[l] then A.lower[l] = name end
      end
    end
  end
  return A.order
end

-- Returns the emoji, its pack and its exact name. Capitals only matter when two names differ by nothing else.
function A.Find(name)
  local order = A.PackOrder()
  for _, key in ipairs(order) do
    local e = DiscordEmoji[key].emoji[name]
    if e then return e, DiscordEmoji[key], name end
  end
  local l = string.lower(name)
  local other = A.lower[l] or l
  if other ~= name then
    for _, key in ipairs(order) do
      local e = DiscordEmoji[key].emoji[other]
      if e then return e, DiscordEmoji[key], other end
    end
  end
end

-- Where a picture is: texture path, texture width and height, x, y, and its width.
function A.Spot(e, pack, frame)
  local sheets = pack.layouts[A.sheetSize]
  local perRow = math.floor(A.sheetSize / pack.step)
  local cell = (frame or e).cell
  local onSheet = math.mod(cell, perRow * perRow)
  local sheet = sheets[math.floor(cell / (perRow * perRow)) + 1]
  local x = math.mod(onSheet, perRow) * pack.step + pack.gap
  local y = math.floor(onSheet / perRow) * pack.step + pack.gap
  return pack.path .. sheet[1], sheet[2], sheet[3], x, y, e.px or pack.size
end

function A.SetTexture(texture, e, pack, frame)
  local path, w, h, x, y, px = A.Spot(e, pack, frame)
  if texture.emojiPath ~= path then
    texture:SetTexture(path)
    texture.emojiPath = path
  end
  texture:SetTexCoord(x / w, (x + px) / w, y / h, (y + px) / h)
end

-- The frame an animated emoji is on now. Every copy of an emoji moves together.
function A.CurrentFrame(e)
  local now = GetTime()
  if e.at ~= now then
    e.at = now
    local ms = math.mod(now * 1000, e.duration)
    local n = 1
    while e.frames[n + 1] and ms >= e.frames[n].ms do
      ms = ms - e.frames[n].ms
      n = n + 1
    end
    e.now = n
  end
  return e.now
end

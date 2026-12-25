-- Links in chat: hovering or clicking an emoji or a reaction.

local A = DiscordEmojiAddon
local find = string.find

-- Link type -> {enter = function(data), click = function(data)}. A link reads |Htype:data|h.
A.links = {}

local function Handler(link)
  local _, _, kind, data = string.find(link or "", "^(%a+):(.*)$")
  if kind and A.links[kind] then return A.links[kind], data end
end

function A.PackLabel(pack)
  if not pack then return "Not in your packs, or its pack is off" end
  return pack.server and ("Discord server: " .. pack.name) or pack.name
end

-- Put an emoji in the chat box, opening it if needed.
function A.Insert(name)
  if not ChatFrameEditBox:IsVisible() then ChatFrame_OpenChat("") end
  ChatFrameEditBox:Insert(":" .. name .. ": ")
end

A.links.demote = {
  enter = function(name)
    A.ShowTip(name, "|cff80cc80Click to use it|r")
  end,
  click = A.Insert,
}

function A.HookLinks(frame)
  if not A.canDraw or frame.DiscordEmojiLinks then return end
  frame.DiscordEmojiLinks = true
  local enter, leave = frame:GetScript("OnHyperlinkEnter"), frame:GetScript("OnHyperlinkLeave")
  local ours
  frame:SetScript("OnHyperlinkEnter", function()
    local handler, data = Handler(arg1)
    if handler then
      ours = true
      handler.enter(data)
    elseif enter then
      enter()
    end
  end)
  frame:SetScript("OnHyperlinkLeave", function()
    if ours then
      ours = nil
      A.HideTip()
    elseif leave then
      leave()
    end
  end)
end

-- Hooked at login, after other chat addons have set up theirs.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
  if not A.canDraw then return end
  for frame in pairs(A.frames) do A.HookLinks(frame) end
  local original = SetItemRef
  SetItemRef = function(link, text, button)
    local handler, data = Handler(link)
    if not handler then
      local message = button == "RightButton" and find(link or "", "^player:") and A.ClickedMessage(link)
      return A.WithMenu(message, original, link, text, button)
    end
    handler.click(data)
  end
end)

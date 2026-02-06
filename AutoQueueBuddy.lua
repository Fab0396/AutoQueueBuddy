local ADDON_NAME = ...

AutoQueueBuddyDB = AutoQueueBuddyDB or {}

local TEX_READY    = "Interface\\RAIDFRAME\\ReadyCheck-Ready"    -- green
local TEX_NOTREADY = "Interface\\RAIDFRAME\\ReadyCheck-NotReady" -- red

local defaults = {
  enabled = true,
  autoAcceptRoleCheck = true,
  autoAcceptReadyCheck = true,
  onlyWhenNotLeader = true,
  minimap = { hide = false, angle = 220, radius = 80 },
}

local function CopyDefaults(src, dst)
  if type(dst) ~= "table" then dst = {} end
  for k, v in pairs(src) do
    if type(v) == "table" then
      dst[k] = CopyDefaults(v, dst[k])
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
  return dst
end

local function EnsureDB()
  AutoQueueBuddyDB = CopyDefaults(defaults, AutoQueueBuddyDB or {})
  AutoQueueBuddyDB.minimap = CopyDefaults(defaults.minimap, AutoQueueBuddyDB.minimap or {})
end

local function Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99AutoQueueBuddy|r: " .. tostring(msg))
end

-- =========================
-- Minimap button
-- =========================
local MinimapButton

local function UpdateMinimapButtonVisual()
  if not MinimapButton then return end
  local enabled = not not AutoQueueBuddyDB.enabled
  MinimapButton.icon:SetTexture(enabled and TEX_READY or TEX_NOTREADY)

  if AutoQueueBuddyDB.minimap.hide then
    MinimapButton:Hide()
  else
    MinimapButton:Show()
  end
end

local function UpdateMinimapButtonPosition()
  if not MinimapButton or not Minimap then return end
  local mm = AutoQueueBuddyDB.minimap
  local a = math.rad(mm.angle or 220)
  local r = mm.radius or 80
  local x = math.cos(a) * r
  local y = math.sin(a) * r
  MinimapButton:ClearAllPoints()
  MinimapButton:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function ToggleEnabled()
  AutoQueueBuddyDB.enabled = not AutoQueueBuddyDB.enabled
  UpdateMinimapButtonVisual()
  Print(("AutoQueue is now %s"):format(AutoQueueBuddyDB.enabled and "ON" or "OFF"))
end

local function CreateMinimapButton()
  if MinimapButton or not Minimap then return end

  MinimapButton = CreateFrame("Button", "AutoQueueBuddyMinimapButton", Minimap)
  MinimapButton:SetSize(32, 32)
  MinimapButton:RegisterForClicks("LeftButtonUp")
  MinimapButton:RegisterForDrag("LeftButton")

  local icon = MinimapButton:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  MinimapButton.icon = icon

  local hl = MinimapButton:CreateTexture(nil, "HIGHLIGHT")
  hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  hl:SetBlendMode("ADD")
  hl:SetAllPoints()

  MinimapButton:SetScript("OnEnter", function()
    GameTooltip:SetOwner(MinimapButton, "ANCHOR_LEFT")
    GameTooltip:AddLine("AutoQueueBuddy", 1, 1, 1)
    GameTooltip:AddLine("Left-click: Toggle", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Alt-drag: Move", 0.9, 0.9, 0.9)
    GameTooltip:AddLine(("Status: %s"):format(AutoQueueBuddyDB.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"), 0.9, 0.9, 0.9)
    GameTooltip:Show()
  end)
  MinimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

  MinimapButton:SetScript("OnClick", function()
    ToggleEnabled()
  end)

  local dragging = false
  local function OnUpdate()
    if not dragging or not Minimap then return end
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    x, y = x / scale, y / scale

    local dx, dy = x - cx, y - cy
    local angle = math.deg(math.atan2(dy, dx))
    if angle < 0 then angle = angle + 360 end

    AutoQueueBuddyDB.minimap.angle = angle
    UpdateMinimapButtonPosition()
  end

  MinimapButton:SetScript("OnDragStart", function()
    if IsAltKeyDown() then
      dragging = true
      MinimapButton:SetScript("OnUpdate", OnUpdate)
    end
  end)
  MinimapButton:SetScript("OnDragStop", function()
    dragging = false
    MinimapButton:SetScript("OnUpdate", nil)
  end)

  UpdateMinimapButtonPosition()
  UpdateMinimapButtonVisual()
end

-- =========================
-- Addon Compartment handlers
-- =========================
local function SetCompartmentIcon(menuButtonFrame)
  if not menuButtonFrame then return end
  local tex = menuButtonFrame.Icon or menuButtonFrame.icon or menuButtonFrame.IconTexture
  if tex and tex.SetTexture then
    tex:SetTexture(AutoQueueBuddyDB.enabled and TEX_READY or TEX_NOTREADY)
  end
end

function AutoQueueBuddy_OnAddonCompartmentClick(addonName, buttonName, menuButtonFrame)
  EnsureDB()
  ToggleEnabled()
  SetCompartmentIcon(menuButtonFrame)
end

function AutoQueueBuddy_OnAddonCompartmentEnter(addonName, menuButtonFrame)
  EnsureDB()
  SetCompartmentIcon(menuButtonFrame)
  GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_RIGHT")
  GameTooltip:AddLine("AutoQueueBuddy", 1, 1, 1)
  GameTooltip:AddLine("Click: Toggle AutoQueue", 0.9, 0.9, 0.9)
  GameTooltip:AddLine(("Status: %s"):format(AutoQueueBuddyDB.enabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"), 0.9, 0.9, 0.9)
  GameTooltip:Show()
end

function AutoQueueBuddy_OnAddonCompartmentLeave(addonName, menuButtonFrame)
  GameTooltip:Hide()
end

-- =========================
-- Auto accept role/ready checks
-- =========================
local function ShouldAutoAccept()
  if not AutoQueueBuddyDB.enabled then return false end
  if AutoQueueBuddyDB.onlyWhenNotLeader and UnitIsGroupLeader and UnitIsGroupLeader("player") then
    return false
  end
  return IsInGroup and IsInGroup()
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("LFG_ROLE_CHECK_SHOW")
f:RegisterEvent("LFG_READY_CHECK_SHOW")

f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON_NAME then
      EnsureDB()
    end
    return
  end

  if event == "PLAYER_LOGIN" then
    EnsureDB()
    CreateMinimapButton()
    return
  end

  if event == "LFG_ROLE_CHECK_SHOW" then
    if AutoQueueBuddyDB.autoAcceptRoleCheck and ShouldAutoAccept() and type(CompleteLFGRoleCheck) == "function" then
      pcall(CompleteLFGRoleCheck, true)
    end
    return
  end

  if event == "LFG_READY_CHECK_SHOW" then
    if AutoQueueBuddyDB.autoAcceptReadyCheck and ShouldAutoAccept() and type(CompleteLFGReadyCheck) == "function" then
      pcall(CompleteLFGReadyCheck, true)
    end
    return
  end
end)

-- Slash helpers
SLASH_AUTOQUEUEBUDDY1 = "/aqb"
SlashCmdList.AUTOQUEUEBUDDY = function(msg)
  EnsureDB()
  msg = (msg or ""):lower()

  if msg == "toggle" or msg == "" then
    ToggleEnabled()
    return
  end

  if msg == "minimaphide" then
    AutoQueueBuddyDB.minimap.hide = true
    UpdateMinimapButtonVisual()
    return
  end

  if msg == "minimapshow" then
    AutoQueueBuddyDB.minimap.hide = false
    UpdateMinimapButtonVisual()
    return
  end

  Print("Commands: /aqb (toggle) | /aqb minimaphide | /aqb minimapshow")
end

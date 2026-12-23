-- The wheel.
--
-- Forever blocks SendChatMessage from add-on code in battlegrounds, but a
-- secure action button running a "/bg ..." macro on a player key press
-- works. So the whole gesture runs in Blizzard's restricted (secure)
-- environment, and the message leaves on key release:
--
--   key down   -> secure snippet opens the wheel under the cursor
--   mouse move -> reaching the icon of a sector (secure OnEnter on a small
--                 hit frame) picks action, place, side, count
--   key up     -> secure snippet writes the macro text, the button runs it;
--                 with the cursor in the red ring around the wheel, it
--                 closes without sending anything (v0.9)
--
-- Add-on (insecure) code only draws: it mirrors the secure state through
-- the button's "state" attribute and never decides what is sent.
--
-- Timed experimental features (hover delay and "Ignore my last call") use
-- RegisterAutoHide on tiny secure frames: a frame the mouse is not over
-- hides itself after the given time, from Blizzard's code, which is allowed
-- in combat. A self-test at login checks it works; on Forever it does not
-- (/cnc timers, 22/11/2026: never hid in 20 s, on or off screen), so those
-- features stay off. No anti-spam (decided 22/11/2026): every release sends.

local _, ns = ...

local W = {}
ns.Wheel = W

local BUTTON_NAME = "CnCWheelButton"

-- outer = wheel radius. Icons sit in the middle of the sector band. The
-- secure hit frame is only the icon area: the cursor must reach the icon
-- to pick a sector. Centers are dead zones: on the places ring it sends
-- nothing (or the action alone for EFC and FC, TAKE for ATTACK), on optional rings it means
-- "send without this step".
local RINGS = {
  { n = 5, outer = 160, icon = 50, hit = 58 },                -- 1 actions (pentagon)
  { n = 6, outer = 165, icon = 48, hit = 56, center = true }, -- 2 places
  { n = 3, outer = 150, icon = 62, hit = 74, center = true }, -- 3 side: one big sector
  { n = 6, outer = 150, icon = 40, hit = 52, center = true }, -- 4 counts
  { n = 6, outer = 150, icon = 40, hit = 52, center = true }, -- 5 counts after a side change
  { n = 3, outer = 150, icon = 56, hit = 66, center = true }, -- 6 FC: DEF, TAKE, CAP (v0.9.1)
  { n = 5, outer = 165, icon = 48, hit = 56, center = true }, -- 7 the 5 bases: Arathi Basin (v0.10), Darkspear Islands (v0.11)
}
W.RINGS = RINGS
local INNER_RATIO = 0.32 -- inner radius / outer radius, baked in the textures
local TEX_RATIO = 0.96   -- wheel diameter / texture size, baked in the textures
local ICON_RATIO = 0.66  -- icon distance from the center / outer radius

-- Cancel ring (v0.9, Dany 04/12/2026): a red ring all around the active
-- ring, a small gap away. Released beyond its inner edge (outer + gap, and
-- anywhere further out), the wheel closes without sending anything. Icon
-- hit frames end well inside the wheel (at most 0.66 * outer + hit / 2), so
-- the ring never overlaps them.
local CANCEL_GAP = 10           -- between the wheel and the ring, wheel units
local CANCEL_INNER_RATIO = 0.40 -- ring inner radius / texture size, baked in the texture
local CANCEL_GROW = 1.07        -- size of the ring while the cursor is in it
W.CANCEL_GAP = CANCEL_GAP

local COLOR_IDLE = { 0.07, 0.065, 0.06, 0.78 }
local COLOR_AIM = { 0.20, 0.19, 0.18, 0.80 }
local COLOR_PENDING = { 0.36, 0.35, 0.33, 0.75 }
local COLOR_HOT = { 0.60, 0.59, 0.56, 0.50 }
local COLOR_LABEL = { 0.93, 0.93, 0.93, 1 }
local COLOR_CANCEL_IDLE = { 0.85, 0.12, 0.10, 0.30 }
local COLOR_CANCEL_HOT = { 1.00, 0.16, 0.12, 0.95 }
-- Around each icon (v0.11: the icons keep their own colors, the ring and the
-- label say the side: blue = ours, red = theirs, never a word for the side).
local COLOR_RING = {
  ours = { 0.25, 0.60, 1.00, 1 },
  theirs = { 1.00, 0.20, 0.16, 1 },
}
local COLOR_RING_IDLE = { 0.70, 0.58, 0.40, 1 }
local COLOR_SIDE_LABEL = {
  ours = { 0.58, 0.80, 1.00, 1 },
  theirs = { 1.00, 0.52, 0.46, 1 },
}
W.COLOR_RING, W.COLOR_RING_IDLE = COLOR_RING, COLOR_RING_IDLE
local ICON_CROP = 0.09         -- cuts the square border baked in the game's icons
local ICON_RING_RATIO = 1.22   -- ring texture / icon size, for icon_ring.tga
local ICON_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

---------------------------------------------------------------------------
-- Secure snippets (run in the restricted environment)
---------------------------------------------------------------------------

-- State on the wheel button (all attributes):
--   step        ring currently shown
--   path        what is picked so far, "a-b-..." (indices); msg = m<path>
--   base        path when the current ring opened
--   selN        picked sector on ring N (for drawing), a = picked action
--   next-<path> ring to open after picking <path> (from Data.lua)
--   result      outcome of the last release: none, cancel, sent, sent-me, undo
-- Options (set out of combat): prefix, pings, dwell, exp-undo,
-- exp-me, fc-unit, undo-msg, cancel-gap.

-- Pre-click on the wheel button. `button` is "LeftButton" for the main
-- binding, or "P1" to "P5" (position on the first ring) for the direct keys.
-- A direct key opens the ring that follows its action (next-<a>): the
-- places, or the FC ring since v0.9.1.
local ON_CLICK = [[
  local root = owner:GetFrameRef("root")
  local screen = owner:GetFrameRef("screen")

  if down then
    if root:IsShown() then
      -- Second press while open (lost key-up): close without sending.
      root:Hide()
      self:SetAttribute("msg", "")
      self:SetAttribute("result", "none")
      self:SetAttribute("state", "closed")
      return false
    end
    local preset = self:GetAttribute("preset-" .. button)
    local first = preset and (self:GetAttribute("next-" .. preset) or 2) or 1
    -- The wheel opens under the cursor, shifted in from the screen's edges
    -- just enough to stay whole on screen.
    local x, y = screen:GetMousePosition()
    local sw, sh = screen:GetWidth(), screen:GetHeight()
    local px, py, cx, cy
    root:ClearAllPoints()
    if x and y then
      px, py = x * sw, y * sh
      cx, cy = px, py
      local ring = owner:GetFrameRef("r" .. first)
      local k = ring:GetEffectiveScale() / screen:GetEffectiveScale()
      local r = ((self:GetAttribute("outer-" .. first) or 0) + 12) * k
      if sw > 2 * r then cx = max(r, min(sw - r, px)) else cx = sw / 2 end
      if sh > 2 * r then cy = max(r, min(sh - r, py)) else cy = sh / 2 end
      root:SetPoint("CENTER", screen, "BOTTOMLEFT", cx, cy)
    else
      root:SetPoint("CENTER", screen, "CENTER")
    end
    self:SetAttribute("guard", nil)
    self:SetAttribute("fit", "")
    local rings = self:GetAttribute("rings")
    for i = 2, rings do
      owner:GetFrameRef("r" .. i):Hide()
      self:SetAttribute("sel" .. i, 0)
    end
    self:SetAttribute("pending-ring", nil)
    self:SetAttribute("pending-idx", nil)
    local r1 = owner:GetFrameRef("r1")
    if preset then
      local base = "" .. preset
      self:SetAttribute("a", preset)
      self:SetAttribute("step", first)
      self:SetAttribute("base", base)
      self:SetAttribute("path", base)
      self:SetAttribute("msg", self:GetAttribute("m" .. base) or "")
      r1:Hide()
      local rf = owner:GetFrameRef("r" .. first)
      rf:ClearAllPoints()
      rf:SetPoint("CENTER", root, "CENTER")
      rf:Show()
    else
      self:SetAttribute("a", 0)
      self:SetAttribute("step", 1)
      self:SetAttribute("base", "")
      self:SetAttribute("path", "")
      self:SetAttribute("msg", "")
      r1:ClearAllPoints()
      r1:SetPoint("CENTER", root, "CENTER")
      r1:Show()
    end
    root:Show()
    -- Shifted, the wheel can open with a sector under the cursor: that
    -- sector is not picked until the cursor has left it.
    if px and (cx ~= px or cy ~= py) then
      self:SetAttribute("fit", format("r%d:%d,%d", first, floor(cx - px + 0.5), floor(cy - py + 0.5)))
      local k = screen:GetEffectiveScale()
      for i = 1, self:GetAttribute("n-" .. first) or 0 do
        local node = owner:GetFrameRef("n" .. first .. "-" .. i)
        local l2, b2, w2, h2 = node:GetRect()
        local k2 = node:GetEffectiveScale() / k
        if l2 and px >= l2 * k2 and px <= (l2 + w2) * k2 and py >= b2 * k2 and py <= (b2 + h2) * k2 then
          self:SetAttribute("guard", first .. "-" .. i)
        end
      end
    end
    self:SetAttribute("state", "open")
    return false
  end

  if not root:IsShown() then
    return false
  end
  -- Released in the red ring (beyond the active ring, plus a gap): close
  -- without sending anything, at any step.
  local step = self:GetAttribute("step") or 1
  local active = owner:GetFrameRef("r" .. step)
  local cancel = false
  local mx, my = screen:GetMousePosition()
  local l, b, w, h = active:GetRect()
  if mx and my and l then
    local k = active:GetEffectiveScale() / screen:GetEffectiveScale()
    local dx = mx * screen:GetWidth() - (l + w / 2) * k
    local dy = my * screen:GetHeight() - (b + h / 2) * k
    local r = ((self:GetAttribute("outer-" .. step) or 0) + (self:GetAttribute("cancel-gap") or 0)) * k
    cancel = dx * dx + dy * dy > r * r
  end
  root:Hide()
  self:SetAttribute("pending-ring", nil)
  self:SetAttribute("pending-idx", nil)
  local path = self:GetAttribute("path") or ""
  local msg = self:GetAttribute("msg") or ""
  local result = "none"
  local ping
  if cancel then
    msg = ""
    result = "cancel"
  elseif msg == "" then
    -- Nothing picked at all, shortly after a call: "Ignore my last call".
    local recent = owner:GetFrameRef("recent")
    if path == "" and self:GetAttribute("exp-undo") and recent:IsShown() then
      recent:Hide()
      msg = self:GetAttribute("undo-msg")
      result = "undo"
    end
  else
    result = "sent"
    ping = self:GetAttribute("p" .. path)
    -- Experimental: our carrier is you. UnitIsUnit is not in Blizzard's
    -- restricted environment (checked 20/11/2026), so this only works if
    -- Forever adds it; the self-test reports it.
    local unit = self:GetAttribute("fc-unit")
    if self:GetAttribute("exp-me") and unit and UnitIsUnit and UnitExists and UnitExists(unit)
        and UnitIsUnit(unit, "player") then
      local alt = self:GetAttribute("m!" .. path)
      if alt then
        msg = alt
        ping = self:GetAttribute("p!" .. path)
        result = "sent-me"
      end
    end
  end
  self:SetAttribute("msg", msg)
  self:SetAttribute("result", result)
  self:SetAttribute("state", "closed")
  if result == "none" or result == "cancel" then
    return false
  end
  local text = self:GetAttribute("prefix") .. " " .. msg
  if ping and self:GetAttribute("pings") then
    text = text .. "\n" .. ping
  end
  self:SetAttribute("macrotext", text)
  if result ~= "undo" and self:GetAttribute("exp-undo") then
    local t = owner:GetFrameRef("recent")
    t:Show()
    t:RegisterAutoHide(3)
  end
]]

-- Picks sector idx of ring (idx 0 = center). Runs on the header (self),
-- from a node's OnEnter, or after the hover delay.
local PICK = [[
  local ring, idx = ...
  local send = self:GetFrameRef("send")
  if ring ~= send:GetAttribute("step") then
    return
  end
  local node = self:GetFrameRef("n" .. ring .. "-" .. idx)
  local base = send:GetAttribute("base")
  if idx == 0 then
    send:SetAttribute("path", base)
    send:SetAttribute("sel" .. ring, 0)
    send:SetAttribute("msg", send:GetAttribute("m" .. base) or "")
  else
    local path
    if base == "" then
      path = "" .. idx
    else
      path = base .. "-" .. idx
    end
    local msg = send:GetAttribute("m" .. path)
    local nextRing = send:GetAttribute("next-" .. path)
    if not msg and not nextRing then
      return -- empty sector
    end
    if ring == 1 then
      send:SetAttribute("a", idx)
    end
    send:SetAttribute("path", path)
    send:SetAttribute("sel" .. ring, idx)
    send:SetAttribute("msg", msg or "")
    if nextRing then
      send:SetAttribute("step", nextRing)
      send:SetAttribute("base", path)
      send:SetAttribute("sel" .. nextRing, 0)
      self:GetFrameRef("r" .. ring):Hide()
      local rn = self:GetFrameRef("r" .. nextRing)
      rn:ClearAllPoints()
      -- The next ring opens on the picked sector, shifted in from the
      -- screen's edges just enough to stay whole on screen.
      local dx, dy = 0, 0
      local screen = self:GetFrameRef("screen")
      local l, b, w, h = node:GetRect()
      local _, _, sw, sh = screen:GetRect()
      if l and sw then
        local k = node:GetEffectiveScale() / screen:GetEffectiveScale()
        local r = ((send:GetAttribute("outer-" .. nextRing) or 0) + 12) * k
        local cx, cy = (l + w / 2) * k, (b + h / 2) * k
        local tx, ty = cx, cy
        if sw > 2 * r then tx = max(r, min(sw - r, cx)) else tx = sw / 2 end
        if sh > 2 * r then ty = max(r, min(sh - r, cy)) else ty = sh / 2 end
        dx, dy = (tx - cx) / k, (ty - cy) / k
        if dx ~= 0 or dy ~= 0 then
          send:SetAttribute("fit", (send:GetAttribute("fit") or "") .. format(" r%d:%d,%d", nextRing, floor(tx - cx + 0.5), floor(ty - cy + 0.5)))
        end
      else
        send:SetAttribute("fit", (send:GetAttribute("fit") or "") .. format(" r%d:norect", nextRing))
      end
      rn:SetPoint("CENTER", node, "CENTER", dx, dy)
      rn:Show()
      -- Shifted, the ring can open with a sector under the cursor: that
      -- sector is not picked until the cursor has left it.
      send:SetAttribute("guard", nil)
      if dx ~= 0 or dy ~= 0 then
        local mx, my = screen:GetMousePosition()
        if mx and my then
          mx, my = mx * sw, my * sh
          local k = node:GetEffectiveScale() / screen:GetEffectiveScale()
          for i = 1, send:GetAttribute("n-" .. nextRing) or 0 do
            local l2, b2, w2, h2 = self:GetFrameRef("n" .. nextRing .. "-" .. i):GetRect()
            if l2 and mx >= l2 * k and mx <= (l2 + w2) * k and my >= b2 * k and my <= (b2 + h2) * k then
              send:SetAttribute("guard", nextRing .. "-" .. i)
            end
          end
        end
      end
    end
  end
  send:SetAttribute("state", send:GetAttribute("step") .. ":" .. send:GetAttribute("path"))
]]

-- Mouse reaches a node. With the hover delay (experimental), the pick
-- waits until the dwell frame hides itself, and is dropped if the mouse
-- leaves the node first.
local ON_ENTER = [[
  local send = owner:GetFrameRef("send")
  local ring = self:GetAttribute("ring")
  if ring ~= send:GetAttribute("step") then
    return
  end
  local idx = self:GetAttribute("idx")
  if send:GetAttribute("guard") == ring .. "-" .. idx then
    return -- under the cursor when its ring opened shifted: wait for a real move
  end
  local dwell = send:GetAttribute("dwell")
  if dwell then
    local timer = owner:GetFrameRef("dwell")
    send:SetAttribute("pending-ring", nil)
    timer:Hide()
    send:SetAttribute("pending-ring", ring)
    send:SetAttribute("pending-idx", idx)
    send:SetAttribute("state", "pending:" .. ring .. ":" .. idx)
    timer:Show()
    timer:RegisterAutoHide(dwell)
    return
  end
  owner:RunAttribute("pick", ring, idx)
]]

local ON_LEAVE = [[
  local send = owner:GetFrameRef("send")
  if send:GetAttribute("guard") == self:GetAttribute("ring") .. "-" .. self:GetAttribute("idx") then
    send:SetAttribute("guard", nil)
  end
  if send:GetAttribute("pending-ring") == self:GetAttribute("ring")
      and send:GetAttribute("pending-idx") == self:GetAttribute("idx") then
    send:SetAttribute("pending-ring", nil)
    send:SetAttribute("pending-idx", nil)
    send:SetAttribute("state", send:GetAttribute("step") .. ":" .. send:GetAttribute("path"))
  end
]]

-- The dwell frame hid itself: the mouse stayed on the node long enough.
local ON_DWELL_HIDE = [[
  local send = owner:GetFrameRef("send")
  local ring, idx = send:GetAttribute("pending-ring"), send:GetAttribute("pending-idx")
  send:SetAttribute("pending-ring", nil)
  send:SetAttribute("pending-idx", nil)
  if ring and owner:GetFrameRef("root"):IsShown() then
    owner:RunAttribute("pick", ring, idx)
  end
]]

-- Login self-test, out of combat (SecureHandlerExecute on the header).
local SELF_TEST = [[
  local probe = self:GetFrameRef("probe")
  probe:Show()
  probe:RegisterAutoHide(0.3)
  local off = self:GetFrameRef("probeOff")
  off:Show()
  off:RegisterAutoHide(0.3)
  local send = self:GetFrameRef("send")
  send:SetAttribute("env-UnitIsUnit", UnitIsUnit and true or false)
  send:SetAttribute("env-UnitExists", UnitExists and true or false)
]]

W.ON_CLICK, W.ON_ENTER, W.PICK = ON_CLICK, ON_ENTER, PICK

---------------------------------------------------------------------------
-- Frames (built once, out of combat)
---------------------------------------------------------------------------

local function setColor(region, c)
  region:SetVertexColor(c[1], c[2], c[3], c[4])
end

-- Rotate a square texture around its center, counter-clockwise.
local function rotate(tex, angle)
  if tex.SetRotation then
    tex:SetRotation(angle)
    return
  end
  local c, s = math.cos(angle), math.sin(angle)
  local function uv(x, y)
    return 0.5 + x * c + y * s, 0.5 - (-x * s + y * c)
  end
  local ulx, uly = uv(-0.5, 0.5)
  local llx, lly = uv(-0.5, -0.5)
  local urx, ury = uv(0.5, 0.5)
  local lrx, lry = uv(0.5, -0.5)
  tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
end

local function makeText(parent, size)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(STANDARD_TEXT_FONT, size, "")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.9)
  setColor(fs, COLOR_LABEL)
  return fs
end

-- Secure hit frame at the icon position, with the icon and label on it.
local function makeNode(parent, ringIndex, idx, spec)
  local f = CreateFrame("Frame", nil, parent, "SecureFrameTemplate")
  f:SetSize(spec.hit, spec.hit)
  if f.SetMouseMotionEnabled and f.SetMouseClickEnabled then
    f:SetMouseMotionEnabled(true)
    f:SetMouseClickEnabled(false) -- clicks go through to the game
  else
    f:EnableMouse(true)
  end
  f:SetAttribute("ring", ringIndex)
  f:SetAttribute("idx", idx)
  f:SetScript("OnEnter", function() end)
  f:SetScript("OnLeave", function() end)

  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetPoint("CENTER")
  -- Round, like the game's portraits. Without masks the icon stays square.
  if f.CreateMaskTexture and f.icon.AddMaskTexture then
    local mask = f:CreateMaskTexture()
    mask:SetTexture(ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(f.icon)
    f.icon:AddMaskTexture(mask)
  end
  f.ring = f:CreateTexture(nil, "OVERLAY")
  f.ring:SetPoint("CENTER")
  f.ring:SetTexture(ns.MEDIA .. "icon_ring")

  f.label = makeText(f, 12)
  f.label:SetPoint("TOP", f, "BOTTOM", 0, 1)

  f.big = makeText(f, 24) -- numbers on the count rings
  f.big:SetPoint("CENTER")
  return f
end

local function makeRing(root, ringIndex)
  local spec = RINGS[ringIndex]
  local ring = CreateFrame("Frame", nil, root, "SecureFrameTemplate")
  ring:SetSize(1, 1)
  ring:SetPoint("CENTER", root, "CENTER")
  ring:Hide()

  local side = 2 * spec.outer / TEX_RATIO
  local tex = ns.MEDIA .. "sector" .. spec.n
  ring.fills, ring.borders, ring.nodes = {}, {}, {}
  for i = 1, spec.n do
    local angle = -math.rad((i - 1) * 360 / spec.n) -- clockwise from the top
    local fill = ring:CreateTexture(nil, "BACKGROUND")
    fill:SetTexture(tex .. "_fill")
    fill:SetSize(side, side)
    fill:SetPoint("CENTER")
    rotate(fill, angle)
    setColor(fill, COLOR_IDLE)
    ring.fills[i] = fill

    local border = ring:CreateTexture(nil, "BORDER")
    border:SetTexture(tex .. "_border")
    border:SetSize(side, side)
    border:SetPoint("CENTER")
    rotate(border, angle)
    ring.borders[i] = border

    local bearing = math.rad((i - 1) * 360 / spec.n)
    local r = spec.outer * ICON_RATIO
    local node = makeNode(ring, ringIndex, i, spec)
    node:SetPoint("CENTER", ring, "CENTER", math.sin(bearing) * r, math.cos(bearing) * r)
    ring.nodes[i] = node
  end

  if spec.center then
    local inner = spec.outer * INNER_RATIO
    local disc = ring:CreateTexture(nil, "BORDER", nil, 1)
    disc:SetTexture(ns.MEDIA .. "center")
    disc:SetSize(2 * inner / 0.94, 2 * inner / 0.94)
    disc:SetPoint("CENTER")
    local center = makeNode(ring, ringIndex, 0, { hit = inner * 1.5, icon = 36 })
    center:SetPoint("CENTER", ring, "CENTER")
    ring.center = center
  end

  -- Red cancel ring, behind the sectors: sharp inner edge, fading outward.
  local cancel = ring:CreateTexture(nil, "BACKGROUND", nil, -1)
  cancel:SetTexture(ns.MEDIA .. "cancel_ring")
  ring.cancelSide = (spec.outer + CANCEL_GAP) / CANCEL_INNER_RATIO
  cancel:SetSize(ring.cancelSide, ring.cancelSide)
  cancel:SetPoint("CENTER")
  setColor(cancel, COLOR_CANCEL_IDLE)
  ring.cancel = cancel
  return ring
end

-- Tiny secure frame used as a timer (RegisterAutoHide): 1 pixel in the
-- bottom left corner, invisible and click-through. On screen because
-- Forever never hid the same frame placed off screen (/cnc timers, 0.8.6:
-- "probe never hid in 20 s"); "offscreen" keeps one there to compare.
local function makeTimer(name, offscreen)
  local t = CreateFrame("Frame", name, UIParent, "SecureFrameTemplate")
  t:SetSize(1, 1)
  if offscreen then
    t:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
  else
    t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    t:SetAlpha(0)
  end
  t:EnableMouse(false)
  t:Hide()
  return t
end

function W:Build()
  if self.built then return end

  local header = CreateFrame("Frame", "CnCWheelHeader", UIParent, "SecureHandlerBaseTemplate")

  local screen = CreateFrame("Frame", "CnCWheelScreen", UIParent, "SecureFrameTemplate")
  screen:SetAllPoints(UIParent)

  local root = CreateFrame("Frame", "CnCWheelRoot", UIParent, "SecureFrameTemplate")
  root:SetSize(1, 1)
  root:SetFrameStrata("FULLSCREEN_DIALOG")
  root:SetPoint("CENTER")
  root:Hide()

  local send = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
  send:SetSize(1, 1)
  send:SetPoint("TOPLEFT")
  send:RegisterForClicks("AnyUp", "AnyDown")
  send:SetAttribute("type", "macro")
  send:SetAttribute("useOnKeyDown", false) -- the macro runs on key release
  send:SetAttribute("prefix", "/bg")
  send:SetAttribute("undo-msg", ns.UNDO_MSG)
  send:SetAttribute("cancel-gap", CANCEL_GAP)
  send:Hide()

  local timers = {
    recent = makeTimer("CnCTimerRecent"),
    dwell = makeTimer("CnCTimerDwell"),
    probe = makeTimer("CnCTimerProbe"),
    probeOff = makeTimer("CnCTimerProbeOff", true),
  }

  local rings = {}
  for r = 1, #RINGS do rings[r] = makeRing(root, r) end
  send:SetAttribute("rings", #RINGS)
  for r = 1, #RINGS do
    send:SetAttribute("outer-" .. r, RINGS[r].outer)
    send:SetAttribute("n-" .. r, RINGS[r].n)
  end

  -- Direct keys click with "P1" to "P5": position on the first ring, the
  -- same on every map (each has 5 actions).
  for a = 1, 5 do
    send:SetAttribute("preset-P" .. a, a)
  end
  -- Every map's tree, built once. The message table of the current map is
  -- written as attributes the secure snippets read (W:SetMap).
  local trees = {}
  for _, key in ipairs(ns.MAP_ORDER) do trees[key] = ns.BuildTree(key) end
  send:SetAttribute("pings", true)

  header:SetFrameRef("send", send)
  header:SetFrameRef("root", root)
  header:SetFrameRef("screen", screen)
  for name, t in pairs(timers) do header:SetFrameRef(name, t) end
  for r = 1, #rings do header:SetFrameRef("r" .. r, rings[r]) end
  header:SetAttribute("pick", PICK)

  header:WrapScript(send, "OnClick", ON_CLICK)
  header:WrapScript(timers.dwell, "OnHide", ON_DWELL_HIDE)

  for r, ring in ipairs(rings) do
    local nodes = { [0] = ring.center }
    for i, node in ipairs(ring.nodes) do nodes[i] = node end
    for i, node in pairs(nodes) do
      header:SetFrameRef("n" .. r .. "-" .. i, node)
      header:WrapScript(node, "OnEnter", ON_ENTER)
      header:WrapScript(node, "OnLeave", ON_LEAVE)
    end
  end

  -- Lights the sector the cursor points at, before it reaches the icon.
  -- Plain frame inside the root: shown only while the wheel is open.
  local aim = CreateFrame("Frame", nil, root)
  aim:SetSize(1, 1)
  aim:SetScript("OnUpdate", function() W:UpdateAim() end)

  -- What will be sent, above the active ring. Plain (insecure) frame so
  -- add-on code can move it in combat.
  local preview = CreateFrame("Frame", nil, UIParent)
  preview:SetSize(1, 1)
  preview:SetFrameStrata("FULLSCREEN_DIALOG")
  preview.text = makeText(preview, 14)
  preview.text:SetPoint("BOTTOM")
  preview.text:SetTextColor(1, 0.85, 0.3, 1)
  preview:Hide()

  -- Short confirmation after a send, where the wheel was.
  local toast = CreateFrame("Frame", nil, UIParent)
  toast:SetSize(1, 1)
  toast:SetFrameStrata("FULLSCREEN_DIALOG")
  toast.text = makeText(toast, 15)
  toast.text:SetPoint("CENTER")
  toast:Hide()
  toast:SetScript("OnUpdate", function(f, elapsed)
    f.left = f.left - elapsed
    if f.left <= 0 then f:Hide() else f:SetAlpha(math.min(1, f.left / 0.5)) end
  end)

  -- Runs the login self-test.
  local tester = CreateFrame("Frame")

  send:HookScript("OnAttributeChanged", function(_, name)
    if name == "state" then W:Refresh() end
  end)

  self.header, self.screen, self.root, self.send = header, screen, root, send
  self.rings, self.preview, self.toast, self.timers = rings, preview, toast, timers
  self.trees, self.tester = trees, tester
  self.pingOpts = {}
  self.built = true
  self:SetMap("WSG")
end

-- Switches the wheel to another map (a key of ns.MAPS). Out of combat only:
-- the old map's attributes are all removed, then the new ones written, so
-- nothing of the old wheel can be sent.
function W:SetMap(key)
  if InCombatLockdown() then return false end
  local tree = self.trees[key]
  if not tree then return false end
  if self.tree == tree then return true end
  local send = self.send
  if self.root:IsShown() then
    -- Open while the map changes (should not happen out of combat): close.
    self.root:Hide()
    send:SetAttribute("msg", "")
    send:SetAttribute("result", "none")
    send:SetAttribute("state", "closed")
  end
  local old = self.tree
  if old then
    for path in pairs(old.msgs) do
      send:SetAttribute("m" .. path, nil)
      send:SetAttribute("p" .. path, nil)
    end
    for path in pairs(old.meMsgs) do
      send:SetAttribute("m!" .. path, nil)
      send:SetAttribute("p!" .. path, nil)
    end
    for path in pairs(old.nexts) do send:SetAttribute("next-" .. path, nil) end
  end
  for path, msg in pairs(tree.msgs) do send:SetAttribute("m" .. path, msg) end
  for path, msg in pairs(tree.meMsgs) do send:SetAttribute("m!" .. path, msg) end
  for path, ring in pairs(tree.nexts) do send:SetAttribute("next-" .. path, ring) end
  self.tree, self.map = tree, key
  self.shownBase, self.shownStep = nil, nil
  self:ApplyPings(self.pingOpts)
  return true
end

---------------------------------------------------------------------------
-- Options (out of combat only: attributes of secure frames)
---------------------------------------------------------------------------

-- Ping lines for every path. opts: enemyUnit, friendUnit (experimental).
function W:ApplyPings(opts)
  if InCombatLockdown() then return false end
  self.pingOpts = opts or {}
  local send = self.send
  for path in pairs(self.tree.msgs) do
    send:SetAttribute("p" .. path, ns.PingLine(self.tree.pings[path], opts))
  end
  for path in pairs(self.tree.meMsgs) do
    send:SetAttribute("p!" .. path, ns.PingLine(ns.PING_ME, opts))
  end
  return true
end

-- o: dwell (seconds or nil), undo, me, fcUnit.
function W:SetOptions(o)
  if InCombatLockdown() then return false end
  local send = self.send
  send:SetAttribute("dwell", o.dwell)
  send:SetAttribute("exp-undo", o.undo and true or nil)
  send:SetAttribute("exp-me", o.me and true or nil)
  send:SetAttribute("fc-unit", o.fcUnit)
  return true
end

-- done(ok, detail, env): timers work? env = functions seen by secure code.
function W:SelfTest(done)
  if not SecureHandlerExecute then
    done(false, "SecureHandlerExecute unavailable", {})
    return
  end
  -- The test starts on the first frame drawn and counts frames: during the
  -- loading screen at login no frame runs, so neither the secure timer nor
  -- this check advances, and a clock alone would end the test too early
  -- (Forever reports showed "probe hid after 2.5 s": the first frame came
  -- 2.5 s after the start, before the timer could run at all). /cnc timers
  -- runs it again at any time.
  local probe, off = self.timers.probe, self.timers.probeOff
  local start, frames, env, hidAt, offAt
  self.tester:SetScript("OnUpdate", function(f)
    if not start then
      if InCombatLockdown() then
        f:SetScript("OnUpdate", nil)
        done(false, "in combat", {})
        return
      end
      local ok, err = pcall(SecureHandlerExecute, self.header, SELF_TEST)
      env = {
        UnitIsUnit = self.send:GetAttribute("env-UnitIsUnit"),
        UnitExists = self.send:GetAttribute("env-UnitExists"),
      }
      if not ok then
        f:SetScript("OnUpdate", nil)
        done(false, "self-test snippet failed: " .. tostring(err), env)
        return
      end
      start, frames = GetTime(), 0
      return
    end
    frames = frames + 1
    local t = GetTime() - start
    hidAt = hidAt or (not probe:IsShown() and t) or nil
    offAt = offAt or (not off:IsShown() and t) or nil
    -- 0.3 s are enough when the timers work; the long wait covers the end of
    -- the loading screen (about 8 frames a second at login on Forever).
    if (hidAt and offAt) or (hidAt and t > hidAt + 1) or (t > 20 and frames > 120) then
      f:SetScript("OnUpdate", nil)
      local function say(at) return at and ("hid after %.2f s"):format(at) or "never hid" end
      local detail = ("probe %s, off-screen probe %s, %d frames in %.1f s"):format(say(hidAt), say(offAt), frames, t)
      done(hidAt ~= nil and hidAt >= 0.2, detail, env)
    end
  end)
end

---------------------------------------------------------------------------
-- Visual mirror of the secure state
---------------------------------------------------------------------------

function W:Paint()
  local send = self.send
  local step = send:GetAttribute("step") or 1
  local pendingRing = send:GetAttribute("pending-ring")
  local pendingIdx = send:GetAttribute("pending-idx")
  local ring, spec = self.rings[step], RINGS[step]
  local aim = self.aim or 0
  local selected = (step > 1) and (send:GetAttribute("sel" .. step) or 0) or 0
  local cancelHot = self.aim == -1
  ring.cancel:SetSize(ring.cancelSide * (cancelHot and CANCEL_GROW or 1), ring.cancelSide * (cancelHot and CANCEL_GROW or 1))
  setColor(ring.cancel, cancelHot and COLOR_CANCEL_HOT or COLOR_CANCEL_IDLE)
  for i, fill in ipairs(ring.fills) do
    if cancelHot then
      setColor(fill, COLOR_IDLE)
    elseif i == selected then
      setColor(fill, COLOR_HOT)
    elseif pendingRing == step and pendingIdx == i then
      setColor(fill, COLOR_PENDING)
    elseif i == aim then
      setColor(fill, COLOR_AIM)
    else
      setColor(fill, COLOR_IDLE)
    end
  end
end

function W:UpdateAim()
  local step = self.send:GetAttribute("step") or 1
  local ring, spec = self.rings[step], RINGS[step]
  local cx, cy = ring:GetCenter()
  if not cx then return end
  local scale = ring:GetEffectiveScale()
  local mx, my = GetCursorPosition()
  local dx, dy = mx / scale - cx, my / scale - cy
  local aim = 0
  local inner = spec.outer * INNER_RATIO
  local edge = spec.outer + CANCEL_GAP
  if dx * dx + dy * dy > edge * edge then
    aim = -1 -- in the red ring: releasing cancels
  elseif dx * dx + dy * dy > inner * inner then
    local bearing = math.deg(math.atan2(dx, dy)) % 360
    aim = math.floor((bearing + 180 / spec.n) / (360 / spec.n)) % spec.n + 1
    if not (ring.used and ring.used[aim]) then aim = 0 end
  end
  if aim ~= self.aim or step ~= self.aimStep then
    local wasCancel = self.aim == -1
    self.aim, self.aimStep = aim, step
    self:Paint()
    if wasCancel ~= (aim == -1) then self:UpdatePreview() end
  end
end

-- Draws one node from its view entry (nil = empty sector).
local function showNode(node, info, spec)
  node.big:SetText("")
  node.label:SetText("")
  setColor(node.label, info and COLOR_SIDE_LABEL[info.side] or COLOR_LABEL)
  local art = info and info.icon and ns.ICONS[info.icon]
  if art then
    node.icon:SetTexture(art)
    node.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    node.icon:SetSize(spec.icon, spec.icon)
    node.ring:SetSize(spec.icon * ICON_RING_RATIO, spec.icon * ICON_RING_RATIO)
    setColor(node.ring, COLOR_RING[info.side] or COLOR_RING_IDLE)
    node.icon:Show()
    node.ring:Show()
  else
    node.icon:Hide()
    node.ring:Hide()
  end
  if not info then return end
  if info.count then
    node.big:SetText(info.label)
    node.big:SetFont(STANDARD_TEXT_FONT, #info.label > 2 and 17 or 24, "")
  else
    node.label:SetText(info.label or "")
  end
end

-- Fills a ring for the view that opens after `base`.
function W:ShowView(r, base)
  local ring, spec = self.rings[r], RINGS[r]
  local view = self.tree.views[base]
  if not view then return end
  ring.used = {}
  for i, node in ipairs(ring.nodes) do
    local info = view.nodes[i]
    ring.used[i] = info and true or false
    if info then
      ring.fills[i]:Show()
      ring.borders[i]:Show()
    else
      ring.fills[i]:Hide()
      ring.borders[i]:Hide()
    end
    showNode(node, info, spec)
  end
  if ring.center then
    showNode(ring.center, view.center and { icon = view.center.icon, side = view.center.side } or nil, { icon = 36 })
  end
end

function W:ShowToast(msg, color, silent)
  local x, y = self.root:GetCenter()
  self.toast:ClearAllPoints()
  self.toast:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x or 0, (y or 0) + 40)
  self.toast.text:SetText(msg)
  local c = color or { 1, 0.85, 0.3, 1 }
  self.toast.text:SetTextColor(c[1], c[2], c[3], c[4])
  self.toast.left = 1.8
  self.toast:SetAlpha(1)
  self.toast:Show()
  if not silent and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
    pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  end
end

function W:Refresh()
  local send = self.send
  local state = send:GetAttribute("state")
  ns.Debug("state %s (step %s, path %s)", tostring(state), tostring(send:GetAttribute("step")),
    tostring(send:GetAttribute("path")))

  if state == "closed" then
    self.preview:Hide()
    self.shownBase = nil
    local result = send:GetAttribute("result")
    local msg = send:GetAttribute("msg")
    if result == "cancel" then
      self:ShowToast("Cancelled", COLOR_CANCEL_HOT, true)
    elseif result ~= "none" and msg and msg ~= "" then
      self:ShowToast(msg)
    end
    if self.restoreLook then
      self.restoreLook = nil
      if IsMouseButtonDown and IsMouseButtonDown("RightButton") then MouselookStart() end
    end
    if self.OnClosed then self.OnClosed(result, msg, send:GetAttribute("path")) end
    return
  end

  if state == "open" then
    self.aim, self.aimStep = 0, nil
    -- The cursor is hidden while the camera is held with right click:
    -- free it so the gesture can be read, give the camera back on close.
    if IsMouselooking and IsMouselooking() then
      MouselookStop()
      self.restoreLook = true
    end
  end

  local step = send:GetAttribute("step") or 1
  local base = send:GetAttribute("base") or ""
  if self.shownBase ~= base or self.shownStep ~= step then
    self.shownBase, self.shownStep = base, step
    self:ShowView(step, base)
    self.aim = 0
  end

  self:Paint()
  self:UpdatePreview()
end

-- What will be sent, above the active ring; "Cancel" in red while the
-- cursor is in the red ring.
function W:UpdatePreview()
  local send = self.send
  if send:GetAttribute("state") == "closed" then
    self.preview:Hide()
    return
  end
  local step = send:GetAttribute("step") or 1
  local ring, spec = self.rings[step], RINGS[step]
  local x, y = ring:GetCenter()
  local msg = send:GetAttribute("msg") or ""
  local cancel = self.aim == -1
  if x and (msg ~= "" or cancel) then
    -- Ring coordinates are in the ring's own scale (/cnc scale).
    local k = ring:GetEffectiveScale() / UIParent:GetEffectiveScale()
    self.preview:ClearAllPoints()
    self.preview:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, (y + spec.outer + CANCEL_GAP + 14) * k)
    if cancel then
      self.preview.text:SetText("Cancel")
      self.preview.text:SetTextColor(COLOR_CANCEL_HOT[1], COLOR_CANCEL_HOT[2], COLOR_CANCEL_HOT[3], 1)
    else
      self.preview.text:SetText(msg)
      self.preview.text:SetTextColor(1, 0.85, 0.3, 1)
    end
    self.preview:Show()
  else
    self.preview:Hide()
  end
end

-- Rings are anchored with zero offsets, so scaling them keeps the wheel
-- centered on the cursor. Out of combat only.
function W:SetScale(scale)
  if InCombatLockdown() then return false end
  for _, ring in ipairs(self.rings) do ring:SetScale(scale) end
  return true
end

function W:SetPings(on)
  if InCombatLockdown() then return false end
  self.send:SetAttribute("pings", on and true or nil)
  return true
end

function W:SetPrefix(prefix)
  if InCombatLockdown() then return false end
  self.send:SetAttribute("prefix", prefix)
  return true
end

W.BUTTON_NAME = BUTTON_NAME

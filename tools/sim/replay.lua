-- Plays a clip of the probe (probe/CnCProbe/Recorder.lua) again on the
-- emulated game: same screen, same wheel, same mouse. Tells whether every
-- gesture ends as it did in the real game.
--
--   local calls = Replay(Emu, ns, clip, "TAB", { ["1"] = "CTRL-TAB", ... })
--   calls[i] = { at, map, before = { result, path, msg }, now = { ... }, same }
return function(Emu, ns, clip, key, directKeys)
  local W, send = ns.Wheel, ns.Wheel.send
  local out, down, map = {}, nil, nil
  local screenW, screenH, scale = Emu.W, Emu.H, W.rings[1]:GetScale()
  local clock
  Emu.setCombat(false)
  Emu.W, Emu.H = clip.screen[1], clip.screen[2]
  W:SetScale(clip.scale or 1)

  for _, entry in ipairs(clip.log) do
    -- Time passes as it did; long pauses are of no interest.
    if clock then
      local left = math.max(0, math.min(entry.at - clock, 1.5))
      while left > 1e-6 do Emu.tick(math.min(left, 0.05)); left = left - 0.05 end
    end
    clock = entry.at
    if entry.e == "open" then
      down, map = key, entry.map or clip.map
      if entry.path ~= "" then down = directKeys and directKeys[entry.path] end
      if down then
        W:SetMap(map)
        Emu.mouse(entry.x, entry.y)
        Emu.key(down, true)
      end
    elseif down and (entry.e == "cur" or entry.e == "pick") then
      Emu.mouse(entry.x, entry.y)
    elseif down and entry.e == "close" then
      Emu.mouse(entry.x, entry.y)
      Emu.tick(0.001)
      Emu.key(down, false)
      down = nil
      local now = { result = send:GetAttribute("result"), path = send:GetAttribute("path"), msg = send:GetAttribute("msg") }
      out[#out + 1] = { at = entry.at, map = map, before = { result = entry.result, path = entry.path, msg = entry.msg }, now = now,
        same = now.result == entry.result and now.path == entry.path and now.msg == entry.msg }
    end
  end
  -- A clip may stop with the wheel open.
  if down then Emu.key(down, false) end
  Emu.W, Emu.H = screenW, screenH
  W:SetScale(scale)
  return out
end

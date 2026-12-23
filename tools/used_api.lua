-- What our code asks from the game: global functions, C_ functions, frame
-- methods, events, templates and images, with a file that uses each.
local Used = {}

Used.DIRS = { "CommandAndConquer", "probe/CnCProbe" }

local OURS = { CommandAndConquer = true, CnCDB = true, CnCProbeDB = true }

local function lines(command)
  local pipe = assert(io.popen(command))
  local out = {}
  for line in pipe:lines() do out[#out + 1] = line end
  pipe:close()
  return out
end

-- Code without comments. Strings stay: events are strings.
local function read(path)
  local file = assert(io.open(path))
  local text = file:read("*a")
  file:close()
  return (text:gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", ""))
end

function Used.Files(dir) return lines("find " .. dir .. " -name '*.lua' | sort") end

function Used.Scan()
  local found = { functions = {}, methods = {}, events = {}, templates = {}, images = {} }
  local own = {} -- methods of our own tables
  for _, dir in ipairs(Used.DIRS) do
    for _, path in ipairs(Used.Files(dir)) do
      for name in read(path):gmatch("function%s+[%w_.]+:(%w+)") do own[name] = true end
    end
  end
  for _, dir in ipairs(Used.DIRS) do
    for _, path in ipairs(Used.Files(dir)) do
      local code = read(path)
      for name in code:gmatch("%f[%w_]C_%w+%.%w+") do found.functions[name] = path end
      for name in code:gmatch(":(%u%w+)%s*%(") do
        if not own[name] then found.methods[name] = path end
      end
      for name in code:gmatch('%.On%("([%u%d_]+)"') do found.events[name] = path end
      for name in code:gmatch('RegisterEvent%("([%u%d_]+)"') do found.events[name] = path end
      for name in code:gmatch("%f[%w](Secure%w+Template)") do found.templates[name] = path end
      for _, line in ipairs(lines("luac5.1 -l -p " .. path)) do
        local name = line:match("GETGLOBAL.*;%s*([%w_]+)$")
        if name and rawget(_G, name) == nil and not OURS[name] and not name:match("^C_") then found.functions[name] = path end
      end
    end
  end
  -- The icons of the wheel, by file number.
  local ns = {}
  assert(loadfile("CommandAndConquer/Data.lua"))("CommandAndConquer", ns)
  for name, id in pairs(ns.ICONS) do found.images[id] = "icon " .. name end
  return found
end

return Used

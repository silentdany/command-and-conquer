-- Compares what our code uses with Blizzard's own description of a client
-- build, and writes the answers to tools/data/client_<build>.lua. The test
-- then runs without the client source (tools/clientcheck.lua).
--
--   git clone --branch forever --depth 1 https://github.com/Gethe/wow-ui-source
--   curl -o images.csv "https://wago.tools/db2/ManifestInterfaceData/csv?build=<build>"
--   lua5.1 tools/client_api.lua wow-ui-source images.csv
--
-- Run it again when the test says a name is unknown, and on each new client.
package.path = "./?.lua;" .. package.path
local Used = require("tools.used_api")
local Report = require("tools.probe_report")
local source = assert(arg[1], "usage: lua5.1 tools/client_api.lua <wow-ui-source folder> <images.csv>")
local catalogue = assert(arg[2], "usage: lua5.1 tools/client_api.lua <wow-ui-source folder> <images.csv>")

local functions, methods, events = {}, {}, {}

-- Which rule may hide the values ("SecretInChatMessagingLockdown"...).
local function secret(entry)
  for key in pairs(entry) do
    if type(key) == "string" and (key:match("^SecretWhen") or key:match("^SecretIn")) then return key end
  end
  return "documented"
end

-- The documentation files are Lua: load them with a listener instead of the game.
local anything = setmetatable({}, { __index = function(self) return self end, __call = function(self) return self end })
local env = setmetatable({
  APIDocumentation = {
    AddDocumentationTable = function(_, t)
      for _, f in ipairs(t.Functions or {}) do
        if t.Type == "ScriptObject" then methods[f.Name] = "documented"
        else functions[(t.Namespace and t.Namespace .. "." or "") .. f.Name] = secret(f) end
      end
      for _, e in ipairs(t.Events or {}) do events[e.LiteralName] = secret(e) end
    end,
  },
}, { __index = function(_, key) return rawget(_G, key) or anything end })
for _, path in ipairs(Used.Files(source .. "/Interface/AddOns/Blizzard_APIDocumentationGenerated")) do
  local chunk = assert(loadfile(path))
  setfenv(chunk, env)
  pcall(chunk)
end

local images = {}
for line in io.lines(catalogue) do
  local id, name = line:match("^(%d+),[^,]*,([^,\r]+)")
  if id then images[tonumber(id)] = name end
end

-- Not in the documentation: does Blizzard's own interface use it?
local function seen(pattern)
  local pipe = io.popen(("grep -rlE --include=*.lua --include=*.xml --exclude-dir=Blizzard_APIDocumentationGenerated -m1 '%s' %s/Interface | head -1")
    :format(pattern, source))
  local hit = pipe:read("*l")
  pipe:close()
  return hit and "used by Blizzard" or false
end

local FIND = {
  functions = function(name) return functions[name] or seen("(^|[^A-Za-z_])" .. name:gsub("%.", "[.]") .. "([^A-Za-z_]|$)") end,
  methods = function(name) return methods[name] or seen(":" .. name .. "\\(|[.]" .. name .. " = ") end,
  events = function(name) return events[name] or false end,
  templates = function(name) return seen('name="' .. name .. '"') end,
  images = function(id) return images[id] or false end,
}

local file = assert(io.open(source .. "/version.txt"))
local build = file:read("*l"):match("[%d.]+")
file:close()

local out, missing = {}, {}
for kind, names in pairs(Used.Scan()) do
  out[kind] = {}
  for name, user in pairs(names) do
    out[kind][name] = FIND[kind](name)
    if not out[kind][name] then missing[#missing + 1] = ("%s %s (%s)"):format(kind, name, user) end
  end
end

local path = "tools/data/client_" .. build .. ".lua"
os.execute("mkdir -p tools/data")
file = assert(io.open(path, "w"))
file:write("-- Written by tools/client_api.lua. Do not edit.\nreturn ", Report.Serialize(out), "\n")
file:close()
table.sort(missing)
print(path)
print(#missing == 0 and "Everything we use exists in this client." or "MISSING:\n  " .. table.concat(missing, "\n  "))

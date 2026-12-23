-- Our code against Blizzard's own description of the real client, one file
-- per build in tools/data (tools/client_api.lua writes them): functions,
-- frame methods, events, templates and icons.
--
-- From the repo root:   lua5.1 tools/clientcheck.lua
package.path = "./?.lua;" .. package.path
local Used = require("tools.used_api")

-- Nothing in Blizzard's files names them, which proves nothing: the client
-- has functions nobody describes. The code asks before using them, and the
-- probe tells whether they are there (B11).
local OPTIONAL = { IsMouselooking = true, MouselookStart = true, MouselookStop = true }

local used, bad = Used.Scan(), 0
for path in io.popen("ls tools/data/client_*.lua"):lines() do
  local client, count = dofile(path), 0
  for kind, names in pairs(used) do
    for name, user in pairs(names) do
      count = count + 1
      local answer = client[kind][name]
      if not answer and not OPTIONAL[name] then
        bad = bad + 1
        print(("%s: %s %s, used by %s, %s"):format(path, kind, tostring(name), user,
          answer == nil and "is new: run tools/client_api.lua" or "does not exist in this client"))
      end
    end
  end
  print(("%s: %d names"):format(path, count))
end
if bad > 0 then os.exit(1) end
print("ALL OK")

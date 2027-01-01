--[[
NEXUS HUB - robust loader (works when game:HttpGet returns empty / fails)
Paste this into Delta / Infinite Yield / any executor and run.

It prints each step to the console so you can see exactly where it stops:
  [NEXUS] step 1: ...
  [NEXUS] FAIL: ...

Then it tries several download methods and finally runs the hub.
]]

local URL = "https://raw.githubusercontent.com/roblox234dd-jpg/nexus-hub/main/NexusHub_MM2.lua"

local function log(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    local line = "[NEXUS] " .. table.concat(parts, " ")
    print(line)
    if warn then pcall(warn, line) end
end

log("loader start | executor:", (function()
    local ok, n = pcall(function() return identifyexecutor and identifyexecutor() or "unknown" end)
    return ok and tostring(n) or "unknown"
end)())

local function tryHttpGet(url)
    local ok, body = pcall(function()
        if type(game.HttpGet) == "function" then
            return game.HttpGet(game, url)
        end
        if type(HttpGet) == "function" then
            return HttpGet(url)
        end
        return nil
    end)
    if ok and type(body) == "string" then return body end
    log("HttpGet failed:", ok and "not a string" or body)
    return nil
end

local function tryRequest(url)
    local req = (syn and syn.request) or (http and http.request) or (http and http.get) or http_request or request
    if type(req) ~= "function" then
        log("request: not available")
        return nil
    end
    local ok, res = pcall(req, { Url = url, Method = "GET" })
    if not ok then
        log("request failed:", res)
        return nil
    end
    if type(res) == "table" and type(res.Body) == "string" then return res.Body end
    if type(res) == "string" then return res end
    log("request: unexpected response")
    return nil
end

local urls = {
    URL,
    URL .. "?v=" .. tostring(os.time()),
    "https://cdn.jsdelivr.net/gh/roblox234dd-jpg/nexus-hub@main/NexusHub_MM2.lua",
}

local body = nil
for i, u in ipairs(urls) do
    log("download try " .. i .. ":", u)
    local b = tryHttpGet(u)
    if not b or #b < 100 then
        local b2 = tryRequest(u)
        if b2 and #b2 > 0 then b = b2 end
    end
    if type(b) == "string" and #b > 100 then
        body = b
        log("download OK | bytes:", #b)
        break
    end
    log("download failed | got:", type(b) == "string" and #b or tostring(b))
end

if not body then
    log("FAIL: could not download the script. Check internet / URL.")
    return
end

local fn, err = loadstring(body)
if not fn then
    log("FAIL: loadstring error:", err)
    return
end
log("loadstring OK")

local ok, runErr = pcall(fn)
if not ok then
    log("FAIL: script runtime error:", runErr)
    return
end
log("NEXUS HUB started. Look for the N button / menu. Press RightShift or tap N.")

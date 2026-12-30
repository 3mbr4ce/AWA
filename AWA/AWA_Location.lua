-- AWA: Azeroth Weighing & Assay - where a session takes place.
--
-- Pure logic (no frames). A session keeps a short list of the zones it visited:
--   places = { { mapID, continent, zone, sub, x, y, n, t }, ... }
--   n = items gathered there, x / y = map coordinates in percent (last gather, else last seen)
-- The place with the most gathered items is the session's main location.
local _, AWA = ...
local L = AWA.L or setmetatable({}, { __index = function(_, k) return k end })

local Loc = {}
AWA.Location = Loc

Loc.MAX_PLACES = 12

local TYPES = Enum and Enum.UIMapType or {}
local CONTINENT, ZONE, MICRO, ORPHAN = TYPES.Continent or 2, TYPES.Zone or 3, TYPES.Micro or 5, TYPES.Orphan or 6

local function clean(v, kind)
  if issecretvalue and issecretvalue(v) then return nil end
  if type(v) ~= kind or v == "" then return nil end
  return v
end

local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
  return nil
end

local function mapInfo(id)
  local info = id and call(C_Map and C_Map.GetMapInfo, id)
  return type(info) == "table" and info or nil
end

-- { mapID, continent, zone, sub, x, y } or nil. x / y are missing where the game gives no
-- coordinates (dungeons, some cities).
function Loc.current()
  local id = clean(call(C_Map and C_Map.GetBestMapForUnit, "player"), "number")
  -- caves and other small maps count as the zone around them
  local info = mapInfo(id)
  for _ = 1, 4 do
    local kind = info and clean(info.mapType, "number")
    local up = info and clean(info.parentMapID, "number")
    if not (kind == MICRO or kind == ORPHAN) or not up or up <= 0 then break end
    local parent = mapInfo(up)
    if not parent or clean(parent.mapType, "number") ~= ZONE then break end
    id, info = up, parent
  end
  local place = { mapID = id }
  place.zone = clean(info and info.name, "string") or clean(call(GetRealZoneText), "string")
    or clean(call(GetZoneText), "string")
  if not place.zone then return nil end
  local sub = clean(call(GetSubZoneText), "string")
  if sub and sub ~= place.zone then place.sub = sub end
  local up = info
  for _ = 1, 6 do
    if not up then break end
    if clean(up.mapType, "number") == CONTINENT then
      place.continent = clean(up.name, "string")
      break
    end
    up = mapInfo(clean(up.parentMapID, "number"))
  end
  local pos = id and call(C_Map and C_Map.GetPlayerMapPosition, id, "player")
  if type(pos) == "table" and not (issecretvalue and issecretvalue(pos)) then
    local x, y
    if type(pos.GetXY) == "function" then x, y = call(pos.GetXY, pos) else x, y = pos.x, pos.y end
    x, y = clean(x, "number"), clean(y, "number")
    if x and y and (x > 0 or y > 0) then
      place.x, place.y = math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
    end
  end
  return place
end

local function sameZone(a, b)
  if a.mapID and b.mapID then return a.mapID == b.mapID end
  return a.zone == b.zone
end

local function find(places, place)
  for i, p in ipairs(places) do
    if sameZone(p, place) then return p, i end
  end
end

-- Notes that the player is at `place` and gathered `n` items there (0 = just being there).
function Loc.track(places, place, n)
  if type(places) ~= "table" or not place then return end
  n = n or 0
  local p = find(places, place)
  if not p then
    if #places >= Loc.MAX_PLACES then
      -- full: a zone without any loot makes room
      local drop
      for i, q in ipairs(places) do if (q.n or 0) == 0 then drop = i break end end
      if not drop then return end
      table.remove(places, drop)
    end
    p = { n = 0 }
    places[#places + 1] = p
  end
  -- once something was gathered in a zone, the spot stays where the last gather happened
  if n > 0 or p.n == 0 then
    p.mapID, p.continent, p.zone, p.sub = place.mapID, place.continent, place.zone, place.sub
    p.x, p.y = place.x, place.y
  end
  p.n = p.n + n
  p.t = time()
end

function Loc.copy(places)
  if type(places) ~= "table" or #places == 0 then return nil end
  local out = {}
  for i, p in ipairs(places) do
    out[i] = {}
    for k, v in pairs(p) do out[i][k] = v end
  end
  return out
end

-- Adds the places of another record (merged sessions).
function Loc.merge(into, places)
  if type(places) ~= "table" then return into end
  for _, p in ipairs(places) do
    local have = find(into, p)
    if not have then
      into[#into + 1] = Loc.copy({ p })[1]
    else
      if (p.n or 0) > (have.n or 0) then
        have.sub, have.x, have.y = p.sub, p.x, p.y
      end
      have.n = (have.n or 0) + (p.n or 0)
      have.t = math.max(have.t or 0, p.t or 0)
    end
  end
  return into
end

function Loc.main(places)
  if type(places) ~= "table" then return nil end
  local best
  for _, p in ipairs(places) do
    if not best or (p.n or 0) > (best.n or 0)
      or ((p.n or 0) == (best.n or 0) and (p.t or 0) >= (best.t or 0)) then best = p end
  end
  return best
end

-- The zone name in the language of the client (records may come from another one).
local function zoneName(p)
  local info = mapInfo(p.mapID)
  return clean(info and info.name, "string") or p.zone or "?"
end

function Loc.coords(p)
  if not (p and p.x and p.y) then return nil end
  return string.format("%.1f, %.1f", p.x, p.y)
end

-- "Un'Goro Crater, Fire Plume Ridge (52.1, 48.3)"
function Loc.text(p)
  if not p then return nil end
  local txt = zoneName(p)
  if p.sub then txt = txt .. ", " .. p.sub end
  local c = Loc.coords(p)
  if c then txt = txt .. " (" .. c .. ")" end
  return txt
end

-- The Location of a run, for example "Silithus, The Crystal Vale (26.4, 13.8) and 1 more zone", or nil.
function Loc.summary(places)
  local p = Loc.main(places)
  if not p then return nil end
  local others = 0
  for _, q in ipairs(places) do if q ~= p and (q.n or 0) > 0 then others = others + 1 end end
  if others == 1 then return string.format(L["%s and 1 more zone"], Loc.text(p)) end
  if others > 1 then return string.format(L["%s and %d more zones"], Loc.text(p), others) end
  return Loc.text(p)
end

-- The same without coordinates, for lists: "Silithus, The Crystal Vale"
function Loc.short(places)
  local p = Loc.main(places)
  if not p then return nil end
  return p.sub and (zoneName(p) .. ", " .. p.sub) or zoneName(p)
end

-- Interaction zones for vanta-target. Replaces the PolyZone dependency: targeting only needs to know
-- whether the point the player aims at is inside a zone, which is plain geometry.
--
-- Shapes and options match PolyZone's, so zones registered through the exports behave the same:
--   Circle(center, radius, { name, useZ, debugPoly })
--   Box(center, length, width, { name, heading, minZ, maxZ, debugPoly })   width on local X, length on local Y
--   Poly(points, { name, minZ, maxZ, debugPoly })                           points are 2D (x, y)
--   Entity(entity, { name, useZ, debugPoly })                               box of the entity's model, follows it
--   Combo(zones, { name, debugPoly })                                       inside if inside any of zones

Zone = {}

local sin, cos, rad = math.sin, math.cos, math.rad

local function withinZ(z, minZ, maxZ)
    return (not minZ or z >= minZ) and (not maxZ or z <= maxZ)
end

local function makeZone(shape, options, fields)
    local zone = fields
    zone.shape = shape
    zone.name = options and options.name
    zone.debugPoly = options and options.debugPoly
    zone.data = options and options.data
    zone.destroy = function() end -- nothing to clean up; kept for callers that call :destroy()
    return zone
end

--- Even-odd point-in-polygon test in 2D.
function Zone.PointInPolygon(x, y, points)
    local inside = false
    local j = #points
    for i = 1, #points do
        local xi, yi, xj, yj = points[i].x, points[i].y, points[j].x, points[j].y
        if ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi) + xi) then
            inside = not inside
        end
        j = i
    end
    return inside
end

--- A point relative to a box centre, rotated into the box's own axes (heading in degrees, as GTA uses).
function Zone.ToBoxSpace(px, py, cx, cy, heading)
    local dx, dy = px - cx, py - cy
    if heading == 0 then return dx, dy end
    local h = rad(heading)
    local c, s = cos(h), sin(h)
    return dx * c + dy * s, -dx * s + dy * c
end

function Zone.Circle(center, radius, options)
    options = options or {}
    local useZ = options.useZ
    return makeZone('circle', options, {
        center = center,
        radius = radius,
        isPointInside = function(_, p)
            local dx, dy = p.x - center.x, p.y - center.y
            local dz = useZ and (p.z - center.z) or 0.0
            return dx * dx + dy * dy + dz * dz <= radius * radius
        end,
    })
end

function Zone.Box(center, length, width, options)
    options = options or {}
    local heading = options.heading or 0.0
    local halfLength, halfWidth = length / 2, width / 2
    local minZ, maxZ = options.minZ, options.maxZ
    return makeZone('box', options, {
        center = center,
        length = length,
        width = width,
        heading = heading,
        minZ = minZ,
        maxZ = maxZ,
        isPointInside = function(_, p)
            if not withinZ(p.z, minZ, maxZ) then return false end
            local x, y = Zone.ToBoxSpace(p.x, p.y, center.x, center.y, heading)
            return x >= -halfWidth and x <= halfWidth and y >= -halfLength and y <= halfLength
        end,
        -- corners in world space, for debug drawing
        corners = function()
            local h = rad(heading)
            local c, s = cos(h), sin(h)
            local out = {}
            for i, offset in ipairs({ { -halfWidth, -halfLength }, { halfWidth, -halfLength }, { halfWidth, halfLength }, { -halfWidth, halfLength } }) do
                out[i] = { x = center.x + offset[1] * c - offset[2] * s, y = center.y + offset[1] * s + offset[2] * c }
            end
            return out
        end,
    })
end

function Zone.Poly(points, options)
    options = options or {}
    local minZ, maxZ = options.minZ, options.maxZ
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for i = 1, #points do
        local p = points[i]
        minX, minY = math.min(minX, p.x), math.min(minY, p.y)
        maxX, maxY = math.max(maxX, p.x), math.max(maxY, p.y)
    end
    -- PolyZone gave polygons a 2D centre; a 3D one (at mid height, if known) lets the sprite be drawn
    local z = (minZ and maxZ) and (minZ + maxZ) / 2 or maxZ or minZ or 0.0
    return makeZone('poly', options, {
        points = points,
        minZ = minZ,
        maxZ = maxZ,
        center = vec3((minX + maxX) / 2, (minY + maxY) / 2, z),
        isPointInside = function(_, p)
            if p.x < minX or p.x > maxX or p.y < minY or p.y > maxY then return false end -- cheap reject first
            if not withinZ(p.z, minZ, maxZ) then return false end
            return Zone.PointInPolygon(p.x, p.y, points)
        end,
        corners = function() return points end,
    })
end

function Zone.Entity(entity, options)
    options = options or {}
    local useZ = options.useZ
    local min, max = GetModelDimensions(GetEntityModel(entity))
    local zone = makeZone('entity', options, {
        entity = entity,
        isPointInside = function(_, p)
            if not DoesEntityExist(entity) then return false end
            local o = GetOffsetFromEntityGivenWorldCoords(entity, p.x, p.y, p.z)
            return o.x >= min.x and o.x <= max.x and o.y >= min.y and o.y <= max.y and (not useZ or (o.z >= min.z and o.z <= max.z))
        end,
    })
    -- the centre follows the entity
    return setmetatable(zone, { __index = function(_, key)
        if key == 'center' then return GetEntityCoords(entity) end
    end })
end

local function isCallable(value)
    if type(value) == 'function' then return true end
    local mt = type(value) == 'table' and getmetatable(value)
    return (mt and mt.__call ~= nil) or (type(value) == 'table' and value.__cfx_functionReference ~= nil)
end

-- Zones handed to AddComboZone by other resources arrive through an export as plain data: a PolyZone
-- object loses its methods on the way. Rebuild those from their fields (PolyZone's field names included).
local function normalizeZone(z)
    if isCallable(z.isPointInside) then return z end
    if z.radius then
        return Zone.Circle(z.center, z.radius, { useZ = z.useZ })
    elseif z.length and z.width then
        return Zone.Box(z.center, z.length, z.width, { heading = z.heading or z.offsetRot, minZ = z.minZ, maxZ = z.maxZ })
    elseif z.points then
        return Zone.Poly(z.points, { minZ = z.minZ, maxZ = z.maxZ })
    end
    error('vanta-target: unsupported zone in combo zone')
end

function Zone.Combo(zones, options)
    options = options or {}
    local normalized = {}
    for i = 1, #zones do normalized[i] = normalizeZone(zones[i]) end
    zones = normalized
    local sumX, sumY, sumZ = 0.0, 0.0, 0.0
    for i = 1, #zones do
        local c = zones[i].center
        sumX, sumY, sumZ = sumX + c.x, sumY + c.y, sumZ + (c.z or 0.0)
    end
    local n = math.max(#zones, 1)
    return makeZone('combo', options, {
        zones = zones,
        center = vec3(sumX / n, sumY / n, sumZ / n),
        isPointInside = function(_, p)
            for i = 1, #zones do
                if zones[i]:isPointInside(p) then return true end
            end
            return false
        end,
    })
end

-- Debug drawing for zones created with debugPoly = true. Only runs while such zones exist.
local debugZones = {}

local function drawOutline(corners, z1, z2)
    for i = 1, #corners do
        local a, b = corners[i], corners[i % #corners + 1]
        DrawLine(a.x, a.y, z1, b.x, b.y, z1, 0, 255, 0, 200)
        DrawLine(a.x, a.y, z2, b.x, b.y, z2, 0, 255, 0, 200)
        DrawLine(a.x, a.y, z1, a.x, a.y, z2, 0, 255, 0, 200)
    end
end

function Zone.Debug(zone)
    if not zone.debugPoly then return end
    local wasEmpty = next(debugZones) == nil
    debugZones[zone] = true
    if not wasEmpty then return end
    CreateThread(function()
        while next(debugZones) do
            local pz = GetEntityCoords(PlayerPedId()).z
            for z in pairs(debugZones) do
                if z.corners then
                    drawOutline(z.corners(), z.minZ or pz - 1.0, z.maxZ or pz + 1.0)
                elseif z.shape == 'circle' then
                    DrawMarker(1, z.center.x, z.center.y, z.center.z - 1.0, 0, 0, 0, 0, 0, 0, z.radius * 2, z.radius * 2, 2.0, 0, 255, 0, 80, false, false, 2, false, nil, nil, false)
                end
            end
            Wait(0)
        end
    end)
end

function Zone.StopDebug(zone)
    debugZones[zone] = nil
end

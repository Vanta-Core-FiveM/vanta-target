-- Tests zones.lua (vanta-target's PolyZone replacement) with stock Lua 5.4.
-- Usage (from the repo root): lua tools/test_zones.lua
local failures, passes = 0, 0
local function check(name, cond, detail)
    if cond then passes = passes + 1 else failures = failures + 1; print('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or '')) end
end

function vec2(x, y) return { x = x, y = y } end
function vec3(x, y, z) return { x = x, y = y, z = z } end
local p = vec3

-- fake entity at (100, 200, 30) facing heading 90, model 2 wide (x), 4 long (y), 2 tall (z)
local entityPos, entityHeading = p(100, 200, 30), 90
function GetEntityModel() return 1 end
function GetModelDimensions() return p(-1, -2, -1), p(1, 2, 1) end
function DoesEntityExist() return true end
function GetEntityCoords() return entityPos end
function GetOffsetFromEntityGivenWorldCoords(_, x, y, z)
    local dx, dy = x - entityPos.x, y - entityPos.y
    local h = math.rad(entityHeading)
    return p(dx * math.cos(h) + dy * math.sin(h), -dx * math.sin(h) + dy * math.cos(h), z - entityPos.z)
end

assert(loadfile('zones.lua'))()

-- circle
local c = Zone.Circle(p(0, 0, 10), 2.0, { name = 'c' })
check('circle inside', c:isPointInside(p(1.9, 0, 50)))
check('circle 2D ignores z', c:isPointInside(p(0, 0, -100)))
check('circle outside', not c:isPointInside(p(1.5, 1.5, 10)))
local c3 = Zone.Circle(p(0, 0, 10), 2.0, { useZ = true })
check('circle useZ inside', c3:isPointInside(p(0, 0, 11.9)))
check('circle useZ outside', not c3:isPointInside(p(0, 0, 12.1)))
check('circle keeps name', c.name == 'c')

-- box: width on local X, length on local Y
local b = Zone.Box(p(0, 0, 0), 10, 2, { minZ = -1, maxZ = 3 })
check('box inside', b:isPointInside(p(0.9, 4.9, 0)))
check('box outside width', not b:isPointInside(p(1.1, 0, 0)))
check('box outside length', not b:isPointInside(p(0, 5.1, 0)))
check('box below minZ', not b:isPointInside(p(0, 0, -1.1)))
check('box above maxZ', not b:isPointInside(p(0, 0, 3.1)))

-- rotated 90°: the long side now runs along world X (PolyZone rotates counter-clockwise by heading)
local r = Zone.Box(p(50, 50, 0), 10, 2, { heading = 90 })
check('rotated box long axis on X', r:isPointInside(p(54.5, 50, 0)))
check('rotated box short axis on Y', not r:isPointInside(p(50, 54.5, 0)))
local corners = r.corners()
local minX, maxX = math.huge, -math.huge
for _, v in ipairs(corners) do minX, maxX = math.min(minX, v.x), math.max(maxX, v.x) end
check('rotated box corners span X 45..55', math.abs(minX - 45) < 1e-9 and math.abs(maxX - 55) < 1e-9, minX .. '..' .. maxX)
-- 45°: a point along the rotated length axis is inside, the unrotated axis corner is not
local d = Zone.Box(p(0, 0, 0), 10, 2, { heading = 45 })
check('45° box along rotated axis', d:isPointInside(p(-3, 3, 0)))
check('45° box off axis', not d:isPointInside(p(0, 4, 0)))

-- polygon (concave L shape) with z bounds
local l = Zone.Poly({ vec2(0, 0), vec2(10, 0), vec2(10, 2), vec2(2, 2), vec2(2, 10), vec2(0, 10) }, { minZ = 0, maxZ = 5 })
check('poly inside foot', l:isPointInside(p(8, 1, 1)))
check('poly inside leg', l:isPointInside(p(1, 8, 1)))
check('poly outside notch', not l:isPointInside(p(6, 6, 1)))
check('poly outside z', not l:isPointInside(p(1, 1, 6)))
check('poly outside bounds', not l:isPointInside(p(-1, 1, 1)))
check('poly centre is 3D at mid height', l.center.x == 5 and l.center.y == 5 and l.center.z == 2.5)
check('poly without z has a centre z', Zone.Poly({ vec2(0, 0), vec2(1, 0), vec2(0, 1) }).center.z == 0.0)

-- entity: box of the model, follows the entity
local e = Zone.Entity(42, { name = 'e' })
check('entity centre follows', e.center == entityPos)
check('entity inside along its length', e:isPointInside(p(98.5, 200, 30)))   -- facing 90: length runs along X
check('entity outside its width', not e:isPointInside(p(100, 201.5, 30)))
entityPos = p(0, 0, 0)
check('entity moved', e:isPointInside(p(-1.5, 0, 0)) and e.center.x == 0)
local ez = Zone.Entity(42, { useZ = true })
check('entity useZ above', not ez:isPointInside(p(0, 0, 1.5)))

-- combo, including plain-data zones as they arrive through an export (PolyZone field names)
local combo = Zone.Combo({
    Zone.Circle(p(0, 0, 0), 1),
    { center = p(20, 0, 0), length = 4, width = 2, offsetRot = 0, minZ = -1, maxZ = 1 }, -- a PolyZone BoxZone as data
    { points = { vec2(40, 0), vec2(42, 0), vec2(41, 2) } },                              -- a PolyZone as data
}, { name = 'combo' })
check('combo first', combo:isPointInside(p(0.5, 0, 0)))
check('combo rebuilt box', combo:isPointInside(p(20, 1.9, 0)) and not combo:isPointInside(p(20, 1.9, 2)))
check('combo rebuilt poly', combo:isPointInside(p(41, 0.5, 0)))
check('combo outside', not combo:isPointInside(p(10, 10, 0)))
check('combo name', combo.name == 'combo')
check('combo rejects unknown shapes', not pcall(Zone.Combo, { { foo = 1 } }, {}))

-- destroy exists and does nothing (registration's RemoveZone and old callers use it)
check('destroy is callable', pcall(b.destroy, b))

print(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)

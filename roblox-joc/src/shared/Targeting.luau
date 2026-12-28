-- Alege ce lovesti: cea mai apropiata tinta. O folosesc si serverul (decide), si ecranul jucatorului (evidentiaza).
local Config = require(script.Parent.Config)

local Targeting = {}

function Targeting.distance(part: BasePart, point: Vector3): number
	local p = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	local dx = math.max(math.abs(p.X) - half.X, 0)
	local dy = math.max(math.abs(p.Y) - half.Y, 0)
	local dz = math.max(math.abs(p.Z) - half.Z, 0)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Tintele au atributele Zone (zona necesara) si Alive (se poate lovi acum).
function Targeting.nearest(targets: { Instance }, point: Vector3, zone: number): BasePart?
	local best: BasePart? = nil
	local bestDistance = Config.Reach
	for _, target in targets do
		local part = target :: BasePart
		local needed = part:GetAttribute("Zone") :: number?
		if part:GetAttribute("Alive") == true and needed ~= nil and needed <= zone then
			local distance = Targeting.distance(part, point)
			if distance <= bestDistance then
				best = part
				bestDistance = distance
			end
		end
	end
	return best
end

return Targeting

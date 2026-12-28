-- Construieste harta din blocuri simple (greybox). Arta vine dupa ce bucla e distractiva.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))

local HALF_WIDTH = 60
local ZONE_LENGTH = 80
local FIRST_ZONE_Z = -20 -- zonele merg spre -Z, piata e spre +Z
local PLAZA_END_Z = 100

local MapBuilder = {}

local function makePart(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Color = color
	part.Parent = parent
	return part
end

local function makeSign(part: BasePart, text: string, height: number, maxDistance: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(220, 56)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = maxDistance
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 20
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

local function makePrompt(part: BasePart, action: string, object: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

local function makeTreasure(parent: Instance, info: Config.TreasureInfo, x: number, z: number): Part
	local part = makePart(parent, info.name, info.size, Vector3.new(x, info.size.Y / 2, z), info.color)
	part:SetAttribute("Zone", info.zone)
	part:SetAttribute("Alive", true)

	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromOffset(80, 12)
	gui.StudsOffsetWorldSpace = Vector3.new(0, info.size.Y / 2 + 1.5, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 60
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 220, 100)
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = part
	return part
end

export type Built = {
	treasures: { { part: Part, info: Config.TreasureInfo } },
	targets: Folder,
	vault: Part,
	sellPads: { Part },
	shopPrompt: ProximityPrompt,
	gatePrompts: { [number]: ProximityPrompt },
}

function MapBuilder.build(): Built
	local map = Instance.new("Folder")
	map.Name = "Map"
	local targets = Instance.new("Folder")
	targets.Name = "Targets"
	targets.Parent = map
	local gates = Instance.new("Folder")
	gates.Name = "Gates"
	gates.Parent = map

	local wallColor = Color3.fromRGB(65, 68, 78)
	local endZ = FIRST_ZONE_Z - ZONE_LENGTH * #Config.Zones
	local length = PLAZA_END_Z - endZ
	local middleZ = (PLAZA_END_Z + endZ) / 2
	for _, side in { -1, 1 } do
		makePart(
			map,
			"SideWall",
			Vector3.new(4, 40, length),
			Vector3.new(side * (HALF_WIDTH + 2), 20, middleZ),
			wallColor
		)
	end
	makePart(map, "BackWall", Vector3.new(HALF_WIDTH * 2 + 8, 40, 4), Vector3.new(0, 20, PLAZA_END_Z + 2), wallColor)
	makePart(map, "EndWall", Vector3.new(HALF_WIDTH * 2 + 8, 40, 4), Vector3.new(0, 20, endZ - 2), wallColor)

	-- Piata: aparitie, vanzare, magazin, seif
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "Spawn"
	spawnPad.Anchored = true
	spawnPad.Neutral = true
	spawnPad.Duration = 0
	spawnPad.Size = Vector3.new(14, 1, 14)
	spawnPad.CFrame = CFrame.new(0, 0.5, 20) -- cu fata spre prima zona (-Z)
	spawnPad.Color = Color3.fromRGB(210, 215, 225)
	spawnPad.Parent = map

	local sellPads = {}
	local function addSellPad(x: number, z: number)
		local pad =
			makePart(map, "SellPad", Vector3.new(16, 1, 16), Vector3.new(x, 0.5, z), Color3.fromRGB(60, 200, 90))
		pad.Material = Enum.Material.Neon
		makeSign(pad, "SELL\nstand here", 7, 160)
		table.insert(sellPads, pad)
	end
	addSellPad(-32, 10)

	local shop = makePart(map, "Shop", Vector3.new(10, 9, 5), Vector3.new(32, 4.5, 10), Color3.fromRGB(70, 130, 240))
	makeSign(shop, "TOOL SHOP", 8, 160)
	local shopPrompt = makePrompt(shop, "Buy", "Next tool")

	local vaultSize = Config.Vault.size
	local vault = makePart(
		targets,
		"Vault",
		vaultSize,
		Vector3.new(0, vaultSize.Y / 2, PLAZA_END_Z - vaultSize.Z / 2 - 6),
		Color3.fromRGB(150, 155, 170)
	)
	vault.Material = Enum.Material.DiamondPlate
	vault:SetAttribute("Zone", 1)
	vault:SetAttribute("Alive", true)
	makeSign(vault, "GIANT VAULT", vaultSize.Y / 2 + 4, 400)
	local door = makePart(
		map,
		"VaultDoor",
		Vector3.new(2, 24, 24),
		Vector3.new(0, 14, PLAZA_END_Z - vaultSize.Z - 7),
		Color3.fromRGB(255, 200, 60)
	)
	door.Shape = Enum.PartType.Cylinder
	door.CFrame *= CFrame.Angles(0, math.pi / 2, 0)
	door.Material = Enum.Material.Metal

	-- Zonele cu comori
	local treasures = {}
	local gatePrompts = {}
	local random = Random.new(7) -- aceeasi asezare de fiecare data
	for zoneIndex, zone in Config.Zones do
		local startZ = FIRST_ZONE_Z - ZONE_LENGTH * (zoneIndex - 1)
		makePart(
			map,
			"Floor" .. zoneIndex,
			Vector3.new(HALF_WIDTH * 2, 0.4, ZONE_LENGTH),
			Vector3.new(0, 0.2, startZ - ZONE_LENGTH / 2),
			zone.color
		)

		if zoneIndex > 1 then
			local gate = makePart(
				gates,
				"Gate" .. zoneIndex,
				Vector3.new(HALF_WIDTH * 2, 24, 2),
				Vector3.new(0, 12, startZ),
				Color3.fromRGB(230, 70, 70)
			)
			gate.Transparency = 0.45
			gate:SetAttribute("Zone", zoneIndex)
			local post = makePart(
				map,
				"GatePost" .. zoneIndex,
				Vector3.new(4, 5, 4),
				Vector3.new(0, 2.5, startZ + 6),
				Color3.fromRGB(255, 200, 60)
			)
			makeSign(post, `{zone.name}\n${Format(zone.price)}`, 6, 140)
			gatePrompts[zoneIndex] = makePrompt(post, "Open", `{zone.name} ${Format(zone.price)}`)
			addSellPad(-46, startZ - 14)
		end

		-- Grila de locuri, amestecata, ca sa nu se suprapuna comorile
		local spots = {}
		for column = 0, 5 do
			for row = 0, 3 do
				local x, z = -45 + column * 18, startZ - 14 - row * 17
				local onSellPad = zoneIndex > 1 and column == 0 and row == 0
				if not onSellPad then
					table.insert(spots, Vector3.new(x + random:NextNumber(-3, 3), 0, z + random:NextNumber(-3, 3)))
				end
			end
		end
		random:Shuffle(spots)
		for _, info in Config.Treasures do
			if info.zone == zoneIndex then
				for _ = 1, info.count do
					local spot = table.remove(spots) :: Vector3
					local part = makeTreasure(targets, info, spot.X, spot.Z)
					table.insert(treasures, { part = part, info = info })
				end
			end
		end
	end

	map.Parent = Workspace
	return {
		treasures = treasures,
		targets = targets,
		vault = vault,
		sellPads = sellPads,
		shopPrompt = shopPrompt,
		gatePrompts = gatePrompts,
	}
end

return MapBuilder

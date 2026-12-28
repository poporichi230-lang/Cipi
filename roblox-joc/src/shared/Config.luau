-- Toate cifrele jocului stau aici. Schimbi o cifra, apoi rulezi testele (vezi PLAN.md).
export type ToolInfo = { name: string, damage: number, price: number, bag: number, vaultReward: number, color: Color3 }
export type ZoneInfo = { name: string, price: number, color: Color3 }
export type TreasureInfo = {
	name: string,
	zone: number,
	hp: number,
	value: number,
	count: number,
	size: Vector3,
	color: Color3,
}

local Config = {}

Config.SwingCooldown = 0.4 -- secunde intre doua lovituri
Config.Reach = 11 -- cat de departe ajunge unealta (studs)
Config.TreasureRespawn = 7

-- Unealta mai buna = lovesti mai tare si cari mai mult.
Config.Tools = {
	{ name = "Rusty Hammer", damage = 1, price = 0, bag = 50, vaultReward = 40, color = Color3.fromRGB(150, 95, 60) },
	{
		name = "Steel Hammer",
		damage = 3,
		price = 45,
		bag = 150,
		vaultReward = 120,
		color = Color3.fromRGB(170, 180, 190),
	},
	{
		name = "Gold Pickaxe",
		damage = 8,
		price = 350,
		bag = 500,
		vaultReward = 450,
		color = Color3.fromRGB(255, 200, 40),
	},
	{
		name = "Power Drill",
		damage = 22,
		price = 2200,
		bag = 2000,
		vaultReward = 1800,
		color = Color3.fromRGB(235, 90, 50),
	},
	{
		name = "Jackhammer",
		damage = 60,
		price = 14000,
		bag = 8000,
		vaultReward = 8000,
		color = Color3.fromRGB(60, 140, 255),
	},
	{
		name = "Laser Cutter",
		damage = 170,
		price = 80000,
		bag = 40000,
		vaultReward = 35000,
		color = Color3.fromRGB(190, 80, 255),
	},
} :: { ToolInfo }

Config.Zones = {
	{ name = "Back Alley", price = 0, color = Color3.fromRGB(105, 125, 110) },
	{ name = "City Bank", price = 600, color = Color3.fromRGB(95, 125, 170) },
	{ name = "Gold Casino", price = 9000, color = Color3.fromRGB(170, 120, 60) },
} :: { ZoneInfo }

Config.Treasures = {
	{
		name = "Coin Jar",
		zone = 1,
		hp = 3,
		value = 5,
		count = 10,
		size = Vector3.new(3, 3, 3),
		color = Color3.fromRGB(255, 190, 70),
	},
	{
		name = "Cash Box",
		zone = 1,
		hp = 8,
		value = 15,
		count = 6,
		size = Vector3.new(4, 3, 3),
		color = Color3.fromRGB(85, 190, 95),
	},
	{
		name = "Cash Register",
		zone = 2,
		hp = 30,
		value = 65,
		count = 10,
		size = Vector3.new(4, 4, 3),
		color = Color3.fromRGB(70, 160, 220),
	},
	{
		name = "Steel Safe",
		zone = 2,
		hp = 80,
		value = 190,
		count = 6,
		size = Vector3.new(5, 5, 5),
		color = Color3.fromRGB(125, 135, 150),
	},
	{
		name = "Slot Machine",
		zone = 3,
		hp = 300,
		value = 800,
		count = 10,
		size = Vector3.new(4, 7, 4),
		color = Color3.fromRGB(220, 60, 90),
	},
	{
		name = "Gold Safe",
		zone = 3,
		hp = 800,
		value = 2300,
		count = 6,
		size = Vector3.new(6, 6, 6),
		color = Color3.fromRGB(255, 205, 50),
	},
} :: { TreasureInfo }

-- Seiful urias: orice lovitura conteaza la fel, indiferent de unealta, ca sa ajute si incepatorii.
Config.Vault = {
	baseHits = 40,
	extraHitsPerPlayer = 25,
	maxHits = 400,
	minHitsForReward = 5,
	closedSeconds = 90,
	size = Vector3.new(44, 34, 14),
}

return Config

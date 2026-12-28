-- Bucla de baza: spargi -> vinzi -> unealta mai buna -> zona noua, plus seiful urias al serverului.
-- Ecranul jucatorului nu trimite nicio suma: serverul primeste doar "am apasat" si calculeaza tot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Targeting = require(Shared:WaitForChild("Targeting"))
local MapBuilder = require(script:WaitForChild("MapBuilder"))
local PlayerState = require(script:WaitForChild("PlayerState"))
local ToolBuilder = require(script:WaitForChild("ToolBuilder"))
local VaultRound = require(script:WaitForChild("VaultRound"))

-- Doar server -> ecran (mesaje scurte de tip "+15$")
local feedback = Instance.new("RemoteEvent")
feedback.Name = "Feedback"
feedback.Parent = ReplicatedStorage

local map = MapBuilder.build()
local states: { [Player]: PlayerState.State } = {}

type Treasure = { part: Part, info: Config.TreasureInfo, hp: number, damageBy: { [Player]: number } }
local treasures: { [Instance]: Treasure } = {}
for _, entry in map.treasures do
	treasures[entry.part] = { part = entry.part, info = entry.info, hp = entry.info.hp, damageBy = {} }
end

local function say(player: Player, kind: string, text: string | number)
	feedback:FireClient(player, kind, text)
end

local function publish(player: Player)
	local state = states[player]
	if not state then
		return
	end
	player:SetAttribute("Cash", state.cash)
	player:SetAttribute("Bag", state.bag)
	player:SetAttribute("BagMax", PlayerState.bagMax(state))
	player:SetAttribute("ToolLevel", state.tool)
	player:SetAttribute("ZoneLevel", state.zone)
	local stats = player:FindFirstChild("leaderstats")
	local cash = stats and stats:FindFirstChild("Cash")
	if cash then
		(cash :: IntValue).Value = state.cash
	end
end

-- Pozitia jucatorului, sau nimic daca e mort ori inca se incarca.
local function positionOf(player: Player): Vector3?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end
	return (root :: BasePart).CFrame.Position
end

---------------------------------------------------------------- comori

local function setTreasureVisible(treasure: Treasure, visible: boolean)
	local part = treasure.part
	part:SetAttribute("Alive", visible)
	part.Transparency = if visible then 0 else 1
	part.CanCollide = visible
	local health = part:FindFirstChild("Health") :: BillboardGui
	health.Enabled = false
end

local function hitTreasure(player: Player, state: PlayerState.State, treasure: Treasure)
	if PlayerState.bagFull(state) then
		say(player, "full", "Bag full! Go SELL")
		return
	end
	local damage = math.min(Config.Tools[state.tool].damage, treasure.hp)
	treasure.hp -= damage
	treasure.damageBy[player] = (treasure.damageBy[player] or 0) + damage

	local health = treasure.part:FindFirstChild("Health") :: BillboardGui
	local back = health:FindFirstChild("Back") :: Frame
	local fill = back:FindFirstChild("Fill") :: Frame
	health.Enabled = true
	fill.Size = UDim2.fromScale(treasure.hp / treasure.info.hp, 1)
	if treasure.hp > 0 then
		return
	end

	for who, share in PlayerState.split(treasure.info.value, treasure.damageBy) do
		local whoState = states[who]
		if whoState then
			local added = PlayerState.addLoot(whoState, share)
			if added > 0 then
				say(who, "loot", added)
			end
			publish(who)
		end
	end
	setTreasureVisible(treasure, false)
	task.delay(Config.TreasureRespawn, function()
		treasure.hp = treasure.info.hp
		treasure.damageBy = {}
		setTreasureVisible(treasure, true)
	end)
end

---------------------------------------------------------------- seiful urias

local round = VaultRound.new()
local vault = map.vault

local function publishVault()
	vault:SetAttribute("Hits", round.done)
	vault:SetAttribute("HitsNeeded", round.needed or VaultRound.hitsNeeded(#Players:GetPlayers()))
end

local function hitVault(player: Player)
	local cracked = VaultRound.hit(round, player, #Players:GetPlayers())
	publishVault()
	if not cracked then
		return
	end
	for _, winner in VaultRound.winners(round) do
		local state = states[winner]
		if state then
			local reward = Config.Tools[state.tool].vaultReward
			state.cash += reward
			say(winner, "vault", reward)
			publish(winner)
		end
	end
	vault:SetAttribute("Alive", false)
	vault.Transparency = 0.6
	task.spawn(function()
		for left = Config.Vault.closedSeconds, 1, -1 do
			vault:SetAttribute("OpensIn", left)
			task.wait(1)
		end
		round = VaultRound.new()
		vault:SetAttribute("OpensIn", 0)
		vault.Transparency = 0
		vault:SetAttribute("Alive", true)
		publishVault()
	end)
end

---------------------------------------------------------------- lovitura

local function swing(player: Player)
	local state = states[player]
	local position = positionOf(player)
	if not state or not position then
		return
	end
	local target = Targeting.nearest(map.targets:GetChildren(), position, state.zone)
	if not target then
		return
	end
	if target == vault then
		hitVault(player)
	else
		hitTreasure(player, state, treasures[target])
	end
end

local swingLoops: { [Player]: { held: boolean, queued: boolean } } = {}

-- O apasare = o lovitura; tinut apasat = lovituri la rand. Oricat de repede apesi, ritmul il da serverul.
local function startSwinging(player: Player)
	local loop = swingLoops[player]
	if loop then
		loop.held = true
		loop.queued = true
		return
	end
	loop = { held = true, queued = true }
	swingLoops[player] = loop
	while (loop.held or loop.queued) and states[player] do
		loop.queued = false
		local character = player.Character
		local tool = character and character:FindFirstChildOfClass("Tool")
		if not tool then
			break
		end
		local animation = Instance.new("StringValue") -- semnalul standard Roblox pentru animatia de lovire
		animation.Name = "toolanim"
		animation.Value = "Slash"
		animation.Parent = tool
		swing(player)
		task.wait(Config.SwingCooldown)
		animation:Destroy()
	end
	swingLoops[player] = nil
end

local function stopSwinging(player: Player)
	local loop = swingLoops[player]
	if loop then
		loop.held = false
	end
end

local function giveTool(player: Player)
	local state = states[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not state or not character or not humanoid then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, container in { character :: Instance, backpack :: Instance? } do
		for _, item in container:GetChildren() do
			if item:IsA("Tool") then
				item:Destroy()
			end
		end
	end
	stopSwinging(player)
	local tool = ToolBuilder(state.tool)
	tool.Activated:Connect(function()
		startSwinging(player)
	end)
	tool.Deactivated:Connect(function()
		stopSwinging(player)
	end)
	tool.Unequipped:Connect(function()
		stopSwinging(player)
	end)
	tool.Parent = character -- direct in mana
end

---------------------------------------------------------------- vanzare si cumparare

local function isNear(player: Player, part: BasePart, reach: number): boolean
	local position = positionOf(player)
	return position ~= nil and Targeting.distance(part, position) <= reach
end

local function sellCheck()
	for player, state in states do
		if state.bag > 0 then
			for _, pad in map.sellPads do
				if isNear(player, pad, 5) then
					say(player, "sold", PlayerState.sell(state))
					publish(player)
					break
				end
			end
		end
	end
end

local function onPrompt(
	prompt: ProximityPrompt,
	buy: (PlayerState.State) -> (boolean, string),
	after: ((Player) -> ())?
)
	prompt.Triggered:Connect(function(player: Player)
		local state = states[player]
		if not state or not isNear(player, prompt.Parent :: BasePart, prompt.MaxActivationDistance + 4) then
			return
		end
		local ok, text = buy(state)
		if ok then
			say(player, "bought", text)
			publish(player)
			if after then
				after(player)
			end
		else
			say(player, "denied", text)
		end
	end)
end

onPrompt(map.shopPrompt, PlayerState.buyNextTool, giveTool)
for zone, prompt in map.gatePrompts do
	onPrompt(prompt, function(state)
		return PlayerState.buyZone(state, zone)
	end)
end

---------------------------------------------------------------- jucatori

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	states[player] = PlayerState.new()
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local cash = Instance.new("IntValue")
	cash.Name = "Cash"
	cash.Parent = stats
	stats.Parent = player
	publish(player)
	publishVault()

	local function onCharacter(character: Model)
		character:WaitForChild("Humanoid")
		character:WaitForChild("HumanoidRootPart")
		if player.Character == character then
			giveTool(player)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
	swingLoops[player] = nil
end)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

publishVault()
while true do
	task.wait(0.25)
	sellCheck()
end

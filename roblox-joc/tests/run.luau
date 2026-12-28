-- Testele jocului, fara Roblox Studio. Ruleaza din folderul roblox-joc:  lune run tests/run
-- 1) regulile (bani, sac, seif)  2) ritmul progresului  3) scripturile reale, pe un Roblox simulat
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local realTask = require("@lune/task")

local failures, checks = 0, 0
local function check(ok: any, what: string)
	checks += 1
	if not ok then
		failures += 1
		print("  PICAT: " .. what)
	end
end
local function section(name: string)
	print("== " .. name)
end

---------------------------------------------------------------- Roblox simulat
-- Instantele sunt cele adevarate din Lune, deci un nume gresit de clasa sau proprietate da eroare.
-- Adaugam peste ele semnale, ceas si jucatori.

local clock = 0
local sleeping = {} :: { { at: number, thread: thread } }
local scriptErrors = {} :: { string }

local function resume(thread: thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		table.insert(scriptErrors, tostring(err) .. "\n" .. debug.traceback(thread))
	end
end
local fakeTask = {}
function fakeTask.wait(seconds: number?)
	local start = clock
	table.insert(sleeping, { at = clock + math.max(seconds or 0, 0.01), thread = coroutine.running() })
	coroutine.yield()
	return clock - start
end
function fakeTask.spawn(f: any, ...)
	local thread = if type(f) == "thread" then f else coroutine.create(f)
	resume(thread, ...)
	return thread
end
function fakeTask.delay(seconds: number, f: any)
	table.insert(sleeping, { at = clock + seconds, thread = coroutine.create(f) })
end
local function advance(seconds: number)
	local goal = clock + seconds
	while true do
		table.sort(sleeping, function(a, b)
			return a.at < b.at
		end)
		local first = sleeping[1]
		if not first or first.at > goal then
			break
		end
		table.remove(sleeping, 1)
		clock = first.at
		resume(first.thread)
	end
	clock = goal
end

local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(f)
		table.insert(self.handlers, f)
		return { Disconnect = function() end }
	end
	signal.Once = signal.Connect
	function signal:Fire(...)
		for _, f in table.clone(self.handlers) do
			fakeTask.spawn(f, ...)
		end
	end
	return signal
end

local EVENTS = {}
for _, name in
	{
		"PlayerAdded",
		"PlayerRemoving",
		"CharacterAdded",
		"Activated",
		"Deactivated",
		"Unequipped",
		"Triggered",
		"AttributeChanged",
		"ChildAdded",
		"OnClientEvent",
		"Heartbeat",
		"Completed",
	}
do
	EVENTS[name] = true
end

local wrappers = {} :: { [any]: any }
local natives = setmetatable({}, { __mode = "k" }) :: any
local extras = {} :: { [any]: { [string]: any } }
local wrap

local function unwrap(value: any): any
	return natives[value] or value
end

local METHODS = {}
function METHODS.FindFirstChild(self, name)
	return wrap(natives[self]:FindFirstChild(name))
end
function METHODS.FindFirstChildOfClass(self, name)
	return wrap(natives[self]:FindFirstChildOfClass(name))
end
function METHODS.WaitForChild(self, name)
	local child = natives[self]:FindFirstChild(name)
	assert(child, `WaitForChild ar astepta la nesfarsit: {name}`)
	return wrap(child)
end
function METHODS.GetChildren(self)
	local list = {}
	for _, child in natives[self]:GetChildren() do
		table.insert(list, wrap(child))
	end
	return list
end
function METHODS.SetAttribute(self, name, value)
	natives[self]:SetAttribute(name, value)
	self.AttributeChanged:Fire(name)
end
function METHODS.GetAttribute(self, name)
	return natives[self]:GetAttribute(name)
end
function METHODS.IsA(self, name)
	return natives[self]:IsA(name)
end
function METHODS.Destroy(self)
	natives[self]:Destroy()
end

function wrap(native: any): any
	if native == nil then
		return nil
	end
	-- Lune da alt obiect la fiecare citire, dar egalitatea e pe instanta: cautam dupa egalitate
	for known, wrapper in wrappers do
		if known == native then
			return wrapper
		end
	end
	local wrapper = setmetatable({}, {
		__index = function(self, key)
			local extra = extras[self]
			if extra[key] ~= nil then
				return extra[key]
			end
			if EVENTS[key] then
				extra[key] = newSignal()
				return extra[key]
			end
			if METHODS[key] then
				return METHODS[key]
			end
			local value = native[key]
			return if typeof(value) == "Instance" then wrap(value) else value
		end,
		__newindex = function(_, key, value)
			native[key] = unwrap(value)
		end,
		__tostring = function()
			return native.Name
		end,
	})
	natives[wrapper] = native
	extras[wrapper] = {}
	wrappers[native] = wrapper
	return wrapper
end

local function newInstance(class: string)
	return wrap(roblox.Instance.new(class))
end

-- Tipurile Roblox pe care Lune nu le are
local randomLib = {
	new = function(seed: number)
		math.randomseed(seed)
		local object = {}
		function object:NextNumber(a, b)
			return a + math.random() * (b - a)
		end
		function object:Shuffle(list)
			for i = #list, 2, -1 do
				local j = math.random(i)
				list[i], list[j] = list[j], list[i]
			end
		end
		return object
	end,
}

local place = roblox.deserializePlace(fs.readFile("VaultBreakers.rbxl"))
local services = {} :: { [string]: any }
local fakeGame = {}
function fakeGame:GetService(name: string)
	if not services[name] then
		services[name] = wrap(place:FindFirstChildOfClass(name) or place:GetService(name))
	end
	return services[name]
end
fakeGame = fakeGame :: any

local loaded = {} :: { [any]: any }
local function environmentFor(scriptObject: any)
	local env = {} :: any
	env.script = scriptObject
	env.game = fakeGame
	env.task = fakeTask
	env.os = setmetatable({
		clock = function()
			return clock
		end,
	}, { __index = os })
	env.Instance = { new = newInstance }
	env.Random = randomLib
	env.TweenInfo = {
		new = function(...)
			return { ... }
		end,
	}
	for _, name in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Enum" } do
		env[name] = (roblox :: any)[name]
	end
	env.require = function(module)
		if loaded[module] == nil then
			loaded[module] = luau.load(natives[module].Source, {
				debugName = module.Name,
				environment = environmentFor(module),
			})()
		end
		return loaded[module]
	end
	return env
end
local function start(scriptObject: any)
	fakeTask.spawn(luau.load(natives[scriptObject].Source, {
		debugName = scriptObject.Name,
		environment = environmentFor(scriptObject),
	}))
end

local ReplicatedStorage = fakeGame:GetService("ReplicatedStorage")
local Players = fakeGame:GetService("Players")
local Workspace = fakeGame:GetService("Workspace")
local serverScript = fakeGame:GetService("ServerScriptService"):FindFirstChild("Server")
local clientScript =
	fakeGame:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")
local requireModule = environmentFor(serverScript).require
local Shared = ReplicatedStorage:FindFirstChild("Shared")
local Config = requireModule(Shared:FindFirstChild("Config"))
local Format = requireModule(Shared:FindFirstChild("Format"))
local PlayerState = requireModule(serverScript:FindFirstChild("PlayerState"))
local VaultRound = requireModule(serverScript:FindFirstChild("VaultRound"))

---------------------------------------------------------------- 1) reguli

section("Reguli")
do
	local state = PlayerState.new()
	check(PlayerState.addLoot(state, 30) == 30, "prada intra in sac")
	check(PlayerState.addLoot(state, 30) == 20 and PlayerState.bagFull(state), "sacul nu trece de limita")
	check(not PlayerState.buyNextTool(state) and state.tool == 1, "fara bani nu cumperi")
	check(PlayerState.sell(state) == 50 and state.cash == 50 and state.bag == 0, "vanzarea goleste sacul")
	check(PlayerState.sell(state) == 0 and state.cash == 50, "a doua vanzare nu dubleaza banii")
	check(PlayerState.buyNextTool(state) and state.cash == 5 and state.tool == 2, "cumpararea ia exact pretul")
	check(not PlayerState.buyZone(state, 3), "nu sari peste zone")
	check(not PlayerState.buyZone(state, 99), "zona inexistenta e refuzata")
	state.tool, state.cash = #Config.Tools, 1e9
	check(not PlayerState.buyNextTool(state) and state.cash == 1e9, "la ultima unealta nu se iau bani")

	local shares = PlayerState.split(100, { a = 1, b = 2 })
	check(shares.a == 33 and shares.b == 66, "comoara se imparte dupa lovituri")

	local round = VaultRound.new()
	for _ = 1, 4 do
		VaultRound.hit(round, "putin", 2)
	end
	local cracked = 0
	for _ = 1, 200 do
		if VaultRound.hit(round, "mult", 2) then
			cracked += 1
		end
	end
	check(cracked == 1, "seiful se sparge o singura data")
	check(round.done == VaultRound.hitsNeeded(2), "seiful cere numarul corect de lovituri")
	local winners = VaultRound.winners(round)
	check(#winners == 1 and winners[1] == "mult", "premiul cere minimum de lovituri")
	check(Format(999) == "999" and Format(1000) == "1K" and Format(14999) == "14.9K", "cifrele scurte")
end

---------------------------------------------------------------- 2) ritm

section("Ritm estimat (un jucator care sparge fara pauza; 2 s mers intre comori, 15 s drum la vanzare)")
do
	local state, seconds = PlayerState.new(), 0
	local last = 0
	local function report(what: string)
		print(string.format("  %5.1f min  (+%.1f)  %s", seconds / 60, (seconds - last) / 60, what))
		last = seconds
	end
	while state.tool < #Config.Tools and seconds < 6 * 3600 do
		local best, bestRate = nil :: any, 0
		for _, info in Config.Treasures do
			if info.zone <= state.zone then
				local time = math.ceil(info.hp / Config.Tools[state.tool].damage) * Config.SwingCooldown + 2
				if info.value / time > bestRate then
					best, bestRate = { info = info, time = time }, info.value / time
				end
			end
		end
		while not PlayerState.bagFull(state) do
			PlayerState.addLoot(state, best.info.value)
			seconds += best.time
			local zone = Config.Zones[state.zone + 1]
			local goal = math.min(Config.Tools[state.tool + 1].price, if zone then zone.price else math.huge)
			if state.cash + state.bag >= goal then
				break
			end
		end
		PlayerState.sell(state)
		seconds += 15
		while true do
			local zoneOk, zoneName = PlayerState.buyZone(state, state.zone + 1)
			if zoneOk then
				report("zona: " .. zoneName)
			end
			local toolOk, toolName = PlayerState.buyNextTool(state)
			if toolOk then
				report("unealta: " .. toolName)
				if state.tool == 2 then
					check(seconds <= 60, "prima unealta vine in cel mult un minut")
				end
			end
			if not zoneOk and not toolOk then
				break
			end
			if state.tool == #Config.Tools then
				break
			end
		end
	end
	check(state.tool == #Config.Tools, "tot continutul se poate termina")
	check(seconds > 15 * 60 and seconds < 60 * 60, "continutul tine intre 15 si 60 de minute")
end

---------------------------------------------------------------- 3) scripturile reale

section("Jocul intreg, pe Roblox simulat")
local sent = {} :: { { player: any, kind: string, value: any } }
METHODS.FireClient = function(self, player, kind, value)
	table.insert(sent, { player = player, kind = kind, value = value })
	self.OnClientEvent:Fire(kind, value)
end
local online = {} :: { any }
extras[Players].GetPlayers = function()
	return table.clone(online)
end
extras[Workspace].Name = "Workspace"

local function join(name: string)
	local player = newInstance("Player")
	player.Name = name
	for _, class in { "Backpack", "PlayerGui" } do
		local child = newInstance(class)
		child.Name = class
		child.Parent = player
	end
	local character = newInstance("Model")
	local humanoid = newInstance("Humanoid")
	humanoid.Parent = character
	extras[humanoid].Health = 100
	local root = newInstance("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = roblox.CFrame.new(0, 3, 20)
	root.Parent = character
	extras[player].Character = character
	table.insert(online, player)
	Players.PlayerAdded:Fire(player)
	return player, root, humanoid
end
local function moveTo(root: any, part: any)
	local position = part.CFrame.Position
	root.CFrame = roblox.CFrame.new(position.X, 3, position.Z)
end
local function tap(player: any)
	local tool = player.Character:FindFirstChildOfClass("Tool")
	assert(tool, "jucatorul nu are unealta in mana")
	tool.Activated:Fire()
	tool.Deactivated:Fire()
end
local function count(kind: string): number
	local n = 0
	for _, message in sent do
		if message.kind == kind then
			n += 1
		end
	end
	return n
end

start(serverScript)
advance(0.5)
local map = Workspace:FindFirstChild("Map")
check(map ~= nil, "harta se construieste")
local targets = map:FindFirstChild("Targets")
local vault = targets:FindFirstChild("Vault")
check(#targets:GetChildren() == 49, "48 de comori si un seif")

local ana, anaRoot, anaHumanoid = join("Ana")
check(ana.Character:FindFirstChildOfClass("Tool") ~= nil, "primesti unealta in mana la intrare")

-- Ecranul porneste pe acelasi jucator
extras[Players].LocalPlayer = ana
extras[fakeGame:GetService("StarterGui")].SetCoreGuiEnabled = function() end
extras[fakeGame:GetService("TweenService")].Create = function()
	return { Completed = newSignal(), Play = function() end }
end
local Heartbeat = newSignal()
extras[fakeGame:GetService("RunService")].Heartbeat = Heartbeat
start(clientScript)
local hud = ana:FindFirstChild("PlayerGui"):FindFirstChild("HUD")
check(hud ~= nil and hud:FindFirstChild("Cash").Text == "$0", "ecranul arata banii")

local function breakOne(player: any, root: any, name: string): any
	local target
	for _, item in targets:GetChildren() do
		if item.Name == name and item:GetAttribute("Alive") then
			target = item
			break
		end
	end
	assert(target, "nu mai e nicio comoara vie: " .. name)
	moveTo(root, target)
	for _ = 1, 40 do
		if not target:GetAttribute("Alive") then
			break
		end
		tap(player)
		advance(0.45)
	end
	return target
end

-- spart
local before = clock
local jar = breakOne(ana, anaRoot, "Coin Jar")
check(ana:GetAttribute("Bag") == 5 and clock - before < 5, "prima prada vine in cateva secunde")
Heartbeat:Fire(0.2)
advance(Config.TreasureRespawn + 0.5)
check(jar:GetAttribute("Alive") == true, "comoara reapare")

-- nu poti lovi mai repede decat ritmul serverului
moveTo(anaRoot, vault)
anaRoot.CFrame = roblox.CFrame.new(0, 3, 74)
for _ = 1, 100 do
	tap(ana)
end
check(vault:GetAttribute("Hits") == 1, "100 de apasari odata = o lovitura")
advance(1)
check(vault:GetAttribute("Hits") == 2, "o singura lovitura ramane la rand")

-- tinut apasat
ana.Character:FindFirstChildOfClass("Tool").Activated:Fire()
advance(4)
ana.Character:FindFirstChildOfClass("Tool").Deactivated:Fire()
local held = vault:GetAttribute("Hits")
check(held >= 11 and held <= 13, "tinut apasat loveste la rand, in ritm")
advance(2)
check(vault:GetAttribute("Hits") == held, "cand dai drumul se opreste")

-- sac plin, vanzare, cumparare
while ana:GetAttribute("Bag") < ana:GetAttribute("BagMax") do
	breakOne(ana, anaRoot, "Cash Box")
end
check(string.find(hud:FindFirstChild("Goal").Text, "Bag full") ~= nil, "ecranul spune sa vinzi")
local box
for _, item in targets:GetChildren() do
	if item.Name == "Coin Jar" and item:GetAttribute("Alive") then
		box = item
	end
end
moveTo(anaRoot, box)
tap(ana)
advance(0.5)
check(count("full") > 0 and ana:GetAttribute("Bag") == 50, "cu sacul plin nu mai aduni")
moveTo(anaRoot, map:FindFirstChild("SellPad"))
advance(0.5)
check(ana:GetAttribute("Cash") == 50 and ana:GetAttribute("Bag") == 0, "vinzi stand pe verde")
check(ana:FindFirstChild("leaderstats"):FindFirstChild("Cash").Value == 50, "clasamentul arata banii")

local shop = map:FindFirstChild("Shop")
local shopPrompt = shop:FindFirstChild("ProximityPrompt")
shopPrompt.Triggered:Fire(ana)
check(ana:GetAttribute("ToolLevel") == 1, "nu cumperi de la distanta")
moveTo(anaRoot, shop)
shopPrompt.Triggered:Fire(ana)
shopPrompt.Triggered:Fire(ana)
check(ana:GetAttribute("ToolLevel") == 2 and ana:GetAttribute("Cash") == 5, "cumperi o data, platesti o data")
check(ana.Character:FindFirstChildOfClass("Tool").Name == "Steel Hammer", "unealta noua e in mana")

-- zona inchisa
local register
for _, item in targets:GetChildren() do
	if item.Name == "Cash Register" then
		register = item
	end
end
moveTo(anaRoot, register)
tap(ana)
advance(0.5)
check(ana:GetAttribute("Bag") == 0, "in zona neplatita nu primesti nimic")
local post = map:FindFirstChild("GatePost2")
local gate = map:FindFirstChild("Gates"):FindFirstChild("Gate2")
moveTo(anaRoot, post)
post:FindFirstChild("ProximityPrompt").Triggered:Fire(ana)
check(ana:GetAttribute("ZoneLevel") == 1 and gate.CanCollide, "fara bani poarta ramane inchisa")
while ana:GetAttribute("Cash") < 600 do
	while ana:GetAttribute("Bag") < ana:GetAttribute("BagMax") do
		breakOne(ana, anaRoot, "Cash Box")
		advance(1)
	end
	moveTo(anaRoot, map:FindFirstChild("SellPad"))
	advance(0.5)
end
moveTo(anaRoot, post)
post:FindFirstChild("ProximityPrompt").Triggered:Fire(ana)
check(ana:GetAttribute("ZoneLevel") == 2 and not gate.CanCollide, "platesti si poarta se deschide")
breakOne(ana, anaRoot, "Cash Register")
check(ana:GetAttribute("Bag") == 65, "prada din zona noua")

-- seiful, in doi
local dan, danRoot = join("Dan")
local cashAna = ana:GetAttribute("Cash")
anaRoot.CFrame = roblox.CFrame.new(5, 3, 74)
danRoot.CFrame = roblox.CFrame.new(-5, 3, 74)
for _ = 1, 60 do
	if vault:GetAttribute("Alive") then
		tap(ana)
		tap(dan)
		advance(0.45)
	end
end
check(count("vault") == 2, "seiful ii plateste pe amandoi, o data")
check(ana:GetAttribute("Cash") - cashAna == 120 and dan:GetAttribute("Cash") == 40, "premiul e dupa unealta")
check(vault:GetAttribute("Alive") == false, "seiful spart se inchide")
advance(Config.Vault.closedSeconds + 2)
check(vault:GetAttribute("Alive") == true and vault:GetAttribute("Hits") == 0, "seiful revine")
check(vault:GetAttribute("HitsNeeded") == 65, "seiful tine cont de cati jucatori sunt")

-- moarte, reaparitie, plecare
extras[anaHumanoid].Health = 0
local hitsBefore = vault:GetAttribute("Hits")
tap(ana)
advance(0.5)
check(vault:GetAttribute("Hits") == hitsBefore, "mort nu lovesti")
extras[anaHumanoid].Health = 100
ana.CharacterAdded:Fire(ana.Character)
local tools = 0
for _, item in ana.Character:GetChildren() do
	if item:IsA("Tool") then
		tools += 1
	end
end
check(tools == 1, "dupa reaparitie ai o singura unealta")
dan.Character:FindFirstChildOfClass("Tool").Activated:Fire()
table.remove(online, 2)
Players.PlayerRemoving:Fire(dan)
advance(5)
for _, err in scriptErrors do
	print("  EROARE IN SCRIPT: " .. err)
end
check(#scriptErrors == 0, "nicio eroare in scripturi")

print(`\n{checks - failures} din {checks} verificari trecute`)
realTask.wait()
process.exit(if failures == 0 then 0 else 1)

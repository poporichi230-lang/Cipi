-- Ce vede jucatorul: bani, sac, urmatorul pas, seiful. Nu hotaraste nimic, doar arata.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Format = require(Shared:WaitForChild("Format"))
local Targeting = require(Shared:WaitForChild("Targeting"))

local player = Players.LocalPlayer
local map = Workspace:WaitForChild("Map")
local targets = map:WaitForChild("Targets")
local gates = map:WaitForChild("Gates")
local vault = targets:WaitForChild("Vault") :: Part
local vaultLabel = vault:WaitForChild("Sign"):WaitForChild("Label") :: TextLabel
local shopPrompt = map:WaitForChild("Shop"):WaitForChild("ProximityPrompt") :: ProximityPrompt

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) -- unealta sta mereu in mana

---------------------------------------------------------------- ecranul

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false

local function makeLabel(name: string, size: UDim2, position: UDim2, textSize: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
	label.BackgroundTransparency = 0.25
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBlack
	label.TextSize = textSize
	label.TextColor3 = color
	label.Text = ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	label.Parent = gui
	return label
end

local white = Color3.new(1, 1, 1)
local cashLabel =
	makeLabel("Cash", UDim2.fromOffset(150, 34), UDim2.fromOffset(8, 8), 22, Color3.fromRGB(110, 235, 120))
local bagLabel = makeLabel("Bag", UDim2.fromOffset(150, 28), UDim2.fromOffset(8, 46), 15, white)
local goalLabel =
	makeLabel("Goal", UDim2.fromOffset(330, 34), UDim2.new(0.5, 0, 0, 8), 16, Color3.fromRGB(255, 215, 90))
goalLabel.AnchorPoint = Vector2.new(0.5, 0)
gui.Parent = player:WaitForChild("PlayerGui")

local function popup(text: string, color: Color3)
	local label = makeLabel("Popup", UDim2.fromOffset(300, 34), UDim2.fromScale(0.5, 0.36), 24, color)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.TextStrokeTransparency = 0.2
	local tween = TweenService:Create(label, TweenInfo.new(1), {
		Position = UDim2.fromScale(0.5, 0.22),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	tween.Completed:Once(function()
		label:Destroy()
	end)
	tween:Play()
end

local function read(name: string, default: number): number
	return (player:GetAttribute(name) :: number?) or default
end

local function goalText(): string
	local cash, bag = read("Cash", 0), read("Bag", 0)
	local nextTool = Config.Tools[read("ToolLevel", 1) + 1]
	local nextZone = Config.Zones[read("ZoneLevel", 1) + 1]
	if bag >= read("BagMax", 1) then
		return "Bag full! Stand on a green SELL pad"
	elseif nextTool and cash >= nextTool.price then
		return "Go to the blue shop: new tool!"
	elseif nextZone and cash >= nextZone.price then
		return `Open {nextZone.name}!`
	elseif nextTool and cash + bag >= nextTool.price then
		return "SELL your loot, then buy a tool"
	elseif nextTool then
		return `Break stuff! Next tool: ${Format(nextTool.price)}`
	elseif nextZone then
		return `Break stuff! {nextZone.name}: ${Format(nextZone.price)}`
	end
	return "Crack the GIANT VAULT!"
end

local function refresh()
	cashLabel.Text = "$" .. Format(read("Cash", 0))
	bagLabel.Text = `Bag {Format(read("Bag", 0))} / {Format(read("BagMax", 1))}`
	bagLabel.TextColor3 = if read("Bag", 0) >= read("BagMax", 1) then Color3.fromRGB(255, 95, 95) else white
	goalLabel.Text = goalText()

	local nextTool = Config.Tools[read("ToolLevel", 1) + 1]
	shopPrompt.ActionText = if nextTool then `Buy ${Format(nextTool.price)}` else "Best tool owned"
	shopPrompt.ObjectText = if nextTool then nextTool.name else "Tool shop"

	-- Poarta se deschide doar pe ecranul celui care a platit; comorile din spate le pazeste serverul.
	for _, gate in gates:GetChildren() do
		local open = read("ZoneLevel", 1) >= (gate:GetAttribute("Zone") :: number)
		local part = gate :: Part
		part.CanCollide = not open
		part.Transparency = if open then 1 else 0.45
	end
end

local function refreshVault()
	local opensIn = (vault:GetAttribute("OpensIn") :: number?) or 0
	if vault:GetAttribute("Alive") == true then
		local hits = (vault:GetAttribute("Hits") :: number?) or 0
		local needed = (vault:GetAttribute("HitsNeeded") :: number?) or 0
		vaultLabel.Text = `GIANT VAULT\n{hits} / {needed} hits`
	else
		vaultLabel.Text = `CRACKED!\nNew vault in {opensIn}s`
	end
end

player.AttributeChanged:Connect(refresh)
vault.AttributeChanged:Connect(refreshVault)
gates.ChildAdded:Connect(refresh)
refresh()
refreshVault()

---------------------------------------------------------------- mesaje de la server

local green, red, gold = Color3.fromRGB(110, 235, 120), Color3.fromRGB(255, 95, 95), Color3.fromRGB(255, 215, 90)
local lastWarning = 0
local feedback = ReplicatedStorage:WaitForChild("Feedback") :: RemoteEvent
feedback.OnClientEvent:Connect(function(kind: string, value: any)
	if kind == "loot" then
		popup("+" .. Format(value), gold)
	elseif kind == "sold" then
		popup("SOLD +$" .. Format(value), green)
	elseif kind == "vault" then
		popup("VAULT CRACKED! +$" .. Format(value), gold)
	elseif kind == "bought" then
		popup(`{value} unlocked!`, green)
	elseif os.clock() - lastWarning > 1 then
		lastWarning = os.clock()
		popup(value, red)
	end
end)

---------------------------------------------------------------- conturul tintei

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 0.8
highlight.FillColor = gold
highlight.OutlineColor = white
highlight.Enabled = false
highlight.Parent = gui

local elapsed = 0
RunService.Heartbeat:Connect(function(deltaTime)
	elapsed += deltaTime
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target = root
		and Targeting.nearest(targets:GetChildren(), (root :: BasePart).CFrame.Position, read("ZoneLevel", 1))
	highlight.Adornee = target :: BasePart?
	highlight.Enabled = target ~= nil
end)

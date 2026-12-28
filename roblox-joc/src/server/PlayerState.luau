-- Banii, sacul, unealta si zona unui jucator. Doar serverul le schimba.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type State = { cash: number, bag: number, tool: number, zone: number }

local PlayerState = {}

function PlayerState.new(): State
	return { cash = 0, bag = 0, tool = 1, zone = 1 }
end

function PlayerState.bagMax(state: State): number
	return Config.Tools[state.tool].bag
end

function PlayerState.bagFull(state: State): boolean
	return state.bag >= PlayerState.bagMax(state)
end

-- Intoarce cat a incaput in sac.
function PlayerState.addLoot(state: State, value: number): number
	local added = math.min(value, PlayerState.bagMax(state) - state.bag)
	state.bag += added
	return added
end

function PlayerState.sell(state: State): number
	local earned = state.bag
	state.bag = 0
	state.cash += earned
	return earned
end

function PlayerState.buyNextTool(state: State): (boolean, string)
	local nextTool = Config.Tools[state.tool + 1]
	if not nextTool then
		return false, "You have the best tool!"
	end
	if state.cash < nextTool.price then
		return false, "Not enough cash"
	end
	state.cash -= nextTool.price
	state.tool += 1
	return true, nextTool.name
end

function PlayerState.buyZone(state: State, zone: number): (boolean, string)
	local info = Config.Zones[zone]
	if not info or zone <= state.zone then
		return false, "Already open"
	end
	if zone ~= state.zone + 1 then
		return false, "Open the previous area first"
	end
	if state.cash < info.price then
		return false, "Not enough cash"
	end
	state.cash -= info.price
	state.zone = zone
	return true, info.name
end

-- Imparte valoarea unei comori dupa cat a lovit fiecare. Suma nu depaseste niciodata valoarea.
function PlayerState.split(value: number, damageBy: { [any]: number }): { [any]: number }
	local total = 0
	for _, damage in damageBy do
		total += damage
	end
	local shares = {}
	for who, damage in damageBy do
		shares[who] = math.floor(value * damage / total)
	end
	return shares
end

return PlayerState

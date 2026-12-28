-- O runda la seiful urias: tot serverul loveste acelasi seif, cine a ajutat e platit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type Round = { needed: number?, done: number, hitsBy: { [any]: number } }

local VaultRound = {}

function VaultRound.new(): Round
	return { needed = nil, done = 0, hitsBy = {} }
end

function VaultRound.hitsNeeded(playerCount: number): number
	local vault = Config.Vault
	return math.min(vault.baseHits + vault.extraHitsPerPlayer * math.max(playerCount - 1, 0), vault.maxHits)
end

-- Marimea rundei se fixeaza la prima lovitura. Intoarce true cand seiful s-a spart.
function VaultRound.hit(round: Round, who: any, playerCount: number): boolean
	local needed = round.needed or VaultRound.hitsNeeded(playerCount)
	round.needed = needed
	if round.done >= needed then
		return false
	end
	round.done += 1
	round.hitsBy[who] = (round.hitsBy[who] or 0) + 1
	return round.done >= needed
end

function VaultRound.winners(round: Round): { any }
	local winners = {}
	for who, hits in round.hitsBy do
		if hits >= Config.Vault.minHitsForReward then
			table.insert(winners, who)
		end
	end
	return winners
end

return VaultRound

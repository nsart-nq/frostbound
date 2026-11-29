--!nonstrict
-- Server-side inventory: a Folder of IntValues under each Player (replicates to that player).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)

local Inventory = {}

function Inventory.folder(player: Player): Folder
	local f = player:FindFirstChild("Inventory")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Inventory"
		f.Parent = player
	end
	return f
end

function Inventory.count(player: Player, id: string): number
	local v = Inventory.folder(player):FindFirstChild(id)
	return if v then v.Value else 0
end

function Inventory.has(player: Player, id: string, n: number?): boolean
	return Inventory.count(player, id) >= (n or 1)
end

function Inventory.add(player: Player, id: string, n: number, quiet: boolean?): number
	local def = Config.Items[id]
	local cap = if def then def.stack else 99
	local f = Inventory.folder(player)
	local v = f:FindFirstChild(id)
	if not v then
		v = Instance.new("IntValue")
		v.Name = id
		v.Value = 0
		v.Parent = f
	end
	local add = math.min(n, cap - v.Value)
	if add <= 0 then
		if not quiet then Remotes.notify(player, "Kein Platz mehr für " .. (if def then def.name else id), "warn") end
		return 0
	end
	v.Value += add
	if not quiet then Remotes.notify(player, "+" .. add .. " " .. (if def then def.name else id), "item") end
	return add
end

function Inventory.remove(player: Player, id: string, n: number?): boolean
	local amount = n or 1
	local v = Inventory.folder(player):FindFirstChild(id)
	if not v or v.Value < amount then return false end
	v.Value -= amount
	if v.Value <= 0 then v:Destroy() end
	return true
end

function Inventory.snapshot(player: Player): { [string]: number }
	local out = {}
	for _, v in Inventory.folder(player):GetChildren() do
		if v:IsA("IntValue") then out[v.Name] = v.Value end
	end
	return out
end

function Inventory.restore(player: Player, data: { [string]: number })
	Inventory.folder(player):ClearAllChildren()
	for k, n in data do
		Inventory.add(player, k, n, true)
	end
end

return Inventory

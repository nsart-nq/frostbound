--!nonstrict
-- Player saves via DataStoreService (works in published games; in Studio enable
-- "Game Settings > Security > Enable Studio Access to API Services").
local DataStoreService = game:GetService("DataStoreService")
local Saving = {}

local store = nil
local ok = pcall(function()
	store = DataStoreService:GetDataStore("Frostbound_v1")
end)

function Saving.save(pl: Player, data: { [string]: any }): boolean
	if not ok or not store then return false end
	local success = pcall(function()
		store:SetAsync("u_" .. pl.UserId, data)
	end)
	return success
end

function Saving.load(pl: Player): { [string]: any }?
	if not ok or not store then return nil end
	local result = nil
	local success = pcall(function()
		result = store:GetAsync("u_" .. pl.UserId)
	end)
	if success then return result end
	return nil
end

return Saving

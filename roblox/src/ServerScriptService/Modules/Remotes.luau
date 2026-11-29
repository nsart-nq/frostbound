--!nonstrict
-- RemoteEvents between server and clients (created at server start).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = {}
local NAMES = { "Notify", "Craft", "UseItem", "PlaceBlueprint", "Keypad", "OpenUI", "Ending", "Achievement", "Sleep", "Shoot", "ShotFx" }
local folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage
for _, n in NAMES do
	local r = folder:FindFirstChild(n) or Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = folder
	Remotes[n] = r
end
function Remotes.notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind or "info")
end
function Remotes.notifyAll(text: string, kind: string?)
	Remotes.Notify:FireAllClients(text, kind or "info")
end
return Remotes

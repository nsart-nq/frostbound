--!nonstrict
-- Frostbound – Roblox Edition: server boot.
-- Builds the island, sets up the "shader look", runs day/night and weather,
-- and manages players (spawn, starting tools, save/load).
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = script.Parent:WaitForChild("Modules")
local Island = require(ReplicatedStorage.Shared.Island)
local Remotes = require(Modules.Remotes)
local TerrainGen = require(Modules.TerrainGen)
local Forest = require(Modules.Forest)
local Landmarks = require(Modules.Landmarks)
local Inventory = require(Modules.Inventory)
local Survival = require(Modules.Survival)
local Building = require(Modules.Building)
local Tools = require(Modules.Tools)
local Animals = require(Modules.Animals)
local Interact = require(Modules.Interact)
local Saving = require(Modules.Saving)

Players.CharacterAutoLoads = false
workspace:SetAttribute("WorldReady", false)
workspace:SetAttribute("Progress", 0)
workspace:SetAttribute("Day", 1)
workspace:SetAttribute("BunkerCode", string.format("%04d", Random.new():NextInteger(1000, 9999)))
pcall(function() workspace.FallenPartsDestroyHeight = -2000 end) -- also set in the place file
pcall(function() (Lighting :: any).Technology = Enum.Technology.Future end) -- normally set in the place file

-- ------------------------------------------------------------------ the "shader pack" look
local function setupLighting()
	Lighting.ClockTime = 17.4                 -- start in the golden hour
	Lighting.GeographicLatitude = 61         -- Alaska: low sun, long shadows
	Lighting.Brightness = 3
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.Ambient = Color3.fromRGB(28, 32, 40)
	Lighting.OutdoorAmbient = Color3.fromRGB(118, 128, 148)
	Lighting.ShadowSoftness = 0.18
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.15
	local atm = Instance.new("Atmosphere")
	atm.Density = 0.34
	atm.Offset = 0.18
	atm.Color = Color3.fromRGB(200, 196, 190)
	atm.Decay = Color3.fromRGB(110, 132, 160)
	atm.Glare = 0.55
	atm.Haze = 1.4
	atm.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.55
	bloom.Size = 26
	bloom.Threshold = 1.15
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.11
	rays.Spread = 0.55
	rays.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Brightness = 0.02
	cc.Contrast = 0.12
	cc.Saturation = 0.16
	cc.TintColor = Color3.fromRGB(255, 246, 236)
	cc.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 120
	dof.InFocusRadius = 140
	dof.NearIntensity = 0
	dof.Parent = Lighting
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.5
	clouds.Density = 0.45
	clouds.Color = Color3.fromRGB(255, 255, 255)
	clouds.Parent = workspace.Terrain
end
setupLighting()

-- ------------------------------------------------------------------ build the world
local function progress(v: number)
	workspace:SetAttribute("Progress", v)
end

Island.init()
TerrainGen.computeHeights(function(v) progress(v * 0.4) end)
TerrainGen.write(function(v) progress(0.2 + v * 0.5) end)
TerrainGen.style()
Forest.build(function(v) progress(0.72 + v * 0.18) end)
Landmarks.build()
progress(0.95)
Building.run()
Survival.run()
Interact.run()
Animals.run(Landmarks.campSpawns)
workspace:SetAttribute("WorldReady", true)
progress(1)
print(("[Frostbound] world ready: %d trees"):format(Forest.treeCount))

-- ------------------------------------------------------------------ players
local function spawnPoint(): CFrame
	local b = Island.places.beach
	local sp = Island.places.ship
	local pos = Vector3.new(b.X + 2, Island.height(b.X + 2, b.Z - 6) + 4, b.Z - 6)
	return CFrame.lookAt(pos, Vector3.new(sp.X, pos.Y, sp.Z))
end

local loaded: { [Player]: { [string]: any }? } = {}

local function onCharacter(pl: Player, ch: Model)
	local hum = ch:WaitForChild("Humanoid") :: Humanoid
	local data = loaded[pl]
	task.wait()
	if data and data.pos and not pl:GetAttribute("SpawnedOnce") then
		ch:PivotTo(CFrame.new(data.pos[1], data.pos[2] + 3, data.pos[3]))
	else
		ch:PivotTo(spawnPoint())
	end
	pl:SetAttribute("SpawnedOnce", true)
	pl:SetAttribute("Underground", false)
	Tools.give(pl)
	pl:SetAttribute("Ready", true)
	hum.Died:Connect(function()
		pl:SetAttribute("Ready", false)
		task.wait(6)
		-- wake up on the beach; keep the three starting tools, lose the rest
		local keep = { axe = 1, knife = 1, flint = 1 }
		Inventory.restore(pl, keep)
		Survival.set(pl, "Food", 60)
		Survival.set(pl, "Water", 60)
		Survival.set(pl, "Warmth", 70)
		Survival.set(pl, "Wet", 0)
		pl:LoadCharacter()
	end)
end

local function onPlayer(pl: Player)
	Inventory.folder(pl)
	Survival.stats(pl)
	local data = Saving.load(pl)
	loaded[pl] = data
	if data and data.inv then
		Inventory.restore(pl, data.inv)
		Survival.set(pl, "Food", data.food or 80)
		Survival.set(pl, "Water", data.water or 80)
		Survival.set(pl, "Warmth", data.warmth or 80)
		if data.flags then
			pl:SetAttribute("Summit", data.flags.summit)
			pl:SetAttribute("FurCoat", data.flags.fur)
			pl:SetAttribute("SeenIntro", data.flags.intro)
		end
		if data.structures then Building.restore(pl, data.structures) end
	else
		Inventory.add(pl, "axe", 1, true)
		Inventory.add(pl, "knife", 1, true)
		Inventory.add(pl, "flint", 1, true)
	end
	pl.CharacterAdded:Connect(function(ch) onCharacter(pl, ch) end)
	pl:LoadCharacter()
end

for _, pl in Players:GetPlayers() do task.spawn(onPlayer, pl) end
Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(function(pl)
	Saving.save(pl, Interact.saveData(pl))
	loaded[pl] = nil
end)
game:BindToClose(function()
	for _, pl in Players:GetPlayers() do
		Saving.save(pl, Interact.saveData(pl))
	end
end)

-- ------------------------------------------------------------------ day / night (24 real minutes per day) and weather
task.spawn(function()
	local last = os.clock()
	while true do
		task.wait(0.25)
		local now = os.clock()
		local dt = now - last
		last = now
		local before = Lighting.ClockTime
		Lighting.ClockTime = (before + dt * 24 / (24 * 60)) % 24
		if Lighting.ClockTime < before then
			workspace:SetAttribute("Day", (workspace:GetAttribute("Day") or 1) + 1)
		end
		-- moonlit but readable nights
		local t = Lighting.ClockTime
		local night = t < 5 or t > 21
		Lighting.OutdoorAmbient = if night then Color3.fromRGB(56, 64, 88) else Color3.fromRGB(118, 128, 148)
	end
end)

task.spawn(function()
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	while true do
		local r = math.random()
		local weather = if r < 0.45 then "clear" elseif r < 0.72 then "cloudy" elseif r < 0.92 then "rain" else "storm"
		local cover = ({ clear = 0.35, cloudy = 0.7, rain = 0.86, storm = 0.95 })[weather]
		workspace:SetAttribute("Weather", weather)
		workspace:SetAttribute("CloudCover", cover)
		workspace:SetAttribute("Raining", weather == "rain" or weather == "storm")
		if clouds then
			game:GetService("TweenService"):Create(clouds, TweenInfo.new(40), { Cover = cover, Density = 0.35 + cover * 0.4, Color = if weather == "storm" then Color3.fromRGB(150, 152, 160) else Color3.new(1, 1, 1) }):Play()
		end
		if atm then
			game:GetService("TweenService"):Create(atm, TweenInfo.new(40), { Density = 0.3 + cover * 0.2, Haze = 1.2 + cover * 1.2 }):Play()
		end
		task.wait(math.random(200, 480))
	end
end)

-- discovery messages (once per player)
task.spawn(function()
	local places = {
		{ "plane", 30, "Ein abgestürztes Frachtflugzeug. Vielleicht ist noch etwas Brauchbares darin …", "Absturzstelle" },
		{ "temple", 34, "Ein uralter Tempel am Ende des Berges. Die Runen leuchten.", "Vergessene Götter" },
		{ "camp", 40, "Ein Lager der Kreaturen. Sei vorsichtig.", nil },
		{ "cabin", 20, "Eine verlassene Trapperhütte am See.", nil },
		{ "cave", 25, "Eine Höhle im Berg. Drinnen ist es stockdunkel.", nil },
	}
	while true do
		task.wait(1)
		for _, pl in Players:GetPlayers() do
			local r = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			if r then
				for _, p in places do
					local key = "Found_" .. p[1]
					if not pl:GetAttribute(key) and (r.Position - Island.places[p[1]]).Magnitude < p[2] then
						pl:SetAttribute(key, true)
						Remotes.notify(pl, p[3], "story")
						if p[4] then Remotes.Achievement:FireClient(pl, p[4], p[3]) end
					end
				end
			end
		end
	end
end)

--!strict
-- Writes the island into Roblox voxel terrain (4-stud voxels) chunk by chunk.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Island = require(ReplicatedStorage.Shared.Island)

local TerrainGen = {}

local RES = 4
local N = Island.SIZE // RES        -- 512 columns per side
local CH = 32                        -- columns per chunk side

TerrainGen.heights = {} :: { number }  -- (N+1)^2 grid, index j*(N+1)+i+1

function TerrainGen.h(i: number, j: number): number
	i = math.clamp(i, 0, N)
	j = math.clamp(j, 0, N)
	return TerrainGen.heights[j * (N + 1) + i + 1]
end

function TerrainGen.computeHeights(onProgress: ((number) -> ())?)
	local hs = table.create((N + 1) * (N + 1), 0)
	for j = 0, N do
		local z = -Island.HALF + j * RES
		for i = 0, N do
			hs[j * (N + 1) + i + 1] = Island.height(-Island.HALF + i * RES, z)
		end
		if j % 16 == 0 then
			if onProgress then onProgress(j / N * 0.5) end
			task.wait()
		end
	end
	TerrainGen.heights = hs
end

local M = Enum.Material

local function surfaceMaterial(x: number, z: number, h: number, slope: number): Enum.Material
	local n = Island.detailNoise:perlin(x * 0.05, z * 0.05)
	if h < 2.4 + n * 1.2 then
		return M.Sand
	end
	local snowLine = Island.SNOW_LINE + n * 35
	if h > snowLine and slope < 1.15 then
		return if h > 430 then M.Glacier else M.Snow
	end
	if slope > 0.95 then
		return M.Slate
	end
	if slope > 0.7 then
		return M.Rock
	end
	if h > Island.SNOW_LINE - 110 + n * 30 then
		return if n > 0.1 then M.Rock else M.Ground
	end
	local f = Island.forestDensity(x, z)
	if f > 0.45 then
		return if n > 0.35 then M.Mud else M.LeafyGrass
	end
	return M.Grass
end

function TerrainGen.write(onProgress: ((number) -> ())?)
	local terrain = workspace.Terrain
	local seaY = 0
	local lakeY = Island.lakeY
	local chunks = N // CH
	local done = 0
	for cj = 0, chunks - 1 do
		for ci = 0, chunks - 1 do
			local minH, maxH = math.huge, -math.huge
			local hasWater = false
			for j = cj * CH, cj * CH + CH do
				for i = ci * CH, ci * CH + CH do
					local h = TerrainGen.h(i, j)
					minH = math.min(minH, h)
					maxH = math.max(maxH, h)
				end
			end
			if minH < seaY + 1 then hasWater = true end
			local lakeChunk = false
			local cx = -Island.HALF + (ci + 0.5) * CH * RES
			local cz = -Island.HALF + (cj + 0.5) * CH * RES
			if (Vector2.new(cx, cz) - Island.LAKE_POS).Magnitude < Island.LAKE_R * 1.5 + CH * RES then
				lakeChunk = true
				hasWater = true
			end
			local top = math.max(maxH, if hasWater then math.max(seaY, if lakeChunk then lakeY else seaY) else maxH) + 6
			local bottom = minH - 16
			local y0 = math.floor(bottom / RES) * RES
			local ny = math.ceil((top - y0) / RES)
			local mats = table.create(CH)
			local occ = table.create(CH)
			for ix = 1, CH do
				local mcol = table.create(ny)
				local ocol = table.create(ny)
				for iy = 1, ny do
					mcol[iy] = table.create(CH, M.Air)
					ocol[iy] = table.create(CH, 0)
				end
				mats[ix] = mcol
				occ[ix] = ocol
			end
			for iz = 1, CH do
				local j = cj * CH + iz - 1
				for ix = 1, CH do
					local i = ci * CH + ix - 1
					-- voxel centre heights (average of the 4 grid corners)
					local h = (TerrainGen.h(i, j) + TerrainGen.h(i + 1, j) + TerrainGen.h(i, j + 1) + TerrainGen.h(i + 1, j + 1)) * 0.25
					local sx = (TerrainGen.h(i + 1, j) - TerrainGen.h(i, j)) / RES
					local sz = (TerrainGen.h(i, j + 1) - TerrainGen.h(i, j)) / RES
					local slope = math.sqrt(sx * sx + sz * sz)
					local x = -Island.HALF + (i + 0.5) * RES
					local z = -Island.HALF + (j + 0.5) * RES
					local surf = surfaceMaterial(x, z, h, slope)
					local water = seaY
					local inLake = lakeChunk and (Vector2.new(x, z) - Island.LAKE_POS).Magnitude < Island.LAKE_R * 1.3 and h < lakeY
					if inLake then water = lakeY end
					for iy = 1, ny do
						local cy = y0 + (iy - 0.5) * RES
						local below = h - cy
						if below > -RES * 0.5 then
							local o = math.clamp(below / RES + 0.5, 0, 1)
							occ[ix][iy][iz] = o
							if below > 8 then
								mats[ix][iy][iz] = if surf == M.Sand then M.Sandstone else M.Rock
							elseif below > 3 and (surf == M.Grass or surf == M.LeafyGrass) then
								mats[ix][iy][iz] = M.Ground
							else
								mats[ix][iy][iz] = if inLake and surf ~= M.Sand then M.Mud else surf
							end
							if o < 1 and cy < water then
								-- partially filled voxel under water: let water fill the rest
								mats[ix][iy][iz] = mats[ix][iy][iz]
							end
						elseif cy < water then
							mats[ix][iy][iz] = M.Water
							occ[ix][iy][iz] = 1
						end
					end
				end
			end
			local minV = Vector3.new(-Island.HALF + ci * CH * RES, y0, -Island.HALF + cj * CH * RES)
			local region = Region3.new(minV, minV + Vector3.new(CH * RES, ny * RES, CH * RES))
			terrain:WriteVoxels(region, RES, mats, occ)
			done += 1
			if onProgress then onProgress(0.5 + done / (chunks * chunks) * 0.5) end
			task.wait()
		end
	end
	-- open ocean around the map (four bands, never overlapping the island chunks)
	local H = Island.HALF
	local W = 2000
	local bands: { { cf: CFrame, size: Vector3 } } = {
		{ cf = CFrame.new(0, 0, -H - W / 2), size = Vector3.new(2 * H + 2 * W, 1, W) },
		{ cf = CFrame.new(0, 0, H + W / 2), size = Vector3.new(2 * H + 2 * W, 1, W) },
		{ cf = CFrame.new(-H - W / 2, 0, 0), size = Vector3.new(W, 1, 2 * H) },
		{ cf = CFrame.new(H + W / 2, 0, 0), size = Vector3.new(W, 1, 2 * H) },
	}
	for _, b in bands do
		local cf, size = b.cf, b.size
		terrain:FillBlock(cf * CFrame.new(0, -14, 0), Vector3.new(size.X, 28, size.Z), M.Water)
		terrain:FillBlock(cf * CFrame.new(0, -30, 0), Vector3.new(size.X, 4, size.Z), M.Sand)
	end
end

function TerrainGen.style()
	local t = workspace.Terrain
	t.WaterColor = Color3.fromRGB(26, 72, 84)
	t.WaterReflectance = 0.85
	t.WaterTransparency = 0.55
	t.WaterWaveSize = 0.18
	t.WaterWaveSpeed = 9
	t:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(88, 112, 52))
	t:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(70, 88, 44))
	t:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(102, 86, 64))
	t:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(74, 60, 46))
	t:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(112, 110, 106))
	t:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(92, 92, 94))
	t:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(235, 240, 248))
	t:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(210, 228, 240))
	t:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(196, 178, 140))
	t:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(150, 130, 100))
end

return TerrainGen

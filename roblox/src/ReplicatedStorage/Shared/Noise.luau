--!strict
-- Portable seeded Perlin noise (2D) with fBm and ridged variants.
-- Pure Luau (no Roblox APIs) so it can be unit-tested outside Roblox.

local Noise = {}
Noise.__index = Noise

export type Noise = typeof(setmetatable({} :: { perm: { number }, freq: number, octaves: number }, Noise))

local function fade(t: number): number
	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local GRAD = {
	{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
	{ 0.7071, 0.7071 }, { -0.7071, 0.7071 }, { 0.7071, -0.7071 }, { -0.7071, -0.7071 },
}

function Noise.new(seed: number, freq: number, octaves: number): Noise
	local p = table.create(256, 0)
	for i = 1, 256 do
		p[i] = i - 1
	end
	-- deterministic shuffle (LCG) so every server builds the same island
	local s = seed % 2147483647
	if s <= 0 then
		s = s + 2147483646
	end
	for i = 256, 2, -1 do
		s = (s * 48271) % 2147483647
		local j = (s % i) + 1
		p[i], p[j] = p[j], p[i]
	end
	local perm = table.create(512, 0)
	for i = 1, 512 do
		perm[i] = p[((i - 1) % 256) + 1]
	end
	return setmetatable({ perm = perm, freq = freq, octaves = octaves }, Noise)
end

local function grad(hash: number, x: number, y: number): number
	local g = GRAD[(hash % 8) + 1]
	return g[1] * x + g[2] * y
end

-- raw perlin in about [-1, 1]
function Noise.perlin(self: Noise, x: number, y: number): number
	local perm = self.perm
	local xi = math.floor(x)
	local yi = math.floor(y)
	local xf = x - xi
	local yf = y - yi
	local X = xi % 256
	local Y = yi % 256
	local u = fade(xf)
	local v = fade(yf)
	local aa = perm[perm[X + 1] + Y + 1]
	local ab = perm[perm[X + 1] + Y + 2]
	local ba = perm[perm[X + 2] + Y + 1]
	local bb = perm[perm[X + 2] + Y + 2]
	local x1 = lerp(grad(aa, xf, yf), grad(ba, xf - 1, yf), u)
	local x2 = lerp(grad(ab, xf, yf - 1), grad(bb, xf - 1, yf - 1), u)
	return lerp(x1, x2, v) * 1.41
end

-- fractal noise in about [-1, 1]
function Noise.fbm(self: Noise, x: number, y: number): number
	local amp, f, sum, norm = 1.0, self.freq, 0.0, 0.0
	for _ = 1, self.octaves do
		sum += self:perlin(x * f, y * f) * amp
		norm += amp
		amp *= 0.5
		f *= 2.0
	end
	return sum / norm
end

-- ridged fractal noise in about [-1, 1] (sharp mountain crests)
function Noise.ridged(self: Noise, x: number, y: number): number
	local amp, f, sum, norm = 1.0, self.freq, 0.0, 0.0
	for _ = 1, self.octaves do
		local n = 1.0 - math.abs(self:perlin(x * f, y * f))
		sum += n * n * amp
		norm += amp
		amp *= 0.5
		f *= 2.0
	end
	return (sum / norm) * 2.0 - 1.0
end

return Noise

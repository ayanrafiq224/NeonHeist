--!strict
-- Environment.luau: server-side arena collision groups, solid neon walls with
-- invisible fail-safe barriers, crisp twilight lighting/effects, glossy slate
-- Baseplate, and restyled SpawnLocation. Purely world setup; never reads or
-- modifies DepositZone, ActiveCores, or any economy state.

local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

type PartSpec = {
	Name: string,
	Position: Vector3,
	Size: Vector3,
	Color: Color3,
}

local Environment = {}

local collisionHooked = false
local hookedCharacters = setmetatable({}, { __mode = "k" }) :: { [Model]: boolean }

local OWNED_PERIMETER_PARTS: { [string]: boolean } = {
	WallNorth = true,
	WallSouth = true,
	WallEast = true,
	WallWest = true,
	TrimNorth = true,
	TrimSouth = true,
	TrimEast = true,
	TrimWest = true,
	BarrierNorth = true,
	BarrierSouth = true,
	BarrierEast = true,
	BarrierWest = true,
}

-- Get an existing child of the expected class, or replace/create it under the reserved name.
local function getOrCreateInstance(parent: Instance, name: string, className: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing:IsA(className) then
			return existing
		end
		existing:Destroy()
	end

	local created: Instance = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

-- Get-or-create a reserved Part child for arena walls and barriers.
local function getOrCreatePerimeterPart(parent: Instance, name: string): Part
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing.ClassName == "Part" then
			return existing :: Part
		end
		existing:Destroy()
	end

	local part = Instance.new("Part")
	part.Name = name
	part.Parent = parent
	return part
end

local function configureCollisionGroups()
	local collisionConfig = GameConfig.Environment.Collision
	local characterGroup = collisionConfig.CharacterGroup
	local wallGroup = collisionConfig.WallGroup
	local obstacleGroup = collisionConfig.ObstacleGroup

	local function registerGroup(groupName: string)
		if not PhysicsService:IsCollisionGroupRegistered(groupName) then
			PhysicsService:RegisterCollisionGroup(groupName)
		end
	end

	registerGroup(characterGroup)
	registerGroup(wallGroup)
	registerGroup(obstacleGroup)

	PhysicsService:CollisionGroupSetCollidable(characterGroup, characterGroup, false)
	PhysicsService:CollisionGroupSetCollidable(characterGroup, wallGroup, true)
	PhysicsService:CollisionGroupSetCollidable(characterGroup, obstacleGroup, true)
end

local function assignCharacter(character: Model)
	local characterGroup = GameConfig.Environment.Collision.CharacterGroup
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			local basePart = descendant :: BasePart
			basePart.CollisionGroup = characterGroup
		end
	end
end

local function hookCharacter(character: Model)
	if hookedCharacters[character] then
		return
	end
	hookedCharacters[character] = true

	character.DescendantAdded:Connect(function(descendant: Instance)
		if descendant:IsA("BasePart") then
			local basePart = descendant :: BasePart
			basePart.CollisionGroup = GameConfig.Environment.Collision.CharacterGroup
		end
	end)
end

local function onCharacterAdded(character: Model)
	assignCharacter(character)
	hookCharacter(character)
end

local function setupCharacterCollision()
	if not collisionHooked then
		collisionHooked = true
		Players.PlayerAdded:Connect(function(player: Player)
			player.CharacterAdded:Connect(onCharacterAdded)
			local character = player.Character
			if character then
				onCharacterAdded(character)
			end
		end)
		for _, player in Players:GetPlayers() do
			player.CharacterAdded:Connect(onCharacterAdded)
		end
	end

	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			onCharacterAdded(character)
		end
	end
end

local function configureArenaPerimeter()
	local perimeterConfig = GameConfig.Environment.ArenaPerimeter
	local collisionConfig = GameConfig.Environment.Collision
	local wallGroup = collisionConfig.WallGroup
	local halfExtent = perimeterConfig.HalfExtent

	local folder = getOrCreateInstance(workspace, "ArenaPerimeter", "Folder") :: Folder
	for _, child in folder:GetChildren() do
		if not OWNED_PERIMETER_PARTS[child.Name] then
			child:Destroy()
		end
	end

	-- Dark cyber walls with their inner faces exactly at +/-HalfExtent.
	-- East/west walls are shortened by the north/south thickness so corners never overlap coplanar faces.
	local wallThickness = perimeterConfig.WallThickness
	local wallSpan = 2 * (halfExtent + wallThickness)
	local shortenedSpan = 2 * halfExtent
	local wallOffset = halfExtent + wallThickness / 2
	local wallY = perimeterConfig.WallCenterY
	local wallSpecs: { PartSpec } = {
		{
			Name = "WallNorth",
			Position = Vector3.new(0, wallY, -wallOffset),
			Size = Vector3.new(wallSpan, perimeterConfig.WallHeight, wallThickness),
			Color = perimeterConfig.WallColor,
		},
		{
			Name = "WallSouth",
			Position = Vector3.new(0, wallY, wallOffset),
			Size = Vector3.new(wallSpan, perimeterConfig.WallHeight, wallThickness),
			Color = perimeterConfig.WallColor,
		},
		{
			Name = "WallEast",
			Position = Vector3.new(wallOffset, wallY, 0),
			Size = Vector3.new(wallThickness, perimeterConfig.WallHeight, shortenedSpan),
			Color = perimeterConfig.WallColor,
		},
		{
			Name = "WallWest",
			Position = Vector3.new(-wallOffset, wallY, 0),
			Size = Vector3.new(wallThickness, perimeterConfig.WallHeight, shortenedSpan),
			Color = perimeterConfig.WallColor,
		},
	}

	for _, spec in wallSpecs do
		local wall = getOrCreatePerimeterPart(folder, spec.Name)
		wall.Anchored = true
		wall.CanCollide = true
		wall.CanQuery = true
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Transparency = 0
		wall.CollisionGroup = wallGroup
		wall.Material = perimeterConfig.WallMaterial
		wall.Size = spec.Size
		wall.Position = spec.Position
		wall.Color = spec.Color
	end

	-- Thin Neon trim strips offset inward from the wall faces so they never z-fight.
	local trimThickness = perimeterConfig.TrimThickness
	local trimOffset = perimeterConfig.TrimOffset
	local trimCenter = halfExtent - trimOffset - trimThickness / 2
	local trimLength = 2 * (halfExtent - trimOffset - trimThickness)
	local trimSpecs: { PartSpec } = {
		{
			Name = "TrimNorth",
			Position = Vector3.new(0, wallY, -trimCenter),
			Size = Vector3.new(trimLength, perimeterConfig.TrimHeight, trimThickness),
			Color = perimeterConfig.TrimColorCyan,
		},
		{
			Name = "TrimSouth",
			Position = Vector3.new(0, wallY, trimCenter),
			Size = Vector3.new(trimLength, perimeterConfig.TrimHeight, trimThickness),
			Color = perimeterConfig.TrimColorCyan,
		},
		{
			Name = "TrimEast",
			Position = Vector3.new(trimCenter, wallY, 0),
			Size = Vector3.new(trimThickness, perimeterConfig.TrimHeight, trimLength),
			Color = perimeterConfig.TrimColorMagenta,
		},
		{
			Name = "TrimWest",
			Position = Vector3.new(-trimCenter, wallY, 0),
			Size = Vector3.new(trimThickness, perimeterConfig.TrimHeight, trimLength),
			Color = perimeterConfig.TrimColorMagenta,
		},
	}

	for _, spec in trimSpecs do
		local trim = getOrCreatePerimeterPart(folder, spec.Name)
		trim.Anchored = true
		trim.CanCollide = false
		trim.CanQuery = false
		trim.CanTouch = false
		trim.CastShadow = false
		trim.Transparency = 0
		trim.CollisionGroup = wallGroup
		trim.Material = perimeterConfig.TrimMaterial
		trim.Size = spec.Size
		trim.Position = spec.Position
		trim.Color = spec.Color
	end

	-- Invisible fail-safe barriers overlapping at the corners; inner faces at +/-HalfExtent.
	local barrierThickness = perimeterConfig.BarrierThickness
	local barrierSpan = 2 * (halfExtent + barrierThickness)
	local barrierOffset = halfExtent + barrierThickness / 2
	local barrierY = perimeterConfig.BarrierCenterY
	local barrierSpecs: { PartSpec } = {
		{
			Name = "BarrierNorth",
			Position = Vector3.new(0, barrierY, -barrierOffset),
			Size = Vector3.new(barrierSpan, perimeterConfig.BarrierHeight, barrierThickness),
			Color = perimeterConfig.WallColor,
		},
		{
			Name = "BarrierSouth",
			Position = Vector3.new(0, barrierY, barrierOffset),
			Size = Vector3.new(barrierSpan, perimeterConfig.BarrierHeight, barrierThickness),
			Color = perimeterConfig.WallColor,
		},
		{
			Name = "BarrierEast",
			Position = Vector3.new(barrierOffset, barrierY, 0),
			Size = Vector3.new(barrierThickness, perimeterConfig.BarrierHeight, barrierSpan),
			Color = perimeterConfig.WallColor,
		},
		{
			Name = "BarrierWest",
			Position = Vector3.new(-barrierOffset, barrierY, 0),
			Size = Vector3.new(barrierThickness, perimeterConfig.BarrierHeight, barrierSpan),
			Color = perimeterConfig.WallColor,
		},
	}

	for _, spec in barrierSpecs do
		local barrier = getOrCreatePerimeterPart(folder, spec.Name)
		barrier.Anchored = true
		barrier.Transparency = 1
		barrier.CanCollide = true
		barrier.CanQuery = false
		barrier.CanTouch = false
		barrier.CastShadow = false
		barrier.CollisionGroup = wallGroup
		barrier.Material = perimeterConfig.WallMaterial
		barrier.Size = spec.Size
		barrier.Position = spec.Position
		barrier.Color = spec.Color
	end
end

local function configureLighting()
	local lightingConfig = GameConfig.Environment.Lighting
	Lighting.ClockTime = lightingConfig.ClockTime
	Lighting.Brightness = lightingConfig.Brightness
	Lighting.Ambient = lightingConfig.Ambient
	Lighting.OutdoorAmbient = lightingConfig.OutdoorAmbient

	local atmosphere = getOrCreateInstance(Lighting, "NeonAtmosphere", "Atmosphere") :: Atmosphere
	local atmosphereConfig = GameConfig.Environment.Atmosphere
	atmosphere.Density = atmosphereConfig.Density
	atmosphere.Offset = atmosphereConfig.Offset
	atmosphere.Color = atmosphereConfig.Color
	atmosphere.Decay = atmosphereConfig.Decay
	atmosphere.Glare = atmosphereConfig.Glare
	atmosphere.Haze = atmosphereConfig.Haze

	local bloom = getOrCreateInstance(Lighting, "NeonBloom", "BloomEffect") :: BloomEffect
	local bloomConfig = GameConfig.Environment.Bloom
	bloom.Enabled = bloomConfig.Enabled
	bloom.Intensity = bloomConfig.Intensity
	bloom.Size = bloomConfig.Size
	bloom.Threshold = bloomConfig.Threshold
end

local function configureColorCorrection()
	local colorCorrectionConfig = GameConfig.Environment.ColorCorrection
	local colorCorrection = getOrCreateInstance(Lighting, "NeonColorCorrection", "ColorCorrectionEffect") :: ColorCorrectionEffect
	colorCorrection.Enabled = colorCorrectionConfig.Enabled
	colorCorrection.Brightness = colorCorrectionConfig.Brightness
	colorCorrection.Contrast = colorCorrectionConfig.Contrast
	colorCorrection.Saturation = colorCorrectionConfig.Saturation
	colorCorrection.TintColor = colorCorrectionConfig.TintColor
end

local function configureBaseplate()
	local baseplateConfig = GameConfig.Environment.Baseplate
	local existing = workspace:FindFirstChild("Baseplate")

	if existing and existing:IsA("BasePart") then
		-- Restyle only; never move, resize, or reparent an existing Baseplate.
		local basePart = existing :: BasePart
		basePart.Color = baseplateConfig.Color
		basePart.Material = baseplateConfig.Material
		basePart.Reflectance = baseplateConfig.Reflectance
		basePart.CastShadow = false
		return
	end

	if existing then
		existing:Destroy()
	end

	-- Fallback floor when Baseplate is missing or the wrong class.
	local baseplate = Instance.new("Part")
	baseplate.Name = "Baseplate"
	baseplate.Anchored = true
	baseplate.Size = baseplateConfig.FallbackSize
	baseplate.Position = baseplateConfig.FallbackPosition
	baseplate.Color = baseplateConfig.Color
	baseplate.Material = baseplateConfig.Material
	baseplate.Reflectance = baseplateConfig.Reflectance
	baseplate.CastShadow = false
	baseplate.Parent = workspace
end

local function configureSpawnLocation()
	local spawnConfig = GameConfig.Environment.SpawnLocation
	local existing = workspace:FindFirstChild("SpawnLocation")
	if not existing or not existing:IsA("BasePart") then
		return
	end

	local spawnSurface = existing :: BasePart
	spawnSurface.Color = spawnConfig.Color
	spawnSurface.Material = spawnConfig.Material
	spawnSurface.CastShadow = false

	if spawnConfig.HideDecals then
		for _, child in spawnSurface:GetChildren() do
			if child:IsA("Decal") then
				local decal = child :: Decal
				decal.Transparency = 1
			end
		end
	end
end

function Environment:init()
	configureCollisionGroups()
	setupCharacterCollision()
	configureArenaPerimeter()
	configureLighting()
	configureColorCorrection()
	configureBaseplate()
	configureSpawnLocation()
end

return Environment

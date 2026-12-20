--!strict
local GameConfig = {}

-- Base economy config
GameConfig.StartingCash = 0
GameConfig.PassiveTickSeconds = 1
GameConfig.ArenaSpawnInterval = 15

-- Core Spawner Config (Tunable values for the Core system)
type CoreRarity = "Common" | "Rare" | "Epic"

type CoreRarityData = {
	Name: string,
	Color: Color3,
	CashReward: number,
	Weight: number,
}

type CoreSpawnConfig = {
	MaxActiveCores: number,
	SpawnIntervalSeconds: number,
	SpawnRadiusStuds: number,
	MinGroundHeight: number,
	MinSpawnSpacing: number,
	SpawnPositionAttempts: number,
}

type CoreProximityPromptConfig = {
	MaxActivationDistance: number,
	ActionText: string,
	ObjectTextFormat: string,
	UIOffset: Vector2,
}

type CoreCarryConfig = {
	MaxBagSize: number,
	BaseWalkSpeed: number,
	WeightPenaltyPerCore: number,
	MinWalkSpeed: number,
}

type CoreDepositZoneConfig = {
	Size: Vector3,
	Position: Vector3,
	Color: Color3,
	Material: Enum.Material,
}

type CoreConfig = {
	Spawn: CoreSpawnConfig,
	ProximityPrompt: CoreProximityPromptConfig,
	Carry: CoreCarryConfig,
	DepositZone: CoreDepositZoneConfig,
}

-- Rarity definitions (ordered by weight/spawn chance)
GameConfig.Rarities = {
	Common = {
		Name = "Common",
		Color = Color3.fromRGB(0, 255, 255), -- Cyan
		CashPerSec = 2,
		Weight = 60,
		CashReward = 10, -- Cash awarded upon deposit
	},
	Rare = {
		Name = "Rare",
		Color = Color3.fromRGB(170, 0, 255), -- Purple
		CashPerSec = 8,
		Weight = 25,
		CashReward = 35, -- Cash awarded upon deposit
	},
	Epic = {
		Name = "Epic",
		Color = Color3.fromRGB(255, 215, 0), -- Gold
		CashPerSec = 25,
		Weight = 3,
		CashReward = 100, -- Cash awarded upon deposit
	},
}

-- Core Spawn Configuration
local coreConfig: CoreConfig = {
	Spawn = {
		MaxActiveCores = 10, -- Maximum concurrent Cores on the server; increased from 5 for lightweight performance
		SpawnIntervalSeconds = 3, -- How often the spawner attempts to spawn a new Core
		SpawnRadiusStuds = 50, -- Compact playable radius (40-60 studs) around spawn point on Baseplate; cores immediately visible and reachable
		MinGroundHeight = 3.5, -- Core will spawn at ground height + this offset
		MinSpawnSpacing = 8, -- Minimum center-to-center distance between active Cores
		SpawnPositionAttempts = 10, -- Candidate positions tried per spawn attempt before skipping
	},
	-- ProximityPrompt configuration for Core collection
	ProximityPrompt = {
		MaxActivationDistance = 6, -- studs; max distance player can be and still trigger
		ActionText = "Collect", -- action label shown on the prompt
		ObjectTextFormat = "%s Core", -- object label format using the core rarity name
		UIOffset = Vector2.new(0, -10), -- screen-space offset below the core's center
	},
	-- Carry bag configuration for collected Cores
	Carry = {
		MaxBagSize = 5, -- Base maximum Cores a player can carry before depositing
		BaseWalkSpeed = 16,
		WeightPenaltyPerCore = 1.0,
		MinWalkSpeed = 9,
	},
	-- DepositZone pad configuration
	DepositZone = {
		Size = Vector3.new(8, 0.5, 8),
		Position = Vector3.new(0, 0.25, 8), -- Near the default spawn area on the Baseplate
		Color = Color3.fromRGB(0, 255, 120), -- Green glow
		Material = Enum.Material.Neon,
	},
}

GameConfig.Core = coreConfig

-- Environment Config (004-neon-environment-menu, 005-arena-bounds-polish)
type EnvironmentLightingConfig = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
}

type EnvironmentAtmosphereConfig = {
	Density: number,
	Offset: number,
	Color: Color3,
	Decay: Color3,
	Glare: number,
	Haze: number,
}

type EnvironmentBloomConfig = {
	Enabled: boolean,
	Intensity: number,
	Size: number,
	Threshold: number,
}

type EnvironmentColorCorrectionConfig = {
	Enabled: boolean,
	Brightness: number,
	Contrast: number,
	Saturation: number,
	TintColor: Color3,
}

type EnvironmentBaseplateConfig = {
	Color: Color3,
	Material: Enum.Material,
	Reflectance: number,
	FallbackSize: Vector3,
	FallbackPosition: Vector3,
}

type EnvironmentSpawnLocationConfig = {
	Color: Color3,
	Material: Enum.Material,
	HideDecals: boolean,
}

type EnvironmentCollisionConfig = {
	CharacterGroup: string,
	WallGroup: string,
	ObstacleGroup: string,
}

type EnvironmentArenaPerimeterConfig = {
	HalfExtent: number,
	WallHeight: number,
	WallThickness: number,
	WallCenterY: number,
	WallColor: Color3,
	WallMaterial: Enum.Material,
	TrimHeight: number,
	TrimThickness: number,
	TrimOffset: number,
	TrimMaterial: Enum.Material,
	TrimColorCyan: Color3,
	TrimColorMagenta: Color3,
	BarrierHeight: number,
	BarrierThickness: number,
	BarrierCenterY: number,
}

type EnvironmentConfig = {
	Lighting: EnvironmentLightingConfig,
	Atmosphere: EnvironmentAtmosphereConfig,
	Bloom: EnvironmentBloomConfig,
	ColorCorrection: EnvironmentColorCorrectionConfig,
	Baseplate: EnvironmentBaseplateConfig,
	SpawnLocation: EnvironmentSpawnLocationConfig,
	Collision: EnvironmentCollisionConfig,
	ArenaPerimeter: EnvironmentArenaPerimeterConfig,
}

local environmentConfig: EnvironmentConfig = {
	-- Crisp cyber-twilight lighting
	Lighting = {
		ClockTime = 18.7, -- Twilight
		Brightness = 2.8, -- Visibly lit arena
		Ambient = Color3.fromRGB(95, 110, 145), -- Cool blue ambient
		OutdoorAmbient = Color3.fromRGB(80, 95, 130), -- Cool outdoor ambient
	},
	-- Light haze for depth without blur
	Atmosphere = {
		Density = 0.18,
		Offset = 0.25,
		Color = Color3.fromRGB(90, 105, 150),
		Decay = Color3.fromRGB(60, 72, 120),
		Glare = 0.1,
		Haze = 0.3,
	},
	-- Tight bloom keeps neon cores, pad, walls, and menu readable and crisp
	Bloom = {
		Enabled = true,
		Intensity = 0.2,
		Size = 12,
		Threshold = 2.0,
	},
	-- Subtle color correction lifts contrast/saturation without darkening
	ColorCorrection = {
		Enabled = true,
		Brightness = 0.02,
		Contrast = 0.08,
		Saturation = 0.15,
		TintColor = Color3.fromRGB(245, 250, 255),
	},
	-- Brighter smooth slate arena floor
	Baseplate = {
		Color = Color3.fromRGB(68, 82, 112),
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.08,
		FallbackSize = Vector3.new(120, 1, 120), -- Used only if Baseplate is missing
		FallbackPosition = Vector3.new(0, -0.5, 0), -- Top surface at Y = 0
	},
	-- Spawn surface restyled to match the arena
	SpawnLocation = {
		Color = Color3.fromRGB(30, 38, 56),
		Material = Enum.Material.Slate,
		HideDecals = true,
	},
	-- Collision groups for characters, solid walls/barriers, and obstacles
	Collision = {
		CharacterGroup = "Characters",
		WallGroup = "Walls",
		ObstacleGroup = "Obstacles",
	},
	-- Dark cyber arena walls with offset Neon trim, backed by four invisible fail-safe barriers
	ArenaPerimeter = {
		HalfExtent = 50, -- Matches Core.Spawn.SpawnRadiusStuds
		WallHeight = 16,
		WallThickness = 2,
		WallCenterY = 8,
		WallColor = Color3.fromRGB(28, 34, 52),
		WallMaterial = Enum.Material.SmoothPlastic,
		TrimHeight = 0.6,
		TrimThickness = 0.2,
		TrimOffset = 0.1,
		TrimMaterial = Enum.Material.Neon,
		TrimColorCyan = Color3.fromRGB(0, 220, 255), -- North/south trim
		TrimColorMagenta = Color3.fromRGB(255, 0, 200), -- East/west trim
		BarrierHeight = 16,
		BarrierThickness = 4,
		BarrierCenterY = 8, -- Bottom flush at Y = 0
	},
}

GameConfig.Environment = environmentConfig

-- Upgrade Pads Config (006-arena-risk-upgrades)
type BagUpgradePadConfig = {
	Name: string,
	Position: Vector3,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material,
	BaseCost: number,
	CostStep: number,
	LevelValues: { number },
}

type SpeedUpgradePadConfig = {
	Name: string,
	Position: Vector3,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material,
	BaseCost: number,
	CostStep: number,
	SpeedBonusPerLevel: number,
	MaxBaseWalkSpeed: number,
}

type UpgradesConfig = {
	FolderName: string,
	PromptActionText: string,
	PromptMaxActivationDistance: number,
	DebounceSeconds: number,
	FeedbackSeconds: number,
	LabelBoardSize: Vector2,
	LabelOffsetY: number,
	LabelMaxDistance: number,
	LabelTextColor: Color3,
	LabelBackgroundColor: Color3,
	LabelBackgroundTransparency: number,
	LabelCornerRadius: UDim,
	LabelStrokeColor: Color3,
	LabelStrokeTransparency: number,
	LabelLevelFormat: string,
	LabelCostFormat: string,
	LabelMaxedText: string,
	InsufficientCashFormat: string,
	BagUpgradePad: BagUpgradePadConfig,
	SpeedUpgradePad: SpeedUpgradePadConfig,
}

local upgradesConfig: UpgradesConfig = {
	FolderName = "Upgrades",
	PromptActionText = "Upgrade",
	PromptMaxActivationDistance = 6,
	DebounceSeconds = 0.5,
	FeedbackSeconds = 1.2,
	LabelBoardSize = Vector2.new(190, 62),
	LabelOffsetY = 4.5,
	LabelMaxDistance = 45,
	LabelTextColor = Color3.fromRGB(225, 245, 255),
	LabelBackgroundColor = Color3.fromRGB(8, 12, 26),
	LabelBackgroundTransparency = 0.2,
	LabelCornerRadius = UDim.new(0, 8),
	LabelStrokeColor = Color3.fromRGB(0, 200, 255),
	LabelStrokeTransparency = 0.4,
	LabelLevelFormat = "Level %d/%d",
	LabelCostFormat = "Next: $%d",
	LabelMaxedText = "MAXED",
	InsufficientCashFormat = "Need $%d",
	BagUpgradePad = {
		Name = "BagUpgradePad",
		Position = Vector3.new(-7, 0.15, 8),
		Size = Vector3.new(4, 0.3, 4),
		Color = Color3.fromRGB(0, 200, 255),
		Material = Enum.Material.Neon,
		BaseCost = 100,
		CostStep = 50,
		LevelValues = { 8, 12 },
	},
	SpeedUpgradePad = {
		Name = "SpeedUpgradePad",
		Position = Vector3.new(7, 0.15, 8),
		Size = Vector3.new(4, 0.3, 4),
		Color = Color3.fromRGB(255, 60, 220),
		Material = Enum.Material.Neon,
		BaseCost = 75,
		CostStep = 50,
		SpeedBonusPerLevel = 4,
		MaxBaseWalkSpeed = 32,
	},
}

GameConfig.Upgrades = upgradesConfig

-- Moving Neon Security Lasers Config (006-arena-risk-upgrades)
type LaserPathConfig = {
	Name: string,
	StartPosition: Vector3,
	EndPosition: Vector3,
}

type SecurityLasersConfig = {
	FolderName: string,
	BeamCount: number,
	BeamSize: Vector3,
	BeamCenterY: number,
	BeamColor: Color3,
	BeamMaterial: Enum.Material,
	CollisionGroup: string,
	CanCollide: boolean,
	CanTouch: boolean,
	SafeRadius: number,
	HitDebounceSeconds: number,
	RespawnPosition: Vector3,
	SweepSeconds: number,
	BeamPaths: { LaserPathConfig },
}

local securityLasersConfig: SecurityLasersConfig = {
	FolderName = "SecurityLasers",
	BeamCount = 4,
	BeamSize = Vector3.new(1.2, 6, 1.2),
	BeamCenterY = 3,
	BeamColor = Color3.fromRGB(255, 30, 30),
	BeamMaterial = Enum.Material.Neon,
	CollisionGroup = "Obstacles",
	CanCollide = false,
	CanTouch = true,
	SafeRadius = 18,
	HitDebounceSeconds = 1.5,
	RespawnPosition = Vector3.new(0, 4, 0),
	SweepSeconds = 4.5,
	BeamPaths = {
		{
			Name = "Laser1",
			StartPosition = Vector3.new(-32, 3, -32),
			EndPosition = Vector3.new(32, 3, -32),
		},
		{
			Name = "Laser2",
			StartPosition = Vector3.new(-32, 3, 32),
			EndPosition = Vector3.new(32, 3, 32),
		},
		{
			Name = "Laser3",
			StartPosition = Vector3.new(32, 3, -32),
			EndPosition = Vector3.new(32, 3, 32),
		},
		{
			Name = "Laser4",
			StartPosition = Vector3.new(-32, 3, -32),
			EndPosition = Vector3.new(-32, 3, 32),
		},
	},
}

GameConfig.SecurityLasers = securityLasersConfig

-- Live HUD Config (006-arena-risk-upgrades)
type HudConfig = {
	GuiName: string,
	MenuGuiName: string,
	LeaderstatsFolderName: string,
	CashValueName: string,
	BagCountValueName: string,
	MaxBagSizeValueName: string,
	PanelAnchorPoint: Vector2,
	PanelPosition: UDim2,
	PanelSize: UDim2,
	PanelColor: Color3,
	PanelTransparency: number,
	PanelCornerRadius: UDim,
	StrokeColor: Color3,
	StrokeThickness: number,
	StrokeTransparency: number,
	Padding: number,
	Gap: number,
	LabelHeight: number,
	Font: Enum.Font,
	TextSize: number,
	TextXAlignment: Enum.TextXAlignment,
	CashTextColor: Color3,
	BagTextColor: Color3,
	CashFormat: string,
	BagFormat: string,
	DefaultBagSize: number,
}

local hudConfig: HudConfig = {
	GuiName = "HudGui",
	MenuGuiName = "MainMenuGui",
	LeaderstatsFolderName = "leaderstats",
	CashValueName = "Cash",
	BagCountValueName = "BagCount",
	MaxBagSizeValueName = "MaxBagSize",
	PanelAnchorPoint = Vector2.new(0, 0),
	PanelPosition = UDim2.new(0, 16, 0, 72),
	PanelSize = UDim2.new(0, 190, 0, 78),
	PanelColor = Color3.fromRGB(8, 12, 26),
	PanelTransparency = 0.25,
	PanelCornerRadius = UDim.new(0, 12),
	StrokeColor = Color3.fromRGB(0, 200, 255),
	StrokeThickness = 1,
	StrokeTransparency = 0.45,
	Padding = 12,
	Gap = 4,
	LabelHeight = 22,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Left,
	CashTextColor = Color3.fromRGB(120, 255, 220),
	BagTextColor = Color3.fromRGB(170, 230, 255),
	CashFormat = "CASH: $%d",
	BagFormat = "BAG: %d/%d",
	DefaultBagSize = GameConfig.Core.Carry.MaxBagSize,
}

GameConfig.Hud = hudConfig

-- Main Menu Config (004-neon-environment-menu, 005-arena-bounds-polish, 006-arena-risk-upgrades)
type MenuCameraConfig = {
	StartPosition: Vector3,
	EndPosition: Vector3,
	LookAt: Vector3,
	SwaySeconds: number,
}

type MenuStyleConfig = {
	BackdropColor: Color3,
	BackdropTransparency: number,
	PanelColor: Color3,
	PanelGradientTop: Color3,
	PanelGradientBottom: Color3,
	PanelCornerRadius: UDim,
	PanelStrokeThickness: number,
	PanelStrokeTransparency: number,
	HoverStrokeThickness: number,
	HoverStrokeTransparency: number,
	AccentColor: Color3,
	TitleColor: Color3,
	TaglineColor: Color3,
	StatusColor: Color3,
	LoadingTrackColor: Color3,
	LoadingBarColor: Color3,
	LoadingBarStartColor: Color3,
	LoadingBarEndColor: Color3,
	PrimaryGradientStart: Color3,
	PrimaryGradientEnd: Color3,
	PrimaryTextColor: Color3,
	PrimaryTextStrokeColor: Color3,
	PrimaryTextStrokeThickness: number,
	PrimaryTextStrokeTransparency: number,
	PulseScale: number,
	PulseSeconds: number,
	ButtonColor: Color3,
	ButtonTextColor: Color3,
	SecondaryColor: Color3,
	SecondaryTransparency: number,
	SecondaryTextColor: Color3,
	SecondaryCornerRadius: UDim,
	SecondaryStrokeColor: Color3,
	SecondaryStrokeThickness: number,
	SecondaryStrokeTransparency: number,
	ToastColor: Color3,
	ToastTextColor: Color3,
	TopBarColor: Color3,
	TopBarTransparency: number,
	TopBarHeight: number,
	BarHideSeconds: number,
	ButtonShowSeconds: number,
	SecondaryShowSeconds: number,
}

type MenuConfig = {
	Title: string,
	PlayButtonText: string,
	Tagline: string,
	HypeMessages: { string },
	HypeMessageIntervalSeconds: number,
	SecondaryButtons: { string },
	ComingSoonText: string,
	ToastFadeSeconds: number,
	ToastVisibleSeconds: number,
	LoadingDurationSeconds: number,
	FadeOutSeconds: number,
	PanelHeight: number,
	ActionSlotHeight: number,
	ShowTopBar: boolean,
	LockedWalkSpeed: number,
	LockedJumpPower: number,
	DefaultWalkSpeed: number,
	DefaultJumpPower: number,
	Camera: MenuCameraConfig,
	Style: MenuStyleConfig,
}

local menuConfig: MenuConfig = {
	Title = "NEON HEIST",
	PlayButtonText = "ENTER HEIST",
	Tagline = "Steal the Cores. Beat the Grid. Cash Out.",
	HypeMessages = {
		"Bypassing vault firewall...",
		"Deploying neon cores...",
		"VAULT UNLOCKED",
	},
	HypeMessageIntervalSeconds = 0.58,
	SecondaryButtons = {
		"Shop",
		"Codes",
		"Settings",
	},
	ComingSoonText = "Coming Soon",
	ToastFadeSeconds = 0.2,
	ToastVisibleSeconds = 1.2,
	LoadingDurationSeconds = 1.75, -- Within 1.5-2.0s loading window
	FadeOutSeconds = 0.35, -- Within 0.3-0.5s fade-out window
	PanelHeight = 520,
	ActionSlotHeight = 56,
	ShowTopBar = true,
	-- Character movement while the menu is open vs. restored on ENTER HEIST
	LockedWalkSpeed = 0,
	LockedJumpPower = 0,
	DefaultWalkSpeed = 16,
	DefaultJumpPower = 50,
	-- Scriptable showcase camera framing the arena center from higher up
	Camera = {
		StartPosition = Vector3.new(0, 58, 44),
		EndPosition = Vector3.new(6, 58, 40),
		LookAt = Vector3.new(0, 0, 5),
		SwaySeconds = 6,
	},
	-- Dark cyber glass overlay palette
	Style = {
		BackdropColor = Color3.fromRGB(5, 8, 18),
		BackdropTransparency = 0.35, -- Subtly dimmed arena remains visible
		PanelColor = Color3.fromRGB(10, 14, 28),
		PanelGradientTop = Color3.fromRGB(18, 26, 48),
		PanelGradientBottom = Color3.fromRGB(6, 9, 20),
		PanelCornerRadius = UDim.new(0, 18),
		PanelStrokeThickness = 2,
		PanelStrokeTransparency = 0.15,
		HoverStrokeThickness = 3,
		HoverStrokeTransparency = 0,
		AccentColor = Color3.fromRGB(0, 220, 255),
		TitleColor = Color3.fromRGB(170, 240, 255),
		TaglineColor = Color3.fromRGB(140, 200, 230),
		StatusColor = Color3.fromRGB(0, 255, 210),
		LoadingTrackColor = Color3.fromRGB(12, 18, 34),
		LoadingBarColor = Color3.fromRGB(0, 255, 170),
		LoadingBarStartColor = Color3.fromRGB(0, 255, 255),
		LoadingBarEndColor = Color3.fromRGB(255, 0, 200),
		PrimaryGradientStart = Color3.fromRGB(0, 230, 255),
		PrimaryGradientEnd = Color3.fromRGB(40, 90, 255),
		PrimaryTextColor = Color3.fromRGB(255, 255, 255),
		PrimaryTextStrokeColor = Color3.fromRGB(4, 8, 18),
		PrimaryTextStrokeThickness = 2,
		PrimaryTextStrokeTransparency = 0.1,
		PulseScale = 1.04,
		PulseSeconds = 1.1,
		ButtonColor = Color3.fromRGB(0, 220, 255),
		ButtonTextColor = Color3.fromRGB(5, 8, 18),
		SecondaryColor = Color3.fromRGB(14, 20, 38),
		SecondaryTransparency = 0.15,
		SecondaryTextColor = Color3.fromRGB(150, 220, 255),
		SecondaryCornerRadius = UDim.new(1, 0),
		SecondaryStrokeColor = Color3.fromRGB(90, 150, 190),
		SecondaryStrokeThickness = 1,
		SecondaryStrokeTransparency = 0.35,
		ToastColor = Color3.fromRGB(8, 12, 26),
		ToastTextColor = Color3.fromRGB(0, 255, 210),
		TopBarColor = Color3.fromRGB(4, 8, 18),
		TopBarTransparency = 0.35,
		TopBarHeight = 78,
		BarHideSeconds = 0.25,
		ButtonShowSeconds = 0.25,
		SecondaryShowSeconds = 0.3,
	},
}

GameConfig.Menu = menuConfig

-- Example usage helpers (optional, can be accessed via GameConfig.Core.*)
-- Example: local maxCores = GameConfig.Core.Spawn.MaxActiveCores
-- Example: local radius = GameConfig.Core.Spawn.SpawnRadiusStuds

return GameConfig

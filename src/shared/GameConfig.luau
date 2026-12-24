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

-- Live HUD Config (006-arena-risk-upgrades, 007-timer-levels-saving)
type HudTimerConfig = {
	AnchorPoint: Vector2,
	Position: UDim2,
	Size: UDim2,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	CornerRadius: UDim,
	Font: Enum.Font,
	TextSize: number,
	TextColor: Color3,
	WarningColor: Color3,
	SurgeIndicatorColor: Color3,
}

type HudLevelBadgeConfig = {
	Position: UDim2,
	Size: UDim2,
	TextFormat: string,
	ProgressFormat: string,
	ClearedText: string,
	LockedTextFormat: string,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	TextColor: Color3,
	ClearedColor: Color3,
	CornerRadius: UDim,
	Font: Enum.Font,
	TextSize: number,
}

type HudSurgeConfig = {
	AnchorPoint: Vector2,
	Position: UDim2,
	Size: UDim2,
	TextSize: number,
	Color: Color3,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	Font: Enum.Font,
}

type HudStreakConfig = {
	AnchorPoint: Vector2,
	Position: UDim2,
	Size: UDim2,
	Format: string,
	TextColor: Color3,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	TextSize: number,
	CornerRadius: UDim,
	Font: Enum.Font,
}

type HudSummaryConfig = {
	AnchorPoint: Vector2,
	Position: UDim2,
	Size: UDim2,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	StrokeColor: Color3,
	TextColor: Color3,
	TitleColor: Color3,
	SoCloseColor: Color3,
	TitleText: string,
	CashEarnedFormat: string,
	CoresDepositedFormat: string,
	LevelProgressFormat: string,
	BestScoreFormat: string,
	BonusStreakFormat: string,
	SoCloseFormat: string,
	PlayAgainText: string,
	LevelCompleteTitle: string,
	NextLevelText: string,
	MenuText: string,
	NewBestText: string,
	DisplaySeconds: number,
	CornerRadius: UDim,
	Font: Enum.Font,
	TextSize: number,
	Padding: number,
	Gap: number,
}

type HudFeedbackConfig = {
	VignetteColor: Color3,
	VignetteBackgroundTransparency: number,
	VignetteStrokeTransparency: number,
	VignetteThickness: number,
	VignetteFlashSeconds: number,
	ShakeDurationSeconds: number,
	ShakeMagnitude: number,
}

type HudMuteConfig = {
	AnchorPoint: Vector2,
	Position: UDim2,
	Size: UDim2,
	TextSize: number,
	OnText: string,
	OffText: string,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	TextColor: Color3,
	MutedTextColor: Color3,
	CornerRadius: UDim,
	StrokeColor: Color3,
	StrokeTransparency: number,
	Font: Enum.Font,
}

type HudExtraTimeOfferConfig = {
	AnchorPoint: Vector2,
	Position: UDim2,
	Size: UDim2,
	Text: string,
	TextSize: number,
	BackgroundColor: Color3,
	BackgroundTransparency: number,
	TextColor: Color3,
	StrokeColor: Color3,
	CornerRadius: UDim,
	Font: Enum.Font,
}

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
	Timer: HudTimerConfig,
	LevelBadge: HudLevelBadgeConfig,
	Surge: HudSurgeConfig,
	Streak: HudStreakConfig,
	Summary: HudSummaryConfig,
	Feedback: HudFeedbackConfig,
	Mute: HudMuteConfig,
	ExtraTimeOffer: HudExtraTimeOfferConfig,
}

local hudConfig: HudConfig = {
	GuiName = "HudGui",
	MenuGuiName = "MainMenuGui",
	LeaderstatsFolderName = "leaderstats",
	CashValueName = "Cash",
	BagCountValueName = "BagCount",
	MaxBagSizeValueName = "MaxBagSize",
	PanelAnchorPoint = Vector2.new(0, 0),
	PanelPosition = UDim2.new(0, 16, 0, 16),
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
	Timer = {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.new(0, 170, 0, 46),
		BackgroundColor = Color3.fromRGB(8, 12, 26),
		BackgroundTransparency = 0.2,
		CornerRadius = UDim.new(0, 12),
		Font = Enum.Font.GothamBold,
		TextSize = 28,
		TextColor = Color3.fromRGB(225, 245, 255),
		WarningColor = Color3.fromRGB(255, 80, 70),
		SurgeIndicatorColor = Color3.fromRGB(255, 80, 70),
	},
	LevelBadge = {
		Position = UDim2.new(0.5, 0, 0, 68),
		Size = UDim2.new(0, 260, 0, 42),
		TextFormat = "LEVEL %d",
		ProgressFormat = "$%d / $%d",
		ClearedText = "LEVEL CLEARED",
		LockedTextFormat = "LOCKED — Reach $%d in a shift",
		BackgroundColor = Color3.fromRGB(8, 12, 26),
		BackgroundTransparency = 0.25,
		TextColor = Color3.fromRGB(170, 230, 255),
		ClearedColor = Color3.fromRGB(0, 255, 170),
		CornerRadius = UDim.new(0, 12),
		Font = Enum.Font.GothamBold,
		TextSize = 16,
	},
	Surge = {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 116),
		Size = UDim2.new(0, 190, 0, 26),
		TextSize = 16,
		Color = Color3.fromRGB(255, 80, 70),
		BackgroundColor = Color3.fromRGB(30, 4, 8),
		BackgroundTransparency = 0.25,
		Font = Enum.Font.GothamBold,
	},
	Streak = {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 16, 0, 100),
		Size = UDim2.new(0, 200, 0, 30),
		Format = "STREAK x%.2f",
		TextColor = Color3.fromRGB(255, 215, 0),
		BackgroundColor = Color3.fromRGB(8, 12, 26),
		BackgroundTransparency = 0.3,
		TextSize = 16,
		CornerRadius = UDim.new(0, 10),
		Font = Enum.Font.GothamBold,
	},
	Summary = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 360, 0, 370),
		BackgroundColor = Color3.fromRGB(8, 12, 26),
		BackgroundTransparency = 0.12,
		StrokeColor = Color3.fromRGB(0, 220, 255),
		TextColor = Color3.fromRGB(225, 245, 255),
		TitleColor = Color3.fromRGB(0, 255, 210),
		SoCloseColor = Color3.fromRGB(255, 190, 90),
		TitleText = "SHIFT SUMMARY",
		CashEarnedFormat = "CASH EARNED: $%d",
		CoresDepositedFormat = "CORES DEPOSITED: %d",
		LevelProgressFormat = "LEVEL PROGRESS: $%d / $%d",
		BestScoreFormat = "BEST SCORE: $%d",
		BonusStreakFormat = "STREAK x%.2f  |  BONUS +$%d",
		SoCloseFormat = "So close! $%d to go",
		PlayAgainText = "PLAY AGAIN",
		LevelCompleteTitle = "LEVEL COMPLETE",
		NextLevelText = "NEXT LEVEL",
		MenuText = "MENU",
		NewBestText = "NEW BEST",
		DisplaySeconds = 3,
		CornerRadius = UDim.new(0, 16),
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		Padding = 18,
		Gap = 8,
	},
	Feedback = {
		VignetteColor = Color3.fromRGB(255, 30, 30),
		VignetteBackgroundTransparency = 0.78,
		VignetteStrokeTransparency = 0.2,
		VignetteThickness = 90,
		VignetteFlashSeconds = 0.45,
		ShakeDurationSeconds = 0.35,
		ShakeMagnitude = 0.5,
	},
	Mute = {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.new(0, 120, 0, 40),
		TextSize = 16,
		OnText = "SOUND ON",
		OffText = "SOUND OFF",
		BackgroundColor = Color3.fromRGB(8, 12, 26),
		BackgroundTransparency = 0.25,
		TextColor = Color3.fromRGB(150, 220, 255),
		MutedTextColor = Color3.fromRGB(255, 120, 120),
		CornerRadius = UDim.new(0, 12),
		StrokeColor = Color3.fromRGB(0, 200, 255),
		StrokeTransparency = 0.45,
		Font = Enum.Font.GothamBold,
	},
	ExtraTimeOffer = {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 64),
		Size = UDim2.new(0, 150, 0, 44),
		Text = "+15s EXTRA TIME",
		TextSize = 16,
		BackgroundColor = Color3.fromRGB(30, 8, 40),
		BackgroundTransparency = 0.15,
		TextColor = Color3.fromRGB(255, 210, 120),
		StrokeColor = Color3.fromRGB(255, 170, 60),
		CornerRadius = UDim.new(0, 12),
		Font = Enum.Font.GothamBold,
	},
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

-- ============================================================================
-- Phase 007 (007-timer-levels-saving) config blocks
-- ============================================================================

-- Levels Config (T001)
type LaserSpeedProfile = "Slow" | "Normal" | "Fast" | "FastReversing"

type LevelDefinition = {
	Id: number,
	DisplayName: string,
	UnlockTarget: number,
	ShiftSeconds: number,
	LaserCount: number,
	LaserSpeedProfile: LaserSpeedProfile,
	SweepSeconds: number,
	BeamPathIndexes: { number },
	ReverseAtEndpoints: boolean,
	OpposingStartOffset: number?,
}

type LevelsConfig = {
	MaxLevel: number,
	DefaultLevel: number,
	Definitions: { [number]: LevelDefinition },
	UnlockMessageFormat: string,
	ClearedText: string,
	LockedTextFormat: string,
	ProgressFormat: string,
	RespawnPosition: Vector3,
	PanelTitle: string,
	CurrentText: string,
	SelectButtonText: string,
	CloseButtonText: string,
	TargetFormat: string,
	DurationFormat: string,
}

local levelsConfig: LevelsConfig = {
	MaxLevel = 4,
	DefaultLevel = 1,
	UnlockMessageFormat = "Reach $%d deposits in a shift to unlock %s",
	ClearedText = "LEVEL CLEARED",
	LockedTextFormat = "LOCKED — Reach $%d in a shift",
	ProgressFormat = "$%d / $%d",
	RespawnPosition = Vector3.new(0, 4, 0),
	PanelTitle = "SELECT LEVEL",
	CurrentText = "ACTIVE",
	SelectButtonText = "SELECT",
	CloseButtonText = "CLOSE",
	TargetFormat = "Target: $%d",
	DurationFormat = "%d seconds",
	Definitions = {
		[1] = {
			Id = 1,
			DisplayName = "Level 1",
			UnlockTarget = 0,
			ShiftSeconds = 60,
			LaserCount = 2,
			LaserSpeedProfile = "Slow",
			SweepSeconds = 6.0,
			BeamPathIndexes = { 1, 2 },
			ReverseAtEndpoints = true,
		},
		[2] = {
			Id = 2,
			DisplayName = "Level 2",
			UnlockTarget = 250,
			ShiftSeconds = 60,
			LaserCount = 4,
			LaserSpeedProfile = "Normal",
			SweepSeconds = 4.5,
			BeamPathIndexes = { 1, 2, 3, 4 },
			ReverseAtEndpoints = true,
		},
		[3] = {
			Id = 3,
			DisplayName = "Level 3",
			UnlockTarget = 1000,
			ShiftSeconds = 55,
			LaserCount = 4,
			LaserSpeedProfile = "Fast",
			SweepSeconds = 3.0,
			BeamPathIndexes = { 1, 2, 3, 4 },
			ReverseAtEndpoints = true,
		},
		[4] = {
			Id = 4,
			DisplayName = "Level 4",
			UnlockTarget = 3000,
			ShiftSeconds = 50,
			LaserCount = 4,
			LaserSpeedProfile = "FastReversing",
			SweepSeconds = 3.0,
			BeamPathIndexes = { 1, 2, 3, 4 },
			ReverseAtEndpoints = true,
			OpposingStartOffset = 0.5,
		},
	},
}

GameConfig.Levels = levelsConfig

-- Shift / Timer / Surge / Settlement Config (T002)
type ShiftConfig = {
	LobbyPhase: string,
	ActivePhase: string,
	SummaryPhase: string,
	TickSeconds: number,
	LaserSurgeThresholdSeconds: number,
	LaserSurgeSpeedMultiplier: number,
	SurgeDepositBonus: number,
	SurgeBgmPlaybackSpeed: number,
	PadEnterDebounceSeconds: number,
	UndepositedSettleRatio: number,
	SummarySeconds: number,
	TimerFormat: string,
	SurgeIndicatorText: string,
	SurgeGlowColor: Color3,
	SurgeGlowIntensity: number,
	RespawnPosition: Vector3,
	CashEarnedFormat: string,
	CoresDepositedFormat: string,
	LevelProgressFormat: string,
	BestScoreFormat: string,
	LevelClearedFormat: string,
	LevelUnlockedFormat: string,
	NextShiftText: string,
}

local shiftConfig: ShiftConfig = {
	LobbyPhase = "Lobby",
	ActivePhase = "Active",
	SummaryPhase = "Summary",
	TickSeconds = 0.2,
	LaserSurgeThresholdSeconds = 15,
	LaserSurgeSpeedMultiplier = 1.6,
	SurgeDepositBonus = 1.25,
	SurgeBgmPlaybackSpeed = 1.15,
	PadEnterDebounceSeconds = 1.5,
	UndepositedSettleRatio = 0.5,
	SummarySeconds = 3,
	TimerFormat = "%02d:%02d",
	SurgeIndicatorText = "LASER SURGE",
	SurgeGlowColor = Color3.fromRGB(255, 40, 40),
	SurgeGlowIntensity = 2.5,
	RespawnPosition = Vector3.new(0, 4, 0),
	CashEarnedFormat = "CASH EARNED: $%d",
	CoresDepositedFormat = "CORES DEPOSITED: %d",
	LevelProgressFormat = "LEVEL PROGRESS: $%d / $%d",
	BestScoreFormat = "BEST SCORE: $%d",
	LevelClearedFormat = "LEVEL %d CLEARED",
	LevelUnlockedFormat = "LEVEL %d UNLOCKED",
	NextShiftText = "NEXT SHIFT STARTING...",
}

GameConfig.Shift = shiftConfig

-- Retention: Streak, Personal Best, Milestones (T003)
type MilestoneDefinition = {
	Cores: number,
	BonusCash: number,
}

type RetentionConfig = {
	BaseMultiplier: number,
	StreakStep: number,
	MaxMultiplier: number,
	StreakFormat: string,
	Milestones: { MilestoneDefinition },
	MilestoneNotifyFormat: string,
	MilestoneResetUtcHour: number,
	NewBestText: string,
}

local retentionConfig: RetentionConfig = {
	BaseMultiplier = 1.0,
	StreakStep = 0.25,
	MaxMultiplier = 2.0,
	StreakFormat = "STREAK x%.2f",
	Milestones = {
		{ Cores = 5, BonusCash = 100 },
		{ Cores = 15, BonusCash = 400 },
		{ Cores = 30, BonusCash = 1000 },
	},
	MilestoneNotifyFormat = "%d CORES: +$%d BONUS",
	MilestoneResetUtcHour = 0,
	NewBestText = "NEW BEST",
}

GameConfig.Retention = retentionConfig

-- Persistence Config (T004)
type PersistenceConfig = {
	DataStoreName: string,
	ReceiptStoreName: string,
	ProfileVersion: number,
	ProfileKeyPrefix: string,
	ReceiptKeyPrefix: string,
	MaxLoadAttempts: number,
	MaxSaveAttempts: number,
	BaseRetrySeconds: number,
	BackoffMultiplier: number,
	PeriodicSaveSeconds: number,
	BindToCloseBudgetSeconds: number,
	StudioFallbackMessage: string,
	ReceiptClaimTimeoutSeconds: number,
}

local persistenceConfig: PersistenceConfig = {
	DataStoreName = "NeonHeistPlayerProfiles_v1",
	ReceiptStoreName = "NeonHeistReceiptLedger_v1",
	ProfileVersion = 1,
	ProfileKeyPrefix = "Player_",
	ReceiptKeyPrefix = "Receipt_",
	MaxLoadAttempts = 3,
	MaxSaveAttempts = 3,
	BaseRetrySeconds = 0.5,
	BackoffMultiplier = 2,
	PeriodicSaveSeconds = 90,
	BindToCloseBudgetSeconds = 25,
	StudioFallbackMessage = "DataStore unavailable; using in-memory session profile.",
	ReceiptClaimTimeoutSeconds = 60,
}

GameConfig.Persistence = persistenceConfig

-- Monetization Config (T005) -- all IDs default to 0 = safe no-op
type GamepassDefinition = {
	Id: number,
	Name: string,
	Description: string,
	CashMultiplier: number?,
	BonusSlots: number?,
}

type ProductDefinition = {
	Id: number,
	Name: string,
	Description: string,
	Seconds: number?,
	OfferWindowSeconds: number?,
	Cash: number?,
	DurationSeconds: number?,
	SpawnIntervalSeconds: number?,
	MaxActiveCores: number?,
	Rarity: string?,
	ReviveCount: number?,
	ShieldHits: number?,
}

type MonetizationConfig = {
	Gamepasses: {
		DoubleCash: GamepassDefinition,
		ExtraBag: GamepassDefinition,
	},
	Products: {
		ExtraTime: ProductDefinition,
		InstantCash: ProductDefinition,
		EpicCoreRain: ProductDefinition,
		InstantRevive: ProductDefinition,
		LaserShield: ProductDefinition,
	},
	ProductKeys: {
		ExtraTime: string,
		InstantCash: string,
		EpicCoreRain: string,
		InstantRevive: string,
		LaserShield: string,
	},
	OwnershipCacheSeconds: number,
	OwnershipFailureRetrySeconds: number,
	MaxReceiptAttempts: number,
	NoIdLabel: string,
	ShopTitle: string,
	BuyButtonText: string,
	OwnedText: string,
	ShopCloseText: string,
	PurchaseSuccessFormat: string,
	PurchaseFailedFormat: string,
	OfferUnavailableMessage: string,
	RequestRateLimitSeconds: number,
	EpicRainAnnouncement: string,
}

local monetizationConfig: MonetizationConfig = {
	Gamepasses = {
		DoubleCash = {
			Id = 0,
			Name = "2x Cash Pass",
			Description = "Permanently earns 2x Cash from core deposits (including streak bonuses) and milestone rewards.",
			CashMultiplier = 2,
		},
		ExtraBag = {
			Id = 0,
			Name = "Extra Bag (+3 Slots)",
			Description = "Permanently adds +3 maximum bag slots on top of your bag upgrades.",
			BonusSlots = 3,
		},
	},
	Products = {
		ExtraTime = {
			Id = 0,
			Name = "+15s Extra Time",
			Description = "Adds 15 seconds to the current shift. Offered only in the final 10 seconds.",
			Seconds = 15,
			OfferWindowSeconds = 10,
		},
		InstantCash = {
			Id = 0,
			Name = "Instant Cash Pack",
			Description = "Adds a fixed $1,000 Cash immediately. Not doubled by 2x Cash Pass.",
			Cash = 1000,
		},
		EpicCoreRain = {
			Id = 0,
			Name = "Server Epic Core Rain",
			Description = "For 30 seconds, Epic cores spawn rapidly across the arena for everyone in the server.",
			DurationSeconds = 30,
			SpawnIntervalSeconds = 1,
			MaxActiveCores = 12,
			Rarity = "Epic",
		},
		InstantRevive = {
			Id = 0,
			Name = "Instant Revive",
			Description = "Once per round, revives you and keeps your undeposited cores and Win Streak intact.",
			ReviveCount = 1,
		},
		LaserShield = {
			Id = 0,
			Name = "Laser Shield",
			Description = "Absorbs the next laser hit, keeping your carried cores and Win Streak safe.",
			ShieldHits = 1,
		},
	},
	ProductKeys = {
		ExtraTime = "ExtraTime",
		InstantCash = "InstantCash",
		EpicCoreRain = "EpicCoreRain",
		InstantRevive = "InstantRevive",
		LaserShield = "LaserShield",
	},
	OwnershipCacheSeconds = 60,
	OwnershipFailureRetrySeconds = 5,
	MaxReceiptAttempts = 3,
	NoIdLabel = "Unavailable",
	ShopTitle = "SHOP",
	BuyButtonText = "BUY",
	OwnedText = "OWNED",
	ShopCloseText = "CLOSE",
	PurchaseSuccessFormat = "%s unlocked!",
	PurchaseFailedFormat = "%s is unavailable.",
	OfferUnavailableMessage = "Offer not available right now.",
	RequestRateLimitSeconds = 1,
	EpicRainAnnouncement = "SERVER EVENT: Server Epic Core Rain — Epic cores spawning for 30 seconds!",
}

GameConfig.Monetization = monetizationConfig

-- Remotes Config (T006)
type RemotesConfig = {
	FolderName: string,
	EnteredHeist: string,
	ShiftState: string,
	ProfileState: string,
	RoundSummary: string,
	Notify: string,
	Announcement: string,
	CollectRequest: string,
	CollectResult: string,
	SelectLevel: string,
	RequestProductPurchase: string,
	CoreRainState: string,
	PlayAgain: string,
	Events: { string },
	Functions: { string },
}

local remotesConfig: RemotesConfig = {
	FolderName = "NeonHeistRemotes",
	EnteredHeist = "EnteredHeist",
	ShiftState = "ShiftState",
	ProfileState = "ProfileState",
	RoundSummary = "RoundSummary",
	Notify = "Notify",
	Announcement = "Announcement",
	CollectRequest = "CollectRequest",
	CollectResult = "CollectResult",
	SelectLevel = "SelectLevel",
	RequestProductPurchase = "RequestProductPurchase",
	CoreRainState = "CoreRainState",
	PlayAgain = "PlayAgain",
	Events = {
		"EnteredHeist",
		"ShiftState",
		"ProfileState",
		"RoundSummary",
		"Notify",
		"Announcement",
		"CollectResult",
		"CoreRainState",
		"PlayAgain",
	},
	Functions = {
		"CollectRequest",
		"SelectLevel",
		"RequestProductPurchase",
	},
}

GameConfig.Remotes = remotesConfig

-- Mobile On-Screen Controls Config (T008)
type MobileConfig = {
	EnabledByTouch: boolean,
	GuiName: string,
	SafePadding: number,
	DPad: {
		AnchorPoint: Vector2,
		Position: UDim2,
		ButtonSize: UDim2,
		Offsets: { Up: Vector2, Down: Vector2, Left: Vector2, Right: Vector2 },
	},
	Jump: {
		AnchorPoint: Vector2,
		Position: UDim2,
		Size: UDim2,
	},
	Collect: {
		AnchorPoint: Vector2,
		Position: UDim2,
		Size: UDim2,
	},
	ButtonColor: Color3,
	ButtonTransparency: number,
	PressedTransparency: number,
	StrokeColor: Color3,
	StrokeTransparency: number,
	StrokeThickness: number,
	CornerRadius: UDim,
	Font: Enum.Font,
	TextSize: number,
	TextColor: Color3,
	DirectionLabels: { Up: string, Down: string, Left: string, Right: string, Jump: string, Collect: string },
	FeedbackDurationSeconds: number,
	FeedbackTextColor: Color3,
	BagFullMessage: string,
	NoCoreMessage: string,
	CollectedMessage: string,
	MoveDeadzone: number,
}

local mobileConfig: MobileConfig = {
	EnabledByTouch = true,
	GuiName = "MobileControlsGui",
	SafePadding = 20,
	DPad = {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 20, 1, -20),
		ButtonSize = UDim2.new(0, 72, 0, 72),
		Offsets = {
			Up = Vector2.new(80, 0),
			Down = Vector2.new(80, 160),
			Left = Vector2.new(0, 80),
			Right = Vector2.new(160, 80),
		},
	},
	Jump = {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.new(0, 92, 0, 92),
	},
	Collect = {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -124),
		Size = UDim2.new(0, 96, 0, 96),
	},
	ButtonColor = Color3.fromRGB(8, 12, 26),
	ButtonTransparency = 0.25,
	PressedTransparency = 0.05,
	StrokeColor = Color3.fromRGB(0, 220, 255),
	StrokeTransparency = 0.35,
	StrokeThickness = 2,
	CornerRadius = UDim.new(0, 16),
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor = Color3.fromRGB(220, 245, 255),
	DirectionLabels = {
		Up = "▲",
		Down = "▼",
		Left = "◀",
		Right = "▶",
		Jump = "JUMP",
		Collect = "COLLECT",
	},
	FeedbackDurationSeconds = 1.2,
	FeedbackTextColor = Color3.fromRGB(255, 210, 120),
	BagFullMessage = "Bag full",
	NoCoreMessage = "No core in range",
	CollectedMessage = "Collected!",
	MoveDeadzone = 0.05,
}

GameConfig.Mobile = mobileConfig

-- Performance Config (T009)
type PerformanceConfig = {
	LowEndQualityMax: number,
	MobileAlwaysReduced: boolean,
	DisableGlobalShadowsLowEnd: boolean,
	DisableBloomLowEnd: boolean,
	DisableCoreLightsLowEnd: boolean,
	DisableCoreBobbingLowEnd: boolean,
	CoreFolderName: string,
	LaserFolderName: string,
}

local performanceConfig: PerformanceConfig = {
	LowEndQualityMax = 2,
	MobileAlwaysReduced = true,
	DisableGlobalShadowsLowEnd = true,
	DisableBloomLowEnd = true,
	DisableCoreLightsLowEnd = true,
	DisableCoreBobbingLowEnd = false,
	CoreFolderName = "ActiveCores",
	LaserFolderName = "SecurityLasers",
}

GameConfig.Performance = performanceConfig

-- Audio Config (T010)
type AudioSfxConfig = {
	Bgm: string,
	Collect: string,
	PadEnter: string,
	Deposit: string,
	Purchase: string,
	LaserHum: string,
	LaserHit: string,
	SurgeStart: string,
	Milestone: string,
	UiClick: string,
	Summary: string,
}

type AudioConfig = {
	SoundGroupName: string,
	DefaultVolume: number,
	MutedVolume: number,
	BgmVolume: number,
	SfxVolume: number,
	LaserSfxVolume: number,
	CollectPitchWindowSeconds: number,
	CollectPitchStep: number,
	MaxCollectPitch: number,
	MusicId: string,
	SfxIds: AudioSfxConfig,
	MuteStateText: string,
	UnmuteStateText: string,
}

local audioConfig: AudioConfig = {
	SoundGroupName = "NeonHeistGameAudio",
	DefaultVolume = 0.6,
	MutedVolume = 0,
	BgmVolume = 0.09,
	SfxVolume = 1,
	LaserSfxVolume = 0.9,
	CollectPitchWindowSeconds = 3,
	CollectPitchStep = 0.08,
	MaxCollectPitch = 2,
	MusicId = "",
	SfxIds = {
		Bgm = "rbxassetid://133622391043741",
		Collect = "rbxassetid://1169755927",
		PadEnter = "rbxassetid://3338693601",
		Deposit = "rbxassetid://7112275565",
		Purchase = "rbxassetid://1837768444",
		LaserHum = "rbxasset://sounds/bass.wav",
		LaserHit = "rbxassetid://18741159690",
		SurgeStart = "rbxassetid://7136378143",
		Milestone = "rbxassetid://1837768444",
		UiClick = "rbxassetid://6655851046",
		Summary = "rbxasset://sounds/electronicpingshort.wav",
	},
	MuteStateText = "MUTED",
	UnmuteStateText = "SOUND ON",
}

GameConfig.Audio = audioConfig

-- Example usage helpers (optional, can be accessed via GameConfig.Core.*)
-- Example: local maxCores = GameConfig.Core.Spawn.MaxActiveCores
-- Example: local radius = GameConfig.Core.Spawn.SpawnRadiusStuds

return GameConfig

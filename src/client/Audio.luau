--!strict
-- Audio.luau: client-side session audio controller backed by a single
-- SoundGroup. Loops named BGM, plays named neon SFX (skipping empty/"0" ids),
-- ramps Collect pitch on consecutive pickups, raises Laser Surge BGM speed and
-- Laser Hum, and applies session mute to current/future sounds.

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local audioConfig = GameConfig.Audio
local shiftConfig = GameConfig.Shift

local Audio = {}

local muted: boolean = false
local surgeActive: boolean = false
local soundGroup: SoundGroup? = nil
local bgmSound: Sound? = nil
local laserHumSound: Sound? = nil
local sfxCache: { [string]: Sound } = {}
local lastCollectAt: number = -math.huge
local collectPitchStep: number = 0

local function isPlayableId(soundId: any): boolean
	return type(soundId) == "string" and soundId ~= "" and soundId ~= "0"
end

local function getSfxId(name: string): string?
	local soundId: any = (audioConfig.SfxIds :: any)[name]
	if isPlayableId(soundId) then
		return soundId
	end
	return nil
end

local function getOrCreateSoundGroup(): SoundGroup
	local existing = SoundService:FindFirstChild(audioConfig.SoundGroupName)
	if existing and existing:IsA("SoundGroup") then
		soundGroup = existing
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local group: SoundGroup = Instance.new("SoundGroup")
	group.Name = audioConfig.SoundGroupName
	group.Volume = if muted then audioConfig.MutedVolume else audioConfig.DefaultVolume
	group.Parent = SoundService
	soundGroup = group
	return group
end

local function applyVolume()
	local group = getOrCreateSoundGroup()
	group.Volume = if muted then audioConfig.MutedVolume else audioConfig.DefaultVolume
end

local function resolveBgmId(): string?
	local bgmId = getSfxId("Bgm")
	if bgmId then
		return bgmId
	end
	if isPlayableId(audioConfig.MusicId) then
		return audioConfig.MusicId
	end
	return nil
end

local function ensureBgm(group: SoundGroup): Sound?
	if bgmSound and bgmSound.Parent == group then
		if not muted and not bgmSound.IsPlaying then
			bgmSound:Play()
		end
		return bgmSound
	end
	local bgmId = resolveBgmId()
	if not bgmId then
		return nil
	end
	local sound: Sound = Instance.new("Sound")
	sound.Name = "NeonHeistBgm"
	sound.SoundId = bgmId
	sound.Looped = true
	sound.Volume = audioConfig.BgmVolume
	sound.PlaybackSpeed = if surgeActive then shiftConfig.SurgeBgmPlaybackSpeed else 1
	sound.Parent = group
	bgmSound = sound
	if not muted then
		sound:Play()
	end
	return sound
end

local function ensureLaserHum(group: SoundGroup): Sound?
	if laserHumSound and laserHumSound.Parent == group then
		return laserHumSound
	end
	local humId = getSfxId("LaserHum")
	if not humId then
		return nil
	end
	local sound: Sound = Instance.new("Sound")
	sound.Name = "Sfx_LaserHum"
	sound.SoundId = humId
	sound.Looped = true
	sound.Volume = audioConfig.LaserSfxVolume
	sound.Parent = group
	laserHumSound = sound
	return sound
end

local function isLoudLaserSfx(name: string): boolean
	return name == "LaserHit" or name == "LaserHum" or name == "SurgeStart"
end

-- Public: Play a named sound effect from GameConfig.Audio.SfxIds.
function Audio:playSfx(name: string)
	if type(name) ~= "string" or name == "" then
		return
	end
	local soundId = getSfxId(name)
	if not soundId then
		return
	end
	local group = getOrCreateSoundGroup()
	local cached = sfxCache[name]
	if not cached or cached.Parent ~= group or cached.SoundId ~= soundId then
		if cached then
			cached:Destroy()
		end
		local created: Sound = Instance.new("Sound")
		created.Name = "Sfx_" .. name
		created.SoundId = soundId
		created.Looped = false
		created.Volume = if isLoudLaserSfx(name) then audioConfig.LaserSfxVolume else audioConfig.SfxVolume
		created.Parent = group
		sfxCache[name] = created
		cached = created
	end
	local sound: Sound = cached
	if muted then
		-- Group volume is muted; still avoid stacking playback.
		if sound.IsPlaying then
			sound:Stop()
		end
		return
	end
	if name == "Collect" then
		local now = os.clock()
		local window = audioConfig.CollectPitchWindowSeconds
		if now - lastCollectAt <= window then
			collectPitchStep += 1
		else
			collectPitchStep = 0
		end
		lastCollectAt = now
		local speed = 1 + collectPitchStep * audioConfig.CollectPitchStep
		if speed > audioConfig.MaxCollectPitch then
			speed = audioConfig.MaxCollectPitch
		end
		sound.PlaybackSpeed = speed
	else
		sound.PlaybackSpeed = 1
	end
	sound.TimePosition = 0
	sound:Play()
end

-- Public: Toggle Laser Surge audio (BGM PlaybackSpeed + looping Laser Hum).
function Audio:setSurgeActive(active: boolean)
	surgeActive = active == true
	local group = getOrCreateSoundGroup()
	local bgm = ensureBgm(group)
	if bgm then
		bgm.PlaybackSpeed = if surgeActive then shiftConfig.SurgeBgmPlaybackSpeed else 1
	end
	if surgeActive then
		local hum = ensureLaserHum(group)
		if hum and not muted and not hum.IsPlaying then
			hum:Play()
		end
	elseif laserHumSound and laserHumSound.IsPlaying then
		laserHumSound:Stop()
	end
end

-- Public: Toggle mute state; applies to all current/future sounds.
function Audio:setMuted(value: boolean)
	muted = value == true
	applyVolume()
	local group = getOrCreateSoundGroup()
	if muted then
		for _, sound in pairs(sfxCache) do
			if sound.IsPlaying then
				sound:Stop()
			end
		end
		if bgmSound and bgmSound.IsPlaying then
			bgmSound:Stop()
		end
		if laserHumSound and laserHumSound.IsPlaying then
			laserHumSound:Stop()
		end
	else
		local bgm = ensureBgm(group)
		if bgm and not bgm.IsPlaying then
			bgm:Play()
		end
		if surgeActive then
			local hum = ensureLaserHum(group)
			if hum and not hum.IsPlaying then
				hum:Play()
			end
		end
	end
end

-- Public: Current mute state.
function Audio:isMuted(): boolean
	return muted
end

-- Public: Ensure the SoundGroup/BGM exist and reflect current mute state.
function Audio:init()
	local group = getOrCreateSoundGroup()
	applyVolume()
	local bgm = ensureBgm(group)
	if bgm then
		bgm.PlaybackSpeed = if surgeActive then shiftConfig.SurgeBgmPlaybackSpeed else 1
	end
	if surgeActive then
		local hum = ensureLaserHum(group)
		if hum and not muted and not hum.IsPlaying then
			hum:Play()
		end
	end
end

return Audio

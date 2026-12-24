--!strict
-- Remotes.luau: idempotently creates ReplicatedStorage.NeonHeistRemotes and
-- all RemoteEvent/RemoteFunction instances declared in GameConfig.Remotes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local Remotes = {}

local initialized: boolean = false
local eventSet: { [string]: boolean } = {}
local functionSet: { [string]: boolean } = {}

local function buildNameSets()
	table.clear(eventSet)
	table.clear(functionSet)
	for _, name in GameConfig.Remotes.Events do
		eventSet[name] = true
	end
	for _, name in GameConfig.Remotes.Functions do
		functionSet[name] = true
	end
end

local function getOrCreateFolder(): Folder
	local folderName = GameConfig.Remotes.FolderName
	local existing = ReplicatedStorage:FindFirstChild(folderName)
	if existing and existing:IsA("Folder") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local folder: Folder = Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = ReplicatedStorage
	return folder
end

local function getOrCreateRemote(parent: Folder, name: string, className: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		if existing.ClassName == className then
			return existing
		end
		existing:Destroy()
	end
	local remote: Instance = Instance.new(className)
	remote.Name = name
	remote.Parent = parent
	return remote
end

-- Public: Initialize remote folder/instances (idempotent). Safe to call repeatedly.
function Remotes:init()
	if initialized then
		return
	end
	initialized = true
	buildNameSets()

	local folder = getOrCreateFolder()

	-- Prune/remove unowned or wrong-class children so duplicates never accumulate.
	for _, child in folder:GetChildren() do
		local isEvent = eventSet[child.Name]
		local isFunction = functionSet[child.Name]
		if isEvent and child:IsA("RemoteEvent") then
			-- keep
		elseif isFunction and child:IsA("RemoteFunction") then
			-- keep
		else
			child:Destroy()
		end
	end

	for _, name in GameConfig.Remotes.Events do
		getOrCreateRemote(folder, name, "RemoteEvent")
	end

	for _, name in GameConfig.Remotes.Functions do
		getOrCreateRemote(folder, name, "RemoteFunction")
	end
end

-- Public: Return the named RemoteEvent, or nil when unknown/missing.
function Remotes:getEvent(name: string): RemoteEvent?
	if not eventSet[name] then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(GameConfig.Remotes.FolderName)
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local remote = folder:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

-- Public: Return the named RemoteFunction, or nil when unknown/missing.
function Remotes:getFunction(name: string): RemoteFunction?
	if not functionSet[name] then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(GameConfig.Remotes.FolderName)
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local remote = folder:FindFirstChild(name)
	if remote and remote:IsA("RemoteFunction") then
		return remote
	end
	return nil
end

return Remotes

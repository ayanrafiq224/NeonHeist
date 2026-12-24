--!strict
-- MobileControls.client.luau: intentionally creates no custom mobile buttons.
-- Mobile players use Roblox's native touch thumbstick and jump button, and
-- core pickup is auto-collected server-side on touch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
local existing = playerGui:FindFirstChild(GameConfig.Mobile.GuiName)
if existing then
	existing:Destroy()
end

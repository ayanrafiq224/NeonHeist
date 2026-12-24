--!strict
-- ShopPanel.luau: reusable client-only monetization catalog panel built from
-- GameConfig.Monetization. Lists all configured gamepasses/products with exact
-- descriptions, disables ID-0 items with the NoIdLabel, routes product
-- purchases through the server RequestProductPurchase gate, invokes Roblox
-- purchase prompts only when allowed, and cleans up connections on destroy.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

type CatalogItemDef = {
	Id: number,
	Name: string,
	Description: string,
}

type MonetizationShape = {
	Gamepasses: {
		DoubleCash: CatalogItemDef,
		ExtraBag: CatalogItemDef,
	},
	Products: {
		ExtraTime: CatalogItemDef,
		InstantCash: CatalogItemDef,
		EpicCoreRain: CatalogItemDef,
		InstantRevive: CatalogItemDef,
		LaserShield: CatalogItemDef,
	},
	ProductKeys: {
		ExtraTime: string,
		InstantCash: string,
		EpicCoreRain: string,
		InstantRevive: string,
		LaserShield: string,
	},
	NoIdLabel: string,
	ShopTitle: string,
	BuyButtonText: string,
	OwnedText: string,
	ShopCloseText: string,
	PurchaseFailedFormat: string,
	OfferUnavailableMessage: string,
}

type HudStyleShape = {
	Summary: {
		BackgroundColor: Color3,
		StrokeColor: Color3,
		TextColor: Color3,
		TitleColor: Color3,
		CornerRadius: UDim,
		Padding: number,
		Gap: number,
		Font: Enum.Font,
		TextSize: number,
	},
}

type RemotesShape = {
	FolderName: string,
	RequestProductPurchase: string,
}

export type ShopPanelController = {
	Gui: ScreenGui,
	Panel: Frame,
	SetVisible: (self: any, visible: boolean) -> (),
	Show: (self: any) -> (),
	Hide: (self: any) -> (),
	IsOpen: (self: any) -> boolean,
	Toggle: (self: any) -> (),
	Destroy: (self: any) -> (),
}

type CatalogEntry = {
	Kind: "Gamepass" | "Product",
	Key: string,
	Def: CatalogItemDef,
}

type EntryWidgets = {
	Entry: CatalogEntry,
	Button: TextButton,
}

local monetization = GameConfig.Monetization :: MonetizationShape
local hud = GameConfig.Hud :: HudStyleShape
local remotesConfig = GameConfig.Remotes :: RemotesShape

local GUI_NAME = "ShopPanelGui"

local ShopPanel = {}
local activeController: ShopPanelController? = nil
local activeDestroyed: boolean = true

local function getPlayerGui(parentGui: PlayerGui?): PlayerGui
	if parentGui then
		return parentGui
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

function ShopPanel.new(parentGui: PlayerGui?): ShopPanelController
	if activeController and not activeDestroyed then
		activeController:Destroy()
	end

	local guiParent = getPlayerGui(parentGui)
	local existing = guiParent:FindFirstChild(GUI_NAME)
	if existing then
		existing:Destroy()
	end

	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 22
	gui.Parent = guiParent

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.85)
	panel.BackgroundColor3 = hud.Summary.BackgroundColor
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Parent = backdrop

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 380)
	sizeConstraint.MaxSize = Vector2.new(470, 600)
	sizeConstraint.Parent = panel

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = hud.Summary.CornerRadius
	panelCorner.Parent = panel

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = hud.Summary.StrokeColor
	panelStroke.Thickness = 2
	panelStroke.Transparency = 0.2
	panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	panelStroke.Parent = panel

	local padding = Instance.new("UIPadding")
	local pad = hud.Summary.Padding
	padding.PaddingTop = UDim.new(0, pad)
	padding.PaddingBottom = UDim.new(0, pad)
	padding.PaddingLeft = UDim.new(0, pad)
	padding.PaddingRight = UDim.new(0, pad)
	padding.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, 6)
	layout.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.Font = hud.Summary.Font
	title.Text = monetization.ShopTitle
	title.TextColor3 = hud.Summary.TitleColor
	title.TextSize = hud.Summary.TextSize
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.Name = "ItemList"
	list.LayoutOrder = 2
	list.Size = UDim2.new(1, 0, 1, -142)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = list

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.LayoutOrder = 3
	statusLabel.Size = UDim2.new(1, 0, 0, 22)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = hud.Summary.Font
	statusLabel.Text = ""
	statusLabel.TextColor3 = hud.Summary.TextColor
	statusLabel.TextScaled = true
	statusLabel.TextXAlignment = Enum.TextXAlignment.Center
	statusLabel.Parent = panel

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.LayoutOrder = 4
	closeButton.Size = UDim2.new(1, 0, 0, 34)
	closeButton.BackgroundColor3 = hud.Summary.BackgroundColor
	closeButton.BackgroundTransparency = 0.25
	closeButton.BorderSizePixel = 0
	closeButton.AutoButtonColor = false
	closeButton.Font = hud.Summary.Font
	closeButton.Text = monetization.ShopCloseText
	closeButton.TextColor3 = hud.Summary.TextColor
	closeButton.TextSize = hud.Summary.TextSize
	closeButton.Parent = panel

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = hud.Summary.CornerRadius
	closeCorner.Parent = closeButton

	local closeStroke = Instance.new("UIStroke")
	closeStroke.Color = hud.Summary.StrokeColor
	closeStroke.Thickness = 1
	closeStroke.Transparency = 0.45
	closeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	closeStroke.Parent = closeButton

	local catalog: { CatalogEntry } = {
		{ Kind = "Gamepass", Key = "DoubleCash", Def = monetization.Gamepasses.DoubleCash },
		{ Kind = "Gamepass", Key = "ExtraBag", Def = monetization.Gamepasses.ExtraBag },
		{ Kind = "Product", Key = monetization.ProductKeys.ExtraTime, Def = monetization.Products.ExtraTime },
		{ Kind = "Product", Key = monetization.ProductKeys.InstantCash, Def = monetization.Products.InstantCash },
		{ Kind = "Product", Key = monetization.ProductKeys.EpicCoreRain, Def = monetization.Products.EpicCoreRain },
		{ Kind = "Product", Key = monetization.ProductKeys.InstantRevive, Def = monetization.Products.InstantRevive },
		{ Kind = "Product", Key = monetization.ProductKeys.LaserShield, Def = monetization.Products.LaserShield },
	}

	local widgets: { EntryWidgets } = {}
	local rowHeight = 82

	for index, entry in catalog do
		local def = entry.Def
		local configured = type(def.Id) == "number" and def.Id ~= 0

		local row = Instance.new("Frame")
		row.Name = "Item" .. tostring(index)
		row.LayoutOrder = index
		row.Size = UDim2.new(1, 0, 0, rowHeight)
		row.BackgroundColor3 = hud.Summary.BackgroundColor
		row.BackgroundTransparency = 0.35
		row.BorderSizePixel = 0
		row.Parent = list

		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowStroke = Instance.new("UIStroke")
		rowStroke.Color = hud.Summary.StrokeColor
		rowStroke.Thickness = 1
		rowStroke.Transparency = if configured then 0.45 else 0.75
		rowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rowStroke.Parent = row

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "Name"
		nameLabel.BackgroundTransparency = 1
		nameLabel.Position = UDim2.new(0, 10, 0, 6)
		nameLabel.Size = UDim2.new(1, -120, 0, 22)
		nameLabel.Font = hud.Summary.Font
		nameLabel.Text = def.Name
		nameLabel.TextColor3 = if configured then hud.Summary.TextColor else hud.Summary.TextColor:Lerp(
			hud.Summary.BackgroundColor,
			0.5
		)
		nameLabel.TextSize = hud.Summary.TextSize - 4
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.Parent = row

		local descLabel = Instance.new("TextLabel")
		descLabel.Name = "Description"
		descLabel.BackgroundTransparency = 1
		descLabel.Position = UDim2.new(0, 10, 0, 28)
		descLabel.Size = UDim2.new(1, -120, 0, 48)
		descLabel.Font = hud.Summary.Font
		descLabel.Text = def.Description
		descLabel.TextColor3 = hud.Summary.TextColor
		descLabel.TextSize = math.max(11, hud.Summary.TextSize - 8)
		descLabel.TextWrapped = true
		descLabel.TextXAlignment = Enum.TextXAlignment.Left
		descLabel.TextYAlignment = Enum.TextYAlignment.Top
		descLabel.Parent = row

		local buyButton = Instance.new("TextButton")
		buyButton.Name = "BuyButton"
		buyButton.AnchorPoint = Vector2.new(1, 0.5)
		buyButton.Position = UDim2.new(1, -10, 0.5, 0)
		buyButton.Size = UDim2.new(0, 96, 0, 38)
		buyButton.BackgroundColor3 = hud.Summary.StrokeColor
		buyButton.BackgroundTransparency = if configured then 0.2 else 0.65
		buyButton.BorderSizePixel = 0
		buyButton.AutoButtonColor = false
		buyButton.Active = configured
		buyButton.Font = hud.Summary.Font
		buyButton.Text = if configured then monetization.BuyButtonText else monetization.NoIdLabel
		buyButton.TextColor3 = if configured then hud.Summary.TextColor else hud.Summary.TitleColor
		buyButton.TextSize = math.max(11, hud.Summary.TextSize - 6)
		buyButton.TextScaled = true
		buyButton.Parent = row

		local buyCorner = Instance.new("UICorner")
		buyCorner.CornerRadius = UDim.new(0, 10)
		buyCorner.Parent = buyButton

		table.insert(widgets, { Entry = entry, Button = buyButton })
	end

	local destroyed = false
	local purchaseRemote: RemoteFunction? = nil
	local connectedFolder: Folder? = nil
	local connections: { RBXScriptConnection } = {}
	local controllerRef: ShopPanelController? = nil

	local function setStatus(text: string)
		if not destroyed then
			statusLabel.Text = text
		end
	end

	local function setVisible(visible: boolean)
		if destroyed then
			return
		end
		gui.Enabled = visible
	end

	local function getRemoteFolder(): Folder?
		local folder = ReplicatedStorage:FindFirstChild(remotesConfig.FolderName)
		if folder and folder:IsA("Folder") then
			return folder
		end
		return nil
	end

	local function refreshRemoteRefs()
		if destroyed then
			return
		end
		local folder = getRemoteFolder()
		if not folder then
			return
		end
		if folder ~= connectedFolder then
			connectedFolder = folder
			table.insert(
				connections,
				folder.ChildAdded:Connect(function(_child: Instance)
					refreshRemoteRefs()
				end)
			)
		end
		if not purchaseRemote then
			local child = folder:FindFirstChild(remotesConfig.RequestProductPurchase)
			if child and child:IsA("RemoteFunction") then
				purchaseRemote = child
			end
		end
	end

	local function requestProduct(entry: CatalogEntry, def: CatalogItemDef)
		if destroyed then
			return
		end
		if not purchaseRemote then
			refreshRemoteRefs()
		end
		local remote = purchaseRemote
		if not remote then
			setStatus(string.format(monetization.PurchaseFailedFormat, def.Name))
			return
		end
		task.spawn(function()
			local ok, result = pcall(function()
				return remote:InvokeServer(entry.Key)
			end)
			if destroyed then
				return
			end
			if not ok then
				setStatus(string.format(monetization.PurchaseFailedFormat, def.Name))
				return
			end
			if type(result) ~= "table" or result.allowed ~= true then
				local message = monetization.OfferUnavailableMessage
				if type(result) == "table" and type(result.message) == "string" and result.message ~= "" then
					message = result.message
				end
				setStatus(message)
				return
			end
			local productId = result.productId
			if type(productId) ~= "number" or productId == 0 then
				setStatus(string.format(monetization.PurchaseFailedFormat, def.Name))
				return
			end
			setStatus("")
			local promptOk, promptErr = pcall(function()
				MarketplaceService:PromptProductPurchase(player, productId)
			end)
			if not promptOk then
				warn(`[ShopPanel] PromptProductPurchase failed: {tostring(promptErr)}`)
				setStatus(string.format(monetization.PurchaseFailedFormat, def.Name))
			end
		end)
	end

	local function promptGamepass(entry: CatalogEntry, def: CatalogItemDef)
		if destroyed or def.Id == 0 then
			return
		end
		setStatus("")
		task.spawn(function()
			local ok, err = pcall(function()
				MarketplaceService:PromptGamePassPurchase(player, def.Id)
			end)
			if not ok then
				warn(`[ShopPanel] PromptGamePassPurchase failed: {tostring(err)}`)
				setStatus(string.format(monetization.PurchaseFailedFormat, def.Name))
			end
			local _ = entry
		end)
	end

	local function destroy()
		if destroyed then
			return
		end
		destroyed = true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		purchaseRemote = nil
		connectedFolder = nil
		if gui.Parent then
			gui:Destroy()
		end
		if controllerRef and activeController == controllerRef then
			activeDestroyed = true
		end
	end

	local controller: ShopPanelController = {
		Gui = gui,
		Panel = panel,
		SetVisible = function(_self: any, visible: boolean)
			setVisible(visible)
		end,
		Show = function(_self: any)
			setVisible(true)
		end,
		Hide = function(_self: any)
			setVisible(false)
		end,
		IsOpen = function(_self: any): boolean
			return (not destroyed) and gui.Enabled
		end,
		Toggle = function(_self: any)
			setVisible(not gui.Enabled)
		end,
		Destroy = function(_self: any)
			destroy()
		end,
	}
	controllerRef = controller
	activeController = controller
	activeDestroyed = false

	table.insert(
		connections,
		closeButton.Activated:Connect(function()
			setVisible(false)
		end)
	)

	for _, widget in widgets do
		local entry = widget.Entry
		local def = entry.Def
		local configured = type(def.Id) == "number" and def.Id ~= 0
		table.insert(
			connections,
			widget.Button.Activated:Connect(function()
				if destroyed then
					return
				end
				if not configured or type(def.Id) ~= "number" or def.Id == 0 then
					setStatus(monetization.NoIdLabel)
					return
				end
				if entry.Kind == "Gamepass" then
					promptGamepass(entry, def)
				else
					requestProduct(entry, def)
				end
			end)
		)
	end

	-- Reflect purchased gamepass state for this session.
	table.insert(
		connections,
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(
			_purchaser: Player,
			gamePassId: number,
			wasPurchased: boolean
		)
			if destroyed or not wasPurchased then
				return
			end
			for _, widget in widgets do
				local entry = widget.Entry
				if entry.Kind == "Gamepass" and entry.Def.Id == gamePassId and gamePassId ~= 0 then
					widget.Button.Text = monetization.OwnedText
					widget.Button.Active = false
					widget.Button.BackgroundTransparency = 0.6
					break
				end
			end
		end)
	)

	table.insert(
		connections,
		ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
			if child.Name == remotesConfig.FolderName then
				refreshRemoteRefs()
			end
		end)
	)

	refreshRemoteRefs()
	return controller
end

function ShopPanel.getOrCreate(parentGui: PlayerGui?): ShopPanelController
	if activeController and not activeDestroyed then
		return activeController
	end
	return ShopPanel.new(parentGui)
end

return ShopPanel

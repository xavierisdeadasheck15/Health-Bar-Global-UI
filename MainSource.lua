--[[
================================================================================
	HEALTH DETECTOR  --  Main Source  (client-side overlay)
================================================================================

	DESCRIPTION
	-----------
	An overhead health overlay for Roblox. It draws a small billboard bar above
	the head of a target and shows two things at a glance:

		* the current health NUMBER      (e.g.  87)
		* the health PERCENTAGE          (e.g.  72%)

	...shown together as "87 | 72%", with a coloured bar that fills / drains as
	the health changes:

		green  = above 50%        yellow = above 25%        red = 25% or below

	It also reacts to changes live:
		+25       -> floating green popup whenever health INCREASES
		MAX +100  -> floating blue popup when MaxHealth is raised
		MaxHealth 100 -> 200 while health stays 100 reads "100 | 50%" instantly

	--------------------------------------------------------------------------------
	TWO MODES  --  PICK ONE FROM THE MENU THAT APPEARS ON YOUR SCREEN
	--------------------------------------------------------------------------------
		1) PLAYER HEALTH   -- a bar above every player's head (including yours)
		2) RIG / NPC       -- a bar above every NPC / rig that has a Humanoid

	--------------------------------------------------------------------------------
	IMPORTANT  --  PLEASE READ
	--------------------------------------------------------------------------------
	This script is a VISUAL MEASUREMENT TOOL ONLY.

	It is NOT a hack, NOT a cheat, and NOT an exploit.

		* It does not modify the game, the server, or any other player.
		* It does not grant any advantage. It only READS health values that the
		  client is already allowed to see and draws them on your screen.
		* It never writes to DataStores, never fires RemoteEvents, and never
		  sends data anywhere.
		* Everything it creates lives only on YOUR machine, so no other player
		  can see the bars.
		* It can be removed instantly: pick the active mode again to turn it
		  off, which destroys every bar it made.

	Its purpose is to MEASURE and DISPLAY player health or rig health by NUMBER
	and PERCENTAGE. It is not intended to gain an unfair advantage, bypass game
	rules, or be used for any cheating / exploiting purpose.

	--------------------------------------------------------------------------------
	HOW TO RUN
	--------------------------------------------------------------------------------
	Option A -- Script executor: run Loadstring.lua, which downloads this file.
	Option B -- Roblox Studio:   paste this into the command bar, or place it as
	                             a LocalScript in StarterPlayer > StarterPlayerScripts.

	PRESS RIGHT CTRL while the game is running to hide / show the menu.

	--------------------------------------------------------------------------------
	NOTES
	--------------------------------------------------------------------------------
	* Player characters and rigs look identical to the engine (Model + Humanoid),
	  so Rig mode explicitly skips player characters to avoid doubled bars.
	* Rig mode scans Workspace descendants, so NPCs nested in folders are found,
	  and newly spawned NPCs are picked up automatically.
	* A rig with no Head is skipped after RIG_WAIT_TIME instead of hanging.
	* Player bars are rebuilt automatically after a respawn.
	* This file is self-contained on purpose, so running it needs only ONE
	  download. The Separate/ folder holds the same two modes as standalone
	  scripts if you prefer to run them individually.
================================================================================
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LOCAL_PLAYER = Players.LocalPlayer

--==================== HEALTH BAR CONFIGURATION ====================--
local CONFIG = {
	MAX_DISTANCE = 160,          -- studs: how far away the UI is still visible
	HEIGHT_OFFSET = 1.6,         -- studs above the head to float the UI
	BAR_SIZE = Vector2.new(150, 14), -- size of the health bar (pixels)
	PADDING = 3,                 -- outer frame padding around the bar (pixels)

	-- Colors by health percentage
	COLOR_HIGH = Color3.fromRGB(60, 200, 75),   -- > 50%
	COLOR_MED  = Color3.fromRGB(235, 190, 50),  -- > 25%
	COLOR_LOW  = Color3.fromRGB(220, 60, 60),   -- <= 25%

	-- Change feedback (heal / MaxHealth override)
	HEAL_FLASH_COLOR = Color3.fromRGB(120, 255, 140), -- green flash on health increase
	MAX_FLASH_COLOR  = Color3.fromRGB(120, 190, 255), -- blue flash when MaxHealth rises
	HEAL_TWEEN_TIME = 0.35,      -- seconds: smooth fill animation
	HEAL_FLASH_TIME = 0.5,       -- seconds: how long the flash / popup lasts

	-- A rig may legitimately have no Head, so only wait this long for one.
	RIG_WAIT_TIME = 10,          -- seconds
}

local FRAME_COLOR = Color3.fromRGB(25, 25, 30)
local BACK_COLOR  = Color3.fromRGB(55, 55, 62) -- empty portion of the bar

--==================== MENU THEME ====================--
local THEME = {
	PANEL         = Color3.fromRGB(22, 22, 27),
	BUTTON        = Color3.fromRGB(40, 40, 48),
	BUTTON_HOVER  = Color3.fromRGB(53, 53, 63),
	BUTTON_ACTIVE = Color3.fromRGB(45, 150, 80),
	TEXT          = Color3.fromRGB(236, 236, 242),
	TEXT_DIM      = Color3.fromRGB(150, 150, 162),
	ACCENT        = Color3.fromRGB(80, 170, 255),
	NOTE_BG       = Color3.fromRGB(34, 31, 22),
	NOTE_TEXT     = Color3.fromRGB(232, 200, 120),
}

--==================== HEALTH BAR HELPERS ====================--
-- Pick a bar color based on the percentage remaining.
local function getHealthColor(percent)
	if percent > 50 then
		return CONFIG.COLOR_HIGH
	elseif percent > 25 then
		return CONFIG.COLOR_MED
	else
		return CONFIG.COLOR_LOW
	end
end

-- Build the BillboardGui hierarchy once.
-- Returns the BillboardGui plus the pieces we need to update every refresh.
local function buildBillboard()
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthDetectorBar"
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	billboard.MaxDistance = CONFIG.MAX_DISTANCE
	billboard.Size = UDim2.fromOffset(
		CONFIG.BAR_SIZE.X + CONFIG.PADDING * 2,
		CONFIG.BAR_SIZE.Y + CONFIG.PADDING * 2
	)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, CONFIG.HEIGHT_OFFSET, 0)

	-- Rounded frame that holds the bar
	local frame = Instance.new("Frame")
	frame.Name = "BarFrame"
	frame.BackgroundColor3 = FRAME_COLOR
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = billboard
	local frameCorner = Instance.new("UICorner")
	frameCorner.CornerRadius = UDim.new(0, 4)
	frameCorner.Parent = frame

	-- Empty / background part of the bar
	local back = Instance.new("Frame")
	back.Name = "BarBack"
	back.BackgroundColor3 = BACK_COLOR
	back.BorderSizePixel = 0
	back.Position = UDim2.fromOffset(CONFIG.PADDING, CONFIG.PADDING)
	back.Size = UDim2.fromOffset(CONFIG.BAR_SIZE.X, CONFIG.BAR_SIZE.Y)
	back.Parent = frame
	local backCorner = Instance.new("UICorner")
	backCorner.CornerRadius = UDim.new(0, 3)
	backCorner.Parent = back

	-- Filled part of the bar (width is driven by the health percentage)
	local fill = Instance.new("Frame")
	fill.Name = "BarFill"
	fill.BackgroundColor3 = CONFIG.COLOR_HIGH
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 3)
	fillCorner.Parent = fill

	-- Text layer: e.g. "100 | 100%", centred on top of the bar
	local label = Instance.new("TextLabel")
	label.Name = "BarText"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.5
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = "100 | 100%"
	label.Parent = back

	-- Floating "+N" / "MAX +N" popup shown above the bar when health increases.
	local deltaLabel = Instance.new("TextLabel")
	deltaLabel.Name = "DeltaPopup"
	deltaLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	deltaLabel.BackgroundTransparency = 1
	deltaLabel.Position = UDim2.new(0.5, 0, 0, 0) -- starts at the top edge of the bar
	deltaLabel.Size = UDim2.fromOffset(80, 20)
	deltaLabel.Font = Enum.Font.GothamBold
	deltaLabel.TextSize = 14
	deltaLabel.TextColor3 = CONFIG.HEAL_FLASH_COLOR
	deltaLabel.TextStrokeTransparency = 0.3
	deltaLabel.TextTransparency = 1 -- hidden until a change happens
	deltaLabel.Text = ""
	deltaLabel.Parent = frame

	return billboard, fill, label, deltaLabel
end

-- Create a live health bar for one Humanoid, adorned to `adornee` (the Head).
-- Returns a controller with a :destroy() method that removes the bar and all of
-- its connections, so nothing is left behind when a mode is switched off.
local function createBar(adornee, humanoid)
	local billboard, fill, label, deltaLabel = buildBillboard()
	billboard.Adornee = adornee
	billboard.Parent = adornee

	-- We track BOTH health and max health so we can tell apart: healing
	-- (health up), damage (health down) and MaxHealth changes -- e.g.
	-- MaxHealth 100 -> 200 drops the percentage from 100% to 50% even when the
	-- raw health number itself did not change.
	local lastHealth = nil
	local lastMaxHealth = nil
	local fillTween = nil   -- active tween, so we can cancel / restart it
	local flashToken = 0    -- invalidates stale delayed callbacks from older flashes
	local connections = {}

	-- Shows a floating popup and flashes the fill, then settles onto the
	-- normal color for `percent` (the NEW percentage).
	local function playFeedback(text, flashColor, percent)
		deltaLabel.Text = text
		deltaLabel.TextColor3 = flashColor
		deltaLabel.Position = UDim2.new(0.5, 0, 0, 0)
		deltaLabel.TextTransparency = 0

		-- Popup floats upward while fading out.
		TweenService:Create(deltaLabel, TweenInfo.new(CONFIG.HEAL_FLASH_TIME), {
			Position = UDim2.new(0.5, 0, 0, -22),
			TextTransparency = 1,
		}):Play()

		-- Briefly flash the bar, then settle back to its normal color.
		fill.BackgroundColor3 = flashColor
		flashToken = flashToken + 1
		local token = flashToken
		task.delay(CONFIG.HEAL_FLASH_TIME, function()
			-- Only restore if no newer update has happened since, and the bar
			-- still exists (it is gone if the mode was switched off).
			if token == flashToken and fill.Parent then
				fill.BackgroundColor3 = getHealthColor(percent)
			end
		end)
	end

	-- Recalculates the number, the percentage and the bar from live values.
	local function refresh()
		local maxHealth = math.max(humanoid.MaxHealth, 1)
		local health = math.clamp(humanoid.Health, 0, maxHealth)
		local percent = (health / maxHealth) * 100

		-- Detect changes in BOTH values.
		local deltaHealth = lastHealth and (health - lastHealth) or 0
		local deltaMax = lastMaxHealth and (maxHealth - lastMaxHealth) or 0

		-- Animate the fill toward the new ratio. When MaxHealth rises the ratio
		-- shrinks, so the bar visibly moves even if the raw number is unchanged.
		if fillTween then
			fillTween:Cancel()
		end
		fillTween = TweenService:Create(
			fill,
			TweenInfo.new(CONFIG.HEAL_TWEEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(health / maxHealth, 1) }
		)
		fillTween:Play()

		-- Number + percentage update immediately, always against the CURRENT
		-- MaxHealth, so a MaxHealth override re-scales the percentage at once.
		label.Text = string.format("%d | %d%%", math.floor(health + 0.5), math.floor(percent + 0.5))

		if deltaMax > 0 then
			-- MaxHealth increased -> blue popup (priority over a heal).
			playFeedback("MAX +" .. math.floor(deltaMax + 0.5), CONFIG.MAX_FLASH_COLOR, percent)
		elseif deltaHealth > 0 then
			-- Health increased -> green heal popup.
			playFeedback("+" .. math.floor(deltaHealth + 0.5), CONFIG.HEAL_FLASH_COLOR, percent)
		else
			-- Damage (or no change): apply the normal color straight away.
			flashToken = flashToken + 1
			fill.BackgroundColor3 = getHealthColor(percent)
		end

		lastHealth = health
		lastMaxHealth = maxHealth
	end

	refresh()

	connections[#connections + 1] = humanoid.HealthChanged:Connect(refresh)
	connections[#connections + 1] = humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh)

	return {
		destroy = function()
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			connections = {}
			if fillTween then
				fillTween:Cancel()
			end
			billboard:Destroy()
		end,
	}
end

--==================== MODE 1: PLAYERS ====================--
local PlayerMode = {}

-- Returns a handle with :stop() which removes every player bar it created.
function PlayerMode.start()
	local bars = {}         -- [character model] = bar controller
	local pending = {}      -- [character model] = true while the bar is building
	local connections = {}

	local function detach(character)
		local bar = bars[character]
		if bar then
			bar.destroy()
			bars[character] = nil
		end
	end

	local function attach(character)
		-- Never build the same bar twice (a respawn can race the first build).
		if bars[character] or pending[character] then
			return
		end
		pending[character] = true

		-- No timeout: a player character always gets a Humanoid + Head, so wait
		-- as long as needed. This is what makes the bar return after respawns.
		local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid")
		local head = character:WaitForChild("Head")

		pending[character] = nil

		-- `character.Parent` guards against it being removed while waiting.
		if not head or not character.Parent then
			return
		end

		bars[character] = createBar(head, humanoid)

		connections[#connections + 1] = character.Destroying:Connect(function()
			detach(character)
		end)
	end

	local function setupPlayer(player)
		-- Fall back to waiting so the bar ALWAYS comes back after a respawn.
		local character = player.Character or player.CharacterAdded:Wait()
		attach(character)
	end

	local function trackPlayer(player)
		-- IMPORTANT: CharacterAdded passes the CHARACTER MODEL as its first
		-- argument. Connecting `setupPlayer` directly would make its `player`
		-- parameter a Model, so `player.Character` would be nil and error.
		connections[#connections + 1] = player.CharacterAdded:Connect(function()
			setupPlayer(player)
		end)

		if player.Character then
			task.spawn(setupPlayer, player)
		end
	end

	-- Existing players (everyone in the server, including the local player)
	for _, player in ipairs(Players:GetPlayers()) do
		trackPlayer(player)
	end

	-- Players who join later
	connections[#connections + 1] = Players.PlayerAdded:Connect(trackPlayer)

	-- Clean up when someone leaves
	connections[#connections + 1] = Players.PlayerRemoving:Connect(function(player)
		if player.Character then
			detach(player.Character)
		end
	end)

	return {
		stop = function()
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			connections = {}

			for _, bar in pairs(bars) do
				bar.destroy()
			end
			bars = {}
		end,
	}
end

--==================== MODE 2: RIGS / NPCs ====================--
local RigMode = {}

-- Returns a handle with :stop() which removes every rig bar it created.
function RigMode.start()
	local bars = {}         -- [rig model] = bar controller
	local pending = {}      -- [rig model] = true while the bar is building
	local connections = {}

	-- True if this model is some player's current character. Player characters
	-- look exactly like rigs (Model + Humanoid), so they must be skipped here --
	-- Player mode owns those.
	local function isPlayerCharacter(model)
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character == model then
				return true
			end
		end
		return false
	end

	-- Finds a child, waiting up to `timeout` seconds for it to appear.
	local function findWithTimeout(container, name, timeout)
		local child = container:FindFirstChild(name)
		if child then
			return child
		end
		return container:WaitForChild(name, timeout)
	end

	local function detach(model)
		local bar = bars[model]
		if bar then
			bar.destroy()
			bars[model] = nil
		end
	end

	local function attach(model)
		-- Never build the same bar twice (a later scan can see it again).
		if bars[model] or pending[model] then
			return
		end
		pending[model] = true

		-- Rigs may have no Head, so use a timeout rather than waiting forever.
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local head = findWithTimeout(model, "Head", CONFIG.RIG_WAIT_TIME)

		pending[model] = nil

		-- `model.Parent` guards against the rig being removed while waiting.
		if not humanoid or not head or not model.Parent then
			return
		end

		bars[model] = createBar(head, humanoid)

		connections[#connections + 1] = model.Destroying:Connect(function()
			detach(model)
		end)
	end

	local function trackRig(model)
		if not model or not model:IsA("Model") then
			return
		end
		if isPlayerCharacter(model) then
			return
		end
		if not model:FindFirstChildOfClass("Humanoid") then
			return
		end
		if not model:IsDescendantOf(workspace) then
			return
		end

		-- Spawn (not call) so waiting for a Head never blocks the scan.
		task.spawn(attach, model)
	end

	-- Rigs already placed in the world (NPCs can be nested inside folders)
	for _, descendant in ipairs(workspace:GetDescendants()) do
		if descendant:IsA("Humanoid") then
			trackRig(descendant.Parent)
		end
	end

	-- Rigs added later (spawned, cloned or streamed in)
	connections[#connections + 1] = workspace.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("Humanoid") then
			trackRig(descendant.Parent)
		end
	end)

	return {
		stop = function()
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			connections = {}

			for _, bar in pairs(bars) do
				bar.destroy()
			end
			bars = {}
		end,
	}
end

--==================== MODE MANAGER ====================--
local KIND_LABELS = {
	player = "Player Health",
	rig = "Rig / NPC Health",
}

local activeKind = nil     -- nil | "player" | "rig"
local activeHandle = nil   -- handle returned by the active mode's start()
local menu = nil           -- forward declaration, created by createMenu()

-- Turns a mode on, switches between modes, or turns the current one off when
-- the same mode is chosen again.
local function setMode(kind)
	-- Clicking the active mode again = turn everything off.
	if activeKind == kind then
		kind = nil
	end

	-- Always tear the previous mode down first so no bar is ever left behind.
	if activeHandle then
		activeHandle.stop()
		activeHandle = nil
	end
	activeKind = nil

	if kind == "player" then
		activeHandle = PlayerMode.start()
		activeKind = "player"
	elseif kind == "rig" then
		activeHandle = RigMode.start()
		activeKind = "rig"
	end

	if menu then
		menu.refresh()
	end
end

--==================== CHOOSER MENU ====================--
-- Small helper so every piece of text shares the same default styling.
local function newText(props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Gotham
	label.TextSize = 12
	label.TextColor3 = THEME.TEXT
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Text = ""

	for key, value in pairs(props) do
		label[key] = value
	end

	return label
end

-- Builds the on-screen menu and returns a small controller for it.
local function createMenu()
	local gui = Instance.new("ScreenGui")
	gui.Name = "HealthDetectorMenu"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = LOCAL_PLAYER:WaitForChild("PlayerGui")

	-- Panel: centred, grows downwards to fit its contents
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(360, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = THEME.PANEL
	panel.BorderSizePixel = 0
	panel.Parent = gui

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 10)
	panelCorner.Parent = panel

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = THEME.ACCENT
	panelStroke.Transparency = 0.75
	panelStroke.Thickness = 1
	panelStroke.Parent = panel

	local panelPadding = Instance.new("UIPadding")
	panelPadding.PaddingTop = UDim.new(0, 14)
	panelPadding.PaddingBottom = UDim.new(0, 14)
	panelPadding.PaddingLeft = UDim.new(0, 14)
	panelPadding.PaddingRight = UDim.new(0, 14)
	panelPadding.Parent = panel

	local panelLayout = Instance.new("UIListLayout")
	panelLayout.FillDirection = Enum.FillDirection.Vertical
	panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
	panelLayout.Padding = UDim.new(0, 8)
	panelLayout.Parent = panel

	-- Title
	local title = newText({
		Name = "Title",
		LayoutOrder = 1,
		Text = "HEALTH DETECTOR",
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = THEME.TEXT,
	})
	title.Parent = panel

	-- Subtitle
	local subtitle = newText({
		Name = "Subtitle",
		LayoutOrder = 2,
		Text = "Overhead health bars  --  number and percentage",
		TextSize = 12,
		TextColor3 = THEME.ACCENT,
	})
	subtitle.Parent = panel

	-- Description
	local description = newText({
		Name = "Description",
		LayoutOrder = 3,
		Text = "Pick what to measure. A bar appears above each target's head showing "
			.. "the health NUMBER and the health PERCENTAGE, for example \"87 | 72%\". "
			.. "Bars update live: the fill animates on every change, a green popup "
			.. "appears when health increases, and a blue popup appears when MaxHealth "
			.. "is raised (MaxHealth 100 -> 200 with health still 100 reads \"100 | 50%\").",
		TextSize = 12,
		TextColor3 = THEME.TEXT_DIM,
	})
	description.Parent = panel

	-- Mode buttons (side by side, so they need their own container frame)
	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.LayoutOrder = 4
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 34)
	row.Parent = panel

	local buttons = {}

	local function makeButton(kind, xScale, xOffset)
		local button = Instance.new("TextButton")
		button.Name = kind .. "Button"
		button.Position = UDim2.new(xScale, xOffset, 0, 0)
		button.Size = UDim2.new(0.5, -3, 1, 0)
		button.BackgroundColor3 = THEME.BUTTON
		button.BorderSizePixel = 0
		button.AutoButtonColor = false
		button.Font = Enum.Font.GothamBold
		button.TextSize = 13
		button.TextColor3 = THEME.TEXT
		button.Text = KIND_LABELS[kind]
		button.Parent = row

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = button

		-- Hover feedback only while the mode is not the active one.
		button.MouseEnter:Connect(function()
			if activeKind ~= kind then
				button.BackgroundColor3 = THEME.BUTTON_HOVER
			end
		end)
		button.MouseLeave:Connect(function()
			if activeKind ~= kind then
				button.BackgroundColor3 = THEME.BUTTON
			end
		end)
		button.MouseButton1Click:Connect(function()
			setMode(kind)
		end)

		buttons[kind] = button
	end

	makeButton("player", 0, 0)
	makeButton("rig", 0.5, 3)

	-- Status line
	local status = newText({
		Name = "Status",
		LayoutOrder = 5,
		Text = "Status: off",
		TextSize = 12,
		TextColor3 = THEME.TEXT_DIM,
	})
	status.Parent = panel

	-- Disclaimer block
	local note = Instance.new("Frame")
	note.Name = "Disclaimer"
	note.LayoutOrder = 6
	note.BackgroundColor3 = THEME.NOTE_BG
	note.BorderSizePixel = 0
	note.Size = UDim2.new(1, 0, 0, 0)
	note.AutomaticSize = Enum.AutomaticSize.Y
	note.Parent = panel

	local noteCorner = Instance.new("UICorner")
	noteCorner.CornerRadius = UDim.new(0, 6)
	noteCorner.Parent = note

	local notePadding = Instance.new("UIPadding")
	notePadding.PaddingTop = UDim.new(0, 8)
	notePadding.PaddingBottom = UDim.new(0, 8)
	notePadding.PaddingLeft = UDim.new(0, 8)
	notePadding.PaddingRight = UDim.new(0, 8)
	notePadding.Parent = note

	local noteLayout = Instance.new("UIListLayout")
	noteLayout.SortOrder = Enum.SortOrder.LayoutOrder
	noteLayout.Padding = UDim.new(0, 4)
	noteLayout.Parent = note

	local noteTitle = newText({
		Name = "NoteTitle",
		LayoutOrder = 1,
		Text = "NOT FOR HACKING, CHEATING OR EXPLOITING",
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = THEME.NOTE_TEXT,
	})
	noteTitle.Parent = note

	local noteBody = newText({
		Name = "NoteBody",
		LayoutOrder = 2,
		Text = "This is a visual measurement tool only. It does not hack, cheat or "
			.. "exploit: it never modifies the game or another player, grants no "
			.. "advantage, sends no data anywhere, and only draws health values your "
			.. "client is already allowed to see. It is meant to measure and display "
			.. "player or rig health by number and percentage. Only you can see these bars.",
		TextSize = 11,
		TextColor3 = THEME.NOTE_TEXT,
	})
	noteBody.Parent = note

	-- Footer hint
	local hint = newText({
		Name = "Hint",
		LayoutOrder = 7,
		Text = "Right Ctrl  --  hide / show this menu.   Click an active mode again to turn it off.",
		TextSize = 11,
		TextColor3 = THEME.TEXT_DIM,
	})
	hint.Parent = panel

	-- Reflects the current mode in the buttons and the status line.
	local function refresh()
		for kind, button in pairs(buttons) do
			local isActive = (activeKind == kind)
			button.BackgroundColor3 = isActive and THEME.BUTTON_ACTIVE or THEME.BUTTON
			button.Text = KIND_LABELS[kind] .. (isActive and "   [ON]" or "")
		end

		if activeKind then
			status.Text = "Status: " .. KIND_LABELS[activeKind] .. " is ON"
			status.TextColor3 = THEME.ACCENT
		else
			status.Text = "Status: off"
			status.TextColor3 = THEME.TEXT_DIM
		end
	end

	-- Right Ctrl toggles the whole menu.
	local keyConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.RightControl then
			gui.Enabled = not gui.Enabled
		end
	end)

	return {
		refresh = refresh,
		destroy = function()
			keyConnection:Disconnect()
			gui:Destroy()
		end,
	}
end

--==================== BOOTSTRAP ====================--
menu = createMenu()
menu.refresh()

print("[Health Detector] Menu loaded. Choose Player Health or Rig / NPC Health. "
	.. "Press Right Ctrl to hide or show the menu.")

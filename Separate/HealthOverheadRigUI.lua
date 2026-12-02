--[[
	HealthOverheadRigUI (LocalScript or Script)

	RIG / NPC-ONLY health detector.

	Shows an overhead BillboardGui above every NPC / rig in the world that has a
	Humanoid, displaying the current health number AND the health percentage,
	plus heal / MaxHealth change feedback.

	It reacts to BOTH Health and MaxHealth changes, so if MaxHealth is overridden
	(e.g. 100 -> 200) the percentage re-scales immediately (100% -> 50% when the
	raw health number stays the same).

	--------------------------------------------------------------------------
	WHERE TO PUT THIS SCRIPT (important for Roblox):
	--------------------------------------------------------------------------
	Place it in:  StarterPlayer > StarterPlayerScripts   (as a LocalScript)

	Running it as a LocalScript means the UI only EXISTS on the local player's
	machine -> only that player sees the rig bars, exactly like the player UI.

	(If you would rather have EVERYONE see the rig bars, run this in
	ServerScriptService as a normal Script instead. Everything below works the
	same there -- player characters are still correctly excluded.)

	NOTE: This is purely a VISUAL overlay. It does not (and should not) be
	trusted for gameplay logic such as NPC damage or AI decisions.

	--------------------------------------------------------------------------
	RELATED SCRIPTS:
	--------------------------------------------------------------------------
	This file handles NPCs / rigs ONLY. Players are handled by
	HealthOverheadPlayerUI.lua.

	Do NOT also run the old combined HealthOverheadUI.lua -- you would end up
	with two bars stacked on every rig.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

--==================== CONFIGURATION ====================--
local CONFIG = {
	MAX_DISTANCE = 160,          -- studs: how far away the UI is still visible
	HEIGHT_OFFSET = 1.6,         -- studs above the head to float the UI
	BAR_SIZE = Vector2.new(150, 14), -- size of the health bar (pixels)
	PADDING = 3,                 -- outer frame padding around the bar (pixels)

	-- Colors by health percentage
	COLOR_HIGH = Color3.fromRGB(60, 200, 75),   -- > 50%
	COLOR_MED  = Color3.fromRGB(235, 190, 50),  -- > 25%
	COLOR_LOW  = Color3.fromRGB(220, 60, 60),   -- <= 25%

	-- Health-change feedback (heal / max-health override)
	HEAL_FLASH_COLOR = Color3.fromRGB(120, 255, 140), -- bright green flash on health increase
	MAX_FLASH_COLOR  = Color3.fromRGB(120, 190, 255), -- blue flash when MaxHealth increases
	HEAL_TWEEN_TIME = 0.35,      -- seconds: smooth fill animation
	HEAL_FLASH_TIME = 0.5,       -- seconds: how long the flash / popup lasts

	-- A rig may legitimately lack a Head (custom model), so we only wait this
	-- long before giving up on it instead of hanging forever.
	RIG_WAIT_TIME = 10,          -- seconds
}

local FRAME_COLOR = Color3.fromRGB(25, 25, 30)
local BACK_COLOR   = Color3.fromRGB(55, 55, 62) -- empty portion of the bar

--==================== HELPERS ====================--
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

-- Finds a child, waiting up to `timeout` seconds for it to appear.
local function findWithTimeout(container, name, timeout)
	local child = container:FindFirstChild(name)
	if child then
		return child
	end
	return container:WaitForChild(name, timeout)
end

-- Build the BillboardGui hierarchy for a single rig.
-- Returns the BillboardGui plus references to the pieces we need to update.
local function createOverheadUI()
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthOverheadRigUI"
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

	-- Empty/background part of the bar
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

	-- Filled part of the bar (width is driven by health percentage)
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

	-- Floating "+N" / "MAX +N" text shown above the bar when health increases.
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

--==================== TRACKING ====================--
-- Tracks active connections per RIG MODEL so we can disconnect them and avoid
-- memory leaks when an NPC despawns or is destroyed.
local tracked = {}   -- [Model] = { RBXScriptConnection, ... }
local pending = {}   -- [Model] = true while we are still building its UI

local function untrack(model)
	local list = tracked[model]
	if not list then
		return
	end
	for _, connection in ipairs(list) do
		connection:Disconnect()
	end
	tracked[model] = nil
end

-- True if this model is some player's current character. Player characters look
-- exactly like rigs (Model + Humanoid), so we must exclude them here -- they are
-- handled by HealthOverheadPlayerUI.lua instead.
local function isPlayerCharacter(model)
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character == model then
			return true
		end
	end
	return false
end

-- Attach the overhead UI to a rig model and keep it updated.
local function attachToRig(model)
	-- Never build the same UI twice for one model.
	if tracked[model] or pending[model] then
		return
	end
	pending[model] = true

	-- Rigs may lack a Head, so use a timeout rather than waiting forever.
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local head = findWithTimeout(model, "Head", CONFIG.RIG_WAIT_TIME)

	pending[model] = nil

	-- `model.Parent` guards against the rig being removed while waiting.
	if not humanoid or not head or not model.Parent then
		return
	end

	local billboard, fill, label, deltaLabel = createOverheadUI()
	billboard.Adornee = head
	billboard.Parent = head

	-- Last values we rendered. We track BOTH health and max health so we can
	-- tell apart: healing (health up), damage (health down) and MaxHealth
	-- changes -- e.g. MaxHealth 100 -> 200 drops the percentage from 100% to 50%
	-- even when the raw health number itself did not change.
	local lastHealth = nil
	local lastMaxHealth = nil
	local healTween = nil   -- active tween on the fill bar, so we can cancel/restart it
	local flashToken = 0    -- invalidates stale delayed callbacks from older flashes

	-- Shows a floating popup (e.g. "+25" or "MAX +100") above the bar and
	-- flashes the fill with `flashColor`, then settles onto `percent`'s color.
	-- `percent` is the NEW percentage, so the color restores correctly.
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
		flashToken += 1
		local token = flashToken
		task.delay(CONFIG.HEAL_FLASH_TIME, function()
			-- Only restore if no newer update/refresh has happened since.
			if token == flashToken and fill.Parent then
				fill.BackgroundColor3 = getHealthColor(percent)
			end
		end)
	end

	-- Updates the bar + text from the current humanoid values.
	local function refresh()
		local maxHealth = math.max(humanoid.MaxHealth, 1)
		local health = math.clamp(humanoid.Health, 0, maxHealth)
		local percent = (health / maxHealth) * 100

		-- Detect changes in BOTH values.
		local deltaHealth = lastHealth and (health - lastHealth) or 0
		local deltaMax = lastMaxHealth and (maxHealth - lastMaxHealth) or 0

		-- Animate the fill width toward the new value. When MaxHealth rises, the
		-- ratio health/maxHealth shrinks, so the bar visibly moves even if the
		-- raw health number is unchanged (100/100 -> 100/200 = 50%).
		if healTween then
			healTween:Cancel()
		end
		healTween = TweenService:Create(
			fill,
			TweenInfo.new(CONFIG.HEAL_TWEEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(health / maxHealth, 1) }
		)
		healTween:Play()

		-- Number + percentage always update immediately, based on the CURRENT
		-- MaxHealth, so a MaxHealth override immediately re-scales the percentage.
		label.Text = string.format("%d | %d%%", math.floor(health + 0.5), math.floor(percent + 0.5))

		if deltaMax > 0 then
			-- MaxHealth increased -> its own blue popup (priority over a heal).
			playFeedback("MAX +" .. math.floor(deltaMax + 0.5), CONFIG.MAX_FLASH_COLOR, percent)
		elseif deltaHealth > 0 then
			-- Health increased -> green heal popup.
			playFeedback("+" .. math.floor(deltaHealth + 0.5), CONFIG.HEAL_FLASH_COLOR, percent)
		else
			-- Damage (or no change): apply the normal color straight away.
			flashToken += 1
			fill.BackgroundColor3 = getHealthColor(percent)
		end

		lastHealth = health
		lastMaxHealth = maxHealth
	end

	refresh()

	-- Keep the connection list for cleanup later (these belong to THIS model).
	-- `Destroying` also clears them when the rig/NPC is despawned.
	tracked[model] = {
		humanoid.HealthChanged:Connect(refresh),
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(refresh),
		model.Destroying:Connect(function()
			untrack(model)
		end),
	}
end

--==================== RIG SCANNING ====================--
-- Any Model inside Workspace with a Humanoid that is NOT a player character is
-- treated as a rig. NPCs can be nested inside folders, so we scan descendants.
local function trackRig(model)
	if not model or not model:IsA("Model") then
		return
	end
	-- Player characters are handled by the player script.
	if isPlayerCharacter(model) then
		return
	end
	if not model:FindFirstChildOfClass("Humanoid") then
		return
	end
	if not model:IsDescendantOf(workspace) then
		return
	end

	-- Spawn (not call) so waiting for a Head never blocks the scanner.
	task.spawn(attachToRig, model)
end

--==================== BOOTSTRAP ====================--
-- Rigs already placed in the world
for _, descendant in ipairs(workspace:GetDescendants()) do
	if descendant:IsA("Humanoid") then
		trackRig(descendant.Parent)
	end
end

-- Rigs added later (spawned, cloned or streamed in)
workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("Humanoid") then
		trackRig(descendant.Parent)
	end
end)

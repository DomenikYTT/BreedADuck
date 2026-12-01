-- LocalScript: bringt die Leaderboard-SurfaceGuis mit Glow, Shimmer und Sparkles zum Leben.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local BOARDS = {"Leaderboard-Coins", "Leaderboard-Gold", "Leaderboard-Ducks"}
local SCROLL_STEP = 90 -- Pixel pro Mausrad-Raster (groesser = schneller scrollen)
local MAX_SCROLL_DISTANCE = 80 -- Studs: so weit darf die Kamera vom Board weg sein
local DEBUG_SCROLL = true -- gibt im Output aus, was beim Scrollen passiert (spaeter auf false setzen)
local WAIT_TIMEOUT = 60 -- Sekunden, die auf den Server gewartet wird (mit Timeout gibt es keine "Infinite yield"-Warnung)

local SPARKLE_COLORS = {
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 180, 60),
}

-- Mausrad-Scrolling -----------------------------------------------------------
-- ScrollingFrames in SurfaceGuis an Parts im Workspace reagieren oft nicht auf das Mausrad.
-- Deshalb scrollen wir selbst: ein Strahl von der Maus aus prueft, ob ein Board getroffen wird.
-- Voraussetzung: Der Board-Part hat CanQuery = true (Standard).
local scrollLists: {[Instance]: ScrollingFrame} = {}
local boardParts: {Instance} = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function getHoveredList(): ScrollingFrame?
	local camera = Workspace.CurrentCamera
	if not camera or #boardParts == 0 then
		return nil
	end

	local pos = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(pos.X, pos.Y)
	local result = Workspace:Raycast(ray.Origin, ray.Direction * MAX_SCROLL_DISTANCE, rayParams)

	return result and scrollLists[result.Instance] or nil
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseWheel then
		return
	end

	local list = getHoveredList()

	if DEBUG_SCROLL then
		print("[LeaderboardJuice] Mausrad, Boards registriert:", #boardParts, "| Board unter der Maus:", list and list.Parent and list.Parent.Parent and list.Parent.Parent.Parent and list.Parent.Parent.Parent.Name or "keins")
	end

	if not list or not list.Parent then
		return
	end

	local maxY = math.max(list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y, 0)
	local newY = math.clamp(list.CanvasPosition.Y - input.Position.Z * SCROLL_STEP, 0, maxY)
	list.CanvasPosition = Vector2.new(0, newY)

	if DEBUG_SCROLL then
		print("[LeaderboardJuice] CanvasPosition ->", newY, "| max:", maxY, "| Canvas:", list.AbsoluteCanvasSize.Y, "| Fenster:", list.AbsoluteWindowSize.Y)
	end
end)

-- Kamera-Zoom blockieren, solange die Maus auf einem Board liegt (scrollt selbst macht der Handler oben)
ContextActionService:BindActionAtPriority(
	"LeaderboardMouseWheel",
	function(_actionName, inputState)
		if inputState == Enum.UserInputState.Change and getHoveredList() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end,
	false,
	Enum.ContextActionPriority.High.Value,
	Enum.UserInputType.MouseWheel
)

local function pulse(instance: Instance, property: string, from: number, to: number, duration: number, delay: number?)
	if instance:GetAttribute("JuiceOn") then
		return
	end
	instance:SetAttribute("JuiceOn", true)
	instance[property] = from
	task.spawn(function()
		while instance.Parent do
			local tween = TweenService:Create(instance, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {[property] = to})
			tween:Play()
			tween.Completed:Wait()
			task.wait(delay or 0)
			local back = TweenService:Create(instance, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {[property] = from})
			back:Play()
			back.Completed:Wait()
			task.wait(delay or 0)
		end
	end)
end

local function startShimmer(header: GuiObject)
	local shine = header:FindFirstChild("HeaderShine")
	if not shine or shine:GetAttribute("JuiceOn") then
		return
	end
	shine:SetAttribute("JuiceOn", true)
	task.spawn(function()
		while shine.Parent do
			shine.Position = UDim2.new(-0.6, 0, 0, 0)
			local tween = TweenService:Create(shine, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.new(1.2, 0, 0, 0),
			})
			tween:Play()
			tween.Completed:Wait()
			task.wait(2.2)
		end
	end)
end

local function startStrokePulse(stroke: UIStroke, from: number, to: number)
	if stroke:GetAttribute("JuiceOn") then
		return
	end
	stroke:SetAttribute("JuiceOn", true)
	stroke.Transparency = from
	TweenService:Create(stroke, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Transparency = to,
	}):Play()
end

local function startSparkles(row: GuiObject)
	if row:GetAttribute("JuiceSparkles") then
		return
	end
	row:SetAttribute("JuiceSparkles", true)
	task.spawn(function()
		while row.Parent do
			local dot = Instance.new("Frame")
			dot.Name = "Sparkle"
			dot.Size = UDim2.fromOffset(6, 6)
			local x = math.random()
			dot.Position = UDim2.new(x, 0, 0, 22)
			dot.BackgroundColor3 = SPARKLE_COLORS[math.random(1, #SPARKLE_COLORS)]
			dot.BackgroundTransparency = 0.1
			dot.BorderSizePixel = 0
			dot.ZIndex = 5
			dot.Parent = row
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = dot
			local tween = TweenService:Create(dot, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.new(x, 0, 0, -10),
				Size = UDim2.fromOffset(2, 2),
				BackgroundTransparency = 1,
			})
			tween:Play()
			tween.Completed:Connect(function()
				dot:Destroy()
			end)
			task.wait(0.35)
		end
	end)
end

local function attachRow(row: GuiObject)
	if row:GetAttribute("JuicePop") then
		return
	end
	row:SetAttribute("JuicePop", true)

	local scale = row:FindFirstChild("JuiceScale")
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "JuiceScale"
		scale.Parent = row
	end
	scale.Scale = 0.92
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()

	local rank = row:GetAttribute("Rank")
	if rank == 1 then
		startSparkles(row)
		local stroke = row:FindFirstChildOfClass("UIStroke")
		if stroke then
			startStrokePulse(stroke, 0.15, 0.6)
		end
	end
end

local function watchBoard(part: BasePart)
	-- Alle Waits mit Timeout: kein "Infinite yield possible", und bei Fehlern gibt es eine klare Meldung
	local gui = part:WaitForChild("LeaderboardGui", WAIT_TIMEOUT)
	if not gui then
		warn("[LeaderboardJuice] LeaderboardGui fehlt an", part.Name)
		return
	end

	local root = gui:WaitForChild("BoardRoot", WAIT_TIMEOUT)
	if not root then
		warn("[LeaderboardJuice] BoardRoot fehlt an", part.Name)
		return
	end

	local header = root:WaitForChild("Header", WAIT_TIMEOUT)
	if not header then
		warn("[LeaderboardJuice] Header fehlt an", part.Name)
		return
	end

	local list = root:WaitForChild("List", WAIT_TIMEOUT)
	if not list then
		warn("[LeaderboardJuice] List fehlt an", part.Name, "- pruefe die Server-Konsole auf Fehler im LeaderboardService")
		return
	end

	-- Liste fuer das Mausrad-Scrolling registrieren
	scrollLists[part] = list
	table.insert(boardParts, part)
	rayParams.FilterDescendantsInstances = boardParts

	if DEBUG_SCROLL then
		print("[LeaderboardJuice] Board registriert:", part.Name)
	end

	list.Destroying:Connect(function()
		if scrollLists[part] == list then
			scrollLists[part] = nil
		end
		local index = table.find(boardParts, part)
		if index then
			table.remove(boardParts, index)
			rayParams.FilterDescendantsInstances = boardParts
		end
	end)

	startShimmer(header)

	local title = header:FindFirstChild("Title")
	if title then
		local titleScale = title:FindFirstChild("JuiceScale")
		if not titleScale then
			titleScale = Instance.new("UIScale")
			titleScale.Name = "JuiceScale"
			titleScale.Parent = title
		end
		pulse(titleScale, "Scale", 1, 1.04, 0.9, 0.4)
	end

	local glow = root:FindFirstChild("Glow")
	if glow then
		local glowStroke = glow:FindFirstChildOfClass("UIStroke")
		if glowStroke then
			startStrokePulse(glowStroke, 0.7, 0.95)
		end
	end

	local liveDot = header:FindFirstChild("LiveDot")
	if liveDot then
		local dotScale = liveDot:FindFirstChild("JuiceScale")
		if not dotScale then
			dotScale = Instance.new("UIScale")
			dotScale.Name = "JuiceScale"
			dotScale.Parent = liveDot
		end
		pulse(dotScale, "Scale", 1, 1.45, 0.7, 0.25)
	end

	task.spawn(function()
		while list.Parent do
			for _, row in ipairs(list:GetChildren()) do
				if row:IsA("Frame") and string.match(row.Name, "^Rank_%d+$") then
					attachRow(row)
				end
			end
			task.wait(0.5)
		end
	end)
end

for _, boardName in ipairs(BOARDS) do
	task.spawn(function()
		local part = Workspace:WaitForChild(boardName, 120)
		if part and part:IsA("BasePart") then
			watchBoard(part)
		end
	end)
end
-- Geheimer Durchgang: Wer in die unterste Stufe des Huegels bei (1, 4, 312) hineinlaeuft, landet in der
-- Kristall-Lagune (Workspace.World.Secret.KristallLagune). Das Stueck Huegel dort ist ein normales Huegelteil
-- mit CanCollide = false (Workspace.World.Island.Landscape.Hill.SecretDoor). Ausloeser und Rueckkehrpunkt
-- liegen in Workspace.World.Secret.GeheimEingang. Das Portal in der Lagune bringt zurueck vor den Huegel. Der Client blendet kurz weiss ueber (StarterPlayerScripts.SecretFade).
local Players = game:GetService("Players")

local secret = workspace:WaitForChild("World"):WaitForChild("Secret")
local rock = secret:WaitForChild("GeheimEingang")
local lagoon = secret:WaitForChild("KristallLagune")

local COOLDOWN = 2.5
local last: {[Player]: number} = {}

local function teleport(player: Player, target: CFrame, entering: boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	player:SetAttribute("SecretFade", os.clock())
	task.wait(0.25)
	if character.Parent then
		character:PivotTo(target * CFrame.new(0, 3, 0))
		root.AssemblyLinearVelocity = Vector3.zero
	end
	if entering and not player:GetAttribute("FoundSecret") then
		player:SetAttribute("FoundSecret", true)
	end
	player:SetAttribute("InSecret", entering)
end

local function link(trigger: BasePart, target: BasePart, entering: boolean)
	trigger.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or not humanoid or humanoid.Health <= 0 then
			return
		end
		local now = os.clock()
		if last[player] and now - last[player] < COOLDOWN then
			return
		end
		last[player] = now
		teleport(player, target.CFrame, entering)
	end)
end

link(rock:WaitForChild("EnterTrigger") :: BasePart, lagoon:WaitForChild("ArriveSpot") :: BasePart, true)
link(lagoon:WaitForChild("ReturnTrigger") :: BasePart, rock:WaitForChild("ExitSpot") :: BasePart, false)

Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)

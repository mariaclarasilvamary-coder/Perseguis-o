-- Script dentro do modelo do Coelho (BunnyMount)
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BunnyMount = script.Parent
local Humanoid = BunnyMount:WaitForChild("Humanoid")
local Root = BunnyMount:WaitForChild("HumanoidRootPart")

if not BunnyMount.PrimaryPart then
	BunnyMount.PrimaryPart = Root
end

-- ===================== CONFIG =====================
local TELEPORT_IF_FAR = 200            -- distancia para teleportar
local REPATH_EVERY = 1.0               -- seg. entre recomputes
local CONSUME_DISTANCE = 6             -- distancia p/ "comer" a cenoura
local PAUSE_SECONDS = 10               -- contador de pausa
local CARROT_TOOL_NAME = "Cenoura"
local EAT_ANIMATION_ID = "rbxassetid://139938043387951" -- troque se quiser
-- =================================================

-- Opcional: ajuste de agente para pathfinding
local path = PathfindingService:CreatePath({
	AgentRadius = 2,
	AgentHeight = 5,
	AgentCanJump = true
})

local waypoints = {}
local currentWP = 0
local paused = false
local targetPart -- BasePart do alvo atual (HumanoidRootPart do player)

-- ---------- UI de Contagem ----------
local function createBillboard()
	local head = BunnyMount:FindFirstChild("Head") or Root
	local bb = Instance.new("BillboardGui")
	bb.Name = "Contagem"
	bb.Size = UDim2.new(0, 100, 0, 50)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = true
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.Parent = bb
	return bb, lbl
end

-- ---------- Animação ----------
local function eatAnimation()
	local animator = Humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = Humanoid
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = EAT_ANIMATION_ID
	local track = animator:LoadAnimation(anim)
	track:Play()
	return track
end

-- ---------- Pausa + Contagem ----------
local function pauseAndCountdown()
	paused = true
	local bb, lbl = createBillboard()
	for i = PAUSE_SECONDS, 0, -1 do
		lbl.Text = "?? "..i
		task.wait(1)
	end
	bb:Destroy()
	paused = false
end

-- ---------- Quem tem a Cenoura? ----------
local function getCarrotCarrier()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char.Parent and char:FindFirstChild("HumanoidRootPart") then
			local tool = char:FindFirstChildOfClass("Tool")
			if tool and tool.Name == CARROT_TOOL_NAME then
				return char.HumanoidRootPart, tool
			end
		end
	end
	return nil, nil
end

-- ---------- Jogador mais próximo ----------
local function getNearestPlayer()
	local bestPart, bestDist = nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char:FindFirstChild("HumanoidRootPart") then
			local root = char.HumanoidRootPart
			local d = (Root.Position - root.Position).Magnitude
			if d < bestDist then
				bestDist = d
				bestPart = root
			end
		end
	end
	return bestPart
end

-- ---------- Define o alvo atual ----------
local function setTarget()
	local carrotPart, carrotTool = getCarrotCarrier()
	if carrotPart then
		targetPart = carrotPart
		-- Se estiver bem perto, "come" a cenoura
		if (Root.Position - carrotPart.Position).Magnitude <= CONSUME_DISTANCE then
			if carrotTool and carrotTool.Parent then
				carrotTool:Destroy()
			end
			eatAnimation()
			pauseAndCountdown()
		end
		return
	end
	targetPart = getNearestPlayer()
end

-- ---------- Computa caminho ----------
local function computePathTo(pos)
	if not pos then return end
	path:ComputeAsync(Root.Position, pos)
	if path.Status == Enum.PathStatus.Success then
		waypoints = path:GetWaypoints()
		currentWP = 1
		if waypoints[1] then
			Humanoid:MoveTo(waypoints[1].Position)
		end
	else
		-- Sem caminho: teleporta se estiver muito longe
		if (Root.Position - pos).Magnitude > TELEPORT_IF_FAR then
			BunnyMount:PivotTo(CFrame.new(pos) * CFrame.new(0, 0, -5))
		end
	end
end

-- ---------- Eventos ----------
Humanoid.MoveToFinished:Connect(function(reached)
	if paused then return end
	if reached and waypoints and currentWP < #waypoints then
		currentWP += 1
		local wp = waypoints[currentWP]
		if wp.Action == Enum.PathWaypointAction.Jump then
			Humanoid.Jump = true
		end
		Humanoid:MoveTo(wp.Position)
	end
end)

path.Blocked:Connect(function(blockedIndex)
	if paused then return end
	if blockedIndex and currentWP and blockedIndex >= currentWP then
		if targetPart then
			computePathTo(targetPart.Position)
		end
	end
end)

-- ---------- Loop principal ----------
task.defer(function()
	while true do
		task.wait(REPATH_EVERY)
		if paused then continue end
		setTarget()
		if targetPart then
			local dist = (Root.Position - targetPart.Position).Magnitude
			if dist > TELEPORT_IF_FAR then
				BunnyMount:PivotTo(CFrame.new(targetPart.Position) * CFrame.new(0, 0, -10))
			else
				computePathTo(targetPart.Position)
			end
		end
	end
end)

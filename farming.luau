--!nonstrict
local env = (getgenv and getgenv()) or _G
local loaded = rawget(env, "__NECTAR_MODULES")

local data, movement, convert
if loaded and loaded.data then
	data = loaded.data
else
	data = require(script.Parent:WaitForChild("data"))
end

local mod = { data = data }
local actives = data.actives

local find = {
	players = game:GetService("Players");
	player = game:GetService("Players").LocalPlayer;
	prerender = game:GetService("RunService").PreRender;
	contextactionservice = game:GetService("ContextActionService");
	random = Random.new();
}

local farming = {}
local noCollision, movement

local seasonrun = false

local function resetCharacterState()
	local character = find.player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	humanoid.PlatformStand = false
	pcall(function()
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)
	task.wait(0.1)
	pcall(function()
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end)
	task.wait(0.1)
end

function farming.conAF(...)
	local a = {...}
	local interval = 1 / a[2]
	local accumulated = 0

	return a[1]:Connect(function(delta)
		accumulated += delta
		if accumulated < interval then
			return
		end
		local elapsed = accumulated
		accumulated %= interval

		a[3](elapsed)
	end)
end

function farming.control(...)
	local a = {...}
	local humanoid = find.player.Character:FindFirstChildOfClass("Humanoid")
	local function block(...)
		return Enum.ContextActionResult.Sink
	end

	if a[1] == true then
		find.contextactionservice:BindActionAtPriority("BlockPlayerMovement", block, false, Enum.ContextActionPriority.High.Value + 1, Enum.PlayerActions.CharacterForward,
			Enum.PlayerActions.CharacterBackward, Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight, Enum.PlayerActions.CharacterJump)
		if humanoid then
			humanoid.Jump = false; humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
	else
		find.contextactionservice:UnbindAction("BlockPlayerMovement")
		if humanoid then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
	end
end

function farming.season(...)
	if seasonrun then
		return
	end
	
	seasonrun = true
	print(1)
	
	task.spawn(function()
		while actives.season == true do
			local success, err = pcall(function()
				local player = find.player
				local RS = game:GetService("ReplicatedStorage")
				local pass = RS:WaitForChild("HalloweenPass", 3)
				assert(pass, "HalloweenPass not found")
				local remotes = pass:WaitForChild("Remotes", 3)
				assert(remotes, "Remotes not found")
				local remote = remotes:WaitForChild("ClaimAll", 3)
				assert(remote, "ClaimAll not found")
				
				remote:InvokeServer()
			end)
			
			if not success then
				warn("season error:", err)
			end
			
			task.wait(math.random(9, 17))
		end
		
		seasonrun = false
	end)
end









-- Santa Gifts Worker

local presentsrun = false

local function getPresentTarget(object)
	local primary = object:FindFirstChild("Primary", true)

	if primary and primary:IsA("BasePart") then
		return primary.Position
	end

	if object:IsA("Model") then
		return object:GetPivot().Position
	end

	if object:IsA("BasePart") then
		return object.Position
	end

	return nil
end


local function findPresents()
	local result = {}
	local breakables = workspace:FindFirstChild("Breakables")

	if not breakables then
		warn("[Nectar] Breakables not found")
		return result
	end

	for i = 1, 6 do
		local folder = breakables:FindFirstChild("Christmas" .. i)

		if folder then
			--print("[Nectar] Found folder:", folder:GetFullName())

			for _, object in ipairs(folder:GetChildren()) do
				local prompt = object:FindFirstChildWhichIsA(
					"ProximityPrompt", true
				)

				if prompt then
					local primary = object:FindFirstChild("Primary", true)
					local position

					if primary and primary:IsA("BasePart") then
						position = primary.Position
					elseif object:IsA("Model") then
						position = object:GetPivot().Position
					elseif object:IsA("BasePart") then
						position = object.Position
					end

					if position then
						--print("[Nectar] Present found:", object:GetFullName())

						table.insert(result, {
							object = object,
							prompt = prompt,
							position = position
						})
					end
				end
			end
		else
			warn("[Nectar] Missing folder: Christmas" .. i)
		end
	end

	return result
end





local PathfindingService = game:GetService("PathfindingService")

local function walkTo(root, humanoid, destination, activeCheck)
	if not root or not root.Parent or humanoid.Health <= 0 then
		return false
	end

	humanoid.AutoRotate = true

	local maxAttempts = 4

	for attempt = 1, maxAttempts do
		if not root.Parent or humanoid.Health <= 0 then
			humanoid:Move(Vector3.zero, false)
			return false
		end

		if activeCheck and not activeCheck() then
			humanoid:Move(Vector3.zero, false)
			return false
		end

		local path = PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5,
			AgentCanJump = true,
			AgentCanClimb = true,
			WaypointSpacing = 4
		})

		local ok = pcall(function()
			path:ComputeAsync(root.Position, destination)
		end)

		if not ok or path.Status ~= Enum.PathStatus.Success then
			task.wait(0.2)
			continue
		end

		local waypoints = path:GetWaypoints()
		local blocked = false
		local blockedIndex = nil

		local blockedConnection = path.Blocked:Connect(function(index)
			blocked = true
			blockedIndex = index
		end)

		local completed = true

		for index = 2, #waypoints do
			local waypoint = waypoints[index]

			if waypoint.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end

			local started = os.clock()
			local distance = (waypoint.Position - root.Position).Magnitude
			local timeout = math.max(5, distance / math.max(humanoid.WalkSpeed, 1) + 4)

			while true do
				if not root.Parent or humanoid.Health <= 0 then
					completed = false
					break
				end

				if activeCheck and not activeCheck() then
					completed = false
					break
				end

				if blocked and blockedIndex and blockedIndex <= index then
					completed = false
					break
				end

				local offset = waypoint.Position - root.Position
				local horizontal = Vector3.new(offset.X, 0, offset.Z)

				if horizontal.Magnitude <= 2.5 then
					break
				end

				if os.clock() - started > timeout then
					completed = false
					break
				end

				-- Постоянное движение, направление обновляется каждый кадр.
				humanoid:Move(horizontal.Unit, false)

				find.prerender:Wait()
			end

			if not completed then
				break
			end
		end

		blockedConnection:Disconnect()
		humanoid:Move(Vector3.zero, false)

		if completed then
			return true
		end

		if activeCheck and not activeCheck() then
			return false
		end

		task.wait(0.15)
	end

	humanoid:Move(Vector3.zero, false)
	--warn("[Nectar] Could not find reachable path")
	return false
end



local function getPromptPosition(prompt)
	local parent = prompt.Parent

	if not parent then
		return nil
	end

	if parent:IsA("Attachment") then
		return parent.WorldPosition
	end

	if parent:IsA("BasePart") then
		return parent.Position
	end

	local model = prompt:FindFirstAncestorOfClass("Model")
	if model then
		return model:GetPivot().Position
	end

	return nil
end

function farming.presents()
	print(2)
	if presentsrun then
		return
	end

	presentsrun = true

	task.spawn(function()
		local player = find.player

		-- Ждём загрузки персонажа.
		local character = player.Character or player.CharacterAdded:Wait()

		-- Ждём появления необходимых объектов.
		local humanoid = character:WaitForChild("Humanoid", 30)
		local root = character:WaitForChild("HumanoidRootPart", 30)

		if not humanoid or not root then
			warn("[Nectar] Character failed to load")
			presentsrun = false
			return
		end

		-- Запоминаем позицию после полной загрузки.
		local origin = root.CFrame
		local collected = 0
		local retryAfter = {}

		local function active()
			return actives.presents == true
				and player.Character == character
				and humanoid
				and humanoid.Health > 0
				and root
				and root.Parent
		end

		local function returnHome(root, originalCFrame)
			if not root or not root.Parent then
				return false
			end

			humanoid:MoveTo(root.Position)

			local reached = walkTo(
				root,
				humanoid,
				originalCFrame.Position
			)

			if reached then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				return true
			end

			--warn("[Nectar] Could not find safe path home")
			return false
		end

		local success, err = pcall(function()
			if not active() then
				return
			end

			while active() and collected < 30 do
				local presents = findPresents()

				local nearest = nil
				local nearestDistance = math.huge

				for _, present in ipairs(presents) do
					if present.object.Parent
						and present.prompt.Parent
						and (not retryAfter[present.object]
							or os.clock() >= retryAfter[present.object]) then

						local distance = (present.position - root.Position).Magnitude

						--print(
						--	"[Nectar] Candidate:",
						--	present.object.Name,
						--	"Distance:", math.floor(distance),
						--	"Enabled:", present.prompt.Enabled
						--)

						if distance < nearestDistance then
							nearestDistance = distance
							nearest = present
						end
					end
				end

				if not nearest then
					-- Подарков нет: возвращаемся на исходную позицию.
					local distanceHome = (root.Position - origin.Position).Magnitude

					if distanceHome > 3 then
						walkTo(
							root,
							humanoid,
							origin.Position,
							function()
								return active()
							end
						)
					end

					if not active() then
						break
					end

					-- Проверяем подарки каждые 10 секунд.
					local elapsed = 0

					while active() and elapsed < 10 do
						task.wait(1)
						elapsed += 1

						local newPresents = findPresents()
						local found = false

						for _, present in ipairs(newPresents) do
							if present.object.Parent
								and present.prompt.Parent
								and (not retryAfter[present.object]
									or os.clock() >= retryAfter[present.object]) then

								found = true
								break
							end
						end

						if found then
							break
						end
					end

					continue
				end

				--print("[Nectar] Selected:", nearest.object:GetFullName())

				local prompt = nearest.prompt
				local promptPosition = getPromptPosition(prompt)

				if not promptPosition then
					retryAfter[nearest.object] = os.clock() + 5
					continue
				end

				local offset = root.Position - promptPosition
				local horizontal = Vector3.new(offset.X, 0, offset.Z)

				local target = promptPosition

				if horizontal.Magnitude > 0.1 then
					target += horizontal.Unit * 1.5
				end

				target = Vector3.new(target.X, root.Position.Y, target.Z)

				--print("[Nectar] Walking to present:", nearest.object:GetFullName())

				local reached = walkTo(root, humanoid, target, active)

				if not active() then
					break
				end

				if not reached then
					--warn("[Nectar] Could not reach present")
					retryAfter[nearest.object] = os.clock() + 5
					continue
				end

				task.wait(0.3)

				-- Обновляем позицию Prompt после движения
				promptPosition = getPromptPosition(prompt)

				if not promptPosition then
					retryAfter[nearest.object] = os.clock() + 5
					continue
				end

				local distance = (root.Position - promptPosition).Magnitude

				--print(
				--	"[Nectar] Distance:", distance,
				--	"MaxDistance:", prompt.MaxActivationDistance,
				--	"HoldDuration:", prompt.HoldDuration
				--)

				if distance > prompt.MaxActivationDistance then
					--warn("[Nectar] Too far from prompt")
					retryAfter[nearest.object] = os.clock() + 5
					continue
				end

				local activated, activationError = pcall(function()
					prompt:InputHoldBegin()
					task.wait(math.max(prompt.HoldDuration, 2) + 0.4)
					prompt:InputHoldEnd()
				end)

				if not activated then
					--warn("[Nectar] Prompt error:", activationError)
					retryAfter[nearest.object] = os.clock() + 5
				else
					task.wait(0.5)

					if not nearest.object.Parent or not prompt.Parent then
						collected += 1
						--print("[Nectar] Collected:", collected, "/ 30")
					else
						--warn("[Nectar] Present still exists")
						retryAfter[nearest.object] = os.clock() + 5
					end
				end

				task.wait(0.2)
			end
		end)

		if not success then
			warn("presents error:", err)
		end

		-- При выключении полностью прекращаем управление движением.
		if humanoid and humanoid.Parent then
			humanoid:Move(Vector3.zero, false)
		end

		print("santa Presents finished:", collected)

		presentsrun = false
	end)
end










-- Anti-AFK Worker

local antiAFKRun = false

function farming.antiAFK()
	if antiAFKRun then
		return
	end

	antiAFKRun = true

	task.spawn(function()
		local player = find.player

		while actives.anti_afk == true do
			task.wait(math.random(120, 180))

			if actives.anti_afk ~= true then
				break
			end

			-- Не мешаем сбору подарков.
			if actives.presents == true then
				continue
			end

			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")

			if not humanoid or not root or humanoid.Health <= 0 then
				continue
			end

			-- Несколько коротких шагов по кругу.
			local steps = 8
			local duration = 0.35

			for i = 1, steps do
				if actives.anti_afk ~= true
					or player.Character ~= character
					or humanoid.Health <= 0 then
					break
				end

				if actives.presents == true then
					break
				end

				local angle = (i / steps) * math.pi * 2
				local direction = Vector3.new(
					math.cos(angle),
					0,
					math.sin(angle)
				)

				humanoid:Move(direction, false)
				task.wait(duration)
			end

			humanoid:Move(Vector3.zero, false)
		end

		antiAFKRun = false
	end)
end


return farming

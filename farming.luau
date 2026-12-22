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
	patch = game:GetService("PathfindingService"),
	random = Random.new();
}

local farming = {}
local noCollision, movement

local seasonrun = false; local presentsrun = false; local emptysince = nil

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

function farming.presents(...)
	if presentsrun then
		return print("presents already running")
	end
	
	local function findPresents()
		local result = {}
		local folder = workspace:FindFirstChild("SantaGifts")
		
		if not folder then
			warn("santaGifts not found")
			return result
		end
		
		for _, object in ipairs(folder:GetChildren()) do
			if object.Name:match("^Present") then
				local primary = object:FindFirstChild("Primary", true)
				local prompt = primary and primary:FindFirstChildWhichIsA("ProximityPrompt",true)

				if primary and primary:IsA("BasePart") and prompt then
					table.insert(result, {object = object, prompt = prompt, position = primary.Position})
				end
			end
		end
		
		return result
	end
	
	presentsrun = true
	print("presents running")
	
	task.spawn(function()
		local player = find.player
		if not player then
			presentsrun = false
			return warn("player not found")
		end
		
		local character = player.Character or player.CharacterAdded:Wait()
		if not character then
			presentsrun = false
			return warn("character not found")
		end
		
		local humanoid = character:WaitForChild("Humanoid")
		if not humanoid then
			presentsrun = false
			return warn("humanoid not found")
		end
		
		local root = character:WaitForChild("HumanoidRootPart")
		if not root then
			presentsrun = false
			return warn("root not found")
		end
		
		local origin = root.CFrame
		
		local collected = 0
		
		
		local function active()
			return actives.presents and find.player.Character == character and humanoid and humanoid.Health > 0 and root.Parent
		end
		
		local success, err = pcall(function()
			while active() and collected < 30 do
				local nearest
				local nearestDistance = math.huge
				local presents = findPresents()
				
				if #presents == 0 then
					humanoid:Move(Vector3.zero, false)
					
					if (root.Position - origin.Position).Magnitude > 3 then
						local path = find.patch:CreatePath({AgentRadius = 2, AgentHeight = 5, AgentCanJump = true})
						
						local ok = pcall(function()
							path:ComputeAsync(root.Position, origin.Position)
						end)
						
						if ok and path.Status == Enum.PathStatus.Success then
							for _, waypoint in ipairs(path:GetWaypoints()) do
								if not active() then
									break
								end
								
								if waypoint.Action == Enum.PathWaypointAction.Jump then
									humanoid.Jump = true
								end
								
								humanoid:MoveTo(waypoint.Position)
								
								if not humanoid.MoveToFinished:Wait() then
									break
								end
							end
						end
					end
					
					task.wait(10)
					continue
				end
				
				emptysince = nil
				
				for _, present in ipairs(findPresents()) do
					if present.object.Parent and present.prompt.Parent then
						local distance = (present.position - root.Position).Magnitude
						
						if distance < nearestDistance then
							nearest = present
							nearestDistance = distance
						end
					end
				end
				
				if not nearest then
					humanoid:Move(Vector3.zero, false)
					task.wait(1)
					continue
				end
				
				local prompt = nearest.prompt
				local position = prompt.Parent:IsA("Attachment") and prompt.Parent.WorldPosition or prompt.Parent.Position
				
				local direction = root.Position - position
				direction = Vector3.new(direction.X, 0, direction.Z)
				
				local target = position
				
				if direction.Magnitude > 0.1 then
					target += direction.Unit * 1.5
				end
				
				local path =  find.patch:CreatePath({AgentRadius = 2, AgentHeight = 5, AgentCanJump = true})
				local ok = pcall(function()
					path:ComputeAsync(root.Position, target)
				end)
				
				if not ok or path.Status ~= Enum.PathStatus.Success then
					task.wait(0.5)
					continue
				end
				
				for _, waypoint in ipairs(path:GetWaypoints()) do
					if not active() then
						break
					end
					
					if waypoint.Action == Enum.PathWaypointAction.Jump then
						humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
					end
					
					humanoid:MoveTo(waypoint.Position)
					
					if humanoid.MoveToFinished:Wait() == false then
						break
					end
				end
				
				if not active() then
					break
				end
				
				if prompt.Parent then
					local promptPosition = prompt.Parent:IsA("Attachment") and prompt.Parent.WorldPosition or prompt.Parent.Position
					
					if (root.Position - promptPosition).Magnitude <= prompt.MaxActivationDistance then
						prompt:InputHoldBegin()
						task.wait(math.max(prompt.HoldDuration, 2) + 0.4)
						prompt:InputHoldEnd()
						
						task.wait(0.5)
						
						if not nearest.object.Parent then
							collected += 1
						end
					end
				end
			end
		end)
		
		if root.Parent and humanoid.Health > 0 then
			local path = find.patch:CreatePath({AgentRadius = 2, AgentHeight = 5, AgentCanJump = true})
			
			local ok = pcall(function()
				path:ComputeAsync(root.Position, origin.Position)
			end)
			
			if ok and path.Status == Enum.PathStatus.Success then
				for _, waypoint in ipairs(path:GetWaypoints()) do
					if not root.Parent or humanoid.Health <= 0 then
						break
					end
					
					if waypoint.Action == Enum.PathWaypointAction.Jump then
						humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
					end
					
					humanoid:MoveTo(waypoint.Position)
					
					if not humanoid.MoveToFinished:Wait() then
						break
					end
				end
			end
			
			humanoid:Move(Vector3.zero, false)
			humanoid:MoveTo(root.Position)

			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		
		humanoid:Move(Vector3.zero, false)
		
		if not success then
			warn("presents: ", err)
		end
		
		print("presents finished:", collected)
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

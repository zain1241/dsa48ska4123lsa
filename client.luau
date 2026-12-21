--!nonstrict
-- Nectar Client Loader — optimized

local env = (getgenv and getgenv()) or _G

local loaded = rawget(env, "__NECTAR_MODULES")
local data, farming, menu

if loaded and loaded.data and loaded.farming and loaded.menu then
	data, farming, menu = loaded.data, loaded.farming, loaded.menu
else
	data = require(script:WaitForChild("data"))
	farming = require(script:WaitForChild("farming"))
	menu = require(script:WaitForChild("menu"))
end

assert(type(data) == "table" and type(data.actives) == "table", "client: data not loaded")
assert(type(farming) == "table", "client: farming not loaded")
assert(type(menu) == "table" and type(menu.client_menu) == "function", "client: menu.client_menu not loaded")

-- Cached services
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer

-- Cached functions
local jsonEncode = HttpService.JSONEncode
local jsonDecode = HttpService.JSONDecode
local writefile = writefile
local readfile = readfile
local isfile = isfile
local random = math.random
local task_wait = task.wait
local task_spawn = task.spawn
local pcall = pcall

local CONFIG_FILE = "Nectar_config.json"

local actives = data.actives

local function saveConfig()
	if not writefile then return end

	local saveActives = {}
	for key, value in pairs(actives) do
		if key ~= "script_name" and key ~= "position_script" then
			saveActives[key] = value
		end
	end

	local ok, encoded = pcall(jsonEncode, HttpService, { actives = saveActives })
	if ok then
		pcall(writefile, CONFIG_FILE, encoded)
	end
end

local function loadConfig()
	if not isfile or not readfile then return end
	if not isfile(CONFIG_FILE) then return end

	local ok, content = pcall(readfile, CONFIG_FILE)
	if not ok or not content or content == "" then return end

	local ok2, decoded = pcall(jsonDecode, HttpService, content)
	if not ok2 or type(decoded) ~= "table" then return end

	local saved = decoded.actives
	if type(saved) == "table" then
		for key, value in pairs(saved) do
			if key ~= "script_name" and key ~= "position_script" then
				actives[key] = value
			end
		end
	end
end

loadConfig()
env.__NECTAR_SAVE = saveConfig

local mod = {
	data = data,
	farming = farming,
	menu = menu,
	save = saveConfig,
}

local function characterAdded(character)
	local humanoid = character:WaitForChild("Humanoid")
	character:WaitForChild("HumanoidRootPart")
end

local ok, err = xpcall(menu.client_menu, debug.traceback)
if not ok then
	warn("er create menu:\n" .. tostring(err))
end

if actives.season == true then
	task.spawn(farming.season)
end

if actives.presents == true then
	farming.presents()
end

local playerCharacter = LocalPlayer.Character
if playerCharacter then
	task_spawn(characterAdded, playerCharacter)
end

LocalPlayer.CharacterAdded:Connect(characterAdded)

local prevThread = env.__NECTAR_ANTI_AFK_THREAD
if prevThread then
	pcall(task.cancel, prevThread)
end

env.__NECTAR_ANTI_AFK_THREAD = task_spawn(function()
	while true do
		task_wait(60)

		if actives.anti_afk == true then
			local character = LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			
			if humanoid and root and humanoid.Health > 0 and humanoid.MoveDirection.Magnitude == 0 then
				local start = root.Position
				humanoid:MoveTo(start + root.CFrame.LookVector * 4)
				task_wait(1)
				humanoid:MoveTo(start)
			end
		end
	end
end)

if actives.anti_afk == true then
	farming.antiAFK()
end

if writefile then
	task_spawn(function()
		while task_wait(10) do
			saveConfig()
		end
	end)
end

return mod

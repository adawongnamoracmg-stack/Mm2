--// MM2 Hub | auto farm (voa + noclip), ESP, aimbot, auto buy, painel escuro

if getgenv().MM2_UNLOAD then pcall(getgenv().MM2_UNLOAD) end

local CONFIG = {
	ImageURL = "",              -- link direto (png/jpg) da foto do Don Lorenzo
	ImageId  = "rbxassetid://0", -- alternativa: ID do asset enviado ao Roblox
	FarmSpeed = 22,
	MinCoins  = 500,
	BoxName   = "MysteryBox",
	BuyInterval = 4,
	Remotes = {
		Buy = function() return game:GetService("ReplicatedStorage").Remotes.Shop.BoxController end,
	},
}

local function svc(n)
	local s = game:GetService(n)
	return (cloneref and cloneref(s)) or s
end

local Players, RunService, TweenService, UIS, RS, CoreGui =
	svc("Players"), svc("RunService"), svc("TweenService"), svc("UserInputService"),
	svc("ReplicatedStorage"), svc("CoreGui")

local LP = Players.LocalPlayer
local Cam = workspace.CurrentCamera

local State = { ESP = false, Farm = false, Aim = false, Lock = false, Buy = false }
local conns, highlights, dead = {}, {}, false
local function track(c) conns[#conns + 1] = c return c end

------------------------------------------------------------------ ANTI-KICK
pcall(function()
	if hookmetamethod and getnamecallmethod then
		local old
		old = hookmetamethod(game, "__namecall", function(self, ...)
			local m = getnamecallmethod()
			if not checkcaller() and self == LP and (m == "Kick" or m == "kick") then
				return
			end
			return old(self, ...)
		end)
	end
end)

------------------------------------------------------------------ HELPERS
local function root(p)
	local c = p and p.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function alive(p)
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0
end

local function hasTool(p, name)
	local bp = p:FindFirstChildOfClass("Backpack")
	return (p.Character and p.Character:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
end

local function roleOf(p)
	if hasTool(p, "Knife") then return "Murderer" end
	if hasTool(p, "Gun") then return "Sheriff" end
	return "Innocent"
end

local COLORS = {
	Sheriff = Color3.fromRGB(0, 120, 255),
	Murderer = Color3.fromRGB(255, 0, 0),
	Innocent = Color3.fromRGB(0, 255, 80),
}

------------------------------------------------------------------ ESP
local function clearESP()
	for p, h in pairs(highlights) do pcall(function() h:Destroy() end) highlights[p] = nil end
end

local function updateESP()
	if not State.ESP then clearESP() return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character and alive(p) then
			local h = highlights[p]
			if not h or h.Parent ~= p.Character then
				if h then h:Destroy() end
				h = Instance.new("Highlight")
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.4
				h.OutlineTransparency = 0
				h.Adornee = p.Character
				h.Parent = p.Character
				highlights[p] = h
			end
			local col = COLORS[roleOf(p)]
			h.FillColor, h.OutlineColor = col, col
		elseif highlights[p] then
			highlights[p]:Destroy()
			highlights[p] = nil
		end
	end
end

------------------------------------------------------------------ NOCLIP
track(RunService.Stepped:Connect(function()
	if State.Farm and LP.Character then
		for _, v in ipairs(LP.Character:GetDescendants()) do
			if v:IsA("BasePart") then v.CanCollide = false end
		end
		local r = root(LP)
		if r then r.AssemblyLinearVelocity = Vector3.zero end
	end
end))

------------------------------------------------------------------ AUTO FARM
local containerCache
local function getContainer()
	if containerCache and containerCache.Parent then return containerCache end
	for _, v in ipairs(workspace:GetDescendants()) do
		if v.Name == "CoinContainer" then containerCache = v return v end
	end
end

local used = setmetatable({}, { __mode = "k" })

local function nearestCoin(from)
	local c = getContainer()
	if not c then return end
	local best, bd = nil, math.huge
	for _, coin in ipairs(c:GetChildren()) do
		if coin:IsA("BasePart") and not used[coin] then
			local d = (coin.Position - from).Magnitude
			if d < bd then best, bd = coin, d end
		end
	end
	return best, bd
end

task.spawn(function()
	while not dead do
		if State.Farm and alive(LP) then
			local r = root(LP)
			if r then
				local coin, dist = nearestCoin(r.Position)
				if coin then
					local t = math.max(dist / CONFIG.FarmSpeed, 0.05)
					local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear),
						{ CFrame = CFrame.new(coin.Position) })
					tw:Play()
					local start = tick()
					while tw.PlaybackState == Enum.PlaybackState.Playing and State.Farm
						and coin.Parent and tick() - start < t + 1 do
						task.wait()
					end
					tw:Cancel()
					used[coin] = true
					task.wait(0.12)
				else
					task.wait(0.5)
				end
			end
		else
			task.wait(0.3)
		end
		task.wait()
	end
end)

------------------------------------------------------------------ AIMBOT
local function equip(name)
	local bp = LP:FindFirstChildOfClass("Backpack")
	local tool = bp and bp:FindFirstChild(name)
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if tool and hum then hum:EquipTool(tool) end
	return LP.Character and LP.Character:FindFirstChild(name)
end

local function predicted(p)
	local r = root(p)
	if not r then return end
	return r.Position + r.AssemblyLinearVelocity * 0.12
end

local function shootGun(gun, pos)
	pcall(function()
		gun.KnifeLocal.CreateBeam.RemoteFunction:InvokeServer(1, pos, "AH2")
	end)
end

local function throwKnife(knife, pos)
	local r = root(LP)
	if not r then return end
	pcall(function()
		knife.Throw:FireServer(CFrame.new(r.Position), CFrame.new(pos))
	end)
end

local function stab(knife, target)
	pcall(function()
		knife.Stab:FireServer("Slash")
		local h = knife:FindFirstChild("Handle")
		local tr = root(target)
		if h and tr and firetouchinterest then
			firetouchinterest(h, tr, 0)
			firetouchinterest(h, tr, 1)
		end
	end)
end

local function aimStep()
	if not alive(LP) then return end
	local me = roleOf(LP)
	if me == "Sheriff" then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP and alive(p) and roleOf(p) == "Murderer" then
				local gun = equip("Gun")
				local pos = predicted(p)
				if gun and pos then shootGun(gun, pos) end
				return
			end
		end
	elseif me == "Murderer" then
		local knife = equip("Knife")
		if not knife then return end
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP and alive(p) then
				local pos, r = predicted(p), root(LP)
				if pos and r then
					if (pos - r.Position).Magnitude < 12 then stab(knife, p) else throwKnife(knife, pos) end
				end
			end
		end
	end
end

local function lockTarget()
	local best, bd = nil, math.huge
	local me = roleOf(LP)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and alive(p) then
			local rl = roleOf(p)
			local ok = (me == "Sheriff" and rl == "Murderer") or me ~= "Sheriff"
			local r = root(p)
			if ok and r then
				local sp, on = Cam:WorldToViewportPoint(r.Position)
				if on then
					local d = (Vector2.new(sp.X, sp.Y) - Cam.ViewportSize / 2).Magnitude
					if d < bd then best, bd = p, d end
				end
			end
		end
	end
	return best
end

task.spawn(function()
	while not dead do
		if State.Aim then pcall(aimStep) end
		task.wait(0.35)
	end
end)

track(RunService.RenderStepped:Connect(function()
	if State.Lock then
		local t = lockTarget()
		local pos = t and predicted(t)
		if pos then
			Cam.CFrame = Cam.CFrame:Lerp(CFrame.lookAt(Cam.CFrame.Position, pos), 0.35)
		end
	end
end))

task.spawn(function()
	while not dead do
		if State.ESP then pcall(updateESP) end
		task.wait(0.3)
	end
end)

------------------------------------------------------------------ AUTO BUY
local function getBalance()
	local ok, val = pcall(function()
		local gui = LP.PlayerGui.MainGUI.Game.CoinBags.Container.Coin.CurrencyFrame.Icon.Coins
		return tonumber((gui.Text:gsub("%D", "")))
	end)
	return ok and val or nil
end

task.spawn(function()
	while not dead do
		if State.Buy then
			local bal = getBalance()
			if bal and bal >= CONFIG.MinCoins then
				pcall(function()
					CONFIG.Remotes.Buy():InvokeServer(CONFIG.BoxName, "MysteryBox", "Coins")
				end)
			end
		end
		task.wait(CONFIG.BuyInterval)
	end
end)

------------------------------------------------------------------ GUI
local gui = Instance.new("ScreenGui")
gui.Name = "MM2Hub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or CoreGui

local BG, PANEL, ACCENT, TEXT = Color3.fromRGB(18, 18, 22), Color3.fromRGB(28, 28, 34),
	Color3.fromRGB(110, 70, 220), Color3.fromRGB(235, 235, 240)

local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 8) c.Parent = o end

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(300, 380)
main.Position = UDim2.new(0.5, -150, 0.5, -190)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 10)
local scale = Instance.new("UIScale") scale.Parent = main

local title = Instance.new("Frame")
title.Size = UDim2.new(1, 0, 0, 36)
title.BackgroundColor3 = PANEL
title.BorderSizePixel = 0
title.Parent = main
corner(title, 10)

local tl = Instance.new("TextLabel")
tl.Size = UDim2.new(1, -100, 1, 0)
tl.Position = UDim2.fromOffset(12, 0)
tl.BackgroundTransparency = 1
tl.Text = "MM2 Hub"
tl.Font = Enum.Font.GothamBold
tl.TextSize = 15
tl.TextColor3 = TEXT
tl.TextXAlignment = Enum.TextXAlignment.Left
tl.Parent = title

local function tbtn(txt, x)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(28, 24)
	b.Position = UDim2.new(1, x, 0.5, -12)
	b.BackgroundColor3 = BG
	b.Text = txt
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.TextColor3 = TEXT
	b.AutoButtonColor = true
	b.Parent = title
	corner(b, 6)
	return b
end
local plus, minus = tbtn("+", -68), tbtn("-", -36)

local list = Instance.new("ScrollingFrame")
list.Size = UDim2.new(1, -16, 1, -48)
list.Position = UDim2.fromOffset(8, 42)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 3
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = main
local ll = Instance.new("UIListLayout") ll.Padding = UDim.new(0, 6) ll.Parent = list

local function header(txt)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 22)
	l.BackgroundTransparency = 1
	l.Text = txt
	l.Font = Enum.Font.GothamBold
	l.TextSize = 13
	l.TextColor3 = ACCENT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = list
end

local function toggle(txt, key)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 32)
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.Gotham
	b.TextSize = 13
	b.TextColor3 = TEXT
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.AutoButtonColor = false
	b.Parent = list
	corner(b, 6)
	local pad = Instance.new("UIPadding") pad.PaddingLeft = UDim.new(0, 10) pad.Parent = b
	local function paint()
		b.Text = txt .. "   [" .. (State[key] and "ON" or "OFF") .. "]"
		b.BackgroundColor3 = State[key] and ACCENT or PANEL
	end
	paint()
	b.MouseButton1Click:Connect(function()
		State[key] = not State[key]
		if key == "ESP" and not State.ESP then clearESP() end
		paint()
	end)
end

header("ESP")
toggle("ESP (xerife azul / assassino vermelho / inocente verde)", "ESP")
header("FARM")
toggle("Auto coletar moedas (voa + atravessa paredes)", "Farm")
header("AIMBOT")
toggle("Auto kill (assassino e xerife)", "Aim")
toggle("Travar câmera no alvo", "Lock")
header("AUTO BUY")
toggle("Comprar caixas ao bater a meta", "Buy")

local box = Instance.new("TextBox")
box.Size = UDim2.new(1, 0, 0, 32)
box.BackgroundColor3 = PANEL
box.Font = Enum.Font.Gotham
box.TextSize = 13
box.TextColor3 = TEXT
box.PlaceholderText = "Meta mínima de moedas"
box.Text = tostring(CONFIG.MinCoins)
box.ClearTextOnFocus = false
box.Parent = list
corner(box, 6)
box.FocusLost:Connect(function()
	local n = tonumber(box.Text)
	if n then CONFIG.MinCoins = n else box.Text = tostring(CONFIG.MinCoins) end
end)

do
	local drag, off
	title.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			drag, off = true, Vector2.new(i.Position.X, i.Position.Y) - main.AbsolutePosition
		end
	end)
	track(UIS.InputChanged:Connect(function(i)
		if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			main.Position = UDim2.fromOffset(i.Position.X - off.X, i.Position.Y - off.Y)
		end
	end))
	track(UIS.InputEnded:Connect(function() drag = false end))
end

local icon = Instance.new("ImageButton")
icon.Size = UDim2.fromOffset(60, 60)
icon.BackgroundColor3 = PANEL
icon.Image = CONFIG.ImageId
icon.Visible = false
icon.Parent = gui
corner(icon, 30)
local stroke = Instance.new("UIStroke") stroke.Color = ACCENT stroke.Thickness = 2 stroke.Parent = icon

pcall(function()
	if CONFIG.ImageURL ~= "" and request and writefile and getcustomasset then
		local res = request({ Url = CONFIG.ImageURL, Method = "GET" })
		if res and res.Success then
			writefile("mm2hub_icon.png", res.Body)
			icon.Image = getcustomasset("mm2hub_icon.png")
		end
	end
end)

local steps = { 0.7, 0.85, 1, 1.15, 1.3 }
local idx = 3
local function setScale() scale.Scale = steps[idx] end

plus.MouseButton1Click:Connect(function() idx = math.min(idx + 1, #steps) setScale() end)
minus.MouseButton1Click:Connect(function()
	if idx > 1 then
		idx -= 1
		setScale()
	else
		icon.Position = main.Position
		main.Visible = false
		icon.Visible = true
	end
end)
icon.MouseButton1Click:Connect(function()
	icon.Visible = false
	main.Position = icon.Position
	idx = 3
	setScale()
	main.Visible = true
end)

getgenv().MM2_UNLOAD = function()
	dead = true
	for k in pairs(State) do State[k] = false end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	clearESP()
	gui:Destroy()
end
------------------------------------------------------------------ FIX ROLES
local roleData = {}

local function refreshRoles()
	local ok, data = pcall(function()
		local r = RS:FindFirstChild("GetPlayerData", true)
		return r and r:InvokeServer()
	end)
	if ok and type(data) == "table" then roleData = data end
end

task.spawn(function()
	while not dead do
		if State.ESP or State.Aim or State.Lock then refreshRoles() end
		task.wait(1.5)
	end
end)

local function inRound()
	return getContainer() ~= nil
end

roleOf = function(p)
	local d = roleData[p.Name]
	if d and d.Role then
		if d.Role == "Murderer" then return "Murderer" end
		if d.Role == "Sheriff" or d.Role == "Hero" then return "Sheriff" end
		return "Innocent"
	end
	local ch = p.Character
	if ch and ch:FindFirstChild("Knife") then return "Murderer" end
	if ch and ch:FindFirstChild("Gun") then return "Sheriff" end
	return "Innocent"
end

updateESP = function()
	if not State.ESP or not inRound() then clearESP() return end
	local noData = next(roleData) == nil
	for _, p in ipairs(Players:GetPlayers()) do
		local d = roleData[p.Name]
		local playing = noData or (d and not d.Dead and not d.Killed)
		if p ~= LP and p.Character and alive(p) and playing then
			local h = highlights[p]
			if not h or h.Parent ~= p.Character then
				if h then h:Destroy() end
				h = Instance.new("Highlight")
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillTransparency = 0.4
				h.OutlineTransparency = 0
				h.Adornee = p.Character
				h.Parent = p.Character
				highlights[p] = h
			end
			local col = COLORS[roleOf(p)]
			h.FillColor, h.OutlineColor = col, col
		elseif highlights[p] then
			highlights[p]:Destroy()
			highlights[p] = nil
		end
	end
end

local origAim = aimStep
aimStep = function()
	if inRound() then origAim() end
	
end
------------------------------------------------------------------ EXTRAS: GRAB GUN + BAG RESET
CONFIG.BagMax = CONFIG.BagMax or 40  -- use 50 se você tem o bônus de saco maior

State.Grab = false
State.Reset = false

local function setToggle(prefix, key, val)
	State[key] = val
	for _, b in ipairs(list:GetChildren()) do
		if b:IsA("TextButton") and b.Text:sub(1, #prefix) == prefix then
			local base = b.Text:match("^(.-)   %[") or prefix
			b.Text = base .. "   [" .. (val and "ON" or "OFF") .. "]"
			b.BackgroundColor3 = val and ACCENT or PANEL
		end
	end
end

local function bagCount()
	local ok, v = pcall(function()
		local t = LP.PlayerGui.MainGUI.Game.CoinBags.Container.Coin.CurrencyFrame.Icon.Coins
		return tonumber((t.Text:gsub("%D", "")))
	end)
	if ok and v then return v end
	local n = 0
	for _ in pairs(used) do n += 1 end
	return n
end

header("EXTRAS")
toggle("Pegar arma caída (auto)", "Grab")
toggle("Resetar quando o saco encher", "Reset")

-- pegar arma caída
task.spawn(function()
	while not dead do
		task.wait(0.5)
		if State.Grab and alive(LP) and roleOf(LP) ~= "Murderer" and inRound() then
			local drop = workspace:FindFirstChild("GunDrop")
			local r = root(LP)
			if drop and r and not hasTool(LP, "Gun") and not moving then
				local back = r.CFrame
				moving = true
				pcall(function()
					tweenTo(CFrame.new(drop.Position + Vector3.new(0, 2, 0)), 80)
					local r2 = root(LP)
					if r2 and drop.Parent and firetouchinterest then
						firetouchinterest(r2, drop, 0)
						firetouchinterest(r2, drop, 1)
					end
					task.wait(0.3)
					tweenTo(back, 80)
				end)
				moving = false
				task.wait(1)
			end
		end
	end
end)

-- resetar quando o saco encher e retomar na próxima rodada
local resumeFarm, resetContainer, lastC = false, nil, nil

task.spawn(function()
	while not dead do
		task.wait(1)
		local c = getContainer()
		if c ~= lastC then
			lastC = c
			for k in pairs(used) do used[k] = nil end
		end

		if resumeFarm then
			if c and c ~= resetContainer then
				resumeFarm = false
				setToggle("Auto coletar moedas", "Farm", true)
			end
		elseif State.Reset and State.Farm and c and alive(LP) then
			if bagCount() >= CONFIG.BagMax then
				resumeFarm = true
				resetContainer = c
				setToggle("Auto coletar moedas", "Farm", false)
				pcall(function()
					local h = LP.Character:FindFirstChildOfClass("Humanoid")
					if h then h.Health = 0 end
				end)
			end
		end
	end
end)

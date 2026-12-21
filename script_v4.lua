--// MM2 Hub v4 | farm rápido (baseado em frame-time), ESP, aimbot, auto buy, extras, UI arredondada

if getgenv().MM2_UNLOAD then pcall(getgenv().MM2_UNLOAD) end

local CONFIG = {
	ImageURL = "",
	ImageId  = "rbxassetid://0",
	FarmSpeed = 55,
	MinCoins  = 500,
	BoxName   = "MysteryBox",
	BuyInterval = 4,
	BagMax = 40,
	AimPart = "Head",
	AimMode = "Sempre",
	AimSpeed = 0.35,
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

local State = { ESP = false, Farm = false, Aim = false, Lock = false, Buy = false, Grab = false, Reset = false }
local conns, highlights, dead, moving = {}, {}, false, false
local function track(c) conns[#conns + 1] = c return c end

------------------------------------------------------------------ ANTI-KICK
pcall(function()
	if hookmetamethod and getnamecallmethod then
		local old
		old = hookmetamethod(game, "__namecall", function(self, ...)
			local m = getnamecallmethod()
			if not checkcaller() and self == LP and (m == "Kick" or m == "kick") then return end
			return old(self, ...)
		end)
	end
end)

------------------------------------------------------------------ HELPERS
local function root(p)
	local c = p and p.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function hum(p)
	local c = p and p.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive(p)
	local h = hum(p)
	return h and h.Health > 0
end

local function hasTool(p, name)
	local bp = p:FindFirstChildOfClass("Backpack")
	return (p.Character and p.Character:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
end

local roleData = {}

local function inRound()
	for _, v in ipairs(workspace:GetDescendants()) do
		if v.Name == "CoinContainer" then return true end
	end
	return false
end

local function playing(p)
	local d = roleData[p.Name]
	if next(roleData) == nil then return true end
	return d and not d.Dead and not d.Killed
end

local function refreshRoles()
	local ok, data = pcall(function()
		local r = RS:FindFirstChild("GetPlayerData", true)
		return r and r:InvokeServer()
	end)
	if ok and type(data) == "table" then roleData = data end
end

local function roleOf(p)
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

local COLORS = {
	Sheriff = Color3.fromRGB(0, 120, 255),
	Murderer = Color3.fromRGB(255, 0, 0),
	Innocent = Color3.fromRGB(0, 255, 80),
}

task.spawn(function()
	while not dead do
		if State.ESP or State.Aim or State.Lock then refreshRoles() end
		task.wait(1.5)
	end
end)

------------------------------------------------------------------ ESP
local function clearESP()
	for p, h in pairs(highlights) do pcall(function() h:Destroy() end) highlights[p] = nil end
end

local function updateESP()
	if not State.ESP or not inRound() then clearESP() return end
	local noData = next(roleData) == nil
	for _, p in ipairs(Players:GetPlayers()) do
		local d = roleData[p.Name]
		local isPlaying = noData or (d and not d.Dead and not d.Killed)
		if p ~= LP and p.Character and alive(p) and isPlaying then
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

task.spawn(function()
	while not dead do
		if State.ESP then pcall(updateESP) end
		task.wait(0.3)
	end
end)

------------------------------------------------------------------ NOCLIP (farm/grab)
track(RunService.Stepped:Connect(function()
	if (State.Farm or moving) and LP.Character then
		for _, v in ipairs(LP.Character:GetDescendants()) do
			if v:IsA("BasePart") then v.CanCollide = false end
		end
	end
end))

------------------------------------------------------------------ AUTO FARM (frame-rate independente, rápido)
local containerCache
local function getContainer()
	if containerCache and containerCache.Parent then return containerCache end
	for _, v in ipairs(workspace:GetDescendants()) do
		if v.Name == "CoinContainer" then containerCache = v return v end
	end
end

local used = setmetatable({}, { __mode = "k" })
local lastContainer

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
	local h = nil
	while not dead do
		local c = getContainer()
		if c ~= lastContainer then
			lastContainer = c
			for k in pairs(used) do used[k] = nil end
		end

		if State.Farm and alive(LP) and not moving then
			h = hum(LP)
			if h then h.PlatformStand = true end

			local keepGoing = true
			while keepGoing and State.Farm and alive(LP) and not moving do
				local r = root(LP)
				if not r then break end
				local coin = nearestCoin(r.Position)
				if not coin then keepGoing = false break end

				local dt = RunService.Heartbeat:Wait()
				local r2 = root(LP)
				if not r2 or not coin.Parent then continue end
				local dir = coin.Position - r2.Position
				local dist = dir.Magnitude
				if dist < 3 then
					used[coin] = true
				else
					local step = math.min(CONFIG.FarmSpeed * dt, dist)
					r2.CFrame = CFrame.new(r2.Position + dir.Unit * step)
					r2.AssemblyLinearVelocity = Vector3.zero
					r2.AssemblyAngularVelocity = Vector3.zero
				end
			end

			if h then h.PlatformStand = false end
		else
			task.wait(0.3)
		end
	end
end)

------------------------------------------------------------------ SHARED MOVE HELPERS (aimbot/extras)
local function tweenTo(cf, speed)
	local r = root(LP)
	if not r then return end
	local dist = (r.Position - cf.Position).Magnitude
	local t = math.max(dist / (speed or 90), 0.12)
	local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = cf })
	tw:Play()
	tw.Completed:Wait()
end

local MAX_RANGE = 180
local origTweenTo = tweenTo
tweenTo = function(cf, speed)
	local r = root(LP)
	if r and (r.Position - cf.Position).Magnitude > MAX_RANGE then return end
	origTweenTo(cf, speed)
end

local function pause(a, b) task.wait(a + math.random() * (b - a)) end

local function tryRemote(tool, path, ...)
	local obj = tool
	for _, n in ipairs(path) do obj = obj and obj:FindFirstChild(n) end
	if not obj then return false end
	local args = { ... }
	if obj:IsA("RemoteEvent") then
		return pcall(function() obj:FireServer(table.unpack(args)) end)
	elseif obj:IsA("RemoteFunction") then
		return pcall(function() obj:InvokeServer(table.unpack(args)) end)
	end
	return false
end

local function equip(name)
	local bp = LP:FindFirstChildOfClass("Backpack")
	local tool = bp and bp:FindFirstChild(name)
	local h = hum(LP)
	if tool and h then h:EquipTool(tool) end
	return LP.Character and LP.Character:FindFirstChild(name)
end

local function predicted(p)
	local r = root(p)
	if not r then return end
	return r.Position + r.AssemblyLinearVelocity * 0.12
end

local function throwKnife(knife, pos)
	local r = root(LP)
	if not r then return end
	local a, b = CFrame.new(r.Position), CFrame.new(pos)
	tryRemote(knife, { "Throw" }, a, b)
	tryRemote(knife, { "Events", "KnifeThrown" }, a, b)
end

local function shootGun(gun, pos)
	tryRemote(gun, { "KnifeLocal", "CreateBeam", "RemoteFunction" }, 1, pos, "AH2")
	tryRemote(gun, { "Shoot" }, CFrame.new(pos), CFrame.new(pos))
end

------------------------------------------------------------------ AIMBOT
local lastFallback, FALLBACK_COOLDOWN = 0, 3

local function fallbackStab(knife, p)
	local me, tr = root(LP), root(p)
	if not me or not tr then return end
	local back = me.CFrame
	moving = true
	pcall(function()
		tweenTo(tr.CFrame * CFrame.new(0, 0, 2.5), 90)
		pcall(function() knife:Activate() end)
		tryRemote(knife, { "Stab" }, "Slash")
		local h = knife:FindFirstChild("Handle")
		local t2 = root(p)
		if h and t2 and firetouchinterest then
			firetouchinterest(h, t2, 0)
			firetouchinterest(h, t2, 1)
		end
		task.wait(0.12)
		tweenTo(back, 90)
	end)
	moving = false
end

local function killAllSafe()
	local me = root(LP)
	if not me then return end
	local knife = equip("Knife")
	if not knife then return end
	local targets = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and alive(p) and playing(p) and root(p)
			and (root(p).Position - me.Position).Magnitude <= MAX_RANGE then
			targets[#targets + 1] = p
		end
	end
	for _, p in ipairs(targets) do
		task.spawn(function()
			local pos = predicted(p)
			if pos then throwKnife(knife, pos) end
		end)
		task.wait(0.05)
	end
	task.wait(0.6)
	if tick() - lastFallback < FALLBACK_COOLDOWN then return end
	for _, p in ipairs(targets) do
		if State.Aim and alive(p) and root(p) then
			lastFallback = tick()
			fallbackStab(knife, p)
			pause(0.8, 1.5)
			break
		end
	end
end

local function sheriffSafe()
	local me = root(LP)
	local mur
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and alive(p) and roleOf(p) == "Murderer"
			and me and root(p) and (root(p).Position - me.Position).Magnitude <= MAX_RANGE then
			mur = p break
		end
	end
	if not mur then return end
	local gun = equip("Gun")
	if not gun then return end
	local pos = predicted(mur)
	if pos then
		Cam.CFrame = CFrame.lookAt(Cam.CFrame.Position, pos)
		shootGun(gun, pos)
		pcall(function() gun:Activate() end)
	end
end

local function aimPartOf(p)
	local c = p.Character
	return c and (c:FindFirstChild(CONFIG.AimPart) or root(p))
end

local function lockTarget()
	local best, bd = nil, math.huge
	local me = roleOf(LP)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and alive(p) then
			local rl = roleOf(p)
			local ok = (me == "Sheriff" and rl == "Murderer") or me ~= "Sheriff"
			local part = aimPartOf(p)
			if ok and part then
				local sp, on = Cam:WorldToViewportPoint(part.Position)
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
		if State.Aim and CONFIG.AimMode == "Sempre" and inRound() and alive(LP) then
			local me = roleOf(LP)
			if me == "Murderer" then pcall(killAllSafe)
			elseif me == "Sheriff" then pcall(sheriffSafe) end
		end
		task.wait(0.35)
	end
end)

track(RunService.RenderStepped:Connect(function()
	if State.Lock then
		local t = lockTarget()
		local part = t and aimPartOf(t)
		if part then
			Cam.CFrame = Cam.CFrame:Lerp(CFrame.lookAt(Cam.CFrame.Position, part.Position), CONFIG.AimSpeed)
		end
	end
end))

------------------------------------------------------------------ AUTO BUY
local function getBalance()
	local ok, val = pcall(function()
		local g = LP.PlayerGui.MainGUI.Game.CoinBags.Container.Coin.CurrencyFrame.Icon.Coins
		return tonumber((g.Text:gsub("%D", "")))
	end)
	return ok and val or nil
end

task.spawn(function()
	while not dead do
		if State.Buy then
			local bal = getBalance()
			if bal and bal >= CONFIG.MinCoins then
				pcall(function() CONFIG.Remotes.Buy():InvokeServer(CONFIG.BoxName, "MysteryBox", "Coins") end)
			end
		end
		task.wait(CONFIG.BuyInterval)
	end
end)

------------------------------------------------------------------ EXTRAS: grab gun + bag reset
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

task.spawn(function()
	while not dead do
		task.wait(0.5)
		if State.Grab and alive(LP) and roleOf(LP) ~= "Murderer" and inRound() and not moving then
			local drop = workspace:FindFirstChild("GunDrop")
			local r = root(LP)
			if drop and r and not hasTool(LP, "Gun") then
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

local resumeFarm, resetContainer = false, nil
task.spawn(function()
	while not dead do
		task.wait(1)
		local c = getContainer()
		if resumeFarm then
			if c and c ~= resetContainer then
				resumeFarm = false
				State.Farm = true
				if refreshToggle then refreshToggle("Farm") end
			end
		elseif State.Reset and State.Farm and c and alive(LP) then
			if bagCount() >= CONFIG.BagMax then
				resumeFarm = true
				resetContainer = c
				State.Farm = false
				if refreshToggle then refreshToggle("Farm") end
				pcall(function()
					local h = hum(LP)
					if h then h.Health = 0 end
				end)
			end
		end
	end
end)

------------------------------------------------------------------ GUI (sidebar, arredondado)
local gui = Instance.new("ScreenGui")
gui.Name = "MM2Hub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or CoreGui

local THEMES = {
	{ name = "Roxo", accent = Color3.fromRGB(150, 100, 255) },
	{ name = "Azul",  accent = Color3.fromRGB(70, 150, 255) },
	{ name = "Verde", accent = Color3.fromRGB(70, 210, 130) },
	{ name = "Vermelho", accent = Color3.fromRGB(240, 80, 80) },
}
local themeIdx = 1

local BG, PANEL, PANEL2, STROKE, TEXT, SUBTEXT = Color3.fromRGB(10, 10, 13), Color3.fromRGB(17, 17, 21),
	Color3.fromRGB(24, 24, 29), Color3.fromRGB(40, 40, 48), Color3.fromRGB(240, 240, 245), Color3.fromRGB(135, 135, 148)
local ACCENT = THEMES[1].accent

local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 10) c.Parent = o end
local function border(o, col, t) local s = Instance.new("UIStroke") s.Color = col or STROKE s.Thickness = t or 1 s.Parent = o return s end

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(580, 380)
main.Position = UDim2.new(0.5, -290, 0.5, -190)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = gui
corner(main, 16)
border(main, STROKE, 1)

-- topo
local topbar = Instance.new("Frame")
topbar.Size = UDim2.new(1, 0, 0, 50)
topbar.BackgroundColor3 = PANEL
topbar.BorderSizePixel = 0
topbar.Parent = main
local topSep = Instance.new("Frame")
topSep.Size = UDim2.new(1, 0, 0, 1)
topSep.Position = UDim2.new(0, 0, 1, -1)
topSep.BackgroundColor3 = STROKE
topSep.BorderSizePixel = 0
topSep.Parent = topbar

local logoDot = Instance.new("Frame")
logoDot.Size = UDim2.fromOffset(10, 10)
logoDot.Position = UDim2.fromOffset(16, 20)
logoDot.BackgroundColor3 = ACCENT
logoDot.Parent = topbar
corner(logoDot, 5)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.fromOffset(220, 50)
titleLbl.Position = UDim2.fromOffset(34, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "MM2 HUB"
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 16
titleLbl.TextColor3 = TEXT
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = topbar

local statusPill = Instance.new("Frame")
statusPill.Size = UDim2.fromOffset(118, 28)
statusPill.Position = UDim2.new(1, -302, 0.5, -14)
statusPill.BackgroundColor3 = PANEL2
statusPill.Parent = topbar
corner(statusPill, 14)
border(statusPill, STROKE, 1)

local statusDot = Instance.new("Frame")
statusDot.Size = UDim2.fromOffset(8, 8)
statusDot.Position = UDim2.fromOffset(12, 10)
statusDot.BackgroundColor3 = Color3.fromRGB(90, 230, 130)
statusDot.Parent = statusPill
corner(statusDot, 4)

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -28, 1, 0)
statusLbl.Position = UDim2.fromOffset(26, 0)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "CONECTADO"
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11
statusLbl.TextColor3 = SUBTEXT
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Parent = statusPill

local function tbtn(txt, x, w)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w or 30, 30)
	b.Position = UDim2.new(1, x, 0.5, -15)
	b.BackgroundColor3 = PANEL2
	b.Text = txt
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = TEXT
	b.AutoButtonColor = true
	b.Parent = topbar
	corner(b, 8)
	border(b, STROKE, 1)
	return b
end
local themeBtn = tbtn("Tema", -100, 62)
local minus = tbtn("-", -32)

-- sidebar
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 160, 1, -50)
sidebar.Position = UDim2.fromOffset(0, 50)
sidebar.BackgroundColor3 = PANEL
sidebar.BorderSizePixel = 0
sidebar.Parent = main

local sideSep = Instance.new("Frame")
sideSep.Size = UDim2.new(0, 1, 1, 0)
sideSep.Position = UDim2.new(1, -1, 0, 0)
sideSep.BackgroundColor3 = STROKE
sideSep.BorderSizePixel = 0
sideSep.Parent = sidebar

local sidePad = Instance.new("UIPadding")
sidePad.PaddingTop = UDim.new(0, 10)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
sidePad.Parent = sidebar

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, 4)
sideList.Parent = sidebar

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -160, 1, -50)
content.Position = UDim2.fromOffset(160, 50)
content.BackgroundTransparency = 1
content.Parent = main

local pages, tabButtons, tabBars = {}, {}, {}
local TABS = {
	{ id = "ESP", label = "ESP", sub = "Ver através da parede." },
	{ id = "FARM", label = "Farm", sub = "Coleta automática de moedas." },
	{ id = "AIMBOT", label = "Aimbot", sub = "Mira, FOV e alvos." },
	{ id = "AUTOBUY", label = "Auto Buy", sub = "Compra automática de caixas." },
	{ id = "EXTRAS", label = "Extras", sub = "Funções extras e debug." },
}

local function makePage(tab)
	local p = Instance.new("ScrollingFrame")
	p.Name = tab.id
	p.Size = UDim2.new(1, -32, 1, -24)
	p.Position = UDim2.fromOffset(16, 16)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ScrollBarThickness = 3
	p.ScrollBarImageColor3 = ACCENT
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.CanvasSize = UDim2.new()
	p.Visible = false
	p.Parent = content

	local head = Instance.new("TextLabel")
	head.Size = UDim2.new(1, 0, 0, 24)
	head.BackgroundTransparency = 1
	head.Text = tab.label
	head.Font = Enum.Font.GothamBold
	head.TextSize = 20
	head.TextColor3 = TEXT
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.LayoutOrder = -2
	head.Parent = p

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, 0, 0, 18)
	sub.BackgroundTransparency = 1
	sub.Text = tab.sub
	sub.Font = Enum.Font.Gotham
	sub.TextSize = 12
	sub.TextColor3 = SUBTEXT
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.LayoutOrder = -1
	sub.Parent = p

	local sep = Instance.new("Frame")
	sep.Size = UDim2.new(1, 0, 0, 1)
	sep.BackgroundColor3 = STROKE
	sep.BorderSizePixel = 0
	sep.LayoutOrder = 0
	sep.Parent = p

	local l = Instance.new("UIListLayout") l.Padding = UDim.new(0, 10) l.Parent = p
	pages[tab.id] = p
	return p
end

for _, t in ipairs(TABS) do makePage(t) end

local function selectTab(id)
	for n, p in pairs(pages) do p.Visible = (n == id) end
	for n, b in pairs(tabButtons) do
		local on = (n == id)
		b.BackgroundColor3 = on and PANEL2 or PANEL
		b.TextColor3 = on and TEXT or SUBTEXT
		if tabBars[n] then tabBars[n].BackgroundTransparency = on and 0 or 1 end
	end
end

for _, t in ipairs(TABS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 42)
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Text = "    " .. t.label
	b.TextColor3 = SUBTEXT
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.AutoButtonColor = false
	b.Parent = sidebar
	corner(b, 8)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(3, 22)
	bar.Position = UDim2.fromOffset(4, 10)
	bar.BackgroundColor3 = ACCENT
	bar.BackgroundTransparency = 1
	bar.Parent = b
	corner(bar, 2)
	tabBars[t.id] = bar

	tabButtons[t.id] = b
	b.MouseButton1Click:Connect(function() selectTab(t.id) end)
end
selectTab("ESP")

------------------------------------------------------------------ CONTROLES
local toggleButtons = {}

local function row(page, label)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 0, 46)
	f.BackgroundColor3 = PANEL2
	f.Parent = pages[page]
	corner(f, 10)
	border(f, STROKE, 1)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -130, 1, 0)
	l.Position = UDim2.fromOffset(14, 0)
	l.BackgroundTransparency = 1
	l.Text = label
	l.Font = Enum.Font.Gotham
	l.TextSize = 13
	l.TextColor3 = TEXT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = f
	return f
end

local function switch(page, label, key)
	local f = row(page, label)
	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromOffset(46, 26)
	pill.Position = UDim2.new(1, -60, 0.5, -13)
	pill.BackgroundColor3 = PANEL
	pill.Parent = f
	corner(pill, 13)
	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(20, 20)
	knob.Position = UDim2.fromOffset(3, 3)
	knob.BackgroundColor3 = SUBTEXT
	knob.Parent = pill
	corner(knob, 10)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 1, 0)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.Parent = pill

	local function paint()
		TweenService:Create(pill, TweenInfo.new(0.15), { BackgroundColor3 = State[key] and ACCENT or PANEL }):Play()
		TweenService:Create(knob, TweenInfo.new(0.15), {
			Position = State[key] and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3),
			BackgroundColor3 = State[key] and Color3.new(1, 1, 1) or SUBTEXT,
		}):Play()
	end
	paint()
	toggleButtons[key] = paint
	btn.MouseButton1Click:Connect(function()
		State[key] = not State[key]
		if key == "ESP" and not State.ESP then clearESP() end
		paint()
	end)
end

function refreshToggle(key)
	if toggleButtons[key] then toggleButtons[key]() end
end

local function dropdown(page, label, options, getVal, setVal)
	local f = row(page, label)
	local idx = 1
	for i, v in ipairs(options) do if v == getVal() then idx = i end end
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(114, 32)
	btn.Position = UDim2.new(1, -126, 0.5, -16)
	btn.BackgroundColor3 = PANEL
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.TextColor3 = TEXT
	btn.Text = options[idx]
	btn.AutoButtonColor = true
	btn.Parent = f
	corner(btn, 8)
	border(btn, STROKE, 1)
	btn.MouseButton1Click:Connect(function()
		idx = idx % #options + 1
		setVal(options[idx])
		btn.Text = options[idx]
	end)
end

local function slider(page, label, min, max, getVal, setVal, note)
	local f = row(page, label)
	f.Size = UDim2.new(1, 0, 0, 46)
	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.fromOffset(60, 46)
	valLbl.Position = UDim2.new(1, -72, 0, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 13
	valLbl.TextColor3 = TEXT
	valLbl.Text = string.format("%.2f", getVal())
	valLbl.Parent = f

	local track_ = Instance.new("Frame")
	track_.Size = UDim2.new(1, -94, 0, 6)
	track_.Position = UDim2.new(0, 14, 1, -14)
	track_.BackgroundColor3 = PANEL
	track_.Parent = f
	corner(track_, 3)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = ACCENT
	fill.Parent = track_
	corner(fill, 3)

	local knob = Instance.new("TextButton")
	knob.Size = UDim2.fromOffset(16, 16)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.Text = ""
	knob.Parent = track_
	corner(knob, 8)

	local function setFromAlpha(a)
		a = math.clamp(a, 0, 1)
		local v = min + (max - min) * a
		setVal(v)
		valLbl.Text = string.format("%.2f", v)
		fill.Size = UDim2.new(a, 0, 1, 0)
		knob.Position = UDim2.new(a, -8, 0.5, -8)
	end
	setFromAlpha((getVal() - min) / (max - min))

	local dragging = false
	knob.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true end
	end)
	track(UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local a = (i.Position.X - track_.AbsolutePosition.X) / track_.AbsoluteSize.X
			setFromAlpha(a)
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end))

	if note then
		local n = Instance.new("TextLabel")
		n.Size = UDim2.new(1, 0, 0, 28)
		n.BackgroundTransparency = 1
		n.Text = note
		n.Font = Enum.Font.Gotham
		n.TextSize = 11
		n.TextColor3 = SUBTEXT
		n.TextWrapped = true
		n.TextXAlignment = Enum.TextXAlignment.Left
		n.Parent = pages[page]
	end
end

------------------------------------------------------------------ MONTAGEM DAS ABAS
switch("ESP", "ESP (xerife azul / assassino vermelho / inocente verde)", "ESP")

switch("FARM", "Auto coletar moedas (rápido, sem voo quebrado)", "Farm")

switch("AIMBOT", "Ativar aimbot", "Aim")
switch("AIMBOT", "Travar câmera no alvo", "Lock")
dropdown("AIMBOT", "Mirar em", { "Head", "HumanoidRootPart" },
	function() return CONFIG.AimPart end, function(v) CONFIG.AimPart = v end)
dropdown("AIMBOT", "Ativação", { "Sempre", "Manual" },
	function() return CONFIG.AimMode end, function(v) CONFIG.AimMode = v end)
slider("AIMBOT", "Velocidade da câmera", 0.05, 1,
	function() return CONFIG.AimSpeed end, function(v) CONFIG.AimSpeed = v end,
	"Menor = câmera mais suave. 1.00 = trava na hora. Afeta só o travar câmera.")

switch("AUTOBUY", "Comprar caixas ao bater a meta", "Buy")
do
	local f = row("AUTOBUY", "Meta mínima de moedas")
	local box = Instance.new("TextBox")
	box.Size = UDim2.fromOffset(94, 32)
	box.Position = UDim2.new(1, -108, 0.5, -16)
	box.BackgroundColor3 = PANEL
	box.Font = Enum.Font.Gotham
	box.TextSize = 13
	box.TextColor3 = TEXT
	box.Text = tostring(CONFIG.MinCoins)
	box.ClearTextOnFocus = false
	box.Parent = f
	corner(box, 8)
	border(box, STROKE, 1)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then CONFIG.MinCoins = n else box.Text = tostring(CONFIG.MinCoins) end
	end)
end

switch("EXTRAS", "Pegar arma caída (auto)", "Grab")
switch("EXTRAS", "Resetar quando o saco encher", "Reset")
do
	local f = row("EXTRAS", "Saco cheio em (moedas)")
	local box = Instance.new("TextBox")
	box.Size = UDim2.fromOffset(94, 32)
	box.Position = UDim2.new(1, -108, 0.5, -16)
	box.BackgroundColor3 = PANEL
	box.Font = Enum.Font.Gotham
	box.TextSize = 13
	box.TextColor3 = TEXT
	box.Text = tostring(CONFIG.BagMax)
	box.ClearTextOnFocus = false
	box.Parent = f
	corner(box, 8)
	border(box, STROKE, 1)
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then CONFIG.BagMax = n else box.Text = tostring(CONFIG.BagMax) end
	end)
end

do
	local f = row("EXTRAS", "Copiar remotes (debug)")
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(114, 32)
	btn.Position = UDim2.new(1, -126, 0.5, -16)
	btn.BackgroundColor3 = PANEL
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.TextColor3 = TEXT
	btn.Text = "Copiar"
	btn.Parent = f
	corner(btn, 8)
	border(btn, STROKE, 1)
	btn.MouseButton1Click:Connect(function()
		local out = {}
		local bp = LP:FindFirstChildOfClass("Backpack")
		for _, holder in ipairs({ LP.Character, bp }) do
			if holder then
				for _, tool in ipairs(holder:GetChildren()) do
					if tool:IsA("Tool") then
						out[#out + 1] = "TOOL " .. tool.Name
						for _, v in ipairs(tool:GetDescendants()) do
							if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
								out[#out + 1] = v:GetFullName() .. " [" .. v.ClassName .. "]"
							end
						end
					end
				end
			end
		end
		local txt = table.concat(out, "\n")
		if setclipboard then setclipboard(txt) end
		btn.Text = #out > 0 and "Copiado!" or "Vazio"
		task.delay(2, function() btn.Text = "Copiar" end)
	end)
end

------------------------------------------------------------------ TEMA
local function applyTheme()
	ACCENT = THEMES[themeIdx].accent
	logoDot.BackgroundColor3 = ACCENT
	stroke.Color = ACCENT
	for _, bar in pairs(tabBars) do bar.BackgroundColor3 = ACCENT end
	for key in pairs(toggleButtons) do refreshToggle(key) end
end
themeBtn.MouseButton1Click:Connect(function()
	themeIdx = themeIdx % #THEMES + 1
	applyTheme()
end)

-- arrastar pelo topo
do
	local drag, off
	topbar.InputBegan:Connect(function(i)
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

------------------------------------------------------------------ ÍCONE MINIMIZADO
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

minus.MouseButton1Click:Connect(function()
	icon.Position = UDim2.new(1, -80, 1, -140)
	main.Visible = false
	icon.Visible = true
end)

do
	local drag2, off2, moved = false, nil, false
	icon.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			drag2, off2, moved = true, Vector2.new(i.Position.X, i.Position.Y) - icon.AbsolutePosition, false
		end
	end)
	track(UIS.InputChanged:Connect(function(i)
		if drag2 and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			moved = true
			icon.Position = UDim2.fromOffset(i.Position.X - off2.X, i.Position.Y - off2.Y)
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			if drag2 and not moved then
				icon.Visible = false
				main.Visible = true
			end
			drag2 = false
		end
	end))
end

------------------------------------------------------------------ UNLOAD
getgenv().MM2_UNLOAD = function()
	dead = true
	for k in pairs(State) do State[k] = false end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	clearESP()
	gui:Destroy()
end

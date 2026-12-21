--// MM2 Hub v3 | auto farm (sem bug de lançamento), ESP, aimbot, auto buy, extras, painel com sidebar

if getgenv().MM2_UNLOAD then pcall(getgenv().MM2_UNLOAD) end

local CONFIG = {
	ImageURL = "",
	ImageId  = "rbxassetid://0",
	FarmSpeed = 22,
	MinCoins  = 500,
	BoxName   = "MysteryBox",
	BuyInterval = 4,
	BagMax = 40,
	AimPart = "Head",       -- "Head" ou "HumanoidRootPart"
	AimMode = "Sempre",     -- "Sempre" ou "Manual"
	AimSpeed = 0.35,        -- 0.05 (suave) a 1.0 (trava na hora)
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

------------------------------------------------------------------ AUTO FARM (sem tween, sem lançamento)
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
	while not dead do
		local c = getContainer()
		if c ~= lastContainer then
			lastContainer = c
			for k in pairs(used) do used[k] = nil end
		end

		if State.Farm and alive(LP) and not moving then
			local h = hum(LP)
			if h then h.PlatformStand = true end

			local r = root(LP)
			if r then
				local coin = nearestCoin(r.Position)
				if coin then
					local safety = 0
					while coin.Parent and State.Farm and not used[coin] and safety < 600 do
						local r2 = root(LP)
						if not r2 then break end
						local dir = coin.Position - r2.Position
						local dist = dir.Magnitude
						if dist < 2.5 then
							used[coin] = true
							break
						end
						local step = math.min(CONFIG.FarmSpeed * 0.03, dist)
						r2.CFrame = CFrame.new(r2.Position + dir.Unit * step)
						r2.AssemblyLinearVelocity = Vector3.zero
						r2.AssemblyAngularVelocity = Vector3.zero
						safety += 1
						task.wait(0.03)
					end
				else
					task.wait(0.5)
				end
			end

			if h then h.PlatformStand = false end
		else
			task.wait(0.3)
		end
		task.wait()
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

------------------------------------------------------------------ AIMBOT (ataque + fallback seguro)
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

------------------------------------------------------------------ GUI (sidebar style)
local gui = Instance.new("ScreenGui")
gui.Name = "MM2Hub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or CoreGui

local THEMES = {
	{ name = "Roxo", accent = Color3.fromRGB(130, 90, 240) },
	{ name = "Azul",  accent = Color3.fromRGB(60, 140, 255) },
	{ name = "Verde", accent = Color3.fromRGB(60, 200, 120) },
	{ name = "Vermelho", accent = Color3.fromRGB(230, 70, 70) },
}
local themeIdx = 1

local BG, PANEL, PANEL2, TEXT, SUBTEXT = Color3.fromRGB(16, 16, 20), Color3.fromRGB(24, 24, 30),
	Color3.fromRGB(32, 32, 40), Color3.fromRGB(235, 235, 240), Color3.fromRGB(150, 150, 160)
local ACCENT = THEMES[1].accent

local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 8) c.Parent = o end

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(560, 360)
main.Position = UDim2.new(0.5, -280, 0.5, -180)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 12)

-- topo
local topbar = Instance.new("Frame")
topbar.Size = UDim2.new(1, 0, 0, 46)
topbar.BackgroundColor3 = PANEL
topbar.BorderSizePixel = 0
topbar.Parent = main
corner(topbar, 12)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.fromOffset(220, 46)
titleLbl.Position = UDim2.fromOffset(14, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "MM2 HUB"
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 16
titleLbl.TextColor3 = TEXT
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = topbar

local statusDot = Instance.new("Frame")
statusDot.Size = UDim2.fromOffset(8, 8)
statusDot.Position = UDim2.new(1, -168, 0.5, -4)
statusDot.BackgroundColor3 = Color3.fromRGB(90, 230, 130)
statusDot.Parent = topbar
corner(statusDot, 4)

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.fromOffset(130, 46)
statusLbl.Position = UDim2.new(1, -154, 0, 0)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "CONECTADO"
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11
statusLbl.TextColor3 = SUBTEXT
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Parent = topbar

local function tbtn(txt, x, w)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w or 28, 26)
	b.Position = UDim2.new(1, x, 0.5, -13)
	b.BackgroundColor3 = PANEL2
	b.Text = txt
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = TEXT
	b.AutoButtonColor = true
	b.Parent = topbar
	corner(b, 6)
	return b
end
local themeBtn = tbtn("Tema", -94, 56)
local minus = tbtn("-", -30)

-- sidebar
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.fromOffset(150, 0)
sidebar.Position = UDim2.fromOffset(0, 46)
sidebar.AnchorPoint = Vector2.new(0, 0)
sidebar.Size = UDim2.new(0, 150, 1, -46)
sidebar.BackgroundColor3 = PANEL
sidebar.BorderSizePixel = 0
sidebar.Parent = main

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, 2)
sideList.Parent = sidebar

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -150, 1, -46)
content.Position = UDim2.fromOffset(150, 46)
content.BackgroundTransparency = 1
content.Parent = main

local pages, tabButtons = {}, {}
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
	p.Size = UDim2.new(1, -28, 1, -28)
	p.Position = UDim2.fromOffset(14, 14)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ScrollBarThickness = 3
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.CanvasSize = UDim2.new()
	p.Visible = false
	p.Parent = content

	local head = Instance.new("TextLabel")
	head.Size = UDim2.new(1, 0, 0, 22)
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
	sep.BackgroundColor3 = PANEL2
	sep.BorderSizePixel = 0
	sep.LayoutOrder = 0
	sep.Parent = p

	local l = Instance.new("UIListLayout") l.Padding = UDim.new(0, 8) l.Parent = p
	pages[tab.id] = p
	return p
end

for _, t in ipairs(TABS) do makePage(t) end

local function selectTab(id)
	for n, p in pairs(pages) do p.Visible = (n == id) end
	for n, b in pairs(tabButtons) do
		b.BackgroundColor3 = (n == id) and PANEL2 or PANEL
		b.TextColor3 = (n == id) and TEXT or SUBTEXT
	end
end

for _, t in ipairs(TABS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 40)
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Text = "   " .. t.label
	b.TextColor3 = SUBTEXT
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.AutoButtonColor = false
	b.Parent = sidebar
	tabButtons[t.id] = b
	b.MouseButton1Click:Connect(function() selectTab(t.id) end)
end
selectTab("ESP")

------------------------------------------------------------------ CONTROLES (row + switch + dropdown + slider)
local toggleButtons = {}

local function row(page, label)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 0, 44)
	f.BackgroundColor3 = PANEL2
	f.Parent = pages[page]
	corner(f, 8)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -120, 1, 0)
	l.Position = UDim2.fromOffset(12, 0)
	l.BackgroundTransparency = 1
	l.Text = label
	l.Font = Enum.Font.Gotham
	l.TextSize = 13
	l.TextColor3 = TEXT




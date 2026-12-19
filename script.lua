--// MM2 Hub v2 | auto farm, ESP, aimbot, auto buy, extras, painel com abas

if getgenv().MM2_UNLOAD then pcall(getgenv().MM2_UNLOAD) end

local CONFIG = {
	ImageURL = "https://raw.githubusercontent.com/adawongnamoracmg-stack/Mm2/main/Screenshot_20261219-135452.png",
	ImageId  = "rbxassetid://0",
	FarmSpeed = 22,
	MinCoins  = 500,
	BoxName   = "MysteryBox",
	BuyInterval = 4,
	BagMax = 40,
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

local function alive(p)
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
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
		if State.Farm and not moving then
			local r = root(LP)
			if r then r.AssemblyLinearVelocity = Vector3.zero end
		end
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
			local r = root(LP)
			if r then
				local coin, dist = nearestCoin(r.Position)
				if coin then
					local t = math.max(dist / CONFIG.FarmSpeed, 0.05)
					local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.new(coin.Position) })
					tw:Play()
					local start = tick()
					while tw.PlaybackState == Enum.PlaybackState.Playing and State.Farm and not moving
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

------------------------------------------------------------------ SHARED MOVE HELPERS
local function tweenTo(cf, speed)
	local r = root(LP)
	if not r then return end
	local dist = (r.Position - cf.Position).Magnitude
	local t = math.max(dist / (speed or 90), 0.12)
	local tw = TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = cf })
	tw:Play()
	tw.Completed:Wait()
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
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if tool and hum then hum:EquipTool(tool) end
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

------------------------------------------------------------------ AIMBOT (safe fallback)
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
	local knife = equip("Knife")
	if not knife then return end
	local targets = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and alive(p) and playing(p) and root(p) then targets[#targets + 1] = p end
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
	local mur
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and alive(p) and roleOf(p) == "Murderer" then mur = p break end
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
	task.wait(0.6)
	if tick() - lastFallback < FALLBACK_COOLDOWN then return end
	if alive(mur) and root(mur) and root(LP) then
		lastFallback = tick()
		local back = root(LP).CFrame
		moving = true
		pcall(function()
			tweenTo(root(mur).CFrame * CFrame.new(0, 0, 35), 90)
			local p2 = predicted(mur)
			if p2 then
				Cam.CFrame = CFrame.lookAt(Cam.CFrame.Position, p2)
				shootGun(gun, p2)
				pcall(function() gun:Activate() end)
			end
			task.wait(0.2)
			tweenTo(back, 90)
		end)
		moving = false
		pause(0.8, 1.5)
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
		if State.Aim and inRound() and alive(LP) then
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
		local pos = t and predicted(t)
		if pos then Cam.CFrame = Cam.CFrame:Lerp(CFrame.lookAt(Cam.CFrame.Position, pos), 0.35) end
	end
end))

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
					local h = LP.Character:FindFirstChildOfClass("Humanoid")
					if h then h.Health = 0 end
				end)
			end
		end
	end
end)

------------------------------------------------------------------ GUI
local gui = Instance.new("ScreenGui")
gui.Name = "MM2Hub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = (gethui and gethui()) or CoreGui

local BG, PANEL, ACCENT, TEXT, SUBTEXT = Color3.fromRGB(18, 18, 22), Color3.fromRGB(28, 28, 34),
	Color3.fromRGB(110, 70, 220), Color3.fromRGB(235, 235, 240), Color3.fromRGB(150, 150, 160)

local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 8) c.Parent = o end

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(300, 380)
main.Position = UDim2.new(0.5, -150, 0.5, -190)
main.BackgroundColor3 = BG
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 10)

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

-- barra de abas
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -16, 0, 28)
tabBar.Position = UDim2.fromOffset(8, 42)
tabBar.BackgroundTransparency = 1
tabBar.Parent = main
local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 4)
tabLayout.Parent = tabBar

-- área de conteúdo (uma página por aba)
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -16, 1, -78)
content.Position = UDim2.fromOffset(8, 74)
content.BackgroundTransparency = 1
content.Parent = main

local pages = {}
local tabButtons = {}
local TABS = { "ESP", "FARM", "AIMBOT", "AUTO BUY", "EXTRAS" }

local function makePage(name)
	local p = Instance.new("ScrollingFrame")
	p.Name = name
	p.Size = UDim2.new(1, 0, 1, 0)
	p.BackgroundTransparency = 1
	p.BorderSizePixel = 0
	p.ScrollBarThickness = 3
	p.AutomaticCanvasSize = Enum.AutomaticSize.Y
	p.CanvasSize = UDim2.new()
	p.Visible = false
	p.Parent = content
	local l = Instance.new("UIListLayout") l.Padding = UDim.new(0, 6) l.Parent = p
	pages[name] = p
	return p
end

for _, name in ipairs(TABS) do makePage(name) end

local function selectTab(name)
	for n, p in pairs(pages) do p.Visible = (n == name) end
	for n, b in pairs(tabButtons) do
		b.BackgroundColor3 = (n == name) and ACCENT or PANEL
		b.TextColor3 = (n == name) and TEXT or SUBTEXT
	end
end

for _, name in ipairs(TABS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1 / #TABS, -3, 1, 0)
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Text = name
	b.TextColor3 = SUBTEXT
	b.AutoButtonColor = false
	b.Parent = tabBar
	corner(b, 6)
	tabButtons[name] = b
	b.MouseButton1Click:Connect(function() selectTab(name) end)
end
selectTab("ESP")

local toggleButtons = {}

local function toggle(page, txt, key)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 32)
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.Gotham
	b.TextSize = 13
	b.TextColor3 = TEXT
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.AutoButtonColor = false
	b.Parent = pages[page]
	corner(b, 6)
	local pad = Instance.new("UIPadding") pad.PaddingLeft = UDim.new(0, 10) pad.Parent = b
	local function paint()
		b.Text = txt .. "   [" .. (State[key] and "ON" or "OFF") .. "]"
		b.BackgroundColor3 = State[key] and ACCENT or PANEL
	end
	paint()
	toggleButtons[key] = paint
	b.MouseButton1Click:Connect(function()
		State[key] = not State[key]
		if key == "ESP" and not State.ESP then clearESP() end
		paint()
	end)
end

function refreshToggle(key)
	if toggleButtons[key] then toggleButtons[key]() end
end

toggle("ESP", "ESP (xerife azul / assassino vermelho / inocente verde)", "ESP")
toggle("FARM", "Auto coletar moedas (voa + atravessa paredes)", "Farm")
toggle("AIMBOT", "Auto kill (assassino e xerife)", "Aim")
toggle("AIMBOT", "Travar câmera no alvo", "Lock")
toggle("AUTO BUY", "Comprar caixas ao bater a meta", "Buy")
toggle("EXTRAS", "Pegar arma caída (auto)", "Grab")
toggle("EXTRAS", "Resetar quando o saco encher", "Reset")

local box = Instance.new("TextBox")
box.Size = UDim2.new(1, 0, 0, 32)
box.BackgroundColor3 = PANEL
box.Font = Enum.Font.Gotham
box.TextSize = 13
box.TextColor3 = TEXT
box.PlaceholderText = "Meta mínima de moedas"
box.Text = tostring(CONFIG.MinCoins)
box.ClearTextOnFocus = false
box.Parent = pages["AUTO BUY"]
corner(box, 6)
box.FocusLost:Connect(function()
	local n = tonumber(box.Text)
	if n then CONFIG.MinCoins = n else box.Text = tostring(CONFIG.MinCoins) end
end)

local bagBox = Instance.new("TextBox")
bagBox.Size = UDim2.new(1, 0, 0, 32)
bagBox.BackgroundColor3 = PANEL
bagBox.Font = Enum.Font.Gotham
bagBox.TextSize = 13
bagBox.TextColor3 = TEXT
bagBox.PlaceholderText = "Saco cheio em (moedas)"
bagBox.Text = tostring(CONFIG.BagMax)
bagBox.ClearTextOnFocus = false
bagBox.Parent = pages["EXTRAS"]
corner(bagBox, 6)
bagBox.FocusLost:Connect(function()
	local n = tonumber(bagBox.Text)
	if n then CONFIG.BagMax = n else bagBox.Text = tostring(CONFIG.BagMax) end
end)

local dbg = Instance.new("TextButton")
dbg.Size = UDim2.new(1, 0, 0, 32)
dbg.BackgroundColor3 = PANEL
dbg.Font = Enum.Font.Gotham
dbg.TextSize = 13
dbg.TextColor3 = TEXT
dbg.Text = "Copiar remotes (debug)"
dbg.Parent = pages["EXTRAS"]
corner(dbg, 6)
dbg.MouseButton1Click:Connect(function()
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
	dbg.Text = #out > 0 and "Copiado! Cole pro Claude" or "Nenhuma ferramenta"
	task.delay(2, function() dbg.Text = "Copiar remotes (debug)" end)
end)

-- arrastar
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

-- ícone (miniatura) — 1 clique minimiza, 1 clique no ícone reabre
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
	icon.Position = main.Position
	main.Visible = false
	icon.Visible = true
end)
plus.MouseButton1Click:Connect(function() end)
icon.MouseButton1Click:Connect(function()
	icon.Visible = false
	main.Visible = true
end)

------------------------------------------------------------------ UNLOAD
getgenv().MM2_UNLOAD = function()
	dead = true
	for k in pairs(State) do State[k] = false end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	clearESP()
	gui:Destroy()
end
------------------------------------------------------------------ SAFETY: ALCANCE E QUEDA
local MAX_RANGE = 180

local function safeTween(cf, speed)
	local before = root(LP)
	if not before then return false end
	local startY = before.Position.Y
	tweenTo(cf, speed)
	local after = root(LP)
	if not after or after.Position.Y < startY - 40 then
		if after then after.CFrame = before.CFrame end
		return false
	end
	return true
end

local origTweenTo = tweenTo
tweenTo = function(cf, speed)
	local r = root(LP)
	if r and (r.Position - cf.Position).Magnitude > MAX_RANGE then return end
	origTweenTo(cf, speed)
end

local origKillAllSafe = killAllSafe
killAllSafe = function()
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

local origSheriffSafe = sheriffSafe
sheriffSafe = function()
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

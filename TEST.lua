-- Kenjit Tidur Hub | Warung Madura Tycoon (Rayfield Gen2)
-- Instagram: keenjittt
-- Semuanya buatan AI. Jika ada kesalahan atau bug, mohon dimaafkan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TeleportService = game:GetService("TeleportService")
local PathfindingService = game:GetService("PathfindingService")

local HUB_NAME = "Kenjit Tidur Hub"
local FOLDER = "KenjitTidurHub"
local MAIN_FILE = FOLDER .. "/main.luau"

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local LocalPlayer = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared", 30)
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
if not Shared or not Remotes then
	warn("[" .. HUB_NAME .. "] Game ini bukan Warung Madura Tycoon, script dihentikan.")
	return
end

local Config = require(Shared:WaitForChild("Config", 30)) :: any
local PlayerAction = Remotes:WaitForChild("PlayerAction", 30) :: RemoteEvent
local ShopAction = Remotes:WaitForChild("ShopAction", 30) :: RemoteEvent
local RequestUpgrade = Remotes:WaitForChild("RequestUpgrade", 30) :: RemoteEvent
local MalingCut = Remotes:FindFirstChild("MalingCut") :: RemoteEvent?
local NotifyRemote = Remotes:FindFirstChild("Notify") :: RemoteEvent?
local JuraganAction = Remotes:WaitForChild("JuraganAction", 30) :: RemoteEvent
local JuraganEvent = Remotes:FindFirstChild("JuraganEvent") :: RemoteEvent?
local KosAction = Remotes:WaitForChild("KosAction", 30) :: RemoteEvent
local GemExchange = Remotes:FindFirstChild("GemExchange") :: RemoteFunction?
local CabangAction = Remotes:FindFirstChild("CabangAction") :: RemoteFunction?

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))() :: any

-- ===================== SIKLUS HIDUP =====================
-- Kunci genv sama dengan script lama supaya versi lama otomatis ditutup.

local genv = getgenv() :: any
if genv.__warung_hub_cleanup then
	pcall(genv.__warung_hub_cleanup)
	genv.__warung_hub_cleanup = nil
end

local runToken = HttpService:GenerateGUID(false)
genv.__warung_hub_token = runToken

local connections: { any } = {}
local cleanups: { () -> () } = {}

local function connect(signal: any, fn: any)
	local conn = signal:Connect(fn)
	table.insert(connections, conn)
	return conn
end

local function isAlive(): boolean
	return genv.__warung_hub_token == runToken
end

genv.__warung_hub_cleanup = function()
	if genv.__warung_hub_token == runToken then
		genv.__warung_hub_token = nil
	end
	for _, conn in connections do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(connections)
	for _, fn in cleanups do
		pcall(fn)
	end
	table.clear(cleanups)
end

-- ===================== PENGATURAN =====================

local DEFAULTS = {
	master = true,

	-- pelayanan
	autoServe = false,
	autoRushCashier = true,
	autoSpecial = true,
	takeDelay = 2,
	giveDelay = 2,
	frontDistance = 4,
	walkMode = false,

	-- masak
	autoTea = false,
	autoLemon = false,
	autoSusu = false,
	autoSate = false,
	autoJahe = false,
	autoKalkun = false,
	trayTarget = 3,

	-- stok
	autoBuyBox = true,
	autoCarryRestock = true,
	restockThreshold = 8,
	selectedProducts = {},
	autoBuySupply = true,
	supplyTarget = 20,

	-- progres
	reserveCoins = 0,
	autoUpgrade = false,
	autoHire = false,
	autoWorkerUp = false,
	autoWorkerOn = false,
	autoRecipe = false,
	autoKosUpgrade = false,
	useGems = false,
	autoExchange = false,
	exchangeKue = true,
	exchangeCoins = true,
	autoRebirth = false,

	-- kos dan kegiatan
	autoRent = false,
	rentOnlyFull = true,
	autoKosFix = false,
	kosPatrolMinutes = 8,
	autoSleep = false,
	autoCat = false,
	autoAddress = false,
	autoMaling = false,
	malingExpensive = false,
	malingCutDelay = 3.5,
	autoStreet = true,

	-- hadiah
	autoClaimDaily = true,
	autoClaimTasks = true,
	autoClaimQuests = true,
	autoClaimPass = true,
	autoClaimAdvent = true,
	autoClaimSocial = true,
	autoTreeTap = false,
	autoBakul = false,
	autoWish = false,

	-- afk
	antiAfk = true,
	autoRejoin = false,
	antiStuck = true,
	lowPower = false,
}

genv.__kenjit_cfg = genv.__kenjit_cfg or {}
local cfg = genv.__kenjit_cfg
for key, value in DEFAULTS do
	if cfg[key] == nil then
		cfg[key] = if typeof(value) == "table" then table.clone(value) else value
	end
end
cfg.itemMin = cfg.itemMin or {}
for _, item in Config.Items do
	if cfg.itemMin[item.id] == nil then
		cfg.itemMin[item.id] = 10
	end
end
if #cfg.selectedProducts == 0 then
	for _, prod in Config.Products do
		table.insert(cfg.selectedProducts, prod.id)
	end
end

-- ===================== ATRIBUT & UTILITAS =====================

local function numAttr(inst: Instance?, attr: string): number
	local v = inst and inst:GetAttribute(attr)
	return if typeof(v) == "number" then v else 0
end

local function strAttr(inst: Instance?, attr: string): string
	local v = inst and inst:GetAttribute(attr)
	return if typeof(v) == "string" then v else ""
end

local function boolAttr(inst: Instance?, attr: string): boolean
	return inst ~= nil and inst:GetAttribute(attr) == true
end

local function waitUntil(fn: () -> any, timeout: number): boolean
	local deadline = os.clock() + timeout
	while isAlive() do
		if fn() then
			return true
		end
		if os.clock() >= deadline then
			return false
		end
		task.wait(0.08)
	end
	return false
end

local function formatNumber(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local grouped = string.gsub(string.reverse(s), "(%d%d%d)", "%1.")
	return (string.gsub(string.reverse(grouped), "^%.", ""))
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d = seconds // 86400
	local h = seconds % 86400 // 3600
	local m = seconds % 3600 // 60
	if d > 0 then
		return string.format("%dh %dj %dm", d, h, m)
	end
	return string.format("%dj %dm %ds", h, m, seconds % 60)
end

-- ===================== LOG & STATISTIK =====================

local logConsole: any = nil
local stats = {
	startedAt = os.clock(),
	actions = 0,
	earned = 0,
	spent = 0,
	served = 0,
	servedByWorker = 0,
	feature = {} :: { [string]: { ok: number, fail: number, note: string } },
	log = {} :: { string },
}

genv.__kenjit_stats = stats

local function addLog(msg: string)
	table.insert(stats.log, string.format("%s %s", os.date("%H:%M:%S") :: string, msg))
	if #stats.log > 300 then
		table.remove(stats.log, 1)
	end
	if logConsole then
		pcall(function()
			logConsole:Append(string.format("[%s] %s", os.date("%H:%M:%S") :: string, msg))
		end)
	end
end

local function mark(feature: string, ok: boolean?, note: string)
	local f = stats.feature[feature]
	if not f then
		f = { ok = 0, fail = 0, note = "" }
		stats.feature[feature] = f
	end
	f.note = note
	if ok == true then
		f.ok += 1
		stats.actions += 1
		addLog(feature .. ": " .. note)
	elseif ok == false then
		f.fail += 1
		addLog(feature .. " GAGAL: " .. note)
	end
end

local lastCoins = numAttr(LocalPlayer, "Coins")
connect(LocalPlayer:GetAttributeChangedSignal("Coins"), function()
	local now = numAttr(LocalPlayer, "Coins")
	if now > lastCoins then
		stats.earned += now - lastCoins
	else
		stats.spent += lastCoins - now
	end
	lastCoins = now
end)

if NotifyRemote then
	connect(NotifyRemote.OnClientEvent, function(_, key, args)
		if typeof(key) == "string" and string.find(key, "toast.served", 1, true) == 1 then
			-- "by" hanya ada kalau yang melayani pekerja (kasir)
			if typeof(args) == "table" and args.by ~= nil then
				stats.servedByWorker += 1
			else
				stats.served += 1
			end
		end
	end)
end

-- Jeda bertingkat: aksi yang ditolak server tidak diulang terus saat AFK lama.
local gates: { [any]: { at: number, delay: number } } = setmetatable({}, { __mode = "k" }) :: any

local function gateReady(key: any): boolean
	local g = gates[key]
	return g == nil or os.clock() >= g.at
end

local function gateFail(key: any, first: number?)
	local g = gates[key]
	local delay = if g then math.min(g.delay * 2, 600) else (first or 5)
	gates[key] = { at = os.clock() + delay, delay = delay }
end

local function gateOk(key: any)
	gates[key] = nil
end

-- ===================== DUNIA GAME =====================

local prompts: { [ProximityPrompt]: boolean } = {}

local function register(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = true
	end
end

for i, inst in Workspace:GetDescendants() do
	register(inst)
	if i % 5000 == 0 then
		task.wait()
	end
end
connect(Workspace.DescendantAdded, register)
connect(Workspace.DescendantRemoving, function(inst)
	prompts[inst :: any] = nil
end)

local function getPlotsFolder(): Instance?
	local market = Workspace:FindFirstChild("Market")
	return market and market:FindFirstChild("Plots")
end

local function getPlot(): Instance?
	local name = strAttr(LocalPlayer, "PlotName")
	local plots = getPlotsFolder()
	return if name ~= "" and plots then plots:FindFirstChild(name) else nil
end

local function getStations(): Instance?
	local plot = getPlot()
	local stall = plot and plot:FindFirstChild("Stall")
	return stall and stall:FindFirstChild("Stations")
end

local function isOwner(): boolean
	return strAttr(LocalPlayer, "StallRole") == "owner"
end

local function getCharacter(): (BasePart?, Humanoid?)
	local char = LocalPlayer.Character
	if not char then
		return nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil, nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?, hum
end

local function isOtherPlot(inst: Instance): boolean
	local plots = getPlotsFolder()
	if not plots or not inst:IsDescendantOf(plots) then
		return false
	end
	local plot = getPlot()
	return plot == nil or not inst:IsDescendantOf(plot)
end

local function getPromptPart(prompt: ProximityPrompt): BasePart?
	local parent = prompt.Parent
	if parent and parent:IsA("BasePart") then
		return parent
	end
	if parent and parent:IsA("Attachment") and parent.Parent and parent.Parent:IsA("BasePart") then
		return parent.Parent
	end
	local model = prompt:FindFirstAncestorWhichIsA("Model")
	return model and (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)) or nil
end

local function findByName(name: string): ProximityPrompt?
	for prompt in prompts do
		if prompt.Name == name and prompt.Parent then
			return prompt
		end
	end
	return nil
end

-- ===================== GERAK & INTERAKSI =====================

local FLAT = Vector3.new(1, 0, 1)

local function flatUnit(v: Vector3): Vector3
	local flat = v * FLAT
	return if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
end

local function promptPos(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	if parent and parent:IsA("Attachment") then
		return parent.WorldPosition
	end
	local part = getPromptPart(prompt)
	return part and part.Position
end

local function promptRange(prompt: ProximityPrompt): number
	local range = math.max(prompt.MaxActivationDistance, numAttr(prompt, "BaseDistance"))
	return if range > 0 then range else 7
end

-- tinggi berdiri yang benar di atas lantai, supaya tidak jatuh atau tersangkut
local function onFloor(pos: Vector3): Vector3
	local hrp, hum = getCharacter()
	if not hrp or not hum then
		return pos
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { LocalPlayer.Character :: Instance }
	local hit = Workspace:Raycast(pos + Vector3.new(0, 1.5, 0), Vector3.new(0, -14, 0), params)
	if not hit then
		return pos
	end
	return Vector3.new(pos.X, hit.Position.Y + hum.HipHeight + hrp.Size.Y / 2 + 0.1, pos.Z)
end

local function walkTo(target: Vector3): boolean
	local hrp, hum = getCharacter()
	if not hrp or not hum then
		return false
	end
	local limit = (hrp.Position - target).Magnitude / math.max(hum.WalkSpeed, 8) * 2 + 5
	local deadline = os.clock() + math.min(limit, 60)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentCanJump = true })
	local ok = pcall(function()
		path:ComputeAsync(hrp.Position, target)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return false
	end
	for _, point in path:GetWaypoints() do
		if point.Action == Enum.PathWaypointAction.Jump then
			hum.Jump = true
		end
		hum:MoveTo(point.Position)
		local reached = waitUntil(function()
			local now = getCharacter()
			local flat = now and (now.Position - point.Position) * FLAT
			return flat == nil or flat.Magnitude < 2.5
		end, math.clamp(deadline - os.clock(), 0, 4))
		if not reached then
			return false
		end
	end
	return true
end

local streamPending = false

local function warmUpArea(pos: Vector3)
	if not Workspace.StreamingEnabled or streamPending then
		return
	end
	streamPending = true
	task.spawn(function()
		pcall(function()
			LocalPlayer:RequestStreamAroundAsync(pos, 4)
		end)
		streamPending = false
	end)
	-- Batas dari Roblox bisa terlewati. Antrean hanya menunggu sampai batasnya sendiri.
	waitUntil(function()
		return not streamPending
	end, 4)
end

local function goTo(pos: Vector3, lookAt: Vector3?): boolean
	local hrp, hum = getCharacter()
	if not hrp or not hum then
		return false
	end
	local distance = (hrp.Position - pos).Magnitude
	if cfg.walkMode and distance < 250 and walkTo(pos) then
		return true
	end
	if hum.Sit then
		hum.Sit = false
		task.wait(0.1)
	end
	if distance > 120 then
		warmUpArea(pos)
	end
	if not isAlive() or getCharacter() ~= hrp then
		return false
	end
	local aim = lookAt and Vector3.new(lookAt.X, pos.Y, lookAt.Z)
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = if aim and (aim - pos).Magnitude > 0.1 then CFrame.lookAt(pos, aim) else CFrame.new(pos)
	task.wait(0.35)
	return true
end

local function goNear(prompt: ProximityPrompt, offset: Vector3?): boolean
	local hrp = getCharacter()
	local at = promptPos(prompt)
	if not hrp or not at then
		return false
	end
	local reach = promptRange(prompt)
	if (hrp.Position - at).Magnitude <= reach - 2.5 then
		return true
	end
	local pos: Vector3
	local plot = getPlot()
	local stall = plot and plot:FindFirstChild("Stall")
	if offset then
		pos = at + offset
	elseif stall and stall:IsA("Model") and prompt:IsDescendantOf(stall) then
		-- sisi dalam warung, sejajar dengan titik spawn pemilik
		local spawnPart = (plot :: Instance):FindFirstChild("OwnerSpawn")
		local y = if spawnPart and spawnPart:IsA("BasePart") then spawnPart.Position.Y else at.Y
		pos = at + flatUnit(stall:GetPivot().Position - at) * 3
		pos = Vector3.new(pos.X, y, pos.Z)
	else
		local part = getPromptPart(prompt)
		local look = if part and part.Name == "PromptAt" then part.CFrame.LookVector else hrp.Position - at
		pos = onFloor(at + flatUnit(look) * 2.5)
		if (pos - at).Magnitude > reach - 1 then
			pos = at + flatUnit(look) * 2.5
		end
	end
	return goTo(pos, at)
end

-- still() diperiksa tepat sebelum menekan, karena pekerja bisa lebih dulu menyelesaikannya.
local function firePrompt(prompt: ProximityPrompt?, delay: number?, offset: Vector3?, still: (() -> boolean)?): boolean
	if not prompt or not prompt.Enabled or not prompt.Parent or not goNear(prompt, offset) then
		return false
	end
	local pause = delay or 0
	if pause >= 1 then
		pause = math.max(pause, prompt.HoldDuration) -- kategori aman: tombol tahan tetap ditunggu penuh
	end
	if pause > 0 then
		task.wait(pause)
	end
	if not prompt.Enabled or not prompt.Parent or (still and not still()) then
		return false
	end
	local hrp, at = getCharacter(), promptPos(prompt)
	if hrp and at and (hrp.Position - at).Magnitude > promptRange(prompt) and not goNear(prompt, offset) then
		return false
	end
	return (pcall(fireproximityprompt, prompt))
end

-- Hanya prompt dengan ActionKey persis seperti ini yang disentuh, jadi tombol Robux/donasi tidak ikut.
local function findByAction(keys: { string }): { ProximityPrompt }
	local found: { ProximityPrompt } = {}
	for prompt in prompts do
		if prompt.Enabled and prompt.Parent and table.find(keys, strAttr(prompt, "ActionKey")) then
			if gateReady(prompt) and not isOtherPlot(prompt) then
				table.insert(found, prompt)
			end
		end
	end
	return found
end

-- ===================== KOS: MASUK & KELUAR =====================

local function insideKos(): boolean
	return numAttr(LocalPlayer, "JurIn") ~= 0 or numAttr(LocalPlayer, "KosIn") ~= 0
end

local function ownJuragan(): Instance?
	local folder = Workspace:FindFirstChild("JuraganKos")
	if folder then
		for _, slot in folder:GetChildren() do
			if numAttr(slot, "Owner") == LocalPlayer.UserId then
				return slot
			end
		end
	end
	return nil
end

local function ownRoom(): Instance?
	local folder = Workspace:FindFirstChild("KosRooms")
	return folder and folder:FindFirstChild("Room" .. numAttr(LocalPlayer, "KosIn"))
end

local function leaveKos(): boolean
	if not insideKos() then
		return true
	end
	local home: Instance? = if numAttr(LocalPlayer, "JurIn") ~= 0 then ownJuragan() else ownRoom()
	local exit = home and home:FindFirstChild("ExitPrompt", true)
	if exit and exit:IsA("ProximityPrompt") then
		firePrompt(exit, 0.2)
	end
	if not waitUntil(function()
		return not insideKos()
	end, 4) then
		local remote = if numAttr(LocalPlayer, "JurIn") ~= 0 then JuraganAction else KosAction
		remote:FireServer("leave")
		waitUntil(function()
			return not insideKos()
		end, 4)
	end
	task.wait(1)
	return not insideKos()
end

local function enterKos(kind: string): boolean
	local attr = if kind == "juragan" then "JurIn" else "KosIn"
	if numAttr(LocalPlayer, attr) ~= 0 then
		return true
	end
	if not leaveKos() then
		return false
	end
	local remote = if kind == "juragan" then JuraganAction else KosAction
	remote:FireServer("enter")
	if not waitUntil(function()
		return numAttr(LocalPlayer, attr) ~= 0
	end, 8) then
		return false
	end
	task.wait(1.5)
	return waitUntil(function()
		return (if kind == "juragan" then ownJuragan() else ownRoom()) ~= nil
	end, 5)
end

-- ===================== MINIGAME MASAK =====================
-- Tahap dan lamanya mengikuti Config game, lalu dikirim lewat remote minigame yang sama dengan client.

type Session = { remote: RemoteEvent, sid: string, served: boolean, ended: boolean, zone: string?, variant: string?, refused: boolean }

local prepSession: Session? = nil
for _, name in { "EsTehPrep", "SatePrep", "TurkeyPrep" } do
	local remote = Remotes:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		connect(remote.OnClientEvent, function(msg)
			if typeof(msg) ~= "table" or typeof(msg.sid) ~= "string" then
				return
			end
			if msg.op == "start" then
				prepSession = { remote = remote, sid = msg.sid, served = false, ended = false, refused = false }
				return
			end
			local s = prepSession
			if s and s.sid == msg.sid then
				if msg.op == "served" then
					s.served = true
				elseif msg.op == "end" then
					s.ended = true
				elseif msg.op == "roast" then
					s.zone = msg.zone
				elseif msg.op == "variant" then
					s.variant = msg.v
					s.refused = msg.refused == true
				end
			end
		end)
	end
end

local STEP = 0.5

local function prepDone(s: Session, stage: string, minTime: number?)
	task.wait((minTime or 0.5) + STEP)
	s.remote:FireServer({ op = "done", stage = stage, sid = s.sid })
end

local function prepHold(s: Session, stage: string, seconds: number)
	task.wait(STEP)
	s.remote:FireServer({ op = "hold", stage = stage, down = true, sid = s.sid })
	task.wait(seconds + 0.2)
	s.remote:FireServer({ op = "hold", stage = stage, down = false, sid = s.sid })
	s.remote:FireServer({ op = "done", stage = stage, sid = s.sid })
end

local function playTea(s: Session, variant: string): boolean
	local P = Config.EsTehPrep
	task.wait(0.8)
	if variant ~= "es_teh" then
		s.remote:FireServer({ op = "variant", v = variant, sid = s.sid })
		waitUntil(function()
			return s.variant ~= nil or s.refused or s.ended
		end, 3)
		if s.refused or s.variant ~= variant then
			return false
		end
	end
	prepDone(s, "cup", P.ServerMin.cup)
	prepHold(s, "syrup", P.Hold.syrup)
	prepDone(s, "ice", P.ServerMin.ice)
	prepHold(s, "tea", P.Hold.tea)
	if variant == "es_teh_lemon" then
		prepDone(s, "lemon", P.ServerMin.lemon)
	elseif variant == "es_teh_susu" then
		prepHold(s, "milk", P.Hold.milk)
	end
	prepHold(s, "stir", P.Hold.stir)
	prepDone(s, "finish", P.ServerMin.finish)
	return true
end

local function playSate(s: Session): boolean
	local P = Config.SatePrep
	task.wait(0.8)
	prepDone(s, "skewer", P.ServerMin.skewer)
	prepHold(s, "brush", P.Hold.brush)
	prepDone(s, "grill", P.Cook)
	prepDone(s, "flip", P.Cook)
	return true
end

local function playOven(s: Session, P: any): boolean
	task.wait(0.6)
	prepDone(s, "season", P.ServerMin.season)
	prepDone(s, "stuff", P.ServerMin.stuff)
	prepHold(s, "baste", P.Hold.baste)
	-- jarum panggangan: hentikan tepat di zona "perfect"
	local aim = (P.Zones.good + P.Zones.perfect) / 2
	for _ = 1, 4 do
		s.zone = nil
		task.wait(P.RoastSeconds * aim)
		s.remote:FireServer({ op = "done", stage = "roast", sid = s.sid })
		waitUntil(function()
			return s.zone ~= nil or s.ended
		end, 3)
		if s.zone == "good" or s.zone == "perfect" then
			prepDone(s, "carve", P.ServerMin.carve + 0.6)
			return true
		elseif s.ended then
			return false
		end
	end
	return false
end

-- ===================== BARANG DI TANGAN & RAK =====================

local TRAY_STATION = {
	es_teh = "Teko",
	es_teh_lemon = "Teko",
	es_teh_susu = "Teko",
	sate_madura = "Panggangan",
	kue_jahe = "Bakery",
	kalkun_panggang = "Oven",
}

local function carrying(): string
	return strAttr(LocalPlayer, "Carrying")
end

local function putAway(): boolean
	if carrying() == "" then
		return true
	end
	PlayerAction:FireServer("putAway", strAttr(LocalPlayer, "CarryingId"))
	return waitUntil(function()
		return carrying() == ""
	end, 2)
end

local function shelfPrompt(itemId: string): ProximityPrompt?
	local stations = getStations()
	local prod = Config.ProductById[itemId]
	local station = stations and prod and stations:FindFirstChild(prod.station)
	local part = station and station:FindFirstChild("PromptPart")
	return part and part:FindFirstChildOfClass("ProximityPrompt")
end

local function findStationPrompt(itemId: string): ProximityPrompt?
	local stations = getStations()
	if not stations then
		return nil
	end
	local prod = Config.ProductById[itemId]
	if prod then
		local station = stations:FindFirstChild(prod.station)
		local prompt = shelfPrompt(itemId)
		return if station and prompt and prompt.Enabled and numAttr(station, "Available") > 0 then prompt else nil
	end
	local stName = TRAY_STATION[itemId]
	local station = stName and stations:FindFirstChild(stName)
	if not station then
		return nil
	end
	local fallback: ProximityPrompt? = nil
	for _, d in station:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Enabled and string.find(strAttr(d, "ActionKey"), "%.take") then
			-- varian teh bisa punya nampan sendiri, jadi yang namanya cocok didahulukan
			if string.find(d:GetFullName(), itemId, 1, true) or strAttr(d, "ItemId") == itemId then
				return d
			end
			fallback = d
		end
	end
	return if numAttr(station, "Count") > 0 then fallback else nil
end

local function takeItem(itemId: string): boolean
	if carrying() == itemId then
		return true
	end
	local prompt = findStationPrompt(itemId)
	if not prompt or (carrying() ~= "" and not putAway()) then
		return false
	end
	if not firePrompt(prompt, cfg.takeDelay) then
		return false
	end
	waitUntil(function()
		return carrying() ~= ""
	end, 1.5)
	if carrying() ~= "" and carrying() ~= itemId then
		putAway()
	end
	return carrying() == itemId
end

-- Pesanan dibaca dari gelembung di kepala customer: Dish_<barang>, Done = sudah diberikan.
local function readOrder(model: Instance): ({ string }, boolean)
	local bubble = model:FindFirstChild("OrderBubble", true)
	if not bubble or not bubble:IsA("BillboardGui") or not bubble.Enabled then
		return {}, false
	end
	local needs: { string } = {}
	for _, d in bubble:GetDescendants() do
		if string.sub(d.Name, 1, 5) == "Dish_" and d.Parent then
			local done = d.Parent:FindFirstChild("Done", true)
			if not (done and done:IsA("GuiObject") and done.Visible) then
				table.insert(needs, string.sub(d.Name, 6))
			end
		end
	end
	local patience = bubble:FindFirstChild("Patience", true)
	return needs, patience ~= nil and patience:IsA("GuiObject") and patience.Visible
end

-- Customer terdepan adalah yang bar kesabarannya sedang berjalan.
local function frontCustomer(): (Instance?, { string })
	local plot = getPlot()
	local folder = plot and plot:FindFirstChild("Customers")
	local stations = getStations()
	local counter = stations and stations:FindFirstChild("Counter")
	local counterPart = counter and counter:FindFirstChild("PromptPart")
	local nearest: Instance? = nil
	local nearestNeeds: { string } = {}
	local nearestDistance = math.huge
	if folder then
		for _, model in folder:GetChildren() do
			local needs, active = readOrder(model)
			if active and #needs > 0 then
				return model, needs
			end
			-- Patience disembunyikan game saat tidak ada kasir; gunakan posisi antrean.
			if #needs > 0 and model:IsA("Model") and counterPart and counterPart:IsA("BasePart") then
				local distance = ((model:GetPivot().Position - counterPart.Position) * FLAT).Magnitude
				if distance < nearestDistance then
					nearest, nearestNeeds, nearestDistance = model, needs, distance
				end
			end
		end
	end
	if boolAttr(LocalPlayer, "CustomerWaiting") then
		return nearest, nearestNeeds
	end
	return nil, {}
end

local function getCounterPrompt(): ProximityPrompt?
	local stations = getStations()
	local counter = stations and stations:FindFirstChild("Counter")
	local part = counter and counter:FindFirstChild("PromptPart")
	return part and part:FindFirstChildOfClass("ProximityPrompt")
end

-- ===================== PEKERJAAN: PELAYANAN =====================

local Jobs = {}

local function isRushHour(): boolean
	local market = Workspace:FindFirstChild("Market")
	return strAttr(LocalPlayer, "Rush") ~= "" or numAttr(market, "RamaiPartyUntil") > Workspace:GetServerTimeNow()
end

function Jobs.serve()
	local rush = cfg.autoRushCashier and isRushHour()
	local cashierStatus = strAttr(LocalPlayer, "CashierStatus")
	local noCashier = not boolAttr(LocalPlayer, "Upgrade_kasir") or cashierStatus == "" or cashierStatus == "off"
	local coverCashier = cfg.autoRushCashier and noCashier
	if not cfg.autoServe and not rush and not coverCashier then
		return
	end
	if carrying() == "box" or not leaveKos() then
		return
	end
	local label = if rush then "Bantu Kasir (Rush)" else "Serve Customer"
	local model, needs = frontCustomer()
	if not model then
		mark(label, nil, "belum ada customer")
		return
	end
	local id: string? = nil
	for _, need in needs do
		if takeItem(need) then
			id = need
			break
		end
	end
	if not id then
		for _, need in needs do
			if TRAY_STATION[need] == "Teko" then
				mark(label, nil, "menyiapkan " .. need)
				Jobs.cook(need)
				local current, remaining = frontCustomer()
				if current == model and table.find(remaining, need) and takeItem(need) then
					id = need
				end
				break
			end
		end
	end
	if not id then
		mark(label, nil, "menunggu stok " .. table.concat(needs, ", "))
		task.wait(0.5)
		return
	end

	-- kasir bisa melayani lebih dulu; tunggu sebentar sampai barang di tangan dibutuhkan lagi
	local function wanted(): boolean
		local current, now = frontCustomer()
		return isAlive() and cfg.master and (cfg.autoServe or cfg.autoRushCashier)
			and current == model and carrying() == id and table.find(now, id :: string) ~= nil
	end
	if not waitUntil(wanted, 3) then
		putAway()
		mark(label, nil, "pesanan berubah atau pelayanan dihentikan")
		return
	end
	-- prompt kasir tidak pernah ditekan dengan tangan kosong, karena itu membuka tawaran skip berbayar
	local pressed = firePrompt(getCounterPrompt(), cfg.giveDelay, nil, wanted)
	if pressed and waitUntil(function()
		return carrying() == ""
	end, 2) then
		mark(label, true, "kasih " .. id)
	else
		putAway()
		if pressed then
			mark(label, false, "customer tidak menerima " .. id)
		else
			mark(label, nil, "prompt belum siap atau pesanan berubah")
		end
	end
end

-- ===================== PEKERJAAN: ORDER SPESIAL =====================
-- Kucing lapar dan paket salah alamat di game ini juga termasuk order spesial.

local KIND_INFO = {
	kucing = { key = "autoCat", label = "Kasih Kucing" },
	paket = { key = "autoAddress", label = "Antar Alamat" },
}

local function standInFront(model: Model)
	local pivot = model:GetPivot()
	local pos = pivot.Position + flatUnit(pivot.LookVector) * cfg.frontDistance
	goTo(onFloor(pos), pivot.Position)
end

-- Tanda hijau tujuan paket di seberang jalan, hanya milik warung sendiri
local function findParcelPrompt(): ProximityPrompt?
	local plot = getPlot()
	local drop = plot and plot:FindFirstChild("PaketDrop")
	return drop and drop:FindFirstChildWhichIsA("ProximityPrompt", true)
end

local function deliverSpecial(key: string, before: string): boolean
	PlayerAction:FireServer("special", "deliver", key)
	return waitUntil(function()
		return strAttr(LocalPlayer, "SpecialState") ~= "active" or strAttr(LocalPlayer, "SpecialItems") ~= before
	end, 2.5)
end

function Jobs.special()
	local state, key = strAttr(LocalPlayer, "SpecialState"), strAttr(LocalPlayer, "SpecialKey")
	local kind = strAttr(LocalPlayer, "SpecialKind")
	local info = KIND_INFO[kind] or { key = "autoSpecial", label = "Order Spesial" }
	if key == "" or (state ~= "offer" and state ~= "active") then
		for _, entry in { { key = "autoSpecial", label = "Order Spesial" }, KIND_INFO.kucing, KIND_INFO.paket } do
			if cfg[entry.key] then
				mark(entry.label, nil, "belum ada order")
			end
		end
		return
	end
	if not cfg[info.key] then
		return
	end
	if state == "offer" then
		if gateReady("sp_accept" .. key) then
			gateFail("sp_accept" .. key, 3)
			task.wait(math.min(cfg.takeDelay, 2))
			PlayerAction:FireServer("special", "accept", key)
			local ok = waitUntil(function()
				return strAttr(LocalPlayer, "SpecialState") == "active"
			end, 3)
			mark(info.label, if ok then true else nil, "terima order " .. (if kind ~= "" then kind else "biasa"))
		end
		return
	end
	if not gateReady("sp_" .. key) or carrying() == "box" or not leaveKos() then
		return
	end

	local items = strAttr(LocalPlayer, "SpecialItems")
	if kind == "paket" then
		local drop = findParcelPrompt()
		local at = drop and promptPos(drop)
		if not drop or not at then
			gateFail("sp_" .. key, 3)
			mark(info.label, nil, "mencari tanda hijau tujuan paket")
			return
		end
		goTo(at + Vector3.new(0, 3, 1.5), at + Vector3.new(0, 3, 0))
		task.wait(math.max(cfg.giveDelay, 0.5))
		fireproximityprompt(drop)
		local ok = waitUntil(function()
			return strAttr(LocalPlayer, "SpecialState") ~= "active"
		end, 3)
		if not ok then
			gateFail("sp_" .. key, 5)
		end
		mark(info.label, ok, if ok then "paket sampai" else "paket belum diterima")
		return
	end

	local waiting: { string } = {}
	for id, have, need in string.gmatch(items, "([%w_]+):(%d+)/(%d+)") do
		if (tonumber(have) or 0) < (tonumber(need) or 0) then
			if takeItem(id) then
				local plot = getPlot()
				local customer = plot and plot:FindFirstChild("Encounter_" .. kind)
				if not customer and plot then
					for _, child in plot:GetChildren() do
						if string.sub(child.Name, 1, 9) == "Encounter" then
							customer = child
						end
					end
				end
				if customer and customer:IsA("Model") then
					standInFront(customer)
				else
					local counter = getCounterPrompt()
					if counter then
						goNear(counter)
					end
				end
				task.wait(cfg.giveDelay)
				local ok = deliverSpecial(key, items)
				if not ok then
					gateFail("sp_" .. key, 5)
					putAway()
				end
				mark(info.label, ok, string.format("antar %s ke %s", id, if kind ~= "" then kind else "pemesan"))
				return
			end
			table.insert(waiting, id)
		end
	end
	if #waiting > 0 then
		mark(info.label, nil, "menunggu stok " .. table.concat(waiting, ", "))
	end
end

-- ===================== PEKERJAAN: MASAK =====================

local RECIPES = {
	{ key = "autoTea", id = "es_teh", label = "Es Teh" },
	{ key = "autoLemon", id = "es_teh_lemon", label = "Es Lemon" },
	{ key = "autoSusu", id = "es_teh_susu", label = "Es Susu" },
	{ key = "autoSate", id = "sate_madura", label = "Sate" },
	{ key = "autoJahe", id = "kue_jahe", label = "Kue Jahe" },
	{ key = "autoKalkun", id = "kalkun_panggang", label = "Kalkun" },
}

-- Alasan resep belum bisa dimasak, atau nil jika siap
local function cookBlocked(id: string): string?
	local variant = Config.TeaVariantById[id]
	local recipe = Config.RecipeById[id]
	local needUpgrade = if variant then variant.requiresUpgrade else recipe and recipe.requiresUpgrade
	if needUpgrade and not boolAttr(LocalPlayer, "Upgrade_" .. needUpgrade) then
		return "butuh upgrade " .. needUpgrade
	end
	if not variant and LocalPlayer:GetAttribute("Recipe_" .. id) == false then
		return "resep belum dibuka"
	end
	local ingredients = table.clone(Config.RecipeById[if variant then "es_teh" else id].ingredients)
	if variant then
		ingredients[variant.item] = 1
	end
	for item, n in ingredients do
		if numAttr(LocalPlayer, "Item_" .. item) < n then
			return "bahan " .. item .. " habis"
		end
	end
	return nil
end

local lastRecipe: { [string]: number } = {}

local function activateCookPrompt(prompt: ProximityPrompt, progressed: () -> boolean, timeout: number): boolean
	if not firePrompt(prompt, math.min(cfg.takeDelay, 2)) then
		return false
	end
	if waitUntil(progressed, timeout) then
		return true
	end
	if not prompt.Parent or not prompt.Enabled or not ProximityPromptService.Enabled then
		return false
	end
	prompt:InputHoldBegin()
	task.wait(prompt.HoldDuration + 0.4)
	prompt:InputHoldEnd()
	return waitUntil(progressed, timeout)
end

function Jobs.cook(requestedId: string?)
	local stations = getStations()
	if not stations or carrying() == "box" then
		return
	end
	for _, stationName in { "Teko", "Panggangan", "Bakery", "Oven" } do
		if requestedId and TRAY_STATION[requestedId] ~= stationName then
			continue
		end
		local station = stations:FindFirstChild(stationName)
		if not station or not gateReady("cook_" .. stationName) then
			continue
		end
		local recipe
		-- gilir resep aktif di alat yang sama, jadi lemon dan susu juga kebagian
		for step = 1, #RECIPES do
			local index = ((lastRecipe[stationName] or 0) + step - 1) % #RECIPES + 1
			local r = RECIPES[index]
			if cfg[r.key] and TRAY_STATION[r.id] == stationName and (not requestedId or r.id == requestedId) then
				local blocked = if boolAttr(station, "Locked") then cookBlocked(r.id) or "alat masih terkunci" else cookBlocked(r.id)
				if blocked then
					mark("Masak " .. r.label, nil, blocked)
				elseif not recipe then
					recipe = r
					if not requestedId then
						lastRecipe[stationName] = index
					end
				end
			end
		end
		if not recipe then
			continue
		end
		local label = "Masak " .. recipe.label
		local count, capacity = numAttr(station, "Count"), math.max(1, numAttr(station, "Capacity"))
		if not requestedId and count >= math.min(cfg.trayTarget, capacity - 2) then
			mark(label, nil, string.format("nampan cukup (%d/%d)", count, capacity))
			continue
		end
		local part = station:FindFirstChild("PromptPart")
		local prompt = part and part:FindFirstChildOfClass("ProximityPrompt")
		if not prompt or not prompt.Enabled then
			mark(label, nil, "alat sedang dipakai")
			continue
		end

		if not leaveKos() or (carrying() ~= "" and not putAway()) then
			return
		end
		prepSession = nil
		local function opened(): boolean
			return prepSession ~= nil
		end
		if stationName == "Teko" and strAttr(prompt, "ActionKey") == "prompt.teko.brew" then
			local function brewingOrOpened(): boolean
				return opened() or strAttr(station, "State") ~= "idle" or strAttr(prompt, "ActionKey") == "prompt.teko.make"
			end
			if activateCookPrompt(prompt, brewingOrOpened, 2) and not opened() then
				local ready = waitUntil(function()
					return opened() or (prompt.Enabled and strAttr(prompt, "ActionKey") == "prompt.teko.make")
				end, math.clamp(numAttr(station, "Duration") + 3, 5, 10))
				if ready and not opened() then
					activateCookPrompt(prompt, opened, 3)
				end
			end
		else
			activateCookPrompt(prompt, opened, 3)
		end
		if not opened() then
			gateFail("cook_" .. stationName, 15)
			mark(label, nil, "minigame belum terbuka, tunggu percobaan berikutnya")
			return
		end
		local s = prepSession :: Session
		local ok: boolean
		if stationName == "Teko" then
			ok = playTea(s, recipe.id)
		elseif stationName == "Panggangan" then
			ok = playSate(s)
		else
			ok = playOven(s, Config.PrepByRecipe[recipe.id])
		end
		if ok and not s.served and not s.ended then
			task.wait(STEP)
			s.remote:FireServer({ op = "serve", sid = s.sid })
			waitUntil(function()
				return s.served or s.ended
			end, 6)
		end
		if s.served then
			gateOk("cook_" .. stationName)
			task.wait(1.5) -- tunggu layar minigame menutup
			mark(label, true, string.format("nampan %d -> %d", count, numAttr(station, "Count")))
		else
			s.remote:FireServer({ op = "cancel", sid = s.sid })
			gateFail("cook_" .. stationName, 20)
			mark(label, false, "minigame tidak selesai")
		end
		return
	end
end

-- ===================== PEKERJAAN: STOK =====================

local function ownedUpgrades(): { [string]: boolean }
	local map = {}
	for _, upg in Config.Upgrades do
		map[upg.id] = boolAttr(LocalPlayer, "Upgrade_" .. upg.id)
	end
	return map
end

local function isUnlocked(def: any): boolean
	return def.requiresUpgrade == nil or boolAttr(LocalPlayer, "Upgrade_" .. def.requiresUpgrade)
end

local function readPallet(): { [string]: number }
	local stations = getStations()
	local pallet = stations and stations:FindFirstChild("StockPallet")
	local counts: { [string]: number } = {}
	for id in string.gmatch(strAttr(pallet, "BoxList"), "([%w_]+):%d+") do
		counts[id] = (counts[id] or 0) + 1
	end
	return counts
end

function Jobs.buyBoxes()
	local stations = getStations()
	if not isOwner() or not stations then
		return
	end
	local pallet = readPallet()
	local owned = ownedUpgrades()
	local free = math.max(1, numAttr(LocalPlayer, "PalletMax")) - numAttr(LocalPlayer, "Boxes")
	local coins = numAttr(LocalPlayer, "Coins")

	-- rak paling kosong didahulukan
	local queue = {}
	for _, prod in Config.Products do
		local station = stations:FindFirstChild(prod.station)
		if station and table.find(cfg.selectedProducts, prod.id) and isUnlocked(prod) and not boolAttr(station, "Locked") then
			local avail = numAttr(station, "Available")
			if avail <= cfg.restockThreshold and (pallet[prod.id] or 0) == 0 and gateReady("box_" .. prod.id) then
				table.insert(queue, { prod = prod, avail = avail })
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.avail < b.avail
	end)

	for _, entry in queue do
		if free <= 0 or not isAlive() then
			return
		end
		local prod = entry.prod
		local qty = Config.boxQty(prod, owned)
		local cost = prod.unitCost * qty
		if numAttr(LocalPlayer, "GrosirLeft") > 0 then
			cost = Config.grosirBoxCost(cost)
		end
		if coins >= cost then
			ShopAction:FireServer("box", prod.id)
			gateFail("box_" .. prod.id, 6)
			if waitUntil(function()
				return (readPallet()[prod.id] or 0) > 0
			end, 2) then
				gateOk("box_" .. prod.id)
				coins -= cost
				free -= 1
				mark("Beli Stok", true, string.format("%s isi %d (Rp%s), sisa rak %d", prod.id, qty, formatNumber(cost), entry.avail))
			end
		else
			mark("Beli Stok", nil, "Coins kurang untuk " .. prod.id)
		end
	end
end

local function putBox(): boolean
	local id = strAttr(LocalPlayer, "CarryingProduct")
	local prompt = shelfPrompt(id)
	local station = prompt and prompt.Parent and prompt.Parent.Parent
	local before = numAttr(station, "Available")
	local placed = firePrompt(prompt, cfg.giveDelay) and waitUntil(function()
		return carrying() ~= "box" or numAttr(station, "Available") > before
	end, 2)
	-- sisa yang tidak muat di rak dikembalikan ke pallet
	task.wait(0.2)
	if carrying() == "box" then
		putAway()
	end
	return placed
end

function Jobs.fillShelves()
	local stations = getStations()
	if not isOwner() or not stations or insideKos() then
		return
	end
	if carrying() == "box" then
		local id = strAttr(LocalPlayer, "CarryingProduct")
		if putBox() then
			mark("Isi Rak", true, "taruh " .. id)
		end
		return
	end
	local bestId, bestAvail, bestCap = nil, math.huge, 0
	for id in readPallet() do
		local prod = Config.ProductById[id]
		local station = prod and stations:FindFirstChild(prod.station)
		if station and table.find(cfg.selectedProducts, id) and gateReady("fill_" .. id) then
			local avail = numAttr(station, "Available")
			local cap = math.max(1, numAttr(station, "Capacity"))
			if avail < cap and avail <= cfg.restockThreshold and avail < bestAvail then
				bestId, bestAvail, bestCap = id, avail, cap
			end
		end
	end
	if not bestId then
		mark("Isi Rak", nil, "rak masih cukup")
		return
	end
	if carrying() ~= "" and not putAway() then
		return
	end
	local pallet = stations:FindFirstChild("StockPallet")
	local prompt = pallet and pallet:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		goNear(prompt)
	end
	task.wait(cfg.takeDelay)
	PlayerAction:FireServer("takeBox", bestId)
	local got = waitUntil(function()
		return carrying() == "box"
	end, 2)
	if got and putBox() then
		gateOk("fill_" .. bestId)
		mark("Isi Rak", true, string.format("%s (%d/%d)", bestId, bestAvail, bestCap))
	elseif got then
		gateFail("fill_" .. bestId, 8)
		mark("Isi Rak", nil, bestId .. " sudah penuh, kotak dikembalikan")
	else
		gateFail("fill_" .. bestId, 8)
		mark("Isi Rak", nil, bestId .. " sudah diambil asisten")
	end
end

function Jobs.buySupplies()
	if not isOwner() then
		return
	end
	local space = math.max(1, numAttr(LocalPlayer, "StorageMax")) - numAttr(LocalPlayer, "Storage")
	local coins = numAttr(LocalPlayer, "Coins")
	local queue = {}
	for _, item in Config.Items do
		local have, min = numAttr(LocalPlayer, "Item_" .. item.id), cfg.itemMin[item.id] or 0
		if min > 0 and have <= min then
			if not isUnlocked(item) then
				mark("Beli " .. item.id, nil, "terkunci, butuh upgrade " .. item.requiresUpgrade)
			elseif gateReady("item_" .. item.id) then
				table.insert(queue, { item = item, have = have, ratio = have / min })
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.ratio < b.ratio
	end)
	for _, entry in queue do
		if space <= 0 then
			mark("Beli Bahan", nil, "gudang penuh")
			return
		end
		local item = entry.item
		local target = math.max(cfg.supplyTarget, (cfg.itemMin[item.id] or 0) + 1)
		local qty = math.min(target - entry.have, space, Config.Inventory.MaxBuy)
		if item.price > 0 then
			qty = math.min(qty, coins // item.price)
		end
		if qty > 0 then
			ShopAction:FireServer("buy", item.id, qty)
			if waitUntil(function()
				return numAttr(LocalPlayer, "Item_" .. item.id) > entry.have
			end, 2) then
				gateOk("item_" .. item.id)
				coins -= item.price * qty
				space -= qty
				mark("Beli Bahan", true, string.format("%dx %s (tadinya sisa %d)", qty, item.id, entry.have))
			else
				gateFail("item_" .. item.id, 10)
				mark("Beli Bahan", false, item.id .. " ditolak server")
			end
		end
	end
end

-- ===================== PEKERJAAN: PROGRES =====================

local hireIds: { [string]: string } = {}
for role, def in Config.Workers.Roles do
	if def.upgrade then
		hireIds[def.upgrade] = role
	end
end

-- Daftar Expansion yang menjadi syarat rebirth di game
local growthIds: { string } = {}
local growthStagesByUpgrade: { [string]: number } = {}
local baseGrowthStages = 0
local totalGrowthStages = 0
do
	local ok, catalog = pcall(function()
		return (require :: any)(Shared:WaitForChild("ShopCatalog", 10))
	end)
	if ok and typeof(catalog) == "table" and typeof(catalog.Growth) == "table" then
		for _, stage in catalog.Growth do
			if typeof(stage) == "table" and stage.kind == "base" then
				baseGrowthStages += 1
				totalGrowthStages += 1
			elseif typeof(stage) == "table" and stage.kind == "upgrade" and typeof(stage.upgrade) == "string" then
				local id = stage.upgrade
				if not growthStagesByUpgrade[id] then
					table.insert(growthIds, id)
				end
				growthStagesByUpgrade[id] = (growthStagesByUpgrade[id] or 0) + 1
				totalGrowthStages += 1
			end
		end
	end
	if #growthIds == 0 then
		for _, upg in Config.Upgrades do
			if not hireIds[upg.id] then
				table.insert(growthIds, upg.id)
			end
		end
	end
end

local function requirementsMet(upg: any): boolean
	local req = upg.requires
	if not req then
		return true
	end
	if req.upgrade and not boolAttr(LocalPlayer, "Upgrade_" .. req.upgrade) then
		return false
	end
	if req.juragan and numAttr(LocalPlayer, "JurRooms") < req.juragan then
		return false
	end
	return not (req.recipe and not boolAttr(LocalPlayer, "Recipe_" .. req.recipe))
end

local function upgradeCost(upg: any): number?
	local ok, cost = pcall(Config.upgradeCost, upg, numAttr(LocalPlayer, "Cabang"))
	return if ok and typeof(cost) == "number" then cost else nil
end

local function currencyOf(upg: any): string
	return upg.currency or "coins"
end

local function upgradeEnabled(upg: any): boolean
	local currency = currencyOf(upg)
	if currency == "gems" then
		if not cfg.useGems then
			return false
		end
	elseif currency ~= "coins" then
		return false -- mata uang lain, termasuk Robux, tidak pernah dibeli
	end
	return if hireIds[upg.id] then cfg.autoHire else cfg.autoUpgrade
end

local function upgradeProgress(missing: { string }?): (number, number, number, number)
	local owned = 0
	local stagesOwned = baseGrowthStages
	for _, id in growthIds do
		if boolAttr(LocalPlayer, "Upgrade_" .. id) then
			owned += 1
			stagesOwned += growthStagesByUpgrade[id] or 0
		elseif missing then
			local name = string.gsub(id, "_", " ")
			table.insert(missing, name)
		end
	end
	return owned, #growthIds, stagesOwned, totalGrowthStages
end

-- Target pembelian termurah berikutnya untuk satu mata uang
local function nextUpgrade(currency: string): (any, number)
	local best, bestCost = nil, math.huge
	for _, upg in Config.Upgrades do
		if currencyOf(upg) == currency and not boolAttr(LocalPlayer, "Upgrade_" .. upg.id) then
			if upgradeEnabled(upg) and requirementsMet(upg) and gateReady("upg_" .. upg.id) then
				local cost = upgradeCost(upg)
				if cost and cost < bestCost then
					best, bestCost = upg, cost
				end
			end
		end
	end
	return best, bestCost
end

-- Modal satu kotak untuk tiap produk aktif selalu disisihkan, supaya stok tidak mati saat AFK.
local function stockCapital(): number
	local owned, sum = ownedUpgrades(), 0
	for _, prod in Config.Products do
		if table.find(cfg.selectedProducts, prod.id) and isUnlocked(prod) then
			sum += prod.unitCost * Config.boxQty(prod, owned)
		end
	end
	return sum
end

local function spendable(): number
	local capital = if cfg.autoBuyBox then stockCapital() else 0
	return numAttr(LocalPlayer, "Coins") - math.max(cfg.reserveCoins, capital)
end

function Jobs.upgrades()
	if not isOwner() then
		return
	end
	for _, currency in { "coins", "gems" } do
		local upg, cost = nextUpgrade(currency)
		local balance = if currency == "gems" then numAttr(LocalPlayer, "Gems") else spendable()
		if upg and balance >= cost then
			local label = if hireIds[upg.id] then "Beli Pekerja" else "Upgrade Warung"
			RequestUpgrade:FireServer(upg.id)
			if waitUntil(function()
				return boolAttr(LocalPlayer, "Upgrade_" .. upg.id)
			end, 3) then
				gateOk("upg_" .. upg.id)
				mark(label, true, string.format("%s (%s %s)", upg.id, formatNumber(cost), currency))
			else
				gateFail("upg_" .. upg.id, 30)
				mark(label, false, upg.id .. " ditolak server")
			end
		end
	end
end

function Jobs.recipes()
	if not isOwner() then
		return
	end
	for _, rec in Config.Recipes do
		local cost = rec.unlockCost or 0
		if not boolAttr(LocalPlayer, "Recipe_" .. rec.id) and gateReady("rec_" .. rec.id) and isUnlocked(rec) then
			local inSeason = rec.seasonal == nil or Config.seasonalRecipeOn(Workspace:GetServerTimeNow(), rec.seasonal)
			if inSeason and spendable() >= cost then
				ShopAction:FireServer("unlock", rec.id)
				if waitUntil(function()
					return boolAttr(LocalPlayer, "Recipe_" .. rec.id)
				end, 3) then
					gateOk("rec_" .. rec.id)
					mark("Beli Resep", true, rec.id)
				else
					gateFail("rec_" .. rec.id, 60)
					mark("Beli Resep", false, rec.id .. " belum bisa dibuka")
				end
				return
			end
		end
	end
	mark("Beli Resep", nil, "semua resep yang tersedia sudah terbuka")
end

function Jobs.workerUpgrades()
	if not isOwner() then
		return
	end
	local maxLv = Config.Workers.MaxLevel or 5
	local best, bestCost = nil, math.huge
	for role, def in Config.Workers.Roles do
		if def.upgrade and boolAttr(LocalPlayer, "Upgrade_" .. def.upgrade) then
			local workerStats: { string } = if role == "dog" then { "speed" } else { "eff", "speed" }
			for _, stat in workerStats do
				local attr = "Worker_" .. role .. "_" .. stat
				local lv = math.max(1, numAttr(LocalPlayer, attr))
				local cost = Config.Workers.UpgradeCost[lv]
				if lv < maxLv and cost and cost < bestCost and gateReady(attr) then
					best, bestCost = { role = role, stat = stat, attr = attr, lv = lv }, cost
				end
			end
			-- keahlian juru masak: lemon, susu, sate
			for _, skill in (Config.Workers.Skills and Config.Workers.Skills[role]) or {} do
				local attr = "Worker_" .. role .. "_" .. skill.id
				local open = skill.needs == nil or boolAttr(LocalPlayer, "Upgrade_" .. skill.needs)
				if not boolAttr(LocalPlayer, attr) and open and not skill.gems and skill.cost < bestCost and gateReady(attr) then
					best, bestCost = { role = role, skill = skill.id, attr = attr, lv = 0 }, skill.cost
				end
			end
		end
	end
	if not best then
		mark("Upgrade Pekerja", nil, "semua pekerja yang dimiliki sudah maksimal")
		return
	end
	if spendable() < bestCost then
		mark("Upgrade Pekerja", nil, "menabung Rp" .. formatNumber(bestCost))
		return
	end
	if best.skill then
		PlayerAction:FireServer("workerSkill", best.role, best.skill)
	else
		PlayerAction:FireServer("workerUp", best.role, best.stat)
	end
	if waitUntil(function()
		return boolAttr(LocalPlayer, best.attr) or numAttr(LocalPlayer, best.attr) > math.max(best.lv, 1)
	end, 3) then
		gateOk(best.attr)
		mark("Upgrade Pekerja", true, best.role .. " " .. (best.skill or string.format("%s Lv.%d", best.stat, best.lv + 1)))
	else
		gateFail(best.attr, 30)
		mark("Upgrade Pekerja", false, best.role .. " ditolak server")
	end
end

local WORKER_STATUS = {
	restocker = "HelperStatus",
	kitchen = "KitchenStatus",
	cashier = "CashierStatus",
	penjaga = "GuardStatus",
	dog = "DogStatus",
}

function Jobs.workersOn()
	if not isOwner() then
		return
	end
	for role, attr in WORKER_STATUS do
		local def = Config.Workers.Roles[role]
		if def and def.upgrade and boolAttr(LocalPlayer, "Upgrade_" .. def.upgrade) then
			if strAttr(LocalPlayer, attr) == "off" and gateReady("on_" .. role) then
				PlayerAction:FireServer("workerToggle", role)
				gateFail("on_" .. role, 20)
				mark("Aktifkan Pekerja", true, role)
				task.wait(0.5)
			end
		end
	end
end

-- ===================== KOS JURAGAN =====================

local kosProblem, lastKosVisit = false, -math.huge
if JuraganEvent then
	connect(JuraganEvent.OnClientEvent, function(kind)
		if kind == "problem" or kind == "warn" then
			kosProblem = true
		end
	end)
end

-- Permintaan penghuni: { r = nomor kamar, p = barang, e = batas waktu }
local function kosRequests(): { any }
	local raw = strAttr(LocalPlayer, "JurReqs")
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if raw ~= "" and ok and typeof(list) == "table" then list else {}
end

local function rentReady(): boolean
	local box, max = numAttr(LocalPlayer, "JurBox"), numAttr(LocalPlayer, "JurBoxMax")
	if box <= 0 then
		return false
	elseif cfg.rentOnlyFull then
		return max > 0 and box >= max
	end
	return box >= math.max(10000, max * 0.25)
end

local function collectRent(slot: Instance)
	local box = numAttr(LocalPlayer, "JurBox")
	local prompt = slot:FindFirstChild("CollectPrompt", true)
	if box <= 0 or not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	firePrompt(prompt, math.min(cfg.takeDelay, 1))
	local ok = waitUntil(function()
		return numAttr(LocalPlayer, "JurBox") < box
	end, 3)
	mark("Uang Sewa Kos", ok, if ok then "ambil Rp" .. formatNumber(box) else "kotak sewa tidak terbuka")
end

local function fixRooms(slot: Instance)
	local rooms = slot:FindFirstChild("Rooms")
	if not rooms then
		return
	end
	for _, room in rooms:GetChildren() do
		local problem = strAttr(room, "Complaint")
		if problem ~= "" and spendable() >= Config.Juragan.FixFee then
			local prompt = room:FindFirstChild("FixPrompt", true)
			if prompt and prompt:IsA("ProximityPrompt") and firePrompt(prompt, cfg.giveDelay) then
				local ok = waitUntil(function()
					return strAttr(room, "Complaint") == ""
				end, 3)
				mark("Perbaiki Kos", ok, string.format("kamar %d: %s", numAttr(room, "Number"), problem))
			end
		end
	end
	kosProblem = false
end

local function upgradeRooms(slot: Instance)
	local J = Config.Juragan
	local rooms = slot:FindFirstChild("Rooms")
	if not rooms then
		return
	end
	local lowest, lowestTier = nil, math.huge
	for _, room in rooms:GetChildren() do
		local tier = numAttr(room, "Tier")
		if not boolAttr(room, "Locked") and tier > 0 and tier < #J.Tiers and tier < lowestTier then
			lowest, lowestTier = room, tier
		end
	end
	local owned = numAttr(LocalPlayer, "JurRooms")
	if lowest and spendable() >= J.Tiers[lowestTier + 1].cost and gateReady("jurtier") then
		local number = numAttr(lowest, "Number")
		JuraganAction:FireServer("tier", number)
		local ok = waitUntil(function()
			return numAttr(lowest, "Tier") > lowestTier
		end, 3)
		if not ok then
			gateFail("jurtier", 60)
		end
		mark("Upgrade Kos", ok, string.format("perabot kamar %d ke tingkat %d", number, lowestTier + 1))
	elseif owned < J.MaxRooms and spendable() >= Config.juraganRoomPrice(owned + 1) and gateReady("jurroom") then
		JuraganAction:FireServer("room")
		local ok = waitUntil(function()
			return numAttr(LocalPlayer, "JurRooms") > owned
		end, 3)
		if not ok then
			gateFail("jurroom", 60)
		end
		mark("Upgrade Kos", ok, "beli kamar " .. tostring(owned + 1))
	elseif not lowest and owned >= J.MaxRooms then
		mark("Upgrade Kos", nil, "semua kamar sudah maksimal")
	end
end

-- Barang diambil dari rak warung dulu, lalu diantar ke pintu kamar yang meminta.
local function deliverRequest(req: any): boolean
	local id, number = req.p, req.r
	if typeof(id) ~= "string" or not leaveKos() then
		return false
	end
	if not takeItem(id) then
		mark("Permintaan Anak Kos", nil, "menunggu stok " .. id)
		return false
	end
	if not enterKos("juragan") then
		putAway()
		return false
	end
	local slot = ownJuragan()
	local rooms = slot and slot:FindFirstChild("Rooms")
	local room = rooms and rooms:FindFirstChild("Room" .. tostring(number))
	local prompt = room and room:FindFirstChild("DeliverPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		waitUntil(function()
			return prompt.Enabled
		end, 2)
		firePrompt(prompt, cfg.giveDelay)
	end
	local ok = waitUntil(function()
		return carrying() == ""
	end, 3)
	if not ok and (not prompt or not (prompt :: ProximityPrompt).Enabled) then
		putAway()
		mark("Permintaan Anak Kos", nil, string.format("permintaan kamar %s keburu berakhir", tostring(number)))
		return false
	end
	mark("Permintaan Anak Kos", ok, string.format("antar %s ke kamar %s", id, tostring(number)))
	return ok
end

function Jobs.kos()
	if not boolAttr(LocalPlayer, "JurOwned") then
		if cfg.autoKosUpgrade and boolAttr(LocalPlayer, "JurUnlocked") and spendable() >= Config.Juragan.Price and gateReady("jurbuy") then
			gateFail("jurbuy", 60)
			JuraganAction:FireServer("buy")
			mark("Upgrade Kos", waitUntil(function()
				return boolAttr(LocalPlayer, "JurOwned")
			end, 5), "beli gedung Kos Juragan")
		else
			mark("Upgrade Kos", nil, "Kos Juragan belum dimiliki")
		end
		return
	end

	if cfg.autoKosFix then
		for _, req in kosRequests() do
			local gate = "req_" .. tostring(req.r) .. tostring(req.p)
			if gateReady(gate) and not req.g then
				if not deliverRequest(req) then
					gateFail(gate, 20)
				end
			end
		end
	end

	local rent = cfg.autoRent and rentReady()
	local patrol = os.clock() - lastKosVisit >= cfg.kosPatrolMinutes * 60
	local fix = cfg.autoKosFix and (kosProblem or patrol)
	local build = cfg.autoKosUpgrade and patrol
	if not (rent or fix or build) then
		if cfg.autoRent then
			mark("Uang Sewa Kos", nil, string.format("terkumpul Rp%s / Rp%s", formatNumber(numAttr(LocalPlayer, "JurBox")), formatNumber(numAttr(LocalPlayer, "JurBoxMax"))))
		end
		if insideKos() then
			leaveKos()
		end
		return
	end
	lastKosVisit = os.clock()
	if carrying() ~= "" and not putAway() then
		return
	end
	if not enterKos("juragan") then
		mark("Kunjungan Kos", false, "tidak bisa masuk Kos Juragan")
		return
	end
	local slot = ownJuragan()
	if slot then
		if rent or (cfg.autoRent and not cfg.rentOnlyFull) then
			collectRent(slot)
		end
		if cfg.autoKosFix then
			fixRooms(slot)
		end
		if cfg.autoKosUpgrade then
			upgradeRooms(slot)
		end
	end
	leaveKos()
end

-- ===================== TIDUR =====================

local function isTired(): boolean
	return boolAttr(LocalPlayer, "KosUnlocked")
		and numAttr(LocalPlayer, "RestTired") >= Config.Kos.Rest.TiredServes
		and numAttr(LocalPlayer, "RestCharges") <= 0
end

function Jobs.sleep()
	if not isTired() then
		mark("Tidur", nil, string.format("belum capek (%d/%d, segar x%d, sisa tidur %d)", numAttr(LocalPlayer, "RestTired"), Config.Kos.Rest.TiredServes, numAttr(LocalPlayer, "RestCharges"), numAttr(LocalPlayer, "RestNaps")))
		return
	end
	-- Jatah harian bisa baru diisi ulang server saat dicoba, jadi tetap dicoba sesekali.
	local noNaps = numAttr(LocalPlayer, "RestNaps") <= 0
	if noNaps and gates["naps"] == nil then
		gates["naps"] = { at = os.clock() + 7200, delay = 7200 }
	end
	if noNaps and not gateReady("naps") then
		mark("Tidur", nil, "capek, tapi jatah tidur hari ini sudah habis")
		return
	end
	gates["naps"] = nil
	if not gateReady("sleep") or (carrying() ~= "" and not putAway()) then
		return
	end
	if not enterKos("melati") then
		gateFail("sleep", 30)
		mark("Tidur", false, "tidak bisa masuk kamar kos")
		return
	end
	local room = ownRoom()
	local prompt = room and room:FindFirstChild("SleepPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		firePrompt(prompt, 0.5)
	end
	local ok = waitUntil(function()
		return numAttr(LocalPlayer, "RestCharges") > 0
	end, if noNaps then 8 else 45)
	if boolAttr(LocalPlayer, "Sleeping") then
		KosAction:FireServer("wake")
		waitUntil(function()
			return not boolAttr(LocalPlayer, "Sleeping")
		end, 5)
	end
	if ok then
		gateOk("sleep")
	else
		gateFail("sleep", 60)
	end
	mark("Tidur", ok, if ok then string.format("segar, +10%% untuk %d pesanan", numAttr(LocalPlayer, "RestCharges")) else "belum segar")
	leaveKos()
end

-- ===================== EVENT JALANAN =====================

local STREET_ACTIONS = { "event.fuse.action", "event.litter.action", "maling.catch" }

function Jobs.street()
	local list = findByAction(STREET_ACTIONS)
	local gifts = Workspace:FindFirstChild("SantaGifts")
	if gifts then
		for _, d in gifts:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.Enabled and gateReady(d) then
				table.insert(list, d)
			end
		end
	end
	if #list == 0 then
		mark("Event Jalanan", nil, "belum ada event")
		return
	end
	if not leaveKos() then
		return
	end
	for _, prompt in list do
		local note = if gifts and prompt:IsDescendantOf(gifts) then "kado Santa" elseif prompt.ActionText ~= "" then prompt.ActionText else prompt.Name
		if firePrompt(prompt, math.min(cfg.takeDelay, 1)) then
			local ok = waitUntil(function()
				return prompt.Parent == nil or not prompt.Enabled
			end, 2)
			gateFail(prompt, 10)
			mark("Event Jalanan", if ok then true else nil, note)
		end
	end
end

-- ===================== MALING BESI =====================

local cutOpen: any, cutClosed = nil, false
if MalingCut then
	connect(MalingCut.OnClientEvent, function(kind, data)
		if kind == "open" then
			cutOpen, cutClosed = if typeof(data) == "table" then data else {}, false
		elseif kind == "close" then
			cutClosed = true
		end
	end)
end

local MALING_OFFSET = Vector3.new(0, 1, 2.5)

local function malingGuardAsleep(runtime: Instance): boolean
	local guard = runtime:FindFirstChild("Mandor")
	return guard == nil or strAttr(guard, "GuardState") == "sleep"
end

local function isMalingTime(): boolean
	return strAttr(Workspace, "WorldPhase") == "night"
end

-- MalingLeft baru diisi ulang server saat percobaan berikutnya, jadi waktu reset ikut dicek.
local function malingQuota(): boolean
	if numAttr(LocalPlayer, "MalingLeft") > 0 then
		return true
	end
	local resetAt = numAttr(LocalPlayer, "MalingResetAt")
	return resetAt > 0 and Workspace:GetServerTimeNow() >= resetAt + 2
end

local function hasLoot(): boolean
	return boolAttr(LocalPlayer, "CarryPipe")
end

-- Gergaji atau gembok: tunggu waktu minimal dari server, lalu kirim hasil.
local function doCut(prompt: ProximityPrompt, safe: () -> boolean, done: () -> boolean): boolean
	local pgui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	waitUntil(function()
		return not (pgui and pgui:FindFirstChild("MalingCutGui"))
	end, 18)
	if not safe() then
		return false -- keburu pagi atau mandor bangun selama menunggu
	end
	cutOpen, cutClosed = nil, false
	if not firePrompt(prompt, math.min(cfg.takeDelay, 1), MALING_OFFSET) then
		return false
	end
	waitUntil(function()
		return cutOpen ~= nil or done()
	end, 3)
	if cutOpen and MalingCut then
		local rule = cutOpen.cut or {}
		task.wait(math.max(cfg.malingCutDelay, (rule.MinSeconds or 3) + 0.6))
		if not cutClosed then
			MalingCut:FireServer("result", true)
		end
	end
	return waitUntil(done, 3)
end

local function sellLoot(runtime: Instance): boolean
	local dealer = runtime:FindFirstChild("Penadah")
	local prompt = dealer and dealer:FindFirstChild("SellPrompt", true)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return false
	end
	local coins = numAttr(LocalPlayer, "Coins")
	firePrompt(prompt, math.min(cfg.giveDelay, 1), Vector3.new(0, 0.3, 3.5))
	local ok = waitUntil(function()
		return not hasLoot()
	end, 4)
	mark("Maling Besi", ok, if ok then "terjual Rp" .. formatNumber(math.max(0, numAttr(LocalPlayer, "Coins") - coins)) else "penadah tidak menerima barang")
	return ok
end

function Jobs.maling()
	local maling = Workspace:FindFirstChild("MalingBesi")
	local runtime = maling and maling:FindFirstChild("Runtime")
	if not maling or not runtime then
		mark("Maling Besi", nil, "lokasi belum dimuat")
		return
	end
	if not boolAttr(LocalPlayer, "MalingUnlocked") then
		mark("Maling Besi", nil, "area terkunci, butuh upgrade warung_mapan")
		return
	end
	if hasLoot() and leaveKos() then
		sellLoot(runtime)
	end
	if not isMalingTime() then
		mark("Maling Besi", nil, string.format("menunggu malam (sekarang jam %02d)", math.floor(Lighting.ClockTime)))
		return
	end
	if not malingQuota() then
		mark("Maling Besi", nil, string.format("jatah habis, ada lagi dalam %d menit", math.ceil((numAttr(LocalPlayer, "MalingResetAt") - Workspace:GetServerTimeNow()) / 60)))
		return
	end
	if not malingGuardAsleep(runtime) then
		mark("Maling Besi", nil, "mandor sedang bangun")
		return
	end
	if not leaveKos() or (carrying() ~= "" and not putAway()) then
		return
	end

	local function safe(): boolean
		return isMalingTime() and malingGuardAsleep(runtime)
	end

	-- buka gembok dulu supaya kabel tembaga bisa diambil
	local lock = maling:FindFirstChild("PickPrompt", true)
	if lock and lock:IsA("ProximityPrompt") and lock.Enabled and gateReady(lock) then
		local ok = doCut(lock, safe, function()
			return not lock.Enabled
		end)
		gateFail(lock, 60)
		mark("Maling Besi", ok, if ok then "gembok terbuka" else "gembok belum terbuka")
		task.wait(1)
	end

	-- jatah 3 per malam: satu dari tiap tempat, atau yang termahal dulu
	local taken: { [string]: boolean } = {}
	while isAlive() and cfg.master and cfg.autoMaling and safe() and malingQuota() do
		local best, bestScore = nil, -1
		for _, piece in runtime:GetChildren() do
			local prompt = piece:FindFirstChild("TakePrompt")
			local kind = strAttr(piece, "Loot")
			if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled and gateReady(prompt) and strAttr(piece, "CutState") == "idle" then
				local loot = Config.MalingBesi.Loot[kind]
				local score = loot and loot.Price or 1
				if not cfg.malingExpensive and taken[kind] then
					score /= 1000
				end
				if score > bestScore then
					best, bestScore = { prompt = prompt, kind = kind }, score
				end
			end
		end
		if not best then
			mark("Maling Besi", nil, "semua titik sudah kosong, menunggu muncul lagi")
			break
		end
		if doCut(best.prompt, safe, hasLoot) then
			taken[best.kind] = true
			mark("Maling Besi", true, "ambil " .. best.kind)
			sellLoot(runtime)
		elseif not safe() then
			mark("Maling Besi", nil, "berhenti, sudah pagi atau mandor bangun")
			break
		else
			gateFail(best.prompt, 30)
			mark("Maling Besi", false, best.kind .. " tidak terambil")
		end
	end
end

-- ===================== TUKAR MATA UANG & REBIRTH =====================

local KUE_REWARD: any = nil
if Config.Seasonal then
	for _, reward in Config.Seasonal.Rewards do
		if reward.gems and not reward.once then
			KUE_REWARD = reward
		end
	end
end

-- Kue jahe dipakai lebih dulu, sisanya baru uang. Berhenti tepat ketika target sudah cukup.
function Jobs.exchange()
	local upg, cost = nextUpgrade("gems")
	if not upg then
		mark("Tukar Diamond", nil, if cfg.useGems then "tidak ada pembelian yang butuh diamond" else "nyalakan Pakai Diamond dulu")
		return
	end
	local start = numAttr(LocalPlayer, "Gems")
	if start >= cost then
		mark("Tukar Diamond", nil, "diamond sudah cukup untuk " .. upg.id)
		return
	end
	if KUE_REWARD and cfg.exchangeKue then
		while isAlive() and cfg.autoExchange and cfg.useGems and numAttr(LocalPlayer, "Gems") < cost and numAttr(LocalPlayer, "Chickens") >= KUE_REWARD.cost do
			local before = numAttr(LocalPlayer, "Gems")
			PlayerAction:FireServer("seasonal", "buy", KUE_REWARD.key)
			if not waitUntil(function()
				return numAttr(LocalPlayer, "Gems") > before
			end, 3) then
				break
			end
			task.wait(0.7)
		end
	end
	local need = cost - numAttr(LocalPlayer, "Gems")
	if need > 0 and cfg.exchangeCoins then
		-- upgrade yang dibeli dengan uang tetap didahulukan
		local coinUpgrade, coinCost = nextUpgrade("coins")
		local budget = spendable() - (if coinUpgrade then coinCost else 0)
		local qty = math.min(need, Config.maxExchange(math.max(0, budget), numAttr(LocalPlayer, "Gems")))
		if qty >= need and GemExchange then
			local ok, res = pcall(function()
				return GemExchange:InvokeServer(HttpService:GenerateGUID(false), qty)
			end)
			task.wait(0.5)
			if not ok or typeof(res) ~= "table" or res.result ~= "ok" then
				mark("Tukar Diamond", false, "ditolak server")
				return
			end
		end
	end
	local gained = numAttr(LocalPlayer, "Gems") - start
	local left = cost - numAttr(LocalPlayer, "Gems")
	if gained > 0 then
		mark("Tukar Diamond", true, string.format("+%d untuk %s, kurang %d", gained, upg.id, math.max(0, left)))
	else
		mark("Tukar Diamond", nil, string.format("menabung untuk %s, kurang %d diamond", upg.id, left))
	end
end

function Jobs.rebirth()
	local owned, total = upgradeProgress()
	local cabang = numAttr(LocalPlayer, "Cabang")
	local fee = Config.cabangFee(cabang)
	if total == 0 or owned < total then
		mark("Rebirth", nil, string.format("Upgrade syarat cabang %d/%d, belum semua", owned, total))
		return
	end
	if numAttr(LocalPlayer, "Coins") < fee then
		mark("Rebirth", nil, "menabung biaya Rp" .. formatNumber(fee))
		return
	end
	if not CabangAction or not gateReady("rebirth") or not leaveKos() then
		return
	end
	local prompt = findByName("CabangPrompt")
	local at = prompt and promptPos(prompt)
	if not at then
		mark("Rebirth", nil, "panel Buka Cabang belum dimuat")
		return
	end
	goTo(onFloor(at + Vector3.new(0, 0, 3)), at)
	local ok, res = pcall(function()
		return CabangAction:InvokeServer("open")
	end)
	local status = if ok and typeof(res) == "table" then tostring(res.status) else tostring(res)
	local success = status == "ok"
	if not success then
		gateFail("rebirth", 60)
	end
	mark("Rebirth", success, if success then "cabang ke-" .. tostring(cabang + 1) else "ditolak: " .. status)
	if success then
		task.wait(35) -- animasi crane dan warung baru dibangun
	end
end

-- ===================== HADIAH =====================

local lastPassSync = 0

local function claim(gate: string, note: string, ...: any)
	if not gateReady(gate) then
		return
	end
	PlayerAction:FireServer(...)
	gateFail(gate, 15)
	mark("Claim Hadiah", true, note)
	task.wait(0.5)
end

local function claimQuests()
	local ok, q = pcall(HttpService.JSONDecode, HttpService, strAttr(LocalPlayer, "Quests"))
	if not ok or typeof(q) ~= "table" then
		return
	end
	local function bucket(list: any, defs: any, kind: string): boolean
		if typeof(list) ~= "table" or #list == 0 or typeof(defs) ~= "table" then
			return false
		end
		local allClaimed = true
		for i, entry in list do
			if not entry.c then
				allClaimed = false
				for _, def in defs do
					if def.id == entry.id and (entry.p or 0) >= def.n then
						claim("q_" .. kind .. i, "quest " .. tostring(entry.id), "quest", kind, i)
					end
				end
			end
		end
		return allClaimed
	end
	if bucket(q.d, Config.Quests.Daily, "d") and not q.db then
		claim("q_db", "bonus quest harian", "quest", "db")
	end
	if bucket(q.w, Config.Quests.Weekly, "w") and not q.wb then
		claim("q_wb", "bonus quest mingguan", "quest", "wb")
	end
	if Config.Seasonal then
		bucket(q.e, Config.Seasonal.Quests, "e")
	end
	if typeof(q.ach) == "table" and typeof(q.life) == "table" then
		for _, ach in Config.Quests.Achievements do
			local nextTier = ach.tiers and ach.tiers[(q.ach[ach.id] or 0) + 1]
			if nextTier and (q.life[ach.stat] or 0) >= nextTier.n then
				claim("q_a" .. ach.id, "achievement " .. ach.id, "quest", "a", ach.id)
			end
		end
	end
end

local function runClaims(force: boolean?)
	local status = strAttr(LocalPlayer, "DataStatus")
	if status ~= "ready" and status ~= "temporary" then
		return
	end
	if (force or cfg.autoClaimDaily) and boolAttr(LocalPlayer, "DailyReady") then
		claim("daily", "hadiah login harian", "claimDaily")
	end
	if force or cfg.autoClaimTasks then
		for _, t in Config.Tasks.List do
			if not boolAttr(LocalPlayer, "TaskDone_" .. t.id) and numAttr(LocalPlayer, "Task_" .. t.id) >= t.target then
				claim("t_" .. t.id, "tugas " .. t.id, "claimTask", t.id)
			end
		end
	end
	if force or cfg.autoClaimQuests then
		claimQuests()
	end
	if (force or cfg.autoClaimPass) and (force or os.clock() - lastPassSync >= 15) then
		local tier = Config.passLevel(numAttr(LocalPlayer, "PassXp"))
		local premium = boolAttr(LocalPlayer, "PassPrem") and tier > numAttr(LocalPlayer, "PassP")
		if tier > numAttr(LocalPlayer, "PassT") or premium then
			lastPassSync = os.clock()
			claim("pass", "seasonal pass tier " .. tostring(tier), "pass", "sync")
		end
	end
	if force or cfg.autoClaimSocial then
		if boolAttr(LocalPlayer, "FreeKit") and gateReady("freekit") then
			ShopAction:FireServer("free")
			gateFail("freekit", 30)
			mark("Claim Hadiah", true, "free starter kit")
		end
		if numAttr(LocalPlayer, "JurAway") > 0 and gateReady("jurAway") then
			JuraganAction:FireServer("away")
			gateFail("jurAway", 30)
			mark("Claim Hadiah", true, "sewa kos saat offline")
		end
		if LocalPlayer:GetAttribute("CommunityGift") == false then
			claim("community", "hadiah komunitas", "communityGift")
		end
		if LocalPlayer:GetAttribute("LikeFavGift") == false then
			claim("likefav", "hadiah like & favorite", "likeFavGift")
		end
	end
end

function Jobs.advent()
	local market = Workspace:FindFirstChild("Market")
	if strAttr(market, "SeasonalId") == "" or numAttr(LocalPlayer, "SeasonalClaimDay") >= numAttr(market, "SeasonalDay") then
		return
	end
	local seasonal = Workspace:FindFirstChild("Seasonal")
	local prompt = seasonal and seasonal:FindFirstChild("ClaimPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") and gateReady(prompt) and firePrompt(prompt, 0.3) then
		gateFail(prompt, 30)
		mark("Claim Hadiah", true, "advent / pohon natal")
	end
end

local function runEvents()
	local market = Workspace:FindFirstChild("Market")
	if cfg.autoTreeTap then
		local launchAt = numAttr(market, "LaunchAt")
		local tree = Config.Seasonal and Config.Seasonal.Tree
		local remaining = launchAt - Workspace:GetServerTimeNow()
		if launchAt > 0 and tree and remaining > tree.LockAt and remaining <= tree.Seconds then
			PlayerAction:FireServer("treeTap", tree.MaxRate or 8)
		end
	end
	if cfg.autoBakul and gateReady("bakul") then
		local at = numAttr(LocalPlayer, "BakulAt")
		if at > 0 and Workspace:GetServerTimeNow() >= at then
			claim("bakul", "buka bakul seasonal", "seasonal", "bakul", "open")
		end
	end
	if cfg.autoWish and gateReady("wish") then
		PlayerAction:FireServer("wish", "active")
		gates["wish"] = { at = os.clock() + 10, delay = 10 }
	end
end

-- ===================== AFK =====================

local function nudge()
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end

connect(LocalPlayer.Idled, function()
	if cfg.antiAfk then
		nudge()
	end
end)

local lowPowerActive = false

local function applyLowPower()
	if cfg.lowPower == lowPowerActive then
		return
	end
	lowPowerActive = cfg.lowPower
	pcall(function()
		RunService:Set3dRenderingEnabled(not cfg.lowPower)
	end)
	pcall(setfpscap, if cfg.lowPower then 15 else 60)
end

table.insert(cleanups, function()
	if lowPowerActive then
		RunService:Set3dRenderingEnabled(true)
		setfpscap(60)
	end
end)

local rejoining = false

connect(GuiService.ErrorMessageChanged, function()
	if not cfg.autoRejoin or rejoining or not isAlive() or GuiService:GetErrorMessage() == "" then
		return
	end
	rejoining = true
	if isfile(MAIN_FILE) then
		pcall(queue_on_teleport, string.format("loadstring(readfile(%q))()", MAIN_FILE))
	end
	while isAlive() do
		task.wait(15)
		pcall(function()
			TeleportService:Teleport(game.PlaceId, LocalPlayer)
		end)
		task.wait(45)
	end
end)

-- ===================== TAMPILAN =====================

local RED, RED_DARK = Color3.fromRGB(255, 32, 48), Color3.fromRGB(120, 8, 18)
local BLACK, PANEL, WHITE = Color3.fromRGB(6, 6, 8), Color3.fromRGB(16, 14, 16), Color3.fromRGB(255, 255, 255)

local window = Rayfield:CreateWindow({
	name = HUB_NAME,
	subtitle = "Warung Madura • keenjittt",
	showName = HUB_NAME,
	sidebarLayout = true,
	theme = {
		WindowColor = ColorSequence.new(BLACK, Color3.fromRGB(20, 4, 7)),
		ShadowColor = RED_DARK,
		SurfaceStroke = RED_DARK,
		LiveAnimation = true,
		TitleFont = Font.fromEnum(Enum.Font.Michroma),
		Font = Font.fromEnum(Enum.Font.Jura),
		ContentColor = WHITE,
		TitlingColor = WHITE,
		ElementTextHoverColor = WHITE,
		ActionColor = RED,
		TabColor = WHITE,
		TabBackground = ColorSequence.new(RED, RED_DARK),
		TabStroke = ColorSequence.new(RED, WHITE),
		ElementGradient = ColorSequence.new(PANEL, BLACK),
		ElementStroke = Color3.fromRGB(70, 14, 22),
		ElementStrokeHover = RED,
		StatBackground = PANEL,
		AccentColor = RED,
		AccentStroke = RED,
		SliderBackground = Color3.fromRGB(34, 12, 16),
		SliderBackgroundHover = Color3.fromRGB(48, 14, 20),
		SliderProgress = ColorSequence.new(RED_DARK, RED),
		SliderStroke = RED_DARK,
		SliderHandle = WHITE,
		ToggleTrack = Color3.fromRGB(40, 16, 20),
		ToggleKnobOff = Color3.fromRGB(190, 190, 190),
		DropdownHighlight = RED,
		FieldBackground = PANEL,
		FieldGlow = RED,
		PlaceholderColor = Color3.fromRGB(150, 140, 142),
		NeutralButton = PANEL,
		NeutralButtonHover = Color3.fromRGB(44, 12, 18),
		NeutralButtonStroke = RED_DARK,
	},
	configuration = {
		autoSave = true,
		autoLoad = true,
		customFolder = FOLDER,
		fileName = "pengaturan",
	},
})

table.insert(cleanups, function()
	window:Unload()
end)

local uiReady = false
local toggles: { [string]: any } = {}

local function addToggle(tab: any, key: string, name: string, description: string?, onChange: (() -> ())?)
	toggles[key] = tab:CreateToggle({
		name = name,
		description = description,
		flag = key,
		value = cfg[key],
		callback = function(v)
			cfg[key] = v
			if onChange then
				onChange()
			end
		end,
	})
end

local function addSlider(tab: any, key: string, name: string, min: number, max: number, step: number, suffix: string, description: string?, onChange: (() -> ())?): any
	return tab:CreateSlider({
		name = name,
		description = description,
		flag = key,
		range = { min, max },
		increment = step,
		value = cfg[key],
		suffix = suffix,
		callback = function(v)
			cfg[key] = v
			if onChange then
				onChange()
			end
		end,
	})
end

-- Dashboard
local home = window:CreateTab({ name = "Dashboard", icon = "house" })
addToggle(home, "master", "Autofarm AFK (Saklar Utama)", "Matikan untuk menghentikan semua fitur sekaligus.")

local AFK_KEYS = {
	"master", "autoServe", "autoRushCashier", "autoSpecial", "autoTea", "autoLemon", "autoSusu", "autoSate", "autoJahe",
	"autoBuyBox", "autoCarryRestock", "autoBuySupply", "autoUpgrade", "autoHire", "autoWorkerUp", "autoWorkerOn",
	"autoRecipe", "autoKosUpgrade", "autoRent", "autoKosFix", "autoSleep", "autoCat", "autoAddress", "autoMaling", "autoStreet",
	"autoClaimDaily", "autoClaimTasks", "autoClaimQuests", "autoClaimPass", "autoClaimAdvent", "autoClaimSocial",
	"antiAfk", "antiStuck", "autoRejoin",
}
home:CreateButton({
	name = "Aktifkan Paket AFK Berminggu-minggu",
	description = "Menyalakan semua fitur, kecuali Rebirth dan pemakaian/penukaran Diamond.",
	callback = function()
		for _, key in AFK_KEYS do
			toggles[key]:Set(true)
		end
		window:Notify({ title = HUB_NAME, content = "Paket AFK aktif. Rebirth dan Diamond tetap sesuai pilihan Anda." })
	end,
})

local summaryText = home:CreateText({ name = "Hitungan Otomatis", text = "Memuat..." })
local rebirthText = home:CreateText({ name = "Pantauan Rebirth", text = "Memuat syarat cabang berikutnya..." })
local statusConsole = home:CreateConsole({ name = "Status Tiap Fitur", height = 220, text = "Menunggu data..." })
logConsole = home:CreateConsole({ name = "Log Aktivitas", height = 140, follow = true, maxLines = 150 })

-- Pelayanan
local serveTab = window:CreateTab({ name = "Pelayanan", icon = "shopping-cart" })
addToggle(serveTab, "autoServe", "Auto Serve Customer", "Ambil barang pesanan lalu kasih ke customer.")
addToggle(serveTab, "autoRushCashier", "Auto Bantu Kasir / Rush Hour", "Melayani saat kasir belum dibeli, dimatikan, atau event ramai berlangsung.")
addToggle(serveTab, "autoSpecial", "Auto Special Order", "Berdiri di depan pemesan sebelum memberi makanan.")
serveTab:CreateDivider({ text = "Kecepatan" })

local PRESETS = {
	["Aman - Rekomendasi (2 detik)"] = 2,
	["Sedang (1 detik)"] = 1,
	["Berisiko (0,3 detik)"] = 0.3,
}
local CUSTOM = "Atur Sendiri"
local presetDropdown: any, takeSlider: any, giveSlider: any

presetDropdown = serveTab:CreateDropdown({
	name = "Kategori Kecepatan",
	description = "Makin cepat makin mudah terlihat tidak wajar. Tidak ada kategori yang menjamin bebas banned.",
	flag = "speedPreset",
	options = { "Aman - Rekomendasi (2 detik)", "Sedang (1 detik)", "Berisiko (0,3 detik)", CUSTOM },
	value = "Aman - Rekomendasi (2 detik)",
	callback = function(selected)
		local seconds = PRESETS[if typeof(selected) == "table" then selected[1] else selected]
		if uiReady and seconds then
			takeSlider:Set(seconds)
			giveSlider:Set(seconds)
		end
	end,
})

-- nama kategori mengikuti angka slider
local function syncPreset()
	if not uiReady then
		return
	end
	local label = CUSTOM
	for name, seconds in PRESETS do
		if math.abs(cfg.takeDelay - seconds) < 0.01 and math.abs(cfg.giveDelay - seconds) < 0.01 then
			label = name
		end
	end
	presetDropdown:Set(label, true)
end
takeSlider = addSlider(serveTab, "takeDelay", "Jeda Mengambil Barang", 0.1, 10, 0.1, " detik", nil, syncPreset)
giveSlider = addSlider(serveTab, "giveDelay", "Jeda Memberi ke Customer", 0.1, 10, 0.1, " detik", nil, syncPreset)
addSlider(serveTab, "frontDistance", "Jarak di Depan Customer", 2, 8, 0.5, " stud")
addToggle(serveTab, "walkMode", "Jalan Kaki (Bukan Teleport)", "Lebih wajar tetapi lebih lambat, dan bisa gagal jika jalannya tertutup.")

-- Masak
local cookTab = window:CreateTab({ name = "Masak", icon = "flame" })
for _, r in RECIPES do
	addToggle(cookTab, r.key, "Auto Buat " .. r.label, "Minigame dikerjakan otomatis.")
end
addSlider(cookTab, "trayTarget", "Masak Jika Nampan Kurang Dari", 1, 20, 1, " pcs")

-- Stok
local stockTab = window:CreateTab({ name = "Stok", icon = "package" })
addToggle(stockTab, "autoBuyBox", "Auto Buy Stock", "Beli kotak ketika isi rak mencapai batas.")
addToggle(stockTab, "autoCarryRestock", "Auto Restock Rak", "Ambil kotak dari pallet lalu isi ke rak.")
addSlider(stockTab, "restockThreshold", "Restock Rak Saat Tersisa", 0, 30, 1, " pcs")

local productOptions = {}
for _, prod in Config.Products do
	table.insert(productOptions, prod.id)
end
stockTab:CreateDropdown({
	name = "Produk yang Di-restock",
	flag = "selectedProducts",
	multiSelect = true,
	options = productOptions,
	value = cfg.selectedProducts,
	callback = function(selected)
		if typeof(selected) == "table" then
			cfg.selectedProducts = selected
		end
	end,
})
stockTab:CreateDivider({ text = "Bahan: daging, lemon, susu, teh, dan lainnya" })
addToggle(stockTab, "autoBuySupply", "Auto Beli Bahan", "Contoh: batas 10 berarti baru dibeli ketika tersisa 10.")
addSlider(stockTab, "supplyTarget", "Beli Bahan Sampai", 5, 100, 1, " pcs")
for _, item in Config.Items do
	local id = item.id
	stockTab:CreateSlider({
		name = "Batas " .. (if typeof(item.name) == "string" then item.name else id),
		description = "0 = jangan beli bahan ini.",
		flag = "min_" .. id,
		range = { 0, 50 },
		increment = 1,
		value = cfg.itemMin[id],
		suffix = " pcs",
		callback = function(v)
			cfg.itemMin[id] = v
		end,
	})
end

-- Progres
local progTab = window:CreateTab({ name = "Progres", icon = "trending-up" })
addToggle(progTab, "autoUpgrade", "Auto Upgrade Warung", "Membeli yang termurah lebih dulu.")
addToggle(progTab, "autoHire", "Auto Beli Pekerja")
addToggle(progTab, "autoWorkerUp", "Auto Upgrade Pekerja")
addToggle(progTab, "autoWorkerOn", "Auto Aktifkan Pekerja", "Menyalakan lagi pekerja yang statusnya off.")
addToggle(progTab, "autoRecipe", "Auto Beli Resep", "Membeli resep yang syaratnya sudah terbuka.")
progTab:CreateInput({
	name = "Simpan Coins Minimal",
	description = "Batas bawah untuk upgrade, pekerja, dan resep. Modal stok selalu disisihkan otomatis.",
	flag = "reserveCoins",
	value = tostring(cfg.reserveCoins),
	numeric = true,
	min = 0,
	callback = function(text)
		cfg.reserveCoins = math.max(0, tonumber(text) or 0)
	end,
})
progTab:CreateDivider({ text = "Diamond & Rebirth" })
addToggle(progTab, "useGems", "Pakai Diamond untuk Upgrade / Pekerja", "Diamond akan dibelanjakan otomatis.")
addToggle(progTab, "autoExchange", "Auto Tukar ke Diamond Secukupnya", "Berhenti ketika cukup untuk pembelian berikutnya. Perlu opsi di atas.")
addToggle(progTab, "exchangeKue", "Tukar dari Kue Jahe", "25 kue jahe = 3 diamond. Dipakai lebih dulu.")
addToggle(progTab, "exchangeCoins", "Tukar dari Uang", "Rp100.000 = 1 diamond, hanya sebanyak kekurangannya.")
addToggle(progTab, "autoRebirth", "Auto Rebirth", "Hanya jika semua Expansion sudah dibeli. Uang dan upgrade warung akan ter-reset.")

-- Kos & kegiatan
local kosTab = window:CreateTab({ name = "Kos & Kegiatan", icon = "bed" })
addToggle(kosTab, "autoKosUpgrade", "Auto Upgrade Kos", "Beli kamar baru dan naikkan perabot kamar.")
addToggle(kosTab, "autoRent", "Auto Claim Uang Sewa")
addToggle(kosTab, "rentOnlyFull", "Tunggu Kotak Sewa Penuh")
addToggle(kosTab, "autoKosFix", "Auto Perbaiki Kos & Layani Permintaan", "Contoh: anak kos minta keripik, maka diambilkan.")
addSlider(kosTab, "kosPatrolMinutes", "Cek Kos Setiap", 2, 30, 1, " menit")
kosTab:CreateDivider({ text = "Kegiatan" })
addToggle(kosTab, "autoSleep", "Auto Tidur Jika Capek", "Tidur di kamar kos memberi bonus uang +10%. Game membatasi 3 kali sehari.")
addToggle(kosTab, "autoCat", "Auto Kasih Makan Kucing")
addToggle(kosTab, "autoAddress", "Auto Antar Alamat yang Salah")
addToggle(kosTab, "autoStreet", "Auto Event Jalanan", "Sekring mati lampu, sampah kerja bakti, kado Santa, dan menangkap maling.")
kosTab:CreateDivider({ text = "Maling Besi" })
addToggle(kosTab, "autoMaling", "Auto Maling Besi", "Malam hari saat mandor tidur: pipa, besi beton, dan tembaga, lalu dijual.")
addToggle(kosTab, "malingExpensive", "Utamakan yang Termahal", "Game membatasi 3 barang per malam. Mati = satu dari tiap tempat.")
addSlider(kosTab, "malingCutDelay", "Lama Minigame Potong", 2.5, 10, 0.5, " detik")

-- Hadiah
local giftTab = window:CreateTab({ name = "Hadiah", icon = "gift" })
addToggle(giftTab, "autoClaimDaily", "Auto Claim Login Harian")
addToggle(giftTab, "autoClaimTasks", "Auto Claim Tugas")
addToggle(giftTab, "autoClaimQuests", "Auto Claim Quest & Achievement")
addToggle(giftTab, "autoClaimPass", "Auto Claim Seasonal Pass")
addToggle(giftTab, "autoClaimAdvent", "Auto Claim Advent / Pohon Natal")
addToggle(giftTab, "autoClaimSocial", "Auto Claim Free Kit & Hadiah Sosial")
giftTab:CreateButton({
	name = "Claim Semua Sekarang",
	callback = function()
		task.spawn(function()
			pcall(runClaims, true)
			window:Notify({ title = HUB_NAME, content = "Pengecekan hadiah selesai." })
		end)
	end,
})
giftTab:CreateDivider({ text = "Event" })
addToggle(giftTab, "autoTreeTap", "Auto Tap Pohon Natal")
addToggle(giftTab, "autoBakul", "Auto Buka Bakul Seasonal")
addToggle(giftTab, "autoWish", "Auto Wish Tree")

-- AFK & alat
local afkTab = window:CreateTab({ name = "AFK & Alat", icon = "moon" })
addToggle(afkTab, "antiAfk", "Anti-AFK", "Mencegah keluar otomatis setelah 20 menit diam.")
addToggle(afkTab, "autoRejoin", "Auto Rejoin Saat Terputus", "Masuk lagi otomatis. Simpan script di workspace/" .. MAIN_FILE .. " supaya ikut terbuka.")
addToggle(afkTab, "antiStuck", "Anti Macet", "Respawn jika barang yang dibawa tidak terlepas selama 3 menit.")
addToggle(afkTab, "lowPower", "Mode Hemat (Layar Game Mati)", "Mengurangi beban PC saat ditinggal lama.", applyLowPower)
afkTab:CreateDivider({ text = "Alat" })
afkTab:CreateButton({
	name = "Teleport ke Warung Sendiri",
	callback = function()
		local plot = getPlot()
		local spawnPart = plot and plot:FindFirstChild("OwnerSpawn")
		local hrp = getCharacter()
		if hrp and spawnPart and spawnPart:IsA("BasePart") then
			hrp.CFrame = spawnPart.CFrame + Vector3.new(0, 3, 0)
		end
	end,
})
afkTab:CreateButton({
	name = "Tutup Hub",
	callback = function()
		genv.__warung_hub_cleanup()
	end,
})

-- Credit
local creditTab = window:CreateTab({ name = "Credit", icon = "heart" })
creditTab:CreateText({ name = HUB_NAME, text = "Instagram: keenjittt" })
creditTab:CreateText({
	name = "Note",
	text = "Semuanya buatan AI. Jika ada kesalahan atau mungkin bug, maka mohon dimaafin.",
})

-- Judul neon bergerak: gradasi merah-putih digeser di atas teks nama hub
task.spawn(function()
	task.wait(1)
	local roots: { Instance } = {}
	local ok, hidden = pcall(gethui)
	if ok and hidden then
		table.insert(roots, hidden)
	end
	pcall(function()
		table.insert(roots, game:GetService("CoreGui"))
	end)
	local gradients: { UIGradient } = {}
	local done: { [Instance]: boolean } = {}
	for _, root in roots do
		pcall(function()
			for _, d in root:GetDescendants() do
				-- Judul saat menu dilipat memakai TextTransparency; garis neon tetap terlihat jika dipasang di sana.
				if d:IsA("TextLabel") and d.Text == HUB_NAME and not d:FindFirstAncestor("CollapsedText") and not done[d] then
					done[d] = true
					d.TextColor3 = WHITE
					local gradient = Instance.new("UIGradient")
					gradient.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, RED),
						ColorSequenceKeypoint.new(0.4, RED),
						ColorSequenceKeypoint.new(0.5, WHITE),
						ColorSequenceKeypoint.new(0.6, RED),
						ColorSequenceKeypoint.new(1, RED),
					})
					gradient.Parent = d
					local glow = Instance.new("UIStroke")
					glow.Color = RED
					glow.Thickness = 1
					glow.Transparency = 0.7
					glow.Parent = d
					table.insert(gradients, gradient)
				end
			end
		end)
	end
	while isAlive() and #gradients > 0 do
		local offset = Vector2.new((os.clock() * 0.6) % 2 - 1, 0)
		for _, gradient in gradients do
			gradient.Offset = offset
		end
		task.wait(0.04)
	end
end)

-- ===================== PENJADWAL =====================
-- Semua aksi yang menggerakkan karakter antre di satu loop, jadi tidak saling rebutan.

type Job = { name: string, run: () -> (), on: () -> boolean, every: number, limit: number, nextRun: number }

local function job(name: string, run: () -> (), every: number, limit: number, ...: string): Job
	local keys = { ... }
	return {
		name = name,
		run = run,
		every = every,
		limit = limit,
		nextRun = -math.huge,
		on = function()
			for _, key in keys do
				if cfg[key] then
					return true
				end
			end
			return false
		end,
	}
end

local function runBounded(j: Job): boolean
	local finished = false
	local thread = task.spawn(function()
		local ok, err = pcall(j.run)
		if not ok then
			addLog(j.name .. " error: " .. tostring(err))
		end
		finished = true
	end)
	local deadline = os.clock() + j.limit
	while not finished and isAlive() and os.clock() < deadline do
		task.wait()
	end
	local status = "Antrean " .. j.name
	if finished then
		stats.feature[status] = nil
		return true
	end
	pcall(task.cancel, thread)
	if isAlive() then
		mark(status, nil, "Aksi belum selesai, dijadwalkan ulang")
	end
	return false
end

local function runLoop(jobs: { Job }, rest: number)
	task.spawn(function()
		while isAlive() do
			if cfg.master and uiReady then
				for _, j in jobs do
					if not isAlive() or not cfg.master then
						break
					end
					if j.on() and os.clock() >= j.nextRun then
						local finished = runBounded(j)
						j.nextRun = os.clock() + (if finished then j.every else math.max(j.every, 20))
					end
				end
			end
			task.wait(rest)
		end
	end)
end

-- urutan = prioritas
runLoop({
	job("Tidur", Jobs.sleep, 5, 90, "autoSleep"),
	job("Order Spesial", Jobs.special, 0.5, 60, "autoSpecial", "autoCat", "autoAddress"),
	job("Event Jalanan", Jobs.street, 3, 60, "autoStreet"),
	job("Auto Serve", Jobs.serve, 0.3, 60, "autoServe", "autoRushCashier"),
	job("Isi Rak", Jobs.fillShelves, 1, 45, "autoCarryRestock"),
	job("Masak", function()
		Jobs.cook()
	end, 2, 60, "autoTea", "autoLemon", "autoSusu", "autoSate", "autoJahe", "autoKalkun"),
	job("Urus Kos", Jobs.kos, 5, 180, "autoKosFix", "autoRent", "autoKosUpgrade"),
	job("Maling Besi", Jobs.maling, 15, 240, "autoMaling"),
	job("Hadiah Advent", Jobs.advent, 30, 30, "autoClaimAdvent"),
	job("Tukar Diamond", Jobs.exchange, 60, 90, "autoExchange"),
	job("Rebirth", Jobs.rebirth, 30, 60, "autoRebirth"),
}, 0.2)

runLoop({
	job("Beli Stok", Jobs.buyBoxes, 1, 60, "autoBuyBox"),
	job("Beli Bahan", Jobs.buySupplies, 1.5, 60, "autoBuySupply"),
	job("Upgrade Warung", Jobs.upgrades, 2, 20, "autoUpgrade", "autoHire"),
	job("Upgrade Pekerja", Jobs.workerUpgrades, 2, 20, "autoWorkerUp"),
	job("Beli Resep", Jobs.recipes, 3, 20, "autoRecipe"),
	job("Aktifkan Pekerja", Jobs.workersOn, 5, 20, "autoWorkerOn"),
	job("Klaim Hadiah", function()
		runClaims(false)
	end, 3, 60, "autoClaimDaily", "autoClaimTasks", "autoClaimQuests", "autoClaimPass", "autoClaimSocial"),
	job("Event Musiman", runEvents, 1, 10, "autoTreeTap", "autoBakul", "autoWish"),
}, 0.5)

local rebirthRate = { cabang = numAttr(LocalPlayer, "Cabang"), since = stats.startedAt, coins = lastCoins }

local function updateRebirthDashboard()
	local cabang = numAttr(LocalPlayer, "Cabang")
	local balance = numAttr(LocalPlayer, "Coins")
	local now = os.clock()
	if rebirthRate.cabang ~= cabang then
		rebirthRate = { cabang = cabang, since = now, coins = balance }
	end

	local missing: { string } = {}
	local owned, total, stagesOwned, stagesTotal = upgradeProgress(missing)
	local fee = Config.cabangFee(cabang)
	local shortfall = math.max(0, fee - balance)
	local seconds = now - rebirthRate.since
	local netPerSecond = if seconds >= 60 then (balance - rebirthRate.coins) / seconds else 0
	local etaSeconds = if netPerSecond > 0 then math.ceil(shortfall / netPerSecond) else 0
	local eta = if shortfall == 0 then "saldo sudah cukup"
		elseif etaSeconds >= 60 then "sekitar " .. formatTime(etaSeconds)
		elseif etaSeconds > 0 then "kurang dari 1 menit"
		elseif seconds < 60 then "menghitung pemasukan bersih"
		else "menunggu saldo bertambah"
	local status = if not cfg.autoRebirth then "Auto Rebirth OFF"
		elseif not cfg.master then "Saklar utama OFF"
		elseif total == 0 then "Data Expansion belum tersedia"
		elseif owned < total then "Menunggu Expansion"
		elseif shortfall > 0 then "Menabung biaya cabang"
		elseif not CabangAction then "Buka Cabang belum tersedia"
		elseif not gateReady("rebirth") then "Menunggu percobaan ulang"
		else "Syarat terpenuhi, menunggu giliran Auto Rebirth"

	local lines = {
		string.format("Target Cabang %d | %s", cabang + 1, status),
		if stagesTotal > 0 then string.format("Expansion %d/%d tahap", stagesOwned, stagesTotal) else "Tahap Expansion belum tersedia",
		string.format("Upgrade syarat cabang %d/%d", owned, total),
		string.format("Saldo Rp%s / Rp%s | Kurang Rp%s", formatNumber(balance), formatNumber(fee), formatNumber(shortfall)),
		"Perkiraan saldo cukup: " .. eta,
	}
	if #missing > 0 then
		table.insert(lines, 4, "Belum dibeli: " .. table.concat(missing, ", "))
	end
	rebirthText:Set(table.concat(lines, "\n"))
end

local function updateDashboard()
	local elapsed = os.clock() - stats.startedAt
	local perHour = stats.earned / math.max(elapsed, 60) * 3600
	local lines = {
		string.format("Durasi: %s", formatTime(elapsed)),
		string.format("Coins: Rp%s | Diamond: %s", formatNumber(numAttr(LocalPlayer, "Coins")), formatNumber(numAttr(LocalPlayer, "Gems"))),
		string.format("Masuk: Rp%s | Keluar: Rp%s", formatNumber(stats.earned), formatNumber(stats.spent)),
		string.format("Rata-rata: Rp%s per jam | per hari: Rp%s", formatNumber(perHour), formatNumber(perHour * 24)),
		string.format("Customer dilayani script: %d | kasir: %d | Aksi: %d", stats.served, stats.servedByWorker, stats.actions),
	}
	local upg, cost = nextUpgrade("coins")
	if upg then
		local left = cost - spendable()
		local eta = if left <= 0
			then "siap dibeli"
			elseif perHour > 0 then "sekitar " .. formatTime(left / perHour * 3600)
			else "menghitung"
		table.insert(lines, string.format("Target berikutnya: %s Rp%s (%s)", upg.id, formatNumber(cost), eta))
	end
	summaryText:Set(table.concat(lines, "\n"))
	updateRebirthDashboard()

	local names = {}
	for name in stats.feature do
		table.insert(names, name)
	end
	table.sort(names)
	local rows = {}
	for _, name in names do
		local f = stats.feature[name]
		table.insert(rows, string.format("%s | berhasil %d, gagal %d | %s", name, f.ok, f.fail, f.note))
	end
	if #rows > 0 then
		statusConsole:Set(table.concat(rows, "\n"))
	end
end

local promptsDisabledSince: number? = nil
local function recoverInteractionPrompts()
	local root, humanoid = getCharacter()
	local camera = Workspace.CurrentCamera
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("WarungHud")
	if ProximityPromptService.Enabled or not cfg.master or boolAttr(LocalPlayer, "InMenu")
		or not root or root.Anchored or not humanoid or humanoid.WalkSpeed <= 0
		or not camera or camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= humanoid
		or not playerGui or not hud or not hud:IsA("ScreenGui") or not hud.Enabled then
		promptsDisabledSince = nil
		return
	end
	for _, name in { "WarungLoad", "TutorialFocus", "EsTehPrepGui", "SatePrepGui", "TurkeyPrepGui", "MalingCutGui" } do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			promptsDisabledSince = nil
			return
		end
	end
	local now = os.clock()
	local since = promptsDisabledSince or now
	promptsDisabledSince = since
	if now - since >= 9 then
		ProximityPromptService.Enabled = true
		promptsDisabledSince = nil
		addLog("Prompt interaksi pulih setelah layar permainan kembali normal")
	end
end

task.spawn(function()
	local lastNudge, carrySince, lastCarry = os.clock(), os.clock(), ""
	while isAlive() do
		recoverInteractionPrompts()
		pcall(updateDashboard)
		local now = os.clock()
		if cfg.antiAfk and now - lastNudge >= 300 then
			lastNudge = now
			nudge()
		end
		local current = carrying() .. strAttr(LocalPlayer, "CarryingProduct")
		if current ~= lastCarry or carrying() == "" then
			lastCarry, carrySince = current, now
		elseif cfg.master and cfg.antiStuck and now - carrySince > 180 then
			carrySince = now
			local _, hum = getCharacter()
			if hum then
				addLog("Anti Macet: barang tidak terlepas, respawn")
				hum.Health = 0
			end
		end
		task.wait(3)
	end
end)

-- beri waktu Rayfield memuat pengaturan tersimpan sebelum fitur berjalan
task.delay(2, function()
	uiReady = true
	applyLowPower()
	addLog("Hub aktif di " .. strAttr(LocalPlayer, "PlotName"))
	window:Notify({ title = HUB_NAME, content = "Berhasil dimuat. Cek Dashboard untuk status tiap fitur." })
end)

--[[
    X-PANEL HUB: AUTOTOUCH + NEMPEL + ESP + FITUR + ADD BUTTON + TONTON + TIMING
    Satu LocalScript -> StarterPlayer > StarterPlayerScripts
    Mesin (logika) tiap fitur tetap sama, hanya tampilannya yang diperbarui.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local ACCENT = Color3.fromRGB(88, 166, 255) -- satu-satunya warna aksen (biru lembut)
local WHITE = Color3.new(1, 1, 1)

local function new(class, props, parent)
    local o = Instance.new(class)

    for k, v in pairs(props) do
        o[k] = v
    end

    if parent then
        o.Parent = parent
    end

    return o
end

local function round(o, r)
    return new("UICorner", {
        CornerRadius = UDim.new(0, r)
    }, o)
end

----------------------------------------------------------------------
-- 1. MESIN AUTOTOUCH (tidak diubah)
----------------------------------------------------------------------

local AT = {
    on = false,
    delay = 0,
    names = {"", ""},
    targets = {},
    seen = {},
    lastScan = 0,
    nextAt = 0,
    idx = 1,
    scanId = 0,
    status = "OFF",
    warnUntil = 0
}

local function hasTouch(part)
    return part:IsA("BasePart")
        and part:FindFirstChildOfClass("TouchTransmitter") ~= nil
end

local function wanted()
    local want, any = {}, false

    for _, n in ipairs(AT.names) do
        if n ~= "" then
            want[n:lower()] = true
            any = true
        end
    end

    return want, any
end

local function consider(inst)
    local char = player.Character

    local function add(p)
        if not AT.seen[p] and not (char and p:IsDescendantOf(char)) then
            AT.seen[p] = true
            AT.targets[#AT.targets + 1] = p
        end
    end

    if hasTouch(inst) then
        add(inst)
    elseif inst:IsA("Model") or inst:IsA("Folder") then
        for _, d in ipairs(inst:GetDescendants()) do
            if hasTouch(d) then
                add(d)
            end
        end
    end
end

local function scan()
    AT.scanId += 1

    local id = AT.scanId
    local want, any = wanted()

    AT.targets = {}
    AT.seen = {}
    AT.idx = 1
    AT.lastScan = os.clock()

    if not any then return end

    task.spawn(function()
        local n = 0

        for _, inst in ipairs(workspace:GetDescendants()) do
            if AT.scanId ~= id then
                return
            end

            if want[inst.Name:lower()] then
                consider(inst)
            end

            n += 1

            if n % 1500 == 0 then
                task.wait()
            end
        end
    end)
end

workspace.DescendantAdded:Connect(function(inst)
    if not AT.on then return end

    local want = wanted()

    if inst:IsA("TouchTransmitter") then
        local p = inst.Parent

        if p and want[p.Name:lower()] then
            consider(p)
        end

    elseif want[inst.Name:lower()] then
        consider(inst)
    end
end)

local function step()
    if not AT.on then return end

    local fti = firetouchinterest

    if typeof(fti) ~= "function" then
        AT.status = "Tak didukung"
        return
    end

    local now = os.clock()

    if now < AT.nextAt then return end

    AT.nextAt = now + AT.delay

    local _, any = wanted()

    if not any then
        AT.status = "Isi nama dulu"
        return
    end

    local char = player.Character

    local root = char and (
        char:FindFirstChild("HumanoidRootPart")
        or char:FindFirstChildWhichIsA("BasePart")
    )

    if not root then
        AT.status = "Menunggu karakter"
        return
    end

    if now - AT.lastScan > 10 then
        scan()
    end

    local list = AT.targets
    local n = #list

    AT.status = "Aktif"

    if n == 0 then return end

    local budget = (AT.delay <= 0) and 0.006 or 0.012
    local t0 = os.clock()

    local i = AT.idx

    if i > n then
        i = 1
    end

    local done = 0

    while done < n do
        local part = list[i]

        if part and part.Parent then
            pcall(fti, root, part, 0)
            pcall(fti, root, part, 1)
        end

        i += 1

        if i > n then
            i = 1
        end

        done += 1

        if os.clock() - t0 > budget then
            break
        end
    end

    AT.idx = i
end

RunService.Heartbeat:Connect(step)

----------------------------------------------------------------------
-- 2. MESIN NEMPEL (logika tidak diubah)
----------------------------------------------------------------------

local JARAK = 1.1 -- jarak di belakang player (stud)

local target = nil
local posisiAwal = nil
local collisionBackup = {}
local NC = {on = false} -- Noclip (dipakai juga oleh tab Fitur)

local function rootDari(p)
    local char = p and p.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        return char:FindFirstChild("HumanoidRootPart"), hum, char
    end
end

local function lepas(kembali)
    target = nil

    for part, bisa in pairs(collisionBackup) do
        if part.Parent then part.CanCollide = bisa end
    end
    table.clear(collisionBackup)

    local root = rootDari(player)
    if kembali and root and posisiAwal then
        root.CFrame = posisiAwal -- balik ke tempat sebelum nempel
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    posisiAwal = nil
end

local function nempel(p)
    local root, hum = rootDari(player)
    if not root or not rootDari(p) then return end
    posisiAwal = posisiAwal or root.CFrame -- simpan sekali saja walau ganti target
    hum.Sit = false
    target = p
end

-- tabrakan dimatikan supaya tidak saling dorong
RunService.Stepped:Connect(function()
    if not target and not NC.on then return end
    local root, _, char = rootDari(player)
    if not root then return end

    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if collisionBackup[part] == nil then collisionBackup[part] = part.CanCollide end
            part.CanCollide = false
        end
    end
end)

RunService.Heartbeat:Connect(function()
    if not target then return end
    local root = rootDari(player)
    local tRoot = rootDari(target)
    if not root then return end
    if not tRoot then return end -- tunggu target respawn

    root.CFrame = tRoot.CFrame * CFrame.new(0, 0, JARAK)
    root.AssemblyLinearVelocity = tRoot.AssemblyLinearVelocity
    root.AssemblyAngularVelocity = Vector3.zero
end)

Players.PlayerRemoving:Connect(function(p)
    if target == p then lepas(true) end
end)

player.CharacterRemoving:Connect(function()
    posisiAwal = nil
    lepas(false)
end)

----------------------------------------------------------------------
-- 3. MESIN ESP (Outline, Box, Nama Player)
----------------------------------------------------------------------

local ES = {
    outline = false,
    box = false,
    name = false,
    color = WHITE
}

local COLORS = {
    {"Hitam", Color3.fromRGB(0, 0, 0), WHITE},
    {"Putih", Color3.fromRGB(255, 255, 255), Color3.new(0, 0, 0)},
    {"Biru", Color3.fromRGB(0, 120, 255), WHITE},
    {"Hijau", Color3.fromRGB(0, 255, 100), Color3.new(0, 0, 0)}
}

local espFolder = new("Folder", {Name = "ESPObjects"}, workspace.CurrentCamera)
local espData = {}

-- Pengaturan hemat performa (HP low-end)
local SYNC_RATE = 0.3 -- cek pasang/lepas objek ESP: ~3x per detik

local function dropField(d, k)
    if d[k] then
        d[k]:Destroy()
        d[k] = nil
    end
end

-- warna garis tepi teks nama supaya selalu kontras dengan warna ESP
local function nameStrokeFor(c)
    return (c.R + c.G + c.B < 0.6) and WHITE or Color3.new(0, 0, 0)
end

local function dropAll(p)
    local d = espData[p]
    if not d then return end

    dropField(d, "hl")
    dropField(d, "bill")
    dropField(d, "nameGui")
    d.stroke = nil
    d.nameLbl = nil
    d.root = nil
    d.char = nil
end

-- Dipanggil jarang (bukan tiap frame): pasang/lepas objek sesuai mode
local function sync(p)
    if p == player then return end

    local char = p.Character
    local d = espData[p]

    if not char or not char.Parent or not (ES.outline or ES.box or ES.name) then
        dropAll(p)
        return
    end

    if not d then
        d = {}
        espData[p] = d
    end

    if d.char ~= char then
        dropAll(p)
        d.char = char
    end

    local root = char:FindFirstChild("HumanoidRootPart")
    d.root = root

    -- Outline
    if ES.outline then
        if not d.hl then
            d.hl = new("Highlight", {
                Adornee = char,
                FillTransparency = 1,
                OutlineTransparency = 0,
                OutlineColor = ES.color,
                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            }, espFolder)
        end
    else
        dropField(d, "hl")
    end

    -- Box
    if ES.box and root then
        if not d.bill or d.bill.Adornee ~= root then
            dropField(d, "bill")

            d.bill = new("BillboardGui", {
                Adornee = root,
                AlwaysOnTop = true,
                Size = UDim2.fromScale(4, 6),
                ResetOnSpawn = false
            }, player.PlayerGui)

            local fr = new("Frame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                BorderSizePixel = 0
            }, d.bill)

            d.stroke = new("UIStroke", {
                Color = ES.color,
                Thickness = 1.5,
                ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            }, fr)
        end
    else
        dropField(d, "bill")
        d.stroke = nil
    end

    -- Nama player (di atas kepala)
    if ES.name and root then
        local head = char:FindFirstChild("Head") or root

        if not d.nameGui or d.nameGui.Adornee ~= head then
            dropField(d, "nameGui")

            d.nameGui = new("BillboardGui", {
                Adornee = head,
                AlwaysOnTop = true,
                Size = UDim2.fromOffset(140, 22),
                StudsOffset = Vector3.new(0, 2, 0),
                ResetOnSpawn = false
            }, player.PlayerGui)

            d.nameLbl = new("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                Text = p.DisplayName,
                TextColor3 = ES.color,
                TextStrokeColor3 = nameStrokeFor(ES.color),
                TextStrokeTransparency = 0.2,
                TextSize = 14,
                Font = Enum.Font.GothamBold,
                TextTruncate = Enum.TextTruncate.AtEnd
            }, d.nameGui)
        end

        if d.nameLbl and d.nameLbl.Text ~= p.DisplayName then
            d.nameLbl.Text = p.DisplayName
        end
    else
        dropField(d, "nameGui")
        d.nameLbl = nil
    end
end

local function syncAll()
    for _, p in ipairs(Players:GetPlayers()) do
        sync(p)
    end
end

local function applyColor()
    for _, d in pairs(espData) do
        if d.hl then d.hl.OutlineColor = ES.color end
        if d.stroke then d.stroke.Color = ES.color end

        if d.nameLbl then
            d.nameLbl.TextColor3 = ES.color
            d.nameLbl.TextStrokeColor3 = nameStrokeFor(ES.color)
        end
    end
end

local syncAcc = 0

RunService.Heartbeat:Connect(function(dt)
    syncAcc += dt

    if syncAcc < SYNC_RATE then return end

    syncAcc = 0
    syncAll()
end)

Players.PlayerRemoving:Connect(function(p)
    dropAll(p)
    espData[p] = nil
end)

-- Karakter baru (respawn / pemain baru) langsung dipasang, tanpa nunggu siklus berikutnya
local function watchChar(p)
    if p == player then return end

    p.CharacterAdded:Connect(function(char)
        char:WaitForChild("HumanoidRootPart", 5)
        sync(p)
    end)

    p.CharacterRemoving:Connect(function()
        dropAll(p)
    end)
end

Players.PlayerAdded:Connect(watchChar)
for _, p in ipairs(Players:GetPlayers()) do watchChar(p) end


----------------------------------------------------------------------
-- 4. MESIN FITUR (Infinity Jump, Noclip, Wallhop, God Mode, Anti Knockback)
----------------------------------------------------------------------

local FeatureApply = {}

do

local getgenv = getgenv or function() return _G end -- supaya tetap jalan tanpa executor
local Workspace = game:GetService("Workspace")

----------------------------------------------------------------
-- INFINITY JUMP: tiap TEKAN = 1 lompatan, ditahan tidak berulang
----------------------------------------------------------------
local IJ = {on = false}
local FLY = {on = false}

local function ijJump()
    if not IJ.on then return end

    local _, hum = rootDari(player)

    if hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end

-- InputBegan hanya jalan sekali per tekan (tidak repeat saat ditahan)
UIS.InputBegan:Connect(function(i, processed)
    if processed then return end

    if i.KeyCode == Enum.KeyCode.Space
    or i.KeyCode == Enum.KeyCode.ButtonA then
        ijJump()
    end
end)

-- Tombol lompat di HP
task.spawn(function()
    local tg = player:WaitForChild("PlayerGui"):WaitForChild("TouchGui", 15)
    local tcf = tg and tg:WaitForChild("TouchControlFrame", 5)
    local btn = tcf and tcf:WaitForChild("JumpButton", 5)

    if btn then
        btn.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.Touch then
                ijJump()
            end
        end)
    end
end)

----------------------------------------------------------------
-- NOCLIP (memakai tabel backup yang sama dengan Nempel)
----------------------------------------------------------------
local function setNoclip(on)
    NC.on = on

    if not on and not target then
        for part, bisa in pairs(collisionBackup) do
            if part.Parent then part.CanCollide = bisa end
        end
        table.clear(collisionBackup)
    end
end

----------------------------------------------------------------
-- AUTO WALLHOP (kode kamu, dilengkapi bagian akhirnya)
----------------------------------------------------------------
local WH = {on = false}

-- Global config so u can change this later on without Re-Executing, copy paste if necesary
getgenv().Wallhop_Config = {
	wallCheckDistance = 2.5,   -- ray length (studs)
	jumpCooldown      = 0.3,  -- seconds between hops, usualy should be larger than flick duration
	flickAngle        = 60,    -- degerees
	flickDuration     = 0.25,  -- duration of hop sequence or smth
	autoWallHop       = true,
	requireVertical   = true,  -- self explanatory

	-- seam detection
	sampleBand        = 1.2,   -- up/down step sample rate
	sampleCount       = 9,     -- vertical samples per direction
	seamTolerance     = 0.6,   -- max distance of intercestion from legs (studs)
	directions        = 8,     -- horizontal ray directions
}

-- States
local character, humanoid, hrp
local lastJumpTime = 0
local flick = { active = false, t = 0, baseYaw = 0 }

-- Raycasts
local rayParams = RaycastParams.new()
do
	local ok, ft = pcall(function() return Enum.RaycastFilterType.Exclude end)
	rayParams.FilterType = ok and ft or Enum.RaycastFilterType.Blacklist
	rayParams.IgnoreWater = true
end

-- Precompute horizontal ray directions (full circle)
local RAY_DIRS = {}
for i = 0, getgenv().Wallhop_Config.directions - 1 do
	local a = (i / getgenv().Wallhop_Config.directions) * math.pi * 2
	RAY_DIRS[i + 1] = Vector3.new(math.cos(a), 0, math.sin(a))
end

-- Math funcs
local function normalizeAngle(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function getYaw(cf) local l = cf.LookVector return math.atan2(-l.X, -l.Z) end
local function smoothstep(s) s = math.clamp(s, 0, 1) return s * s * (3 - 2 * s) end

local function setYawAbsolute(yaw)
	local cf, pos = hrp.CFrame, hrp.CFrame.Position
	local delta = normalizeAngle(yaw - getYaw(cf))
	if math.abs(delta) < 1e-4 then return end
	local lv, av = hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity
	hrp.CFrame = CFrame.new(pos) * CFrame.Angles(0, delta, 0) * (cf - pos)
	hrp.AssemblyLinearVelocity  = lv
	hrp.AssemblyAngularVelocity = av
end

-- Y lev of char's feet
local function getFeetY()
	return hrp.Position.Y - hrp.Size.Y * 0.5 - (humanoid.HipHeight or 0)
end

--[[
SEAM DETECTION:

For each horizontal direction, sample the wall at several
Y heights around the legs. A seam is detected when two
ADJACENT samples (with no gap between them) hit DIFFERENT
parts, and the seam is within seamTolerance of the feet.

]]
local function isWallHit(result)
	if not result or not result.Instance or not result.Instance.CanCollide then
		return false
	end
	if getgenv().Wallhop_Config.requireVertical and math.abs(result.Normal.Y) >= 0.35 then
		return false
	end
	return true
end

local function findSeam()
	local origin = hrp.Position
	local feetY  = getFeetY()

	local halfBand = getgenv().Wallhop_Config.sampleBand
	local n        = getgenv().Wallhop_Config.sampleCount
	local step     = (halfBand * 2) / (n - 1)

	for _, dir in ipairs(RAY_DIRS) do
		local prevPart, prevY = nil, nil

		for k = 1, n do
			local y = feetY - halfBand + step * (k - 1)
			local o = Vector3.new(origin.X, y, origin.Z)
			local r = Workspace:Raycast(o, dir * getgenv().Wallhop_Config.wallCheckDistance, rayParams)

			if isWallHit(r) then
				local part = r.Instance

				if prevPart and part ~= prevPart then
					-- seam detec
					local seamY = (prevY + y) * 0.5
					if math.abs(seamY - feetY) <= getgenv().Wallhop_Config.seamTolerance then
						return true
					end
				end

				prevPart = part
				prevY    = y
			else
				-- unless intersection we hop, we didnt get intersection
				prevPart, prevY = nil, nil
			end
		end
	end

	return false
end

-- Frames
local function startFlick()
	if flick.active then return end
	flick.active  = true
	flick.t       = 0
	flick.baseYaw = getYaw(hrp.CFrame)
	humanoid.AutoRotate = false
end

local function updateFlick(dt)
	if not flick.active then return end

	flick.t = flick.t + dt
	local a = math.clamp(flick.t / getgenv().Wallhop_Config.flickDuration, 0, 1)
	local angle = math.rad(getgenv().Wallhop_Config.flickAngle)

	local offset
	if a < 1/3 then
		offset = -angle * smoothstep(a * 3)
	elseif a < 2/3 then
		offset = -angle + (2 * angle) * smoothstep((a - 1/3) * 3)
	else
		offset = angle - angle * smoothstep((a - 2/3) * 3)
	end

	setYawAbsolute(flick.baseYaw + offset)

	if a >= 1 then
		flick.active = false
		setYawAbsolute(flick.baseYaw)
		humanoid.AutoRotate = true
	end
end

-- Char binder
local function onCharacter(char)
	character = char
	humanoid  = char:WaitForChild("Humanoid")
	hrp       = char:WaitForChild("HumanoidRootPart")

	rayParams.FilterDescendantsInstances = { char }
	flick.active = false
end

player.CharacterAdded:Connect(onCharacter)

if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Loop utama: hanya menjalankan animasi flick
RunService.Heartbeat:Connect(function(dt)
	if not (hrp and hrp.Parent and humanoid and humanoid.Parent and humanoid.Health > 0) then
		return
	end

	updateFlick(dt)
end)

-- WALLHOP SAAT TOMBOL LOMPAT DITEKAN
-- Ada tembok di dekat karakter + pencet lompat = langsung wallhop
local function nearWall()
	local origin = hrp.Position
	local dist = getgenv().Wallhop_Config.wallCheckDistance

	for _, dir in ipairs(RAY_DIRS) do
		if isWallHit(Workspace:Raycast(origin, dir * dist, rayParams)) then
			return true
		end
	end

	return false
end

UIS.JumpRequest:Connect(function()
	if not WH.on then return end
	if not (hrp and hrp.Parent and humanoid and humanoid.Parent and humanoid.Health > 0) then return end
	if flick.active then return end

	local now = os.clock()
	if now - lastJumpTime < getgenv().Wallhop_Config.jumpCooldown then return end

	if nearWall() then
		lastJumpTime = now
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		startFlick()
	end
end)

----------------------------------------------------------------
-- GOD MODE (sisi client, best-effort)
----------------------------------------------------------------
local GM = {
    on = false, hum = nil, hp = nil, ff = nil, backup = {}, scanId = 0,
    haz = {}, hazCount = 0, hazDirty = false, nextBuild = 0, lastSafe = nil,
    hazParams = OverlapParams.new()
}
GM.hazParams.FilterType = Enum.RaycastFilterType.Include
GM.hazParams.MaxParts = 8

local HAZARD = {
    "lava", "laser", "kill", "damage", "hurt", "acid", "spike", "trap",
    "death", "poison", "burn", "void", "zap", "electric", "magma",
    "toxic", "deadly", "fire", "saw", "blade", "thorn", "bomb", "explo",
    "flame", "dmg", "hazard", "danger", "drown", "abyss", "slime", "sludge",
    "shock", "plasma", "reaper", "grinder", "crusher", "buzz", "obstacle"
}

local function isHazard(inst)
    local o = inst

    for _ = 1, 3 do
        if not o or o == Workspace then break end

        local n = o.Name:lower()

        if not n:find("skill", 1, true) then
            for _, k in ipairs(HAZARD) do
                if n:find(k, 1, true) then
                    return true
                end
            end
        end

        o = o.Parent
    end

    return false
end

local function guardPart(p)
    if not p:IsA("BasePart") or GM.haz[p] then return end
    if not p:FindFirstChildOfClass("TouchTransmitter") then return end

    local char = player.Character
    if char and p:IsDescendantOf(char) then return end

    if isHazard(p)
        or p:FindFirstChild("Damage") or p:GetAttribute("Damage") ~= nil
        or p:GetAttribute("Kill") ~= nil then
        GM.haz[p] = true
        GM.hazDirty = true

        if GM.backup[p] == nil then
            GM.backup[p] = p.CanTouch
        end

        p.CanTouch = false
    end
end

-- Penjaga jarak: karakter tidak dibiarkan menyentuh bahaya (lava, laser, dll)
local function guardStep()
    if not GM.on or target then return end

    local root, _, char = rootDari(player)
    if not root then return end

    local now = os.clock()

    if GM.hazDirty and now >= GM.nextBuild then
        GM.hazDirty = false
        GM.nextBuild = now + 1

        local list = {}

        for part in pairs(GM.haz) do
            if part.Parent then
                list[#list + 1] = part
            else
                GM.haz[part] = nil
            end
        end

        GM.hazCount = #list
        GM.hazParams.FilterDescendantsInstances = list
    end

    if GM.hazCount == 0 then
        GM.lastSafe = root.CFrame
        return
    end

    local size = char:GetExtentsSize() + Vector3.new(2.5, 2.5, 2.5)
    local hit = Workspace:GetPartBoundsInBox(root.CFrame, size, GM.hazParams)

    if #hit > 0 then
        if GM.lastSafe then
            root.CFrame = GM.lastSafe
            root.AssemblyLinearVelocity = Vector3.zero
        end
    else
        GM.lastSafe = root.CFrame
    end
end

RunService.Heartbeat:Connect(guardStep)

local function unbindGod()
    if GM.hp then GM.hp:Disconnect() GM.hp = nil end
    if GM.ff then GM.ff:Destroy() GM.ff = nil end

    if GM.hum and GM.hum.Parent then
        GM.hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
    end

    GM.hum = nil
end

local function bindGod(char)
    unbindGod()

    if not GM.on then return end

    local hum = char:WaitForChild("Humanoid", 5)
    if not hum or not GM.on then return end

    GM.hum = hum
    hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

    GM.ff = Instance.new("ForceField")
    GM.ff.Visible = false
    GM.ff.Parent = char

    GM.hp = hum.HealthChanged:Connect(function(h)
        if GM.on and h < hum.MaxHealth then
            hum.Health = hum.MaxHealth
        end
    end)

    hum.Health = hum.MaxHealth
end

local function scanHazards()
    GM.scanId += 1
    local id = GM.scanId

    task.spawn(function()
        local n = 0

        for _, inst in ipairs(Workspace:GetDescendants()) do
            if GM.scanId ~= id or not GM.on then return end

            guardPart(inst)

            n += 1
            if n % 800 == 0 then task.wait() end
        end
    end)
end

Workspace.DescendantAdded:Connect(function(inst)
    if not GM.on then return end

    if inst:IsA("TouchTransmitter") then
        local p = inst.Parent
        if p then guardPart(p) end
    end
end)

player.CharacterAdded:Connect(function(char)
    if GM.on then bindGod(char) end
end)

local function setGod(on)
    GM.on = on

    if on then
        if player.Character then
            task.spawn(bindGod, player.Character)
        end

        scanHazards()
    else
        GM.scanId += 1
        unbindGod()

        for part, v in pairs(GM.backup) do
            if part.Parent then part.CanTouch = v end
        end

        table.clear(GM.backup)
        table.clear(GM.haz)

        GM.hazCount = 0
        GM.hazDirty = false
        GM.lastSafe = nil
        GM.hazParams.FilterDescendantsInstances = {}
    end
end

----------------------------------------------------------------
-- ANTI KNOCKBACK (dari apapun: ledakan, pukulan, force, dll)
----------------------------------------------------------------
local AK = {on = false, hum = nil, conn = nil}

-- Objek gaya yang biasa dipakai untuk mendorong karakter
local AK_CLASSES = {
    BodyVelocity = true, BodyForce = true, BodyThrust = true,
    BodyAngularVelocity = true, BodyPosition = true,
    LinearVelocity = true, VectorForce = true
}

local function akUnbind()
    if AK.conn then AK.conn:Disconnect() AK.conn = nil end

    if AK.hum and AK.hum.Parent then
        AK.hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
        AK.hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
    end

    AK.hum = nil
end

local function akBind(char)
    akUnbind()

    if not AK.on then return end

    local hum = char:WaitForChild("Humanoid", 5)
    if not hum or not AK.on then return end

    AK.hum = hum
    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

    for _, d in ipairs(char:GetDescendants()) do
        if AK_CLASSES[d.ClassName] then d:Destroy() end
    end

    -- objek dorongan baru langsung dihapus
    AK.conn = char.DescendantAdded:Connect(function(d)
        if AK.on and AK_CLASSES[d.ClassName] then
            d:Destroy()
        end
    end)
end

-- Dorongan fisika (ApplyImpulse, ledakan, dll): kecepatan di luar batas dikembalikan
RunService.Heartbeat:Connect(function()
    if not AK.on or target or FLY.on then return end

    local root, hum = rootDari(player)
    if not root or hum.SeatPart then return end

    if hum.PlatformStand then hum.PlatformStand = false end

    local v = root.AssemblyLinearVelocity
    local flat = Vector3.new(v.X, 0, v.Z)
    local limit = math.max(hum.WalkSpeed, 16) * 1.35 + 3
    local changed = false

    if flat.Magnitude > limit then
        local md = hum.MoveDirection * hum.WalkSpeed
        v = Vector3.new(md.X, v.Y, md.Z)
        changed = true
    end

    if v.Y > 55 then
        v = Vector3.new(v.X, 55, v.Z)
        changed = true
    end

    if changed then
        root.AssemblyLinearVelocity = v
    end
end)

player.CharacterAdded:Connect(function(char)
    if AK.on then akBind(char) end
end)

local function setAK(on)
    AK.on = on

    if on and player.Character then
        task.spawn(akBind, player.Character)
    else
        akUnbind()
    end
end


----------------------------------------------------------------
-- FLY: terbang ikut arah kamera
-- Analog = maju/mundur/kiri/kanan (miring ke atas/bawah sesuai kamera)
-- Tombol lompat (ditahan) = naik
----------------------------------------------------------------
local FLY_SPEED = 60 -- kecepatan terbang (stud/detik), ubah sesuka kamu

RunService.Heartbeat:Connect(function()
    if not FLY.on or target then return end

    local root, hum = rootDari(player)
    if not root or hum.SeatPart then return end

    local cam = workspace.CurrentCamera
    if not cam then return end

    local look = cam.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)

    if flatLook.Magnitude < 0.05 then
        flatLook = Vector3.new(0, 0, -1)
    else
        flatLook = flatLook.Unit
    end

    local flatRight = flatLook:Cross(Vector3.yAxis)
    local md = hum.MoveDirection

    local vel = look * md:Dot(flatLook) + flatRight * md:Dot(flatRight)

    if hum.Jump then
        vel += Vector3.yAxis
    end

    -- kecepatan di-set tiap frame, jadi melayang (gravitasi tidak menang)
    root.AssemblyLinearVelocity = vel * FLY_SPEED
end)

local function setFly(on)
    FLY.on = on

    if not on then
        local root = rootDari(player)
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
        end
    end
end

----------------------------------------------------------------
-- REFRESH KARAKTER: respawn lalu langsung balik ke posisi yang sama
-- (aksi sekali tekan; Fly / Noclip / God Mode dll tetap menyala)
----------------------------------------------------------------
local RF = {busy = false, token = 0, cf = nil}

local function refreshChar()
    if RF.busy then return end

    local root, hum, char = rootDari(player)
    if not root or not hum then return end

    RF.busy = true
    RF.token += 1

    local token = RF.token
    RF.cf = root.CFrame

    -- God Mode melarang state Dead, jadi dilepas dulu; otomatis
    -- terpasang lagi di karakter baru karena GM.on tetap menyala
    if GM.on then unbindGod() end

    local conn
    local function finish()
        if conn then conn:Disconnect() conn = nil end
        if RF.token == token then RF.busy = false end
    end

    conn = player.CharacterAdded:Connect(function(newChar)
        if RF.token ~= token then return end

        if conn then conn:Disconnect() conn = nil end

        local nroot = newChar:WaitForChild("HumanoidRootPart", 10)

        if not nroot then
            finish()
            return
        end

        -- tahan di posisi lama sebentar supaya tidak ditarik ke spawn
        local untilT = os.clock() + 0.6
        local hb

        hb = RunService.Heartbeat:Connect(function()
            if not nroot.Parent or os.clock() > untilT then
                hb:Disconnect()
                finish()
                return
            end

            nroot.CFrame = RF.cf
            nroot.AssemblyLinearVelocity = Vector3.zero
            nroot.AssemblyAngularVelocity = Vector3.zero
        end)
    end)

    pcall(function() hum.Health = 0 end)

    -- cadangan kalau Health = 0 tidak mempan di game ini
    task.delay(0.4, function()
        if RF.token == token and hum.Parent and hum.Health > 0 then
            pcall(function() char:BreakJoints() end)
        end
    end)

    -- jaga-jaga kalau game tidak pernah respawn
    task.delay(15, finish)
end

----------------------------------------------------------------
-- FITUR TAMBAHAN
----------------------------------------------------------------
local Lighting = game:GetService("Lighting")

-- Speed
local SPD = {on = false, orig = nil}
local SPEED_VALUE = 40

RunService.Heartbeat:Connect(function()
    if not SPD.on then return end

    local _, hum = rootDari(player)

    if hum and hum.WalkSpeed ~= SPEED_VALUE then
        hum.WalkSpeed = SPEED_VALUE
    end
end)

local function setSpeed(on)
    local _, hum = rootDari(player)

    if on then
        SPD.orig = hum and hum.WalkSpeed or 16
    elseif hum then
        hum.WalkSpeed = SPD.orig or 16
    end

    SPD.on = on
end

-- Anti AFK
local AA = {on = false}

player.Idled:Connect(function()
    if not AA.on then return end

    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
end)

-- Fullbright
local FU = {on = false, orig = nil, acc = 0}

local function applyFull()
    Lighting.Brightness = 2
    Lighting.ClockTime = 14
    Lighting.FogEnd = 1e6
    Lighting.GlobalShadows = false
    Lighting.Ambient = Color3.fromRGB(190, 190, 190)
    Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 190)
end

RunService.Heartbeat:Connect(function(dt)
    if not FU.on then return end

    FU.acc += dt
    if FU.acc < 0.5 then return end

    FU.acc = 0
    applyFull()
end)

local function setFull(on)
    if on then
        FU.orig = {
            Brightness = Lighting.Brightness,
            ClockTime = Lighting.ClockTime,
            FogEnd = Lighting.FogEnd,
            GlobalShadows = Lighting.GlobalShadows,
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient
        }

        FU.on = true
        applyFull()
    else
        FU.on = false

        if FU.orig then
            for k, v in pairs(FU.orig) do
                Lighting[k] = v
            end

            FU.orig = nil
        end
    end
end

-- Auto Prompt
local AP = {on = false, set = {}, last = setmetatable({}, {__mode = "k"}), acc = 0, scanId = 0}

Workspace.DescendantAdded:Connect(function(inst)
    if AP.on and inst:IsA("ProximityPrompt") then
        AP.set[inst] = true
    end
end)

local function apScan()
    AP.scanId += 1
    local id = AP.scanId

    task.spawn(function()
        local n = 0

        for _, inst in ipairs(Workspace:GetDescendants()) do
            if AP.scanId ~= id or not AP.on then return end

            if inst:IsA("ProximityPrompt") then
                AP.set[inst] = true
            end

            n += 1
            if n % 1500 == 0 then task.wait() end
        end
    end)
end

RunService.Heartbeat:Connect(function(dt)
    if not AP.on then return end

    AP.acc += dt
    if AP.acc < 0.25 then return end

    AP.acc = 0

    local fpp = fireproximityprompt
    if typeof(fpp) ~= "function" then return end

    local root = rootDari(player)
    if not root then return end

    local now = os.clock()
    local pos = root.Position

    for prompt in pairs(AP.set) do
        if not prompt.Parent then
            AP.set[prompt] = nil
        elseif prompt.Enabled and (AP.last[prompt] or 0) + 0.4 < now then
            local par = prompt.Parent
            local pp

            if par:IsA("BasePart") then
                pp = par.Position
            elseif par:IsA("Attachment") then
                pp = par.WorldPosition
            elseif par:IsA("Model") then
                pp = par:GetPivot().Position
            end

            if pp and (pp - pos).Magnitude <= prompt.MaxActivationDistance then
                AP.last[prompt] = now
                pcall(fpp, prompt)
            end
        end
    end
end)

local function setAP(on)
    AP.on = on

    if on then
        apScan()
    else
        AP.scanId += 1
        table.clear(AP.set)
    end
end

-- Anti Void
local AV = {on = false, safe = nil}

RunService.Heartbeat:Connect(function()
    if not AV.on then return end

    local root, hum = rootDari(player)
    if not root or not hum then return end

    local limit = math.max(Workspace.FallenPartsDestroyHeight, -5000) + 80

    if root.Position.Y < limit then
        if AV.safe then
            root.CFrame = AV.safe + Vector3.new(0, 5, 0)
            root.AssemblyLinearVelocity = Vector3.zero
        end
    elseif hum.FloorMaterial ~= Enum.Material.Air then
        AV.safe = root.CFrame
    end
end)

FeatureApply.rf = function() refreshChar() end
FeatureApply.sd = setSpeed
FeatureApply.aa = function(v) AA.on = v end
FeatureApply.fu = setFull
FeatureApply.ap = setAP
FeatureApply.av = function(v) AV.on = v if not v then AV.safe = nil end end
FeatureApply.fl = setFly
FeatureApply.ij = function(v) IJ.on = v end
FeatureApply.nc = setNoclip
FeatureApply.wh = function(v) WH.on = v end
FeatureApply.gm = setGod
FeatureApply.ak = setAK

end


----------------------------------------------------------------------
-- 4b. MESIN TONTON (lihat dari sudut pandang player lain)
----------------------------------------------------------------------

local SP = {target = nil}

local function spStop()
    SP.target = nil

    local cam = workspace.CurrentCamera
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if cam and hum then
        cam.CameraSubject = hum
    end
end

local function spStart(p)
    if p and p ~= player then
        SP.target = p
    end
end

local function spCycle(dir)
    local list = {}

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= player then list[#list + 1] = p end
    end

    if #list == 0 then return end

    table.sort(list, function(a, b)
        return a.DisplayName:lower() < b.DisplayName:lower()
    end)

    local idx = 0

    for i, p in ipairs(list) do
        if p == SP.target then idx = i end
    end

    if idx == 0 then
        idx = dir > 0 and 1 or #list
    else
        idx = (idx - 1 + dir) % #list + 1
    end

    SP.target = list[idx]
end

RunService.RenderStepped:Connect(function()
    local p = SP.target
    if not p then return end

    if not p.Parent then
        spStop()
        return
    end

    local char = p.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local cam = workspace.CurrentCamera

    if hum and cam and cam.CameraSubject ~= hum then
        cam.CameraSubject = hum
    end
end)

Players.PlayerRemoving:Connect(function(p)
    if SP.target == p then spStop() end
end)

----------------------------------------------------------------------
-- 5. UI (tampilan baru)
----------------------------------------------------------------------

-- Tema: gelap netral, datar, satu aksen biru, hijau hanya untuk status ON
local PANEL = Color3.fromRGB(22, 27, 34)
local SIDE = Color3.fromRGB(15, 19, 25)
local BORDER = Color3.fromRGB(58, 66, 78)
local BTN = Color3.fromRGB(47, 111, 202)
local BTN_ON = Color3.fromRGB(35, 134, 84)
local GREEN = Color3.fromRGB(74, 200, 130)
local MUTED = Color3.fromRGB(139, 148, 158)
local ROW_BG = Color3.fromRGB(38, 44, 54)

local function stroke(o, color, th, tr)
    return new("UIStroke", {
        Color = color or ACCENT,
        Thickness = th or 1,
        Transparency = tr or 0.3,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    }, o)
end

local function grad(o, c0, c1, rot)
    return new("UIGradient", {
        Color = ColorSequence.new(c0, c1),
        Rotation = rot or 90
    }, o)
end

-- UIGradient ikut mewarnai teks milik tombol itu sendiri, jadi teks dibuat
-- sebagai label anak (di atas gradien) supaya tetap putih dan terbaca
local function addLabel(parent, text, size)
    return new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = WHITE,
        TextSize = size,
        Font = Enum.Font.GothamBold,
        TextTruncate = Enum.TextTruncate.AtEnd
    }, parent)
end

local gui = new("ScreenGui", {
    Name = "PanelGabungan",
    ResetOnSpawn = false,
    DisplayOrder = 100,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling
}, player:WaitForChild("PlayerGui"))

local MINI = 46
local PAGE_X, PAGE_Y, PAGE_W, PAGE_H = 88, 44, 250, 262
local FULL_W = PAGE_X + PAGE_W + 8
local FULL_H = PAGE_Y + PAGE_H + 8

local state = {
    scale = 0.85,
    minimized = false
}

local box = new("Frame", {
    Name = "Box",
    Position = UDim2.fromOffset(100, 90),
    Size = UDim2.fromOffset(FULL_W, FULL_H),
    BackgroundTransparency = 1,
    Active = true
}, gui)

local uiScale = new("UIScale", {Scale = 1}, box)

-- Panel (datar, sudut kecil, tanpa kilau/neon)
local full = new("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = PANEL,
    BackgroundTransparency = 0.03,
    BorderSizePixel = 0,
    Active = true
}, box)

round(full, 12)
stroke(full, BORDER, 1, 0)

-- Panel mini (bulat)
local mini = new("TextButton", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = PANEL,
    BackgroundTransparency = 0.03,
    BorderSizePixel = 0,
    Text = "",
    TextSize = 22,
    Font = Enum.Font.GothamBold,
    TextColor3 = WHITE,
    AutoButtonColor = false,
    Visible = false
}, box)

round(mini, 12)
local miniStroke = stroke(mini, ACCENT, 2, 0.1)
addLabel(mini, "X", 18)

local function applyLayout()
    uiScale.Scale = state.scale

    full.Visible = not state.minimized
    mini.Visible = state.minimized

    box.Size = state.minimized
        and UDim2.fromOffset(MINI, MINI)
        or UDim2.fromOffset(FULL_W, FULL_H)
end

local function setScale(v)
    state.scale = math.clamp(math.floor(v * 10 + 0.5) / 10, 0.6, 1.8)
    applyLayout()
end

local function setMinimized(v)
    state.minimized = v
    applyLayout()
end

-- Sistem drag (dipakai panel & tombol luar)
-- hold = detik tahan sebelum boleh digeser (nil = langsung geser).
-- Hanya jari/klik yang menekan tombol itu yang diikuti, jadi jari lain
-- (misal analog) tidak bisa memindahkan tombol.
local HOLD_TIME = 0.15 -- tahan ringan sebentar (detik), setelah itu langsung bisa digeser
local HOLD_SLOP = 18  -- jari goyang sedikit saat menahan tidak membatalkan
local TAP_MAX = 0.4   -- lepas sebelum ini tanpa geser = tap
local MOVE_SLOP = 8
local drag

local function isPress(i)
    return i.UserInputType == Enum.UserInputType.Touch
        or i.UserInputType == Enum.UserInputType.MouseButton1
end

local function endDrag(d)
    if drag ~= d then return end

    drag = nil

    if d.armed and d.fx then
        d.fx(false)
    end

    -- tap = lepas cepat tanpa geser (tahan lama atau geser tidak dihitung)
    local quick = (os.clock() - d.t0) <= TAP_MAX

    if not d.moved and not d.cancelled and quick and d.tap then
        d.tap()
    end
end

local function makeDraggable(handle, targetObj, onTap, sizeFn, hold, fx)
    handle.InputBegan:Connect(function(i)
        if not isPress(i) then return end

        if drag then
            drag.cancelled = true
            if drag.armed and drag.fx then drag.fx(false) end
        end

        local d = {
            input = i,
            t0 = os.clock(),
            start = i.Position,
            pos = targetObj.Position,
            moved = false,
            armed = false,
            cancelled = false,
            tap = onTap,
            target = targetObj,
            sizeFn = sizeFn,
            hold = hold,
            fx = fx
        }

        drag = d

        if i.UserInputType == Enum.UserInputType.Touch then
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    endDrag(d)
                end
            end)
        end

        if hold then
            task.delay(hold, function()
                if drag == d and not d.cancelled and not d.moved then
                    d.armed = true

                    -- titik awal geser dihitung ulang dari posisi jari sekarang
                    d.start = d.input.Position
                    d.pos = d.target.Position

                    if d.fx then d.fx(true) end
                end
            end)
        end
    end)
end

UIS.InputChanged:Connect(function(i)
    local d = drag
    if not d or d.cancelled then return end

    if d.input.UserInputType == Enum.UserInputType.Touch then
        if i ~= d.input then return end -- abaikan jari lain
    elseif i.UserInputType ~= Enum.UserInputType.MouseMovement then
        return
    end

    local delta = i.Position - d.start

    if not d.moved then
        if d.hold and not d.armed then
            -- bergerak sebelum selesai ditahan = batal, tombol tidak pindah
            if delta.Magnitude > HOLD_SLOP then
                d.cancelled = true
            end
            return
        end

        if delta.Magnitude <= (d.hold and 2 or MOVE_SLOP) then return end

        d.moved = true
    end

    local vs = gui.AbsoluteSize
    local w, h = d.sizeFn()

    d.target.Position = UDim2.fromOffset(
        math.clamp(d.pos.X.Offset + delta.X, 0, math.max(0, vs.X - w)),
        math.clamp(d.pos.Y.Offset + delta.Y, 0, math.max(0, vs.Y - h))
    )
end)

UIS.InputEnded:Connect(function(i)
    local d = drag
    if not d then return end

    if d.input.UserInputType == Enum.UserInputType.Touch then
        if i ~= d.input then return end
    elseif i.UserInputType ~= Enum.UserInputType.MouseButton1 then
        return
    end

    endDrag(d)
end)

local function boxSize()
    return (state.minimized and MINI or FULL_W) * state.scale,
           (state.minimized and MINI or FULL_H) * state.scale
end

-- Header
local head = new("Frame", {
    Position = UDim2.fromOffset(0, 6),
    Size = UDim2.fromOffset(FULL_W, 28),
    BackgroundTransparency = 1,
    Active = true
}, full)

local titleLabel = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(14, 0),
    Size = UDim2.fromOffset(78, 28),
    Text = "X-PANEL",
    Font = Enum.Font.GothamBlack,
    TextSize = 13,
    TextColor3 = WHITE,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd
}, head)

local subLabel = new("TextLabel", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(94, 0),
    Size = UDim2.fromOffset(FULL_W - 94 - 100, 28),
    Text = "AutoTouch",
    Font = Enum.Font.GothamMedium,
    TextSize = 11,
    TextColor3 = MUTED,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd
}, head)

new("Frame", {
    Position = UDim2.fromOffset(12, 38),
    Size = UDim2.fromOffset(FULL_W - 24, 1),
    BackgroundColor3 = BORDER,
    BackgroundTransparency = 0,
    BorderSizePixel = 0
}, full)

local function headBtn(txt, x, cb)
    local b = new("TextButton", {
        Text = txt,
        Position = UDim2.fromOffset(x, 4),
        Size = UDim2.fromOffset(22, 20),
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.3,
        TextColor3 = WHITE,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = true,
        BorderSizePixel = 0
    }, head)

    round(b, 6)
    stroke(b, BORDER, 1, 0.2)
    b.Activated:Connect(cb)
end

headBtn("-", FULL_W - 92, function() setScale(state.scale - 0.1) end)
headBtn("+", FULL_W - 66, function() setScale(state.scale + 0.1) end)
headBtn("▁", FULL_W - 40, function() setMinimized(true) end)

makeDraggable(head, box, nil, boxSize)
makeDraggable(mini, box, function() setMinimized(false) end, boxSize, HOLD_TIME, function(on)
    miniStroke.Thickness = on and 4 or 2
end)

-- Sidebar tab gaya HUB: ikon + nama, indikator geser vertikal
local TAB_NAMES = {"AutoTouch", "Nempel", "ESP", "Fitur", "Add Button", "Tonton", "Timing"}
local TAB_H = 36

local sidebar = new("Frame", {
    Position = UDim2.fromOffset(8, PAGE_Y),
    Size = UDim2.fromOffset(72, PAGE_H),
    BackgroundColor3 = SIDE,
    BackgroundTransparency = 0,
    BorderSizePixel = 0
}, full)

round(sidebar, 10)
stroke(sidebar, BORDER, 1, 0.4)

local indicator = new("Frame", {
    Position = UDim2.fromOffset(4, 6),
    Size = UDim2.fromOffset(64, TAB_H - 2),
    BackgroundColor3 = Color3.fromRGB(33, 48, 70),
    BorderSizePixel = 0
}, sidebar)

round(indicator, 8)
stroke(indicator, ACCENT, 1, 0.55)

-- garis aksen kecil di sisi kiri tab aktif
local indBar = new("Frame", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 3, 0.5, 0),
    Size = UDim2.fromOffset(3, 16),
    BackgroundColor3 = ACCENT,
    BorderSizePixel = 0
}, indicator)

round(indBar, 2)

local pages = {}

for i = 1, #TAB_NAMES do
    pages[i] = new("ScrollingFrame", {
        Name = "Page" .. i,
        Position = UDim2.fromOffset(PAGE_X, PAGE_Y),
        Size = UDim2.fromOffset(PAGE_W, PAGE_H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Visible = (i == 1)
    }, full)
end

local tabLabels = {}

local function showTab(i)
    for k, p in ipairs(pages) do
        p.Visible = (k == i)
    end

    TweenService:Create(
        indicator,
        TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {Position = UDim2.fromOffset(4, 6 + (i - 1) * TAB_H)}
    ):Play()

    subLabel.Text = TAB_NAMES[i]

    for k, t in ipairs(tabLabels) do
        t.name.TextColor3 = (k == i) and WHITE or MUTED
    end
end

for i = 1, #TAB_NAMES do
    local b = new("TextButton", {
        Position = UDim2.fromOffset(4, 6 + (i - 1) * TAB_H),
        Size = UDim2.fromOffset(64, TAB_H - 2),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 2
    }, sidebar)

    local nm = new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(6, 0),
        Size = UDim2.new(1, -6, 1, 0),
        Text = TAB_NAMES[i],
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        TextColor3 = MUTED,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 2
    }, b)

    tabLabels[i] = {name = nm}

    b.Activated:Connect(function() showTab(i) end)
end

-- Komponen: baris saklar
local SW_OFF = Color3.fromRGB(66, 74, 86)
local SW_ON = GREEN
local SW_INFO = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function switchRow(parent, y, text, onClick)
    local row = new("Frame", {
        Position = UDim2.fromOffset(0, y),
        Size = UDim2.fromOffset(PAGE_W, 28),
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0
    }, parent)

    round(row, 8)
    stroke(row, BORDER, 1, 0.35)

    new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -62, 1, 0),
        Text = text,
        TextColor3 = WHITE,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    }, row)

    local track = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(36, 18),
        BackgroundColor3 = SW_OFF,
        BorderSizePixel = 0
    }, row)

    round(track, 9)

    local knob = new("Frame", {
        Position = UDim2.fromOffset(2, 2),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = WHITE,
        BorderSizePixel = 0
    }, track)

    round(knob, 7)

    local hit = new("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false
    }, row)

    hit.Activated:Connect(onClick)

    return function(on)
        TweenService:Create(track, SW_INFO, {
            BackgroundColor3 = on and SW_ON or SW_OFF
        }):Play()

        TweenService:Create(knob, SW_INFO, {
            Position = UDim2.fromOffset(on and 20 or 2, 2)
        }):Play()
    end
end

-- Komponen: baris aksi (sekali tekan, bukan saklar) - dipakai Refresh Karakter
local function actionRow(parent, y, text, onClick)
    local row = new("Frame", {
        Position = UDim2.fromOffset(0, y),
        Size = UDim2.fromOffset(PAGE_W, 28),
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.4,
        BorderSizePixel = 0
    }, parent)

    round(row, 8)
    stroke(row, BORDER, 1, 0.35)

    new("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -74, 1, 0),
        Text = text,
        TextColor3 = WHITE,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    }, row)

    local tag = new("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(52, 18),
        BackgroundColor3 = BTN,
        BorderSizePixel = 0,
        Text = "Tekan",
        TextColor3 = WHITE,
        TextSize = 10,
        Font = Enum.Font.GothamBold
    }, row)

    round(tag, 6)

    local hit = new("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false
    }, row)

    hit.Activated:Connect(function()
        onClick()

        tag.BackgroundColor3 = GREEN
        TweenService:Create(tag, TweenInfo.new(0.5), {BackgroundColor3 = BTN}):Play()
    end)
end

-- Komponen: tombol utama
local function pill(parent, text, x, y, w, h, cb)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = true
    }, parent)

    round(b, 8)

    local g = grad(b, BTN, BTN, 90)
    local st = stroke(b, ACCENT, 1, 0.65)
    local lbl = addLabel(b, text, 13)
    lbl.Font = Enum.Font.GothamBold

    if cb then b.Activated:Connect(cb) end

    return b, g, st, lbl
end

-- Komponen: chip kecil (pilihan)
local function chip(parent, x, y, w, h, text, cb)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Text = text,
        TextColor3 = WHITE,
        TextScaled = true,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false
    }, parent)

    round(b, 8)

    new("UITextSizeConstraint", {MaxTextSize = 12, MinTextSize = 8}, b)

    new("UIPadding", {
        PaddingLeft = UDim.new(0, 6),
        PaddingRight = UDim.new(0, 6)
    }, b)

    local st = stroke(b, BORDER, 1, 0.3)

    b.Activated:Connect(cb)

    return b, st
end

local function chipState(b, st, active, col, bg)
    st.Color = active and (col or GREEN) or BORDER
    st.Transparency = active and 0.05 or 0.3
    b.BackgroundColor3 = active and (bg or Color3.fromRGB(28, 66, 48)) or ROW_BG
    b.BackgroundTransparency = active and 0.2 or 0.35
end

----------------------------------------------------------------------
-- 5a. TAB AUTOTOUCH
----------------------------------------------------------------------

local boxes, delayBox, go, goGrad, goStroke, goLbl
local GO_OFF = ColorSequence.new(BTN)
local GO_ON = ColorSequence.new(BTN_ON)

local function readNames()
    for i = 1, 2 do
        AT.names[i] = string.match(boxes[i].Text, "^%s*(.-)%s*$") or ""
        boxes[i].Text = AT.names[i]
    end
end

local function readDelay()
    local v = tonumber((string.gsub(delayBox.Text, ",", ".")))

    AT.delay = v and math.clamp(v, 0, 60) or 0

    delayBox.Text = (v and AT.delay > 0) and tostring(AT.delay) or ""
end

local function setOn(on)
    if on then
        readNames()
        readDelay()

        local _, any = wanted()

        if not any then
            AT.warnUntil = os.clock() + 1
            return
        end

        AT.on = true
        AT.nextAt = 0
        AT.status = "Aktif"

        scan()
    else
        AT.on = false
        AT.status = "OFF"
    end
end

do
    local function inputBox(y, placeholder)
        local tb = new("TextBox", {
            Position = UDim2.fromOffset(0, y),
            Size = UDim2.fromOffset(PAGE_W, 30),
            Text = "",
            PlaceholderText = placeholder,
            PlaceholderColor3 = Color3.fromRGB(110, 118, 129),
            TextColor3 = WHITE,
            BackgroundColor3 = ROW_BG,
            BackgroundTransparency = 0.35,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            ClearTextOnFocus = false,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd
        }, pages[1])

        round(tb, 8)

        local st = stroke(tb, BORDER, 1, 0.3)

        new("UIPadding", {
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12)
        }, tb)

        tb.Focused:Connect(function()
            st.Color = ACCENT
            st.Transparency = 0
        end)

        tb.FocusLost:Connect(function()
            st.Color = BORDER
            st.Transparency = 0.3
        end)

        return tb
    end

    boxes = {
        inputBox(0, "ketik nama 1"),
        inputBox(36, "ketik nama 2")
    }

    delayBox = inputBox(72, "atur jeda fire (detik)")

    for i = 1, 2 do
        boxes[i].FocusLost:Connect(function()
            readNames()

            if AT.on then
                scan()
            end
        end)
    end

    delayBox.FocusLost:Connect(readDelay)

    go, goGrad, goStroke, goLbl = pill(pages[1], "Mulai", 0, 112, PAGE_W, 38, function()
        setOn(not AT.on)
    end)
end

----------------------------------------------------------------------
-- 5b. TAB NEMPEL
----------------------------------------------------------------------

local nempelRows = {}
local matikan, matikanLbl

do
    local listFrame = new("ScrollingFrame", {
        Size = UDim2.fromOffset(PAGE_W, 118),
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y
    }, pages[2])

    round(listFrame, 10)
    stroke(listFrame, BORDER, 1, 0.35)

    new("UIListLayout", {Padding = UDim.new(0, 4)}, listFrame)

    new("UIPadding", {
        PaddingTop = UDim.new(0, 5),
        PaddingBottom = UDim.new(0, 5),
        PaddingLeft = UDim.new(0, 5),
        PaddingRight = UDim.new(0, 5)
    }, listFrame)

    local function tambah(p)
        if p == player or nempelRows[p] then return end

        local b = new("TextButton", {
            Size = UDim2.new(1, -4, 0, 26),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 0.05,
            BorderSizePixel = 0,
            Text = "",
            TextColor3 = WHITE,
            TextSize = 12,
            Font = Enum.Font.GothamMedium,
            TextTruncate = Enum.TextTruncate.AtEnd,
            AutoButtonColor = true
        }, listFrame)

        round(b, 7)
        grad(b, Color3.fromRGB(46, 53, 64), Color3.fromRGB(46, 53, 64), 90)

        local st = stroke(b, BORDER, 1, 0.3)
        addLabel(b, p.DisplayName, 12).Font = Enum.Font.GothamMedium

        b.Activated:Connect(function() nempel(p) end)

        nempelRows[p] = {btn = b, stroke = st}
    end

    Players.PlayerAdded:Connect(tambah)
    for _, p in ipairs(Players:GetPlayers()) do tambah(p) end

    Players.PlayerRemoving:Connect(function(p)
        local r = nempelRows[p]
        if r then r.btn:Destroy() nempelRows[p] = nil end
    end)

    local mg, ms
    matikan, mg, ms, matikanLbl = pill(pages[2], "Pilih player", 0, 126, PAGE_W, 32, function()
        if target then lepas(true) end
    end)
end

----------------------------------------------------------------------
-- 5c. TAB ESP
----------------------------------------------------------------------

local swatches = {}

local function pickColor(c)
    ES.color = c
    applyColor()

    for col, s in pairs(swatches) do
        s.Thickness = (col == c) and 3 or 1.5
        s.Color = (col == c) and WHITE or BORDER
        s.Transparency = (col == c) and 0 or 0.2
    end
end

do
    local function espRow(y, label, key)
        local setVis
        setVis = switchRow(pages[3], y, label, function()
            ES[key] = not ES[key]
            setVis(ES[key])
            syncAll()
        end)
    end

    espRow(0, "Outline", "outline")
    espRow(32, "Box", "box")
    espRow(64, "Nama Player", "name")

    new("TextLabel", {
        Position = UDim2.fromOffset(4, 98),
        Size = UDim2.fromOffset(PAGE_W, 14),
        BackgroundTransparency = 1,
        Text = "WARNA",
        TextColor3 = MUTED,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, pages[3])

    for i, info in ipairs(COLORS) do
        local x = math.floor((i - 1) * (PAGE_W - 30) / 3)

        local b = new("TextButton", {
            Position = UDim2.fromOffset(x, 114),
            Size = UDim2.fromOffset(30, 30),
            BackgroundColor3 = info[2],
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false
        }, pages[3])

        round(b, 15)

        swatches[info[2]] = stroke(b, BORDER, 1.5, 0.2)

        b.Activated:Connect(function() pickColor(info[2]) end)

        new("TextLabel", {
            Position = UDim2.fromOffset(x - 8, 146),
            Size = UDim2.fromOffset(46, 12),
            BackgroundTransparency = 1,
            Text = info[1],
            TextColor3 = MUTED,
            TextSize = 9,
            Font = Enum.Font.GothamMedium
        }, pages[3])
    end

    pickColor(COLORS[2][2]) -- awal: putih
end

----------------------------------------------------------------------
-- 5d. TAB FITUR + REGISTRY
----------------------------------------------------------------------

local FEATURES = {
    {id = "fl", name = "Fly", short = "Fly", icon = "🕊"},
    {id = "ij", name = "Infinity Jump", short = "Jump", icon = "🦘"},
    {id = "nc", name = "Noclip", short = "Noclip", icon = "👻"},
    {id = "wh", name = "Auto Wallhop", short = "Wallhop", icon = "🧗"},
    {id = "gm", name = "God Mode", short = "God", icon = "🛡"},
    {id = "ak", name = "Anti Knockback", short = "Anti KB", icon = "🧱"},
    {id = "rf", name = "Refresh Karakter", short = "Refresh", icon = "🔄", action = true},
    {id = "sd", name = "Speed", short = "Speed", icon = "⚡"},
    {id = "aa", name = "Anti AFK", short = "Anti AFK", icon = "💤"},
    {id = "fu", name = "Fullbright", short = "Terang", icon = "💡"},
    {id = "ap", name = "Auto Prompt", short = "Prompt", icon = "🖐"},
    {id = "av", name = "Anti Void", short = "Anti Void", icon = "🕳"}
}

local featState, featListeners = {}, {}

for _, f in ipairs(FEATURES) do
    featState[f.id] = false
    featListeners[f.id] = {}
end

local function setFeature(id, v)
    featState[id] = v
    FeatureApply[id](v)

    for _, fn in ipairs(featListeners[id]) do
        fn(v)
    end
end

-- fitur saklar = nyala/mati, fitur aksi (Refresh Karakter) = sekali jalan
local function triggerFeature(f)
    if f.action then
        FeatureApply[f.id](true)
    else
        setFeature(f.id, not featState[f.id])
    end
end

do
    for i, f in ipairs(FEATURES) do
        local y = (i - 1) * 32

        if f.action then
            actionRow(pages[4], y, f.name, function()
                triggerFeature(f)
            end)
        else
            local setVis = switchRow(pages[4], y, f.name, function()
                triggerFeature(f)
            end)

            table.insert(featListeners[f.id], setVis)
        end
    end
end

----------------------------------------------------------------------
-- 5e. TAB ADD BUTTON (tombol melayang di luar panel)
----------------------------------------------------------------------

local FB = {shape = "circle", n = 8, btns = {}}
local chipRefresh = {}

local function fbDims()
    local d = 16 + FB.n * 4 -- ukuran 1..20 -> 20..96 px

    if FB.shape == "circle" then
        return d, d
    end

    return math.floor(d * 2.3), math.floor(d * 0.8)
end

local FB_OFF = ColorSequence.new(Color3.fromRGB(40, 47, 58))
local FB_ON = ColorSequence.new(Color3.fromRGB(28, 84, 58))

local function fbStyle(id)
    local e = FB.btns[id]
    if not e then return end

    local w, h = fbDims()
    local on = featState[id]

    e.btn.Size = UDim2.fromOffset(w, h)

    if FB.shape == "circle" then
        e.corner.CornerRadius = UDim.new(0.5, 0)
        e.lbl.Text = e.f.icon
        e.lbl.TextSize = math.clamp(math.floor(h * 0.5), 10, 44)
    else
        e.corner.CornerRadius = UDim.new(0, math.floor(h * 0.3))
        e.lbl.Text = e.f.icon .. " " .. e.f.short
        e.lbl.TextSize = math.clamp(math.floor(h * 0.38), 8, 26)
    end

    e.grad.Color = on and FB_ON or FB_OFF
    e.stroke.Color = on and GREEN or ACCENT
end

local function fbClamp(e)
    local vs = gui.AbsoluteSize
    local w, h = fbDims()
    local p = e.btn.Position

    e.btn.Position = UDim2.fromOffset(
        math.clamp(p.X.Offset, 0, math.max(0, vs.X - w)),
        math.clamp(p.Y.Offset, 0, math.max(0, vs.Y - h))
    )
end

local function fbRefreshAll()
    for id, e in pairs(FB.btns) do
        fbStyle(id)
        fbClamp(e)
    end
end

local function addFloat(f)
    if FB.btns[f.id] then return end

    local w, h = fbDims()
    local vs = gui.AbsoluteSize
    local count = 0

    for _ in pairs(FB.btns) do count += 1 end

    local btn = new("TextButton", {
        Name = "Float_" .. f.id,
        Position = UDim2.fromOffset(
            math.max(0, vs.X - w - 12),
            math.clamp(70 + count * (h + 8), 0, math.max(0, vs.Y - h))
        ),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = WHITE,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Text = "",
        TextColor3 = WHITE,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
        ZIndex = 5
    }, gui)

    local e = {
        btn = btn,
        corner = round(btn, 10),
        grad = new("UIGradient", {Rotation = 90}, btn),
        stroke = stroke(btn, ACCENT, 2, 0.1),
        lbl = addLabel(btn, "", 14),
        f = f
    }

    FB.btns[f.id] = e

    -- tap = nyalakan/matikan (atau jalankan aksi); tahan SEBENTAR lalu geser
    makeDraggable(btn, btn, function()
        triggerFeature(f)

        if f.action then
            -- kedip hijau sebentar sebagai tanda aksi sudah jalan
            e.stroke.Color = GREEN
            e.stroke.Thickness = 4

            task.delay(0.3, function()
                if FB.btns[f.id] == e then
                    e.stroke.Thickness = 2
                    fbStyle(f.id)
                end
            end)
        end
    end, function()
        return btn.AbsoluteSize.X, btn.AbsoluteSize.Y
    end, HOLD_TIME, function(on)
        if on then
            e.stroke.Thickness = 4
            e.stroke.Color = WHITE
        else
            e.stroke.Thickness = 2
            fbStyle(f.id)
        end
    end)

    fbStyle(f.id)
    fbClamp(e)
end

local function removeFloat(id)
    local e = FB.btns[id]

    if e then
        e.btn:Destroy()
        FB.btns[id] = nil
    end
end

-- tombol luar ikut berubah saat fitur diubah dari mana pun
for _, f in ipairs(FEATURES) do
    table.insert(featListeners[f.id], function()
        fbStyle(f.id)
    end)
end

do
    local COLW = (PAGE_W - 6) / 2
    local base = math.ceil(#FEATURES / 2) * 32 -- baris di bawah daftar chip

    for idx, f in ipairs(FEATURES) do
        local col = (idx - 1) % 2
        local row = (idx - 1) // 2

        local b, st
        b, st = chip(pages[5], col * (COLW + 6), row * 32, COLW, 26, f.short, function()
            if FB.btns[f.id] then
                removeFloat(f.id)
            else
                addFloat(f)
            end

            chipRefresh[f.id]()
        end)

        chipRefresh[f.id] = function()
            local added = FB.btns[f.id] ~= nil
            b.Text = (added and "✓ " or "") .. f.short
            chipState(b, st, added)
        end
    end

    -- Hapus semua
    local cb, cst
    cb, cst = chip(pages[5], 0, base, PAGE_W, 26, "Hapus semua", function()
        for id in pairs(FB.btns) do
            removeFloat(id)
            chipRefresh[id]()
        end
    end)

    cst.Color = Color3.fromRGB(235, 105, 105)
    cb.TextColor3 = Color3.fromRGB(255, 185, 185)

    -- Bentuk
    local bCircle, sCircle, bRect, sRect

    local function refreshShape()
        chipState(bCircle, sCircle, FB.shape == "circle", ACCENT, Color3.fromRGB(30, 50, 80))
        chipState(bRect, sRect, FB.shape == "rect", ACCENT, Color3.fromRGB(30, 50, 80))
    end

    bCircle, sCircle = chip(pages[5], 0, base + 32, COLW, 26, "Bulat", function()
        FB.shape = "circle"
        refreshShape()
        fbRefreshAll()
    end)

    bRect, sRect = chip(pages[5], COLW + 6, base + 32, COLW, 26, "Persegi panjang", function()
        FB.shape = "rect"
        refreshShape()
        fbRefreshAll()
    end)

    refreshShape()

    -- Ukuran (berlaku ke SEMUA tombol luar)
    new("TextLabel", {
        Position = UDim2.fromOffset(4, base + 64),
        Size = UDim2.fromOffset(50, 28),
        BackgroundTransparency = 1,
        Text = "Ukuran",
        TextColor3 = WHITE,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, pages[5])

    local sizeBox = new("TextBox", {
        Position = UDim2.fromOffset(96, base + 64),
        Size = UDim2.fromOffset(56, 28),
        Text = tostring(FB.n),
        TextColor3 = WHITE,
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        ClearTextOnFocus = false
    }, pages[5])

    round(sizeBox, 8)
    stroke(sizeBox, BORDER, 1, 0.3)

    local function setSize(n)
        FB.n = math.clamp(math.floor((tonumber(n) or FB.n) + 0.5), 1, 20)
        sizeBox.Text = tostring(FB.n)
        fbRefreshAll()
    end

    sizeBox.FocusLost:Connect(function()
        setSize(sizeBox.Text)
    end)

    chip(pages[5], 60, base + 64, 32, 28, "-", function() setSize(FB.n - 1) end)
    chip(pages[5], 156, base + 64, 32, 28, "+", function() setSize(FB.n + 1) end)

    new("TextLabel", {
        Position = UDim2.fromOffset(4, base + 96),
        Size = UDim2.fromOffset(PAGE_W - 8, 12),
        BackgroundTransparency = 1,
        Text = "Tap = nyala/mati  •  Tahan sebentar, lalu geser",
        TextColor3 = MUTED,
        TextSize = 9,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left
    }, pages[5])
end

----------------------------------------------------------------------
-- 5g. TAB TONTON
----------------------------------------------------------------------

do
    local pg = pages[6]

    local listFrame = new("ScrollingFrame", {
        Size = UDim2.fromOffset(PAGE_W, 118),
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y
    }, pg)

    round(listFrame, 10)
    stroke(listFrame, BORDER, 1, 0.35)

    new("UIListLayout", {Padding = UDim.new(0, 4)}, listFrame)

    new("UIPadding", {
        PaddingTop = UDim.new(0, 5),
        PaddingBottom = UDim.new(0, 5),
        PaddingLeft = UDim.new(0, 5),
        PaddingRight = UDim.new(0, 5)
    }, listFrame)

    local rows = {}

    local function tambah(p)
        if p == player or rows[p] then return end

        local b = new("TextButton", {
            Size = UDim2.new(1, -4, 0, 26),
            BackgroundColor3 = WHITE,
            BackgroundTransparency = 0.05,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = true
        }, listFrame)

        round(b, 7)
        grad(b, Color3.fromRGB(46, 53, 64), Color3.fromRGB(46, 53, 64), 90)

        local st = stroke(b, BORDER, 1, 0.3)
        addLabel(b, p.DisplayName, 12).Font = Enum.Font.GothamMedium

        b.Activated:Connect(function() spStart(p) end)

        rows[p] = {btn = b, stroke = st}
    end

    Players.PlayerAdded:Connect(tambah)
    for _, p in ipairs(Players:GetPlayers()) do tambah(p) end

    Players.PlayerRemoving:Connect(function(p)
        local r = rows[p]
        if r then r.btn:Destroy() rows[p] = nil end
    end)

    local _, _, _, stopLbl = pill(pg, "Pilih player", 62, 126, 126, 30, function()
        spStop()
    end)

    chip(pg, 0, 126, 56, 30, "<", function() spCycle(-1) end)
    chip(pg, 194, 126, 56, 30, ">", function() spCycle(1) end)

    local t = 0

    RunService.Heartbeat:Connect(function(dt)
        t += dt
        if t < 0.15 then return end
        t = 0

        local txt = SP.target and ("Stop: " .. SP.target.DisplayName) or "Pilih player"
        if stopLbl.Text ~= txt then stopLbl.Text = txt end

        for p, r in pairs(rows) do
            local sel = (SP.target == p)
            r.stroke.Color = sel and GREEN or BORDER
            r.stroke.Transparency = sel and 0.05 or 0.3
        end
    end)
end

----------------------------------------------------------------------
-- 5h. TAB TIMING (pantau blok yang hilang-muncul, pilih dengan klik/tap)
----------------------------------------------------------------------

local GuiService = game:GetService("GuiService")

local TM = {
    pilih = false,
    suara = true,
    efek = true,
    airtime = 0.6, -- lama kamu di udara saat lompat (detik)
    lead = 0.10,   -- kompensasi ping (detik)
    parts = {}
}

local tmBeep = new("Sound", {
    SoundId = "rbxasset://sounds/electronicpingshort.wav",
    Volume = 1
}, gui)

local tmInfo -- label jumlah blok (diisi di bawah)

local function tmCount()
    local n = 0
    for _ in pairs(TM.parts) do n += 1 end
    if tmInfo then tmInfo.Text = "Blok dipilih: " .. n end
end

local function tmSolid(p)
    return p.CanCollide and p.Transparency < 0.9
end

local function tmUntrack(part)
    local d = TM.parts[part]
    if not d then return end

    for _, c in ipairs(d.conns) do c:Disconnect() end
    d.billboard:Destroy()
    d.hl:Destroy()
    TM.parts[part] = nil
    tmCount()
end

local function tmTrack(part)
    if TM.parts[part] then return end

    local billboard = new("BillboardGui", {
        Size = UDim2.fromOffset(80, 30),
        StudsOffset = Vector3.new(0, 3, 0),
        AlwaysOnTop = true,
        Adornee = part
    }, gui)

    local label = new("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.4,
        TextColor3 = WHITE,
        TextScaled = true,
        Font = Enum.Font.GothamBold,
        Text = "belajar..."
    }, billboard)

    round(label, 6)

    local hl = new("Highlight", {
        Adornee = part,
        FillTransparency = 1,
        OutlineColor = Color3.fromRGB(255, 200, 0),
        DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    }, gui)

    local d = {
        label = label, billboard = billboard, hl = hl,
        solid = tmSolid(part), vanishAt = nil, hidden = nil,
        alerted = false, flashUntil = 0, conns = {}
    }

    TM.parts[part] = d

    local function onChange()
        local now = tmSolid(part)
        if now == d.solid then return end
        d.solid = now

        if not now then
            d.vanishAt = os.clock()
            d.alerted = false
        elseif d.vanishAt then
            local dur = os.clock() - d.vanishAt
            d.hidden = d.hidden and (d.hidden * 0.5 + dur * 0.5) or dur
            d.vanishAt = nil
            d.flashUntil = os.clock() + 0.25
        end
    end

    table.insert(d.conns, part:GetPropertyChangedSignal("CanCollide"):Connect(onChange))
    table.insert(d.conns, part:GetPropertyChangedSignal("Transparency"):Connect(onChange))
    table.insert(d.conns, part.AncestryChanged:Connect(function()
        if not part:IsDescendantOf(workspace) then tmUntrack(part) end
    end))

    tmCount()
end

-- loop hitung mundur, suara, dan efek
RunService.RenderStepped:Connect(function()
    local t = os.clock()

    for _, d in pairs(TM.parts) do
        if t < d.flashUntil and TM.efek then
            d.hl.FillColor = WHITE
            d.hl.FillTransparency = 0.2
            d.label.Text = "ADA"
        elseif d.solid then
            d.hl.FillTransparency = 1
            d.hl.OutlineColor = Color3.fromRGB(255, 200, 0)
            d.label.Text = "ADA"
            d.label.TextColor3 = WHITE
        elseif d.vanishAt and d.hidden then
            local remain = d.hidden - (t - d.vanishAt)

            if remain > 0 then
                d.label.Text = string.format("%.2f", remain)

                if remain <= TM.airtime + TM.lead then
                    d.label.TextColor3 = GREEN

                    if TM.efek then
                        d.hl.FillColor = GREEN
                        d.hl.FillTransparency = 0.4 + 0.3 * math.sin(t * 20)
                        d.hl.OutlineColor = GREEN
                    end

                    if not d.alerted then
                        d.alerted = true
                        if TM.suara then tmBeep:Play() end
                    end
                else
                    d.label.TextColor3 = Color3.fromRGB(255, 200, 0)
                    d.hl.FillTransparency = 1
                end
            else
                d.label.Text = "SEBENTAR"
            end
        else
            d.label.Text = "belajar..."
            d.label.TextColor3 = WHITE
        end
    end
end)

-- pilih blok dengan klik (PC) / tap (HP)
UIS.InputBegan:Connect(function(input, processed)
    if processed or not TM.pilih then return end

    local ut = input.UserInputType
    if ut ~= Enum.UserInputType.MouseButton1 and ut ~= Enum.UserInputType.Touch then return end

    local cam = workspace.CurrentCamera
    if not cam then return end

    local pos
    if ut == Enum.UserInputType.Touch then
        pos = Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
    else
        pos = UIS:GetMouseLocation()
    end

    local ray = cam:ViewportPointToRay(pos.X, pos.Y)

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {player.Character}

    local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)

    if res and res.Instance:IsA("BasePart") then
        local p = res.Instance
        if TM.parts[p] then tmUntrack(p) else tmTrack(p) end
    end
end)

-- tampilan tab
do
    local pg = pages[7]

    local setPilih, setSuara, setEfek

    setPilih = switchRow(pg, 0, "Pilih Blok (klik)", function()
        TM.pilih = not TM.pilih
        setPilih(TM.pilih)
    end)

    setSuara = switchRow(pg, 32, "Suara", function()
        TM.suara = not TM.suara
        setSuara(TM.suara)
    end)
    setSuara(true)

    setEfek = switchRow(pg, 64, "Efek", function()
        TM.efek = not TM.efek
        setEfek(TM.efek)
    end)
    setEfek(true)

    new("TextLabel", {
        Position = UDim2.fromOffset(4, 98),
        Size = UDim2.fromOffset(52, 28),
        BackgroundTransparency = 1,
        Text = "Airtime",
        TextColor3 = WHITE,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, pg)

    local airBox = new("TextBox", {
        Position = UDim2.fromOffset(96, 98),
        Size = UDim2.fromOffset(56, 28),
        Text = string.format("%.2f", TM.airtime),
        TextColor3 = WHITE,
        BackgroundColor3 = ROW_BG,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        ClearTextOnFocus = false
    }, pg)

    round(airBox, 8)
    stroke(airBox, BORDER, 1, 0.3)

    local function setAir(v)
        TM.airtime = math.clamp(tonumber(v) or TM.airtime, 0.1, 1.5)
        airBox.Text = string.format("%.2f", TM.airtime)
    end

    airBox.FocusLost:Connect(function() setAir(airBox.Text) end)
    chip(pg, 60, 98, 32, 28, "-", function() setAir(TM.airtime - 0.05) end)
    chip(pg, 156, 98, 32, 28, "+", function() setAir(TM.airtime + 0.05) end)

    tmInfo = new("TextLabel", {
        Position = UDim2.fromOffset(4, 132),
        Size = UDim2.fromOffset(PAGE_W - 8, 18),
        BackgroundTransparency = 1,
        Text = "Blok dipilih: 0",
        TextColor3 = WHITE,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left
    }, pg)

    local hb, hst = chip(pg, 0, 154, PAGE_W, 26, "Hapus semua blok", function()
        local list = {}
        for p in pairs(TM.parts) do list[#list + 1] = p end
        for _, p in ipairs(list) do tmUntrack(p) end
    end)

    hst.Color = Color3.fromRGB(235, 105, 105)
    hb.TextColor3 = Color3.fromRGB(255, 185, 185)

    new("TextLabel", {
        Position = UDim2.fromOffset(4, 186),
        Size = UDim2.fromOffset(PAGE_W - 8, 36),
        BackgroundTransparency = 1,
        Text = "Nyalakan Pilih Blok, tap blok target, lalu matikan lagi. Angka hijau + beep = saatnya lompat.",
        TextColor3 = MUTED,
        TextSize = 9,
        TextWrapped = true,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top
    }, pg)
end

----------------------------------------------------------------------
-- 5f. UPDATE TAMPILAN (~6x per detik, ringan)
----------------------------------------------------------------------

local acc = 0

RunService.Heartbeat:Connect(function(dt)
    acc += dt

    if acc < 0.15 then return end

    acc = 0

    -- AutoTouch
    local t

    if os.clock() < AT.warnUntil then
        t = "Isi nama dulu"
    elseif AT.on then
        t = (typeof(firetouchinterest) ~= "function")
            and "Tak didukung"
            or ("Berhenti (" .. #AT.targets .. ")")
    else
        t = "Mulai"
    end

    if goLbl.Text ~= t then goLbl.Text = t end

    local wantGrad = AT.on and GO_ON or GO_OFF
    if goGrad.Color ~= wantGrad then goGrad.Color = wantGrad end

    -- Nempel
    local tm = target and "Matikan" or "Pilih player"
    if matikanLbl.Text ~= tm then matikanLbl.Text = tm end

    for p, r in pairs(nempelRows) do
        local sel = (target == p)
        r.stroke.Color = sel and GREEN or BORDER
        r.stroke.Transparency = sel and 0.05 or 0.3
    end

    -- Penanda panel mini: hijau kalau ada fitur aktif
    local anyOn = AT.on or target ~= nil or SP.target ~= nil or ES.outline or ES.box or ES.name or next(TM.parts) ~= nil

    for _, v in pairs(featState) do
        if v then anyOn = true end
    end

    miniStroke.Color = anyOn and GREEN or ACCENT
end)

----------------------------------------------------------------------
-- 6. SELESAI
----------------------------------------------------------------------

showTab(1)
applyLayout()

print("Panel Gabungan berhasil dibuat.")

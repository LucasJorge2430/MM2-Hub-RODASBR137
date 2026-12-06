--[[
    RODASBR137 MM2 Hub - V4 (Solara Edition)
    Made by: RODASBR137
    Adaptado para as limitações do executor Solara (externo, sUNC ~59%).
    Silent Aim removido. Aimbot usa Scriptable Camera ou mousemoverel.
--]]

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local Backpack = LocalPlayer:WaitForChild("Backpack")

-- ==========================================
-- CONFIG (SilentAim removido)
-- ==========================================
local Config = {
    ESP_Players = false, ShowNames = false, ESP_Coins = false, ESP_Guns = false,
    Aimbot = false, Aimbot_FOV = 150, AimbotSmooth = 0.4, AimbotOnlyMurderer = true,
    ShowFOV = false,
    AutoFarm = false, CoinVacuum = false,
    AutoShoot = false, KillAura = false, MurdererAura = false,
    AntiMurderer = false, AntiMurdererDist = 15,
    SpectateMurderer = false,
    AntiVoid = false, AntiFling = false, AutoRespawn = false, CustomCrosshair = false,
    Fly = false, FlySpeed = 50, Speed = false, WalkSpeed = 30,
    Noclip = false, Fullbright = false,
}

local EspCache, NameCache, CoinCache, GunCache = {}, {}, {}, {}
local Roles = {}
local SpawnPos = Vector3.new(0, 50, 0)

-- ==========================================
-- VERIFICAR SUPORTE DO EXECUTOR
-- ==========================================
local hasMousemoverel = pcall(function() return mousemoverel end)
local isSolara = (identifyexecutor and identifyexecutor():lower():find("solara")) ~= nil

-- ==========================================
-- FOV CIRCLE (Drawing é suportado no Solara)
-- ==========================================
local FOVCircle
pcall(function()
    FOVCircle = Drawing.new("Circle")
    FOVCircle.Thickness = 2
    FOVCircle.Color = Color3.fromRGB(0, 255, 128)
    FOVCircle.Radius = Config.Aimbot_FOV
    FOVCircle.Visible = false
end)

-- ==========================================
-- ROLE DETECTION (sem alterações)
-- ==========================================
local function getRoleFromTools(player)
    local function hasKnife(c)
        if not c then return false end
        for _, v in ipairs(c:GetChildren()) do
            if v:IsA("Tool") and v.Name:lower():find("knife") then return true end
        end
        return false
    end
    local function hasGun(c)
        if not c then return false end
        for _, v in ipairs(c:GetChildren()) do
            if v:IsA("Tool") and (v.Name:lower():find("gun") or v.Name:lower():find("sheriff")) then return true end
        end
        return false
    end
    local char = player.Character
    local bp = player:FindFirstChildOfClass("Backpack")
    if (char and hasKnife(char)) or hasKnife(bp) then return "Murderer" end
    if (char and hasGun(char)) or hasGun(bp) then return "Sheriff" end
    return "Innocent"
end

pcall(function()
    local Gameplay = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Gameplay")
    Gameplay.RoleSelect.OnClientEvent:Connect(function(...)
        for _, arg in ipairs({...}) do
            if type(arg) == "table" then
                for p, role in pairs(arg) do
                    if typeof(p) == "Instance" and p:IsA("Player") then Roles[p] = tostring(role) end
                end
            end
        end
    end)
end)

-- ==========================================
-- INPUT HANDLERS (botão direito)
-- ==========================================
local rightMouseDown = false
UserInputService.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        rightMouseDown = true
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        rightMouseDown = false
    end
end)

-- ==========================================
-- TARGET FINDING (igual)
-- ==========================================
local function findTarget(maxDist, onlyMurderer)
    local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local nearest, nearestDist = nil, maxDist
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local hrp = player.Character:FindFirstChild("HumanoidRootPart")
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local role = Roles[player] or getRoleFromTools(player)
                if not onlyMurderer or role == "Murderer" then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(hrp.Position)
                    if onScreen then
                        local d = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        if d < nearestDist then
                            nearestDist = d
                            nearest = {player = player, hrp = hrp, hum = hum, role = role, screenPos = Vector2.new(screenPos.X, screenPos.Y)}
                        end
                    end
                end
            end
        end
    end
    return nearest
end

-- ==========================================
-- AIMBOT PARA SOLARA (reescrito)
-- ==========================================
-- Estratégia:
-- 1) Se Camera.CFrame for scriptable, usa BindToRenderStep para rodar a câmara.
-- 2) Se não, usa mousemoverel para mover o cursor em direção ao alvo.
local aimbotCameraTypeBackup = nil

RunService:BindToRenderStep("SolaraAimbot", Enum.RenderPriority.Camera.Value + 1, function()
    if not (Config.Aimbot and rightMouseDown) then
        -- Restaurar tipo de câmara se estava scriptable
        if aimbotCameraTypeBackup then
            pcall(function() Camera.CameraType = aimbotCameraTypeBackup end)
            aimbotCameraTypeBackup = nil
        end
        return
    end

    local target = findTarget(Config.Aimbot_FOV, Config.AimbotOnlyMurderer)
    if not target then return end

    -- Tentar forçar CameraType.Scriptable para assumir controlo
    if not aimbotCameraTypeBackup then
        aimbotCameraTypeBackup = Camera.CameraType
        pcall(function() Camera.CameraType = Enum.CameraType.Scriptable end)
    end

    -- Abordagem 1: rodar a câmara via CFrame (funciona se scriptable)
    local success = pcall(function()
        local camPos = Camera.CFrame.Position
        local desiredLook = (target.hrp.Position - camPos).Unit
        local currentLook = Camera.CFrame.LookVector
        local newLook = currentLook:Lerp(desiredLook, Config.AimbotSmooth)
        Camera.CFrame = CFrame.lookAt(camPos, camPos + newLook)
    end)

    -- Abordagem 2 (fallback): mover o rato fisicamente
    if not success and hasMousemoverel then
        local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
        local delta = target.screenPos - screenCenter
        local moveX = delta.X * Config.AimbotSmooth * 0.1
        local moveY = delta.Y * Config.AimbotSmooth * 0.1
        pcall(function() mousemoverel(moveX, moveY) end)
    end
end)

-- ==========================================
-- CACHE HELPERS (iguais)
-- ==========================================
local function cleanupPlayer(player)
    local e = EspCache[player]
    if e and e.highlight then pcall(function() e.highlight:Destroy() end) end
    EspCache[player] = nil
    local n = NameCache[player]
    if n and n.gui then pcall(function() n.gui:Destroy() end) end
    NameCache[player] = nil
end

local function isAlive(inst)
    if not inst then return false end
    local ok, parent = pcall(function() return inst.Parent end)
    return ok and parent ~= nil
end

local function ensureESP(player, char)
    local cache = EspCache[player]
    local needsRecreate = not cache or not cache.highlight or cache.character ~= char or not isAlive(cache.highlight)
    if needsRecreate then
        if cache and cache.highlight then pcall(function() cache.highlight:Destroy() end) end
        local hl = Instance.new("Highlight")
        hl.Name = "MM2_ESP"
        hl.FillTransparency = 0.5
        hl.OutlineTransparency = 0
        hl.Parent = char
        EspCache[player] = {highlight = hl, character = char}
    end
    return EspCache[player]
end

local function ensureName(player, char)
    local cache = NameCache[player]
    if not cache or not cache.gui or cache.character ~= char or not isAlive(cache.gui) then
        if cache and cache.gui then pcall(function() cache.gui:Destroy() end) end
        local head = char:FindFirstChild("Head")
        if not head then return nil end
        local gui = Instance.new("BillboardGui")
        gui.Size = UDim2.new(0, 100, 0, 20)
        gui.StudsOffset = Vector3.new(0, 2.5, 0)
        gui.AlwaysOnTop = true
        gui.Parent = head
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.Text = player.Name
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextStrokeTransparency = 0.5
        label.Font = Enum.Font.GothamBold
        label.TextSize = 13
        label.Parent = gui
        NameCache[player] = {gui = gui, character = char}
    end
end

-- ==========================================
-- PLAYER HANDLERS (iguais)
-- ==========================================
Players.PlayerRemoving:Connect(function(p) cleanupPlayer(p); Roles[p] = nil end)
local function watchPlayer(p)
    if p == LocalPlayer then return end
    p.CharacterAdded:Connect(function() cleanupPlayer(p) end)
end
for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
Players.PlayerAdded:Connect(watchPlayer)

LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(1)
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp then SpawnPos = hrp.Position end
end)

-- ==========================================
-- RAYFIELD WINDOW
-- ==========================================
local Window = Rayfield:CreateWindow({
    Name = "RODASBR137 Hub | MM2 V4 (Solara)",
    LoadingTitle = "RODASBR137 Hub",
    LoadingSubtitle = "Made by: RODASBR137",
    ConfigurationSaving = {Enabled = true, FolderName = "RODASBR137_MM2", FileName = "ConfigV4_Solara"},
    KeySystem = false,
})

-- ==========================================
-- ABA VISUALS
-- ==========================================
local VisualsTab = Window:CreateTab("Visuals", 4483362458)
VisualsTab:CreateSection("Jogadores")
VisualsTab:CreateToggle({Name = "ESP Jogadores", CurrentValue = true, Flag = "ESP_Players",
    Callback = function(v) Config.ESP_Players = v; if not v then for p in pairs(EspCache) do cleanupPlayer(p) end end end})
VisualsTab:CreateToggle({Name = "Mostrar Nome dos Jogadores", CurrentValue = false, Flag = "ShowNames",
    Callback = function(v) Config.ShowNames = v; if not v then for p, d in pairs(NameCache) do if d.gui then d.gui:Destroy() end end; NameCache = {} end end})

VisualsTab:CreateSection("Itens")
VisualsTab:CreateToggle({Name = "ESP Moedas", CurrentValue = true, Flag = "ESP_Coins",
    Callback = function(v) Config.ESP_Coins = v; if not v then for _, h in pairs(CoinCache) do if h then h:Destroy() end end; CoinCache = {} end end})
VisualsTab:CreateToggle({Name = "ESP Armas no Chão", CurrentValue = true, Flag = "ESP_Guns",
    Callback = function(v) Config.ESP_Guns = v; if not v then for _, h in pairs(GunCache) do if h then h:Destroy() end end; GunCache = {} end end})

-- ==========================================
-- ABA COMBAT (Silent Aim removido)
-- ==========================================
local CombatTab = Window:CreateTab("Combat", 4483362458)
CombatTab:CreateSection("Aimbot (Solara)")

CombatTab:CreateToggle({Name = "Aimbot (Segurar Botão Direito)", CurrentValue = false, Flag = "Aimbot",
    Callback = function(v) Config.Aimbot = v end})
CombatTab:CreateSlider({Name = "Aimbot FOV", Range = {30, 500}, Increment = 10, Suffix = "px",
    CurrentValue = 150, Flag = "Aimbot_FOV",
    Callback = function(v) Config.Aimbot_FOV = v; if FOVCircle then FOVCircle.Radius = v end end})
CombatTab:CreateSlider({Name = "Aimbot Smoothness", Range = {0.05, 1}, Increment = 0.05,
    CurrentValue = 0.4, Flag = "AimbotSmooth",
    Callback = function(v) Config.AimbotSmooth = v end})
CombatTab:CreateToggle({Name = "Aimbot só Murderer (Sheriff mode)", CurrentValue = true, Flag = "AimbotOnlyMurderer",
    Callback = function(v) Config.AimbotOnlyMurderer = v end})
CombatTab:CreateToggle({Name = "Mostrar Círculo de FOV", CurrentValue = false, Flag = "ShowFOV",
    Callback = function(v) Config.ShowFOV = v end})

CombatTab:CreateSection("Auto-Combat")
CombatTab:CreateToggle({Name = "Auto-Shoot (Sheriff)", CurrentValue = false, Flag = "AutoShoot",
    Callback = function(v) Config.AutoShoot = v end})
CombatTab:CreateToggle({Name = "Kill Aura (Sheriff)", CurrentValue = false, Flag = "KillAura",
    Callback = function(v) Config.KillAura = v end})
CombatTab:CreateToggle({Name = "Murderer Aura (faca)", CurrentValue = false, Flag = "MurdererAura",
    Callback = function(v) Config.MurdererAura = v end})

-- ==========================================
-- ABA FARM
-- ==========================================
local FarmTab = Window:CreateTab("Farm", 4483362458)
FarmTab:CreateToggle({Name = "Auto Farm Moedas", CurrentValue = false, Flag = "AutoFarm",
    Callback = function(v) Config.AutoFarm = v end})
FarmTab:CreateToggle({Name = "Coin Vacuum (turbo)", CurrentValue = false, Flag = "CoinVacuum",
    Callback = function(v) Config.CoinVacuum = v end})

-- ==========================================
-- ABA MOVEMENT
-- ==========================================
local MoveTab = Window:CreateTab("Movement", 4483362458)
MoveTab:CreateToggle({Name = "Speed", CurrentValue = false, Flag = "Speed", Callback = function(v) Config.Speed = v end})
MoveTab:CreateSlider({Name = "WalkSpeed", Range = {16, 200}, Increment = 1, Suffix = " studs/s", CurrentValue = 30, Flag = "WalkSpeed", Callback = function(v) Config.WalkSpeed = v end})
MoveTab:CreateToggle({Name = "Fly", CurrentValue = false, Flag = "Fly", Callback = function(v) Config.Fly = v end})
MoveTab:CreateSlider({Name = "Fly Speed", Range = {10, 200}, Increment = 1, Suffix = " studs/s", CurrentValue = 50, Flag = "FlySpeed", Callback = function(v) Config.FlySpeed = v end})
MoveTab:CreateToggle({Name = "Noclip", CurrentValue = false, Flag = "Noclip", Callback = function(v) Config.Noclip = v end})
MoveTab:CreateToggle({Name = "Fullbright", CurrentValue = false, Flag = "Fullbright",
    Callback = function(v) Config.Fullbright = v
        if v then
            game.Lighting.Ambient = Color3.fromRGB(255, 255, 255)
            game.Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        else
            game.Lighting.Ambient = Color3.fromRGB(0, 0, 0)
            game.Lighting.OutdoorAmbient = Color3.fromRGB(128, 128, 128)
        end
    end})

-- ==========================================
-- ABA PROTECTION
-- ==========================================
local ProtTab = Window:CreateTab("Protection", 4483362458)
ProtTab:CreateSection("Anti-Cheat do Jogo")
ProtTab:CreateToggle({Name = "Anti-Murderer (Auto-Dodge)", CurrentValue = false, Flag = "AntiMurderer",
    Callback = function(v) Config.AntiMurderer = v end})
ProtTab:CreateSlider({Name = "Anti-Murderer Distância", Range = {5, 50}, Increment = 1, Suffix = " studs", CurrentValue = 15, Flag = "AntiMurdererDist",
    Callback = function(v) Config.AntiMurdererDist = v end})
ProtTab:CreateToggle({Name = "Anti-Void", CurrentValue = false, Flag = "AntiVoid",
    Callback = function(v) Config.AntiVoid = v end})
ProtTab:CreateToggle({Name = "Anti-Fling", CurrentValue = false, Flag = "AntiFling",
    Callback = function(v) Config.AntiFling = v end})
ProtTab:CreateToggle({Name = "Auto-Respawn Instantâneo", CurrentValue = false, Flag = "AutoRespawn",
    Callback = function(v) Config.AutoRespawn = v end})

-- ==========================================
-- ABA SPECTATE
-- ==========================================
local SpecTab = Window:CreateTab("Spectate", 4483362458)
SpecTab:CreateToggle({Name = "Spectate Murderer", CurrentValue = false, Flag = "SpectateMurderer",
    Callback = function(v)
        Config.SpectateMurderer = v
        if not v then
            local char = LocalPlayer.Character
            if char and char:FindFirstChildOfClass("Humanoid") then
                Camera.CameraSubject = char:FindFirstChildOfClass("Humanoid")
            end
        end
    end})
SpecTab:CreateToggle({Name = "Custom Crosshair", CurrentValue = false, Flag = "CustomCrosshair",
    Callback = function(v) Config.CustomCrosshair = v end})

-- ==========================================
-- ABA MISC
-- ==========================================
local MiscTab = Window:CreateTab("Misc", 4483362458)
MiscTab:CreateButton({Name = "Teleport para o Murderer",
    Callback = function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                if getRoleFromTools(p) == "Murderer" then
                    LocalPlayer.Character.HumanoidRootPart.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
                    break
                end
            end
        end
    end})
MiscTab:CreateButton({Name = "Teleport para o Sheriff",
    Callback = function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                if getRoleFromTools(p) == "Sheriff" then
                    LocalPlayer.Character.HumanoidRootPart.CFrame = p.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
                    break
                end
            end
        end
    end})

-- ==========================================
-- CUSTOM CROSSHAIR (igual)
-- ==========================================
local CrosshairGui = Instance.new("ScreenGui")
CrosshairGui.Name = "CustomCrosshair"
CrosshairGui.ResetOnSpawn = false
CrosshairGui.IgnoreGuiInset = true
CrosshairGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
local Crosshair = Instance.new("Frame")
Crosshair.Size = UDim2.new(0, 8, 0, 8)
Crosshair.Position = UDim2.new(0.5, -4, 0.5, -4)
Crosshair.BackgroundColor3 = Color3.fromRGB(0, 255, 128)
Crosshair.BorderSizePixel = 0
Crosshair.Visible = false
Crosshair.Parent = CrosshairGui
local CrossCorner = Instance.new("UICorner")
CrossCorner.CornerRadius = UDim.new(1, 0)
CrossCorner.Parent = Crosshair

-- ==========================================
-- MAIN LOOP (RenderStepped para o resto)
-- ==========================================
local lastDodge = 0
local lastShoot = 0
local lastAura = 0

RunService.RenderStepped:Connect(function()
    -- FOV CIRCLE
    if FOVCircle then
        if Config.ShowFOV then
            FOVCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
            FOVCircle.Visible = true
        else
            FOVCircle.Visible = false
        end
    end

    -- CROSSHAIR
    Crosshair.Visible = Config.CustomCrosshair

    -- SPEED
    if Config.Speed and LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
        LocalPlayer.Character:FindFirstChildOfClass("Humanoid").WalkSpeed = Config.WalkSpeed
    end

    -- FLY
    if Config.Fly and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        local hrp = LocalPlayer.Character.HumanoidRootPart
        local bv = hrp:FindFirstChild("FlyBV")
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = "FlyBV"
            bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
            bv.Parent = hrp
        end
        local dir = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir -= Vector3.yAxis end
        bv.Velocity = dir.Magnitude > 0 and (dir.Unit * Config.FlySpeed) or Vector3.zero
    else
        if LocalPlayer.Character then
            local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if hrp then local old = hrp:FindFirstChild("FlyBV"); if old then old:Destroy() end end
        end
    end

    -- NOCLIP
    if Config.Noclip and LocalPlayer.Character then
        for _, part in ipairs(LocalPlayer.Character:GetDescendants()) do
            if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
        end
    end

    -- ANTI-VOID
    if Config.AntiVoid and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        if LocalPlayer.Character.HumanoidRootPart.Position.Y < -50 then
            LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(SpawnPos)
        end
    end

    -- ANTI-FLING
    if Config.AntiFling and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp and hrp.AssemblyLinearVelocity.Magnitude > 500 then
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
    end

    -- AUTO-RESPAWN
    if Config.AutoRespawn and LocalPlayer.Character then
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            pcall(function() LocalPlayer.Character:BreakJoints() end)
        end
    end

    -- SPECTATE MURDERER
    if Config.SpectateMurderer then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and getRoleFromTools(p) == "Murderer" and p.Character then
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                if hum then Camera.CameraSubject = hum; break end
            end
        end
    end

    -- ANTI-MURDERER (AUTO-DODGE)
    if Config.AntiMurderer and tick() - lastDodge > 0.4 and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and getRoleFromTools(p) == "Murderer" and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                local dist = (p.Character.HumanoidRootPart.Position - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude
                if dist < Config.AntiMurdererDist then
                    lastDodge = tick()
                    local dir = (LocalPlayer.Character.HumanoidRootPart.Position - p.Character.HumanoidRootPart.Position).Unit
                    LocalPlayer.Character.HumanoidRootPart.CFrame = LocalPlayer.Character.HumanoidRootPart.CFrame + dir * 20 + Vector3.new(0, 5, 0)
                    break
                end
            end
        end
    end

    -- AUTO-SHOOT / KILL AURA
    if (Config.AutoShoot or Config.KillAura) and tick() - lastShoot > 0.15 and LocalPlayer.Character then
        local gun = nil
        for _, tool in ipairs(LocalPlayer.Character:GetChildren()) do
            if tool:IsA("Tool") and (tool.Name:lower():find("gun") or tool.Name:lower():find("sheriff")) then
                gun = tool; break
            end
        end
        if gun then
            local maxRange = Config.KillAura and 60 or Config.Aimbot_FOV
            local target = findTarget(maxRange, true)
            if target then
                lastShoot = tick()
                pcall(function() gun:Activate() end)
            end
        end
    end

    -- MURDERER AURA
    if Config.MurdererAura and tick() - lastAura > 0.3 and LocalPlayer.Character then
        local knife = nil
        for _, tool in ipairs(LocalPlayer.Character:GetChildren()) do
            if tool:IsA("Tool") and tool.Name:lower():find("knife") then knife = tool; break end
        end
        if knife and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                    local hum = p.Character:FindFirstChildOfClass("Humanoid")
                    if hum and hum.Health > 0 then
                        local dist = (p.Character.HumanoidRootPart.Position - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude
                        if dist < 10 then
                            lastAura = tick()
                            pcall(function() knife:Activate() end)
                            break
                        end
                    end
                end
            end
        end
    end

    -- AUTO FARM / COIN VACUUM
    if (Config.AutoFarm or Config.CoinVacuum) and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
        local nearest, nearestDist = nil, Config.CoinVacuum and 200 or 50
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and (obj.Name == "Coin" or obj.Name:lower():find("coin")) then
                local pos
                if obj:IsA("Model") then
                    local pp = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
                    if pp then pos = pp.Position end
                else
                    pos = obj.Position
                end
                if pos then
                    local d = (pos - LocalPlayer.Character.HumanoidRootPart.Position).Magnitude
                    if d < nearestDist then nearestDist = d; nearest = pos end
                end
            end
        end
        if nearest then
            LocalPlayer.Character.HumanoidRootPart.CFrame = CFrame.new(nearest + Vector3.new(0, 3, 0))
        end
    end

    -- ESP JOGADORES
    if Config.ESP_Players then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
                local cache = ensureESP(player, player.Character)
                if cache and cache.highlight then
                    local role = Roles[player] or getRoleFromTools(player)
                    local color = role == "Murderer" and Color3.fromRGB(255, 0, 0) or role == "Sheriff" and Color3.fromRGB(0, 150, 255) or Color3.fromRGB(0, 255, 0)
                    pcall(function()
                        cache.highlight.FillColor = color
                        cache.highlight.OutlineColor = color
                    end)
                end
            end
        end
    end

    -- NOMES
    if Config.ShowNames then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("Head") then
                ensureName(player, player.Character)
            end
        end
    end

    -- ESP MOEDAS
    if Config.ESP_Coins then
        for obj, hl in pairs(CoinCache) do
            if not isAlive(hl) or not isAlive(obj) then
                if hl then pcall(function() hl:Destroy() end) end
                CoinCache[obj] = nil
            end
        end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if (obj:IsA("BasePart") or obj:IsA("Model")) and (obj.Name == "Coin" or obj.Name:lower():find("coin")) and not CoinCache[obj] then
                local hl = Instance.new("Highlight")
                hl.FillColor = Color3.fromRGB(255, 215, 0)
                hl.OutlineColor = Color3.fromRGB(255, 215, 0)
                hl.Parent = obj
                CoinCache[obj] = hl
            end
        end
    end

    -- ESP ARMAS
    if Config.ESP_Guns then
        for obj, hl in pairs(GunCache) do
            if not isAlive(hl) or not isAlive(obj) then
                if hl then pcall(function() hl:Destroy() end) end
                GunCache[obj] = nil
            end
        end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            local n = obj.Name:lower()
            if (obj:IsA("Tool") or (obj:IsA("Model") and (n:find("drop") or n:find("gun") or n:find("knife") or n:find("revolver")))) and not GunCache[obj] then
                local hl = Instance.new("Highlight")
                hl.FillColor = Color3.fromRGB(255, 165, 0)
                hl.OutlineColor = Color3.fromRGB(255, 165, 0)
                hl.Parent = obj
                GunCache[obj] = hl
            end
        end
    end
end)

Rayfield:Notify({
    Title = "RODASBR137 Hub V4 (Solara)",
    Content = "Adaptado para Solara. Aimbot usa Scriptable Camera ou mousemoverel. Made by: RODASBR137",
    Duration = 6,
    Image = 4483362458,
})

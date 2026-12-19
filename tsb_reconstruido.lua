--[[
    NMasterScripts (TSB) — Reconstrucción legible y ordenada
    ========================================================
    Reconstruido a partir del script ofuscado con WeAreDevs v1.0.0.
    La lógica, textos, colores y valores numéricos se han extraído de la
    versión desofuscada; los comentarios indican las pequeñas decisiones
    tomadas donde el levantado de closures perdía alguna asignación.

    CONTROLES
    ---------
    * Botón X (arriba a la derecha del panel) : cierra la interfaz.
    * Botón − (junto a X)                        : minimiza o restaura el panel.
    * Arrastrar el panel                         : mueve la ventana.
    * Arrastrar el cuadro de FPS / Red           : lo coloca donde quieras.
    * Toggle "Cam Lock & Kill Aura"             : activa o desactiva el módulo. Al encenderlo
                                                  el auto cam bloquea y sigue al enemigo vivo
                                                  más cercano a <= 60 studs (también detrás),
                                                  como en el script original.
    * Click derecho                              : activa o desactiva el bloqueo de la cámara
                                                  con el módulo encendido: desactivarlo deja la
                                                  cámara libre; reactivarlo vuelve a seguir
                                                  automáticamente al más cercano.
    * R (con Salto Aéreo activo)                : impulso vertical (75).
    * Q (con Extensión de Dash activa)          : doble dash de dos impulsos suaves.
    * Mantener E (con Anti-Combo activo)        : ancla el HumanoidRootPart.

    AVISO
    -----
    Script de tipo hub/cheat para Roblox. Su uso puede infringir las normas
    de Roblox y provocar sanciones en la cuenta. Úsalo solo bajo tu propia
    responsabilidad y en entornos de prueba.
--]]

--------------------------------------------------------------------------------
-- 1. Servicios y espera de carga
--------------------------------------------------------------------------------

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Terrain = Workspace:FindFirstChildOfClass("Terrain")

-- Si el script se ejecuta de nuevo en la misma sesión, detiene la copia anterior.
local function resolveSharedEnv()
    if getgenv then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    if type(shared) == "table" then
        return shared
    end
    return _G
end

local sharedEnv = resolveSharedEnv()
local CLEANUP_KEY = "__TSB_NMasterCleanup"
if sharedEnv and type(sharedEnv[CLEANUP_KEY]) == "function" then
    pcall(sharedEnv[CLEANUP_KEY])
    sharedEnv[CLEANUP_KEY] = nil
end

if not game:IsLoaded() then
    game.Loaded:Wait()
end

--------------------------------------------------------------------------------
-- 2. Utilidades generales
--------------------------------------------------------------------------------

local function rgb(r, g, b)
    return Color3.fromRGB(r, g, b)
end

local function fmt1(n)
    return string.format("%.1f", n)
end

local function clamp(value, minValue, maxValue)
    if value < minValue then
        return minValue
    elseif value > maxValue then
        return maxValue
    end
    return value
end

local function clearTable(t)
    if table.clear then
        table.clear(t)
        return
    end
    for key in pairs(t) do
        t[key] = nil
    end
end

-- Guarda conexiones activas para poder desconectarlas al cerrar o reejecutar.
local connections = {}

local function trackConnection(connection)
    connections[#connections + 1] = connection
    return connection
end

-- Crea una instancia aplicando propiedades y, opcionalmente, su padre.
local function create(className, props, parent)
    local instance = Instance.new(className)
    if props then
        for key, value in pairs(props) do
            instance[key] = value
        end
    end
    if parent then
        instance.Parent = parent
    end
    return instance
end

-- Devuelve los personajes válidos de Workspace.Live o Workspace.Characters:
-- Model con HumanoidRootPart y Humanoid, con vida > 0, excluyendo al jugador
-- local, "Player1" y su propio personaje.
local function getCharacters()
    local list = {}
    local container = Workspace:FindFirstChild("Live") or Workspace:FindFirstChild("Characters")
    if not container then
        return list
    end

    for _, model in ipairs(container:GetChildren()) do
        local isCharacter = model:IsA("Model")
            and model:FindFirstChild("HumanoidRootPart") ~= nil
            and model:FindFirstChild("Humanoid") ~= nil
        if isCharacter then
            local isOtherPlayer = model.Name ~= LocalPlayer.Name
                and model.Name ~= "Player1"
                and (LocalPlayer.Character == nil or model ~= LocalPlayer.Character)
            if isOtherPlayer and model.Humanoid.Health > 0 then
                table.insert(list, model)
            end
        end
    end
    return list
end

-- Devuelve (personaje, HumanoidRootPart, Humanoid) del jugador local.
local function getOwnCharacter()
    local char = LocalPlayer.Character
    if not char then
        return nil
    end
    return char, char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Humanoid")
end

--------------------------------------------------------------------------------
-- 3. Constantes de configuración
--------------------------------------------------------------------------------

local TIMING = {
    targetHide = 6,            -- tiempo sin objetivo para ocultar el panel de objetivo
    tween = 0.18,              -- duración de las animaciones de la interfaz
    dashDelay = 0.12,          -- retardo antes de iniciar el dash
    toggleDebounce = 0.15,     -- evita que un mismo click derecho se registre dos veces
    performanceInterval = 1.0, -- cada cuánto se muestrean FPS y red
}

local LIMITS = {
    killAuraAutoRange = 60,  -- distancia máxima para seguir al enemigo vivo más cercano
    faceTargetRange = 16,    -- distancia máxima para girar hacia el objetivo
    camLockSmoothing = 42,   -- respuesta del suavizado exponencial de la cámara (1/s)
    camLockLead = 0.06,      -- segundos de predicción del movimiento del objetivo
    camLockMaxLead = 4,      -- studs máximos de adelanto de la predicción
    airJumpPower = 75,       -- velocidad vertical del salto aéreo
    dashDistance = 12,       -- studs totales que recorren los dos impulsos del dash
    dashBursts = 2,          -- número de impulsos (doble dash)
    dashBurstDuration = 0.14, -- duración en segundos de cada impulso
    dashBurstGap = 0.05,     -- pausa breve entre impulsos en segundos
    speedStep = 0.06,        -- studs por frame a 60 FPS del speed bypass (mitad que antes)
    fogEnd = 9000000000,
    fpsLow = 30,             -- por debajo de este FPS el contador se muestra rojo
    pingHigh = 150,          -- a partir de estos ms el contador se muestra rojo
    pingMultiplier = 1000,   -- GetNetworkPing() ya devuelve ida y vuelta en segundos
    shadowFollowAlpha = 0.7, -- suavizado del marcador que sigue los pies del enemigo
    shadowSnapDistance = 10, -- si el objetivo se aleja más que esto, el marcador se pega
    shadowFeetOffset = 0.01, -- elevación mínima del anillo sobre la planta de los pies
}

local COLORS = {
    panel = rgb(14, 17, 27),
    panelAlt = rgb(20, 25, 39),
    panelStroke = rgb(70, 86, 120),
    panelHeader = rgb(20, 25, 39),
    panelTitle = rgb(244, 247, 255),
    accent = rgb(0, 196, 255),
    accent2 = rgb(130, 96, 255),
    sectionTitle = rgb(0, 196, 255),
    toggleText = rgb(218, 226, 242),
    textDim = rgb(125, 140, 170),
    row = rgb(23, 29, 44),
    toggleOff = rgb(42, 50, 70),
    toggleOn = rgb(0, 190, 255),
    knob = rgb(255, 255, 255),

    topBar = rgb(10, 13, 20),

    targetBg = rgb(14, 18, 28),
    targetStroke = rgb(0, 196, 255),
    targetName = rgb(245, 248, 255),
    targetHealth = rgb(70, 235, 160),

    fpsGood = rgb(90, 235, 165),
    fpsBad = rgb(255, 90, 105),
    pingGood = rgb(120, 200, 255),
    pingBad = rgb(255, 90, 105),

    closeButton = rgb(150, 165, 195),
    closeHover = rgb(255, 80, 95),
    closeHoverBg = rgb(70, 28, 38),

    lockText = rgb(0, 220, 255),

    healthBg = rgb(10, 13, 20),
    healthGood = rgb(48, 230, 150),
    healthMedium = rgb(255, 196, 70),
    healthLow = rgb(255, 78, 95),
    healthTextStroke = rgb(0, 0, 0),

    hitboxDefault = rgb(200, 212, 235),
    hitboxAttacking = rgb(0, 176, 255),
    hitboxDeathCounter = rgb(255, 40, 60),

    shadowEsp = rgb(255, 48, 62),
}

--------------------------------------------------------------------------------
-- 4. Estado de los toggles
--------------------------------------------------------------------------------

local state = {
    antiLag = false,
    hitbox = false,
    shadowEsp = false,
    airJump = false,
    dashExtend = false,
    speedBypass = false,
    killAura = false,
    antiCombo = false,
}

-- Bloqueo de cámara (auto cam): se activa solo al encender el módulo y el
-- click derecho lo activa/desactiva sin apagar el módulo. camLockTarget es el
-- enemigo seguido actualmente (se elige cada frame al más cercano dentro de
-- killAuraAutoRange) y camLockDir es la dirección suavizada hacia la que mira
-- la cámara.
local camLockActive = false
local camLockTarget = nil
local camLockDir = nil
local lastKillAuraClickAt = 0

--------------------------------------------------------------------------------
-- 5. Referencias a la interfaz (se asignan al construirla)
--------------------------------------------------------------------------------

local ui
local targetShownAt = 0

local function showTarget(character, humanoid, health)
    if not ui or not ui.targetFrame then
        return
    end
    targetShownAt = tick()
    ui.targetFrame.Visible = true
    ui.targetNameLabel.Text = "OBJETIVO: " .. string.upper(character.Name)

    local remaining = health or humanoid.Health
    local healthPct = 0
    if humanoid.MaxHealth > 0 then
        healthPct = clamp(remaining / humanoid.MaxHealth * 100, 0, 100)
    end
    ui.targetHealthLabel.Text = "VIDA: " .. fmt1(healthPct) .. "%"
    if ui.targetBarFill then
        ui.targetBarFill.Size = UDim2.new(healthPct / 100, 0, 1, 0)
        if healthPct > 50 then
            ui.targetBarFill.BackgroundColor3 = COLORS.healthGood
        elseif healthPct > 25 then
            ui.targetBarFill.BackgroundColor3 = COLORS.healthMedium
        else
            ui.targetBarFill.BackgroundColor3 = COLORS.healthLow
        end
    end
end

--------------------------------------------------------------------------------
-- 6. Comprobaciones de combate: Death Counter (Saitama) y ataque
--------------------------------------------------------------------------------

-- Normaliza nombres/valores para detectar etiquetas como "DeathCounter",
-- "Death Counter", "death_counter", etc.
local function normalizeTag(value)
    if type(value) ~= "string" then
        return ""
    end
    return string.lower(value):gsub("[%s_%-%.]+", "")
end

local function isDeathCounterTag(name)
    local norm = normalizeTag(name)
    return norm:find("deathcounter", 1, true) ~= nil
        or norm == "counter"
        or norm == "countering"
        or norm == "iscountering"
        or norm == "incounter"
end

local function isTruthyCounterValue(value)
    if value == true then
        return true
    end
    if type(value) == "number" then
        return value > 0
    end
    if type(value) == "string" then
        local raw = string.lower(value)
        if raw == "" or raw == "false" or raw == "0" or raw == "none" or raw == "n/a"
            or raw == "idle" or raw == "ready" or raw == "inactive" or raw == "off" then
            return false
        end
        return true
    end
    return false
end

local function hasDeathCounterTag(instance)
    local ok, value = pcall(function()
        return instance.Value
    end)
    local hasValue = ok and value ~= nil
    if isDeathCounterTag(instance.Name) then
        if not hasValue then
            return true
        end
        return isTruthyCounterValue(value)
    end
    if hasValue and (type(value) == "string" or type(value) == "boolean" or type(value) == "number") then
        local normValue = normalizeTag(tostring(value))
        if normValue:find("deathcounter", 1, true)
            or normValue == "counter"
            or normValue == "countering" then
            return true
        end
    end
    return false
end

-- Devuelve true solo mientras el personaje está en estado de Death Counter
-- (el contraataque de Saitama). No usa ForceField ni iframes genéricos.
local function isDeathCountering(model)
    local humanoid = model:FindFirstChild("Humanoid")
    local nodes = { model }
    if humanoid then
        nodes[#nodes + 1] = humanoid
    end

    for _, node in ipairs(nodes) do
        local ok, attributes = pcall(function()
            return node:GetAttributes()
        end)
        if ok and type(attributes) == "table" then
            for attrName, value in pairs(attributes) do
                local attrNorm = normalizeTag(attrName)
                local valueNorm = type(value) == "string" and normalizeTag(value) or ""
                local looksLikeCounter = isDeathCounterTag(attrName)
                    or attrNorm == "state"
                    or attrNorm == "status"
                    or attrNorm == "move"
                    or attrNorm == "moveset"
                if looksLikeCounter then
                    if valueNorm:find("deathcounter", 1, true)
                        or valueNorm == "counter"
                        or valueNorm == "countering" then
                        return true
                    end
                    if isDeathCounterTag(attrName) and isTruthyCounterValue(value) then
                        return true
                    end
                end
            end
        end
    end

    -- Etiquetas/valores en el modelo (p. ej. BoolValue/StringValue "DeathCounter").
    for _, child in ipairs(model:GetChildren()) do
        if hasDeathCounterTag(child) then
            return true
        end
        for _, sub in ipairs(child:GetChildren()) do
            if hasDeathCounterTag(sub) then
                return true
            end
        end
    end

    -- Animación de Death Counter en curso.
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        local ok, tracks = pcall(function()
            return animator:GetPlayingAnimationTracks()
        end)
        if ok and type(tracks) == "table" then
            for _, track in ipairs(tracks) do
                if track and track.IsPlaying then
                    local norm = normalizeTag(track.Name or "")
                    if norm:find("deathcounter", 1, true)
                        or norm == "counter"
                        or norm == "countering" then
                        return true
                    end
                end
            end
        end
    end

    return false
end

-- Devuelve true si el Humanoid está reproduciendo una animación de ataque
-- (punch, m1, combo, strike, hit, attack) o de prioridad Action2/3/4.
local function isAttacking(model)
    local humanoid = model:FindFirstChild("Humanoid")
    if not humanoid or humanoid.Health <= 0 then
        return false
    end

    local animator = humanoid:FindFirstChildOfClass("Animator")
    if not animator then
        return false
    end

    local attackNames = { "punch", "m1", "combo", "strike", "hit", "attack" }
    for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
        if track.IsPlaying and (track.Weight > 0.01 or track.Speed > 0) then
            local name = string.lower(track.Name)
            for _, pattern in ipairs(attackNames) do
                if string.find(name, pattern, 1, true) then
                    return true
                end
            end
            if track.Priority == Enum.AnimationPriority.Action2
                or track.Priority == Enum.AnimationPriority.Action3
                or track.Priority == Enum.AnimationPriority.Action4 then
                return true
            end
        end
    end
    return false
end

--------------------------------------------------------------------------------
-- 7. Sistemas visuales y de movimiento
--------------------------------------------------------------------------------

-- 7.1 AntiLag de Rendimiento ---------------------------------------------------

local antiLagDescendantsConnection = nil

local EFFECT_CLASSES = {
    PostEffect = true,
    SunRaysEffect = true,
    BloomEffect = true,
    BlurEffect = true,
    DepthOfFieldEffect = true,
    ColorCorrectionEffect = true,
}

local PARTICLE_CLASSES = {
    ParticleEmitter = true,
    Trail = true,
    Smoke = true,
    Fire = true,
    Sparkles = true,
}

local function optimizeInstance(instance)
    if instance:IsA("BasePart") then
        instance.CastShadow = false
        instance.Reflectance = 0
    elseif PARTICLE_CLASSES[instance.ClassName] then
        instance.Enabled = false
    end
    if instance:IsA("MeshPart") then
        pcall(function()
            instance.RenderFidelity = Enum.RenderFidelity.Performance
        end)
    end
end

local function optimizeAllDescendants()
    local count = 0
    for _, descendant in ipairs(Workspace:GetDescendants()) do
        optimizeInstance(descendant)
        count = count + 1
        if count % 1000 == 0 then
            task.wait()
        end
    end
end

local function setAntiLag(enabled)
    state.antiLag = enabled

    if enabled then
        Lighting.GlobalShadows = false
        Lighting.FogEnd = LIMITS.fogEnd
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
        Lighting.ShadowSoftness = 0
        Lighting.Brightness = 1.2
        Lighting.ClockTime = 14
        pcall(function()
            sethiddenproperty(Lighting, "Technology", 2)
        end)

        for _, child in ipairs(Lighting:GetChildren()) do
            if EFFECT_CLASSES[child.ClassName]
                or child:IsA("PostEffect") or child:IsA("SunRaysEffect")
                or child:IsA("BloomEffect") or child:IsA("BlurEffect")
                or child:IsA("DepthOfFieldEffect") or child:IsA("ColorCorrectionEffect") then
                child.Enabled = false
            end
        end

        if Terrain then
            Terrain.Decoration = false
            Terrain.WaterWaveSize = 0
        end

        task.spawn(optimizeAllDescendants)
        antiLagDescendantsConnection = Workspace.DescendantAdded:Connect(optimizeInstance)

        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        if setfpscap then
            pcall(setfpscap, 360)
        end
    else
        if antiLagDescendantsConnection then
            antiLagDescendantsConnection:Disconnect()
            antiLagDescendantsConnection = nil
        end
        Lighting.GlobalShadows = true
        Lighting.Brightness = 2
        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic
        end)
    end
end

-- 7.2 Hitbox Visualizer (esferas TrueHTBX) --------------------------------------

local hitboxParts = {} -- [Part] = Model

local function createHitbox(character)
    local hitbox = create("Part", {
        Name = "TrueHTBX",
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(9.5, 9.5, 9.5),
        Material = Enum.Material.SmoothPlastic,
        Color = COLORS.hitboxDefault,
        Transparency = 0.82,
        CanCollide = false,
        CanQuery = false,
        Anchored = true,
        CastShadow = false,
    }, character)
    hitboxParts[hitbox] = character
    return hitbox
end

local function styleHitbox(hitbox, character)
    if isDeathCountering(character) then
        -- Rojo solo para el Death Counter de Saitama.
        hitbox.Color = COLORS.hitboxDeathCounter
        hitbox.Material = Enum.Material.Neon
        hitbox.Transparency = 0.35
    elseif isAttacking(character) then
        hitbox.Color = COLORS.hitboxAttacking
        hitbox.Material = Enum.Material.Neon
        hitbox.Transparency = 0.55
    else
        hitbox.Color = COLORS.hitboxDefault
        hitbox.Material = Enum.Material.SmoothPlastic
        hitbox.Transparency = 0.82
    end
end

local function updateHitboxes()
    for _, character in ipairs(getCharacters()) do
        local root = character:FindFirstChild("HumanoidRootPart")
        if root then
            local hitbox = character:FindFirstChild("TrueHTBX") or createHitbox(character)
            hitbox.CFrame = root.CFrame
            styleHitbox(hitbox, character)
        end
    end

    for part, model in pairs(hitboxParts) do
        local invalid = not part.Parent
            or not model
            or not model.Parent
            or not model:FindFirstChild("HumanoidRootPart")
            or not model:FindFirstChild("Humanoid")
            or model.Humanoid.Health <= 0
        if invalid then
            part:Destroy()
            hitboxParts[part] = nil
        end
    end
end

local function clearHitboxes()
    for part in pairs(hitboxParts) do
        part:Destroy()
    end
    clearTable(hitboxParts)
end

local function setHitbox(enabled)
    state.hitbox = enabled
    if not enabled then
        clearHitboxes()
    end
end

-- 7.3 Shadow ESP (anillo rojo al ras de los pies, también en el aire) ----------

local SHADOW_FOLDER_NAME = "NMaster_ShadowESP"
local SHADOW_THICKNESS = 0.06
local SHADOW_DIAMETER = 5.2
local SHADOW_PULSE_SPEED = 5
local SHADOW_BODY_PARTS = {
    HumanoidRootPart = true,
    Head = true,
    Torso = true,
    UpperTorso = true,
    LowerTorso = true,
    ["Left Leg"] = true,
    ["Right Leg"] = true,
    ["Left Arm"] = true,
    ["Right Arm"] = true,
    LeftUpperLeg = true,
    LeftLowerLeg = true,
    LeftFoot = true,
    RightUpperLeg = true,
    RightLowerLeg = true,
    RightFoot = true,
    Foot = true,
    LeftUpperArm = true,
    LeftLowerArm = true,
    LeftHand = true,
    RightUpperArm = true,
    RightLowerArm = true,
    RightHand = true,
}

local shadowFolder = nil
local shadowParts = {} -- [Model] = { part = Part, initialized = boolean }

local function getShadowFolder()
    if shadowFolder and shadowFolder.Parent then
        return shadowFolder
    end
    local oldFolder = Workspace:FindFirstChild(SHADOW_FOLDER_NAME)
    if oldFolder then
        oldFolder:Destroy()
    end
    shadowFolder = create("Folder", { Name = SHADOW_FOLDER_NAME }, Workspace)
    return shadowFolder
end

local function createShadowEsp(parent)
    return create("Part", {
        Name = "ShadowESP",
        Anchored = true,
        CanCollide = false,
        CanQuery = false,
        CanTouch = false,
        Massless = true,
        Shape = Enum.PartType.Cylinder,
        Size = Vector3.new(SHADOW_THICKNESS, SHADOW_DIAMETER, SHADOW_DIAMETER),
        Material = Enum.Material.Neon,
        Color = COLORS.shadowEsp,
        Transparency = 0.25,
        CastShadow = false,
    }, parent)
end

-- Calcula la altura de la planta de los pies a partir de las partes del cuerpo.
local function getCharacterFeetY(character, root)
    local lowestY = nil
    for _, child in ipairs(character:GetChildren()) do
        if child:IsA("BasePart") and SHADOW_BODY_PARTS[child.Name] then
            local bottom = child.Position.Y - child.Size.Y * 0.5
            if not lowestY or bottom < lowestY then
                lowestY = bottom
            end
        end
    end
    if not lowestY then
        lowestY = root.Position.Y - 2.8
    end
    return lowestY
end

local function updateShadowEsp()
    local characters = getCharacters()
    local present = {}
    local folder = getShadowFolder()
    local pulse = 0.26 + math.sin(tick() * SHADOW_PULSE_SPEED) * 0.07

    for _, character in ipairs(characters) do
        local root = character:FindFirstChild("HumanoidRootPart")
        if root then
            present[character] = true

            local entry = shadowParts[character]
            if not entry or not entry.part or not entry.part.Parent then
                if entry and entry.part then
                    entry.part:Destroy()
                end
                -- Elimina un marcador antiguo si estaba dentro del modelo.
                local legacy = character:FindFirstChild("ShadowESP")
                if legacy then
                    legacy:Destroy()
                end
                entry = {
                    part = createShadowEsp(folder),
                    initialized = false,
                }
                shadowParts[character] = entry
            end

            local esp = entry.part
            local feetY = getCharacterFeetY(character, root)
            local targetPos = Vector3.new(
                root.Position.X,
                feetY + SHADOW_THICKNESS * 0.5 + LIMITS.shadowFeetOffset,
                root.Position.Z
            )
            local targetCF = CFrame.new(targetPos) * CFrame.Angles(0, 0, math.rad(90))

            if not entry.initialized
                or (esp.Position - targetPos).Magnitude > LIMITS.shadowSnapDistance then
                esp.CFrame = targetCF
                entry.initialized = true
            else
                esp.CFrame = esp.CFrame:Lerp(targetCF, LIMITS.shadowFollowAlpha)
            end
            esp.Transparency = pulse
        end
    end

    for character, entry in pairs(shadowParts) do
        if not present[character] or not entry.part or not entry.part.Parent then
            if entry.part then
                entry.part:Destroy()
            end
            shadowParts[character] = nil
        end
    end
end

local function clearShadowEsp()
    for character, entry in pairs(shadowParts) do
        if entry.part then
            entry.part:Destroy()
        end
        shadowParts[character] = nil
    end
    if shadowFolder and shadowFolder.Parent then
        shadowFolder:Destroy()
    end
    shadowFolder = nil
end

local function setShadowEsp(enabled)
    state.shadowEsp = enabled
    if enabled then
        getShadowFolder()
    else
        clearShadowEsp()
    end
end

-- 7.4 Movimiento: salto aéreo, dash y speed bypass -----------------------------

local function tryAirJump()
    if not state.airJump then
        return
    end
    local _, root = getOwnCharacter()
    if root then
        root.Velocity = Vector3.new(root.Velocity.X, LIMITS.airJumpPower, root.Velocity.Z)
    end
end

-- Dash tipo "doble dash": en vez de sumar 1.5 studs durante 8 frames seguidos
-- (saltos bruscos y dependientes de los FPS), reparte 12 studs en dos impulsos
-- de 6 studs. Cada impulso dura 0.14 s con curva ease-out (arranca rápido y
-- frena solo) y entre ambos hay una pausa de 0.05 s, como pulsar el dash dos
-- veces. Usa el deltaTime real de cada frame y sigue la dirección actual del
-- personaje. La distancia recorrida se calcula con una función del tiempo, de
-- modo que un frame lento no rompe el total ni genera saltos artificiales.
local activeDash = nil

local function dashDistanceAt(t, dash)
    local burstDistance = dash.distance / dash.bursts
    local cycle = dash.burstDuration + dash.burstGap
    local total = 0
    for i = 0, dash.bursts - 1 do
        local localT = t - i * cycle
        if localT > 0 then
            local u = clamp(localT / dash.burstDuration, 0, 1)
            total = total + burstDistance * (1 - (1 - u) * (1 - u))
        end
    end
    return total
end

local function startDashCFrame()
    local _, root, humanoid = getOwnCharacter()
    if not (root and humanoid and humanoid.Health > 0) then
        return
    end

    local direction = humanoid.MoveDirection
    if direction.Magnitude <= 0.1 then
        direction = root.CFrame.LookVector
    end
    if direction.Magnitude <= 0.001 then
        return
    end

    local bursts = math.max(1, LIMITS.dashBursts)
    activeDash = {
        elapsed = 0,
        direction = direction.Unit,
        distance = LIMITS.dashDistance,
        bursts = bursts,
        burstDuration = LIMITS.dashBurstDuration,
        burstGap = LIMITS.dashBurstGap,
        totalDuration = bursts * LIMITS.dashBurstDuration + (bursts - 1) * LIMITS.dashBurstGap,
    }
end

local function updateDash(deltaTime)
    if not activeDash then
        return
    end

    local _, root, humanoid = getOwnCharacter()
    if not (root and humanoid and humanoid.Health > 0) then
        activeDash = nil
        return
    end

    local dt = clamp(deltaTime or (1 / 60), 0, 0.1)
    local direction = humanoid.MoveDirection
    if direction.Magnitude > 0.1 then
        activeDash.direction = direction.Unit
    end

    local t0 = activeDash.elapsed
    local t1 = t0 + dt
    local step = dashDistanceAt(t1, activeDash) - dashDistanceAt(t0, activeDash)
    if step > 0 then
        root.CFrame = root.CFrame + activeDash.direction * step
    end

    activeDash.elapsed = t1
    if t1 >= activeDash.totalDuration then
        activeDash = nil
    end
end

local function tryDashExtend()
    if not state.dashExtend then
        return
    end
    task.delay(TIMING.dashDelay, function()
        local _, root, humanoid = getOwnCharacter()
        if root and humanoid and humanoid.Health > 0 then
            startDashCFrame()
        end
    end)
end

-- Speed bypass: 0.06 studs por frame a 60 FPS (3.6 studs/s). Se escala con el
-- deltaTime real para mantener la misma velocidad a cualquier FPS.
local function updateSpeedBypass(deltaTime)
    local _, root, humanoid = getOwnCharacter()
    if root and humanoid and humanoid.Health > 0 and humanoid.MoveDirection.Magnitude > 0.1 then
        local dt = clamp(deltaTime or (1 / 60), 0, 0.1)
        root.CFrame = root.CFrame + humanoid.MoveDirection * (LIMITS.speedStep * 60 * dt)
    end
end

local function setSpeedBypass(enabled)
    state.speedBypass = enabled
end

-- 7.5 Kill Aura & Cam Lock -----------------------------------------------------
--
-- Auto cam fiel al script original (fn_3147318 y fn_3603458), potenciado:
--   * El toggle "Cam Lock & Kill Aura" enciende o apaga el módulo. Al encenderlo
--     el auto cam bloquea y sigue al enemigo vivo más cercano dentro de
--     killAuraAutoRange (60 studs), esté delante o detrás.
--   * Click derecho activa o desactiva el bloqueo de cámara sin apagar el
--     módulo: al desactivarlo la cámara queda libre; al reactivarlo vuelve a
--     seguir automáticamente al más cercano.
--   * Mientras el bloqueo está activo el objetivo se recalcula cada frame: si
--     muere, se aleja o aparece otro más cercano, el objetivo cambia solo.
--     Nunca se queda atascado en un solo objetivo.
--   * La cámara gira suavemente hasta apuntar a la cabeza del objetivo (con
--     predicción de su velocidad) sin mover su posición y, con click izquierdo
--     mantenido a <= 16 studs, el personaje se orienta hacia él.

local KILL_AURA_BIND_NAME = "TSB_KillAuraCamera"
local LOCK_MARKER_NAME = "TSB_LockMarker"
local lockMarker = nil
local lockMarkerTarget = nil

-- Punto visible del personaje para apuntar (cabeza o raíz).
local function getTargetCenter(target)
    local root = target:FindFirstChild("HumanoidRootPart")
    if not root then
        return nil
    end
    local head = target:FindFirstChild("Head")
    return head and head.Position or (root.Position + Vector3.new(0, 1.5, 0))
end

-- Punto de apuntado de la cámara: cabeza o raíz con una pequeña predicción del
-- movimiento para no quedarse atrás si el enemigo sale volando.
local function getTargetAimPosition(target)
    local root = target:FindFirstChild("HumanoidRootPart")
    local aim = getTargetCenter(target)
    if not (root and aim) then
        return nil
    end

    local velocity = nil
    local ok, assemblyVelocity = pcall(function()
        return root.AssemblyLinearVelocity
    end)
    if ok and assemblyVelocity then
        velocity = assemblyVelocity
    elseif root.Velocity then
        velocity = root.Velocity
    end

    if velocity then
        local lead = velocity * LIMITS.camLockLead
        if lead.Magnitude > LIMITS.camLockMaxLead then
            lead = lead.Unit * LIMITS.camLockMaxLead
        end
        aim = aim + lead
    end
    return aim
end

-- Enemigo vivo más cercano dentro de maxRange. No usa la cámara ni la pantalla,
-- así que también encuentra enemigos que están detrás del jugador.
local function findNearestCharacter(maxRange)
    local _, ownRoot = getOwnCharacter()
    if not ownRoot then
        return nil
    end

    local nearestCharacter = nil
    local nearestDistance = maxRange
    for _, character in ipairs(getCharacters()) do
        local targetRoot = character:FindFirstChild("HumanoidRootPart")
        local targetHumanoid = character:FindFirstChild("Humanoid")
        if targetRoot and targetHumanoid and targetHumanoid.Health > 0 then
            local distance = (ownRoot.Position - targetRoot.Position).Magnitude
            if distance <= nearestDistance then
                nearestDistance = distance
                nearestCharacter = character
            end
        end
    end
    return nearestCharacter
end

local function clearLockMarker()
    if lockMarker then
        lockMarker:Destroy()
    end
    lockMarker = nil
    lockMarkerTarget = nil
end

-- Indicador moderno sobre el objetivo bloqueado.
local function updateLockMarker(target)
    if target == lockMarkerTarget and lockMarker and lockMarker.Parent then
        return
    end
    clearLockMarker()
    if not target then
        return
    end

    local host = target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")
    if not host then
        return
    end

    local billboard = create("BillboardGui", {
        Name = LOCK_MARKER_NAME,
        Size = UDim2.new(0, 154, 0, 38),
        StudsOffset = Vector3.new(0, 5.4, 0),
        AlwaysOnTop = true,
        MaxDistance = 500,
    }, host)

    local card = create("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = COLORS.panel,
        BackgroundTransparency = 0.32,
        BorderSizePixel = 0,
    }, billboard)
    create("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
    create("UIStroke", {
        Color = COLORS.accent,
        Thickness = 1.2,
        Transparency = 0.45,
    }, card)

    create("TextLabel", {
        Size = UDim2.new(1, -12, 0, 20),
        Position = UDim2.new(0, 6, 0, 3),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = COLORS.lockText,
        Text = "OBJETIVO BLOQUEADO",
    }, card)
    create("TextLabel", {
        Size = UDim2.new(1, -12, 0, 12),
        Position = UDim2.new(0, 6, 0, 21),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamSemibold,
        TextSize = 8,
        TextColor3 = COLORS.textDim,
        Text = "CLICK DERECHO PARA SOLTAR",
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, card)

    lockMarker = billboard
    lockMarkerTarget = target
end

-- Estado que se muestra en el panel de combate.
local function updateCombatStatus()
    if not (ui and ui.combatStatusLabel) then
        return
    end
    if not state.killAura then
        ui.combatStatusLabel.Text = "CAM APAGADA · ACTIVA EL TOGGLE"
        ui.combatStatusLabel.TextColor3 = COLORS.textDim
    elseif not camLockActive then
        ui.combatStatusLabel.Text = "CAM LIBRE · CLICK DERECHO PARA ACTIVAR"
        ui.combatStatusLabel.TextColor3 = COLORS.textDim
    elseif camLockTarget and camLockTarget.Parent then
        ui.combatStatusLabel.Text = "AUTO: " .. string.upper(camLockTarget.Name) .. " · CLICK DERECHO PARA SOLTAR"
        ui.combatStatusLabel.TextColor3 = COLORS.accent
    else
        ui.combatStatusLabel.Text = "BLOQUEO ACTIVO · SIN OBJETIVOS EN RANGO"
        ui.combatStatusLabel.TextColor3 = COLORS.textDim
    end
end

local function resetCameraLockState()
    camLockDir = nil
    camLockTarget = nil
end

-- Cambia el objetivo seguido por el bloqueo: actualiza el marcador sobre la
-- cabeza, el panel de objetivo y el estado del panel. Con target = nil lo
-- oculta todo y reinicia la orientación suavizada (la cámara queda libre).
local function setCamLockTarget(target)
    if target then
        camLockTarget = target
        local targetHumanoid = target:FindFirstChild("Humanoid")
        if targetHumanoid then
            showTarget(target, targetHumanoid, targetHumanoid.Health)
        end
        updateLockMarker(target)
    else
        resetCameraLockState()
        clearLockMarker()
        if ui and ui.targetFrame then
            ui.targetFrame.Visible = false
        end
    end
    updateCombatStatus()
end

local function updateKillAura(deltaTime)
    if not state.killAura then
        return
    end

    local _, root, humanoid = getOwnCharacter()
    if not (root and humanoid and humanoid.Health > 0) then
        -- Si el jugador muere o desaparece, se oculta el objetivo pero el
        -- bloqueo sigue activo para reanudar el auto cam al reaparecer.
        if camLockTarget or lockMarker then
            setCamLockTarget(nil)
        end
        return
    end

    -- Sin bloqueo activo no se toca la cámara ni se sigue a nadie.
    if not camLockActive then
        return
    end

    -- El objetivo se recalcula cada frame: siempre el más cercano en rango,
    -- esté delante o detrás. Nunca se queda fijo en un solo enemigo.
    local target = findNearestCharacter(LIMITS.killAuraAutoRange)
    if target ~= camLockTarget then
        setCamLockTarget(target)
    end
    if not target then
        return
    end

    -- Refresca la vida del objetivo (el marcador no se recrea si ya existe).
    local targetHumanoid = target:FindFirstChild("Humanoid")
    if targetHumanoid then
        showTarget(target, targetHumanoid, targetHumanoid.Health)
    end
    updateLockMarker(target)

    local aim = getTargetAimPosition(target)
    if not aim then
        return
    end

    -- Orientación de la cámara: se interpola el ángulo entre la dirección
    -- actual (camLockDir) y la deseada con respuesta exponencial rápida.
    -- Funciona también cuando el objetivo está justo detrás (180°).
    local camera = Workspace.CurrentCamera
    if camera then
        local camPos = camera.CFrame.Position
        local offset = aim - camPos
        local distance = offset.Magnitude
        if distance > 0.001 then
            local desiredDir = offset.Unit
            if not camLockDir then
                camLockDir = camera.CFrame.LookVector
            end

            local dt = clamp(deltaTime or (1 / 60), 0, 0.1)
            local alpha = 1 - math.exp(-LIMITS.camLockSmoothing * dt)
            alpha = clamp(alpha, 0, 0.95)

            local dot = clamp(camLockDir:Dot(desiredDir), -1, 1)
            local angle = math.acos(dot)
            if angle > 0.0005 then
                local step = angle * alpha
                if angle - step <= 0.001 then
                    camLockDir = desiredDir
                else
                    local axis = camLockDir:Cross(desiredDir)
                    if axis.Magnitude < 0.0001 then
                        axis = camLockDir:Cross(Vector3.new(0, 1, 0))
                        if axis.Magnitude < 0.0001 then
                            axis = Vector3.new(1, 0, 0)
                        end
                    end
                    axis = axis.Unit
                    local cosStep = math.cos(step)
                    local sinStep = math.sin(step)
                    camLockDir = camLockDir * cosStep
                        + axis:Cross(camLockDir) * sinStep
                        + axis * (axis:Dot(camLockDir) * (1 - cosStep))
                end
            else
                camLockDir = desiredDir
            end
            if camLockDir and (camLockDir - desiredDir).Magnitude <= 0.001 then
                camLockDir = desiredDir
            end
            if camLockDir then
                camera.CFrame = CFrame.new(camPos, camPos + camLockDir * math.max(distance, 1))
            end
        end
    end

    -- Con click izquierdo mantenido y a <= 16 studs, orienta el personaje hacia
    -- el objetivo (comportamiento del script original).
    if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        local targetRoot = target:FindFirstChild("HumanoidRootPart")
        if targetRoot then
            local targetPos = Vector3.new(targetRoot.Position.X, root.Position.Y, targetRoot.Position.Z)
            if (root.Position - targetPos).Magnitude <= LIMITS.faceTargetRange then
                root.CFrame = CFrame.new(root.Position, targetPos)
            end
        end
    end
end

-- Desactiva el bloqueo de cámara y suelta el objetivo (la cámara vuelve al
-- control normal del jugador).
local function deactivateCameraLock()
    camLockActive = false
    setCamLockTarget(nil)
end

local function setKillAura(enabled)
    state.killAura = enabled

    pcall(RunService.UnbindFromRenderStep, RunService, KILL_AURA_BIND_NAME)
    camLockActive = false
    setCamLockTarget(nil)

    if enabled then
        -- Auto cam del script original: al encender el módulo se bloquea y
        -- sigue automáticamente al enemigo vivo más cercano dentro del rango.
        camLockActive = true
        setCamLockTarget(findNearestCharacter(LIMITS.killAuraAutoRange))
        RunService:BindToRenderStep(
            KILL_AURA_BIND_NAME,
            Enum.RenderPriority.Camera.Value + 1,
            updateKillAura
        )
    end

    if ui and ui.setKillAuraToggleVisual then
        ui.setKillAuraToggleVisual(enabled)
    end
    updateCombatStatus()
end

-- Click derecho: activa o desactiva el bloqueo de cámara con el módulo
-- encendido. Al desactivarlo la cámara queda libre al instante; al activarlo
-- vuelve el auto cam y sigue al enemigo vivo más cercano dentro de 60 studs
-- (delante o detrás). El módulo sigue encendido en ambos casos.
local function toggleKillAuraTarget()
    if not state.killAura then
        return
    end

    if camLockActive then
        deactivateCameraLock()
    else
        camLockActive = true
        setCamLockTarget(findNearestCharacter(LIMITS.killAuraAutoRange))
    end
end

-- 7.6 Anti-Combo ---------------------------------------------------------------

local function unanchorOwnRoot()
    local _, root = getOwnCharacter()
    if root then
        root.Anchored = false
    end
end

local function setAntiCombo(enabled)
    state.antiCombo = enabled
    if not enabled then
        unanchorOwnRoot()
    end
end

-- 7.7 Barra de vida simplificada (BillboardGui "HeadHealth") y panel de objetivo

local function createHealthBar(head)
    local billboard = create("BillboardGui", {
        Name = "HeadHealth",
        Size = UDim2.new(0, 104, 0, 16),
        StudsOffset = Vector3.new(0, 3.4, 0),
        AlwaysOnTop = true,
    }, head)

    local background = create("Frame", {
        Name = "BgBar",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = COLORS.healthBg,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
    }, billboard)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, background)
    create("UIPadding", {
        PaddingTop = UDim.new(0, 2),
        PaddingBottom = UDim.new(0, 2),
        PaddingLeft = UDim.new(0, 2),
        PaddingRight = UDim.new(0, 2),
    }, background)

    local fill = create("Frame", {
        Name = "Fill",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = COLORS.healthGood,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
    }, background)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    create("TextLabel", {
        Name = "HealthValue",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = rgb(255, 255, 255),
        TextStrokeTransparency = 1,
    }, background)

    return billboard
end

local function updateHealthBar(head, humanoid)
    local billboard = head:FindFirstChild("HeadHealth") or createHealthBar(head)

    local pct = 0
    if humanoid.MaxHealth > 0 then
        pct = clamp(humanoid.Health / humanoid.MaxHealth * 100, 0, 100)
    end

    local fill = billboard.BgBar.Fill
    fill.Size = UDim2.new(pct / 100, 0, 1, 0)
    if pct > 50 then
        fill.BackgroundColor3 = COLORS.healthGood
    elseif pct > 25 then
        fill.BackgroundColor3 = COLORS.healthMedium
    else
        fill.BackgroundColor3 = COLORS.healthLow
    end
    billboard.BgBar.HealthValue.Text = string.format("%d%%", math.floor(pct + 0.5))
end

local function updateTimers()
    -- Ocultar panel de objetivo tras 6 s sin un objetivo activo
    if ui and ui.targetFrame.Visible
        and (tick() - targetShownAt) > TIMING.targetHide then
        ui.targetFrame.Visible = false
    end
end

--------------------------------------------------------------------------------
-- 8. Construcción de la interfaz
--------------------------------------------------------------------------------

local function getUiParent()
    if gethui then
        local ok, result = pcall(gethui)
        if ok and result then
            return result
        end
    end

    local ok, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and coreGui then
        return coreGui
    end

    return LocalPlayer:WaitForChild("PlayerGui")
end

local function createUi()
    local parent = getUiParent()

    local oldGui = parent:FindFirstChild("NMasterScripts")
    if oldGui then
        oldGui:Destroy()
    end

    local screen = create("ScreenGui", {
        Name = "NMasterScripts",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, parent)

    -- HUD de rendimiento (FPS y red en ms), arrastrable --------------------------
    local monitorFrame = create("Frame", {
        Name = "PerformanceMonitor",
        Size = UDim2.new(0, 246, 0, 34),
        Position = UDim2.new(0, 16, 0, 16),
        BackgroundColor3 = COLORS.topBar,
        BackgroundTransparency = 0.28,
        BorderSizePixel = 0,
        Active = true,
    }, screen)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, monitorFrame)
    create("UIStroke", {
        Color = COLORS.panelStroke,
        Thickness = 1,
        Transparency = 0.65,
    }, monitorFrame)
    create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, rgb(20, 27, 42)),
            ColorSequenceKeypoint.new(1, rgb(10, 13, 21)),
        }),
        Rotation = 90,
    }, monitorFrame)
    local hudDot = create("Frame", {
        Name = "HudDot",
        Size = UDim2.new(0, 8, 0, 8),
        Position = UDim2.new(0, 15, 0.5, -4),
        BackgroundColor3 = COLORS.fpsGood,
        BorderSizePixel = 0,
    }, monitorFrame)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, hudDot)

    local hudFpsLabel = create("TextLabel", {
        Size = UDim2.new(0.56, -24, 1, 0),
        Position = UDim2.new(0, 30, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamSemibold,
        TextSize = 12,
        TextColor3 = COLORS.fpsGood,
        Text = "FPS: --",
        TextXAlignment = Enum.TextXAlignment.Left,
    }, monitorFrame)

    local hudPingLabel = create("TextLabel", {
        Size = UDim2.new(0.44, -12, 1, 0),
        Position = UDim2.new(0.56, 0, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamSemibold,
        TextSize = 12,
        TextColor3 = COLORS.pingGood,
        Text = "Red: -- ms",
        TextXAlignment = Enum.TextXAlignment.Right,
    }, monitorFrame)

    local monitorDragHandle = create("Frame", {
        Name = "DragHandle",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Active = true,
    }, monitorFrame)

    -- Panel de objetivo (muestra el objetivo activo y su vida) ------------------
    local targetFrame = create("Frame", {
        Name = "TargetPanel",
        Size = UDim2.new(0, 260, 0, 70),
        Position = UDim2.new(1, -278, 0, 18),
        BackgroundColor3 = COLORS.targetBg,
        BackgroundTransparency = 0.34,
        BorderSizePixel = 0,
        Visible = false,
    }, screen)
    create("UICorner", { CornerRadius = UDim.new(0, 12) }, targetFrame)
    create("UIStroke", {
        Color = COLORS.targetStroke,
        Thickness = 1,
        Transparency = 0.68,
    }, targetFrame)

    local targetNameLabel = create("TextLabel", {
        Size = UDim2.new(1, -140, 0, 20),
        Position = UDim2.new(0, 16, 0, 10),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        TextColor3 = COLORS.targetName,
        Text = "",
    }, targetFrame)

    local targetHealthLabel = create("TextLabel", {
        Size = UDim2.new(0, 96, 0, 20),
        Position = UDim2.new(1, -108, 0, 10),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextColor3 = COLORS.targetHealth,
        Text = "",
    }, targetFrame)

    local targetBarBg = create("Frame", {
        Size = UDim2.new(1, -32, 0, 8),
        Position = UDim2.new(0, 16, 1, -20),
        BackgroundColor3 = COLORS.healthBg,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, targetFrame)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, targetBarBg)

    local targetBarFill = create("Frame", {
        Name = "Fill",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = COLORS.healthGood,
        BorderSizePixel = 0,
    }, targetBarBg)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, targetBarFill)

    -- Panel principal arrastrable ----------------------------------------------
    local panel = create("Frame", {
        Name = "MainPanel",
        Size = UDim2.new(0, 304, 0, 100),
        Position = UDim2.new(0.025, 0, 0.5, -240),
        BackgroundColor3 = COLORS.panel,
        BackgroundTransparency = 0.22,
        BorderSizePixel = 0,
        Active = true,
    }, screen)
    create("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
    create("UIStroke", {
        Color = COLORS.panelStroke,
        Thickness = 1.2,
        Transparency = 0.55,
    }, panel)
    create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, rgb(20, 25, 39)),
            ColorSequenceKeypoint.new(1, rgb(11, 14, 22)),
        }),
        Rotation = 135,
    }, panel)

    -- Icono y cabecera
    local logoFrame = create("Frame", {
        Size = UDim2.new(0, 32, 0, 32),
        Position = UDim2.new(0, 18, 0, 16),
        BackgroundColor3 = COLORS.accent,
        BorderSizePixel = 0,
    }, panel)
    create("UICorner", { CornerRadius = UDim.new(0, 9) }, logoFrame)
    create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, COLORS.accent),
            ColorSequenceKeypoint.new(1, COLORS.accent2),
        }),
        Rotation = 45,
    }, logoFrame)
    create("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "N",
        TextColor3 = rgb(255, 255, 255),
        Font = Enum.Font.GothamBlack,
        TextSize = 16,
    }, logoFrame)

    create("TextLabel", {
        Size = UDim2.new(1, -110, 0, 24),
        Position = UDim2.new(0, 60, 0, 11),
        BackgroundTransparency = 1,
        Text = "NMASTER",
        TextColor3 = COLORS.panelTitle,
        Font = Enum.Font.GothamBlack,
        TextSize = 17,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, panel)
    create("TextLabel", {
        Size = UDim2.new(1, -110, 0, 14),
        Position = UDim2.new(0, 60, 0, 34),
        BackgroundTransparency = 1,
        Text = "SCRIPTS  ·  TSB",
        TextColor3 = COLORS.textDim,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, panel)

    local fpsLabel = create("TextLabel", {
        Size = UDim2.new(0, 70, 0, 12),
        Position = UDim2.new(0, 60, 0, 50),
        BackgroundTransparency = 1,
        Text = "FPS: -",
        TextColor3 = COLORS.textDim,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, panel)

    local pingLabel = create("TextLabel", {
        Size = UDim2.new(0, 100, 0, 12),
        Position = UDim2.new(0, 132, 0, 50),
        BackgroundTransparency = 1,
        Text = "Ping: -",
        TextColor3 = COLORS.textDim,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, panel)

    -- Botones de minimizar y cerrar (X) ------------------------------------------
    local closeButton = create("TextButton", {
        Name = "CloseButton",
        Size = UDim2.new(0, 28, 0, 28),
        Position = UDim2.new(1, -42, 0, 18),
        BackgroundColor3 = COLORS.row,
        BackgroundTransparency = 0.38,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "X",
        TextColor3 = COLORS.closeButton,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
    }, panel)
    create("UICorner", { CornerRadius = UDim.new(0, 14) }, closeButton)
    create("UIStroke", {
        Color = COLORS.panelStroke,
        Thickness = 1,
        Transparency = 0.7,
    }, closeButton)
    closeButton.MouseEnter:Connect(function()
        closeButton.TextColor3 = COLORS.closeHover
        closeButton.BackgroundColor3 = COLORS.closeHoverBg
    end)
    closeButton.MouseLeave:Connect(function()
        closeButton.TextColor3 = COLORS.closeButton
        closeButton.BackgroundColor3 = COLORS.row
    end)
    trackConnection(closeButton.MouseButton1Click:Connect(function()
        screen:Destroy()
    end))

    local minimizeButton = create("TextButton", {
        Name = "MinimizeButton",
        Size = UDim2.new(0, 28, 0, 28),
        Position = UDim2.new(1, -76, 0, 18),
        BackgroundColor3 = COLORS.row,
        BackgroundTransparency = 0.38,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "-",
        TextColor3 = COLORS.closeButton,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
    }, panel)
    create("UICorner", { CornerRadius = UDim.new(0, 14) }, minimizeButton)
    create("UIStroke", {
        Color = COLORS.panelStroke,
        Thickness = 1,
        Transparency = 0.7,
    }, minimizeButton)
    minimizeButton.MouseEnter:Connect(function()
        minimizeButton.TextColor3 = COLORS.accent
        minimizeButton.BackgroundColor3 = COLORS.row
    end)
    minimizeButton.MouseLeave:Connect(function()
        minimizeButton.TextColor3 = COLORS.closeButton
        minimizeButton.BackgroundColor3 = COLORS.row
    end)

    -- Separador de cabecera
    create("Frame", {
        Size = UDim2.new(1, -36, 0, 1),
        Position = UDim2.new(0, 18, 0, 74),
        BackgroundColor3 = COLORS.panelStroke,
        BackgroundTransparency = 0.7,
        BorderSizePixel = 0,
    }, panel)

    -- Contenedor del cuerpo del panel (se oculta al minimizar)
    local content = create("Frame", {
        Name = "PanelContent",
        Size = UDim2.new(1, 0, 0, 0),
        Position = UDim2.new(0, 0, 0, 82),
        BackgroundTransparency = 1,
    }, panel)

    ui = {
        screen = screen,
        panel = panel,
        monitorFrame = monitorFrame,
        monitorDragHandle = monitorDragHandle,
        content = content,
        minimizeButton = minimizeButton,
        minimized = false,
        fullHeight = 100,
        targetFrame = targetFrame,
        targetNameLabel = targetNameLabel,
        targetHealthLabel = targetHealthLabel,
        targetBarFill = targetBarFill,
        fpsLabel = fpsLabel,
        pingLabel = pingLabel,
        hudFpsLabel = hudFpsLabel,
        hudPingLabel = hudPingLabel,
        hudDot = hudDot,
        y = 6,
    }

    local minimized = false
    local function applyPanelMinimized(value)
        minimized = value and true or false
        ui.minimized = minimized
        ui.content.Visible = not minimized
        ui.panel.Size = UDim2.new(0, 304, 0, minimized and 82 or ui.fullHeight)
        minimizeButton.Text = minimized and "+" or "-"
    end
    ui.setMinimized = applyPanelMinimized
    trackConnection(minimizeButton.MouseButton1Click:Connect(function()
        applyPanelMinimized(not minimized)
    end))

    return ui
end

-- Arrastre de paneles (panel principal y cuadro de FPS/Red) --------------------
local function enableDragging(frame, handle)
    handle = handle or frame
    local dragging = false
    local dragStart = nil
    local startPosition = nil

    trackConnection(handle.InputBegan:Connect(function(input)
        local inputType = input.UserInputType
        if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = frame.Position
        end
    end))

    trackConnection(UserInputService.InputChanged:Connect(function(input)
        local inputType = input.UserInputType
        if dragging and (inputType == Enum.UserInputType.MouseMovement or inputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPosition.X.Scale,
                startPosition.X.Offset + delta.X,
                startPosition.Y.Scale,
                startPosition.Y.Offset + delta.Y
            )
        end
    end))

    trackConnection(UserInputService.InputEnded:Connect(function(input)
        local inputType = input.UserInputType
        if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

-- Filas de toggles y secciones -------------------------------------------------
local function addSection(title)
    create("TextLabel", {
        Size = UDim2.new(1, -36, 0, 16),
        Position = UDim2.new(0, 20, 0, ui.y),
        BackgroundTransparency = 1,
        Text = string.upper(title),
        TextColor3 = COLORS.sectionTitle,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, ui.content)
    create("Frame", {
        Size = UDim2.new(0, 120, 0, 1),
        Position = UDim2.new(1, -148, 0, ui.y + 8),
        BackgroundColor3 = COLORS.panelStroke,
        BackgroundTransparency = 0.7,
        BorderSizePixel = 0,
    }, ui.content)
    ui.y = ui.y + 22
end

local function addHint(text)
    local label = create("TextLabel", {
        Size = UDim2.new(1, -40, 0, 14),
        Position = UDim2.new(0, 20, 0, ui.y - 6),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = COLORS.textDim,
        Font = Enum.Font.GothamSemibold,
        TextSize = 9,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, ui.content)

    ui.y = ui.y + 16
    return label
end

local function addToggle(text, callback)
    local row = create("TextButton", {
        Size = UDim2.new(1, -28, 0, 36),
        Position = UDim2.new(0, 14, 0, ui.y),
        BackgroundColor3 = COLORS.row,
        BackgroundTransparency = 0.55,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = "",
    }, ui.content)
    create("UICorner", { CornerRadius = UDim.new(0, 10) }, row)
    local rowStroke = create("UIStroke", {
        Color = COLORS.panelStroke,
        Thickness = 1,
        Transparency = 0.85,
    }, row)

    create("TextLabel", {
        Size = UDim2.new(1, -82, 1, 0),
        Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = COLORS.toggleText,
        Font = Enum.Font.GothamSemibold,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local switch = create("Frame", {
        Size = UDim2.new(0, 42, 0, 22),
        Position = UDim2.new(1, -54, 0.5, -11),
        BackgroundColor3 = COLORS.toggleOff,
        BorderSizePixel = 0,
    }, row)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, switch)

    local knob = create("Frame", {
        Size = UDim2.new(0, 16, 0, 16),
        Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = COLORS.knob,
        BorderSizePixel = 0,
    }, switch)
    create("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

    local enabled = false

    -- Actualiza el aspecto del toggle sin disparar su callback.
    local function setVisual(value)
        if enabled == value then
            return
        end
        enabled = value

        TweenService:Create(knob, TweenInfo.new(TIMING.tween), {
            Position = enabled and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
        }):Play()
        TweenService:Create(switch, TweenInfo.new(TIMING.tween), {
            BackgroundColor3 = enabled and COLORS.toggleOn or COLORS.toggleOff,
        }):Play()
        TweenService:Create(rowStroke, TweenInfo.new(TIMING.tween), {
            Color = enabled and COLORS.accent or COLORS.panelStroke,
            Transparency = enabled and 0.5 or 0.85,
        }):Play()
    end

    row.MouseButton1Click:Connect(function()
        setVisual(not enabled)
        callback(enabled)
    end)

    row.MouseEnter:Connect(function()
        TweenService:Create(row, TweenInfo.new(TIMING.tween), {
            BackgroundTransparency = enabled and 0.4 or 0.45,
        }):Play()
    end)

    row.MouseLeave:Connect(function()
        TweenService:Create(row, TweenInfo.new(TIMING.tween), {
            BackgroundTransparency = 0.55,
        }):Play()
    end)

    ui.y = ui.y + 42
    return setVisual
end

--------------------------------------------------------------------------------
-- 9. Montaje de la interfaz y lista de toggles
--------------------------------------------------------------------------------

createUi()
enableDragging(ui.panel)
enableDragging(ui.monitorFrame, ui.monitorDragHandle)

addSection("Analíticas Visuales")
addToggle("AntiLag de Rendimiento", setAntiLag)
addToggle("Hitbox Visualizer", setHitbox)
addToggle("Shadow ESP (Marcador)", setShadowEsp)

addSection("Tácticas de Movimiento")
addToggle("Salto Aéreo (Tecla R)", function(enabled)
    state.airJump = enabled
end)
addToggle("Extensión de Dash CFrame", function(enabled)
    state.dashExtend = enabled
    if not enabled then
        activeDash = nil
    end
end)
addToggle("Speed Bypass (Sutil)", setSpeedBypass)

addSection("Lógica de Combate")
ui.setKillAuraToggleVisual = addToggle("Cam Lock & Kill Aura", setKillAura)
ui.combatStatusLabel = addHint("CAM APAGADA · ACTIVA EL TOGGLE")
addToggle("Anti-Combo (Mantener E)", setAntiCombo)

-- Ajusta la altura final del panel (cabecera + cuerpo) y lo centra.
ui.fullHeight = 82 + ui.y + 12
ui.panel.Size = UDim2.new(0, 304, 0, ui.fullHeight)
ui.panel.Position = UDim2.new(0.025, 0, 0.5, -(ui.fullHeight / 2))
ui.content.Size = UDim2.new(1, 0, 0, ui.y + 12)

--------------------------------------------------------------------------------
-- 10. Bucles y conexiones de eventos
--------------------------------------------------------------------------------

-- Actualiza los indicadores de FPS y red del panel y del HUD.
local function updateFpsDisplay(fps)
    if not ui then
        return
    end

    local text = "FPS: " .. fmt1(fps)
    local color = fps <= LIMITS.fpsLow and COLORS.fpsBad or COLORS.fpsGood
    if ui.fpsLabel then
        ui.fpsLabel.Text = text
        ui.fpsLabel.TextColor3 = color
    end
    if ui.hudFpsLabel then
        ui.hudFpsLabel.Text = text
        ui.hudFpsLabel.TextColor3 = color
    end
    if ui.hudDot then
        ui.hudDot.BackgroundColor3 = color
    end
end

local function updatePingDisplay(pingMs)
    if not ui then
        return
    end

    local color = COLORS.textDim
    local hudText = "Red: -- ms"
    local panelText = "Ping: --"
    if pingMs then
        color = pingMs >= LIMITS.pingHigh and COLORS.pingBad or COLORS.pingGood
        hudText = "Red: " .. pingMs .. " ms"
        panelText = "Ping: " .. pingMs .. " ms"
    end

    if ui.pingLabel then
        ui.pingLabel.Text = panelText
        ui.pingLabel.TextColor3 = color
    end
    if ui.hudPingLabel then
        ui.hudPingLabel.Text = hudText
        ui.hudPingLabel.TextColor3 = color
    end
end

-- GetNetworkPing() devuelve la latencia de ida y vuelta en segundos; x1000 la pasa a ms.
local function sampleNetworkPing()
    local ok, pingSeconds = pcall(function()
        return LocalPlayer:GetNetworkPing()
    end)
    if ok and type(pingSeconds) == "number" then
        return math.floor(pingSeconds * LIMITS.pingMultiplier + 0.5)
    end
    return nil
end

local framesSinceSample = 0
local lastPerformanceSample = os.clock()

-- Bucle de renderizado: FPS, hitboxes, Shadow ESP, speed bypass y dash.
trackConnection(RunService.RenderStepped:Connect(function(deltaTime)
    framesSinceSample = framesSinceSample + 1

    local now = os.clock()
    local elapsed = now - lastPerformanceSample
    if elapsed >= TIMING.performanceInterval then
        updateFpsDisplay(framesSinceSample / elapsed)
        updatePingDisplay(sampleNetworkPing())
        framesSinceSample = 0
        lastPerformanceSample = now
    end

    if state.hitbox then
        updateHitboxes()
    end
    if state.shadowEsp then
        updateShadowEsp()
    end
    if state.speedBypass then
        updateSpeedBypass(deltaTime)
    end
    if activeDash then
        updateDash(deltaTime)
    end
end))

-- Bucle de lógica: barras de vida, daño y temporizadores.
trackConnection(RunService.Stepped:Connect(function()
    updateTimers()

    for _, character in ipairs(getCharacters()) do
        local head = character:FindFirstChild("Head")
        local humanoid = character:FindFirstChild("Humanoid")
        if head and humanoid then
            updateHealthBar(head, humanoid)
        end
    end
end))

-- Entrada del teclado y ratón.
trackConnection(UserInputService.InputBegan:Connect(function(input)
    local key = input.KeyCode

    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        local now = tick()
        if now - lastKillAuraClickAt >= TIMING.toggleDebounce then
            lastKillAuraClickAt = now
            toggleKillAuraTarget()
        end
        return
    end

    if key == Enum.KeyCode.E and state.antiCombo then
        local _, root = getOwnCharacter()
        if root then
            root.Anchored = true
        end
    elseif key == Enum.KeyCode.R and state.airJump then
        tryAirJump()
    elseif key == Enum.KeyCode.Q and state.dashExtend then
        tryDashExtend()
    end
end))

trackConnection(UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.E and state.antiCombo then
        unanchorOwnRoot()
    end
end))

--------------------------------------------------------------------------------
-- 11. Limpieza y apagado ordenado
--------------------------------------------------------------------------------

-- Detiene todo lo creado por esta ejecución y restaura los estados modificados.
local function cleanup()
    state.killAura = false
    camLockActive = false
    activeDash = nil
    setCamLockTarget(nil)
    pcall(RunService.UnbindFromRenderStep, RunService, KILL_AURA_BIND_NAME)

    if state.antiLag then
        pcall(setAntiLag, false)
    end
    if state.antiCombo then
        pcall(setAntiCombo, false)
    end

    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    clearTable(connections)

    clearHitboxes()
    clearShadowEsp()

    if ui and ui.screen and ui.screen.Parent then
        ui.screen:Destroy()
    end
    ui = nil

    if sharedEnv and sharedEnv[CLEANUP_KEY] == cleanup then
        sharedEnv[CLEANUP_KEY] = nil
    end
end

if sharedEnv then
    sharedEnv[CLEANUP_KEY] = cleanup
end

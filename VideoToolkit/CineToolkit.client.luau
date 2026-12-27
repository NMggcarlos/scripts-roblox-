--[[
	CINE TOOLKIT — Estudio de cámara y video para Roblox
	=======================================================================
	INSTALACIÓN
		LocalScript dentro de: StarterPlayer > StarterPlayerScripts
		(nombre sugerido: CineToolkit). Pulsa Play (F5) y listo.

	ATAJOS
		F2 = mostrar / ocultar el panel
		H  = Modo Limpio: oculta TODO el HUD (CoreGui, topbar, GUIs del juego,
		     nombres de jugadores/NPC, cursor y el panel). Sal con H o F2.
		F  = Free Cam: WASD, Espacio/Ctrl, ratón, Q/E inclinar (R centra),
		     Shift turbo, Alt preciso, rueda = velocidad.
		C  = Low Cam: clic derecho + ratón para orbitar, rueda = distancia,
		     WASD para caminar (auto-orbit de 15°/s).
		V  = Volar (noclip): WASD + ratón, Espacio/Ctrl, Shift turbo,
		     Alt preciso, rueda = velocidad.
		T  = Tropiezo (púlsalo otra vez a mitad para cancelar).

	PANEL
		Arrastra desde el encabezado, colapsa con "—" (burbuja 🎬) y ocúltalo con F2.
		Cámara: Free Cam, Low Cam, FOV 50–120°.
		Shaders: Apagado / Bajo / Medio / Super Max / Atardecer / Nevado /
		         Neblina terrorífica / Primavera rosa.
		Hora del día: Original, Amanecer, Mañana, Mediodía, Atardecer, Noche.
		Personaje: Volar, Tropiezo, velocidad de vuelo 20–200.
		Extras: Modo Limpio, Barras 2.35:1, DOF Cine, Viñeta, Cámara en mano.
		Restablecer todo: apaga todo y deja los valores originales.

	SHADERS
		Post-procesado del cliente (Bloom, SunRays, Atmosphere y ColorCorrection
		con prefijo VTX_) + iluminación realista: LightingStyle = Realistic,
		PrioritizeLightingQuality, sombras suaves, luz de cielo
		(EnvironmentDiffuseScale) y reflejos de entorno (EnvironmentSpecularScale).
		Look natural sin neón: Bloom solo en luces muy intensas, saturación sin
		subir y rayos de sol tenues. Cambiar de shader reconstruye todo desde la
		foto base (no se acumulan efectos ni valores). Los estilos con tema
		(Atardecer, Nevado, Neblina terrorífica y Primavera rosa) ajustan también
		la hora del día y se restauran al salir. No es ray tracing real; es un
		look cinematográfico realista.

	TROPIEZO
		Pulsa T en el suelo para tropezar y caer de bruces (~1.6 s). Si estás
		saltando o en el aire, el personaje NO se queda congelado: espera a que
		aterrice y entonces tropieza. Otra T a mitad lo cancela.

	NOTAS
		* Pensado para Roblox Studio / tu propia experiencia (no es un ejecutor
		  para juegos de terceros).
		* Free Cam, Low Cam y Volar son excluyentes entre sí.
		* Los cambios de shaders, efectos y hora son solo del cliente.
]]

--==========================================================================
-- SERVICIOS
--==========================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Workspace = workspace
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HALF_PI = math.pi * 0.5
local FX_PREFIX = "VTX_"
local FLY_NOCLIP = true -- el vuelo atraviesa paredes (pon false si prefieres chocar)

--==========================================================================
-- PALETA Y ESTADO
--==========================================================================
local COL = {
	bg = Color3.fromRGB(11, 13, 22),
	panel = Color3.fromRGB(25, 29, 45),
	panelHi = Color3.fromRGB(38, 44, 68),
	stroke = Color3.fromRGB(74, 84, 124),
	text = Color3.fromRGB(238, 242, 250),
	muted = Color3.fromRGB(146, 158, 192),
	accent = Color3.fromRGB(0, 200, 255),
	accent2 = Color3.fromRGB(156, 112, 255),
	accentDark = Color3.fromRGB(5, 20, 30),
	danger = Color3.fromRGB(255, 110, 128),
	dangerBg = Color3.fromRGB(38, 21, 31),
	dangerBgHi = Color3.fromRGB(56, 28, 41),
}

local State = {
	panelWanted = true,
	collapsed = false,
	cleanMode = false,
	freecam = false,
	lowcam = false,
	fly = false,
	shader = "off", -- "off" | "low" | "mid" | "max" | "atardecer" | "nevado" | "terror" | "primavera"
	timePreset = "original",
	-- Hora del día que puso el shader (si no es nil, el shader es "dueño" de la hora)
	shaderTimePreset = nil,
	shaderTimeRestore = nil,
	fov = 70,
	flySpeed = 60,
	vignette = false,
	bars = false,
	dof = false,
	handheld = false,
}

--==========================================================================
-- HELPERS DE INSTANCIAS
--==========================================================================
local function new(className, props, children)
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				inst[k] = v
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function addCorner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function addStroke(parent, color, thickness, transparency)
	return new("UIStroke", {
		Color = color or COL.stroke,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function addPadding(parent, top, right, bottom, left)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
		Parent = parent,
	})
end

-- Degradado de acento (cian -> violeta) para el logo, la burbuja y los deslizadores.
-- El UIGradient se multiplica por el BackgroundColor3 del objeto: para que se vea
-- el color puro del degradado el fondo del objeto debe ser blanco.
local function addGradient(parent, c0, c1, rotation)
	return new("UIGradient", {
		Color = ColorSequence.new(c0 or COL.accent, c1 or COL.accent2),
		Rotation = rotation or 0,
		Parent = parent,
	})
end

-- Sombra suave y difuminada (usa UIShadow; si la versión de Roblox no lo tiene, se omite)
local function addShadow(parent, blur, offsetY, transparency)
	pcall(function()
		local sh = Instance.new("UIShadow")
		sh.BlurRadius = UDim.new(0, blur)
		sh.Offset = UDim2.fromOffset(0, offsetY)
		sh.Spread = UDim2.fromOffset(0, 0)
		sh.Color = Color3.fromRGB(0, 0, 0)
		sh.Transparency = transparency
		sh.Parent = parent
	end)
end

local function safeSet(inst, prop, value)
	if not inst then
		return false
	end
	local ok = pcall(function()
		inst[prop] = value
	end)
	return ok
end

--==========================================================================
-- VALORES ORIGINALES (para restaurar)
--==========================================================================
-- LightingStyle (Realistic / Soft) existe en versiones recientes de Roblox; si no
-- está disponible se omite sin romper nada.
local hasLightingStyle = false
do
	local ok, value = pcall(function()
		return Lighting.LightingStyle
	end)
	hasLightingStyle = ok and value ~= nil
end

local lightingOriginal = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	GeographicLatitude = Lighting.GeographicLatitude,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	ExposureCompensation = Lighting.ExposureCompensation,
	GlobalShadows = Lighting.GlobalShadows,
	ShadowSoftness = Lighting.ShadowSoftness,
	PrioritizeLightingQuality = Lighting.PrioritizeLightingQuality,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ColorShift_Top = Lighting.ColorShift_Top,
	ColorShift_Bottom = Lighting.ColorShift_Bottom,
}
if hasLightingStyle then
	lightingOriginal.LightingStyle = Lighting.LightingStyle
end

local savedFov = 70
do
	local cam = Workspace.CurrentCamera
	if cam then
		savedFov = cam.FieldOfView
		State.fov = cam.FieldOfView
	end
end

-- Atmósfera que ya exista en el lugar (se restaura si la tocamos)
local function snapshotAtmosphere(atmo)
	return {
		Density = atmo.Density,
		Offset = atmo.Offset,
		Color = atmo.Color,
		Decay = atmo.Decay,
		Glare = atmo.Glare,
		Haze = atmo.Haze,
	}
end

local gameAtmosphere = nil
local atmosphereOriginal = nil
do
	local found = Lighting:FindFirstChildOfClass("Atmosphere")
	if found and found.Name:sub(1, #FX_PREFIX) ~= FX_PREFIX then
		gameAtmosphere = found
		atmosphereOriginal = snapshotAtmosphere(found)
	end
end

--==========================================================================
-- DECLARACIONES ANTICIPADAS (se asignan más abajo)
--==========================================================================
local refreshUI
local updateHint
local refreshPanel
local panelGui
local fovSlider
local flySlider

--==========================================================================
-- OVERLAY: viñeta y barras de cine
--==========================================================================
local overlayGui = new("ScreenGui", {
	Name = "VTX_OverlayGui",
	Enabled = true,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 50,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local function makeGradientFrame(props, rot, t0, t1)
	local f = new("Frame", props)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	new("UIGradient", {
		Rotation = rot,
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, t0),
			NumberSequenceKeypoint.new(1, t1),
		}),
		Parent = f,
	})
	return f
end

local vigTop = makeGradientFrame({ Size = UDim2.new(1, 0, 0.2, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, Visible = false, Parent = overlayGui }, 90, 0.62, 1)
local vigBot = makeGradientFrame({ Size = UDim2.new(1, 0, 0.2, 0), Position = UDim2.new(0, 0, 1, 0), AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, Visible = false, Parent = overlayGui }, 270, 0.62, 1)
local vigLeft = makeGradientFrame({ Size = UDim2.new(0.14, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, Visible = false, Parent = overlayGui }, 0, 0.58, 1)
local vigRight = makeGradientFrame({ Size = UDim2.new(0.14, 0, 1, 0), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Visible = false, Parent = overlayGui }, 180, 0.58, 1)

local barTop = new("Frame", { Name = "BarTop", Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Visible = false, ZIndex = 5, Parent = overlayGui })
local barBot = new("Frame", { Name = "BarBot", AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Visible = false, ZIndex = 5, Parent = overlayGui })

local function updateBars()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	-- relación 2.35:1 dentro del viewport actual
	local contentH = math.min(vp.Y, vp.X / 2.35)
	local barH = math.max(0, math.floor((vp.Y - contentH) * 0.5 + 0.5))
	barTop.Size = UDim2.new(1, 0, 0, barH)
	barBot.Size = UDim2.new(1, 0, 0, barH)
end

local function updateOverlay()
	vigTop.Visible = State.vignette
	vigBot.Visible = State.vignette
	vigLeft.Visible = State.vignette
	vigRight.Visible = State.vignette
	barTop.Visible = State.bars
	barBot.Visible = State.bars
	updateBars()
end

local function bindViewportSignals()
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateBars)
	end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	bindViewportSignals()
	updateBars()
end)
bindViewportSignals()

--==========================================================================
-- CURSOR Y CONTROLES DEL JUGADOR
--==========================================================================
local function refreshCursor()
	UserInputService.MouseIconEnabled = not (State.cleanMode or State.freecam)
end

local playerModuleCache = nil
local controlsCache = nil
local controlsDisabledByUs = false

local function getControls()
	if controlsCache then
		return controlsCache
	end
	if playerModuleCache == nil then
		local ok, mod = pcall(function()
			return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5))
		end)
		playerModuleCache = (ok and mod) or false
	end
	if playerModuleCache then
		local ok, controls = pcall(function()
			return playerModuleCache:GetControls()
		end)
		if ok then
			controlsCache = controls
		end
	end
	return controlsCache
end

local function setControlsDisabled(disabled)
	if disabled then
		if controlsDisabledByUs then
			return
		end
		local controls = getControls()
		if controls then
			pcall(function()
				controls:Disable()
			end)
			controlsDisabledByUs = true
		end
	else
		if not controlsDisabledByUs then
			return
		end
		controlsDisabledByUs = false
		local controls = getControls()
		if controls then
			pcall(function()
				controls:Enable()
			end)
		end
	end
end

--==========================================================================
-- RAYCASTS DE APOYO
--==========================================================================
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundBelow(pos, maxDist, excludeChar)
	local char = excludeChar and player.Character
	rayParams.FilterDescendantsInstances = char and { char } or {}
	local hit = Workspace:Raycast(pos, Vector3.new(0, -maxDist, 0), rayParams)
	if hit then
		return hit.Position.Y, hit.Instance
	end
	return nil, nil
end

--==========================================================================
-- CÁMARA: estado compartido, Free Cam y Low Cam
--==========================================================================
local savedCamType = nil
local savedCamSubject = nil

local function saveCamera(cam)
	savedCamType = cam.CameraType
	savedCamSubject = cam.CameraSubject
end

local function restoreCamera(cam)
	if savedCamType then
		pcall(function()
			cam.CameraType = savedCamType
		end)
	end
	local subject = savedCamSubject
	if not (subject and subject.Parent) then
		-- El personaje original ya no existe (p. ej. reapareció): usar el actual
		local char = player.Character
		subject = char and char:FindFirstChildOfClass("Humanoid") or nil
	end
	if subject then
		pcall(function()
			cam.CameraSubject = subject
		end)
	end
end

local freecam = { pos = Vector3.zero, yaw = 0, pitch = 0, roll = 0, speed = 50, vel = Vector3.zero }
local lowcam = { angle = 0, dist = 14, height = 1.15, pos = nil, look = nil }

local function handheldCF(cf, strength)
	if not State.handheld then
		return cf
	end
	local t = os.clock()
	local s = strength or 1
	local ox = math.noise(t * 0.7, 11.3, 0.5) * 0.10 * s
	local oy = math.noise(t * 0.7, 47.9, 2.1) * 0.08 * s
	local oz = math.noise(t * 0.7, 83.1, 7.7) * 0.10 * s
	local rx = math.noise(t * 0.55, 5.5, 9.0) * 0.006 * s
	local ry = math.noise(t * 0.55, 31.0, 3.0) * 0.006 * s
	local rz = math.noise(t * 0.45, 77.0, 1.0) * 0.010 * s
	return cf * CFrame.new(ox, oy, oz) * CFrame.Angles(rx, ry, rz)
end

local enterFreecam, exitFreecam, enterLowcam, exitLowcam, toggleFreecam, toggleLowcam
local toggleFly, exitFly, doTrip, setShaderProfile, setTimePreset, toggleCleanMode, setCleanMode
local resetAll
local tripState = { active = false, cancel = false, waiting = false, phase = "idle" }

function enterFreecam()
	if State.freecam then
		return
	end
	if State.lowcam then
		exitLowcam()
	end
	if State.fly then
		exitFly()
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	saveCamera(cam)
	State.freecam = true
	local cf = cam.CFrame
	local rx, ry = cf:ToEulerAnglesYXZ()
	freecam.pos = cf.Position
	freecam.pitch = rx
	freecam.yaw = ry
	freecam.roll = 0
	freecam.vel = Vector3.zero
	cam.CameraType = Enum.CameraType.Scriptable
	setControlsDisabled(true)
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	refreshCursor()
	updateHint()
	refreshUI()
end

function exitFreecam()
	if not State.freecam then
		return
	end
	State.freecam = false
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	setControlsDisabled(false)
	local cam = Workspace.CurrentCamera
	if cam then
		restoreCamera(cam)
	end
	refreshCursor()
	updateHint()
	refreshUI()
end

function enterLowcam()
	if State.lowcam then
		return
	end
	if State.freecam then
		exitFreecam()
	end
	if State.fly then
		exitFly()
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	saveCamera(cam)
	State.lowcam = true
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local dir = hrp and hrp.CFrame.LookVector or cam.CFrame.LookVector
	lowcam.angle = math.atan2(dir.X, dir.Z) + math.rad(26)
	lowcam.pos = nil
	lowcam.look = nil
	cam.CameraType = Enum.CameraType.Scriptable
	updateHint()
	refreshUI()
end

function exitLowcam()
	if not State.lowcam then
		return
	end
	State.lowcam = false
	local cam = Workspace.CurrentCamera
	if cam then
		restoreCamera(cam)
	end
	updateHint()
	refreshUI()
end

local function updateFreecam(cam, dt)
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	local rot = CFrame.fromEulerAnglesYXZ(freecam.pitch, freecam.yaw, 0) * CFrame.Angles(0, 0, freecam.roll)

	local move = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		move += Vector3.new(0, 0, -1)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		move += Vector3.new(0, 0, 1)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		move += Vector3.new(-1, 0, 0)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		move += Vector3.new(1, 0, 0)
	end
	local worldMove = rot * move
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		worldMove += Vector3.yAxis
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		worldMove -= Vector3.yAxis
	end

	-- Inclinación (dutch roll) con Q / E, R la centra
	local rollIn = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.Q) then
		rollIn += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.E) then
		rollIn -= 1
	end
	if rollIn ~= 0 then
		freecam.roll = math.clamp(freecam.roll + rollIn * dt * 1.4, -math.rad(55), math.rad(55))
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.R) then
		freecam.roll += (0 - freecam.roll) * math.min(1, dt * 8)
	end

	local boost = 1
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
		boost = 3
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then
		boost = 0.25
	end
	local targetVel = Vector3.zero
	if worldMove.Magnitude > 0.001 then
		targetVel = worldMove.Unit * freecam.speed * boost
	end
	local a = 1 - math.exp(-dt * 8)
	freecam.vel = freecam.vel:Lerp(targetVel, a)
	freecam.pos += freecam.vel * dt

	local cf = CFrame.new(freecam.pos) * rot
	cam.CFrame = handheldCF(cf, 0.6)
end

local function updateLowcam(cam, dt)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return -- sin personaje (muerto/cargando): mantiene la última cámara
	end
	local head = char:FindFirstChild("Head")
	local targetPos = hrp.Position
	local lookTarget = head and head.Position or (targetPos + Vector3.new(0, 0.9, 0))

	local gy = groundBelow(Vector3.new(targetPos.X, targetPos.Y + 2.5, targetPos.Z), 80, true)
	if not gy then
		gy = targetPos.Y - 2.8
	end

	local rmb = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	if not rmb then
		lowcam.angle += math.rad(15) * dt
	end
	local ang = lowcam.angle
	local cx = targetPos.X + math.sin(ang) * lowcam.dist
	local cz = targetPos.Z + math.cos(ang) * lowcam.dist

	local camGround = groundBelow(Vector3.new(cx, gy + 12, cz), 45, true)
	local baseY = camGround or gy
	local desiredPos = Vector3.new(cx, baseY + lowcam.height, cz)

	local k = 1 - math.exp(-dt * 8)
	if (not lowcam.pos) or (desiredPos - lowcam.pos).Magnitude > 45 then
		lowcam.pos = desiredPos
		lowcam.look = lookTarget
	else
		lowcam.pos = lowcam.pos:Lerp(desiredPos, k)
		lowcam.look = lowcam.look:Lerp(lookTarget, k)
	end
	cam.CFrame = handheldCF(CFrame.lookAt(lowcam.pos, lowcam.look), 1)
end

--==========================================================================
-- VOLAR (Fly)
--==========================================================================
local flyState = { vel = Vector3.zero, savedType = nil, savedSubject = nil, wasAnchored = false, noclipSaved = nil }

local function applyNoclip(enable)
	local char = player.Character
	if enable then
		if not char then
			return
		end
		local saved = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then
				saved[d] = d.CanCollide
				d.CanCollide = false
			end
		end
		flyState.noclipSaved = saved
	else
		local saved = flyState.noclipSaved
		flyState.noclipSaved = nil
		if saved then
			for part, value in pairs(saved) do
				pcall(function()
					if part and part.Parent then
						part.CanCollide = value
					end
				end)
			end
		end
	end
end

local function enterFly()
	if State.fly then
		return
	end
	if tripState.active then
		if tripState.waiting then
			tripState.cancel = true -- esperaba aterrizar para tropezar: cancelar y volar
		else
			return
		end
	end
	if State.freecam then
		exitFreecam()
	end
	if State.lowcam then
		exitLowcam()
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp) or hum.Health <= 0 then
		return
	end
	local cam = Workspace.CurrentCamera
	if cam then
		flyState.savedType = cam.CameraType
		flyState.savedSubject = cam.CameraSubject
		if cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = hum
		end
	end
	State.fly = true
	flyState.vel = Vector3.zero
	flyState.wasAnchored = hrp.Anchored
	hrp.Anchored = false
	hum.PlatformStand = true
	setControlsDisabled(true)
	if FLY_NOCLIP then
		applyNoclip(true)
	end
	updateHint()
	refreshUI()
end

function exitFly()
	if not State.fly then
		return
	end
	State.fly = false
	applyNoclip(false)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hum and hum.Parent then
		pcall(function()
			hum.PlatformStand = false
		end)
	end
	if hrp and hrp.Parent and hum and hum.Health > 0 then
		pcall(function()
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.Anchored = flyState.wasAnchored
		end)
	end
	setControlsDisabled(false)
	local cam = Workspace.CurrentCamera
	if cam then
		pcall(function()
			if flyState.savedType then
				cam.CameraType = flyState.savedType
			end
			local subject = flyState.savedSubject
			if not (subject and subject.Parent) then
				local ch = player.Character
				subject = ch and ch:FindFirstChildOfClass("Humanoid") or nil
			end
			if subject then
				cam.CameraSubject = subject
			end
		end)
	end
	flyState.savedType = nil
	flyState.savedSubject = nil
	updateHint()
	refreshUI()
end

function toggleFly()
	if State.fly then
		exitFly()
	else
		enterFly()
	end
end

local function updateFly(dt)
	if not State.fly then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp) or hum.Health <= 0 then
		exitFly()
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local rot = cam.CFrame.Rotation
	local move = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		move += Vector3.new(0, 0, -1)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		move += Vector3.new(0, 0, 1)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		move += Vector3.new(-1, 0, 0)
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		move += Vector3.new(1, 0, 0)
	end
	local worldMove = rot * move
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		worldMove += Vector3.yAxis
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		worldMove -= Vector3.yAxis
	end
	local boost = 1
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
		boost = 2.5
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then
		boost = 0.3
	end
	local targetVel = Vector3.zero
	if worldMove.Magnitude > 0.001 then
		targetVel = worldMove.Unit * State.flySpeed * boost
	end
	local a = 1 - math.exp(-dt * 9)
	flyState.vel = flyState.vel:Lerp(targetVel, a)
	hrp.AssemblyLinearVelocity = flyState.vel
end

--==========================================================================
-- TROPIEZO (tecla T)
--==========================================================================
local tripRng = Random.new()
local tripRestore = nil
local tripChar = nil
local tripWasAnchored = false
local TRIP_WAIT_LIMIT = 2.5 -- s máximos esperando aterrizaje si estás en el aire
local TRIP_GROUND_DIST = 3.8 -- distancia máxima HRP-suelo para considerar que está en el suelo

function doTrip()
	if tripState.active or State.fly then
		return
	end
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp) or hum.Health <= 0 then
		return
	end

	tripState.active = true
	tripState.cancel = false
	tripState.waiting = false
	tripState.phase = "idle"
	tripChar = char
	tripWasAnchored = hrp.Anchored
	tripRestore = nil

	local ok, err = pcall(function()
		local function scanGround()
			rayParams.FilterDescendantsInstances = { char }
			local pos = hrp.CFrame.Position
			local hit = Workspace:Raycast(pos, Vector3.new(0, -16, 0), rayParams)
			if hit then
				return hit.Position.Y, pos.Y - hit.Position.Y
			end
			return nil, nil
		end

		local function isOnGround()
			local gy, dist = scanGround()
			if not gy or dist > TRIP_GROUND_DIST then
				return false, gy
			end
			if hrp.AssemblyLinearVelocity.Y > 4 then
				return false, gy -- subiendo (saltando)
			end
			return true, gy
		end

		-- Si está saltando o en el aire NO se ancla en el aire: espera a que aterrice
		-- y entonces hace el tropiezo completo desde el punto de aterrizaje.
		local grounded, groundY = isOnGround()
		if not grounded then
			tripState.waiting = true
			tripState.phase = "wait"
			local waitStart = os.clock()
			while true do
				if tripState.cancel or hrp.Parent == nil or hum.Health <= 0 then
					return
				end
				local landed, gy = isOnGround()
				-- Solo cuenta como aterrizaje cuando ya está prácticamente apoyado (no a mitad de caída)
				if landed and math.abs(hrp.AssemblyLinearVelocity.Y) <= 2.5 then
					groundY = gy
					break
				end
				if os.clock() - waitStart > TRIP_WAIT_LIMIT then
					return -- nunca aterrizó (cayendo al vacío, etc.): cancelar sin tocar al personaje
				end
				RunService.RenderStepped:Wait()
			end
			if tripState.cancel or hrp.Parent == nil or hum.Health <= 0 then
				return
			end
			tripState.waiting = false
		end

		-- Recolectar articulaciones (Motor6D) y clasificarlas para un movimiento más natural
		local joints = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("Motor6D") and d.Name ~= "RootJoint" and d.Part0 and d.Part1 then
				local key = d.Name:lower():gsub("%s+", "")
				local group = "other"
				if key:find("shoulder") or key:find("elbow") or key:find("wrist") then
					group = "arm"
				elseif key:find("hip") or key:find("knee") or key:find("ankle") then
					group = "leg"
				elseif key == "waist" then
					group = "waist"
				elseif key == "neck" then
					group = "neck"
				end
				local ampLo, ampHi, fLo, fHi, axLo, azLo
				if group == "arm" then
					ampLo, ampHi, fLo, fHi, axLo, azLo = 0.55, 0.95, 8, 12, 0.55, 0.55
				elseif group == "leg" then
					ampLo, ampHi, fLo, fHi, axLo, azLo = 0.35, 0.60, 7, 10, 0.5, 0.4
				elseif group == "waist" then
					ampLo, ampHi, fLo, fHi, axLo, azLo = 0.14, 0.22, 5.5, 7.5, 0.35, 0.35
				elseif group == "neck" then
					ampLo, ampHi, fLo, fHi, axLo, azLo = 0.16, 0.26, 6, 9, 0.35, 0.35
				else
					ampLo, ampHi, fLo, fHi, axLo, azLo = 0.15, 0.35, 6, 10, 0.35, 0.35
				end
				local isLeft = key:find("left") ~= nil
				joints[#joints + 1] = {
					joint = d,
					c0 = d.C0,
					amp = tripRng:NextNumber(ampLo, ampHi),
					freq = tripRng:NextNumber(fLo, fHi),
					-- Las piernas van desfasadas media onda respecto a los brazos
					phase = tripRng:NextNumber(0, math.pi * 2) + ((group == "leg") and math.pi or 0) + (isLeft and 0.6 or 0),
					ax = tripRng:NextNumber(axLo, 1),
					az = tripRng:NextNumber(azLo, 1),
				}
			end
		end
		tripRestore = function()
			for _, j in ipairs(joints) do
				if j.joint.Parent then
					pcall(function()
						j.joint.C0 = j.c0
					end)
				end
			end
		end

		local baseCF = hrp.CFrame
		local basePos = baseCF.Position
		local flatLook = baseCF.LookVector * Vector3.new(1, 0, 1)
		if flatLook.Magnitude < 0.01 then
			flatLook = Vector3.new(0, 0, -1)
		end
		flatLook = flatLook.Unit
		local baseYawCF = CFrame.lookAt(basePos, basePos + flatLook)
		local rotOnly = baseYawCF - basePos

		if not groundY then
			groundY = scanGround()
		end
		if not groundY then
			groundY = basePos.Y - 2.9
		end
		local standH = math.clamp(basePos.Y - groundY, 2.4, 4.5)
		local lieH = math.clamp(standH * 0.22, 0.35, 1.6)

		local forward = 2.3
		local fp = basePos + flatLook * forward
		rayParams.FilterDescendantsInstances = { char }
		local hitFinal = Workspace:Raycast(Vector3.new(fp.X, groundY + 6, fp.Z), Vector3.new(0, -14, 0), rayParams)
		local gyFinal = hitFinal and hitFinal.Position.Y or groundY
		local finalPos = Vector3.new(fp.X, gyFinal + standH, fp.Z)

		hrp.Anchored = true

		local T1, T2, T3, T4 = 0.14, 0.46, 1.22, 1.62 -- fin de: tropezar, caer, suelo, levantarse
		local rollSign = tripRng:NextInteger(0, 1) == 0 and 1 or -1
		local standRootY = groundY + standH
		local lieRootY = groundY + lieH

		local function at(fwd, y)
			return Vector3.new(basePos.X + flatLook.X * fwd, y, basePos.Z + flatLook.Z * fwd)
		end

		-- Devuelve: pitch, yawTwist, roll, posición, blend (articulaciones), fase
		local function computePose(t)
			if t < T1 then
				-- 1) Traspié: el cuerpo se inclina hacia delante con un pequeño salto
				local u = math.max(t, 0) / T1
				local e = 1 - (1 - u) * (1 - u)
				local pitch = -0.62 * e
				local roll = rollSign * 0.08 * e
				local yawTwist = rollSign * 0.12 * e
				local y = standRootY + 0.42 * math.sin(u * math.pi)
				return pitch, yawTwist, roll, at(0.95 * e, y), e * 0.9, "trip"
			elseif t < T2 then
				-- 2) Caída de bruces (aceleración de gravedad)
				local u = (t - T1) / (T2 - T1)
				local e = u * u
				local pitch = -0.62 + (-HALF_PI - 0.04 + 0.62) * e
				local roll = rollSign * (0.08 + (math.rad(12) - 0.08) * e)
				local yawTwist = rollSign * (0.12 + 0.06 * e)
				local y = standRootY + (lieRootY - standRootY) * math.min(1, e * 1.15) + 0.25 * math.sin(u * math.pi) * (1 - u)
				return pitch, yawTwist, roll, at(0.95 + 1.15 * e, y), 1, "fall"
			elseif t < T3 then
				-- 3) En el suelo: rebote corto, deslizamiento mínimo y articulaciones que se calman
				local u = (t - T2) / (T3 - T2)
				local settle = math.exp(-u * 5)
				local bounce = math.abs(math.sin(u * math.pi * 2.4)) * 0.18 * settle
				local pitch = -HALF_PI + 0.05 + 0.08 * settle * math.sin(u * 15)
				local roll = rollSign * (math.rad(12) + 0.05 * settle * math.cos(u * 11))
				local yawTwist = rollSign * (0.18 + 0.06 * settle * math.sin(u * 9))
				local blend = 0.12 + 0.88 * settle
				return pitch, yawTwist, roll, at(2.10 + 0.20 * math.min(u * 4, 1), lieRootY + bounce), blend, "lie"
			else
				-- 4) Se levanta empujando con los brazos y termina de pie
				local u = math.clamp((t - T3) / (T4 - T3), 0, 1)
				local e = u * u * (3 - 2 * u)
				local liePos = at(2.30, lieRootY)
				local pitch = (-HALF_PI + 0.05) * (1 - e) + 0.05 * math.sin(e * math.pi)
				local roll = rollSign * math.rad(12) * (1 - e)
				local yawTwist = 0.18 * rollSign * (1 - e)
				return pitch, yawTwist, roll, liePos:Lerp(finalPos, e), (1 - e) * 0.4, "getup"
			end
		end

		local t0 = os.clock()
		local completed = false

		while true do
			if tripState.cancel or hrp.Parent == nil or hum.Health <= 0 then
				break
			end
			local t = os.clock() - t0
			local pitch, yawTwist, roll, pos, blend, phase = computePose(t)
			tripState.phase = phase
			hrp.CFrame = CFrame.new(pos) * rotOnly * CFrame.Angles(pitch, yawTwist, roll)

			for _, j in ipairs(joints) do
				if j.joint.Parent then
					local wob = math.sin(t * j.freq + j.phase)
					local wob2 = math.cos(t * j.freq * 0.73 + j.phase * 1.3)
					local bx = j.amp * blend * wob * j.ax
					local bz = j.amp * blend * wob2 * j.az
					j.joint.C0 = j.c0 * CFrame.Angles(bx, 0, bz)
				end
			end

			if t >= T4 then
				completed = true
				break
			end
			RunService.RenderStepped:Wait()
		end

		-- Restaurar articulaciones
		for _, j in ipairs(joints) do
			if j.joint.Parent then
				j.joint.C0 = j.c0
			end
		end

		-- Restaurar al personaje de pie
		if hrp.Parent and hum.Health > 0 then
			if completed then
				hrp.CFrame = CFrame.new(finalPos) * rotOnly
			else
				hrp.CFrame = baseYawCF
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		if hrp.Parent then
			hrp.Anchored = tripWasAnchored
		end
	end)

	tripState.active = false
	tripState.waiting = false
	tripState.phase = "idle"
	if not ok then
		warn("[CineToolkit] Error en el tropiezo: " .. tostring(err))
		if tripRestore then
			pcall(tripRestore)
		end
		local root = tripChar and tripChar:FindFirstChild("HumanoidRootPart")
		if root and root.Parent then
			pcall(function()
				root.Anchored = tripWasAnchored
			end)
		end
	end
	tripChar = nil
	tripRestore = nil
end

--==========================================================================
-- SUPER SHADERS (post-procesado del cliente)
--==========================================================================
local DOF_NAME = FX_PREFIX .. "DOF"

-- Cada perfil puede combinar:
--   bloom / rays / cc / atmosphere : efectos de post-procesado (prefijo VTX_)
--   lighting   : brightness y exposure son DELTAS sobre la iluminación original
--                (clamp de seguridad); diffuse, specular, shadows y softness son valores
--                finales (en perfiles natural, diffuse/specular son MÍNIMOS: nunca bajan
--                lo que el juego ya tuviera)
--   ambient    : Ambient, OutdoorAmbient, ColorShift_Top y ColorShift_Bottom (valor final)
--   timeKey    : hora del día que impone el estilo (debe existir en TIME_PRESETS); al
--                salir se devuelve la hora que tuviera el usuario
--   natural = true : estilos neutros que respetan la paleta de la atmósfera del juego
--
-- Criterio realista (nada de neón):
--   * Bloom con umbral alto (>= 0.955): solo resplandecen luces muy intensas.
--   * La saturación no se sube (0 o ligeramente negativa) y los tintes son casi neutros.
--   * Rayos de sol tenues y atmósfera con Glare/Haze moderados.
--   * El realismo viene de la iluminación: LightingStyle Realistic (sombras suaves
--     reales), PrioritizeLightingQuality, luz de cielo (EnvironmentDiffuseScale) y
--     reflejos de entorno (EnvironmentSpecularScale).
local SHADER_PROFILES = {
	-- ---------------------------------------------------------- Neutros
	low = {
		-- Limpio y natural: casi como el juego, con mejor luz de cielo y reflejos
		natural = true,
		bloom = { Intensity = 0.05, Size = 14, Threshold = 0.985 },
		cc = { Contrast = 0.03, Saturation = 0.00, TintColor = Color3.fromRGB(255, 252, 248) },
		lighting = { brightness = 0.00, diffuse = 0.25, specular = 0.50, shadows = true, softness = 0.20 },
	},
	mid = {
		-- Cinematográfico natural: algo más de contraste, perspectiva aérea sutil
		natural = true,
		bloom = { Intensity = 0.08, Size = 18, Threshold = 0.975 },
		rays = { Intensity = 0.03, Spread = 0.75 },
		atmosphere = { Density = 0.12, Offset = 0.05, Color = Color3.fromRGB(198, 212, 232), Decay = Color3.fromRGB(102, 110, 128), Glare = 0.02, Haze = 0.8 },
		cc = { Contrast = 0.06, Saturation = -0.01, TintColor = Color3.fromRGB(255, 250, 245) },
		lighting = { brightness = 0.02, exposure = 0.01, diffuse = 0.50, specular = 0.75, shadows = true, softness = 0.18 },
	},
	max = {
		-- Super Max: el look más pulido y realista (luz de cielo y reflejos completos)
		natural = true,
		bloom = { Intensity = 0.12, Size = 22, Threshold = 0.965 },
		rays = { Intensity = 0.05, Spread = 0.85 },
		atmosphere = { Density = 0.16, Offset = 0.06, Color = Color3.fromRGB(196, 212, 234), Decay = Color3.fromRGB(92, 100, 120), Glare = 0.04, Haze = 1.1 },
		cc = { Contrast = 0.09, Saturation = -0.02, TintColor = Color3.fromRGB(253, 249, 243) },
		lighting = { brightness = 0.04, exposure = 0.02, diffuse = 0.75, specular = 1.00, shadows = true, softness = 0.15 },
	},

	-- ---------------------------------------------------------- Temáticos
	-- Paletas de hora real: luz cálida y suave al atardecer, nublado frío en
	-- invierno, noche neblinosa desaturada y mañana pastel. Ambiente y ColorShift
	-- moderados (sin tintes saturados que pinten todo de neón).
	atardecer = {
		-- Hora dorada: sol bajo, calidez suave y sombras alargadas
		timeKey = "atardecer",
		bloom = { Intensity = 0.10, Size = 22, Threshold = 0.955 },
		rays = { Intensity = 0.10, Spread = 0.9 },
		atmosphere = { Density = 0.26, Offset = 0.10, Color = Color3.fromRGB(255, 204, 158), Decay = Color3.fromRGB(146, 108, 134), Glare = 0.18, Haze = 1.6 },
		cc = { Contrast = 0.05, Saturation = 0.02, TintColor = Color3.fromRGB(255, 244, 232) },
		ambient = {
			Ambient = Color3.fromRGB(84, 68, 74),
			OutdoorAmbient = Color3.fromRGB(130, 104, 104),
			ColorShift_Top = Color3.fromRGB(192, 140, 108),
			ColorShift_Bottom = Color3.fromRGB(90, 80, 110),
		},
		lighting = { brightness = 0.02, exposure = 0.00, diffuse = 0.70, specular = 0.90, shadows = true, softness = 0.22 },
	},
	nevado = {
		-- Invierno nublado: luz fría y difusa, niebla azul-blanca y sombras muy suaves
		timeKey = "manana",
		bloom = { Intensity = 0.06, Size = 20, Threshold = 0.975 },
		rays = { Intensity = 0.02, Spread = 0.8 },
		atmosphere = { Density = 0.30, Offset = 0.06, Color = Color3.fromRGB(222, 232, 244), Decay = Color3.fromRGB(158, 172, 192), Glare = 0.04, Haze = 1.9 },
		cc = { Contrast = 0.04, Saturation = -0.08, TintColor = Color3.fromRGB(240, 246, 255) },
		ambient = {
			Ambient = Color3.fromRGB(120, 132, 150),
			OutdoorAmbient = Color3.fromRGB(168, 180, 198),
			ColorShift_Top = Color3.fromRGB(205, 218, 236),
			ColorShift_Bottom = Color3.fromRGB(170, 184, 208),
		},
		lighting = { brightness = 0.04, exposure = 0.02, diffuse = 0.80, specular = 0.45, shadows = true, softness = 0.36 },
	},
	terror = {
		-- Noche cerrada con niebla densa: oscuro, desaturado y sin resplandor
		timeKey = "noche",
		bloom = { Intensity = 0.03, Size = 18, Threshold = 0.985 },
		atmosphere = { Density = 0.40, Offset = 0.14, Color = Color3.fromRGB(96, 108, 104), Decay = Color3.fromRGB(30, 36, 36), Glare = 0.00, Haze = 2.4 },
		cc = { Contrast = 0.12, Saturation = -0.28, TintColor = Color3.fromRGB(226, 234, 230) },
		ambient = {
			Ambient = Color3.fromRGB(26, 31, 30),
			OutdoorAmbient = Color3.fromRGB(48, 56, 54),
			ColorShift_Top = Color3.fromRGB(86, 102, 96),
			ColorShift_Bottom = Color3.fromRGB(14, 18, 17),
		},
		lighting = { brightness = -0.55, exposure = -0.30, diffuse = 0.30, specular = 0.18, shadows = true, softness = 0.10 },
	},
	primavera = {
		-- Mañana de primavera: luz limpia con un matiz pastel suave
		timeKey = "manana",
		bloom = { Intensity = 0.08, Size = 22, Threshold = 0.965 },
		rays = { Intensity = 0.05, Spread = 0.85 },
		atmosphere = { Density = 0.22, Offset = 0.07, Color = Color3.fromRGB(250, 224, 234), Decay = Color3.fromRGB(212, 178, 198), Glare = 0.08, Haze = 1.3 },
		cc = { Contrast = 0.03, Saturation = 0.02, TintColor = Color3.fromRGB(255, 244, 249) },
		ambient = {
			Ambient = Color3.fromRGB(128, 116, 126),
			OutdoorAmbient = Color3.fromRGB(192, 170, 182),
			ColorShift_Top = Color3.fromRGB(236, 208, 222),
			ColorShift_Bottom = Color3.fromRGB(214, 190, 206),
		},
		lighting = { brightness = 0.03, exposure = 0.00, diffuse = 0.70, specular = 0.65, shadows = true, softness = 0.26 },
	},
}

local activeEffects = {}

local function createEffect(className, name, props)
	local e = Instance.new(className)
	e.Name = FX_PREFIX .. name
	if props then
		for k, v in pairs(props) do
			safeSet(e, k, v)
		end
	end
	e.Parent = Lighting
	-- El DOF es un extra independiente y sobrevive a los cambios de shader
	if name ~= "DOF" then
		activeEffects[e] = true
	end
	return e
end

local function isShaderEffect(ch)
	return ch.Name:sub(1, #FX_PREFIX) == FX_PREFIX and ch.Name ~= DOF_NAME
end

-- Elimina TODOS los efectos de shader propios (nunca el DOF). Se desactivan y se
-- desemparentan antes de Destroy para que dejen de renderizar en el acto aunque
-- el motor difiera la destrucción: así nunca se acumulan Bloom/ColorCorrection.
local function destroyOwnEffects()
	for _, ch in ipairs(Lighting:GetChildren()) do
		if isShaderEffect(ch) then
			safeSet(ch, "Enabled", false)
			ch.Parent = nil
			ch:Destroy()
		end
	end
	table.clear(activeEffects)
end

-- Barrido de seguridad: destruye cualquier VTX_ de shader que no pertenezca a la
-- aplicación actual (restos de una copia anterior del script, script duplicado o
-- destrucciones diferidas del motor). Se puede llamar en cualquier momento.
local function purgeStaleEffects()
	for _, ch in ipairs(Lighting:GetChildren()) do
		if isShaderEffect(ch) and activeEffects[ch] ~= true then
			safeSet(ch, "Enabled", false)
			ch.Parent = nil
			ch:Destroy()
		end
	end
end

-- Busca la atmósfera propia del juego (ignora las creadas por este script)
local function findGameAtmosphere()
	if gameAtmosphere and gameAtmosphere.Parent == Lighting then
		return gameAtmosphere
	end
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch:IsA("Atmosphere") and ch.Name:sub(1, #FX_PREFIX) ~= FX_PREFIX then
			gameAtmosphere = ch
			return ch
		end
	end
	return nil
end

-- Campos de Lighting que tocan los shaders: se restauran SIEMPRE desde la foto base
local SHADER_LIGHTING_FIELDS = {
	"Brightness",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"ExposureCompensation",
	"GlobalShadows",
	"ShadowSoftness",
	"PrioritizeLightingQuality",
	"Ambient",
	"OutdoorAmbient",
	"ColorShift_Top",
	"ColorShift_Bottom",
}

-- Refresca la foto base (Lighting + atmósfera del juego). Solo debe llamarse sin
-- ningún shader activo: así se respetan los cambios que el juego haya hecho
-- mientras estaba apagado y ninguna aplicación se suma a la anterior.
local function captureBaseline()
	for _, field in ipairs(SHADER_LIGHTING_FIELDS) do
		local ok, value = pcall(function()
			return Lighting[field]
		end)
		if ok and value ~= nil then
			lightingOriginal[field] = value
		end
	end
	if hasLightingStyle then
		local ok, value = pcall(function()
			return Lighting.LightingStyle
		end)
		if ok and value ~= nil then
			lightingOriginal.LightingStyle = value
		end
	end
	local atmo = findGameAtmosphere()
	if atmo then
		atmosphereOriginal = snapshotAtmosphere(atmo)
	end
end

local function restoreBaseLighting()
	for _, field in ipairs(SHADER_LIGHTING_FIELDS) do
		local value = lightingOriginal[field]
		if value ~= nil then
			safeSet(Lighting, field, value)
		end
	end
	if hasLightingStyle and lightingOriginal.LightingStyle ~= nil then
		safeSet(Lighting, "LightingStyle", lightingOriginal.LightingStyle)
	end
	local atmo = findGameAtmosphere()
	if atmo and atmosphereOriginal then
		for k, v in pairs(atmosphereOriginal) do
			safeSet(atmo, k, v)
		end
	end
end

-- Aplica la hora del día que trae un estilo con tema y la devuelve al salir.
-- Si el usuario cambia la hora a mano, el shader deja de ser "dueño" de la hora.
local function applyShaderTime(prof)
	if prof and prof.timeKey then
		if State.shaderTimePreset == nil then
			State.shaderTimeRestore = State.timePreset
		end
		State.shaderTimePreset = prof.timeKey
		setTimePreset(prof.timeKey, true)
	elseif State.shaderTimePreset then
		local restore = State.shaderTimeRestore or "original"
		State.shaderTimePreset = nil
		State.shaderTimeRestore = nil
		setTimePreset(restore, true)
	end
end

function setShaderProfile(name)
	if not SHADER_PROFILES[name] then
		name = "off"
	end
	local wasOff = State.shader == "off"
	local prof = SHADER_PROFILES[name]
	-- Al salir de "Apagado" se refresca la foto base (Lighting + atmósfera del juego)
	-- para respetar lo que el juego haya cambiado mientras el shader estaba apagado.
	if wasOff then
		captureBaseline()
	end
	State.shader = name
	-- 1) Quitar TODO lo anterior y volver siempre a la foto base: cambiar de shader
	--    (o reaplicar el mismo) es idempotente y nada se acumula entre cambios.
	destroyOwnEffects()
	restoreBaseLighting()
	-- 2) Aplicar el perfil desde cero
	if prof then
		if prof.bloom then
			createEffect("BloomEffect", "Bloom", prof.bloom)
		end
		if prof.rays then
			createEffect("SunRaysEffect", "SunRays", prof.rays)
		end
		if prof.cc then
			createEffect("ColorCorrectionEffect", "ColorCorrection", prof.cc)
		end
		if prof.atmosphere then
			local atmo = findGameAtmosphere()
			if atmo then
				if prof.natural then
					-- Estilos neutros: respetan la paleta del juego y solo refuerzan
					-- niebla/glare cuando el perfil aporta más de lo que ya había
					if prof.atmosphere.Density then
						safeSet(atmo, "Density", math.max(atmo.Density or 0, prof.atmosphere.Density))
					end
					if prof.atmosphere.Haze then
						safeSet(atmo, "Haze", math.max(atmo.Haze or 0, prof.atmosphere.Haze))
					end
					if prof.atmosphere.Glare then
						safeSet(atmo, "Glare", math.max(atmo.Glare or 0, prof.atmosphere.Glare))
					end
				else
					-- Estilos con tema: la atmósfera del juego se ajusta al look completo
					-- (restoreBaseLighting la devuelve a su estado original al salir)
					for k, v in pairs(prof.atmosphere) do
						safeSet(atmo, k, v)
					end
				end
			else
				createEffect("Atmosphere", "Atmosphere", prof.atmosphere)
			end
		end
		local L = prof.lighting
		if L then
			if L.brightness then
				safeSet(Lighting, "Brightness", math.max(0.15, lightingOriginal.Brightness + L.brightness))
			end
			if L.exposure then
				safeSet(Lighting, "ExposureCompensation", math.clamp(lightingOriginal.ExposureCompensation + L.exposure, -5, 5))
			end
			if L.diffuse then
				local diffuse = L.diffuse
				if prof.natural then
					-- En los neutros la luz de cielo y los reflejos solo suben hasta el
					-- mínimo realista: nunca se bajan si el juego ya los tenía más altos
					diffuse = math.max(lightingOriginal.EnvironmentDiffuseScale or 0, diffuse)
				end
				safeSet(Lighting, "EnvironmentDiffuseScale", diffuse)
			end
			if L.specular then
				local specular = L.specular
				if prof.natural then
					specular = math.max(lightingOriginal.EnvironmentSpecularScale or 0, specular)
				end
				safeSet(Lighting, "EnvironmentSpecularScale", specular)
			end
			if L.shadows ~= nil then
				safeSet(Lighting, "GlobalShadows", L.shadows)
			end
			if L.softness ~= nil then
				safeSet(Lighting, "ShadowSoftness", L.softness)
			end
			safeSet(Lighting, "PrioritizeLightingQuality", true)
			if hasLightingStyle then
				pcall(function()
					Lighting.LightingStyle = Enum.LightingStyle.Realistic
				end)
			end
		end
		if prof.ambient then
			for k, v in pairs(prof.ambient) do
				safeSet(Lighting, k, v)
			end
		end
	end
	-- 3) Barrido de restos: quita cualquier VTX_ de shader ajeno a esta aplicación
	--    (por si el motor difirió alguna destrucción o quedó algo de una copia vieja)
	purgeStaleEffects()
	if task and task.defer then
		task.defer(purgeStaleEffects)
	end
	applyShaderTime(prof)
	if refreshUI then
		refreshUI()
	end
end

--==========================================================================
-- HORA DEL DÍA
--==========================================================================
local TIME_PRESETS = {
	original = false,
	amanecer = 6.1,
	manana = 9.5,
	mediodia = 12.5,
	atardecer = 17.7,
	noche = 0.3,
}
local timeTween = nil

function setTimePreset(name, fromShader)
	local target = TIME_PRESETS[name]
	if target == nil then
		name = "original"
		target = false
	end
	if not fromShader then
		-- Elegir la hora a mano hace que el shader deje de controlarla (no la pisará al salir)
		State.shaderTimePreset = nil
		State.shaderTimeRestore = nil
	end
	State.timePreset = name
	local clockTarget = target or lightingOriginal.ClockTime
	if timeTween then
		pcall(function()
			timeTween:Cancel()
		end)
		timeTween = nil
	end
	-- Los cambios de hora automáticos del shader son rápidos (0.35 s) para no dejar
	-- el cielo a medio camino entre dos estilos; los botones manuales van suaves (1.5 s)
	local duration = fromShader and 0.35 or 1.5
	local ok = pcall(function()
		timeTween = TweenService:Create(Lighting, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { ClockTime = clockTarget })
		timeTween:Play()
	end)
	if not ok then
		safeSet(Lighting, "ClockTime", clockTarget)
	end
	if refreshUI then
		refreshUI()
	end
end

--==========================================================================
-- DESENFOQUE CINEMATOGRÁFICO (DOF)
--==========================================================================
local dofEffect = nil
local dofFocus = nil

local function setDOF(enabled)
	State.dof = enabled and true or false
	if State.dof then
		if not dofEffect or not dofEffect.Parent then
			dofEffect = createEffect("DepthOfFieldEffect", "DOF", {
				FarIntensity = 0.35,
				InFocusRadius = 12,
				NearIntensity = 0.10,
				FocusDistance = 30,
			})
		end
		dofFocus = nil
	else
		if dofEffect then
			dofEffect:Destroy()
			dofEffect = nil
		end
		dofFocus = nil
	end
	if refreshUI then
		refreshUI()
	end
end

local function updateDOF(cam, dt)
	if not (State.dof and dofEffect and dofEffect.Parent) then
		return
	end
	local target = 60
	if State.lowcam and lowcam.pos then
		target = (lowcam.look - cam.CFrame.Position).Magnitude
	elseif State.freecam then
		local char = player.Character
		rayParams.FilterDescendantsInstances = char and { char } or {}
		local hit = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 500, rayParams)
		target = hit and (hit.Position - cam.CFrame.Position).Magnitude or 140
		target = math.max(4, target)
	else
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head then
			target = (head.Position - cam.CFrame.Position).Magnitude
		end
	end
	local focus = dofFocus or target
	focus = focus + (target - focus) * (1 - math.exp(-dt * 6))
	dofFocus = focus
	dofEffect.FocusDistance = math.clamp(focus, 1, 1500)
end

--==========================================================================
-- MODO LIMPIO (oculta todo el HUD)
--==========================================================================
local cleanState = { savedCore = {}, hiddenGuis = {}, hiddenHumanoids = {}, loopRunning = false }

local function isOurGui(gui)
	return gui.Name == "VTX_OverlayGui" or gui.Name == "VTX_PanelGui"
end

local function hideGui(gui)
	if isOurGui(gui) then
		return
	end
	if cleanState.hiddenGuis[gui] == nil then
		cleanState.hiddenGuis[gui] = gui.Enabled
	end
	gui.Enabled = false
end

local function hideHumanoid(hum)
	if cleanState.hiddenHumanoids[hum] == nil then
		cleanState.hiddenHumanoids[hum] = hum.DisplayDistanceType
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
end

local function enforceCleanTick()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	for _, item in ipairs(Enum.CoreGuiType:GetEnumItems()) do
		if item ~= Enum.CoreGuiType.All then
			pcall(function()
				StarterGui:SetCoreGuiEnabled(item, false)
			end)
		end
	end
	pcall(function()
		StarterGui:SetCore("TopbarEnabled", false)
	end)
end

local function startCleanLoop()
	if cleanState.loopRunning then
		return
	end
	cleanState.loopRunning = true
	task.spawn(function()
		while State.cleanMode do
			enforceCleanTick()
			task.wait(0.5)
		end
		cleanState.loopRunning = false
	end)
end

function setCleanMode(on)
	on = on and true or false
	if State.cleanMode == on then
		return
	end
	State.cleanMode = on
	if on then
		cleanState.savedCore = {}
		do
			local ok, enabled = pcall(function()
				return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.All)
			end)
			if ok then
				cleanState.savedCore[Enum.CoreGuiType.All] = enabled
			end
		end
		for _, item in ipairs(Enum.CoreGuiType:GetEnumItems()) do
			if item ~= Enum.CoreGuiType.All then
				local ok, enabled = pcall(function()
					return StarterGui:GetCoreGuiEnabled(item)
				end)
				if ok then
					cleanState.savedCore[item] = enabled
				end
			end
		end
		cleanState.hiddenGuis = {}
		cleanState.hiddenHumanoids = {}
		for _, ch in ipairs(playerGui:GetDescendants()) do
			if ch:IsA("ScreenGui") and not isOurGui(ch) then
				hideGui(ch)
			end
		end
		for _, h in ipairs(Workspace:GetDescendants()) do
			if h:IsA("Humanoid") then
				hideHumanoid(h)
			end
		end
		enforceCleanTick()
		startCleanLoop()
	else
		for item, enabled in pairs(cleanState.savedCore) do
			if item ~= Enum.CoreGuiType.All then
				pcall(function()
					StarterGui:SetCoreGuiEnabled(item, enabled)
				end)
			end
		end
		local allWas = cleanState.savedCore[Enum.CoreGuiType.All]
		if allWas == nil then
			allWas = true
		end
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, allWas)
		end)
		cleanState.savedCore = {}
		pcall(function()
			StarterGui:SetCore("TopbarEnabled", true)
		end)
		for gui, enabled in pairs(cleanState.hiddenGuis) do
			if gui and gui.Parent then
				gui.Enabled = enabled
			end
		end
		cleanState.hiddenGuis = {}
		for hum, dist in pairs(cleanState.hiddenHumanoids) do
			if hum and hum.Parent then
				hum.DisplayDistanceType = dist
			end
		end
		cleanState.hiddenHumanoids = {}
	end
	refreshCursor()
	if refreshPanel then
		refreshPanel()
	end
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function toggleCleanMode()
	setCleanMode(not State.cleanMode)
end

-- Detecta GUIs / humanoides nuevos mientras el Modo Limpio está activo
playerGui.DescendantAdded:Connect(function(inst)
	if State.cleanMode and inst:IsA("ScreenGui") and not isOurGui(inst) then
		hideGui(inst)
	end
end)

Workspace.DescendantAdded:Connect(function(inst)
	if State.cleanMode and inst:IsA("Humanoid") then
		hideHumanoid(inst)
	end
end)

-- Si el personaje reaparece mientras vuelas, salir del vuelo con seguridad
player.CharacterAdded:Connect(function()
	if State.fly then
		exitFly()
	end
end)

--==========================================================================
-- PANEL (UI)
--==========================================================================
function toggleFreecam()
	if State.freecam then
		exitFreecam()
	else
		enterFreecam()
	end
end

function toggleLowcam()
	if State.lowcam then
		exitLowcam()
	else
		enterLowcam()
	end
end

local uiBuilt = false
local btnFree, btnLow, btnFly, btnClean, btnBars, btnDOF, btnVig, btnHand
local shaderBtns, timeBtns = {}, {}
local hintLabel, card, bubble, resetBtn

panelGui = new("ScreenGui", {
	Name = "VTX_PanelGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 60,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local root = new("Frame", {
	Name = "Root",
	Position = UDim2.fromOffset(16, 16),
	Size = UDim2.new(0, 336, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = panelGui,
})

card = new("Frame", {
	Name = "Card",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	Parent = root,
})
addCorner(card, 18)
addStroke(card, COL.stroke, 1, 0.35)
addGradient(card, Color3.fromRGB(21, 25, 44), Color3.fromRGB(9, 11, 20), 90)
addShadow(card, 22, 6, 0.45)
addPadding(card, 10, 11, 10, 11)
new("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 4),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Parent = card,
})

-- ------------------------------------------------------------------ Header
local header = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = 1, Parent = card })

local logo = new("Frame", {
	Position = UDim2.new(0, 0, 0, 2),
	Size = UDim2.fromOffset(30, 30),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	Parent = header,
})
addCorner(logo, 10)
addGradient(logo, COL.accent, COL.accent2, 45)
new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = COL.text,
	Text = "🎬",
	Parent = logo,
})

new("TextLabel", {
	Position = UDim2.new(0, 38, 0, 0),
	Size = UDim2.new(1, -72, 0, 19),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = COL.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "CINE TOOLKIT",
	Parent = header,
})
new("TextLabel", {
	Position = UDim2.new(0, 38, 0, 17),
	Size = UDim2.new(1, -72, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = COL.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Estudio de cámara y video",
	Parent = header,
})

local collapseBtn = new("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, 0, 0.5, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = COL.panel,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = COL.muted,
	Text = "—",
	ZIndex = 2,
	Parent = header,
})
addCorner(collapseBtn, 9)
addStroke(collapseBtn, COL.stroke, 1, 0.4)
collapseBtn.MouseEnter:Connect(function()
	collapseBtn.BackgroundColor3 = COL.panelHi
	collapseBtn.TextColor3 = COL.text
end)
collapseBtn.MouseLeave:Connect(function()
	collapseBtn.BackgroundColor3 = COL.panel
	collapseBtn.TextColor3 = COL.muted
end)

-- Línea de acento bajo el encabezado
local headerLine = new("Frame", {
	Position = UDim2.new(0, 0, 1, -1),
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.6,
	BorderSizePixel = 0,
	Parent = header,
})
addGradient(headerLine, COL.accent, COL.accent2, 0)

local dragZone = new("TextButton", {
	Size = UDim2.new(1, -36, 1, 0),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Text = "",
	Parent = header,
})

bubble = new("TextButton", {
	Name = "Bubble",
	Size = UDim2.fromOffset(52, 52),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = COL.text,
	Text = "🎬",
	Visible = false,
	Parent = root,
})
addCorner(bubble, 26)
addGradient(bubble, COL.accent, COL.accent2, 45)
addStroke(bubble, COL.text, 1, 0.55)
addShadow(bubble, 14, 4, 0.5)

-- ------------------------------------------------------------- Componentes
local function makeButton(opts)
	local height = opts.height or 26
	local accent = opts.accent or COL.accent
	local isThemed = opts.accent ~= nil
	local btn = new("TextButton", {
		Name = opts.name or "Btn",
		Size = opts.size or UDim2.new(1, 0, 0, height),
		BackgroundColor3 = opts.danger and COL.dangerBg or COL.panel,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = opts.parent,
	})
	addCorner(btn, 9)
	local stroke = addStroke(btn, opts.danger and COL.danger or COL.stroke, 1, 0.35)
	local hasKey = opts.key ~= nil

	-- Punto de color del tema (solo botones temáticos, sin tecla)
	local dot
	if isThemed then
		dot = new("Frame", {
			Name = "Dot",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(7, 7),
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			Parent = btn,
		})
		addCorner(dot, 4)
	end

	local textLeft = hasKey and 9 or (isThemed and 20 or 6)
	local textRight = hasKey and -40 or (isThemed and -10 or -7)
	local label = new("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, textLeft, 0, 0),
		Size = UDim2.new(1, textRight, 1, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = opts.textSize or 12,
		TextColor3 = opts.danger and COL.danger or COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = opts.text,
		Parent = btn,
	})
	local badge
	if hasKey then
		badge = new("TextLabel", {
			Name = "Key",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -5, 0.5, 0),
			Size = UDim2.fromOffset(21, 16),
			BackgroundColor3 = COL.bg,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			Font = Enum.Font.GothamBold,
			TextSize = 10,
			TextColor3 = COL.muted,
			Text = opts.key,
			Parent = btn,
		})
		addCorner(badge, 5)
	end

	local active = false
	local hovered = false
	local obj = {}
	local function paint()
		if active then
			btn.BackgroundColor3 = accent
			stroke.Color = accent
			stroke.Transparency = 0
			label.TextColor3 = COL.accentDark
			if dot then
				dot.BackgroundColor3 = COL.accentDark
			end
			if badge then
				badge.BackgroundColor3 = COL.accentDark
				badge.TextColor3 = accent
			end
		elseif opts.danger then
			btn.BackgroundColor3 = hovered and COL.dangerBgHi or COL.dangerBg
			stroke.Color = COL.danger
			stroke.Transparency = hovered and 0.1 or 0.5
			label.TextColor3 = COL.danger
		else
			btn.BackgroundColor3 = hovered and COL.panelHi or COL.panel
			stroke.Color = (hovered and isThemed) and accent or COL.stroke
			stroke.Transparency = hovered and 0.05 or 0.35
			label.TextColor3 = COL.text
			if dot then
				dot.BackgroundColor3 = accent
			end
			if badge then
				badge.BackgroundColor3 = COL.bg
				badge.TextColor3 = COL.muted
			end
		end
	end
	function obj:SetActive(v)
		active = v and true or false
		paint()
	end
	btn.MouseEnter:Connect(function()
		hovered = true
		paint()
	end)
	btn.MouseLeave:Connect(function()
		hovered = false
		paint()
	end)
	btn.Activated:Connect(function()
		if opts.onClick then
			opts.onClick()
		end
	end)
	obj.Instance = btn
	return obj
end

local function makeSectionLabel(text, order)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 13),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = card,
	})
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 1, 0.5, 0),
		Size = UDim2.fromOffset(3, 10),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Parent = row,
	})
	addCorner(pill, 2)
	addGradient(pill, COL.accent, COL.accent2, 90)
	new("TextLabel", {
		Position = UDim2.new(0, 9, 0, 0),
		Size = UDim2.new(1, -9, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = COL.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		Parent = row,
	})
	return row
end

local function makeGrid(order, defs, cols, rowH, gap, textSize)
	gap = gap or 4
	rowH = rowH or 26
	local rows = math.ceil(#defs / cols)
	local frame = new("Frame", {
		Size = UDim2.new(1, 0, 0, rows * rowH + (rows - 1) * gap),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Parent = card,
	})
	new("UIGridLayout", {
		CellSize = UDim2.new(1 / cols, -((cols - 1) * gap) / cols, 0, rowH),
		CellPadding = UDim2.new(0, gap, 0, gap),
		FillDirection = Enum.FillDirection.Horizontal,
		FillDirectionMaxCells = cols,
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		Parent = frame,
	})
	local buttons = {}
	for i, def in ipairs(defs) do
		local b = makeButton({
			parent = frame,
			text = def.text,
			key = def.key,
			accent = def.accent,
			textSize = def.textSize or textSize or 12,
			onClick = def.onClick,
		})
		b.Instance.LayoutOrder = i
		buttons[i] = b
	end
	return frame, buttons
end

local function makeSlider(opts)
	local frame = new("Frame", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		LayoutOrder = opts.layoutOrder or 0,
		Parent = card,
	})
	new("TextLabel", {
		Position = UDim2.new(0, 2, 0, 0),
		Size = UDim2.new(1, -70, 0, 15),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = opts.label,
		Parent = frame,
	})
	local valueLabel = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -2, 0, 0),
		Size = UDim2.new(0, 76, 0, 15),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COL.accent,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = frame,
	})
	local track = new("Frame", {
		Position = UDim2.new(0, 8, 0, 22),
		Size = UDim2.new(1, -16, 0, 5),
		BackgroundColor3 = COL.panelHi,
		BorderSizePixel = 0,
		Parent = frame,
	})
	addCorner(track, 3)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0, Parent = track })
	addCorner(fill, 3)
	addGradient(fill, COL.accent, COL.accent2, 0)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(13, 13),
		BackgroundColor3 = Color3.fromRGB(240, 248, 255),
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = track,
	})
	addCorner(knob, 7)
	addStroke(knob, COL.accent, 2, 0)
	local hit = new("TextButton", {
		Position = UDim2.new(0, 0, 0, 12),
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Parent = frame,
	})

	local minV, maxV, step = opts.min, opts.max, opts.step or 1
	local value = opts.value
	local suffix = opts.suffix or ""
	local function paint()
		local frac = (maxV > minV) and ((value - minV) / (maxV - minV)) or 0
		fill.Size = UDim2.new(frac, 0, 1, 0)
		knob.Position = UDim2.new(frac, 0, 0.5, 0)
		valueLabel.Text = string.format("%d", value) .. suffix
	end
	local obj = {}
	function obj:Set(v, fire)
		v = math.clamp(v, minV, maxV)
		if step and step > 0 then
			v = math.clamp(math.floor(v / step + 0.5) * step, minV, maxV)
		end
		value = v
		paint()
		if fire and opts.onChange then
			opts.onChange(v)
		end
	end
	function obj:Get()
		return value
	end
	local dragging = false
	local function fromInput(posX)
		local absX = track.AbsolutePosition.X
		local width = math.max(track.AbsoluteSize.X, 1)
		local frac = math.clamp((posX - absX) / width, 0, 1)
		obj:Set(minV + frac * (maxV - minV), true)
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromInput(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromInput(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		dragging = false
	end)
	obj:Set(value, false)
	obj.Instance = frame
	return obj
end

local function makeDraggable(handle, target)
	local dragging = false
	local dragStart, startPos = nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = target.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			local cam = Workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			local nx = math.clamp(startPos.X.Offset + delta.X, -270, vp.X - 50)
			local ny = math.clamp(startPos.Y.Offset + delta.Y, 0, math.max(0, vp.Y - 44))
			target.Position = UDim2.fromOffset(nx, ny)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		dragging = false
	end)
end

makeDraggable(dragZone, root)
makeDraggable(bubble, root)

-- ---------------------------------------------------------------- CÁMARA
makeSectionLabel("CÁMARA", 10)
do
	local _, btns = makeGrid(11, {
		{ text = "Free Cam", key = "F", onClick = function() toggleFreecam() end },
		{ text = "Low Cam", key = "C", onClick = function() toggleLowcam() end },
	}, 2, 26, 4, 12)
	btnFree, btnLow = btns[1], btns[2]
end

fovSlider = makeSlider({
	layoutOrder = 12,
	label = "Campo de visión (FOV)",
	min = 50,
	max = 120,
	step = 1,
	value = State.fov,
	suffix = "°",
	onChange = function(v)
		State.fov = v
	end,
})

hintLabel = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextColor3 = COL.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
	Text = "",
	LayoutOrder = 13,
	Parent = card,
})

-- ---------------------------------------------------------------- SHADERS
makeSectionLabel("SHADERS · CALIDAD Y ESTILOS", 20)
do
	local _, btns = makeGrid(21, {
		{ text = "Apagado", onClick = function() setShaderProfile("off") end },
		{ text = "Bajo", onClick = function() setShaderProfile("low") end },
		{ text = "Medio", onClick = function() setShaderProfile("mid") end },
		{ text = "Super Max", onClick = function() setShaderProfile("max") end },
	}, 4, 26, 4, 11)
	local _, themed = makeGrid(22, {
		{ text = "Atardecer", accent = Color3.fromRGB(255, 164, 92), onClick = function() setShaderProfile("atardecer") end },
		{ text = "Nevado", accent = Color3.fromRGB(150, 214, 255), onClick = function() setShaderProfile("nevado") end },
		{ text = "Neblina terrorífica", accent = Color3.fromRGB(130, 214, 168), onClick = function() setShaderProfile("terror") end },
		{ text = "Primavera rosa", accent = Color3.fromRGB(255, 158, 204), onClick = function() setShaderProfile("primavera") end },
	}, 2, 26, 4, 11)
	shaderBtns = {
		off = btns[1],
		low = btns[2],
		mid = btns[3],
		max = btns[4],
		atardecer = themed[1],
		nevado = themed[2],
		terror = themed[3],
		primavera = themed[4],
	}
end

-- ------------------------------------------------------------ HORA DEL DÍA
makeSectionLabel("HORA DEL DÍA", 30)
do
	local _, btns = makeGrid(31, {
		{ text = "Original", onClick = function() setTimePreset("original") end },
		{ text = "Amanecer", onClick = function() setTimePreset("amanecer") end },
		{ text = "Mañana", onClick = function() setTimePreset("manana") end },
		{ text = "Mediodía", onClick = function() setTimePreset("mediodia") end },
		{ text = "Atardecer", onClick = function() setTimePreset("atardecer") end },
		{ text = "Noche", onClick = function() setTimePreset("noche") end },
	}, 3, 26, 4, 11)
	timeBtns = {
		original = btns[1],
		amanecer = btns[2],
		manana = btns[3],
		mediodia = btns[4],
		atardecer = btns[5],
		noche = btns[6],
	}
end

-- -------------------------------------------------------------- PERSONAJE
makeSectionLabel("PERSONAJE", 40)
do
	local _, btns = makeGrid(41, {
		{ text = "Volar", key = "V", onClick = function() toggleFly() end },
		{ text = "Tropiezo", key = "T", onClick = function() doTrip() end },
	}, 2, 26, 4, 12)
	btnFly = btns[1]
end

flySlider = makeSlider({
	layoutOrder = 42,
	label = "Velocidad de vuelo",
	min = 20,
	max = 200,
	step = 5,
	value = State.flySpeed,
	onChange = function(v)
		State.flySpeed = v
	end,
})

-- ---------------------------------------------------------- EXTRAS DE CINE
makeSectionLabel("EXTRAS DE CINE", 50)
do
	local _, btnsA = makeGrid(51, {
		{ text = "Modo Limpio", key = "H", onClick = function() toggleCleanMode() end },
		{
			text = "Barras 2.35:1",
			onClick = function()
				State.bars = not State.bars
				updateOverlay()
				refreshUI()
			end,
		},
	}, 2, 26, 4, 11)
	btnClean, btnBars = btnsA[1], btnsA[2]

	local _, btnsB = makeGrid(52, {
		{ text = "DOF Cine", onClick = function() setDOF(not State.dof) end },
		{
			text = "Viñeta",
			onClick = function()
				State.vignette = not State.vignette
				updateOverlay()
				refreshUI()
			end,
		},
	}, 2, 26, 4, 12)
	btnDOF, btnVig = btnsB[1], btnsB[2]

	local _, btnsC = makeGrid(53, {
		{
			text = "Cámara en mano (movimiento sutil)",
			onClick = function()
				State.handheld = not State.handheld
				refreshUI()
			end,
		},
	}, 1, 26, 4, 12)
	btnHand = btnsC[1]
end

resetBtn = makeButton({
	parent = card,
	text = "Restablecer todo",
	danger = true,
	height = 26,
	onClick = function()
		resetAll()
	end,
})
resetBtn.Instance.LayoutOrder = 60

new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 13),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextColor3 = COL.muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "F2 muestra u oculta el panel · H activa Modo Limpio",
	LayoutOrder = 61,
	Parent = card,
})

collapseBtn.Activated:Connect(function()
	State.collapsed = true
	refreshPanel()
end)
bubble.Activated:Connect(function()
	State.collapsed = false
	refreshPanel()
end)

--============================================================ REFRESH UI
function refreshPanel()
	if not panelGui then
		return
	end
	panelGui.Enabled = State.panelWanted and not State.cleanMode
	card.Visible = not State.collapsed
	bubble.Visible = State.collapsed
end

function updateHint()
	if not hintLabel then
		return
	end
	if State.freecam then
		hintLabel.Text = "Free Cam · WASD mover · Espacio/Ctrl subir y bajar · Q/E inclinar (R centra) · Shift turbo · Alt preciso · rueda = velocidad"
	elseif State.lowcam then
		hintLabel.Text = "Low Cam · Clic derecho + mover para orbitar · rueda = distancia · WASD para caminar"
	elseif State.fly then
		hintLabel.Text = "Vuelo · WASD + ratón para dirigirte · Espacio sube · Ctrl baja · Shift turbo · Alt preciso · rueda = velocidad"
	else
		hintLabel.Text = "Atajos: F libre · C low cam · V volar · T tropiezo · H limpio"
	end
end

function refreshUI()
	if not uiBuilt then
		return
	end
	btnFree:SetActive(State.freecam)
	btnLow:SetActive(State.lowcam)
	btnFly:SetActive(State.fly)
	btnClean:SetActive(State.cleanMode)
	btnBars:SetActive(State.bars)
	btnDOF:SetActive(State.dof)
	btnVig:SetActive(State.vignette)
	btnHand:SetActive(State.handheld)
	for key, b in pairs(shaderBtns) do
		b:SetActive(State.shader == key)
	end
	for key, b in pairs(timeBtns) do
		b:SetActive(State.timePreset == key)
	end
end

function resetAll()
	tripState.cancel = true
	exitFly()
	exitFreecam()
	exitLowcam()
	setCleanMode(false)
	setShaderProfile("off")
	setTimePreset("original")
	setDOF(false)
	State.vignette = false
	State.bars = false
	State.handheld = false
	State.fov = savedFov
	State.flySpeed = 60
	if fovSlider then
		fovSlider:Set(savedFov, false)
	end
	if flySlider then
		flySlider:Set(60, false)
	end
	local cam = Workspace.CurrentCamera
	if cam then
		pcall(function()
			cam.FieldOfView = savedFov
		end)
	end
	State.panelWanted = true
	State.collapsed = false
	updateOverlay()
	refreshCursor()
	refreshPanel()
	updateHint()
	refreshUI()
end

uiBuilt = true
updateOverlay()
updateHint()
refreshUI()
refreshPanel()

--==========================================================================
-- ENTRADA: TECLADO, RATÓN Y RUEDA
--==========================================================================
local function togglePanelFromKey()
	if State.cleanMode then
		setCleanMode(false)
		State.panelWanted = true
	else
		State.panelWanted = not State.panelWanted
	end
	refreshPanel()
end

UserInputService.InputBegan:Connect(function(input, _gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.F2 then
		togglePanelFromKey()
	elseif key == Enum.KeyCode.H then
		if State.cleanMode then
			setCleanMode(false)
			State.panelWanted = true
			refreshPanel()
		else
			setCleanMode(true)
		end
	elseif key == Enum.KeyCode.F then
		toggleFreecam()
	elseif key == Enum.KeyCode.C then
		toggleLowcam()
	elseif key == Enum.KeyCode.V then
		toggleFly()
	elseif key == Enum.KeyCode.T then
		if tripState.active then
			tripState.cancel = true -- pulsar T otra vez cancela el tropiezo
		else
			doTrip()
		end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if State.freecam then
			freecam.yaw -= input.Delta.X * 0.0042
			freecam.pitch = math.clamp(freecam.pitch - input.Delta.Y * 0.0042, -math.rad(89), math.rad(89))
		elseif State.lowcam and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			lowcam.angle -= input.Delta.X * 0.006
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		local d = input.Position.Z
		if State.freecam then
			freecam.speed = math.clamp(freecam.speed + d * 6, 8, 250)
		elseif State.lowcam then
			lowcam.dist = math.clamp(lowcam.dist - d * 1.4, 4, 45)
		elseif State.fly and flySlider then
			flySlider:Set(State.flySpeed + d * 5, true)
		end
	end
end)

--==========================================================================
-- BUCLE DE CÁMARA / EFECTOS
--==========================================================================
local function onRender(dt)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	-- FOV suave
	if math.abs(cam.FieldOfView - State.fov) > 0.02 then
		cam.FieldOfView += (State.fov - cam.FieldOfView) * (1 - math.exp(-dt * 12))
	end

	if State.freecam then
		updateFreecam(cam, dt)
	elseif State.lowcam then
		updateLowcam(cam, dt)
	end
	updateFly(dt)
	updateDOF(cam, dt)
end

RunService:BindToRenderStep("VTX_CineUpdate", Enum.RenderPriority.Camera.Value + 1, onRender)

print("[CineToolkit] Listo. F2 panel · H modo limpio · F free cam · C low cam · V volar · T tropiezo")

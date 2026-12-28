--[[
	CINE TOOLKIT v2 — Estudio cinematográfico para Roblox (LocalScript)
	=======================================================================
	INSTALACIÓN
		LocalScript dentro de: StarterPlayer > StarterPlayerScripts
		(nombre sugerido: CineToolkit). Pulsa Play (F5) y listo.

	QUÉ INCLUYE
		* Free Cam con bloqueo total del personaje (Controls + ContextActionService
		  + HRP anclado + WalkSpeed/JumpPower/JumpHeight/AutoRotate guardados),
		  inercia exponencial, velocidad con rueda o +/- , turbo (Shift), precisión
		  (Alt), zoom FOV (Z/X o Ctrl+rueda), roll (J/K, R reinicia), DOF manual o
		  autoenfoque por raycast, cámara en mano regulable, ruta por keyframes
		  (G/P), órbita + dolly automático y lock-on a jugador o modelo.
		* Low Cam (C), Volar (V) y Tropiezo (botón) conservados de la v1.
		* Shaders realistas con snapshot/restauración completa de Lighting,
		  atmósfera, nubes, cielo y post-efectos del juego (se desactivan mientras
		  dura el shader y se restauran intactos). Bloom con umbral 1.25–2.0 (solo
		  luces muy intensas, nunca blancos normales), intensidad 0.10–0.30.
		  Calidad Bajo / Medio / Alto / Ultra (F4) y "Bloquear sobrescritura del juego".
		* Presets: Primavera Dorada, Invierno Gélido (nieve real), Terrorífico
		  (niebla legible + bruma/polvo) y Primavera Rosada (pétalos + viñeta rosa).
		* Controles finos: hora (con timelapse), exposición, saturación, contraste,
		  rayos, niebla y partículas. "Restaurar juego original" (Backspace).
		* Cine: Clean Feed (H), relaciones de aspecto (B), regla de tercios, punto
		  central, viñeta configurable, grano fílmico, congelar clima (T).
		* HUD en pestañas: Cámara · Shaders · Ambiente · Cine · Atajos, con
		  descarga segura que restaura todo (botón en Atajos).

	ATAJOS
		F2 / RightShift = mostrar u ocultar el panel
		F = Free Cam · C = Low Cam · V = Volar · H = Clean Feed
		B = ciclar formato (2.39 / 2.00 / 1.85 / 16:9 / 4:3 / 9:16)
		[ y ] = preset de shader anterior/siguiente · Backspace = restaurar original
		F4 = ciclar calidad (Bajo → Medio → Alto → Ultra)
		En Free Cam: WASD + E/Q (o Espacio/Ctrl) mover · ratón mirar · rueda o +/- velocidad
		Shift = turbo · Alt = ultra lento · Z/X o Ctrl+rueda = zoom FOV
		J/K = inclinación (roll) · R = reiniciar ángulo/FOV
		G = guardar keyframe · P = reproducir/parar ruta · T = pausar clima y timelapse
		Ningún atajo se dispara mientras escribes en el chat o en un TextBox.

	CONFIG.TEXTURES
		Los IDs de textura de las partículas están al inicio del script, en
		CONFIG.TEXTURES (Snow, Petal, Fog). Si los dejas vacíos ("") se usan las
		texturas integradas seguras del motor (CONFIG.FALLBACK_TEXTURES), sin
		rbxassetid inventados. Para usar imágenes propias pon "rbxassetid://ID".

	NOTAS
		* Pensado para Roblox Studio / tu propia experiencia (no es un ejecutor).
		* Todo es del cliente: shaders, clima, cámara y HUD no afectan al servidor.
		* Free Cam, Low Cam y Volar son excluyentes entre sí.
]]

--==========================================================================
-- 1. SERVICIOS Y CONFIGURACIÓN
--==========================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local Workspace = workspace
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FX_PREFIX = "VTX_"
local FLY_NOCLIP = true -- el vuelo atraviesa paredes (pon false si prefieres chocar)

local CONFIG = {
	FX_PREFIX = FX_PREFIX,

	DEFAULTS = {
		quality = "ultra", -- calidad por defecto: "low" | "mid" | "high" | "ultra"
		applyShaderOnStart = true, -- true = arranca con el shader Ultra (máxima calidad)
		startShader = "ultra",
		fov = 70,
		cameraSpeed = 45,
		orbitSpeed = 18,
		timelapseSpeed = 6, -- horas de juego por minuto real
	},

	-- Orden de ciclado con [ y ] (off = restaurar juego original)
	SHADER_ORDER = { "off", "low", "mid", "high", "ultra", "dorada", "invierno", "terror", "sakura" },
	QUALITY_ORDER = { "low", "mid", "high", "ultra" },

	-- ======================================================================
	-- TEXTURAS DE PARTÍCULAS (personalizables)
	--   Snow  = copos de nieve (Invierno Gélido)
	--   Petal = pétalos (Primavera Rosada)
	--   Fog   = bruma / humo (Terrorífico)
	-- Déjalos vacíos ("") para usar el fallback integrado del motor. Si pones
	-- una imagen propia usa "rbxassetid://ID" de un asset que exista.
	-- ======================================================================
	TEXTURES = {
		Snow = "",
		Petal = "",
		Fog = "",
	},

	-- Texturas integradas del cliente de Roblox (siempre disponibles, sin assets).
	FALLBACK_TEXTURES = {
		Snow = "rbxasset://textures/particles/sparkles_main.dds",
		Petal = "rbxasset://textures/particles/smoke_main.dds",
		Fog = "rbxasset://textures/particles/smoke_main.dds",
	},

	LIMITS = {
		fovMin = 20, fovMax = 120,
		speedMin = 4, speedMax = 260,
		rollMax = math.rad(60),
		focusMin = 2, focusMax = 400,
		particlesMax = 2,
		keyframesMax = 24,
	},
}

-- Relaciones de aspecto cinematográficas. mode:
--   "native"  = sin barras (16:9)
--   "bars"    = letterbox arriba/abajo (2.39, 2.00, 1.85)
--   "pillar"  = 4:3 retro (barras laterales si la pantalla es más ancha que 4:3)
--   "vertical"= guía 9:16 centrada con máscaras laterales tenues
local ASPECTS = {
	{ id = "2.39", label = "2.39:1", ratio = 2.39, mode = "bars" },
	{ id = "2.00", label = "2.00:1", ratio = 2.00, mode = "bars" },
	{ id = "1.85", label = "1.85:1", ratio = 1.85, mode = "bars" },
	{ id = "16:9", label = "16:9", ratio = 16 / 9, mode = "native" },
	{ id = "4:3", label = "4:3", ratio = 4 / 3, mode = "pillar" },
	{ id = "9:16", label = "9:16", ratio = 9 / 16, mode = "vertical" },
}
local ASPECT_BY_ID = {}
for _, a in ipairs(ASPECTS) do
	ASPECT_BY_ID[a.id] = a
end

--==========================================================================
-- 2. PALETA VISUAL, ESTADO Y HELPERS
--==========================================================================
local COL = {
	bg = Color3.fromRGB(8, 9, 13),
	panel = Color3.fromRGB(31, 34, 44),
	panelHi = Color3.fromRGB(45, 49, 63),
	stroke = Color3.fromRGB(78, 86, 108),
	text = Color3.fromRGB(240, 242, 247),
	muted = Color3.fromRGB(150, 158, 178),
	accent = Color3.fromRGB(255, 172, 88),
	accent2 = Color3.fromRGB(124, 170, 255),
	accentDark = Color3.fromRGB(26, 17, 8),
	danger = Color3.fromRGB(255, 110, 122),
	dangerBg = Color3.fromRGB(42, 24, 30),
	dangerBgHi = Color3.fromRGB(60, 31, 40),
	glassTop = Color3.fromRGB(26, 29, 40),
	glassBot = Color3.fromRGB(12, 14, 20),
	switchOff = Color3.fromRGB(58, 63, 80),
}

local State = {
	panelWanted = true,
	collapsed = false,
	tab = "camara",
	cleanMode = false,

	-- Cámara / personaje
	freecam = false,
	lowcam = false,
	fly = false,
	flySpeed = 60,
	fov = CONFIG.DEFAULTS.fov,
	fovDefault = CONFIG.DEFAULTS.fov,
	fovTarget = CONFIG.DEFAULTS.fov,
	roll = 0,
	handheld = false,
	handheldStrength = 1.0,
	dof = false,
	dofManual = false,
	dofFocusDist = 30,
	keyframes = {},
	pathPlaying = false,
	orbit = false,
	orbitSpeed = CONFIG.DEFAULTS.orbitSpeed,
	dolly = false,
	lockOn = false,
	lockIndex = 0,
	lockTarget = nil,
	lockAnchor = nil,

	-- Shaders / iluminación
	shader = "off",
	quality = CONFIG.DEFAULTS.quality,
	lockOverride = false,
	themeVignette = nil,
	manual = { exposure = 0, saturation = 0, contrast = 0, rays = 0, fog = 0, particles = 1 },

	-- Tiempo / clima
	timePreset = "original",
	shaderTimePreset = nil,
	shaderTimeRestore = nil,
	timelapse = false,
	timelapseSpeed = CONFIG.DEFAULTS.timelapseSpeed,
	paused = false,

	-- Cine
	aspect = "16:9",
	guides = false,
	centerDot = false,
	grain = false,
	vignette = { enabled = false, color = Color3.fromRGB(0, 0, 0), opacity = 0.45, softness = 0.55 },
}

-- Fonts: BuilderSans si existe, si no Gotham (seguro en cualquier versión)
local function pickFont(candidates, fallback)
	for _, name in ipairs(candidates) do
		local ok, f = pcall(function()
			return Enum.Font[name]
		end)
		if ok and f ~= nil then
			return f
		end
	end
	return fallback or Enum.Font.Gotham
end
local FONT = {
	display = pickFont({ "BuilderSansBold", "GothamBold" }, Enum.Font.GothamBold),
	heading = pickFont({ "BuilderSansSemiBold", "BuilderSansMedium", "GothamMedium" }, Enum.Font.GothamMedium),
	body = pickFont({ "BuilderSans", "Gotham" }, Enum.Font.Gotham),
	bold = pickFont({ "BuilderSansBold", "GothamBold" }, Enum.Font.GothamBold),
}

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

-- UIGradient sobre un objeto con BackgroundColor3 blanco para mostrar el color puro
local function addGradient(parent, c0, c1, rotation)
	return new("UIGradient", {
		Color = ColorSequence.new(c0 or COL.accent, c1 or COL.accent2),
		Rotation = rotation or 0,
		Parent = parent,
	})
end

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

local function safeGet(inst, prop, default)
	if not inst then
		return default
	end
	local ok, value = pcall(function()
		return inst[prop]
	end)
	if ok and value ~= nil then
		return value
	end
	return default
end

-- Filtro de raycasts compartido (se excluye el personaje y la niebla propia)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = {}

local function approxEqual(a, b, eps)
	if type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) <= (eps or 0.001)
	end
	return a == b
end

local function sameColor(a, b, eps)
	if a == nil or b == nil then
		return a == b
	end
	return approxEqual(a.R, b.R, eps or 0.002) and approxEqual(a.G, b.G, eps or 0.002) and approxEqual(a.B, b.B, eps or 0.002)
end

-- Lista de conexiones para la descarga segura (cleanup)
local connections = {}
local function track(conn)
	if conn then
		table.insert(connections, conn)
	end
	return conn
end

--==========================================================================
-- 3. VALORES ORIGINALES DEL JUEGO (snapshot / backup)
--==========================================================================
local hasLightingStyle = false
do
	local ok, value = pcall(function()
		return Lighting.LightingStyle
	end)
	hasLightingStyle = ok and value ~= nil
end

local function readLightingBaseline()
	local snap = {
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
		snap.LightingStyle = Lighting.LightingStyle
	end
	return snap
end

local lightingOriginal = readLightingBaseline()

local savedFov = CONFIG.DEFAULTS.fov
do
	local cam = Workspace.CurrentCamera
	if cam then
		savedFov = cam.FieldOfView
	end
end
State.fov = savedFov
State.fovDefault = savedFov
State.fovTarget = savedFov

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
local cloudsOriginal = nil
local skyOriginal = nil
do
	local found = Lighting:FindFirstChildOfClass("Atmosphere")
	if found and found.Name:sub(1, #FX_PREFIX) ~= FX_PREFIX then
		gameAtmosphere = found
		atmosphereOriginal = snapshotAtmosphere(found)
	end
end

-- Terreno / nubes / cielo del juego (se leen de forma segura)
local function findTerrain()
	local ok, terrain = pcall(function()
		return Workspace:FindFirstChildOfClass("Terrain")
	end)
	if ok and terrain then
		return terrain
	end
	return Workspace.Terrain
end
local terrainRef = findTerrain()

local function getClouds()
	if not terrainRef then
		return nil
	end
	local ok, clouds = pcall(function()
		return terrainRef.Clouds
	end)
	if ok and clouds ~= nil then
		return clouds
	end
	return nil
end

local function findGameSky()
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch.ClassName == "Sky" and ch.Name:sub(1, #FX_PREFIX) ~= FX_PREFIX then
			return ch
		end
	end
	return nil
end

local function snapshotClouds(clouds)
	if not clouds then
		return nil
	end
	local snap = {}
	for _, prop in ipairs({ "Cover", "Density", "Color", "Offset" }) do
		local ok, value = pcall(function()
			return clouds[prop]
		end)
		if ok and value ~= nil then
			snap[prop] = value
		end
	end
	return snap
end

local function snapshotSky(sky)
	if not sky then
		return nil
	end
	local snap = {}
	for _, prop in ipairs({ "SunAngularSize", "MoonAngularSize" }) do
		local ok, value = pcall(function()
			return sky[prop]
		end)
		if ok and value ~= nil then
			snap[prop] = value
		end
	end
	return snap
end

do
	local clouds = getClouds()
	cloudsOriginal = snapshotClouds(clouds)
	skyOriginal = snapshotSky(findGameSky())
end

--==========================================================================
-- 4. DECLARACIONES ANTICIPADAS
--==========================================================================
local refreshUI
local refreshPanel
local updateHint
local updateOverlay
local updateAspect
local updateGuides
local updateVignettes
local refreshCursor
local panelGui
local sliders = {}
local setShaderProfile
local restoreOriginal
local setTimePreset
local setCleanMode
local toggleCleanMode
local resetAll
local shutdown
local enterFreecam, exitFreecam, toggleFreecam
local enterLowcam, exitLowcam, toggleLowcam
local toggleFly, exitFly
local setDOF
local enterOrbit, exitOrbit
local cycleLockOn
local saveKeyframe, clearKeyframes, playPath, stopPath, togglePath
local resetCameraView
local cycleQuality, cycleShader, cycleAspect
local togglePause
local refreshWeather


--==========================================================================
-- 5. SHADERS REALISTAS: CALIDAD, TEMAS Y SNAPSHOT DEL JUEGO
--==========================================================================
local syncWeatherFromProfile
local applyThemeVignette

local POST_EFFECT_CLASSES = {
	BloomEffect = true,
	SunRaysEffect = true,
	ColorCorrectionEffect = true,
	DepthOfFieldEffect = true,
}

-- Campos de Lighting que gestionan los shaders (se restauran desde la foto base)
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

-- Niveles de calidad. Cada uno define:
--   neutral : perfil del shader neutro (Bajo/Medio/Alto/Ultra)
--   bloomMul / raysMul / atmoMul / particleMul / cloudMul / dofMul : cómo escala
--   los presets temáticos (armonía tema + calidad)
--   dof : desenfoque lejano sutil automático (solo Alto y Ultra)
-- Reglas anti-neón: Bloom.Threshold 1.25–2.0, Intensity 0.10–0.30, saturación sin subir.
local QUALITY = {
	low = {
		key = "low", label = "Bajo", order = 1,
		bloomMul = 0.85, raysMul = 0.0, atmoMul = 0.65, particleMul = 0.35, cloudMul = 0.0, dofMul = 0.55,
		neutral = {
			natural = true,
			bloom = { Intensity = 0.10, Size = 14, Threshold = 1.85 },
			cc = { Contrast = 0.02, Saturation = 0.00, TintColor = Color3.fromRGB(255, 252, 248) },
			lighting = { brightness = 0.00, exposure = 0.00, diffuse = 0.30, specular = 0.45, shadows = true, softness = 0.22 },
		},
	},
	mid = {
		key = "mid", label = "Medio", order = 2,
		bloomMul = 0.90, raysMul = 0.55, atmoMul = 0.80, particleMul = 0.60, cloudMul = 0.70, dofMul = 0.75,
		neutral = {
			natural = true,
			bloom = { Intensity = 0.12, Size = 18, Threshold = 1.65 },
			rays = { Intensity = 0.025, Spread = 0.75 },
			atmosphere = { Density = 0.10, Offset = 0.05, Color = Color3.fromRGB(200, 214, 232), Decay = Color3.fromRGB(110, 118, 134), Glare = 0.02, Haze = 0.65 },
			cc = { Contrast = 0.05, Saturation = -0.01, TintColor = Color3.fromRGB(255, 251, 246) },
			lighting = { brightness = 0.01, exposure = 0.00, diffuse = 0.55, specular = 0.70, shadows = true, softness = 0.19 },
			clouds = { Cover = 0.45, Density = 0.45 },
		},
	},
	high = {
		key = "high", label = "Alto", order = 3,
		bloomMul = 0.95, raysMul = 0.80, atmoMul = 0.90, particleMul = 0.80, cloudMul = 0.90, dofMul = 1.0,
		neutral = {
			natural = true,
			bloom = { Intensity = 0.15, Size = 22, Threshold = 1.50 },
			rays = { Intensity = 0.045, Spread = 0.85 },
			atmosphere = { Density = 0.14, Offset = 0.05, Color = Color3.fromRGB(198, 212, 232), Decay = Color3.fromRGB(100, 108, 126), Glare = 0.03, Haze = 0.95 },
			cc = { Contrast = 0.07, Saturation = -0.01, TintColor = Color3.fromRGB(254, 250, 246) },
			lighting = { brightness = 0.02, exposure = 0.01, diffuse = 0.80, specular = 0.90, shadows = true, softness = 0.16 },
			clouds = { Cover = 0.60, Density = 0.55 },
			dof = { FarIntensity = 0.10, InFocusRadius = 30, NearIntensity = 0.02 },
		},
	},
	ultra = {
		key = "ultra", label = "Ultra", order = 4,
		bloomMul = 1.0, raysMul = 1.0, atmoMul = 1.0, particleMul = 1.0, cloudMul = 1.0, dofMul = 1.15,
		neutral = {
			natural = true,
			bloom = { Intensity = 0.19, Size = 26, Threshold = 1.35 },
			rays = { Intensity = 0.07, Spread = 0.95 },
			atmosphere = { Density = 0.18, Offset = 0.06, Color = Color3.fromRGB(196, 212, 234), Decay = Color3.fromRGB(94, 102, 122), Glare = 0.04, Haze = 1.25 },
			cc = { Contrast = 0.10, Saturation = -0.02, TintColor = Color3.fromRGB(253, 249, 243) },
			lighting = { brightness = 0.03, exposure = 0.02, diffuse = 1.00, specular = 1.00, shadows = true, softness = 0.14 },
			clouds = { Cover = 0.75, Density = 0.70 },
			dof = { FarIntensity = 0.14, InFocusRadius = 36, NearIntensity = 0.03 },
		},
	},
}

-- Presets atmosféricos (se escalan con el nivel de calidad activo).
--   timeKey   : hora del día que impone el tema (se restaura al salir)
--   weather   : kind = "snow" | "fog" | "petals" + intensidad base
--   vignette  : viñeta propia del tema (color, opacidad, suavidad)
--   clouds    : nubes del terreno (Cover / Density / Color)
--   sky       : tamaño angular del sol en el Sky existente (si lo hay)
local THEMES = {
	dorada = {
		key = "dorada", label = "Primavera Dorada", short = "Dorada", order = 5,
		accent = Color3.fromRGB(255, 178, 96),
		timeKey = "atardecer",
		bloom = { Intensity = 0.16, Size = 24, Threshold = 1.45 },
		rays = { Intensity = 0.34, Spread = 1.0 },
		atmosphere = { Density = 0.24, Offset = 0.08, Color = Color3.fromRGB(255, 209, 168), Decay = Color3.fromRGB(150, 116, 138), Glare = 0.24, Haze = 1.65 },
		cc = { Contrast = 0.06, Saturation = 0.04, TintColor = Color3.fromRGB(255, 244, 232) },
		ambient = {
			Ambient = Color3.fromRGB(72, 62, 76),
			OutdoorAmbient = Color3.fromRGB(128, 106, 110),
			ColorShift_Top = Color3.fromRGB(188, 142, 108),
			ColorShift_Bottom = Color3.fromRGB(84, 92, 128), -- sombras frías (contraste complementario)
		},
		lighting = { brightness = 0.01, exposure = 0.00, diffuse = 0.82, specular = 0.85, shadows = true, softness = 0.20 },
		clouds = { Cover = 0.45, Density = 0.50, Color = Color3.fromRGB(255, 224, 196) },
		sky = { SunAngularSize = 13 },
		vignette = { Color = Color3.fromRGB(255, 186, 120), Opacity = 0.14, Softness = 0.55 },
	},
	invierno = {
		key = "invierno", label = "Invierno Gélido", short = "Invierno", order = 6,
		accent = Color3.fromRGB(160, 212, 255),
		timeKey = "manana",
		bloom = { Intensity = 0.11, Size = 20, Threshold = 1.65 },
		rays = { Intensity = 0.04, Spread = 0.8 },
		atmosphere = { Density = 0.28, Offset = 0.06, Color = Color3.fromRGB(214, 228, 244), Decay = Color3.fromRGB(150, 170, 196), Glare = 0.03, Haze = 1.8 },
		cc = { Contrast = 0.04, Saturation = -0.06, TintColor = Color3.fromRGB(238, 245, 255) },
		ambient = {
			Ambient = Color3.fromRGB(112, 126, 146),
			OutdoorAmbient = Color3.fromRGB(160, 174, 196),
			ColorShift_Top = Color3.fromRGB(198, 214, 236),
			ColorShift_Bottom = Color3.fromRGB(162, 178, 204),
		},
		lighting = { brightness = 0.02, exposure = 0.01, diffuse = 0.85, specular = 0.55, shadows = true, softness = 0.34 },
		clouds = { Cover = 0.88, Density = 0.80, Color = Color3.fromRGB(226, 234, 244) },
		sky = { SunAngularSize = 10 },
		vignette = { Color = Color3.fromRGB(176, 212, 255), Opacity = 0.18, Softness = 0.72 },
		weather = { kind = "snow", intensity = 1.0 },
	},
	terror = {
		key = "terror", label = "Terrorífico", short = "Terror", order = 7,
		accent = Color3.fromRGB(140, 200, 178),
		timeKey = "noche",
		bloom = { Intensity = 0.10, Size = 18, Threshold = 1.75 },
		atmosphere = { Density = 0.36, Offset = 0.12, Color = Color3.fromRGB(126, 142, 138), Decay = Color3.fromRGB(48, 58, 60), Glare = 0.0, Haze = 2.2 },
		cc = { Contrast = 0.10, Saturation = -0.25, TintColor = Color3.fromRGB(228, 238, 236) },
		ambient = {
			Ambient = Color3.fromRGB(58, 68, 66),
			OutdoorAmbient = Color3.fromRGB(86, 100, 102),
			ColorShift_Top = Color3.fromRGB(120, 140, 150),
			ColorShift_Bottom = Color3.fromRGB(36, 46, 50),
		},
		lighting = { brightness = 0.04, exposure = 0.12, diffuse = 0.60, specular = 0.35, shadows = true, softness = 0.18 },
		clouds = { Cover = 0.80, Density = 0.85, Color = Color3.fromRGB(78, 90, 94) },
		vignette = { Color = Color3.fromRGB(4, 8, 8), Opacity = 0.50, Softness = 0.62 },
		weather = { kind = "fog", intensity = 1.0 },
	},
	sakura = {
		key = "sakura", label = "Primavera Rosada", short = "Sakura", order = 8,
		accent = Color3.fromRGB(255, 158, 200),
		timeKey = "manana",
		bloom = { Intensity = 0.12, Size = 22, Threshold = 1.55 },
		rays = { Intensity = 0.09, Spread = 0.9 },
		atmosphere = { Density = 0.18, Offset = 0.06, Color = Color3.fromRGB(252, 224, 232), Decay = Color3.fromRGB(216, 178, 198), Glare = 0.08, Haze = 1.15 },
		cc = { Contrast = 0.03, Saturation = 0.03, TintColor = Color3.fromRGB(255, 245, 248) },
		ambient = {
			Ambient = Color3.fromRGB(126, 114, 124),
			OutdoorAmbient = Color3.fromRGB(198, 174, 186),
			ColorShift_Top = Color3.fromRGB(244, 210, 222),
			ColorShift_Bottom = Color3.fromRGB(226, 196, 208),
		},
		lighting = { brightness = 0.02, exposure = 0.00, diffuse = 0.78, specular = 0.72, shadows = true, softness = 0.26 },
		clouds = { Cover = 0.40, Density = 0.45, Color = Color3.fromRGB(255, 232, 240) },
		vignette = { Color = Color3.fromRGB(255, 168, 204), Opacity = 0.26, Softness = 0.80 },
		weather = { kind = "petals", intensity = 1.0 },
	},
}

-- Estado de la aplicación actual (se usa también para "Bloquear sobrescritura")
local activeEffects = {}
local applied = { lighting = {}, atmo = nil, atmoTarget = nil, atmoIsOwn = false, clouds = nil, cloudsTarget = nil, sky = nil, skyTarget = nil, managed = {}, dof = false }
local appliedManual = { exposure = 0, fog = 0, fogGameAtmo = false }
local gameConflict = {} -- [instancia efecto del juego] = { enabled = bool }
local dofEffect = nil
local dofFocus = nil

local function findGameAtmosphere()
	if gameAtmosphere and gameAtmosphere.Parent == Lighting then
		return gameAtmosphere
	end
	if gameAtmosphere and gameAtmosphere.Parent == nil then
		gameAtmosphere = nil
		atmosphereOriginal = nil
	end
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch.ClassName == "Atmosphere" and ch.Name:sub(1, #FX_PREFIX) ~= FX_PREFIX then
			gameAtmosphere = ch
			return ch
		end
	end
	return nil
end

local function isOwnName(ch)
	return ch.Name:sub(1, #FX_PREFIX) == FX_PREFIX
end

local function createEffect(className, name, props)
	local e = Instance.new(className)
	e.Name = FX_PREFIX .. name
	if props then
		for k, v in pairs(props) do
			safeSet(e, k, v)
		end
	end
	e.Parent = Lighting
	activeEffects[e] = true
	applied.managed[className] = true
	return e
end

-- Quita TODOS los efectos propios (incluido el DOF recreable). Desactiva, desemparenta
-- y destruye para que dejen de renderizar de inmediato.
local function destroyOwnEffects()
	for _, ch in ipairs(Lighting:GetChildren()) do
		if isOwnName(ch) then
			safeSet(ch, "Enabled", false)
			ch.Parent = nil
			ch:Destroy()
		end
	end
	table.clear(activeEffects)
	dofEffect = nil
end

-- Barrido de restos: elimina cualquier VTX_ que no pertenezca a la aplicación actual
local function purgeStaleEffects()
	for _, ch in ipairs(Lighting:GetChildren()) do
		if isOwnName(ch) and activeEffects[ch] ~= true then
			safeSet(ch, "Enabled", false)
			ch.Parent = nil
			ch:Destroy()
		end
	end
	for _, ch in ipairs(Lighting:GetChildren()) do
		if POST_EFFECT_CLASSES[ch.ClassName] and not isOwnName(ch) then
			if applied.managed[ch.ClassName] then
				if gameConflict[ch] == nil then
					gameConflict[ch] = { enabled = ch.Enabled }
				end
				if ch.Enabled ~= false then
					safeSet(ch, "Enabled", false)
				end
			end
		end
	end
end

-- Política de conflictos: desactiva temporalmente los post-efectos del juego del
-- mismo tipo que los nuestros mientras el shader está activo, y los restaura intactos.
local function applyGameConflictPolicy(managed)
	for inst, rec in pairs(gameConflict) do
		if inst.Parent == nil or not managed[inst.ClassName] then
			if inst.Parent ~= nil then
				safeSet(inst, "Enabled", rec.enabled)
			end
			gameConflict[inst] = nil
		end
	end
	for _, ch in ipairs(Lighting:GetChildren()) do
		if POST_EFFECT_CLASSES[ch.ClassName] and not isOwnName(ch) and managed[ch.ClassName] then
			if gameConflict[ch] == nil then
				gameConflict[ch] = { enabled = ch.Enabled ~= false }
			end
			if ch.Enabled ~= false then
				safeSet(ch, "Enabled", false)
			end
		end
	end
end

-- Refresca la foto base (solo debe llamarse SIN shader activo). Compensa los ajustes
-- manuales que estén aplicados sobre Lighting mientras State.shader == "off".
local function captureBaseline()
	local fresh = readLightingBaseline()
	fresh.ExposureCompensation = fresh.ExposureCompensation - (appliedManual.exposure or 0)
	for k, v in pairs(fresh) do
		lightingOriginal[k] = v
	end
	local atmo = findGameAtmosphere()
	if atmo then
		local snap = snapshotAtmosphere(atmo)
		if appliedManual.fogGameAtmo and appliedManual.fog ~= 0 then
			snap.Density = math.max(0, (snap.Density or 0) - appliedManual.fog)
		end
		atmosphereOriginal = snap
	else
		atmosphereOriginal = nil
	end
	cloudsOriginal = snapshotClouds(getClouds()) or cloudsOriginal
	local sky = findGameSky()
	if sky then
		skyOriginal = snapshotSky(sky)
	end
	-- Conserva el estado original de los efectos del juego que ya tuviéramos desactivados
	for inst in pairs(gameConflict) do
		if inst.Parent == nil then
			gameConflict[inst] = nil
		end
	end
	for _, ch in ipairs(Lighting:GetChildren()) do
		if POST_EFFECT_CLASSES[ch.ClassName] and not isOwnName(ch) and gameConflict[ch] == nil then
			gameConflict[ch] = { enabled = ch.Enabled ~= false }
		end
	end
end

-- Restaura Lighting, atmósfera del juego, nubes y cielo desde la foto base
local function restoreBaseline()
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
	local clouds = getClouds()
	if clouds and cloudsOriginal then
		for k, v in pairs(cloudsOriginal) do
			safeSet(clouds, k, v)
		end
	end
	local sky = findGameSky()
	if sky and skyOriginal then
		for k, v in pairs(skyOriginal) do
			safeSet(sky, k, v)
		end
	end
end

--==========================================================================
-- 6. HORA DEL DÍA Y TIMELAPSE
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

function setTimePreset(name, fromShader, skipUI)
	local target = TIME_PRESETS[name]
	if target == nil then
		name = "original"
		target = false
	end
	if not fromShader then
		-- Elegir hora a mano hace que el shader deje de controlarla
		State.shaderTimePreset = nil
		State.shaderTimeRestore = nil
		if State.timelapse then
			State.timelapse = false
		end
	end
	State.timePreset = name
	local clockTarget = target or lightingOriginal.ClockTime
	if timeTween then
		pcall(function()
			timeTween:Cancel()
		end)
		timeTween = nil
	end
	local duration = fromShader and 0.35 or 1.5
	local ok = pcall(function()
		timeTween = TweenService:Create(Lighting, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { ClockTime = clockTarget })
		timeTween:Play()
	end)
	if not ok then
		safeSet(Lighting, "ClockTime", clockTarget)
	end
	if refreshUI and not skipUI then
		refreshUI()
	end
end

local function setClockManual(hours)
	State.shaderTimePreset = nil
	State.shaderTimeRestore = nil
	State.timePreset = "custom"
	if State.timelapse then
		State.timelapse = false
	end
	if timeTween then
		pcall(function()
			timeTween:Cancel()
		end)
		timeTween = nil
	end
	safeSet(Lighting, "ClockTime", math.clamp(hours, 0, 24))
end

local function applyShaderTime(prof, skipUI)
	if State.timelapse then
		-- El timelapse es dueño del reloj: no se pisa la hora actual
		State.shaderTimePreset = nil
		State.shaderTimeRestore = nil
		return
	end
	if prof and prof.timeKey and TIME_PRESETS[prof.timeKey] then
		if State.shaderTimePreset == nil then
			State.shaderTimeRestore = State.timePreset
		end
		State.shaderTimePreset = prof.timeKey
		setTimePreset(prof.timeKey, true, skipUI)
	elseif State.shaderTimePreset then
		local restore = State.shaderTimeRestore or "original"
		State.shaderTimePreset = nil
		State.shaderTimeRestore = nil
		setTimePreset(restore, true, skipUI)
	end
end

--==========================================================================
-- 7. CONSTRUCCIÓN Y APLICACIÓN DEL LOOK (idempotente)
--==========================================================================
local function buildLook(prof, isTheme, Q)
	table.clear(applied.lighting)
	table.clear(applied.managed)
	applied.atmo = nil
	applied.atmoTarget = nil
	applied.atmoIsOwn = false
	applied.clouds = nil
	applied.cloudsTarget = nil
	applied.sky = nil
	applied.skyTarget = nil
	applied.dof = false
	appliedManual.exposure = 0
	appliedManual.fog = 0
	appliedManual.fogGameAtmo = false

	local manual = State.manual
	local function setLight(field, value)
		applied.lighting[field] = value
		safeSet(Lighting, field, value)
	end

	-- ------------------------------------------------------------ Lighting
	if prof then
		local L = prof.lighting or {}
		local base = lightingOriginal
		setLight("Brightness", math.clamp((base.Brightness or 2) + (L.brightness or 0), 0.15, 10))
		setLight("ExposureCompensation", math.clamp((base.ExposureCompensation or 0) + (L.exposure or 0) + manual.exposure, -5, 5))
		if L.diffuse then
			local diffuse = L.diffuse
			if prof.natural then
				diffuse = math.max(base.EnvironmentDiffuseScale or 0, diffuse)
			end
			setLight("EnvironmentDiffuseScale", math.clamp(diffuse, 0, 1))
		end
		if L.specular then
			local specular = L.specular
			if prof.natural then
				specular = math.max(base.EnvironmentSpecularScale or 0, specular)
			end
			setLight("EnvironmentSpecularScale", math.clamp(specular, 0, 1))
		end
		if L.shadows ~= nil then
			setLight("GlobalShadows", L.shadows)
		end
		if L.softness ~= nil then
			setLight("ShadowSoftness", math.clamp(L.softness, 0, 1))
		end
		if L then
			setLight("PrioritizeLightingQuality", true)
			if hasLightingStyle then
				pcall(function()
					Lighting.LightingStyle = Enum.LightingStyle.Realistic
				end)
			end
		end
		if prof.ambient then
			for _, field in ipairs({ "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom" }) do
				if prof.ambient[field] then
					setLight(field, prof.ambient[field])
				end
			end
		end
	else
		-- Apagado: solo se aplican los ajustes manuales del usuario sobre la base
		if manual.exposure ~= 0 then
			setLight("ExposureCompensation", math.clamp((lightingOriginal.ExposureCompensation or 0) + manual.exposure, -5, 5))
			appliedManual.exposure = manual.exposure
		end
	end

	-- --------------------------------------------------- ColorCorrection
	local ccContrast = manual.contrast
	local ccSat = manual.saturation
	local ccTint = Color3.fromRGB(255, 255, 255)
	local ccBrightness = 0
	local hasCC = false
	if prof and prof.cc then
		hasCC = true
		ccContrast += prof.cc.Contrast or 0
		ccSat += prof.cc.Saturation or 0
		ccTint = prof.cc.TintColor or ccTint
		ccBrightness = prof.cc.Brightness or 0
	elseif manual.contrast ~= 0 or manual.saturation ~= 0 then
		hasCC = true
	end
	if hasCC then
		createEffect("ColorCorrectionEffect", "ColorCorrection", {
			Brightness = math.clamp(ccBrightness, -0.1, 0.1),
			Contrast = math.clamp(ccContrast, -1, 1),
			Saturation = math.clamp(ccSat, -1, 1),
			TintColor = ccTint,
		})
	end

	-- ------------------------------------------------------------- Bloom
	-- Umbral SIEMPRE entre 1.25 y 2.0: los blancos (luminancia <= 1) no florecen.
	if prof and prof.bloom then
		local mul = isTheme and Q.bloomMul or 1
		createEffect("BloomEffect", "Bloom", {
			Intensity = math.clamp((prof.bloom.Intensity or 0.12) * mul, 0.10, 0.30),
			Size = math.clamp(prof.bloom.Size or 22, 8, 40),
			Threshold = math.clamp(prof.bloom.Threshold or 1.5, 1.25, 2.0),
		})
	end

	-- ---------------------------------------------------------- SunRays
	local raysBase, raysSpread = 0, 0.9
	if prof and prof.rays then
		local mul = isTheme and Q.raysMul or 1
		raysBase = (prof.rays.Intensity or 0) * mul
		raysSpread = prof.rays.Spread or 0.9
	end
	local raysTotal = raysBase + manual.rays
	if raysTotal > 0.001 then
		createEffect("SunRaysEffect", "SunRays", {
			Intensity = math.clamp(raysTotal, 0, 1),
			Spread = math.clamp(raysSpread, 0, 1),
		})
	end

	-- --------------------------------------------------------- Atmosphere
	local atmo = findGameAtmosphere()
	local atmoSpec = prof and prof.atmosphere or nil
	if atmoSpec then
		if atmo then
			local props = {}
			if prof.natural then
				-- Neutros: respetan la paleta del juego y solo refuerzan si aportan más
				if atmoSpec.Density then
					props.Density = math.max(atmo.Density or 0, atmoSpec.Density)
				end
				if atmoSpec.Haze then
					props.Haze = math.max(atmo.Haze or 0, atmoSpec.Haze)
				end
				if atmoSpec.Glare then
					props.Glare = math.max(atmo.Glare or 0, atmoSpec.Glare)
				end
			else
				props.Density = math.clamp((atmoSpec.Density or 0.2) * Q.atmoMul, 0, 1)
				props.Offset = atmoSpec.Offset
				props.Color = atmoSpec.Color
				props.Decay = atmoSpec.Decay
				props.Glare = math.clamp((atmoSpec.Glare or 0) * Q.atmoMul, 0, 1)
				props.Haze = math.clamp((atmoSpec.Haze or 0) * Q.atmoMul, 0, 10)
			end
			if manual.fog ~= 0 then
				props.Density = math.clamp((props.Density or atmo.Density or 0) + manual.fog, 0, 1)
			elseif prof.natural and props.Density == nil and manual.fog == 0 then
				-- sin cambios de densidad
			end
			for k, v in pairs(props) do
				if v ~= nil then
					safeSet(atmo, k, v)
				end
			end
			applied.atmo = props
			applied.atmoTarget = atmo
			if manual.fog ~= 0 and not prof.natural then
				appliedManual.fog = manual.fog
				appliedManual.fogGameAtmo = true
			elseif manual.fog ~= 0 and prof.natural then
				appliedManual.fog = manual.fog
				appliedManual.fogGameAtmo = true
			end
		else
			local props = {}
			if prof.natural then
				props = {
					Density = atmoSpec.Density,
					Offset = atmoSpec.Offset,
					Color = atmoSpec.Color,
					Decay = atmoSpec.Decay,
					Glare = atmoSpec.Glare,
					Haze = atmoSpec.Haze,
				}
			else
				props = {
					Density = math.clamp((atmoSpec.Density or 0.2) * Q.atmoMul, 0, 1),
					Offset = atmoSpec.Offset,
					Color = atmoSpec.Color,
					Decay = atmoSpec.Decay,
					Glare = math.clamp((atmoSpec.Glare or 0) * Q.atmoMul, 0, 1),
					Haze = math.clamp((atmoSpec.Haze or 0) * Q.atmoMul, 0, 10),
				}
			end
			if manual.fog ~= 0 then
				props.Density = math.clamp((props.Density or 0) + manual.fog, 0, 1)
			end
			local e = createEffect("Atmosphere", "Atmosphere", props)
			applied.atmo = props
			applied.atmoTarget = e
			applied.atmoIsOwn = true
		end
	elseif math.abs(manual.fog) > 0.001 then
		if atmo then
			local density = math.clamp((atmo.Density or 0) + manual.fog, 0, 1)
			safeSet(atmo, "Density", density)
			applied.atmo = { Density = density }
			applied.atmoTarget = atmo
			appliedManual.fog = manual.fog
			appliedManual.fogGameAtmo = true
		elseif manual.fog > 0 then
			local props = {
				Density = math.clamp(manual.fog, 0, 1),
				Offset = 0.05,
				Color = Color3.fromRGB(200, 214, 232),
				Decay = Color3.fromRGB(100, 108, 126),
				Glare = 0.02,
				Haze = 0.6,
			}
			local e = createEffect("Atmosphere", "Atmosphere", props)
			applied.atmo = props
			applied.atmoTarget = e
			applied.atmoIsOwn = true
		end
	end

	-- ------------------------------------------------------------ Nubes
	if prof and prof.clouds then
		local clouds = getClouds()
		if clouds then
			local spec = prof.clouds
			if prof.natural then
				local props = { Cover = spec.Cover, Density = spec.Density }
				if spec.Color then
					props.Color = spec.Color
				end
				for k, v in pairs(props) do
					safeSet(clouds, k, v)
				end
				applied.clouds = props
				applied.cloudsTarget = clouds
			elseif Q.cloudMul > 0 then
				local props = {
					Cover = math.clamp((spec.Cover or 0.5) * Q.cloudMul, 0, 1),
					Density = math.clamp((spec.Density or 0.5) * Q.cloudMul, 0, 1),
				}
				if spec.Color then
					props.Color = spec.Color
				end
				for k, v in pairs(props) do
					safeSet(clouds, k, v)
				end
				applied.clouds = props
				applied.cloudsTarget = clouds
			end
		end
	end

	-- -------------------------------------------------------------- Cielo
	if prof and prof.sky and isTheme then
		local sky = findGameSky()
		if sky then
			local appliedSky = {}
			for k, v in pairs(prof.sky) do
				safeSet(sky, k, v)
				appliedSky[k] = v
			end
			applied.sky = appliedSky
			applied.skyTarget = sky
		end
	end

	-- ---------------------------------------------------- Depth of Field
	local dofProps = nil
	if State.dof then
		local mul = Q.dofMul or 1
		dofProps = {
			FarIntensity = math.clamp(0.35 * mul, 0, 1),
			NearIntensity = math.clamp(0.10 * mul, 0, 1),
			InFocusRadius = 12,
		}
	elseif prof and not isTheme and prof.dof then
		dofProps = prof.dof
	elseif prof and isTheme and prof.autoDOF ~= false and Q.dof then
		dofProps = Q.dof
	end
	if dofProps then
		local focus = State.dofManual and math.clamp(State.dofFocusDist, CONFIG.LIMITS.focusMin, CONFIG.LIMITS.focusMax) or 30
		dofEffect = createEffect("DepthOfFieldEffect", "DOF", {
			FarIntensity = dofProps.FarIntensity,
			NearIntensity = dofProps.NearIntensity,
			InFocusRadius = dofProps.InFocusRadius,
			FocusDistance = focus,
		})
		dofFocus = nil
		applied.dof = true
	else
		applied.dof = false
	end

	applyGameConflictPolicy(applied.managed)
end

function setShaderProfile(name, skipUI)
	if name ~= "off" and not (QUALITY[name] or THEMES[name]) then
		name = "off"
	end
	local wasOff = State.shader == "off"
	local prof, isTheme, qKey = nil, false, State.quality
	if QUALITY[name] then
		prof = QUALITY[name].neutral
		qKey = name
	elseif THEMES[name] then
		prof = THEMES[name]
		isTheme = true
	end
	-- Al salir de "Apagado" se refresca la foto base del juego (con compensación de
	-- ajustes manuales) para respetar lo que el mapa haya cambiado mientras tanto.
	if wasOff then
		captureBaseline()
	end
	State.shader = name
	if QUALITY[name] then
		State.quality = name
	end
	local Q = QUALITY[qKey] or QUALITY.ultra

	-- 1) Fuera todo lo anterior y de vuelta a la foto base: cambiar de shader (o
	--    reaplicar el mismo) es idempotente y nada se acumula.
	destroyOwnEffects()
	restoreBaseline()
	-- 2) Construir el look desde cero
	buildLook(prof, isTheme, Q)
	-- 3) Limpiar restos ajenos (copias viejas, duplicados, destrucciones diferidas)
	purgeStaleEffects()
	if task and task.defer then
		task.defer(purgeStaleEffects)
	end
	-- 4) Hora del tema, clima, viñeta del tema y UI
	applyShaderTime(prof, skipUI)
	if syncWeatherFromProfile then
		syncWeatherFromProfile(prof, isTheme, Q)
	end
	if applyThemeVignette then
		applyThemeVignette(prof and prof.vignette or nil)
	end
	if refreshUI and not skipUI then
		refreshUI()
	end
end

-- Reaplica el look actual (para sliders manuales, DOF, calidad, etc.)
local function refreshLook(skipUI)
	setShaderProfile(State.shader, skipUI)
end

-- Protección opcional: reimpone los valores aplicados si el mapa intenta cambiarlos
local function enforceLock()
	if not State.lockOverride then
		return
	end
	local drifted = false
	for field, value in pairs(applied.lighting) do
		local current = safeGet(Lighting, field, nil)
		if type(value) == "number" then
			if not approxEqual(current, value, 0.0005) then
				drifted = true
			end
		elseif type(value) == "Color3" or (type(value) == "table" and value.R ~= nil) then
			if not sameColor(current, value) then
				drifted = true
			end
		elseif current ~= value then
			drifted = true
		end
	end
	if drifted then
		for field, value in pairs(applied.lighting) do
			safeSet(Lighting, field, value)
		end
	end
	if applied.atmo and applied.atmoTarget and applied.atmoTarget.Parent ~= nil then
		for k, v in pairs(applied.atmo) do
			if v ~= nil then
				safeSet(applied.atmoTarget, k, v)
			end
		end
	end
	if applied.clouds and applied.cloudsTarget and applied.cloudsTarget.Parent ~= nil then
		for k, v in pairs(applied.clouds) do
			safeSet(applied.cloudsTarget, k, v)
		end
	end
	if applied.sky and applied.skyTarget and applied.skyTarget.Parent ~= nil then
		for k, v in pairs(applied.sky) do
			safeSet(applied.skyTarget, k, v)
		end
	end
	purgeStaleEffects()
end


--==========================================================================
-- 8. SISTEMA DE CLIMA EN PARTÍCULAS (nieve, bruma/polvo, pétalos)
--==========================================================================
-- Parte invisible anclada que sigue a CurrentCamera; los ParticleEmitter van
-- dentro y emiten alrededor de la cámara. Texturas: CONFIG.TEXTURES con
-- fallback seguro a texturas integradas del motor (CONFIG.FALLBACK_TEXTURES).
local weather = {
	kind = nil,
	part = nil,
	intensity = 1,
	emitters = {}, -- { { em = ParticleEmitter, baseRate = number }, ... }
}
local applyWeatherPause, clearWeather, applyWeatherRates, updateWeatherRig
do

local function resolveTexture(kind)
	local custom = CONFIG.TEXTURES[kind]
	if type(custom) == "string" and custom ~= "" then
		return custom
	end
	return CONFIG.FALLBACK_TEXTURES[kind] or ""
end

local function seq2(a, b)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, a),
		NumberSequenceKeypoint.new(1, b),
	})
end

local function seqFade(tIn, tMid, tOut, midA, midB)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, tIn),
		NumberSequenceKeypoint.new(0.18, midA or tMid),
		NumberSequenceKeypoint.new(0.78, midB or tMid),
		NumberSequenceKeypoint.new(1, tOut),
	})
end

local function colSeq(c0, c1)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, c0),
		ColorSequenceKeypoint.new(1, c1),
	})
end

function applyWeatherPause()
	local paused = State.paused
	for _, entry in ipairs(weather.emitters) do
		local em = entry.em
		if em and em.Parent then
			-- TimeScale congela las partículas ya existentes; si la versión no lo
			-- soporta se usa Enabled como fallback.
			local ok = safeSet(em, "TimeScale", paused and 0 or 1)
			if ok then
				safeSet(em, "Enabled", true)
			else
				safeSet(em, "Enabled", not paused)
			end
		end
	end
end

function clearWeather()
	for _, entry in ipairs(weather.emitters) do
		if entry.em then
			entry.em:Destroy()
		end
	end
	weather.emitters = {}
	if weather.part then
		weather.part:Destroy()
		weather.part = nil
	end
	weather.kind = nil
end

local function addWeatherEmitter(parent, name, baseRate, props)
	local em = Instance.new("ParticleEmitter")
	em.Name = FX_PREFIX .. name
	em.Rate = baseRate
	em.Enabled = true
	for k, v in pairs(props) do
		safeSet(em, k, v)
	end
	-- Emisión en volumen si la versión lo permite; si no, emite desde la caja igual
	safeSet(em, "Shape", Enum.ParticleEmitterShape.Box)
	safeSet(em, "ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume)
	safeSet(em, "ShapeInOut", Enum.ParticleEmitterShapeInOut.InAndOut)
	em.Parent = parent
	weather.emitters[#weather.emitters + 1] = { em = em, baseRate = baseRate }
	return em
end

local function buildSnow(parent)
	local tex = resolveTexture("Snow")
	local col = colSeq(Color3.fromRGB(250, 252, 255), Color3.fromRGB(226, 238, 255))
	addWeatherEmitter(parent, "SnowCerca", 38, {
		Texture = tex, Color = col,
		Lifetime = NumberRange.new(3.4, 4.8), Speed = NumberRange.new(1.2, 2.8),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(1.5, -6.0, 0.9),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.5, 0.19), NumberSequenceKeypoint.new(1, 0.24) }),
		Transparency = seqFade(0.25, 0.02, 0.85),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
		LightEmission = 0.08, LightInfluence = 0.9, ZOffset = 0.15,
	})
	addWeatherEmitter(parent, "SnowMedio", 56, {
		Texture = tex, Color = col,
		Lifetime = NumberRange.new(4.2, 6.0), Speed = NumberRange.new(0.8, 2.0),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.7, -4.4, 0.4),
		Size = seq2(0.07, 0.13),
		Transparency = seqFade(0.30, 0.06, 0.90),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-45, 45),
		LightEmission = 0.05, LightInfluence = 0.9, ZOffset = 0.0,
	})
	addWeatherEmitter(parent, "SnowLejos", 52, {
		Texture = tex, Color = col,
		Lifetime = NumberRange.new(5.0, 7.0), Speed = NumberRange.new(0.5, 1.6),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(-1.0, -3.3, -0.6),
		Size = seq2(0.05, 0.09),
		Transparency = seqFade(0.35, 0.12, 0.95),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35),
		LightEmission = 0.03, LightInfluence = 0.95, ZOffset = -0.15,
	})
end

local function buildFog(parent)
	local fogTex = resolveTexture("Fog")
	local dustTex = resolveTexture("Snow")
	addWeatherEmitter(parent, "FogDensa", 8, {
		Texture = fogTex,
		Color = colSeq(Color3.fromRGB(158, 170, 168), Color3.fromRGB(122, 138, 138)),
		Lifetime = NumberRange.new(6.0, 9.0), Speed = NumberRange.new(0.35, 0.9),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.25, 0.04, 0.15),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5.5), NumberSequenceKeypoint.new(0.5, 8.0), NumberSequenceKeypoint.new(1, 11.0) }),
		Transparency = seqFade(0.92, 0.86, 1.0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8),
		LightEmission = 0.02, LightInfluence = 1.0, ZOffset = 0.6,
	})
	addWeatherEmitter(parent, "FogBaja", 6, {
		Texture = fogTex,
		Color = colSeq(Color3.fromRGB(140, 152, 152), Color3.fromRGB(112, 128, 128)),
		Lifetime = NumberRange.new(4.5, 7.0), Speed = NumberRange.new(0.25, 0.7),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(-0.2, 0.02, -0.1),
		Size = seq2(3.2, 5.5),
		Transparency = seqFade(0.94, 0.90, 1.0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6),
		LightEmission = 0.02, LightInfluence = 1.0, ZOffset = 0.4,
	})
	addWeatherEmitter(parent, "DustPolvo", 22, {
		Texture = dustTex,
		Color = colSeq(Color3.fromRGB(200, 214, 206), Color3.fromRGB(170, 186, 178)),
		Lifetime = NumberRange.new(5.0, 8.0), Speed = NumberRange.new(0.12, 0.45),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0.08, 0.04, 0.06),
		Size = seq2(0.05, 0.09),
		Transparency = seqFade(0.30, 0.55, 0.95),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
		LightEmission = 0.14, LightInfluence = 0.85, ZOffset = 0.2,
	})
end

local function buildPetals(parent)
	local tex = resolveTexture("Petal")
	addWeatherEmitter(parent, "PetalsCerca", 12, {
		Texture = tex,
		Color = colSeq(Color3.fromRGB(255, 184, 206), Color3.fromRGB(255, 214, 226)),
		Lifetime = NumberRange.new(4.5, 6.5), Speed = NumberRange.new(1.1, 2.4),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(2.0, -1.35, 0.9),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.5, 0.30), NumberSequenceKeypoint.new(1, 0.26) }),
		Transparency = seqFade(0.20, 0.0, 0.85),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-140, 140),
		Squash = seq2(0.62, 0.62),
		LightEmission = 0.06, LightInfluence = 0.85, ZOffset = 0.25,
	})
	addWeatherEmitter(parent, "PetalsLejos", 22, {
		Texture = tex,
		Color = colSeq(Color3.fromRGB(255, 170, 198), Color3.fromRGB(255, 204, 218)),
		Lifetime = NumberRange.new(6.0, 9.0), Speed = NumberRange.new(0.6, 1.8),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(1.2, -0.95, 0.5),
		Size = seq2(0.12, 0.20),
		Transparency = seqFade(0.35, 0.08, 0.95),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
		Squash = seq2(0.66, 0.66),
		LightEmission = 0.04, LightInfluence = 0.9, ZOffset = 0.05,
	})
	addWeatherEmitter(parent, "PetalsDanza", 8, {
		Texture = tex,
		Color = colSeq(Color3.fromRGB(255, 196, 214), Color3.fromRGB(255, 228, 236)),
		Lifetime = NumberRange.new(4.0, 6.0), Speed = NumberRange.new(0.9, 2.0),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(-1.6, -1.1, 1.3),
		Size = seq2(0.16, 0.26),
		Transparency = seqFade(0.25, 0.02, 0.90),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-170, 170),
		Squash = seq2(0.58, 0.58),
		LightEmission = 0.05, LightInfluence = 0.88, ZOffset = 0.35,
	})
end

local WEATHER_BUILDERS = { snow = buildSnow, fog = buildFog, petals = buildPetals }

local function ensureWeatherPart()
	if weather.part and weather.part.Parent then
		return weather.part
	end
	local p = Instance.new("Part")
	p.Name = FX_PREFIX .. "WeatherRig"
	p.Anchored = true
	p.CanCollide = false
	p.Transparency = 1
	p.Size = Vector3.new(56, 34, 56)
	safeSet(p, "CanQuery", false)
	safeSet(p, "CanTouch", false)
	safeSet(p, "CastShadow", false)
	safeSet(p, "Massless", true)
	local cam = Workspace.CurrentCamera
	if cam then
		p.CFrame = cam.CFrame
	end
	p.Parent = Workspace
	weather.part = p
	return p
end

-- Aplica tasas según calidad × intensidad manual × intensidad del tema y la pausa
function applyWeatherRates()
	local mul = math.clamp(State.manual.particles or 1, 0, CONFIG.LIMITS.particlesMax)
	local q = QUALITY[State.quality] or QUALITY.ultra
	mul *= (q.particleMul or 1) * (weather.intensity or 1)
	for _, entry in ipairs(weather.emitters) do
		local em = entry.em
		if em and em.Parent then
			safeSet(em, "Rate", math.clamp(entry.baseRate * mul, 0, 2000))
		end
	end
	applyWeatherPause()
end

function syncWeatherFromProfile(prof, isTheme, Q)
	local spec = (prof and prof.weather and isTheme) and prof.weather or nil
	if not spec or not spec.kind then
		clearWeather()
		return
	end
	local kind = spec.kind
	local builder = WEATHER_BUILDERS[kind]
	if not builder then
		clearWeather()
		return
	end
	if weather.kind ~= kind or not weather.part or not weather.part.Parent then
		clearWeather()
		local part = ensureWeatherPart()
		weather.kind = kind
		weather.intensity = spec.intensity or 1
		builder(part)
	else
		weather.intensity = spec.intensity or 1
	end
	applyWeatherRates()
end

-- Se llama cada frame para que la caja de emisión siga a la cámara
function updateWeatherRig(cam)
	if weather.part and weather.part.Parent and cam then
		weather.part.CFrame = cam.CFrame
	end
end

end -- fin del bloque privado de clima

--==========================================================================
-- 9. VIÑETA DE TEMA (se pinta en el overlay)
--==========================================================================
function applyThemeVignette(vig)
	if vig then
		State.themeVignette = {
			enabled = true,
			color = vig.Color or Color3.fromRGB(0, 0, 0),
			opacity = vig.Opacity or 0.2,
			softness = vig.Softness or 0.6,
		}
	else
		State.themeVignette = nil
	end
	if updateVignettes then
		updateVignettes()
	end
end


--==========================================================================
-- 10. OVERLAY CINEMATOGRÁFICO (viñetas, aspecto, guías y grano)
--==========================================================================
local overlayGui
local viewportSize, tweenObject, updateGrain
do
overlayGui = new("ScreenGui", {
	Name = FX_PREFIX .. "OverlayGui",
	Enabled = true,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 50,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

function viewportSize()
	local cam = Workspace.CurrentCamera
	if cam and cam.ViewportSize then
		return cam.ViewportSize
	end
	return Vector2.new(1280, 720)
end

-- ---------------------------------------------------------- Viñetas (capas)
local function makeVignetteLayer()
	local layer = {}
	local function mk(props, rot)
		local f = new("Frame", props)
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 0
		f.BorderSizePixel = 0
		f.Active = false
		f.Visible = false
		f.ZIndex = 10
		local g = new("UIGradient", {
			Rotation = rot,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = f,
		})
		return f, g
	end
	layer.top, layer.gTop = mk({ Name = "VigTop", Size = UDim2.new(1, 0, 0.28, 0), Position = UDim2.new(0, 0, 0, 0), Parent = overlayGui }, 90)
	layer.bot, layer.gBot = mk({ Name = "VigBot", Size = UDim2.new(1, 0, 0.28, 0), Position = UDim2.new(0, 0, 1, 0), AnchorPoint = Vector2.new(0, 1), Parent = overlayGui }, 270)
	layer.left, layer.gLeft = mk({ Name = "VigLeft", Size = UDim2.new(0.28, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0), Parent = overlayGui }, 0)
	layer.right, layer.gRight = mk({ Name = "VigRight", Size = UDim2.new(0.28, 0, 1, 0), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = overlayGui }, 180)
	layer.frames = {
		{ frame = layer.top, grad = layer.gTop, axis = "y" },
		{ frame = layer.bot, grad = layer.gBot, axis = "y" },
		{ frame = layer.left, grad = layer.gLeft, axis = "x" },
		{ frame = layer.right, grad = layer.gRight, axis = "x" },
	}
	return layer
end

local themeVigLayer = makeVignetteLayer()
local userVigLayer = makeVignetteLayer()

local function setVigLayer(layer, cfg)
	local on = cfg and cfg.enabled and (cfg.opacity or 0) > 0.001
	if not on then
		for _, item in ipairs(layer.frames) do
			item.frame.Visible = false
		end
		return
	end
	local opacity = math.clamp(cfg.opacity, 0, 1)
	local softness = math.clamp(cfg.softness or 0.55, 0, 1)
	local depth = 0.10 + 0.42 * softness
	local edgeT = 1 - opacity
	local color = cfg.color or Color3.fromRGB(0, 0, 0)
	for _, item in ipairs(layer.frames) do
		local f = item.frame
		f.Visible = true
		f.BackgroundColor3 = color
		if item.axis == "y" then
			f.Size = UDim2.new(1, 0, depth, 0)
		else
			f.Size = UDim2.new(depth, 0, 1, 0)
		end
		item.grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, edgeT),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

function updateVignettes()
	setVigLayer(themeVigLayer, State.themeVignette)
	setVigLayer(userVigLayer, State.vignette)
end

-- --------------------------------------------------- Barras y área de encuadre
local barTop = new("Frame", { Name = "BarTop", Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 15, Parent = overlayGui })
local barBot = new("Frame", { Name = "BarBot", Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 15, Parent = overlayGui })
local barLeft = new("Frame", { Name = "BarLeft", Size = UDim2.new(0, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 15, Parent = overlayGui })
local barRight = new("Frame", { Name = "BarRight", Size = UDim2.new(0, 0, 1, 0), Position = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 15, Parent = overlayGui })

local guideL = new("Frame", { Name = "GuideLeft", Size = UDim2.new(0, 2, 1, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 18, Visible = false, Parent = overlayGui })
local guideR = new("Frame", { Name = "GuideRight", Size = UDim2.new(0, 2, 1, 0), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 18, Visible = false, Parent = overlayGui })

local contentBox = new("Frame", { Name = "ContentBox", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20, Active = false, Parent = overlayGui })

local function makeGuideLine(name, size, pos, anchor)
	return new("Frame", {
		Name = name, Size = size, Position = pos, AnchorPoint = anchor or Vector2.new(0, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.66, BorderSizePixel = 0,
		ZIndex = 21, Visible = false, Parent = contentBox,
	})
end
local gridV1 = makeGuideLine("GridV1", UDim2.new(0, 1, 1, 0), UDim2.new(1 / 3, 0, 0, 0))
local gridV2 = makeGuideLine("GridV2", UDim2.new(0, 1, 1, 0), UDim2.new(2 / 3, 0, 0, 0))
local gridH1 = makeGuideLine("GridH1", UDim2.new(1, 0, 0, 1), UDim2.new(0, 0, 1 / 3, 0))
local gridH2 = makeGuideLine("GridH2", UDim2.new(1, 0, 0, 1), UDim2.new(0, 0, 2 / 3, 0))
local centerDot = new("Frame", {
	Name = "CenterDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.25,
	BorderSizePixel = 0, ZIndex = 22, Visible = false, Parent = contentBox,
})
addCorner(centerDot, 5)
addStroke(centerDot, Color3.fromRGB(0, 0, 0), 1.5, 0.35)

function tweenObject(inst, info, props)
	local ok = pcall(function()
		local t = TweenService:Create(inst, info, props)
		t:Play()
	end)
	if not ok then
		for k, v in pairs(props) do
			safeSet(inst, k, v)
		end
	end
end

local ASPECT_TWEEN = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function contentRect(spec, W, H)
	local mode = spec.mode
	if mode == "native" then
		return 0, 0, W, H
	end
	local ratio = spec.ratio
	-- Si la pantalla es mǭs ancha que el formato, sobran lados (pilares);
	-- si es mǭs estrecha, sobran arriba y abajo (barras cinematogrǭficas).
	if (W / H) > ratio then
		local cw = H * ratio
		return (W - cw) * 0.5, 0, cw, H
	else
		local ch = W / ratio
		return 0, (H - ch) * 0.5, W, ch
	end
end

function updateAspect()
	local spec = ASPECT_BY_ID[State.aspect] or ASPECT_BY_ID["16:9"]
	local vp = viewportSize()
	local W, H = vp.X, vp.Y
	local x, y, w, h = contentRect(spec, W, H)
	local bottomH = math.max(0, H - (y + h))
	local rightW = math.max(0, W - (x + w))
	local vertical = spec.mode == "vertical"
	local sideTransparency = vertical and 0.48 or 0

	barTop.BackgroundTransparency = 0
	barBot.BackgroundTransparency = 0
	barLeft.BackgroundTransparency = sideTransparency
	barRight.BackgroundTransparency = sideTransparency

	tweenObject(barTop, ASPECT_TWEEN, { Size = UDim2.new(1, 0, 0, y), Position = UDim2.new(0, 0, 0, 0) })
	tweenObject(barBot, ASPECT_TWEEN, { Size = UDim2.new(1, 0, 0, bottomH), Position = UDim2.new(0, 0, 0, y + h) })
	tweenObject(barLeft, ASPECT_TWEEN, { Size = UDim2.new(0, x, 1, 0), Position = UDim2.new(0, 0, 0, 0) })
	tweenObject(barRight, ASPECT_TWEEN, { Size = UDim2.new(0, rightW, 1, 0), Position = UDim2.new(0, x + w, 0, 0) })
	tweenObject(contentBox, ASPECT_TWEEN, { Size = UDim2.new(0, w, 0, h), Position = UDim2.new(0, x, 0, y) })

	local showVerticalGuides = vertical and x > 1
	guideL.Visible = showVerticalGuides
	guideR.Visible = showVerticalGuides
	if showVerticalGuides then
		guideL.Position = UDim2.new(0, x + 1, 0, 0)
		guideR.Position = UDim2.new(0, x + w - 1, 0, 0)
	end
end

function updateGuides()
	local g = State.guides
	gridV1.Visible = g
	gridV2.Visible = g
	gridH1.Visible = g
	gridH2.Visible = g
	centerDot.Visible = State.centerDot
end

-- ------------------------------------------------- Grano fílmico (UI, sutil)
local grainLayer = new("Frame", { Name = "GrainLayer", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Active = false, ZIndex = 30, Visible = false, Parent = overlayGui })
local grainDots = {}
do
	local rng = Random.new(20261227)
	for i = 1, 54 do
		local white = (i % 3 ~= 0)
		local dot = new("Frame", {
			Name = "Dot" .. i,
			Size = UDim2.fromOffset(2, 2),
			Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
			BackgroundColor3 = white and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.9,
			BorderSizePixel = 0,
			ZIndex = 30,
			Parent = grainLayer,
		})
		grainDots[i] = dot
	end
end
local grainRng = Random.new()
local grainAccum = 0

local function randomizeGrain()
	for _, dot in ipairs(grainDots) do
		dot.Position = UDim2.fromScale(grainRng:NextNumber(), grainRng:NextNumber())
		local s = 1 + grainRng:NextInteger(0, 2)
		dot.Size = UDim2.fromOffset(s, s)
		dot.BackgroundTransparency = 0.82 + grainRng:NextNumber() * 0.12
	end
end

function updateGrain(dt)
	if not State.grain then
		return
	end
	grainAccum += dt
	if grainAccum >= 0.085 then
		grainAccum = 0
		randomizeGrain()
	end
end

function updateOverlay()
	updateVignettes()
	updateGuides()
	updateAspect()
	grainLayer.Visible = State.grain
end

local function bindViewportSignals()
	local cam = Workspace.CurrentCamera
	if cam then
		track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			updateAspect()
		end))
	end
end
bindViewportSignals()
track(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	bindViewportSignals()
	updateAspect()
end))

function cycleAspect()
	local idx = 1
	for i, a in ipairs(ASPECTS) do
		if a.id == State.aspect then
			idx = i
			break
		end
	end
	idx = idx % #ASPECTS + 1
	State.aspect = ASPECTS[idx].id
	updateAspect()
	if refreshUI then
		refreshUI()
	end
end

end -- fin del bloque de overlay


--==========================================================================
-- 11. CURSOR, CONTROLES DEL JUGADOR Y BLOQUEO TOTAL EN FREECAM
--==========================================================================
local Cam = {}
do

function refreshCursor()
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

-- ContextActionService con prioridad alta: mientras el freecam esté activo, las
-- teclas de movimiento no llegan a los controles normales ni a scripts del mapa.
local CAS_LOCK_NAME = "VTX_FreecamLock"
local CAS_LOCK_PRIORITY = 3000
local LOCK_KEYS = {
	Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
	Enum.KeyCode.Space, Enum.KeyCode.E, Enum.KeyCode.Q,
	Enum.KeyCode.LeftControl, Enum.KeyCode.LeftShift,
	Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right,
}
local casSinkBound = false

local function bindFreecamSink()
	if casSinkBound then
		return
	end
	casSinkBound = true
	pcall(function()
		ContextActionService:BindActionAtPriority(CAS_LOCK_NAME, function()
			return Enum.ContextActionResult.Sink
		end, false, CAS_LOCK_PRIORITY, table.unpack(LOCK_KEYS))
	end)
end

local function unbindFreecamSink()
	if not casSinkBound then
		return
	end
	casSinkBound = false
	pcall(function()
		ContextActionService:UnbindAction(CAS_LOCK_NAME)
	end)
end

-- Bloqueo del cuerpo: guarda WalkSpeed / JumpPower / JumpHeight / AutoRotate /
-- Anchored, los neutraliza y los restaura intactos al salir.
local lockBody = {
	active = false,
	char = nil,
	hum = nil,
	hrp = nil,
	walkSpeed = nil,
	jumpPower = nil,
	jumpHeight = nil,
	autoRotate = nil,
	anchored = nil,
}

local function lockCharacterBody()
	local char = player.Character
	if lockBody.active then
		if lockBody.char == char then
			return
		end
		-- El personaje reapareció mientras el freecam seguía activo
		lockBody.active = false
		if lockBody.hrp and lockBody.hrp.Parent then
			safeSet(lockBody.hrp, "Anchored", lockBody.anchored == true)
		end
	end
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp) then
		return
	end
	lockBody.active = true
	lockBody.char = char
	lockBody.hum = hum
	lockBody.hrp = hrp
	lockBody.walkSpeed = safeGet(hum, "WalkSpeed", nil)
	lockBody.jumpPower = safeGet(hum, "JumpPower", nil)
	lockBody.jumpHeight = safeGet(hum, "JumpHeight", nil)
	lockBody.autoRotate = safeGet(hum, "AutoRotate", nil)
	lockBody.anchored = safeGet(hrp, "Anchored", false) == true
	safeSet(hum, "WalkSpeed", 0)
	safeSet(hum, "JumpPower", 0)
	safeSet(hum, "JumpHeight", 0)
	safeSet(hum, "AutoRotate", false)
	safeSet(hrp, "Anchored", true)
	if hrp.IsA and hrp:IsA("BasePart") then
		safeSet(hrp, "AssemblyLinearVelocity", Vector3.new(0, 0, 0))
	end
end

local function unlockCharacterBody()
	if not lockBody.active then
		return
	end
	local info = lockBody
	lockBody.active = false
	if info.hum and info.hum.Parent then
		if info.walkSpeed ~= nil then
			safeSet(info.hum, "WalkSpeed", info.walkSpeed)
		else
			safeSet(info.hum, "WalkSpeed", 16)
		end
		if info.jumpPower ~= nil then
			safeSet(info.hum, "JumpPower", info.jumpPower)
		end
		if info.jumpHeight ~= nil then
			safeSet(info.hum, "JumpHeight", info.jumpHeight)
		end
		if info.autoRotate ~= nil then
			safeSet(info.hum, "AutoRotate", info.autoRotate)
		end
	end
	if info.hrp and info.hrp.Parent then
		safeSet(info.hrp, "Anchored", info.anchored == true)
	end
	lockBody.char = nil
	lockBody.hum = nil
	lockBody.hrp = nil
	lockBody.walkSpeed = nil
	lockBody.jumpPower = nil
	lockBody.jumpHeight = nil
	lockBody.autoRotate = nil
	lockBody.anchored = nil
end

--==========================================================================
-- 12. RAYCASTS DE APOYO Y CÁMARA: ESTADO COMPARTIDO
--==========================================================================
local function updateRayFilter(extra)
	local list = {}
	local char = player.Character
	if char then
		list[#list + 1] = char
	end
	local wp = weather.part
	if wp and wp.Parent then
		list[#list + 1] = wp
	end
	if extra then
		for _, v in ipairs(extra) do
			list[#list + 1] = v
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local function groundBelow(pos, maxDist, excludeChar)
	if excludeChar then
		updateRayFilter()
	else
		rayParams.FilterDescendantsInstances = {}
	end
	local hit = Workspace:Raycast(pos, Vector3.new(0, -maxDist, 0), rayParams)
	if hit then
		return hit.Position.Y, hit.Instance
	end
	return nil, nil
end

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
		local char = player.Character
		subject = char and char:FindFirstChildOfClass("Humanoid") or nil
	end
	if subject then
		pcall(function()
			cam.CameraSubject = subject
		end)
	end
end

local freecam = { pos = Vector3.zero, yaw = 0, pitch = 0, vel = Vector3.zero, speed = CONFIG.DEFAULTS.cameraSpeed, lookRot = nil }
local lowcam = { angle = 0, dist = 14, height = 1.15, pos = nil, look = nil }
local orbitState = { center = Vector3.zero, radius = 30, baseRadius = 30, angle = 0, height = 0, t = 0 }

local function handheldCF(cf, strength)
	if not State.handheld then
		return cf
	end
	local t = os.clock()
	local s = (strength or 1) * (State.handheldStrength or 1)
	local ox = math.noise(t * 0.7, 11.3, 0.5) * 0.10 * s
	local oy = math.noise(t * 0.7, 47.9, 2.1) * 0.08 * s
	local oz = math.noise(t * 0.7, 83.1, 7.7) * 0.10 * s
	local rx = math.noise(t * 0.55, 5.5, 9.0) * 0.006 * s
	local ry = math.noise(t * 0.55, 31.0, 3.0) * 0.006 * s
	local rz = math.noise(t * 0.45, 77.0, 1.0) * 0.010 * s
	return cf * CFrame.new(ox, oy, oz) * CFrame.Angles(rx, ry, rz)
end

--==========================================================================
-- 13. LOCK-ON (seguir jugador o modelo)
--==========================================================================
local function getTargetAnchor(inst)
	if not inst then
		return nil
	end
	local okPart, isPart = pcall(function()
		return inst:IsA("BasePart")
	end)
	if okPart and isPart then
		return inst
	end
	if inst.PrimaryPart then
		return inst.PrimaryPart
	end
	local hrp = inst:FindFirstChild("HumanoidRootPart")
	if hrp then
		return hrp
	end
	local head = inst:FindFirstChild("Head")
	if head then
		return head
	end
	local ok, desc = pcall(function()
		return inst:GetDescendants()
	end)
	if ok and desc then
		for _, d in ipairs(desc) do
			local ok2, isBase = pcall(function()
				return d:IsA("BasePart")
			end)
			if ok2 and isBase then
				return d
			end
		end
	end
	return nil
end

local function lockTargetPos()
	if not State.lockOn then
		return nil
	end
	local anchor = State.lockAnchor
	if anchor and anchor.Parent then
		return anchor.Position
	end
	State.lockOn = false
	State.lockTarget = nil
	State.lockAnchor = nil
	State.lockIndex = 0
	return nil
end

local function collectLockCandidates()
	local list, seen = {}, {}
	local function add(inst)
		if inst and not seen[inst] then
			seen[inst] = true
			if getTargetAnchor(inst) then
				list[#list + 1] = inst
			end
		end
	end
	add(player.Character)
	local okP, others = pcall(function()
		return Players:GetPlayers()
	end)
	if okP and others then
		for _, pl in ipairs(others) do
			if pl ~= player then
				add(pl.Character)
			end
		end
	end
	local cam = Workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local extras = {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		local okModel, isModel = pcall(function()
			return d:IsA("Model")
		end)
		if okModel and isModel and not seen[d] then
			local h = d:FindFirstChildOfClass("Humanoid")
			if h and (h.Health or 1) > 0 then
				add(d)
			elseif d.PrimaryPart and (d.PrimaryPart.Position - camPos).Magnitude <= 160 then
				extras[#extras + 1] = { model = d, dist = (d.PrimaryPart.Position - camPos).Magnitude }
			end
		end
	end
	table.sort(extras, function(a, b)
		return a.dist < b.dist
	end)
	for i = 1, math.min(#extras, 10) do
		add(extras[i].model)
	end
	return list
end

function cycleLockOn()
	local candidates = collectLockCandidates()
	if #candidates == 0 then
		State.lockOn = false
		State.lockTarget = nil
		State.lockAnchor = nil
		State.lockIndex = 0
		if refreshUI then
			refreshUI()
		end
		return
	end
	if not State.lockOn then
		State.lockOn = true
		State.lockIndex = 1
	else
		State.lockIndex += 1
		if State.lockIndex > #candidates then
			State.lockOn = false
			State.lockIndex = 0
		end
	end
	if State.lockOn then
		local c = candidates[State.lockIndex]
		State.lockTarget = c
		State.lockAnchor = getTargetAnchor(c)
		if State.freecam and not State.orbit then
			local cam = Workspace.CurrentCamera
			if cam then
				freecam.lookRot = cam.CFrame.Rotation
			end
		end
	else
		State.lockTarget = nil
		State.lockAnchor = nil
		if State.freecam then
			local cam = Workspace.CurrentCamera
			if cam then
				local rx, ry = cam.CFrame:ToEulerAnglesYXZ()
				freecam.pitch = rx
				freecam.yaw = ry
				freecam.lookRot = cam.CFrame.Rotation
			end
		end
	end
	if refreshUI then
		refreshUI()
	end
end

--==========================================================================
-- 14. FREECAM, ÓRBITA / DOLLY Y RUTA POR KEYFRAMES
--==========================================================================
local pathState = { index = 1, elapsed = 0, duration = 2.5, fromCF = nil, toCF = nil, fromFov = 70, toFov = 70 }

local function segmentDuration(i)
	local kfs = State.keyframes
	local a = kfs[i] and kfs[i].cf.Position or Vector3.zero
	local b = kfs[i + 1] and kfs[i + 1].cf.Position or a
	local dist = (b - a).Magnitude
	return math.clamp(1.4 + dist / 14, 1.6, 5.5)
end

local function setPathSegment(i)
	local kfs = State.keyframes
	local a, b = kfs[i], kfs[i + 1]
	pathState.index = i
	pathState.elapsed = 0
	pathState.fromCF = a.cf
	pathState.toCF = b.cf
	pathState.fromFov = a.fov or State.fovDefault
	pathState.toFov = b.fov or State.fovDefault
	pathState.duration = segmentDuration(i)
end

local function syncFreecamFromCamera()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local cf = cam.CFrame
	freecam.pos = cf.Position
	local rx, ry = cf:ToEulerAnglesYXZ()
	freecam.pitch = rx
	freecam.yaw = ry
	freecam.lookRot = cf.Rotation
	freecam.vel = Vector3.zero
end

function saveKeyframe()
	if State.pathPlaying then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if #State.keyframes >= CONFIG.LIMITS.keyframesMax then
		return
	end
	State.keyframes[#State.keyframes + 1] = { cf = cam.CFrame, fov = State.fovTarget }
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function stopPath()
	if not State.pathPlaying then
		return
	end
	State.pathPlaying = false
	local cam = Workspace.CurrentCamera
	if cam and State.freecam then
		freecam.pos = cam.CFrame.Position
		local rx, ry = cam.CFrame:ToEulerAnglesYXZ()
		freecam.pitch = rx
		freecam.yaw = ry
		freecam.lookRot = cam.CFrame.Rotation
		freecam.vel = Vector3.zero
	end
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function clearKeyframes()
	stopPath()
	State.keyframes = {}
	if sliders.fov then
		sliders.fov:Set(State.fovTarget, false)
	end
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function playPath()
	if #State.keyframes < 2 then
		if updateHint then
			updateHint()
		end
		return
	end
	if State.pathPlaying then
		return
	end
	if not State.freecam then
		enterFreecam()
	end
	if not State.freecam then
		return
	end
	State.orbit = false
	State.pathPlaying = true
	local kfs = State.keyframes
	setPathSegment(1)
	local first = kfs[1]
	freecam.pos = first.cf.Position
	local rx, ry = first.cf:ToEulerAnglesYXZ()
	freecam.pitch = rx
	freecam.yaw = ry
	freecam.lookRot = first.cf.Rotation
	freecam.vel = Vector3.zero
	State.fovTarget = first.fov or State.fovTarget
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function togglePath()
	if State.pathPlaying then
		stopPath()
	else
		playPath()
	end
end

local function updatePath(cam, dt)
	if not State.pathPlaying then
		return
	end
	if #State.keyframes < 2 then
		stopPath()
		return
	end
	local ps = pathState
	ps.elapsed += dt
	local raw = math.clamp(ps.elapsed / math.max(ps.duration, 0.05), 0, 1)
	-- Curva ease-in / ease-out (smootherstep) para cada tramo
	local eased = raw * raw * raw * (raw * (raw * 6 - 15) + 10)
	local cf = ps.fromCF:Lerp(ps.toCF, eased)
	cam.CFrame = handheldCF(cf * CFrame.Angles(0, 0, State.roll), 0.4)
	State.fovTarget = ps.fromFov + (ps.toFov - ps.fromFov) * eased
	State.fov = State.fovTarget
	if raw >= 1 then
		if ps.index + 1 < #State.keyframes then
			setPathSegment(ps.index + 1)
		else
			State.pathPlaying = false
			local last = State.keyframes[#State.keyframes]
			freecam.pos = last.cf.Position
			local rx, ry = last.cf:ToEulerAnglesYXZ()
			freecam.pitch = rx
			freecam.yaw = ry
			freecam.lookRot = last.cf.Rotation
			freecam.vel = Vector3.zero
			State.fovTarget = last.fov or State.fovTarget
			if sliders.fov then
				sliders.fov:Set(State.fovTarget, false)
			end
			if updateHint then
				updateHint()
			end
			if refreshUI then
				refreshUI()
			end
		end
	end
end

local function setupOrbit(cam)
	local center = nil
	local targetPos = lockTargetPos()
	if targetPos then
		center = targetPos
	else
		updateRayFilter()
		local hit = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 160, rayParams)
		if hit then
			center = hit.Position
		else
			center = cam.CFrame.Position + cam.CFrame.LookVector * 24
		end
	end
	local posNow = cam.CFrame.Position
	local dx, dz = posNow.X - center.X, posNow.Z - center.Z
	local radius = math.sqrt(dx * dx + dz * dz)
	if radius < 3 then
		-- Cámara casi encima del centro: separar usando la horizontal que mira
		local flat = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		if flat.Magnitude < 0.01 then
			flat = Vector3.new(0, 0, -1)
		end
		flat = flat.Unit
		center = center - flat * 18
		dx, dz = posNow.X - center.X, posNow.Z - center.Z
		radius = math.sqrt(dx * dx + dz * dz)
	end
	orbitState.center = center
	orbitState.angle = math.atan2(dx, dz)
	orbitState.baseRadius = math.clamp(radius, 4, 160)
	orbitState.radius = orbitState.baseRadius
	orbitState.height = math.clamp(posNow.Y - center.Y, -20, 80)
	orbitState.t = 0
end

function enterOrbit()
	if not State.freecam then
		enterFreecam()
	end
	if not State.freecam then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	State.pathPlaying = false
	State.orbit = true
	setupOrbit(cam)
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function exitOrbit()
	if not State.orbit then
		return
	end
	State.orbit = false
	if State.freecam then
		syncFreecamFromCamera()
	end
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

local function toggleOrbit()
	if State.orbit then
		exitOrbit()
	else
		enterOrbit()
	end
end

local function updateOrbit(cam, dt)
	orbitState.t += dt
	local targetPos = lockTargetPos()
	if targetPos then
		orbitState.center = orbitState.center:Lerp(targetPos, 1 - math.exp(-dt * 4))
	end
	orbitState.angle += math.rad(State.orbitSpeed) * dt
	local targetRadius = orbitState.baseRadius
	if State.dolly then
		targetRadius = orbitState.baseRadius * (1 + 0.26 * math.sin(orbitState.t * 0.5))
	end
	orbitState.radius += (targetRadius - orbitState.radius) * (1 - math.exp(-dt * 2.2))
	local c = orbitState.center
	local pos = Vector3.new(
		c.X + math.sin(orbitState.angle) * orbitState.radius,
		c.Y + orbitState.height,
		c.Z + math.cos(orbitState.angle) * orbitState.radius
	)
	local cf = CFrame.lookAt(pos, c) * CFrame.Angles(0, 0, State.roll)
	cam.CFrame = handheldCF(cf, 0.5)
	freecam.pos = pos
end

local function updateFreecam(cam, dt)
	if State.orbit then
		updateOrbit(cam, dt)
		return
	end
	local targetPos = lockTargetPos()
	local rotMove = CFrame.fromEulerAnglesYXZ(freecam.pitch, freecam.yaw, 0)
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
	local worldMove = rotMove * move
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then
		worldMove += Vector3.yAxis
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
		worldMove -= Vector3.yAxis
	end

	-- Velocidad base en tiempo real con teclas + y -
	local speedKey = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.Equals) or UserInputService:IsKeyDown(Enum.KeyCode.KeypadPlus) then
		speedKey += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.Minus) or UserInputService:IsKeyDown(Enum.KeyCode.KeypadMinus) then
		speedKey -= 1
	end
	if speedKey ~= 0 then
		freecam.speed = math.clamp(freecam.speed * (1 + speedKey * dt * 1.4), CONFIG.LIMITS.speedMin, CONFIG.LIMITS.speedMax)
		if sliders.cameraSpeed then
			sliders.cameraSpeed:Set(freecam.speed, false)
		end
	end

	-- Turbo (Shift) y precisión / ultra lento (Alt)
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
	-- Inercia exponencial independiente de FPS (dt)
	local alpha = 1 - math.exp(-dt * 8)
	freecam.vel = freecam.vel:Lerp(targetVel, alpha)
	freecam.pos += freecam.vel * dt

	local cf
	if targetPos then
		-- Lock-on: la posición sigue siendo libre, la orientación apunta al objetivo
		local desired = CFrame.lookAt(freecam.pos, targetPos).Rotation
		local current = freecam.lookRot or desired
		local lerped = current:Lerp(desired, 1 - math.exp(-dt * 6))
		freecam.lookRot = lerped
		cf = CFrame.new(freecam.pos) * lerped
	else
		cf = CFrame.new(freecam.pos) * CFrame.fromEulerAnglesYXZ(freecam.pitch, freecam.yaw, 0)
		freecam.lookRot = cf.Rotation
	end
	cf = cf * CFrame.Angles(0, 0, State.roll)
	cam.CFrame = handheldCF(cf, 0.6)
end

local function enterFreecamImpl()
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
	freecam.vel = Vector3.zero
	freecam.lookRot = cf.Rotation
	State.roll = 0
	cam.CameraType = Enum.CameraType.Scriptable
	setControlsDisabled(true)
	bindFreecamSink()
	lockCharacterBody()
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	refreshCursor()
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

local function exitFreecamImpl()
	if not State.freecam then
		return
	end
	State.freecam = false
	State.orbit = false
	State.pathPlaying = false
	State.lockOn = false
	State.lockTarget = nil
	State.lockAnchor = nil
	State.lockIndex = 0
	State.roll = 0
	unlockCharacterBody()
	unbindFreecamSink()
	setControlsDisabled(false)
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local cam = Workspace.CurrentCamera
	if cam then
		restoreCamera(cam)
	end
	refreshCursor()
	if updateHint then
		updateHint()
	end
	if refreshUI then
		refreshUI()
	end
end

function enterFreecam()
	enterFreecamImpl()
end

function exitFreecam()
	exitFreecamImpl()
end

function toggleFreecam()
	if State.freecam then
		exitFreecam()
	else
		enterFreecam()
	end
end

-- Reinicia inclinación (roll) y FOV; también detiene la órbita si estaba activa
function resetCameraView()
	State.roll = 0
	State.fovTarget = State.fovDefault
	State.fov = State.fovDefault
	if State.orbit then
		exitOrbit()
	end
	if State.freecam and not State.pathPlaying then
		freecam.pitch = 0
		freecam.vel = Vector3.zero
	end
	if sliders.fov then
		sliders.fov:Set(State.fovDefault, false)
	end
	if refreshUI then
		refreshUI()
	end
end

--==========================================================================
-- 15. DEPTH OF FIELD (manual o autoenfoque por raycast al centro)
--==========================================================================
function setDOF(enabled)
	State.dof = enabled and true or false
	refreshLook()
end

local function updateDOF(cam, dt)
	if not (dofEffect and dofEffect.Parent) then
		return
	end
	if State.dofManual then
		dofFocus = math.clamp(State.dofFocusDist or 30, CONFIG.LIMITS.focusMin, CONFIG.LIMITS.focusMax)
		safeSet(dofEffect, "FocusDistance", dofFocus)
		return
	end
	local camPos = cam.CFrame.Position
	local target = 60
	local targetPos = lockTargetPos()
	if targetPos then
		target = math.max(2, (targetPos - camPos).Magnitude)
	elseif State.orbit then
		target = math.max(2, (orbitState.center - camPos).Magnitude)
	elseif State.freecam then
		updateRayFilter()
		local hit = Workspace:Raycast(camPos, cam.CFrame.LookVector * 500, rayParams)
		target = hit and (hit.Position - camPos).Magnitude or 140
		target = math.max(4, target)
	elseif State.lowcam and lowcam.look then
		target = (lowcam.look - camPos).Magnitude
	else
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head then
			target = math.max(2, (head.Position - camPos).Magnitude)
		end
	end
	local focus = dofFocus or target
	focus = focus + (target - focus) * (1 - math.exp(-dt * 6))
	dofFocus = focus
	safeSet(dofEffect, "FocusDistance", math.clamp(focus, 1, 1500))
end

-- API del bloque de cámara para el resto del script
Cam.lowcam = lowcam
Cam.freecam = freecam
Cam.lockBody = lockBody
Cam.lockCharacterBody = lockCharacterBody
Cam.saveCamera = saveCamera
Cam.restoreCamera = restoreCamera
Cam.groundBelow = groundBelow
Cam.handheldCF = handheldCF
Cam.setControlsDisabled = setControlsDisabled
Cam.unbindFreecamSink = unbindFreecamSink
Cam.updatePath = updatePath
Cam.updateFreecam = updateFreecam
Cam.updateDOF = updateDOF

end -- fin del bloque de cámara


--==========================================================================
-- 16. LOW CAM, VOLAR Y MODO LIMPIO
--==========================================================================
do

local lowcam = Cam.lowcam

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
	Cam.saveCamera(cam)
	State.lowcam = true
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local dir = hrp and hrp.CFrame.LookVector or cam.CFrame.LookVector
	lowcam.angle = math.atan2(dir.X, dir.Z) + math.rad(26)
	lowcam.pos = nil
	lowcam.look = nil
	cam.CameraType = Enum.CameraType.Scriptable
	if updateHint then updateHint() end
	if refreshUI then refreshUI() end
end

function exitLowcam()
	if not State.lowcam then
		return
	end
	State.lowcam = false
	local cam = Workspace.CurrentCamera
	if cam then
		Cam.restoreCamera(cam)
	end
	if updateHint then updateHint() end
	if refreshUI then refreshUI() end
end

function toggleLowcam()
	if State.lowcam then
		exitLowcam()
	else
		enterLowcam()
	end
end

local function updateLowcam(cam, dt)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local head = char:FindFirstChild("Head")
	local targetPos = hrp.Position
	local lookTarget = head and head.Position or (targetPos + Vector3.new(0, 0.9, 0))
	local gy = Cam.groundBelow(Vector3.new(targetPos.X, targetPos.Y + 2.5, targetPos.Z), 80, true)
	if not gy then
		gy = targetPos.Y - 2.8
	end
	if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		lowcam.angle += math.rad(15) * dt
	end
	local ang = lowcam.angle
	local cx = targetPos.X + math.sin(ang) * lowcam.dist
	local cz = targetPos.Z + math.cos(ang) * lowcam.dist
	local camGround = Cam.groundBelow(Vector3.new(cx, gy + 12, cz), 45, true)
	local desiredPos = Vector3.new(cx, (camGround or gy) + lowcam.height, cz)
	local k = 1 - math.exp(-dt * 8)
	if (not lowcam.pos) or (desiredPos - lowcam.pos).Magnitude > 45 then
		lowcam.pos = desiredPos
		lowcam.look = lookTarget
	else
		lowcam.pos = lowcam.pos:Lerp(desiredPos, k)
		lowcam.look = lowcam.look:Lerp(lookTarget, k)
	end
	cam.CFrame = Cam.handheldCF(CFrame.lookAt(lowcam.pos, lowcam.look), 1)
end

--==========================================================================
-- 17. VOLAR (V)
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
				if part and part.Parent then
					safeSet(part, "CanCollide", value)
				end
			end
		end
	end
end

local function enterFly()
	if State.fly then
		return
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
	flyState.wasAnchored = hrp.Anchored == true
	hrp.Anchored = false
	hum.PlatformStand = true
	Cam.setControlsDisabled(true)
	if FLY_NOCLIP then
		applyNoclip(true)
	end
	if updateHint then updateHint() end
	if refreshUI then refreshUI() end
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
		safeSet(hum, "PlatformStand", false)
	end
	if hrp and hrp.Parent and hum and hum.Health > 0 then
		safeSet(hrp, "AssemblyLinearVelocity", Vector3.zero)
		safeSet(hrp, "Anchored", flyState.wasAnchored == true)
	end
	Cam.setControlsDisabled(false)
	local cam = Workspace.CurrentCamera
	if cam then
		if flyState.savedType then
			safeSet(cam, "CameraType", flyState.savedType)
		end
		local subject = flyState.savedSubject
		if not (subject and subject.Parent) then
			local ch = player.Character
			subject = ch and ch:FindFirstChildOfClass("Humanoid") or nil
		end
		if subject then
			safeSet(cam, "CameraSubject", subject)
		end
	end
	flyState.savedType = nil
	flyState.savedSubject = nil
	if updateHint then updateHint() end
	if refreshUI then refreshUI() end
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
	local move = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Vector3.new(0, 0, -1) end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then move += Vector3.new(0, 0, 1) end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then move += Vector3.new(-1, 0, 0) end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Vector3.new(1, 0, 0) end
	local worldMove = cam.CFrame.Rotation * move
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then worldMove += Vector3.yAxis end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then worldMove -= Vector3.yAxis end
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
	flyState.vel = flyState.vel:Lerp(targetVel, 1 - math.exp(-dt * 9))
	hrp.AssemblyLinearVelocity = flyState.vel
end

Cam.updateLowcam = updateLowcam
Cam.updateFly = updateFly
end -- fin del bloque lowcam/vuelo

--==========================================================================
-- 18. MODO LIMPIO / CLEAN FEED (H)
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
	if refreshPanel then refreshPanel() end
	if updateHint then updateHint() end
end

function toggleCleanMode()
	setCleanMode(not State.cleanMode)
end

track(playerGui.DescendantAdded:Connect(function(inst)
	if State.cleanMode and inst:IsA("ScreenGui") and not isOurGui(inst) then
		hideGui(inst)
	end
end))

track(Workspace.DescendantAdded:Connect(function(inst)
	if State.cleanMode and inst:IsA("Humanoid") then
		hideHumanoid(inst)
	end
end))

track(player.CharacterAdded:Connect(function()
	if State.fly then
		exitFly()
	end
end))


--==========================================================================
-- 19. HUD: PANEL GLASSMORPHISM CON PESTAÑAS
--==========================================================================
local clearSliderConns
do
local PANEL_W, PANEL_H, HEADER_H, TABS_H = 392, 644, 46, 34
local TABS = {
	{ id = "camara", label = "Cámara" },
	{ id = "shaders", label = "Shaders" },
	{ id = "ambiente", label = "Ambiente" },
	{ id = "cine", label = "Cine" },
	{ id = "atajos", label = "Atajos" },
}
local VIG_COLORS = {
	{ label = "Negro", color = Color3.fromRGB(0, 0, 0) },
	{ label = "Cálido", color = Color3.fromRGB(46, 22, 8) },
	{ label = "Frío", color = Color3.fromRGB(8, 20, 46) },
	{ label = "Rosa", color = Color3.fromRGB(255, 150, 196) },
}
local panel, uiRoot, uiScale, hintLbl, tabBar, page, list
local tabBtns = {}
local pageScroll = {}
local sliderConns = {}

function clearSliderConns()
	for _, c in ipairs(sliderConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(sliderConns)
end

-- ----------------------------------------------------------- Componentes
local function makeButton(opts)
	local height = opts.height or 28
	local isThemed = opts.accent ~= nil
	local hasKey = opts.key ~= nil
	local btn = new("TextButton", {
		Name = opts.name or "Btn",
		Size = opts.size or UDim2.new(1, 0, 0, height),
		BackgroundColor3 = opts.danger and COL.dangerBg or COL.panel,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = opts.parent,
	})
	addCorner(btn, opts.radius or 8)
	local stroke = addStroke(btn, opts.danger and COL.danger or COL.stroke, 1, 0.4)
	local dot
	if isThemed and not hasKey then
		dot = new("Frame", {
			Name = "Dot", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(7, 7), BackgroundColor3 = opts.accent, BorderSizePixel = 0, Parent = btn,
		})
		addCorner(dot, 4)
	end
	local centered = opts.center == true
	local labelLeft = centered and 0 or (hasKey and 8 or (isThemed and 20 or 9))
	local labelRight = centered and 0 or (hasKey and -36 or -8)
	local label = new("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, labelLeft, 0, 0),
		Size = UDim2.new(1, labelRight, 1, 0),
		Font = opts.bold and FONT.bold or FONT.heading,
		TextSize = opts.textSize or 11,
		TextColor3 = opts.danger and COL.danger or COL.text,
		TextXAlignment = centered and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = opts.text or "",
		Parent = btn,
	})
	local badge
	if hasKey then
		badge = new("TextLabel", {
			Name = "Key", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0),
			Size = UDim2.fromOffset(26, 16), BackgroundColor3 = COL.bg, BackgroundTransparency = 0.15,
			BorderSizePixel = 0, Font = FONT.bold, TextSize = 9, TextColor3 = COL.muted, Text = opts.key, Parent = btn,
		})
		addCorner(badge, 5)
	end
	local active, hovered = false, false
	local obj = { Instance = btn, Label = label }
	local function paint()
		if active then
			btn.BackgroundColor3 = opts.accent or COL.accent
			stroke.Color = opts.accent or COL.accent
			stroke.Transparency = 0
			label.TextColor3 = COL.accentDark
			if dot then dot.BackgroundColor3 = COL.accentDark end
			if badge then badge.BackgroundColor3 = COL.accentDark; badge.TextColor3 = opts.accent or COL.accent end
		elseif opts.danger then
			btn.BackgroundColor3 = hovered and COL.dangerBgHi or COL.dangerBg
			stroke.Color = COL.danger
			stroke.Transparency = hovered and 0.1 or 0.5
			label.TextColor3 = COL.danger
		else
			btn.BackgroundColor3 = (hovered or centered) and COL.panelHi or COL.panel
			stroke.Color = (hovered and isThemed) and opts.accent or COL.stroke
			stroke.Transparency = hovered and 0.05 or 0.45
			label.TextColor3 = COL.text
			if dot then dot.BackgroundColor3 = opts.accent end
			if badge then badge.BackgroundColor3 = COL.bg; badge.TextColor3 = COL.muted end
		end
	end
	function obj:SetActive(v)
		active = v and true or false
		paint()
	end
	btn.MouseEnter:Connect(function() hovered = true; paint() end)
	btn.MouseLeave:Connect(function() hovered = false; paint() end)
	btn.Activated:Connect(function()
		if opts.onClick then opts.onClick() end
	end)
	paint()
	return obj
end

local function makeSlider(opts)
	local row = new("Frame", { Name = opts.name or "Slider", Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1 })
	new("TextLabel", {
		Position = UDim2.new(0, 2, 0, 0), Size = UDim2.new(1, -80, 0, 15), BackgroundTransparency = 1,
		Font = FONT.heading, TextSize = 11, TextColor3 = COL.text, TextXAlignment = Enum.TextXAlignment.Left,
		Text = opts.label or "", Parent = row,
	})
	local valLbl = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 0), Size = UDim2.new(0, 100, 0, 15),
		BackgroundTransparency = 1, Font = FONT.bold, TextSize = 11, TextColor3 = COL.accent,
		TextXAlignment = Enum.TextXAlignment.Right, Text = "", Parent = row,
	})
	local track = new("Frame", {
		Position = UDim2.new(0, 2, 0, 24), Size = UDim2.new(1, -4, 0, 5), BackgroundColor3 = COL.panelHi,
		BorderSizePixel = 0, Parent = row,
	})
	addCorner(track, 3)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0, Parent = track })
	addCorner(fill, 3)
	addGradient(fill, COL.accent, COL.accent2, 0)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(13, 13),
		BackgroundColor3 = Color3.fromRGB(240, 248, 255), BorderSizePixel = 0, ZIndex = 2, Parent = track,
	})
	addCorner(knob, 7)
	addStroke(knob, COL.accent, 2, 0)
	local hit = new("TextButton", {
		Position = UDim2.new(0, 0, 0, 14), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1,
		AutoButtonColor = false, Text = "", Parent = row,
	})
	local minV, maxV, step, value, suffix = opts.min, opts.max, opts.step or 1, opts.value or 0, opts.suffix or ""
	local obj = { Instance = row }
	local function fmt(v)
		if opts.format then
			return opts.format(v)
		elseif opts.decimals then
			return string.format("%." .. opts.decimals .. "f", v) .. suffix
		end
		return string.format("%d", math.floor(v + 0.5)) .. suffix
	end
	local function paint()
		local frac = (maxV > minV) and math.clamp((value - minV) / (maxV - minV), 0, 1) or 0
		fill.Size = UDim2.new(frac, 0, 1, 0)
		knob.Position = UDim2.new(frac, 0, 0.5, 0)
		valLbl.Text = fmt(value)
	end
	local function apply(v, fire)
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
	function obj:Set(v, fire) apply(v, fire) end
	function obj:Get() return value end
	local dragging = false
	local function fromX(x)
		local ax = (track.AbsolutePosition and track.AbsolutePosition.X) or 0
		local w = (track.AbsoluteSize and track.AbsoluteSize.X) or 1
		if w <= 0 then w = 1 end
		local frac = math.clamp((x - ax) / w, 0, 1)
		apply(minV + frac * (maxV - minV), true)
	end
	table.insert(sliderConns, hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromX(input.Position.X)
		end
	end))
	table.insert(sliderConns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end))
	table.insert(sliderConns, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
		end
	end))
	table.insert(sliderConns, UserInputService.WindowFocusReleased:Connect(function()
		dragging = false
	end))
	apply(value, false)
	return obj
end

local function makeToggle(onChange, labelText, value)
	local row = new("Frame", { Name = "Toggle_" .. labelText, Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 })
	new("TextLabel", {
		Position = UDim2.new(0, 2, 0, 0), Size = UDim2.new(1, -58, 1, 0), BackgroundTransparency = 1,
		Font = FONT.heading, TextSize = 11, TextColor3 = COL.text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = labelText, Parent = row,
	})
	local sw = new("Frame", {
		Name = "Switch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0),
		Size = UDim2.fromOffset(38, 20), BackgroundColor3 = value and COL.accent2 or COL.switchOff,
		BorderSizePixel = 0, Parent = row,
	})
	addCorner(sw, 10)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, value and 20 or 2, 0.5, 0),
		Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(246, 248, 252), BorderSizePixel = 0, Parent = sw,
	})
	addCorner(knob, 8)
	local hit = new("TextButton", {
		Position = UDim2.new(0, 0, 0, 0), Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1,
		AutoButtonColor = false, Text = "", Parent = row,
	})
	hit.Activated:Connect(function()
		if onChange then onChange(not value) end
	end)
	return row
end

local function makeKeyRow(keyText, desc)
	local row = new("Frame", { Name = "KeyRow", Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1 })
	local badge = new("TextLabel", {
		Position = UDim2.new(0, 0, 0, 2), Size = UDim2.fromOffset(112, 18), BackgroundColor3 = COL.bg,
		BackgroundTransparency = 0.1, BorderSizePixel = 0, Font = FONT.bold, TextSize = 10, TextColor3 = COL.accent2,
		TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, Text = keyText, Parent = row,
	})
	addCorner(badge, 5)
	new("TextLabel", {
		Position = UDim2.new(0, 120, 0, 0), Size = UDim2.new(1, -120, 1, 0), BackgroundTransparency = 1,
		Font = FONT.body, TextSize = 11, TextColor3 = COL.muted, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = desc, Parent = row,
	})
	return row
end

-- --------------------------------------------------- Ayudantes de acciones
local function toggleOrbitAction()
	if State.orbit then
		exitOrbit()
	else
		enterOrbit()
	end
end

local function toggleLockAction()
	if State.lockOn then
		State.lockOn = false
		State.lockTarget = nil
		State.lockAnchor = nil
		State.lockIndex = 0
		refreshUI()
	else
		cycleLockOn()
	end
end

local function setQualityTier(tier)
	if not QUALITY[tier] then
		return
	end
	if State.shader == "off" or QUALITY[State.shader] then
		setShaderProfile(tier)
	else
		State.quality = tier
		setShaderProfile(State.shader)
	end
end

function refreshWeather()
	applyWeatherRates()
end

function togglePause()
	State.paused = not State.paused
	applyWeatherPause()
	if refreshUI then refreshUI() end
end

function restoreOriginal()
	State.manual = { exposure = 0, saturation = 0, contrast = 0, rays = 0, fog = 0, particles = 1 }
	State.timelapse = false
	State.paused = false
	setShaderProfile("off")
	setTimePreset("original", true)
	applyWeatherPause()
	if sliders.clock then
		sliders.clock:Set(Lighting.ClockTime, false)
	end
	if refreshUI then refreshUI() end
end

function cycleShader(dir)
	local idx = 1
	for i, name in ipairs(CONFIG.SHADER_ORDER) do
		if name == State.shader then
			idx = i
			break
		end
	end
	local n = #CONFIG.SHADER_ORDER
	idx = ((idx - 1 + (dir or 1)) % n + n) % n + 1
	setShaderProfile(CONFIG.SHADER_ORDER[idx])
end

function cycleQuality()
	local idx = 1
	for i, name in ipairs(CONFIG.QUALITY_ORDER) do
		if name == State.quality then
			idx = i
			break
		end
	end
	local n = #CONFIG.QUALITY_ORDER
	local nextTier = CONFIG.QUALITY_ORDER[(idx % n) + 1]
	setQualityTier(nextTier)
end

-- ------------------------------------------------------------ Página activa
local order = 0
local function add(inst)
	order += 1
	inst.LayoutOrder = order
	inst.Parent = list
	return inst
end

local function section(text)
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1 })
	local pill = new("Frame", {
		Position = UDim2.new(0, 0, 0.5, -5), Size = UDim2.fromOffset(3, 10), BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0, Parent = row,
	})
	addCorner(pill, 2)
	addGradient(pill, COL.accent, COL.accent2, 90)
	new("TextLabel", {
		Position = UDim2.new(0, 9, 0, 0), Size = UDim2.new(1, -9, 1, 0), BackgroundTransparency = 1,
		Font = FONT.bold, TextSize = 11, TextColor3 = COL.muted, TextXAlignment = Enum.TextXAlignment.Left, Text = text, Parent = row,
	})
	return add(row)
end

local function grid(cols, rowH, defs)
	local gap = 6
	local rows = math.ceil(#defs / cols)
	local frame = new("Frame", { Size = UDim2.new(1, 0, 0, rows * rowH + (rows - 1) * gap), BackgroundTransparency = 1 })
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
	local btns = {}
	for i, d in ipairs(defs) do
		local b = makeButton({
			parent = frame, text = d.text, key = d.key, accent = d.accent, danger = d.danger,
			textSize = d.textSize or 11, height = rowH, onClick = d.onClick,
		})
		b.Instance.LayoutOrder = i
		if d.active then b:SetActive(true) end
		btns[i] = b
	end
	add(frame)
	return frame, btns
end

local function infoLabel(text)
	local lbl = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Font = FONT.body, TextSize = 10,
		TextColor3 = COL.muted, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true, Text = text,
	})
	return add(lbl)
end

local function renderPage()
	clearSliderConns()
	table.clear(sliders)
	for _, ch in ipairs(list:GetChildren()) do
		if ch.ClassName ~= "UIPadding" and ch.ClassName ~= "UIListLayout" then
			ch:Destroy()
		end
	end
	order = 0
	local tab = State.tab

	if tab == "camara" then
		section("MOVIMIENTO DE CÁMARA")
		grid(2, 28, {
			{ text = "Free Cam", key = "F", accent = COL.accent2, active = State.freecam, onClick = toggleFreecam },
			{ text = "Low Cam", key = "C", accent = COL.accent2, active = State.lowcam, onClick = toggleLowcam },
			{ text = "Volar", key = "V", accent = COL.accent2, active = State.fly, onClick = toggleFly },
			{ text = "Reset vista", key = "R", onClick = function() resetCameraView() end },
		})
		sliders.fov = makeSlider({
			name = "FOV", label = "Campo de visión (FOV)", min = CONFIG.LIMITS.fovMin, max = CONFIG.LIMITS.fovMax,
			step = 1, value = State.fovTarget, suffix = "°",
			onChange = function(v) State.fovTarget = v end,
		})
		add(sliders.fov.Instance)
		sliders.cameraSpeed = makeSlider({
			name = "Speed", label = "Velocidad Free Cam (rueda / + −)", min = CONFIG.LIMITS.speedMin, max = CONFIG.LIMITS.speedMax,
			step = 1, value = Cam.freecam.speed, suffix = " u/s",
			onChange = function(v) Cam.freecam.speed = v end,
		})
		add(sliders.cameraSpeed.Instance)
		sliders.orbitSpeed = makeSlider({
			name = "OrbitSpeed", label = "Velocidad de órbita", min = 4, max = 90, step = 1, value = State.orbitSpeed,
			suffix = " °/s", onChange = function(v) State.orbitSpeed = v end,
		})
		add(sliders.orbitSpeed.Instance)
		sliders.handheld = makeSlider({
			name = "Shake", label = "Intensidad de cámara en mano", min = 0, max = 3, step = 0.05, decimals = 2,
			value = State.handheldStrength, suffix = "×",
			onChange = function(v) State.handheldStrength = v end,
		})
		add(sliders.handheld.Instance)
		add(makeToggle(function(v) State.handheld = v; refreshUI() end, "Cámara en mano (shake sutil)", State.handheld))
		add(makeToggle(function(v) setDOF(v) end, "Profundidad de campo (DOF)", State.dof))
		add(makeToggle(function(v) State.dofManual = v; refreshLook() end, "Enfoque manual (si no, auto por centro)", State.dofManual))
		sliders.focus = makeSlider({
			name = "Focus", label = "Distancia de enfoque manual", min = CONFIG.LIMITS.focusMin, max = CONFIG.LIMITS.focusMax,
			step = 1, value = State.dofFocusDist, suffix = " m",
			onChange = function(v)
				State.dofFocusDist = v
				if dofEffect and State.dofManual then
					dofFocus = v
					safeSet(dofEffect, "FocusDistance", v)
				end
			end,
		})
		add(sliders.focus.Instance)

		section("ÓRBITA, SEGUIMIENTO Y RUTA")
		add(makeToggle(function() toggleOrbitAction() end, "Órbita automática alrededor del centro", State.orbit))
		add(makeToggle(function(v) State.dolly = v; refreshUI() end, "Dolly (acercar y alejar automático)", State.dolly))
		add(makeToggle(function() toggleLockAction() end, "Lock-on (seguir jugador o modelo)", State.lockOn))
		grid(3, 28, {
			{ text = "Guardar (G)", onClick = function() saveKeyframe() end },
			{ text = State.pathPlaying and "Parar (P)" or "Reproducir (P)", accent = COL.accent2, active = State.pathPlaying, onClick = function() togglePath() end },
			{ text = "Borrar ruta", danger = true, onClick = function() clearKeyframes() end },
		})
		infoLabel(string.format("Ruta: %d/%d · %s (posición, orientación y FOV; ease-in/ease-out)", #State.keyframes, CONFIG.LIMITS.keyframesMax, State.pathPlaying and "reproduciendo" or "detenida"))

	elseif tab == "shaders" then
		section("CALIDAD VISUAL (F4)")
		local qdefs = {}
		for _, key in ipairs(CONFIG.QUALITY_ORDER) do
			local q = QUALITY[key]
			qdefs[#qdefs + 1] = {
				text = q.label, accent = COL.accent,
				active = (State.quality == key and State.shader ~= "off"),
				onClick = function() setQualityTier(key) end,
			}
		end
		grid(4, 30, qdefs)
		section("SHADER")
		grid(2, 28, {
			{ text = "Apagado (juego)", active = State.shader == "off", onClick = function() setShaderProfile("off") end },
			{ text = "Neutro · " .. (QUALITY[State.quality] and QUALITY[State.quality].label or "Ultra"), accent = COL.accent2, active = QUALITY[State.shader] ~= nil, onClick = function() setShaderProfile(State.quality) end },
		})
		local label = "Apagado"
		if THEMES[State.shader] then
			label = THEMES[State.shader].label
		elseif QUALITY[State.shader] then
			label = "Neutro " .. QUALITY[State.shader].label
		end
		local ql = QUALITY[State.quality] and QUALITY[State.quality].label or "Ultra"
		infoLabel("Perfil: " .. label .. " · Calidad: " .. ql .. ". Bloom umbral 1.25-2.0 e intensidad 0.10-0.30 (sin quemar blancos).")
		add(makeToggle(function(v) State.lockOverride = v; if v then enforceLock() end; refreshUI() end, "Bloquear sobrescritura del juego", State.lockOverride))
		infoLabel("Snapshot de Lighting, atmósfera, nubes, cielo y post-efectos; los efectos en conflicto se restauran intactos al apagar.")
		grid(1, 28, {
			{ text = "Restaurar juego original", key = "Bksp", danger = true, onClick = function() restoreOriginal() end },
		})

	elseif tab == "ambiente" then
		section("PRESETS ATMOSFÉRICOS")
		grid(2, 34, {
			{ text = THEMES.dorada.label, accent = THEMES.dorada.accent, active = State.shader == "dorada", onClick = function() setShaderProfile(State.shader == "dorada" and "off" or "dorada") end },
			{ text = THEMES.invierno.label, accent = THEMES.invierno.accent, active = State.shader == "invierno", onClick = function() setShaderProfile(State.shader == "invierno" and "off" or "invierno") end },
			{ text = THEMES.terror.label, accent = THEMES.terror.accent, active = State.shader == "terror", onClick = function() setShaderProfile(State.shader == "terror" and "off" or "terror") end },
			{ text = THEMES.sakura.label, accent = THEMES.sakura.accent, active = State.shader == "sakura", onClick = function() setShaderProfile(State.shader == "sakura" and "off" or "sakura") end },
		})
		grid(1, 28, {
			{ text = "Restaurar juego original", key = "Bksp", danger = true, onClick = function() restoreOriginal() end },
		})

		section("HORA DEL DÍA Y TIMELAPSE")
		grid(3, 26, {
			{ text = "Amanecer", active = State.timePreset == "amanecer", accent = COL.accent, onClick = function() setTimePreset("amanecer") end },
			{ text = "Mañana", active = State.timePreset == "manana", accent = COL.accent, onClick = function() setTimePreset("manana") end },
			{ text = "Mediodía", active = State.timePreset == "mediodia", accent = COL.accent, onClick = function() setTimePreset("mediodia") end },
			{ text = "Atardecer", active = State.timePreset == "atardecer", accent = COL.accent, onClick = function() setTimePreset("atardecer") end },
			{ text = "Noche", active = State.timePreset == "noche", accent = COL.accent, onClick = function() setTimePreset("noche") end },
			{ text = "Original", active = State.timePreset == "original", accent = COL.accent, onClick = function() setTimePreset("original") end },
		})
		sliders.clock = makeSlider({
			name = "Clock", label = "Hora del día (ClockTime)", min = 0, max = 24, step = 0.1, decimals = 1,
			value = Lighting.ClockTime % 24, suffix = " h",
			onChange = function(v) setClockManual(v) end,
		})
		add(sliders.clock.Instance)
		add(makeToggle(function(v)
			State.timelapse = v
			if v then
				State.shaderTimePreset = nil
				State.shaderTimeRestore = nil
				State.timePreset = "custom"
			end
			refreshUI()
		end, "Timelapse (avance automático de la hora)", State.timelapse))
		sliders.timelapse = makeSlider({
			name = "TimelapseSpeed", label = "Velocidad del timelapse", min = 1, max = 30, step = 0.5, decimals = 1,
			value = State.timelapseSpeed, suffix = " h/min",
			onChange = function(v) State.timelapseSpeed = v end,
		})
		add(sliders.timelapse.Instance)
		add(makeToggle(function() togglePause() end, "Pausar clima y timelapse (T)", State.paused))

		section("AJUSTES FINOS")
		sliders.exposure = makeSlider({
			name = "Exposure", label = "Exposición", min = -2, max = 2, step = 0.05, decimals = 2,
			value = State.manual.exposure,
			onChange = function(v) State.manual.exposure = v; refreshLook(true) end,
		})
		add(sliders.exposure.Instance)
		sliders.saturation = makeSlider({
			name = "Saturation", label = "Saturación", min = -1, max = 1, step = 0.05, decimals = 2,
			value = State.manual.saturation,
			onChange = function(v) State.manual.saturation = v; refreshLook(true) end,
		})
		add(sliders.saturation.Instance)
		sliders.contrast = makeSlider({
			name = "Contrast", label = "Contraste", min = -1, max = 1, step = 0.05, decimals = 2,
			value = State.manual.contrast,
			onChange = function(v) State.manual.contrast = v; refreshLook(true) end,
		})
		add(sliders.contrast.Instance)
		sliders.rays = makeSlider({
			name = "Rays", label = "Intensidad de rayos solares", min = 0, max = 1, step = 0.01, decimals = 2,
			value = State.manual.rays,
			onChange = function(v) State.manual.rays = v; refreshLook(true) end,
		})
		add(sliders.rays.Instance)
		sliders.fog = makeSlider({
			name = "Fog", label = "Densidad de niebla (ajuste)", min = -0.1, max = 0.6, step = 0.01, decimals = 2,
			value = State.manual.fog,
			onChange = function(v) State.manual.fog = v; refreshLook(true) end,
		})
		add(sliders.fog.Instance)
		sliders.particles = makeSlider({
			name = "Particles", label = "Intensidad de partículas", min = 0, max = CONFIG.LIMITS.particlesMax, step = 0.05,
			decimals = 2, value = State.manual.particles, suffix = "×",
			onChange = function(v) State.manual.particles = v; refreshWeather() end,
		})
		add(sliders.particles.Instance)

	elseif tab == "cine" then
		section("RELACIÓN DE ASPECTO (B)")
		local adefs = {}
		for _, a in ipairs(ASPECTS) do
			adefs[#adefs + 1] = {
				text = a.label, accent = COL.accent, active = State.aspect == a.id,
				onClick = function()
					State.aspect = a.id
					updateAspect()
					refreshUI()
				end,
			}
		end
		grid(3, 28, adefs)
		infoLabel("Barras con tween para 2.39, 2.00, 1.85, 16:9 y 4:3; 9:16 muestra guías verticales.")
		section("GUÍAS Y CAPTURA")
		add(makeToggle(function(v) State.guides = v; updateGuides(); refreshUI() end, "Regla de tercios (cuadrícula 3×3)", State.guides))
		add(makeToggle(function(v) State.centerDot = v; updateGuides(); refreshUI() end, "Punto central de encuadre", State.centerDot))
		add(makeToggle(function(v) State.grain = v; updateOverlay(); refreshUI() end, "Grano fílmico sutil", State.grain))
		add(makeToggle(function(v) setCleanMode(v) end, "Clean Feed: ocultar CoreGui, GUIs y HUD (H)", State.cleanMode))
		add(makeToggle(function() togglePause() end, "Congelar clima y timelapse (T)", State.paused))
		section("VIÑETA CONFIGURABLE")
		add(makeToggle(function(v) State.vignette.enabled = v; updateVignettes(); refreshUI() end, "Activar viñeta", State.vignette.enabled))
		local cdefs = {}
		for _, c in ipairs(VIG_COLORS) do
			cdefs[#cdefs + 1] = {
				text = c.label, accent = c.color, textSize = 10, active = sameColor(State.vignette.color, c.color, 0.01),
				onClick = function() State.vignette.color = c.color; updateVignettes(); refreshUI() end,
			}
		end
		grid(4, 26, cdefs)
		sliders.vigOpacity = makeSlider({
			name = "VigOpacity", label = "Opacidad de la viñeta", min = 0, max = 0.9, step = 0.01, decimals = 2,
			value = State.vignette.opacity,
			onChange = function(v) State.vignette.opacity = v; updateVignettes() end,
		})
		add(sliders.vigOpacity.Instance)
		sliders.vigSoft = makeSlider({
			name = "VigSoft", label = "Suavidad de la viñeta", min = 0.05, max = 1, step = 0.01, decimals = 2,
			value = State.vignette.softness,
			onChange = function(v) State.vignette.softness = v; updateVignettes() end,
		})
		add(sliders.vigSoft.Instance)
		infoLabel("Viñetas con gradiente en bordes: no bloquean clics ni tiñen el centro.")

	elseif tab == "atajos" then
		section("ATAJOS DE TECLADO")
		local rows = {
			{ "F2 / ShiftDer", "Mostrar u ocultar este panel" },
			{ "F / C / V", "Free Cam · Low Cam · Volar" },
			{ "H", "Clean Feed (HUD, CoreGui y GUIs)" },
			{ "B", "Ciclar formato (2.39 → 2.00 → 1.85 → 16:9 → 4:3 → 9:16)" },
			{ "[ / ]", "Shader anterior / siguiente" },
			{ "Backspace", "Restaurar juego original (shader y ajustes)" },
			{ "F4", "Ciclar calidad (Bajo → Ultra)" },
			{ "WASD + E/Q", "Mover (ratón: mirar; Espacio/Ctrl)" },
			{ "Rueda / + −", "Velocidad base · Shift turbo · Alt ultra lento" },
			{ "Rueda / + -", "Velocidad · Shift turbo · Alt lento" },
			{ "J / K", "Roll · R reiniciar ángulo y FOV" },
			{ "G / P", "Guardar keyframe · Reproducir ruta" },
			{ "T", "Pausar clima y timelapse" }
		}
		for _, r in ipairs(rows) do
			add(makeKeyRow(r[1], r[2]))
		end
		section("SISTEMA")
		grid(2, 30, {
			{ text = "Restablecer todo", onClick = function() resetAll() end },
			{ text = "Descargar toolkit", danger = true, onClick = function() shutdown() end },
		})
		infoLabel("Cine Toolkit v2 · uso local en Studio. Descargar restaura cámara, personaje, GUI e iluminación.")
	end

	do
		local cam = Workspace.CurrentCamera
		if cam and page then
			pcall(function()
				if page.CanvasSize then
					page.CanvasSize = UDim2.new(0, 0, 0, math.max(list.AbsoluteSize.Y + 24, 0))
				end
			end)
		end
	end
	pcall(function()
		page.CanvasPosition = pageScroll[tab] or Vector2.new(0, 0)
	end)
end

function refreshPanel()
	if not panel or not panelGui then
		return
	end
	panelGui.Enabled = State.panelWanted and not State.cleanMode
	if panel.Visible ~= panelGui.Enabled then
		panel.Visible = panelGui.Enabled
	end
	local target = State.collapsed and UDim2.fromOffset(PANEL_W, HEADER_H) or UDim2.fromOffset(PANEL_W, PANEL_H)
	tweenObject(panel, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = target })
	tabBar.Visible = not State.collapsed
	page.Visible = not State.collapsed
	for _, t in ipairs(TABS) do
		local b = tabBtns[t.id]
		if b then
			b:SetActive(State.tab == t.id)
		end
	end
	updateHint()
	if page then
		local old = page.CanvasPosition
		if old then
			pageScroll[State.tab] = old
		end
	end
	renderPage()
end

function updateHint()
	if not hintLbl or not hintLbl.Parent then
		return
	end
	local mode = "Cámara normal"
	if State.cleanMode then
		mode = "Clean Feed"
	elseif State.freecam then
		mode = State.orbit and "Órbita" or (State.pathPlaying and "Ruta") or "Free Cam"
	elseif State.lowcam then
		mode = "Low Cam"
	elseif State.fly then
		mode = "Vuelo"
	end
	local s = "Shader off"
	if THEMES[State.shader] then
		s = THEMES[State.shader].label
	elseif QUALITY[State.shader] then
		s = "Neutro " .. QUALITY[State.shader].label
	end
	hintLbl.Text = mode .. " · " .. s .. " · " .. State.aspect .. (State.paused and " · ⏸" or "")
end

function refreshUI()
	if refreshPanel then
		refreshPanel()
	end
end

-- ---------------------------------------------------------- Drag del panel
local function layoutPanel()
	local vp = viewportSize()
	local s = math.clamp(math.min(vp.X / 1920, vp.Y / 1080), 0.72, 1.12)
	uiScale.Scale = s
	uiRoot.Size = UDim2.fromScale(1 / s, 1 / s)
	if panel then
		local maxX = math.max(0, vp.X / s - PANEL_W)
		local maxY = math.max(0, vp.Y / s - PANEL_H)
		local pos = panel.Position
		local x = math.clamp(pos.X.Offset, 0, maxX)
		local y = math.clamp(pos.Y.Offset, 0, maxY)
		panel.Position = UDim2.fromOffset(x, y)
	end
end

local function makeDraggable(handle, target)
	local dragging, dragStart, startPos = false, nil, nil
	track(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = target.Position
		end
	end))
	track(UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			local s = uiScale.Scale or 1
			local vp = viewportSize()
			local maxX = math.max(0, vp.X / s - PANEL_W)
			local maxY = math.max(0, vp.Y / s - HEADER_H)
			target.Position = UDim2.fromOffset(
				math.clamp(startPos.X.Offset + delta.X / s, 0, maxX),
				math.clamp(startPos.Y.Offset + delta.Y / s, 0, maxY)
			)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
	track(UserInputService.WindowFocusReleased:Connect(function()
		dragging = false
	end))
end

local function setTab(id)
	if State.tab == id then
		return
	end
	local old = page and page.CanvasPosition
	if old then
		pageScroll[State.tab] = old
	end
	State.tab = id
	refreshUI()
end

-- ------------------------------------------------------------ Construcción
local function buildPanel()
	local vp = viewportSize()
	panelGui = new("ScreenGui", {
		Name = FX_PREFIX .. "PanelGui",
		Enabled = true,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 60,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	uiRoot = new("Frame", {
		Name = "Root", Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Active = false, Parent = panelGui,
	})
	uiScale = new("UIScale", { Scale = 1, Parent = uiRoot })
	panel = new("Frame", {
		Name = "Panel", Size = UDim2.fromOffset(PANEL_W, PANEL_H), Position = UDim2.fromOffset(24, 24),
		BackgroundColor3 = COL.glassTop, BorderSizePixel = 0, ClipsDescendants = true, Parent = uiRoot,
	})
	addCorner(panel, 16)
	new("UIGradient", { Color = ColorSequence.new(COL.glassTop, COL.glassBot), Rotation = 90, Parent = panel })
	addStroke(panel, COL.stroke, 1, 0.2)
	addShadow(panel, 24, 10, 0.5)

	-- Cabecera (zona de arrastre)
	local header = new("Frame", {
		Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundTransparency = 1, Active = true, Parent = panel,
	})
	local logo = new("Frame", {
		Position = UDim2.new(0, 15, 0.5, -9), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0, Parent = header,
	})
	addCorner(logo, 2)
	addGradient(logo, COL.accent, COL.accent2, 90)
	new("TextLabel", {
		Position = UDim2.new(0, 25, 0, 7), Size = UDim2.new(1, -102, 0, 18), BackgroundTransparency = 1,
		Font = FONT.display, TextSize = 15, TextColor3 = COL.text, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "CINE TOOLKIT", Parent = header,
	})
	hintLbl = new("TextLabel", {
		Name = "Hint", Position = UDim2.new(0, 25, 0, 25), Size = UDim2.new(1, -96, 0, 14), BackgroundTransparency = 1,
		Font = FONT.body, TextSize = 10, TextColor3 = COL.muted, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = "Listo", Parent = header,
	})
	local collapseBtn = makeButton({
		parent = header, name = "Collapse", text = "–", center = true, size = UDim2.fromOffset(26, 24),
		textSize = 14, onClick = function() State.collapsed = not State.collapsed; refreshUI() end,
	})
	collapseBtn.Instance.AnchorPoint = Vector2.new(1, 0.5)
	collapseBtn.Instance.Position = UDim2.new(1, -42, 0.5, 0)
	local closeBtn = makeButton({
		parent = header, name = "Close", text = "×", center = true, size = UDim2.fromOffset(26, 24),
		textSize = 14, onClick = function() State.panelWanted = false; refreshUI() end,
	})
	closeBtn.Instance.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Instance.Position = UDim2.new(1, -12, 0.5, 0)

	-- Pestañas
	tabBar = new("Frame", {
		Name = "Tabs", Position = UDim2.new(0, 0, 0, HEADER_H), Size = UDim2.new(1, 0, 0, TABS_H),
		BackgroundTransparency = 1, Parent = panel,
	})
	local tabW = (PANEL_W - 24 - 4 * (#TABS - 1)) / #TABS
	for i, t in ipairs(TABS) do
		local b = makeButton({
			parent = tabBar, name = "Tab_" .. t.id, text = t.label, accent = COL.accent2, textSize = 11,
			size = UDim2.fromOffset(tabW, 28), radius = 7,
			onClick = function() setTab(t.id) end,
		})
		b.Instance.AnchorPoint = Vector2.new(0, 0)
		b.Instance.Position = UDim2.fromOffset(12 + (i - 1) * (tabW + 4), 3)
		tabBtns[t.id] = b
	end

	-- Contenido desplazable
	page = new("ScrollingFrame", {
		Name = "Page", Position = UDim2.new(0, 0, 0, HEADER_H + TABS_H + 4),
		Size = UDim2.new(1, 0, 1, -(HEADER_H + TABS_H + 8)), BackgroundTransparency = 1, BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3,
		ScrollBarImageColor3 = COL.accent2, ScrollBarImageTransparency = 0.4, Parent = panel,
	})
	list = new("Frame", {
		Name = "List", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, Parent = page,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 18),
		PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = list,
	})
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Left, Parent = list,
	})

	makeDraggable(header, panel)
	layoutPanel()
	panel.Position = UDim2.fromOffset(
		math.max(8, vp.X / (uiScale.Scale or 1) - PANEL_W - 22),
		math.max(8, (vp.Y / (uiScale.Scale or 1) - PANEL_H) / 2)
	)
	local cam = Workspace.CurrentCamera
	if cam then
		track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			layoutPanel()
		end))
	end
end

buildPanel()

end -- fin del bloque HUD


--==========================================================================
-- 20. ATAJOS DE TECLADO Y RATÓN
--==========================================================================
local function isTyping()
	local ok, tb = pcall(function()
		return UserInputService:GetFocusedTextBox()
	end)
	return ok and tb ~= nil
end

local function togglePanelKey()
	State.panelWanted = not State.panelWanted
	refreshUI()
end

-- Todos los atajos evitan conflictos con WASD/E/Q y con el texto del chat.
local HOTKEYS = {
	[Enum.KeyCode.F2] = togglePanelKey,
	[Enum.KeyCode.RightShift] = togglePanelKey,
	[Enum.KeyCode.F] = function() toggleFreecam() end,
	[Enum.KeyCode.C] = function() toggleLowcam() end,
	[Enum.KeyCode.V] = function() toggleFly() end,
	[Enum.KeyCode.H] = function() toggleCleanMode() end,
	[Enum.KeyCode.B] = function() cycleAspect() end,
	[Enum.KeyCode.LeftBracket] = function() cycleShader(-1) end,
	[Enum.KeyCode.RightBracket] = function() cycleShader(1) end,
	[Enum.KeyCode.Backspace] = function() restoreOriginal() end,
	[Enum.KeyCode.F4] = function() cycleQuality() end,
	[Enum.KeyCode.T] = function() togglePause() end,
	[Enum.KeyCode.G] = function() saveKeyframe() end,
	[Enum.KeyCode.P] = function() togglePath() end,
	[Enum.KeyCode.R] = function() resetCameraView() end,
}

track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if isTyping() then
		return
	end
	local fn = HOTKEYS[input.KeyCode]
	if fn then
		fn()
	end
end))

track(UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if State.freecam and not State.orbit and not State.pathPlaying and not State.lockOn and not isTyping() then
			local dx = input.Delta and input.Delta.X or 0
			local dy = input.Delta and input.Delta.Y or 0
			local sens = 0.0035 * (State.fov / 70)
			Cam.freecam.yaw -= dx * sens
			Cam.freecam.pitch = math.clamp(Cam.freecam.pitch - dy * sens, -1.5, 1.5)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		if State.freecam and not isTyping() then
			local d = input.Position and input.Position.Z or 0
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
				State.fovTarget = math.clamp(State.fovTarget - d * 3, CONFIG.LIMITS.fovMin, CONFIG.LIMITS.fovMax)
				if sliders.fov then
					sliders.fov:Set(State.fovTarget, false)
				end
			else
				Cam.freecam.speed = math.clamp(Cam.freecam.speed * (1 + d * 0.08), CONFIG.LIMITS.speedMin, CONFIG.LIMITS.speedMax)
				if sliders.cameraSpeed then
					sliders.cameraSpeed:Set(Cam.freecam.speed, false)
				end
			end
		end
	end
end))

--==========================================================================
-- 21. BUCLE PRINCIPAL (RenderStepped)
--==========================================================================
local isShutdown = false
local lockAccum = 0

local function onRender(dt)
	if isShutdown then
		return
	end
	dt = math.clamp(dt or (1 / 60), 0, 0.1)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	-- Si el personaje reaparece en pleno Free Cam, se vuelve a anclar el nuevo
	if State.freecam and Cam.lockBody.active and Cam.lockBody.char ~= player.Character then
		Cam.lockCharacterBody()
	end

	if State.freecam then
		-- Inclinación (roll) con J / K
		local rollDir = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.J) then rollDir += 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.K) then rollDir -= 1 end
		if rollDir ~= 0 then
			State.roll = math.clamp(State.roll + rollDir * dt * 1.25, -CONFIG.LIMITS.rollMax, CONFIG.LIMITS.rollMax)
		end
		-- Zoom FOV suave con Z / X
		local zoomDir = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.Z) then zoomDir -= 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.X) then zoomDir += 1 end
		if zoomDir ~= 0 then
			State.fovTarget = math.clamp(State.fovTarget + zoomDir * 42 * dt, CONFIG.LIMITS.fovMin, CONFIG.LIMITS.fovMax)
			if sliders.fov then
				sliders.fov:Set(State.fovTarget, false)
			end
		end
	end

	if State.freecam then
		if State.pathPlaying then
			Cam.updatePath(cam, dt)
		else
			Cam.updateFreecam(cam, dt)
		end
	elseif State.lowcam then
		Cam.updateLowcam(cam, dt)
	elseif State.fly then
		Cam.updateFly(dt)
	end

	-- FOV suavizado independiente de FPS
	local diff = State.fovTarget - State.fov
	if math.abs(diff) > 0.01 then
		State.fov += diff * (1 - math.exp(-dt * 10))
	else
		State.fov = State.fovTarget
	end
	if cam.FieldOfView ~= State.fov then
		cam.FieldOfView = State.fov
	end

	Cam.updateDOF(cam, dt)
	updateWeatherRig(cam)

	-- Timelapse: la velocidad está en horas de juego por minuto real
	if State.timelapse and not State.paused then
		local clock = (Lighting.ClockTime + dt * (State.timelapseSpeed / 60)) % 24
		safeSet(Lighting, "ClockTime", clock)
		if sliders.clock then
			sliders.clock:Set(clock, false)
		end
	end

	if State.grain then
		updateGrain(dt)
	end

	if State.lockOverride then
		lockAccum += dt
		if lockAccum >= 0.2 then
			lockAccum = 0
			enforceLock()
		end
	end
end

--==========================================================================
-- 22. RESET TOTAL Y DESCARGA SEGURA (SHUTDOWN)
--==========================================================================
function resetAll()
	if State.freecam then exitFreecam() end
	if State.lowcam then exitLowcam() end
	if State.fly then exitFly() end
	State.roll = 0
	State.fovTarget = State.fovDefault
	State.fov = State.fovDefault
	State.handheld = false
	State.handheldStrength = 1.0
	State.dof = false
	State.dofManual = false
	State.orbit = false
	State.dolly = false
	State.lockOn = false
	State.lockTarget = nil
	State.lockAnchor = nil
	State.lockIndex = 0
	State.pathPlaying = false
	clearKeyframes()
	restoreOriginal()
	if State.cleanMode then
		setCleanMode(false)
	end
	State.aspect = "16:9"
	State.guides = false
	State.centerDot = false
	State.grain = false
	State.vignette = { enabled = false, color = Color3.fromRGB(0, 0, 0), opacity = 0.45, softness = 0.55 }
	updateOverlay()
	refreshUI()
end

function shutdown()
	if isShutdown then
		return
	end
	isShutdown = true
	pcall(function()
		RunService:UnbindFromRenderStep("VTX_CineUpdate")
	end)
	if State.freecam then
		pcall(exitFreecam)
	end
	if State.lowcam then
		pcall(exitLowcam)
	end
	if State.fly then
		pcall(exitFly)
	end
	if State.cleanMode then
		pcall(setCleanMode, false)
	end
	Cam.unbindFreecamSink()
	for _, conn in ipairs(connections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(connections)
	clearSliderConns()
	pcall(clearWeather)
	pcall(destroyOwnEffects)
	pcall(restoreBaseline)
	for inst, rec in pairs(gameConflict) do
		if inst.Parent ~= nil then
			safeSet(inst, "Enabled", rec.enabled)
		end
	end
	table.clear(gameConflict)
	safeSet(Lighting, "ClockTime", lightingOriginal.ClockTime)
	local cam = Workspace.CurrentCamera
	if cam then
		safeSet(cam, "FieldOfView", savedFov)
	end
	State.timelapse = false
	State.paused = false
	if panelGui then
		pcall(function() panelGui:Destroy() end)
	end
	if overlayGui then
		pcall(function() overlayGui:Destroy() end)
	end
	print("[CineToolkit] Descargado: cámara, personaje, GUI e iluminación original restaurados.")
end

--==========================================================================
-- 23. INICIALIZACIÓN
--==========================================================================
RunService:BindToRenderStep("VTX_CineUpdate", Enum.RenderPriority.Camera.Value + 1, onRender)
refreshUI()
updateOverlay()
if CONFIG.DEFAULTS.applyShaderOnStart then
	setShaderProfile(CONFIG.DEFAULTS.startShader)
end


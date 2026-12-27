# 🎬 Cine Toolkit — Kit de cámara y video para Roblox

**Cine Toolkit** es un LocalScript todo-en-uno para grabar videos cinematográficos en Roblox Studio / tu propia experiencia: cámara libre, cámara baja, vuelo con noclip, tropiezo procedural, "super shaders" por post-procesado, control de hora del día, DOF, viñeta, barras de cine 2.35:1, cámara en mano y un Modo Limpio que quita **todo** el HUD.

No usa assets externos: toda la interfaz y los efectos se crean por código.

---

## 📁 Archivos

| Archivo | Para qué sirve |
|---|---|
| `CineToolkit.client.luau` | Código fuente completo del LocalScript (cópialo y pégalo en Studio). |
| `CineToolkit.rbxmx` | El mismo script empaquetado como archivo de modelo de Studio (arrastrar / Insert from File). |
| `README.md` | Esta guía. |

---

## ⚙️ Instalación en Roblox Studio

1. Abre tu lugar (place) en **Roblox Studio**.
2. En el **Explorador**, ve a `StarterPlayer` → `StarterPlayerScripts`.
3. Elige **una** de estas opciones:
   - **Opción A (archivo):** clic derecho sobre `StarterPlayerScripts` → **Insertar desde archivo...** (*Insert from File...*) → selecciona `CineToolkit.rbxmx`. Aparecerá el LocalScript `CineToolkit` ya dentro.
   - **Opción B (manual):** crea un **LocalScript** dentro de `StarterPlayerScripts`, llámalo `CineToolkit`, borra su contenido y pega todo el contenido de `CineToolkit.client.luau`.
4. **Para los shaders (recomendado):**
   - Selecciona `Lighting` y pon `LightingStyle = Realistic` (o `Technology = Future` en versiones anteriores de Studio).
   - En Studio: **Archivo → Configuración de Studio → Rendimiento/Gráficos** → sube la calidad de gráficos al máximo.
   - El script activa `PrioritizeLightingQuality` en los perfiles Medio y Super Max.
5. Pulsa **F5** (Play / Jugar) o **Play Here** (Jugar aquí) en Studio. En la consola verás:
   `[CineToolkit] Listo. F2 panel · H modo limpio · F free cam · C low cam · V volar · T tropiezo`.
6. Arriba a la izquierda aparece el panel **CINE TOOLKIT**. Para grabaciones limpias pulsa **F2** (oculta el panel) o **H** (Modo Limpio: quita todo el HUD, incluido el panel y el cursor).

> **Consejo de grabación:** activa Modo Limpio (H) + Barras 2.35:1 + DOF Cine + una hora del día bonita, y sal del Modo Limpio con H o F2 cuando termines.

---

## ⌨️ Atajos de teclado

| Tecla | Acción |
|---|---|
| `F2` | Mostrar / ocultar el panel. Si estás en Modo Limpio, sale de él y muestra el panel. |
| `H` | Activar / salir del **Modo Limpio** (oculta todo el HUD). |
| `F` | Activar / salir de **Free Cam**. |
| `C` | Activar / salir de **Low Cam**. |
| `V` | Activar / salir de **Volar**. |
| `T` | **Tropiezo** del personaje. |

Las teclas se ignoran mientras escribes en un `TextBox` o en el chat.

### Free Cam (F)
| Entrada | Acción |
|---|---|
| `W` `A` `S` `D` | Moverte en la dirección en la que miras. |
| `Espacio` / `Ctrl` | Subir / bajar. |
| `Shift` / `Alt` | Turbo (×3) / movimiento preciso (×0.25). |
| `Q` / `E` | Inclinar la cámara (dutch roll), hasta ±55°. |
| `R` | Centrar la inclinación. |
| Ratón | Girar la vista (el cursor se bloquea en el centro). |
| Rueda | Velocidad de movimiento (8–250). |
| `F` | Salir (el personaje te espera donde lo dejaste). |

### Low Cam (C)
| Entrada | Acción |
|---|---|
| Clic derecho + mover ratón | Orbitar alrededor del personaje (mientras mantienes el clic el auto-orbit se pausa). |
| Sin tocar nada | La cámara orbita sola a 15°/s. |
| Rueda | Distancia al personaje (4–45). |
| `W` `A` `S` `D` | Caminar normalmente: la cámara te sigue y se adapta al suelo con raycasts. |
| `C` | Salir. |

### Volar (V)
| Entrada | Acción |
|---|---|
| `W` `A` `S` `D` | Moverte en la dirección de la cámara (ratón para dirigirte). |
| `Espacio` / `Ctrl` | Subir / bajar. |
| `Shift` / `Alt` | Turbo (×2.5) / preciso (×0.3). |
| Rueda | Velocidad de vuelo (20–200), igual que el deslizador del panel. |
| `V` | Salir (también sale solo si mueres o reapareces). |

Volar atraviesa paredes (noclip) y desactiva los controles por defecto para que no te caigas. Free Cam, Low Cam y Volar son excluyentes: activar uno sale de los otros.

---

## 🎛️ El panel

- **Arrastrar:** mantén pulsado el encabezado y mueve el panel donde quieras.
- **Colapsar:** botón `—` de la esquina superior derecha. Queda una burbuja `🎬` que también puedes arrastrar; púlsala para volver a abrirlo.
- **Ocultar:** `F2`.

### Secciones

| Sección | Qué incluye |
|---|---|
| **CÁMARA** | Free Cam (`F`), Low Cam (`C`), deslizador de **FOV 50–120°** (se aplica con suavizado a cualquier cámara) y una línea de ayuda que cambia según el modo activo. |
| **SHADERS · CALIDAD DE IMAGEN** | `Apagado`, `Bajo`, `Medio`, `Super Max`. |
| **HORA DEL DÍA** | `Original`, `Amanecer`, `Mañana`, `Mediodía`, `Atardecer`, `Noche`. Cambia con una transición suave de 1,5 s. |
| **PERSONAJE** | `Volar` (`V`), `Tropiezo` (`T`) y deslizador de **velocidad de vuelo 20–200**. |
| **EXTRAS DE CINE** | `Modo Limpio` (`H`), `Barras 2.35:1`, `DOF Cine`, `Viñeta`, `Cámara en mano (movimiento sutil)`. |
| **Restablecer todo** | Apaga todos los modos y efectos, restaura FOV, hora, iluminación original y deja el panel visible. |

Los botones activos se iluminan en cian.

---

## ✨ Qué hace cada función

### Free Cam
Desacopla la cámara del personaje (`CameraType = Scriptable`), oculta el cursor y bloquea los controles del personaje. Al salir restaura el tipo de cámara, los controles y el cursor.

### Low Cam
Coloca la cámara a unos **1,15 studs sobre el suelo** y a una distancia configurable del personaje, mirando hacia su cabeza. Usa raycasts para saber dónde está el suelo bajo el personaje y bajo la cámara, así que funciona en escaleras, colinas o bordes. El personaje sigue siendo controlable con WASD.

### Super Shaders
Son **post-procesado del cliente** (no modifica el servidor) más ajustes de `Lighting`. Los efectos creados por el script llevan el prefijo `VTX_` para no chocar con los del juego.

| Perfil | Qué añade |
|---|---|
| **Apagado** | Quita los efectos `VTX_` y restaura `Brightness`, `EnvironmentDiffuseScale`, `EnvironmentSpecularScale`, `ExposureCompensation`, `GlobalShadows`, `ShadowSoftness`, `PrioritizeLightingQuality` y la `Atmosphere` original del juego. |
| **Bajo** | Bloom suave (0.45 / 20), ColorCorrection (contraste +0.08, saturación +0.10), brillo +0.15, escalas de entorno 0.5 / 0.6. |
| **Medio** | Bloom (1.0 / 28), SunRays, Atmosphere propia (densidad 0.24, glare 0.18, haze 1.0), ColorCorrection, brillo +0.35, escalas 0.85 / 1.0, exposición +0.04, sombras y `PrioritizeLightingQuality`. |
| **Super Max** | Todo más intenso: Bloom (1.55 / 40), SunRays (0.24), Atmosphere (densidad 0.34, glare 0.36, haze 1.5), ColorCorrection (+0.22 contraste, +0.24 saturación), brillo +0.6, escalas 1.0 / 1.25, exposición +0.08, sombras más definidas. |

- Si el juego ya tiene una `Atmosphere`, el script **la reutiliza y modifica**, guardando sus valores originales para restaurarlos al apagar el shader o cambiar de perfil.
- **Sobre el "RTX":** esto es un look cinematográfico por post-procesado; no es ray tracing real. Para que se acerque más: `LightingStyle = Realistic`/`Future`, materiales con `Metalness`/`Roughness` (PBR), luces `SurfaceLight`/`SpotLight` y calidad gráfica alta.
- Si otro script del juego toca `Lighting` constantemente, los valores pueden bailar; en ese caso apaga el shader (`Apagado`) al terminar.

### Hora del día
Hace un tween de `Lighting.ClockTime` en 1,5 s hacia la hora elegida:

| Botón | ClockTime |
|---|---|
| Amanecer | 6.1 |
| Mañana | 9.5 |
| Mediodía | 12.5 |
| Atardecer | 17.7 |
| Noche | 0.3 |
| Original | La hora que tenía el lugar cuando arrancó el script. |

### Tropiezo (T)
Animación procedural de unos **1,5 s**:
1. Da un traspié hacia delante (0–0.16 s).
2. Cae de bruces (hasta 0.46 s).
3. Rebota y se queda en el suelo (hasta 1.18 s).
4. Se levanta (hasta 1.52 s).

Durante el tropiezo el `HumanoidRootPart` se ancla temporalmente y las articulaciones `Motor6D` (brazos, piernas, cintura, cuello...) se agitan de forma cómica. Al terminar restaura las articulaciones, desancla el personaje y lo deja de pie unos **2,3 studs más adelante** (comprobando el suelo con un raycast). Si estás en el aire hace un traspié corto. No se puede usar mientras vuelas; puedes grabarlo desde Free Cam o Low Cam. Pulsa `T` otra vez a mitad para cancelar (vuelve al punto de partida).

### Volar (V)
Vuelo libre con **noclip** (todas las partes del personaje con `CanCollide = false` mientras dura), `PlatformStand = true` y velocidad aplicada con `AssemblyLinearVelocity`. Los controles por defecto se desactivan para que el personaje no camine. Al salir se restauran colisiones, `PlatformStand`, controles, velocidad y cámara. Si el personaje muere o reaparece, sale del vuelo automáticamente.

### Modo Limpio (H)
Pensado para grabar sin nada de interfaz encima:
- Desactiva **todos** los `CoreGuiType` (incluido `All`) y oculta la topbar.
- Oculta todos los `ScreenGui` del `PlayerGui` del juego (respeta las dos GUIs del kit: panel y overlay).
- Oculta los nombres de los personajes (`Humanoid.DisplayDistanceType = None`), incluidos NPCs.
- Oculta el cursor y el panel.
- Mientras está activo, oculta también las GUIs y humanos que aparezcan después y reaplica el bloqueo de CoreGui cada 0,5 s.
- Al salir restaura el estado previo de cada elemento (qué GUIs estaban activadas, distancia de nombres, CoreGui...).
- **No** oculta las barras 2.35:1 ni la viñeta (para que puedas grabar con ellas).
- No oculta elementos 3D del escenario (por ejemplo `SurfaceGui`/`BillboardGui` colocados en el mundo); sí oculta los nombres estándar de los `Humanoid`.
- Se sale con `H` o con `F2`.

### Extras de cine
- **Barras 2.35:1:** barras negras arriba y abajo calculadas según el tamaño real de la ventana (en 1920×1080 ocupan 131 px cada una; en 1280×720, 88 px). Se recalculan si cambia el tamaño del viewport.
- **Viñeta:** cuatro degradados negro → transparente en los bordes.
- **DOF Cine:** efecto `DepthOfFieldEffect` (`VTX_DOF`). Enfoca automáticamente:
  - En Low Cam: al personaje.
  - En Free Cam: al primer objeto que toque el centro de la cámara (hasta 500 studs; si no toca nada, enfoca lejos).
  - En cámara normal: al personaje.
  El foco se suaviza con el tiempo y es independiente del perfil de shader (puedes usar DOF con el shader apagado).
- **Cámara en mano:** añade un movimiento sutil con ruido Perlin a la cámara en **Free Cam y Low Cam** (no se aplica en vuelo ni en cámara normal).
- **FOV:** deslizador 50–120°, se aplica con suavizado en cualquier modo.
- **Restablecer todo:** sale de todos los modos, apaga shaders/hora/extras, restaura FOV y velocidad de vuelo (60) y devuelve el panel a su sitio (colapsado = no).

---

## ⚠️ Notas importantes

- **Ámbito de uso:** está pensado para **tu propia experiencia o para el playtest de Studio** (va en `StarterPlayerScripts`). No es un ejecutor/exploit para inyectar en juegos de otras personas; hacerlo va contra los Términos de Uso de Roblox. Si publicas tu experiencia, el script solo se ejecuta en el cliente de cada jugador (el tropiezo y el vuelo no se replican a los demás; para grabar video es suficiente).
- **Física del servidor:** en juegos publicados o con física del servidor, el servidor puede corregir el tropiezo/vuelo del cliente. Para grabar usa **Play** (F5) o **Play Here** en Studio.
- **Todo es local:** no guarda datos, no requiere permisos de script y no usa assets externos. Los cambios de shaders, efectos y hora del día ocurren en el cliente mientras corre el juego; no se guardan en tu lugar.
- **Conflictos de teclas:** `H`, `F`, `C`, `V`, `T`, `Q`, `E`, `R` pueden coincidir con controles de tu juego. Como el script está pensado para grabar, elige teclas que no uses en tu gameplay o desactiva el script cuando no grabes.
- **El script controla el FOV** de la cámara cada frame (suavizado hacia el valor del deslizador). Si tu juego cambia el FOV por su cuenta (por ejemplo, al correr), este kit lo sobrescribirá mientras esté activo.
- **Hora del día:** si tu juego mueve `Lighting.ClockTime` por su cuenta (ciclo día/noche), usa `Original` o desactiva ese sistema mientras grabas.

---

## 🛠️ Personalización rápida (dentro de `CineToolkit.client.luau`)

| Qué quieres cambiar | Dónde |
|---|---|
| Colores del panel (cian, fondos, texto) | Tabla `COL` al principio del archivo. |
| Que el vuelo choque con paredes en vez de atravesarlas | `local FLY_NOCLIP = false`. |
| Intensidad de los shaders | Tabla `SHADER_PROFILES` (`low`, `mid`, `max`). |
| Horas de los botones de hora del día | Tabla `TIME_PRESETS`. |
| Altura de la Low Cam | `lowcam.height` (por defecto `1.15`). |
| Distancia inicial de la Low Cam | `lowcam.dist` (por defecto `14`). |
| Ángulo inicial de la Low Cam | `lowcam.angle` en `enterLowcam` (26° respecto a la mirada del personaje). |
| Velocidad inicial de Free Cam | `freecam.speed` (por defecto `50`). |
| Intensidad de la cámara en mano | `handheldCF` (valores `0.10`, `0.08`, `0.006`...). |
| Tamaño de las barras | Constante `2.35` en `updateBars`. |

---

## 🩺 Solución de problemas

| Síntoma | Causa probable / solución |
|---|---|
| No aparece el panel | El LocalScript debe estar en `StarterPlayer → StarterPlayerScripts` (no en Workspace), con `Disabled = false`. Mira la consola (F9) por si hay errores. |
| El panel queda tapado por la interfaz del juego | Pulsa `H` (Modo Limpio) o `F2` para ocultarlo, o arrástralo a otra zona. |
| Los shaders apenas se notan | Sube la calidad gráfica de Studio y pon `LightingStyle = Realistic`/`Future`. Prueba `Super Max` de noche o al atardecer. |
| La hora del día no cambia | Otro script de tu juego está forzando `Lighting.ClockTime`. |
| En Modo Limpio reaparece algo | Algún script del juego reactiva CoreGui; el kit lo vuelve a ocultar cada 0,5 s. Si es una GUI del `PlayerGui` que se crea después, también se oculta automáticamente. |
| El botón «Restablecer todo» no quita algún efecto | Revisa que no haya otro script del juego modificando `Lighting` a la vez. |
| Tropiezo no funciona | Estás en Volar (sal con `V`) o no hay personaje vivo. En el aire hace un traspié corto. |

---

## 🧪 Nota de pruebas

La lógica del script se validó fuera de Studio con un mock de la API de Roblox (servicios, instancias, cámara, raycasts, `Lighting`, señales y UI) y 193 comprobaciones automáticas: activación/desactivación de todos los modos, restauración de estado, perfiles de shader, atmósfera existente, barras/viñeta, Modo Limpio, restablecer todo y casos límite (sin personaje, cancelar tropiezo, entradas ignoradas con TextBox enfocado). Aun así, pruébalo en tu lugar de Studio antes de grabar: la iluminación y la estética final dependen de tu escenario y de la calidad gráfica.

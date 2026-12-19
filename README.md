# scripts-roblox-

Script de Roblox **TSB / NMasterScripts** (	sb_reconstruido.lua): versión final
limpia, comentada y potenciada del script original de *The Strongest Battlegrounds*.

## Archivos del repositorio

| Archivo | Descripción |
|---|---|
| 	sb_reconstruido.lua | **Versión final.** Reimplementación en español de toda la lógica y la interfaz del script original, organizada en secciones numeradas con las constantes de configuración (TIMING, LIMITS), la paleta (COLORS) y el estado (state) centralizados. Incluye HUD de FPS/red, panel moderno minimizable y todos los módulos activos. |
| README.md | Documentación de funciones, controles e historial de cambios. |

	sb_reconstruido.lua pasa la comprobación de sintaxis de Lua 5.1.

La copia de referencia del script original desofuscado (	sb_desofuscado_fiel.lua y

eferencia/) se conserva fuera de este repositorio, en ../tsb_original/.

## Qué hace el script

Es un **hub/cheat para Roblox** (orientado a juegos tipo *The Strongest
Battlegrounds*) con una interfaz `ScreenGui` llamada `NMasterScripts`. La
interfaz se rediseñó con un estilo oscuro moderno y ligero: panel con degradado
y esquinas redondeadas que se puede **minimizar** a su cabecera, icono, filas de
toggle clicables con efecto hover y switches animados, HUD tipo píldora para
FPS/red que se puede **arrastrar libremente** y tarjeta de objetivo con barra de
vida. Los cuadros usan fondos semitransparentes (panel, filas, HUD y tarjetas)
con bordes suaves para que la interfaz no tape la partida de forma brusca y las
barras de vida sobre la cabeza son simples y compactas. Sus funciones, tal como
aparecen en el código recuperado (sin los antiguos contadores de daño por
golpes, que se eliminaron), son:

### Analíticas Visuales
- **AntiLag de Rendimiento**: desactiva sombras globales y niebla, pone
  `Brightness = 1.2` y `ClockTime = 14`, desactiva `PostEffect`,
  `SunRaysEffect`, `BloomEffect`, `BlurEffect`, `DepthOfFieldEffect` y
  `ColorCorrectionEffect`; apaga decoración y olas del terreno; recorre todos
  los descendientes de `Workspace` para quitar sombras/reflectancia, desactivar
  partículas (`ParticleEmitter`, `Trail`, `Smoke`, `Fire`, `Sparkles`) y poner
  `RenderFidelity = Performance` en `MeshPart`; baja la calidad gráfica a
  `Level01`, aplica `setfpscap(360)` si existe y optimiza también los objetos
  nuevos mediante `DescendantAdded`.
- **Hitbox Visualizer**: crea una esfera `TrueHTBX` (9.5×9.5×9.5 studs) dentro
  de cada personaje, siguiendo su `HumanoidRootPart`. Se pinta **roja** solo
  cuando el enemigo está en **Death Counter** (el contraataque de Saitama:
  etiquetas/valores/atributos `DeathCounter`/`Counter` o la animación
  correspondiente), **azul** si está atacando (animaciones `punch`, `m1`,
  `combo`, `strike`, `hit`, `attack` o prioridad `Action2/3/4`) y **clara** en
  el resto. No se enrojece al recibir un golpe ni por `ForceField` o `iframe`.
- **Shadow ESP (Marcador)**: crea un anillo neón rojo `ShadowESP` en una
  carpeta `NMaster_ShadowESP` de `Workspace` (no es hijo del personaje). Se
  coloca **al ras de los pies** calculando la parte más baja del cuerpo, por lo
  que también sigue al enemigo cuando sale volando. Se actualiza con suavizado
  (`Lerp` 0.7), se pega al instante si se aleja más de 10 studs y tiene un
  pulso suave de transparencia.
- **Barras de vida (ESP)**: sobre la cabeza de cada personaje crea un
  `BillboardGui` `HeadHealth` simple y compacto (barra redondeada de
  104×16 px, sin borde ni contorno, con porcentaje entero); verde (>50 %),
  amarilla (>25 %) o roja (≤25 %).
- **Panel de objetivo**: muestra el objetivo activo del auto cam de Cam Lock
  en una tarjeta ligera con `OBJETIVO: NOMBRE`, el
  porcentaje `VIDA: xx.x%` y una barra de vida; se oculta al desactivar el
  bloqueo o quedarse sin objetivo activo (con un respaldo de 6 s sin
  actualizarse). Ya no se dispara por daño ni existe la barra de contadores
  MAX/ACT.
- **Monitor FPS / Red (HUD)**: recuadro siempre visible arriba a la izquierda,
  **arrastrable** con el ratón para colocarlo donde quieras, y además integrado
  en la cabecera del panel. Los FPS se calculan con frames reales entre muestras
  de 1 s (`os.clock()`), con un decimal, y se muestran en rojo si son ≤30. La
  red se muestra en milisegundos de ida y vuelta (`GetNetworkPing() × 1000`,
  redondeado) y en rojo si es ≥150 ms.

### Tácticas de Movimiento
- **Salto Aéreo (Tecla R)**: fija la velocidad vertical del
  `HumanoidRootPart` a 75 manteniendo la horizontal.
- **Extensión de Dash CFrame**: al pulsar Q, tras 0.12 s ejecuta un dash
  **tipo doble dash**: reparte 12 studs en dos impulsos de 6 studs. Cada impulso
  dura 0.14 s con curva ease-out (arranca rápido y frena de forma natural) y
  entre ambos hay una pausa breve de 0.05 s, como pulsar el dash dos veces. Usa
  el `deltaTime` real de cada frame (el total no cambia con los FPS) y sigue la
  dirección de movimiento actual (`MoveDirection` o, si es cero, el
  `LookVector`).
- **Speed Bypass (Sutil)**: suma `MoveDirection * 0.06` por frame a 60 FPS
  (3.6 studs/s, la mitad de velocidad que la versión anterior de 0.12) a la
  CFrame mientras el personaje se mueve y está vivo, escalado con el
  `deltaTime` real para no depender de los FPS.

### Lógica de Combate
- **Cam Lock & Kill Aura**: el toggle **Cam Lock & Kill Aura** del panel
  enciende o apaga el módulo. Al encenderlo arranca el **auto cam del script
  original**: la cámara bloquea y sigue automáticamente al enemigo vivo **más
  cercano dentro de 60 studs** (`killAuraAutoRange`), **esté delante o detrás**
  (también fuera de pantalla). Muestra el indicador `OBJETIVO BLOQUEADO` sobre
  su cabeza, el panel de objetivo y el estado
  `AUTO: NOMBRE · CLICK DERECHO PARA SOLTAR`.
  - **Click derecho activa o desactiva el bloqueo de cámara** sin apagar el
    módulo, en cualquier punto de la pantalla (aunque el cursor esté encima del
    enemigo bloqueado): desactivarlo deja la cámara libre al instante
    (`CAM LIBRE · CLICK DERECHO PARA ACTIVAR`), suelta el objetivo y oculta el
    panel de objetivo; un nuevo click reactiva el auto cam sobre el más
    cercano. Un antirrebote de 150 ms evita que un mismo click cuente dos
    veces.
  - **Nunca se atasca en un solo objetivo**: mientras el bloqueo está activo,
    cada frame se recalcula el enemigo vivo más cercano dentro de 60 studs. Si
    el actual muere, desaparece, se aleja o aparece otro más cercano, el
    objetivo cambia automáticamente (si el jugador muere, el bloqueo se
    conserva y se reanuda al reaparecer).
  - **Cámara**: se ejecuta después de la cámara de Roblox (`BindToRenderStep`
    con prioridad `Camera + 1`), apunta a la cabeza del objetivo con una
    pequeña predicción de su velocidad y suaviza la orientación con un vector
    de dirección propio (`camLockDir`) mediante interpolación angular
    exponencial (42/s, sin retardo residual y válida también para giros de
    180° cuando el objetivo está detrás), sin mover la posición de la cámara.
    Con click izquierdo mantenido a ≤16 studs, orienta el personaje hacia el
    objetivo (comportamiento del script original).
  - Estados del panel: `CAM APAGADA · ACTIVA EL TOGGLE` (módulo apagado),
    `CAM LIBRE · CLICK DERECHO PARA ACTIVAR` (módulo encendido, bloqueo
    desactivado con click derecho), `AUTO: NOMBRE · CLICK DERECHO PARA SOLTAR`
    (auto cam activo con objetivo) y `BLOQUEO ACTIVO · SIN OBJETIVOS EN RANGO`
    (auto cam activo sin enemigos a ≤60 studs).
- **Anti-Combo (Mantener E)**: mientras se mantiene E con el toggle activo,
  ancla el `HumanoidRootPart` (`Anchored = true`) y lo desancla al soltar.

### Controles
- **Botón X**: destruye la interfaz (para ocultar el panel sin cerrar nada se
  usa el botón `−`).
- **Botón − / +**: minimiza el panel a su cabecera (sin estorbar la vista) y lo
  restaura; conserva la posición del panel.
- **Arrastrar panel**: mueve la ventana principal.
- **Arrastrar cuadro de FPS / Red**: coloca el HUD de rendimiento donde quieras.
- **Toggle "Cam Lock & Kill Aura"**: enciende o apaga el módulo. Al encenderlo
  arranca el **auto cam**, que bloquea y sigue automáticamente al enemigo vivo
  más cercano dentro de 60 studs (delante o detrás), como en el script original.
- **Click derecho**: con el módulo encendido, activa o desactiva el bloqueo de
  cámara: desactivarlo libera la cámara al instante; reactivarlo vuelve a
  seguir automáticamente al enemigo vivo más cercano. El módulo sigue encendido
  en ambos casos.
- **R / Q / mantener E**: salto aéreo, dash y anti-combo (si sus toggles están
  activos).
- Los antiguos atajos de contadores de daño (**click izquierdo / 1 / 2 / 3 / 4
  / G**) se eliminaron junto con la barra MAX/ACT.

## Historial de cambios

1. Se clonó el repositorio y se confirmó que el único contenido era `tsb.lua`
   ofuscado con WeAreDevs v1.0.0.
2. Se ejecutó el desofuscador estático
   `Melodieshusband/WeAreDevs-Prometheus-Deobfuscator` (en Python).
3. Se corrigieron dos bugs del desofuscador que afectaban a este script:
   - los escapes decimales de strings Lua sin padding (`\30` + dígito se
     fusionaban en otro byte), corregidos a `\ddd` de 3 dígitos;
   - la tabla interna `_slots` se convertía en variables locales, lo que
     impedía resolver correctamente los upvalues reenviados a closures hijas.
4. Con ambas correcciones el desofuscador resolvió **50 funciones, 49 closures
   levantadas, 0 sin levantar y 0 slots sin resolver**.
5. Se implementó en Python el mismo descifrador de strings del script (PRNG
   con estado `{}` y tabla de 256 caracteres, clave por string, feedback de
   bytes) y se sustituyeron **todas** las llamadas cifradas por su texto plano
   (incluidas las que estaban separadas en asignaciones intermedias).
6. Se repararon los artefactos `_T_1`/`_T_2` del levantado (eran los
   parámetros `arg1`/`arg2` de las funciones) y se generó la versión fiel.
7. A partir de la versión fiel se escribió `tsb_reconstruido.lua`, comentado
   en español.
8. Se reorganizó la versión limpia en secciones numeradas, con utilidades
   comunes (`rgb`, `fmt1`, `clamp`, `create`, `clearTable`), constantes de
   tiempos y límites (`TIMING`, `LIMITS`), paleta centralizada (`COLORS`) y un
   único bucle de renderizado que despacha los sistemas activos.
9. Se añadieron mejoras de precisión: fijado de objetivo de Cam Lock con
   rangos de 150/60/16 studs, sincronización del toggle y un monitor de
   rendimiento con FPS reales y red en ms (los contadores de daño MAX/ACT se
   añadieron y después se eliminaron a petición).
10. Se corrigió Cam Lock & Kill Aura: el bloqueo de cámara se ejecuta después
    de la cámara de Roblox (`Camera + 1`), el toggle del panel enciende y
    apaga el módulo y el click derecho fija/suelta el objetivo bajo el cursor
    sin activar ni desactivar el módulo; se limpian conexiones, interfaz y
    marcadores de la ejecución anterior al volver a ejecutar el script.
11. Se ajustó la parte visual y se modernizó toda la interfaz: la hitbox solo
    se pinta roja con el Death Counter de Saitama (no al golpear ni con
    ForceField/iframe), el Shadow ESP es un anillo al ras de los pies que sigue
    al enemigo también en el aire, y se rediseñaron el panel, los toggles, el
    HUD de FPS/red, el panel de objetivo, las barras de vida y el indicador de
    objetivo fijado.
12. Se pulió la lógica de combate y la transparencia: la cámara apunta a la
    cabeza con predicción de velocidad y suavizado (`Lerp`), el objetivo se
    valida por vida, existencia y distancia y la selección por click prioriza
    distancia en pantalla y real. Panel, filas, HUD, tarjetas, barras y marcador
    usan fondos y bordes más transparentes.
13. Ronda final de ajustes: la cámara usa seguimiento exponencial rápido (sin
    retardo), se añadió el seguimiento automático del enemigo más cercano a
    ≤60 studs cuando no hay objetivo fijado, se eliminaron los contadores de
    daño por golpes y sus atajos, el panel se puede minimizar, el cuadro de
    FPS/Red se puede arrastrar, las barras de vida y la tarjeta de objetivo se
    simplificaron y el Speed Bypass bajó a la mitad (0.12 → 0.06).
14. Se separó el encendido del módulo del bloqueo de cámara: el toggle solo
    activa/desactiva el módulo y deja la cámara libre; el **click derecho**
    activa o desactiva el bloqueo. La cámara gira suavemente hacia el objetivo
    usando interpolación angular (sirve también para giros de 180°). El dash
    pasó a ser un **doble dash** de dos impulsos suaves con ease-out y
    `deltaTime` real, y el Speed Bypass escala con `deltaTime`.
15. Se corrigió el bloqueo que se quedaba atascado en un solo objetivo: se
    eliminó la selección por cursor (radio de 190 px) y los estados
    fijado/automático que hacían que un click derecho cerca del enemigo
    bloqueado lo fijara de forma permanente. Ahora el click derecho solo
    alterna el bloqueo y, mientras está activo, cada frame se elige al enemigo
    vivo más cercano dentro de 60 studs (delante o detrás).
16. Se restauró el **auto cam del script inicial**: al encender el toggle del
    módulo la cámara vuelve a bloquear y seguir automáticamente al enemigo vivo
    más cercano a ≤60 studs (delante o detrás), sin selección manual por cursor
    ni estados fijados. El click derecho activa o desactiva el bloqueo (cámara
    libre / auto cam) sin apagar el módulo y sin poder atascarse: el objetivo
    se recalcula cada frame y cambia solo al morir, alejarse o aparecer otro más
    cercano. El resto de sistemas (HUD de FPS/Red arrastrable, Speed Bypass a
    0.06 con `deltaTime`, doble dash, panel minimizable, hitbox, Shadow ESP,
    barras de vida, AntiLag y Anti-Combo) se mantiene igual.

## Limitaciones y advertencias

- **La ofuscación es destructiva**: se perdieron nombres originales,
  comentarios y ciertas asignaciones intermedias. La versión "fiel" es una
  aproximación muy cercana, no una copia byte a byte del código original.
- En el código levantado faltaban algunos incrementos que sí estaban en los
  bloques originales (por ejemplo, el avance vertical `y = y + 35` al crear
  cada fila de toggle); en la versión limpia se restauraron con valores
  coherentes para que la interfaz funcione.
- El script original incluía ramas anti-manipulación (`Tamper Detected!`,
  bucles y comprobaciones aleatorias con errores inducidos). Se omitieron en la
  versión limpia porque eran parte de la protección del ofuscador, no de la
  funcionalidad.
- **No se ha probado en Roblox Studio**: las pruebas realizadas son de sintaxis
  Lua 5.1 y de ejecución simulada con un mock de Roblox de los sistemas
  modificados (hitbox/Death Counter, Shadow ESP a los pies y en el aire,
  Cam Lock con auto cam al encender el toggle (siguiendo al más cercano delante
  o detrás), activación/desactivación del bloqueo por click derecho (también
  con el cursor sobre el enemigo bloqueado), cambio automático de objetivo al
  morir/alejarse/acercarse, objetivo detrás con giro de 180°, minimizado del
  panel, arrastre del HUD de FPS, Speed Bypass, dash de dos impulsos con
  ease-out, barras de vida simples, interfaz y limpieza al reejecutar).
- Es un script de trampas: su uso puede violar los términos de Roblox y
  provocar el baneo de la cuenta. Úsalo únicamente en pruebas propias.

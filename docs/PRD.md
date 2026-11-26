# PRD — ControlMac

## 1. Contexto y problema

En casa hay un emisor IR WiFi Tuya ("Control Remoto Capital") que maneja la TV, el aire acondicionado y el parlante.
Hoy se usa desde la app Smart Life en el celular: es lenta, depende de la nube de Tuya y no está a mano cuando se está en la Mac.
Además, el control original del parlante está roto, así que hoy el parlante solo se puede manejar vía el emisor.

Se busca una app nativa de macOS, siempre accesible desde la barra de menú, que controle los tres aparatos **por red local**
(sin nube), de forma rápida y con una interfaz al estilo del Centro de Control de macOS.

La viabilidad técnica ya fue validada (ver `docs/DECISIONS.md` y `scripts/ir_lab.py`): los tres aparatos responden a
comandos enviados desde la Mac al emisor por LAN.

## 2. Usuarios objetivo

- **Un único usuario:** el dueño de la Mac, en su casa. Uso personal, sin distribución ni App Store.
- Necesidades: prender/apagar y ajustar TV, aire y parlante sin agarrar el celular ni los controles; automatizar
  combinaciones frecuentes y horarios del aire.

## 3. Objetivos del producto

1. Cualquier comando habitual (volumen, prender aire, cambiar temperatura) se ejecuta en **≤ 2 clics** desde la barra de menú.
2. El aparato reacciona en **< 1 segundo** desde el clic (en condiciones normales de WiFi).
3. **Cero dependencia de la nube de Tuya** en el uso diario: funciona sin internet, con la Mac y el emisor en la misma red.
4. El panel se siente nativo de macOS (animaciones suaves, modo claro/oscuro, materiales translúcidos).

## 4. Features — MVP

### Feature 1: Panel en la barra de menú
- Descripción: ícono en la barra superior que abre un panel interactivo estilo Centro de Control, con una sección por aparato.
  La app no tiene ícono en el Dock.
- Criterios de aceptación:
  - [ ] Al hacer clic en el ícono se abre el panel; al hacer clic afuera se cierra.
  - [ ] El panel muestra secciones para TV, Aire y Parlante.
  - [ ] Respeta modo claro/oscuro del sistema.
  - [ ] La app puede iniciarse automáticamente al prender la Mac (opción activable).

### Feature 2: Control de la TV Samsung
- Descripción: botones para las funciones de uso diario.
- Criterios de aceptación:
  - [ ] Encender/apagar, volumen +/−, mute, canal +/−.
  - [ ] Navegación: flechas, OK, volver, home, menú, salir.
  - [ ] Fuente/entrada (source).
  - [ ] Cada botón da feedback visual inmediato al tocarlo.

### Feature 3: Control del aire Midea
- Descripción: control completo del estado del aire. El protocolo (Coolix) envía el estado entero en cada comando, así
  que la app mantiene el "último estado enviado".
- Criterios de aceptación:
  - [ ] Encender/apagar.
  - [ ] Modo: frío, calor, seco, ventilación, automático.
  - [ ] Temperatura 17–30 °C con control tipo dial/slider.
  - [ ] Velocidad de ventilador: auto, 1, 2, 3.
  - [ ] Aletas verticales: botón "Swing" (activa/desactiva el movimiento automático) y botón "Mover aletas"
        (cada toque mueve la aleta un paso; mantenerlo apretado repite el paso).
  - [ ] El panel muestra el último estado enviado y lo recuerda al reabrir la app.

### Feature 4: Control del parlante Logitech Z607
- Criterios de aceptación:
  - [ ] Encender/apagar, volumen +/−, mute.
  - [ ] Bluetooth, siguiente, anterior.
  - [ ] Mantener apretado volumen +/− repite el comando mientras se sostiene.

### Feature 5: Escenas
- Descripción: botones que ejecutan una secuencia de comandos sobre varios aparatos.
  Ejemplo: "Modo peli" = prender TV + prender parlante + aire frío 24 °C.
- Criterios de aceptación:
  - [ ] Crear, editar, renombrar y borrar escenas desde la app.
  - [ ] Una escena es una lista ordenada de comandos, con pausa configurable entre pasos.
  - [ ] Las escenas aparecen como botones en el panel y se ejecutan con un clic.
  - [ ] Si un paso falla, la escena avisa cuál falló.

### Feature 6: Programaciones
- Descripción: ejecutar un comando o una escena automáticamente a una hora determinada.
  Ejemplo: "apagar el aire todos los días a las 2:00".
- Criterios de aceptación:
  - [ ] Crear, editar, activar/desactivar y borrar programaciones.
  - [ ] Hora + días de la semana (o una sola vez).
  - [ ] La acción puede ser un comando individual o una escena.
  - [ ] Funciona mientras la Mac esté encendida (incluida tapa cerrada enchufada); la limitación se informa en la UI.
  - [ ] Notificación de macOS cuando se ejecuta una programación (opcional por programación).

### Feature 7: Estado de conexión con el emisor
- Descripción: el emisor IR a veces "se duerme" (ahorro de energía WiFi) y no responde al primer intento.
- Criterios de aceptación:
  - [ ] Reintento automático transparente si el primer envío falla.
  - [ ] Indicador en el panel si el emisor no responde, con mensaje claro.
  - [ ] Encuentra el emisor en la red aunque cambie de IP.

## 5. Features — Post-MVP

- **Siri y app Atajos de macOS:** comandos y escenas disponibles por voz y en Atajos.
- **Widgets de escritorio / Centro de Notificaciones.**
- **"Aprender" tecla desde la app:** grabar un código del control original con un botón (hoy existe en `scripts/ir_lab.py`).
- **Atajos de teclado globales** (descartados para el MVP por decisión del usuario).
- **Bloquear internet al emisor** desde el router (D-003, no es parte de la app).

## 6. Integraciones externas

- **Emisor IR Tuya** (categoría `wnykq`, protocolo Tuya local 3.3, DPS 201) en la LAN. Requiere `device id` + `local key`,
  ya obtenidos y guardados localmente.
- **Nube de Tuya:** **no** se usa en la app. Solo se usó una vez para obtener la key y los códigos del parlante.
- **macOS:** barra de menú, notificaciones, inicio automático.

## 7. Restricciones y decisiones técnicas conocidas

- Plataforma: macOS 26 en Apple Silicon (M5). App nativa en **Swift + SwiftUI**. Requiere Xcode.
- Uso personal: sin App Store, sin cuenta de desarrollador paga (firma local).
- Códigos IR (validados, ver `docs/DECISIONS.md`):
  - TV: Samsung32, device 7 — generados.
  - Aire: Coolix — generados por estado.
  - Parlante: NEC 0x8070 — generados; encendido con código grabado.
- El IR es unidireccional: la app **no puede saber** el estado real de los aparatos (si la TV está prendida, etc.).
  Solo conoce lo último que envió.
- La `local key` es un secreto: se guarda fuera del código fuente y fuera de git.

## 8. Milestones

| Milestone | Features incluidas | Criterio de completitud | Estado |
|-----------|-------------------|------------------------|--------|
| M1 — Núcleo de comunicación | F7 + envío de comandos | La app nativa manda un comando a cada aparato y estos responden | ✅ Casi completo (ver abajo) |
| M2 — Panel | F1, F2, F3, F4 | Se controlan TV, aire y parlante desde la barra de menú | ✅ Completo (validado por el usuario) |
| M3 — Escenas | F5 | Se crea "Modo peli" y funciona con un clic | 🧪 Implementado, falta probar con el usuario |
| M4 — Programaciones | F6 | Se programa "apagar aire 2:00" y se ejecuta solo | ⏸ En pausa (ver D-006) |

### Estado de M1 (al 2026-11-25)

- ✅ Paquete Swift `app/ControlCore` + herramienta de terminal `cmc`.
- ✅ Validado en hardware con código Swift nativo (0,2–0,3 s por comando):
  TV (vol±), aire (estado no grabado frío 22 °C, apagar, swing, mover aletas), parlante (vol+, encendido).
- ✅ Tests automáticos (`swift test`): 18/18 pasan.
- ⏳ F7 — búsqueda del emisor por UDP si cambia de IP. Alternativa/complemento: reservar IP fija en el router.
- ✅ F7 — indicador de estado de conexión en el panel (hecho en M2).

### Estado de M2 (al 2026-11-26)

- ✅ Panel en la barra de menú con un **living dibujado**: se toca la TV, el aire o el parlante y se abre su control.
- ✅ Cada control tiene su propio aspecto: TV (control oscuro con aro de navegación), aire (control blanco con
  visor LCD de 7 segmentos que muestra el último estado enviado), parlante (disco con aro de volumen).
- ✅ TV: se agregaron "Canales" (lista lateral, Samsung 107) y "Guía" (pantalla de guía, Samsung 79), validados.
- ✅ Ajustes: importar `devices.json`, local key en el llavero, abrir al iniciar sesión.
- ⏳ Pendiente: copiar la app a /Applications antes de activar "Abrir al iniciar sesión".

### Estado de M3 (al 2026-11-26)

- 🧪 Escenas implementadas: se **graban** usando los controles (los botones anotan, no envían), se editan
  (nombre, ícono, orden, repeticiones, pausas) y aparecen como botones debajo del living.
- ✅ TV: encender (Samsung 153) y apagar (152) separados, validados. Las escenas usan esos en lugar del alternar.
- ⏳ Falta probarlas en uso real con el usuario.

## 9. Preguntas abiertas

1. ~~Modos del aire~~ → **Resuelto:** frío, calor, seco, ventilación y automático; ventilador auto/1/2/3.
2. ~~Swing~~ → **Resuelto:** swing automático `B26BE0` (alternar) y paso de aleta `B20FE0` (grabado), ambos validados.
   La app no puede saber si el swing quedó activo ni la posición real de las aletas.
3. ~~TV — encendido/apagado separados~~ → **Resuelto:** 153/152 validados; se usan en escenas.
4. **Comunicación con el emisor:** reimplementar el protocolo Tuya en Swift (app autocontenida) vs. reusar el script Python como servicio auxiliar. Se decide en `/arch`.

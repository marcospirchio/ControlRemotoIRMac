# Arquitectura Técnica — ControlMac

App nativa de macOS en la barra de menú que controla TV, aire y parlante enviando códigos IR a un emisor Tuya por red local.
Basada en `docs/PRD.md`. Decisiones de dominio IR validadas en `docs/DECISIONS.md`.

## Stack tecnológico

| Capa | Tecnología | Versión |
|------|-----------|---------|
| Lenguaje | Swift | 6.x (Strict Concurrency) |
| UI | SwiftUI (`MenuBarExtra` estilo `.window`) | macOS 26 SDK |
| Red | Network.framework (`NWConnection` TCP, `NWListener`/UDP) | sistema |
| Cifrado | CommonCrypto (AES-128-ECB) + CryptoKit (MD5) | sistema |
| Persistencia | Archivos JSON (`Codable`) en Application Support | — |
| Secretos | Keychain (Security.framework) | sistema |
| Inicio automático | `SMAppService.mainApp` (ServiceManagement) | sistema |
| Notificaciones | UserNotifications | sistema |
| Tests | Swift Testing (`import Testing`) | Xcode 26 |
| Proyecto | XcodeGen (`project.yml` → `.xcodeproj`) | 2.x (Homebrew) |
| Laboratorio / herramientas | Python 3 + tinytuya (`scripts/`) | ya existente |

**Desvío del stack por defecto (Java/TS):** el PRD pide una app nativa de barra de menú, fluida y sin dependencias.
SwiftUI es la única opción que da `MenuBarExtra`, materiales nativos, `SMAppService` y (post-MVP) App Intents/Siri.
**Cero dependencias de terceros** en la app: todo lo necesario está en los frameworks del sistema.

## Estructura de carpetas

```
ControlMac/
├── app/
│   ├── project.yml                    ← definición XcodeGen (el .xcodeproj se genera, no se versiona)
│   ├── ControlMac/
│   │   ├── App/
│   │   │   ├── ControlMacApp.swift    ← @main, MenuBarExtra, Settings scene
│   │   │   ├── AppEnvironment.swift   ← composición: crea y conecta servicios (DI manual)
│   │   │   └── Info.plist             ← LSUIElement = YES (sin ícono en el Dock)
│   │   ├── Core/
│   │   │   ├── Tuya/
│   │   │   │   ├── TuyaClient.swift       ← actor: conexión TCP persistente, envío, heartbeat, reintentos
│   │   │   │   ├── TuyaFrame.swift        ← armado/parseo de paquetes 55AA (protocolo 3.3)
│   │   │   │   ├── TuyaCrypto.swift       ← AES-128-ECB PKCS7 con CommonCrypto
│   │   │   │   └── TuyaDiscovery.swift    ← escucha UDP 6666/6667 para encontrar la IP del emisor
│   │   │   ├── IR/
│   │   │   │   ├── IRSignal.swift         ← [UInt16] pulsos en µs (mark, space, mark, ...)
│   │   │   │   ├── TuyaIRCodec.swift      ← pulsos ⇄ base64 (uint16 little-endian) + payload "send_ir"
│   │   │   │   ├── NECEncoder.swift
│   │   │   │   ├── Samsung32Encoder.swift
│   │   │   │   └── CoolixEncoder.swift    ← estado del aire → 24 bits → pulsos
│   │   │   ├── Devices/
│   │   │   │   ├── DeviceCommand.swift    ← enum Codable de todos los comandos posibles
│   │   │   │   ├── TVKey.swift / SpeakerKey.swift / ACState.swift
│   │   │   │   └── IRCodeCatalog.swift    ← DeviceCommand → IRSignal (encoders + códigos grabados)
│   │   │   ├── Execution/
│   │   │   │   └── CommandExecutor.swift  ← actor: cola serial, ejecuta comandos y escenas
│   │   │   ├── Persistence/
│   │   │   │   ├── JSONStore.swift        ← lectura/escritura atómica genérica
│   │   │   │   └── KeychainStore.swift
│   │   │   └── Scheduling/
│   │   │       └── Scheduler.swift        ← evalúa programaciones, escucha wake del sistema
│   │   ├── Features/
│   │   │   ├── Panel/        ← PanelView (contenedor), ConnectionBadge
│   │   │   ├── TV/           ← TVSection, DPad
│   │   │   ├── AirConditioner/ ← ACSection, TemperatureDial, ModePicker
│   │   │   ├── Speaker/      ← SpeakerSection, RepeatButton (mantener apretado)
│   │   │   ├── Scenes/       ← SceneStore (@Observable), ScenesBar, SceneEditorView
│   │   │   ├── Schedules/    ← ScheduleStore (@Observable), ScheduleListView, ScheduleEditorView
│   │   │   └── Settings/     ← SettingsView: emisor (id/IP/key), importar devices.json, inicio automático
│   │   └── Resources/
│   │       ├── Assets.xcassets
│   │       └── learned_codes.json  ← códigos crudos (encendido del parlante). No es secreto.
│   └── ControlMacTests/
│       ├── NECEncoderTests.swift / Samsung32EncoderTests.swift / CoolixEncoderTests.swift
│       ├── TuyaIRCodecTests.swift / TuyaFrameTests.swift / TuyaCryptoTests.swift
│       └── SchedulerTests.swift
├── scripts/                     ← laboratorio Python (ir_lab.py), generación de vectores de test
└── docs/
```

**Ajuste en implementación (M1):** lo que no depende de UI vive en un paquete Swift local
`app/ControlCore/` (`Sources/ControlCore/{IR,Tuya,Devices}` + `Tests/ControlCoreTests`), que la app importa.
Así se compila y prueba con `swift build`/`swift test` sin abrir Xcode. Incluye la herramienta de terminal `cmc`
(`swift run --package-path app/ControlCore cmc tv volUp`, desde la raíz) para probar contra el hardware real.
Execution, Persistence y Scheduling se agregan a ese paquete cuando se implementen.

**Ajuste en implementación (M2):** el panel abre en un living dibujado (`Features/Panel/LivingRoomView`);
cada aparato abre su propio control con estética distinta (`TV/TVRemoteView`, `AirConditioner/ACRemoteView`,
`Speaker/SpeakerRemoteView`). Las teclas comparten `RemoteKey` (envío + repetición al mantener). El estado vive en
`App/AppModel` (`@Observable`, compone `TuyaClient` + `CommandExecutor`). `JSONStore`, `KeychainStore`,
`CommandExecutor` y la importación de `devices.json` están en `ControlCore`. `learned_codes.json` se toma de `scripts/`.

**Capas** (equivalente a controller → service → repository):
`Features (Views + Stores @Observable)` → `CommandExecutor` → `IRCodeCatalog` → `TuyaClient` → red.
Las vistas nunca hablan con `TuyaClient` directo.

## Modelo de datos

Todo se persiste como JSON en `~/Library/Application Support/ControlMac/`. No hay base de datos.

#### BlasterConfig — `blaster.json`
| Campo | Tipo | Restricciones | Descripción |
|-------|------|--------------|-------------|
| deviceId | String | requerido | `<device-id>` |
| host | String | requerido | última IP conocida (`<ip-del-emisor>`) |
| protocolVersion | String | `"3.3"` | otras versiones fuera de alcance |
| localKey | — | **Keychain**, no en JSON | servicio `ControlMac.tuya`, cuenta = deviceId |

#### DeviceCommand (enum Codable)
| Caso | Payload | Ejemplo |
|------|---------|---------|
| `tv(TVKey)` | power, powerOn, powerOff, volUp, volDown, mute, chUp, chDown, up, down, left, right, ok, back, home, menu, exit, source, guide, channelList | `.tv(.volUp)` |
| `speaker(SpeakerKey)` | power, volUp, volDown, mute, bluetooth, next, previous | `.speaker(.mute)` |
| `ac(ACState)` | estado completo | `.ac(ACState(power: true, mode: .cool, temp: 24, fan: .three))` |
| `acAction(ACAction)` | swing, louverStep | `.acAction(.louverStep)` |

#### ACState — `ac_state.json` (último estado enviado)
| Campo | Tipo | Restricciones |
|-------|------|--------------|
| power | Bool | |
| mode | enum `cool, heat, dry, fan, auto` | |
| temperature | Int | 17…30 |
| fan | enum `auto, one, two, three` | en modo `dry`/`auto` Coolix fuerza fan auto |

#### Scene — `scenes.json`
| Campo | Tipo | Restricciones | Descripción |
|-------|------|--------------|-------------|
| id | UUID | PK | |
| name | String | 1…30 chars | "Modo peli" |
| symbol | String | SF Symbol | "film" |
| steps | [SceneStep] | ≥ 1 | ordenados |

**SceneStep:** `command: DeviceCommand`, `delayAfterMs: Int` (0…10 000, default 400).

#### Schedule — `schedules.json`
| Campo | Tipo | Restricciones | Descripción |
|-------|------|--------------|-------------|
| id | UUID | PK | |
| name | String | | "Apagar aire" |
| action | enum `command(DeviceCommand)` / `scene(UUID)` | escena debe existir | |
| hour, minute | Int | 0…23, 0…59 | hora local (America/Argentina/Buenos_Aires vía `TimeZone.current`) |
| repeat | enum `once(Date)` / `weekly(Set<Weekday>)` | weekly no vacío | |
| enabled | Bool | | |
| notify | Bool | | notificación al ejecutarse |
| lastRun | Date? | | evita doble ejecución |

### Relaciones
`Schedule.action.scene` → `Scene.id`. Al borrar una escena referenciada, la UI pide confirmación y desactiva las programaciones afectadas.

## "API" interna — Servicios

No hay API REST: es una app local. Contratos entre capas:

| Servicio | Método | Descripción |
|---------|--------|-------------|
| `CommandExecutor` (actor) | `run(_ command: DeviceCommand) async throws` | resuelve señal y envía; actualiza `ACState` si aplica |
| | `run(_ scene: Scene) async throws(SceneError)` | ejecuta pasos en orden con delays; reporta paso fallido |
| `IRCodeCatalog` | `signal(for: DeviceCommand) throws -> IRSignal` | encoders o código grabado |
| `TuyaClient` (actor) | `sendIR(_ signal: IRSignal) async throws` | arma payload DPS 201 y lo envía |
| | `status: AsyncStream<ConnectionStatus>` | `.connected / .connecting / .unreachable(Error)` |
| `Scheduler` | `start()`, `reload()` | timer al próximo minuto + `NSWorkspace.didWakeNotification` |

## Protocolo Tuya 3.3 (lo que implementa `TuyaClient`)

- TCP a `host:6668`. Paquete:
  `000055AA | seq(4) | cmd(4) | len(4) | payload | crc32(4) | 0000AA55`, big-endian.
  `len` = largo de payload + 8. CRC32 sobre todo lo anterior al CRC.
- Comando `CONTROL = 7`. Payload = `"3.3"` + 12 bytes `0x00` + `AES-128-ECB-PKCS7(localKey, json)`.
- JSON: `{"devId": id, "uid": id, "t": "<unix seg>", "dps": {"201": "<json string>"}}`
- Valor de DPS 201 (string JSON):
  `{"control":"send_ir","head":"","key1":"1<base64 de pulsos>","type":0,"delay":300}`
- Base64 de pulsos: cada duración en µs como `uint16` little-endian, concatenadas.
- Heartbeat: `cmd = 9`, payload vacío (sin cifrar), cada 10 s mientras la app corre.
- Vectores de referencia: generarlos con `tinytuya` desde `scripts/` y fijarlos en los tests.

## Codificación IR

| Aparato | Encoder | Parámetros | Vector de test (validado en hardware) |
|---------|---------|-----------|--------------------------------------|
| TV | Samsung32 | address 7; header 4500/4500, bit 560, uno 1690, cero 560 | power (cmd 2) → `E0E040BF` |
| Parlante | NEC extendido | address `0x8070`; header 9000/4500 | vol_up (cmd 199) → `010EE31C`, mute (185) → `010E9D62` |
| Parlante (power) | grabado | `learned_codes.json` | — |
| Aire | Coolix (24 bits, cada byte + su inverso, trama repetida 2 veces) | header ≈4570/4570, bit ≈545, uno ≈1600, cero ≈545, gap entre tramas ≈4570 (medido en la captura) | frío/24 °C/fan 3 → `B2 3F 40` |

Coolix — comandos especiales (no son estado): apagar `B27BE0`; swing automático `B26BE0` (alternar, 2 tramas, validado);
paso de aleta vertical `B20FE0` (grabado del control real; una posición por envío; **una sola trama**).
La tabla exacta de modo/temperatura/ventilador se toma de IRremoteESP8266 (`ir_Coolix.cpp`) y se valida con el vector capturado.

## Integraciones externas

### Emisor IR Tuya (LAN)
- **Para qué:** emitir todos los códigos IR.
- **Cómo:** TCP propietario Tuya 3.3 (ver arriba). Descubrimiento por UDP broadcast en 6666 (texto plano) y 6667 (cifrado AES-ECB con clave `MD5("yGAdlopoPVldABfn")`); se compara `gwId` con `deviceId` y se actualiza `host`.
- **Credenciales:** `localKey` en Keychain. Se carga desde Settings (pegado manual o "Importar devices.json" de `scripts/`).

### Nube de Tuya
- **No se usa en la app.** Solo herramientas de una vez en `scripts/`.

## Variables de entorno requeridas

Ninguna. Es una app de escritorio: la configuración vive en Settings + Keychain.
Archivos con secretos de `scripts/` (`tinytuya.json`, `devices.json`) siguen fuera de git (`scripts/.gitignore`).

## Decisiones técnicas documentadas

### ADR-1: Reimplementar el protocolo Tuya en Swift (no usar Python como servicio)
- **Decisión:** `TuyaClient` nativo con Network.framework + CommonCrypto.
- **Por qué:** app autocontenida (sin Python instalado ni proceso auxiliar), arranque instantáneo, menos piezas que fallen. El protocolo 3.3 es chico (~200 líneas) y tenemos `tinytuya` como referencia y generador de vectores de test.
- **Descartadas:** servidor Python local (dos procesos, gestión de ciclo de vida, Python como dependencia); llamar `ir_lab.py` por `Process` (lento, ~300 ms de arranque por comando).

### ADR-2: Conexión TCP persistente con heartbeat
- **Decisión:** mantener una conexión abierta con heartbeat cada 10 s; reconectar con backoff (0.5 s, 1 s, 2 s; máx. 3 intentos por comando).
- **Por qué:** en la prueba el emisor "se durmió" y no respondió al primer intento. Una conexión viva lo mantiene despierto y baja la latencia por debajo de 1 s (objetivo del PRD).
- **Descartadas:** conexión por comando (handshake + riesgo de emisor dormido en cada clic);
  heartbeat solo con el panel abierto (primer clic lento, programaciones menos confiables). Confirmado por el usuario.

### ADR-3: Códigos generados en código, no grabados
- **Decisión:** encoders por protocolo; solo el encendido del parlante como código crudo.
- **Por qué:** validado en hardware; el aire necesita cientos de combinaciones imposibles de grabar.

### ADR-4: Persistencia en JSON, secretos en Keychain
- **Decisión:** `Codable` + archivos JSON con escritura atómica; `localKey` en Keychain.
- **Por qué:** volumen de datos mínimo (decenas de registros), un solo usuario. SwiftData/Core Data no aportan nada acá.

### ADR-5: Programaciones dentro de la app
- **Decisión:** `Scheduler` en proceso; timer al próximo minuto + re-evaluación al despertar la Mac.
- **Por qué:** suficiente para "mientras la Mac esté prendida" (PRD). Sin daemons ni launchd.
- **Comportamiento con Mac dormida:** si una programación se perdió por menos de **10 min**, se ejecuta al despertar; si pasó más, se omite y (si `notify`) se avisa. Evita que el aire se prenda horas tarde.

### ADR-6: XcodeGen para el proyecto
- **Decisión:** `app/project.yml` versionado; el `.xcodeproj` se genera con `xcodegen generate`.
- **Por qué:** permite crear y modificar el proyecto desde la terminal (y desde Claude Code) sin editar el `.pbxproj` a mano; diffs legibles en git.
- **Descartada:** proyecto creado a mano en Xcode (cambios opacos en `.pbxproj`).

### ADR-7: Firma local, sin sandbox de App Store
- **Decisión:** firma "Sign to Run Locally" / Apple ID personal gratuito; App Sandbox activado solo con `com.apple.security.network.client` y `network.server` (para UDP).
- **Por qué:** uso personal (PRD). macOS pedirá permiso de **Red local** la primera vez: hay que aceptarlo.

## Edge cases y consideraciones importantes

- **Permiso de Red local (macOS 15+):** sin aceptarlo, TCP/UDP a la LAN falla silenciosamente → `Info.plist` necesita `NSLocalNetworkUsageDescription`; la UI debe explicar el error si se deniega.
- **Emisor inalcanzable por ARP (observado en M1):** a veces la Mac recibe los broadcasts UDP del emisor pero
  la conexión TCP falla con `Host is down` (entrada ARP `incomplete`) durante 30 s o más; luego se resuelve solo.
  Mitigación: conexión persistente (ADR-2) + reintentos; si persiste, reservar IP fija en el router.
  A seguir midiendo con la app corriendo.
- **Emisor dormido / caído:** reintentos de ADR-2; si fallan, `ConnectionBadge` en rojo y el botón tocado muestra error (no se "traga" el clic).
- **Cambio de IP:** si la conexión falla, `TuyaDiscovery` escucha ~10 s; si encuentra el `gwId`, actualiza `host` y reintenta. Recomendado: reservar IP fija en el router.
- **Key inválida (emisor reseteado):** el emisor cierra la conexión o responde basura → error específico "La local key cambió, volvé a importarla".
- **Estado IR unidireccional:** la app muestra "último enviado", nunca "estado real". El aire con `power: false` envía `B27BE0` (apagar); con `power: true` envía el estado completo.
- **Comandos concurrentes:** `CommandExecutor` serializa; un clic durante una escena se encola detrás.
- **Repetición (mantener apretado):** `RepeatButton` reenvía cada ~200 ms mientras se mantiene, máx. 30 repeticiones.
- **Coolix en modos dry/auto:** el ventilador se fuerza a auto; la UI deshabilita el selector de ventilador en esos modos.
- **Swing y paso de aleta:** comandos sueltos sin estado; no se guardan en `ACState` (la app no sabe si el swing quedó activo). En la UI es un `RepeatButton` (mantener apretado = varios pasos).
- **Escenas con TV:** usar `powerOn`/`powerOff` discretos (Samsung data 153/152) si se validan en M1; si no, `power` (toggle) con advertencia.
- **Zona horaria:** usar `Calendar.current`; DST irrelevante hoy en Argentina pero el cálculo no debe asumir offsets fijos.

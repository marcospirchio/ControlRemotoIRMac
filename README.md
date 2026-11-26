# ControlRemotoIRMac

App nativa para macOS (SwiftUI + Xcode) que vive en la barra de menú y controla la TV, el aire acondicionado
y el parlante por infrarrojo, a través de un emisor IR Tuya. Funciona **100% por red local**: después de la
configuración inicial no depende de la nube de Tuya.

<p align="center">
  <img src="docs/images/living.png" alt="Living con la TV, el aire y el parlante" width="320">
  <img src="docs/images/tv.png" alt="Control de la TV" width="220">
</p>
<p align="center">
  <img src="docs/images/aire.png" alt="Control del aire con visor LCD" width="320">
  <img src="docs/images/parlante.png" alt="Control del parlante" width="320">
</p>

## Qué hace

- **Panel en la barra de menú** con un living dibujado: tocás la TV, el aire o el parlante y se abre su control.
- **Un control distinto por aparato:**
  - **TV Samsung:** encendido, fuente, volumen, canales, aro de navegación, inicio, menú, lista de canales y guía.
  - **Aire Midea:** visor LCD con el último estado enviado, modos (frío, calor, seco, ventilación, automático),
    temperatura 17–30 °C, ventilador, swing y paso de aletas.
  - **Parlante Logitech Z607:** encendido, volumen, mute, bluetooth y pistas.
- Mantener apretado repite el comando (volumen, flechas, aletas).
- Indicador de conexión con el emisor y reintentos automáticos si no responde.
- Abrir al iniciar sesión (opcional).

## Cómo funciona

```
SwiftUI (panel)  →  CommandExecutor  →  IRCodeCatalog  →  TuyaClient  →  emisor IR (LAN, TCP 6668)
                                         (genera el código IR)  (protocolo Tuya 3.3, AES)
```

- Los códigos IR **se generan** a partir del protocolo de cada aparato (Samsung32, NEC extendido y Coolix);
  solo el encendido del parlante es un código grabado (`scripts/learned_codes.json`).
- El protocolo local de Tuya 3.3 está reimplementado en Swift con Network.framework y CommonCrypto.
  Sin dependencias de terceros.
- La local key del emisor se guarda en el llavero de macOS.

Detalle completo en [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) y decisiones en [`docs/DECISIONS.md`](docs/DECISIONS.md).

## Requisitos

- macOS 15 o superior y Xcode 16 o superior.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).
- Un emisor IR universal Tuya / Smart Life (categoría `wnykq`) en la misma red.
- Python 3 con [`tinytuya`](https://github.com/jasonacox/tinytuya), solo para obtener la local key una vez.

## Puesta en marcha

1. **Obtener la local key del emisor** (una sola vez):
   ```sh
   cd scripts
   python3 -m venv .venv && .venv/bin/pip install tinytuya
   .venv/bin/python -m tinytuya wizard
   ```
   Genera `scripts/devices.json`, que **no se versiona** (contiene la key).
2. **Compilar y abrir la app:**
   ```sh
   cd app
   xcodegen generate
   open ControlMac.xcodeproj   # ⌘R para ejecutar
   ```
3. En el panel: **Ajustes… → Importar devices.json** y aceptar el permiso de **Red local**.

### Herramienta de terminal

Para probar contra el hardware sin abrir la app (desde la raíz del repo):

```sh
swift run --package-path app/ControlCore cmc tv volUp
swift run --package-path app/ControlCore cmc ac cool 22 two
swift run --package-path app/ControlCore cmc speaker mute
```

### Tests

```sh
cd app/ControlCore && swift test
```

Los vectores de prueba se generaron con `tinytuya` y se validaron contra los aparatos reales.

## Adaptarlo a tus aparatos

Los códigos están en `app/ControlCore/Sources/ControlCore/Devices/IRCodeCatalog.swift`. Para otra TV Samsung
suele alcanzar con lo que hay; para otras marcas hay que agregar su encoder o grabar los códigos con
`scripts/ir_lab.py learn <aparato> <tecla>`.

## Estado

- ✅ M1 — Núcleo de comunicación
- ✅ M2 — Panel en la barra de menú
- ⏳ M3 — Escenas ("Modo peli": varios comandos con un clic)
- ⏳ M4 — Programaciones (por ejemplo, apagar el aire a las 2:00)

## Licencia

[MIT](LICENSE)

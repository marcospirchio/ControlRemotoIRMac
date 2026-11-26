# Decisiones técnicas — ControlMac

## D-001 · Control local (LAN) del emisor IR Tuya — DECIDIDO

- La Mac habla directo con el emisor IR (`<ip-del-emisor>`, protocolo Tuya 3.3) vía `tinytuya`.
- La cuenta de Tuya IoT se usa **una sola vez** para obtener la `local key`. Después no se depende de la nube.
- Si el emisor se resetea o se re-vincula en Smart Life (cambio de router/WiFi), la key cambia y hay que volver a correr `tinytuya wizard`.
- ⚠️ **Pendiente (usuario):** el Access Secret del proyecto cloud en Tuya IoT se mostró en texto plano al correr el wizard.
  Regenerarlo o borrar el proyecto cloud (ya no se necesita: key y códigos están guardados localmente).

## D-002 · Códigos IR generados + grabación como respaldo — DECIDIDO

- Samsung TV UN50AU7000: protocolo Samsung32, device 7. **Validado** (vol_up generado funciona).
- Midea MSBI-12H-01F: protocolo **Coolix** (no Midea). **Validado** con una grabación del control original:
  `B2 3F 40` = frío, 24 °C, ventilador máximo. Los estados se generan, no se graban.
  Validado también un estado no grabado (frío 22 °C).
  Swing automático = `B26BE0` (alternar; el visor muestra on/off; validado).
  Paso de aleta vertical = `B20FE0` (grabado; un paso por envío; se envía 1 sola trama; validado).
- Logitech Z607: códigos de Z906 y Z5500 **no funcionan** y el control original está roto.
  Se recuperaron (una sola vez, vía API "IR Control Hub") los códigos que Smart Life tenía grabados:
  NEC extendido, dirección `0x8070` (mute 185, bluetooth 186, next 175, previous 174, vol+ 199, vol- 200).
  `power` no sigue ese patrón → se usa el código crudo guardado en `scripts/learned_codes.json`.

## D-004 · Emisor IR "dormido" para la red local — EN OBSERVACIÓN

- Observado al estrenar la app (2026-11-26): el emisor anunciaba su presencia por UDP pero no contestaba ARP
  (`Host is down`, entrada `incomplete`) durante más de 2 minutos. Un comando desde Smart Life (vía nube) lo despertó
  y desde ahí la app conectó.
- Mitigación actual: la app mantiene la conexión TCP abierta con heartbeat cada 10 s (ADR-2).
- **Si se repite:** fijar la entrada ARP en la Mac (`arp -s <ip-del-emisor> <mac-del-emisor>`, persistida con un
  LaunchDaemon) y reservar IP fija al emisor en el router. **Descartado:** despertarlo por la nube de Tuya (D-001).

## D-005 · Escenas: se graban, no se arman con formularios — DECIDIDO

- Crear una escena = tocar "+ Nueva escena" y usar los controles normalmente. Mientras se graba, los botones
  **no envían** nada (elegido por el usuario): así se puede armar "Apagar todo" con todo prendido.
- Al grabar, los cambios seguidos del aire se guardan como un solo paso (estado final) y el mismo botón repetido
  como un paso con repeticiones (`SceneRecorder`).
- El encendido de la TV en una escena pregunta "¿encender o apagar?" y usa los códigos discretos 153/152.
- El home no crece: la fila de escenas reemplaza a los botones TV / Aire / Parlante (redundantes con el living).

## D-006 · Programaciones sin depender de que la Mac esté despierta — EN DEFINICIÓN

El usuario no quiere que la Mac tenga que estar siempre prendida. Alternativas evaluadas (2026-11-26):

1. **Timer propio del aire (Coolix TIMER):** la app envía "apagar/prender en X horas" y el aire cuenta solo.
   Sin Mac ni nube. Limitación: horas/medias horas relativas, no hora exacta. **Primera opción** (a validar
   grabando el botón TIMER del control original).
2. **Automatizaciones de Smart Life:** funcionan sin Mac, pero dependen de la nube de Tuya (contradice D-001). Plan B.
3. **Despertar programado de macOS (`pmset`):** la Mac se despierta a la hora, ejecuta y se vuelve a dormir.
   Requiere permiso de administrador; a probar con la tapa cerrada.
4. **Raspberry Pi 5 (el usuario ya tiene una):** servicio siempre prendido en la LAN que ejecute las programaciones.
   Lo más confiable; **postergado por decisión del usuario**. Si se retoma: correr la lógica de `ControlCore`
   en Linux (reemplazar Network.framework/CommonCrypto) o reutilizar `scripts/ir_lab.py`, y que la app de la
   Mac solo edite las programaciones.

## D-003 · Bloquear internet al emisor IR desde el router — PENDIENTE (opcional)

**Idea:** una vez obtenida la local key, bloquearle la salida a internet al emisor IR desde el router (por MAC o IP fija), dejándolo solo en la red local.

**A favor:**
- Corte total con la nube de Tuya: privacidad, sin telemetría.
- Tuya no puede empujar actualizaciones de firmware que cambien la key o rompan el control local.
- El control desde la Mac sigue funcionando igual (es 100% LAN).

**En contra:**
- Deja de funcionar desde la app Smart Life (celular, fuera de casa, Alexa/Google si estuvieran vinculados).
- Conviene reservarle IP fija en el DHCP del router para que la app la encuentre siempre.

**Cuándo hacerlo:** después de validar que todo funciona local desde la Mac.

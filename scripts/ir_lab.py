"""Laboratorio IR: prueba códigos generados y graba los que fallen.

Uso:
  python ir_lab.py list                         → muestra perfiles y teclas
  python ir_lab.py send <perfil> <tecla>        → manda un código generado
  python ir_lab.py learn <aparato> <tecla>      → graba del control original (30 s)
  python ir_lab.py replay <aparato> <tecla>     → reenvía un código grabado

Requiere devices.json (lo genera `python -m tinytuya wizard`).
"""

import json
import sys
from pathlib import Path

from tinytuya.Contrib.IRRemoteControlDevice import IRRemoteControlDevice as IR

BASE_DIR = Path(__file__).parent
DEVICES_FILE = BASE_DIR / "devices.json"
LEARNED_FILE = BASE_DIR / "learned_codes.json"

# Perfiles candidatos. Cada uno: protocolo, dirección y {tecla: comando}.
PROFILES = {
    # Logitech Z906 — NEC extendido, device 2 / subdevice 160 (gist pladaria)
    "logitech_z906": {
        "protocol": "nec",
        "address": (2 << 8) | 160,
        "keys": {
            "power": 128, "input": 8, "mute": 234, "level": 10,
            "vol_up": 170, "vol_down": 106, "effect": 14,
            "input1": 4, "input2": 130, "input3": 12, "input4": 140,
            "input5": 2, "aux": 66, "test": 1,
        },
    },
    # Logitech Z5500 — NEC, device 8 (IRDB)
    "logitech_z5500": {
        "protocol": "nec",
        "address": 8,
        "keys": {
            "power": 16, "mute": 22, "vol_up": 26, "vol_down": 14,
            "effect": 29, "setup": 31, "optical": 11, "coax": 12,
            "direct": 10, "test": 5,
        },
    },
    # Logitech Z607 — NEC extendido 0x8070, decodificado de los códigos que Smart Life
    # tenía grabados. "power" no sigue este patrón: usar el grabado (replay logitech_z607 power).
    "logitech_z607": {
        "protocol": "nec",
        "address": 0x8070,
        "keys": {
            "mute": 185, "bluetooth": 186, "next": 175, "previous": 174,
            "vol_up": 199, "vol_down": 200,
        },
    },
    # Samsung TV — protocolo Samsung32, device 7
    "samsung_tv": {
        "protocol": "samsung",
        "address": 7,
        "keys": {
            "power": 2, "source": 1, "vol_up": 7, "vol_down": 11, "mute": 15,
            "ch_up": 18, "ch_down": 16, "menu": 26, "home": 121,
            "up": 96, "down": 97, "left": 101, "right": 98, "ok": 104,
            "back": 88, "exit": 45,
        },
    },
}

ENCODERS = {"nec": IR.nec_to_pulses, "samsung": IR.samsung_to_pulses}


def connect() -> IR:
    if not DEVICES_FILE.exists():
        sys.exit("Falta devices.json: corré primero `python -m tinytuya wizard`.")
    devices = json.loads(DEVICES_FILE.read_text())
    blaster = next(d for d in devices if d.get("category") == "wnykq")
    return IR(blaster["id"], blaster.get("ip") or "Auto", blaster["key"],
              version=float(blaster.get("version") or 3.3),
              control_type=1, connection_timeout=5, connection_retry_limit=2)


def generated_code(profile_name: str, key: str) -> str:
    profile = PROFILES[profile_name]
    pulses = ENCODERS[profile["protocol"]](profile["address"], profile["keys"][key])
    return IR.pulses_to_base64(pulses)


def load_learned() -> dict:
    return json.loads(LEARNED_FILE.read_text()) if LEARNED_FILE.exists() else {}


def main() -> None:
    args = sys.argv[1:]
    if not args or args[0] == "list":
        for name, profile in PROFILES.items():
            print(f"{name}: {', '.join(profile['keys'])}")
        for appliance, keys in load_learned().items():
            print(f"[grabado] {appliance}: {', '.join(keys)}")
        return

    command, target, key = args[0], args[1], args[2]
    if command == "send":
        print(connect().send_button(generated_code(target, key)))
    elif command == "learn":
        print("Apuntá el control original al emisor y apretá la tecla…")
        code = connect().receive_button(timeout=30)
        if not isinstance(code, str):
            sys.exit(f"No se recibió código: {code!r}")
        learned = load_learned()
        learned.setdefault(target, {})[key] = code
        LEARNED_FILE.write_text(json.dumps(learned, indent=2))
        print(f"Guardado {target}.{key}")
    elif command == "replay":
        print(connect().send_button(load_learned()[target][key]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()

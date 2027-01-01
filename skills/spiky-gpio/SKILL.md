---
name: spiky-gpio
description: Read, pulse and switch named GPIO pins on Spiky's own board, such as buttons, switches, relays, buzzers and LEDs. Use when the user asks about or wants to trigger a device wired to a GPIO pin. For I2C or SPI devices use the hardware skill instead.
---

# Spiky GPIO

Run these with the exec tool from the workspace directory:

```
sh skills/spiky-gpio/scripts/gpio.sh list
sh skills/spiky-gpio/scripts/gpio.sh read NAME
sh skills/spiky-gpio/scripts/gpio.sh pulse NAME MILLISECONDS
sh skills/spiky-gpio/scripts/gpio.sh on NAME [SECONDS]
sh skills/spiky-gpio/scripts/gpio.sh off NAME
sh skills/spiky-gpio/scripts/gpio.sh status NAME
```

- `list` shows the configured pins. Run it first; never guess a pin name.
- `read` prints `on` or `off` for an input pin.
- `pulse` (mode=out) turns an output on for the given time, then off again.
- `on` and `off` (mode=switch) set a pin, such as a relay, and keep it that way.
- `on` takes an optional time in whole seconds, 1 to 86400 (24 hours), then turns
  the pin off by itself. Convert minutes and hours to seconds. If the user gives no
  time, leave it out: the pin stays on until `off`. Do not invent a time.
- A new `on` or `off` replaces any earlier timer. A restart of the Pi, or of picoclaw, can undo the setting.
- `status` shows how a switch was last set and any time left.

## Rules

1. Before every `pulse`, tell the user the pin and duration and wait for a yes.
   Before every `on`, name the pin and the time, or say it stays on until turned
   off, and wait for a yes. `off` needs no confirmation.
2. Use only this script for GPIO. Do not call `gpioset` directly.
3. Do not edit `pins.conf`. If a pin is missing, ask the user to add it.
4. If a command fails, report its error. Do not claim the device changed.
   Success means the pin was driven, not that the device responded.

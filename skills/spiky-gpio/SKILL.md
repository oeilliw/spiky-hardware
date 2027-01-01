---
name: spiky-gpio
description: Read and pulse named GPIO pins on Spiky's own board, such as buttons, switches, relays, buzzers and LEDs. Use when the user asks about or wants to trigger a device wired to a GPIO pin. For I2C or SPI devices use the hardware skill instead.
---

# Spiky GPIO

Run these with the exec tool from the workspace directory:

```
sh skills/spiky-gpio/scripts/gpio.sh list
sh skills/spiky-gpio/scripts/gpio.sh read NAME
sh skills/spiky-gpio/scripts/gpio.sh pulse NAME MILLISECONDS
```

- `list` shows the configured pins. Run it first; never guess a pin name.
- `read` prints `on` or `off` for an input pin.
- `pulse` turns an output on for the given time, then off again.

## Rules

1. Before every `pulse`, tell the user the pin and duration and wait for a yes.
2. Use only this script for GPIO. Do not call `gpioset` directly.
3. Do not edit `pins.conf`. If a pin is missing, ask the user to add it.
4. If a command fails, report its error. Do not claim the device changed.
   A successful pulse means the pin was driven, not that the device responded.

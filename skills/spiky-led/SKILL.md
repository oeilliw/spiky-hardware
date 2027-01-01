---
name: spiky-led
description: Control the onboard activity (ACT) LED on Spiky's own Raspberry Pi. Use when the user asks to turn Spiky's light or LED on or off, blink it, check it, or return it to normal.
---

# Spiky onboard LED

Run one of these with the exec tool from the workspace directory:

```
sh skills/spiky-led/scripts/led.sh on
sh skills/spiky-led/scripts/led.sh off
sh skills/spiky-led/scripts/led.sh blink COUNT
sh skills/spiky-led/scripts/led.sh auto
sh skills/spiky-led/scripts/led.sh status
```

- `blink` takes 1 to 20 (use 5 if the user gives no number), then restores the previous state.
- `auto` gives the LED back to the system as its normal status light.
- This LED is harmless, so no confirmation is needed.
- Run the command every time you are asked; do not answer from memory.
- Reply with one short line based on the output. If it fails, report the error
  and do not claim the LED changed.

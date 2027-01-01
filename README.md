# Spiky hardware

[picoclaw](https://github.com/sipeed/picoclaw) skills for Spiky, an agent on a
Raspberry Pi Zero W:

- `spiky-led` controls the onboard LED.
- `spiky-gpio` reads, pulses and switches GPIO pins.

## Install on the Pi

Log in as the user that runs picoclaw (`pico_runner`), then:

```
mkdir -p ~/projects && cd ~/projects
git clone https://github.com/oeilliw/spiky-hardware.git
cd spiky-hardware
sh tools/setup-led.sh    # once; asks for the sudo password
sh tools/install.sh
sudo reboot              # once, so picoclaw picks up its new permissions
```

`setup-led.sh` adds the user to the `gpio` group and lets that group control the
LED. `install.sh` copies the skills to `~/.picoclaw/workspace/skills`. For another
location, run `SPIKY_WORKSPACE=/path sh tools/install.sh`.

Then message Spiky: "Use your spiky-led skill to blink your LED 5 times".

## Update

Commit and push from your computer. Then, on the Pi:

```
cd ~/projects/spiky-hardware && git pull --ff-only && sh tools/install.sh
```

Or, on your computer, copy `.env.example` to `.env` and run the VS Code task
**Spiky: update from GitHub** (Terminal > Run Task).

## GPIO pins

Add pins to `skills/spiky-gpio/pins.conf`, then update. Edit them here, not on the
Pi: installing overwrites the copy in the workspace. `sh tools/probe.sh` on the Pi
reports its GPIO lines. The skill needs the `gpiod` package.

`gpio.sh` enforces the pin list and pulse time limits. Pins with mode `switch`,
such as a relay, stay on until turned off, or for a set time with
`gpio.sh on NAME SECONDS`. Restarting the Pi, or
picoclaw, can undo the setting. The "ask first" and "do not edit pins.conf" rules are
only instructions to the model, so do not wire up anything where an unexpected switch-on could be dangerous.

## Tests

`sh tests/run.sh` needs no hardware.

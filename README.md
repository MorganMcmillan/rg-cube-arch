# Omarchy on the Anbernic RG CubeXX

`build.sh` makes an SD card image: [TekNix](https://github.com/Yuki-init/teknix) (Arch Linux ARM for handhelds)
with the Omarchy desktop added. **It works on an RG CubeXX** (December 2026, image built from commit `4164b03`).

| Tested and working | Not yet checked |
|---|---|
| Booting from the SD card | Sound |
| Keyboard input | Analog sticks |
| Internet access and Claude Code | Bluetooth |
| | Sleep and wake |
| | Game console mode's emulators and PortMaster |

Each build installs the newest packages, so keep an image that works.

## Build

Push to GitHub. The "Build CubeXX image" workflow runs on an ARM machine. Download the `omarchy-rgcubexx`
artifact from the workflow run and unzip it.

## Install

1. Keep the original card. Write `omarchy-rgcubexx.img.xz` to a spare card (32 GB recommended) with balenaEtcher.
2. Put it in the TF1 slot and turn the device on. It starts in game console mode.
3. To start Omarchy, pick Desktop Mode under Tools, or run `teknix-mode desktop`.

Omarchy is keyboard driven, so connect a USB or Bluetooth keyboard first. Without one, restart the device to get
back to game console mode.
Default passwords are `alarm`/`alarm` and `root`/`root`. Change them.

## Claude Code

Connect to the internet, open a terminal and run:

```bash
su -
pacman -S claude-code
exit
claude
```

The device has about 1 GB of RAM, well under Claude Code's stated 4 GB, so close other apps first.

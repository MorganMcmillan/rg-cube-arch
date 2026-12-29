# Omarchy on the Anbernic RG CubeXX

`build.sh` makes an SD card image: [TekNix](https://github.com/Yuki-init/teknix) (Arch Linux ARM for handhelds)
with the Omarchy desktop added. **Experimental: not yet tested on a CubeXX.**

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

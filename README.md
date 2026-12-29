# crt-emberglass

![Princess Crown title screen](screenshots/princess-crown-title.png)

| | |
|---|---|
| ![Princess Crown](screenshots/princess-crown.png) | ![1944](screenshots/1944.png) |
| ![Alpha Mission II](screenshots/alpha-mission-ii.png) | ![Cannon Spike](screenshots/cannon-spike.png) |

A warm, glowing CRT shader for RetroArch, built for small 640x480 handhelds. It was made and tuned on an Anbernic RG405M, where it holds full speed on everything tested so far, from SNES to Dreamcast.

You get composite video softness, scanlines, a shadow mask, slightly misaligned colour guns, a curved tube, and light that scatters inside the glass. Dark scenes are brightened automatically.

Dark glows are dithered to 6 bits per colour. Cheap handheld screens can't show the in-between shades, so a normal soft glow turns into visible rings on black.

## Install

1. In RetroArch, set the video driver to `vulkan` or `glcore`.
2. Get the slang shaders with Online Updater > Update Slang Shaders. Emberglass uses a colour table that comes with them.
3. Copy the contents of `crt/` into `shaders/shaders_slang/crt/`.
4. With a game running, open Shaders > Load Preset and pick one from the table.
5. Use Save Preset > Save Core Preset to keep it for that system.

## Presets

| Preset | Good for |
|---|---|
| `crt-emberglass` | Most consoles |
| `crt-emberglass-rgb` | Arcade and Dreamcast. No composite blur, so it's sharper |
| `crt-emberglass-blend` | Mega Drive and other games that use dithering for transparency |
| `crt-emberglass-blend-bright` | The same, brighter |
| `crt-emberglass-bright` | Default look, brighter |

## Seeing rings around bright logos?

Check your handheld's display settings. On the RG405M, having Settings > Display > Colors & contrast on Automatic contrast brings the rings back. Set it to Standard. It won't show up in screenshots, so judge it on the real screen.

## Good to know

- Only tested on the RG405M, with the Vulkan driver.
- It's designed for 640x480. It should load at higher resolutions, but the mask and fringe sizes are in screen pixels and will look finer.

## Credits

- The composite video filter is based on crt-maximus-royale by DigiDwrf (GPL).
- The scanlines and mask follow crt-hyllian by Hyllian (MIT).
- The Sony Wega colour table is part of libretro's slang-shaders and isn't included here.

Licensed under GPL-2.0-or-later.

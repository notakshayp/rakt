# Last Light for Windows

Launch **LastLight.exe** from the extracted folder. Leave both DXBC files and
`shaders.json` next to it. The game needs Windows x64, an AVX2 processor,
a Direct3D 12 adapter with Shader Model 5.1 and the
[Microsoft Visual C++ x64 runtime](https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist).
This local build is unsigned.

Steer toward the flashing buoy. Slow down near it and press **Space** within
six metres. The distance appears in the title bar. A green light confirms the
rescue.

| Action | Keyboard or mouse | XInput |
| --- | --- | --- |
| Forward, reverse, turn | W, S, A, D | Left stick or D-pad |
| Look | Drag with the left mouse button, or use the arrows | Right stick |
| Center view | C | B |
| Rescue | Space | A |
| Sunset or night | N | Y |
| Start again | R | Back |
| Quit | Esc or close the window | |

Switching to another window pauses the boat and sound. If there is no audio
device, the game continues silently.

Run `LastLight.exe --demo` for a muted automatic rescue. It exits with code 0
after 480 ticks, 480 presented frames and a rescue at tick 390. Closing the
window or pressing Esc early exits with code 1 and reports `demo cancelled`.

Use `LastLight.exe --capture pictures` to save six reference images, the route
and device report. Add `--adapter 1` to request the second DXGI adapter.

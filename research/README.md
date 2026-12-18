# Research notes and evidence

These are excerpts from the diagnosis on 2026-12-18. Full logs remain on the test
machine; paths have been shortened to `<user>` where needed.

| File | What it shows |
|---|---|
| [trace-cross-original.txt](trace-cross-original.txt) | CrossOver 26.3 + Tacview via Steam. The recording loads (`2,337 complex objects`), 3D models load, then the app is closed. No load error. |
| [trace-cross-bundled-sample.txt](trace-cross-bundled-sample.txt) | CrossOver 26.3 + Tacview's own bundled `flight-01.txt.acmi` — same failure, so it is not specific to the user's ACMI. |
| [trace-cross-wgl-failure.txt](trace-cross-wgl-failure.txt) | `WINEDEBUG=+wgl` from CrossOver 26.3: `0x31b3` is rejected, `Failed to create driver context`. |
| [trace-whisky-wine-noerror-context.txt](trace-whisky-wine-noerror-context.txt) | The same Tacview binary under Whisky's Wine 11.23: `no_error 1` context is created, `2.1 Metal - 91.7`. |
| [trace-whisky-wine-success.txt](trace-whisky-wine-success.txt) | Tacview's own trace under Wine 11.23: prints OpenGL info, loads Escalation (`2,337 complex objects`) and Heartland (`1,405 complex objects`). |
| [wgl-context-attributes.md](wgl-context-attributes.md) | Attribute table, upstream Wine bug 60492, links. |
| [system-info.txt](system-info.txt) | Versions, machine, engine hash. |
| [file-notes.md](file-notes.md) | What was found about the two `.tmp.acmi` files and the Finder alias on the Desktop. |

## Reproduction in one paragraph

1. Launch Tacview 1.9.6.200 Demo (Steam AppID 1174860) with CrossOver 26.3 in the
   Steam bottle.
2. File → Open → choose **any** ACMI, including Tacview's bundled
   `AddOns/Lua Tutorial 12 - IsPlaneInside/flight-01.txt.acmi`.
3. The title bar shows the file name but the body is blank white, and one Wine thread
   uses about half a core. The Tacview trace has already reported `Loaded ... acmi file`.
4. Launching the same `Tacview64.exe` with a Wine build that accepts
   `WGL_CONTEXT_OPENGL_NO_ERROR_ARB` (Wine 11.23 from Whisky) draws the tracks, map,
   clock and playback bar.

## What was ruled out

- **ACMI content**: two user files loaded correctly; Tacview's bundled sample also
  triggered the blank window under CrossOver.
- **Add-ons**: temporarily moving the whole `AddOns` directory aside did not change
  the CrossOver result. It was restored afterwards.
- **Steam / license**: the Steam edition launched, read the file, wrote settings and
  exit code 0. The demo banner (`in Tacview Advanced.`) is a Tacview Demo limitation.
- **The only real error in the WGL log** is the `0x31B3` rejection. The
  `Unsupported WGL extension: WGL_ARB_context_flush_control` warning appears in the
  successful Wine 11.23 run too, so it is not the cause.
- **`3D model [Hulldown1.obj] / [Hulldown2.obj] not found`** appears only with the
  Nuclear Option recording; it is a missing optional model in Tacview's add-on data,
  not a load failure. The bundled sample does not have it and still fails in CrossOver.

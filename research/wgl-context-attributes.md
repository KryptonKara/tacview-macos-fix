# WGL context attributes requested by Tacview

Tacview creates its OpenGL context with `wglCreateContextAttribsARB()`.
The `+wgl` log from CrossOver 26.3 shows this attribute list:

| Attribute | Value | Meaning |
|---|---:|---|
| `0x2091` | 1 | `WGL_CONTEXT_MAJOR_VERSION_ARB` = 1 |
| `0x2092` | 5 | `WGL_CONTEXT_MINOR_VERSION_ARB` = 5 |
| `0x31B3` | 1 | `WGL_CONTEXT_OPENGL_NO_ERROR_ARB` = 1 |

`0x31B3` is `WGL_CONTEXT_OPENGL_NO_ERROR_ARB` from the
[`WGL_ARB_create_context_no_error`](https://registry.khronos.org/OpenGL/extensions/ARB/ARB_create_context_no_error.txt)
extension. It asks the driver for a context that may suppress OpenGL error reporting.
Windows drivers accept it. In Wine, `winex11.drv` maps it while `winemac.drv` did not.

CrossOver 26.3's macOS driver (`macdrv_context_create`) hits its `default:` branch for
this attribute:

```text
trace:wgl:macdrv_context_create  Attrib 0x2091: 1 / 0x0001
trace:wgl:macdrv_context_create  Attrib 0x2092: 5 / 0x0005
trace:wgl:macdrv_context_create  Attrib 0x31b3: 1 / 0x0001
warn:wgl:macdrv_context_create  Unknown attribute  Attrib 0x31b3: 1 / 0x0001.
warn:wgl:win32u_wgl_context_reset Failed to create driver context for context 0x7fd862726a10
```

`wglCreateContextAttribsARB()` therefore returns `NULL`. An earlier throw-away
`wglCreateContext()` context succeeds and is used only to query WGL extensions
(`glDebugMessageCallback`, `glDebugMessageControl` then report that OpenGL 4.3 is
needed; those warnings are unrelated). After the failed 1.5 context, Tacview falls
back to legacy `wglChoosePixelFormat`, then the log shows **no further GL calls**.
The process remains alive, one thread spins (about 52% CPU), and the main window is
blank white.

## Upstream report

Wine Bugzilla **bug 60492** — *winemac.drv: wglCreateContextAttribsARB fails for
WGL_CONTEXT_OPENGL_NO_ERROR_ARB and for 3.2+ core profiles without the
forward-compatible bit*, filed 2026-10-12 against Wine 11.18:

- <https://bugs.winehq.org/show_bug.cgi?id=60492>
- Reporter's proposed patch:
  <https://github.com/codeWonderland/neutron/blob/main/tools/wine-dxmt/winemac-gl-context-attribs.patch>

The report says CGL has no no-error mode; the attribute is a hint (KHR_no_error allows
error reporting anyway), so it can be accepted and ignored. The same report describes
a second refusal: macOS rejects 3.2+ core profiles without the forward-compatible bit,
which is not the case here (Tacview asked for 1.5 compatibility).

## Observed in Wine 11.23 (Whisky's engine)

The Whisky engine used by TacviewFix accepts the attribute and creates a real context:

```text
trace:wgl:macdrv_context_create attrs {format 89 major -1 minor -1 flags 0 profile 0x2 no_error 1},
trace:wgl:macdrv_context_create created context ...
trace:wgl:opengl_context_init ... version 2.1 Metal - 91.7
```

Tacview then logs `OpenGL vendor: Apple`, `renderer: Apple M5 Pro`,
`version: 2.1 Metal - 91.7` and draws the recording.
No Wine source was patched in this repository; we used the already-existing
Wine 11.23 engine. The portable launcher does not modify `CrossOver.app`.

# Tacview macOS / CrossOver fix: the blank-window "load failure"

**Root cause, evidence and a one-click workaround for Tacview's blank window / load failure on macOS.**

[中文说明](docs/README.zh-CN.md) · [Evidence and research notes](research/README.md) · [Wine bug 60492](https://bugs.winehq.org/show_bug.cgi?id=60492)

![After the workaround: Tacview loaded in Whisky's Wine 11.23](docs/images/03-whisky-wine-escalation.jpg)

## TL;DR

On macOS, **Tacview 1.9.6.200 Demo (Steam) launched through CrossOver 26.3 looks like it failed to load a file**: the title bar shows the `.acmi` name, the window is blank white, and one Wine thread busy-spins at about 52% CPU.

The file is not the problem. Tacview asks WGL for an OpenGL context with
`WGL_CONTEXT_OPENGL_NO_ERROR_ARB` (`0x31B3` = 1). CrossOver 26.3's `winemac.drv` does
not recognise that attribute and `wglCreateContextAttribsARB()` fails:
`Unknown attribute 0x31b3` → `Failed to create driver context`. With no usable GL
context, Tacview draws nothing. Even Tacview's **own bundled sample** reproduces it.

The workaround is to run the **same Tacview64.exe** with **Whisky's Wine 11.23**
(`Wine Libraries v4.9.0-beta.1`), which accepts the attribute and creates a real
context (`OpenGL 2.1 Metal - 91.7`). This repository documents the diagnosis and
provides a one-click installer + launcher for that engine. It does not modify
`CrossOver.app`, the existing bottle or Whisky's libraries.

This is a **workaround using an already-fixed engine**, not a Wine patch authored
here. Upstream report: [Wine Bugzilla #60492](https://bugs.winehq.org/show_bug.cgi?id=60492).

Related project: [whisky-ue5-video-fix](https://github.com/KryptonKara/whisky-ue5-video-fix) documents a UE5 H.264/NV12 fix running on the same Whisky Wine 11.23 engine.

## One-click installer (v0.1.0 preview)

**[Download TacviewFix-0.1.0.zip](https://github.com/KryptonKara/tacview-macos-fix/releases/download/v0.1.0/TacviewFix-0.1.0.zip)** (small script/docs only), or clone this repository.

The installer is [`install.command`](install.command); the launcher is
[`Tacview.command`](Tacview.command). Both are plain bash and work on macOS's
bash 3.2.

What `install.command` does:

- checks macOS 15 or later and, on Apple Silicon, Rosetta 2 (offers to install it if missing);
- downloads **Wine Libraries v4.9.0-beta.1** (Wine 11.23) from the
  [frankea/Whisky release](https://github.com/frankea/Whisky/releases/tag/v4.9.0-beta.1),
  checks its pinned SHA-256, keeps only the Wine engine (not Whisky.app) in
  `~/Library/Application Support/TacviewFix/Wine`;
- finds an existing Tacview 64-bit installation, normally inside a CrossOver Steam
  bottle (or accept `--tacview PATH`, or a `Tacview/` folder next to the script);
- creates a **separate fresh Wine prefix** at
  `~/Library/Application Support/TacviewFix/prefix` — it never reuses or writes into
  CrossOver's Steam bottle;
- installs `Tacview.command` in that folder and a `TacviewFix.command` shortcut on
  the Desktop, then opens the file chooser.

What it does **not** do:

- it **does not include or download Tacview**. Tacview is commercial software; you
  need your own existing installation (for example the Steam edition in a CrossOver
  bottle, AppID 1174860). The repo also does not download Steam, CrossOver or Whisky;
- it does not sign in to Steam or copy your account;
- it does not modify `CrossOver.app` or existing bottles.

Usage:

```bash
./install.command                                  # auto-find Tacview, install, open chooser
./install.command --tacview "/path/to/Tacview"     # specify the folder containing Tacview64.exe
./install.command --engine-tarball ./Libraries.tar.gz  # offline: use a local, hash-matching engine archive
./install.command --no-shortcut --no-launch        # no Desktop link, do not start the chooser
```

After installation, open the Desktop shortcut **`TacviewFix.command`** (or
`~/Library/Application Support/TacviewFix/Tacview.command`), choose an `.acmi`, and
wait. The **first launch after prefix creation can take up to roughly 30–60 seconds**
while Wine finishes starting its desktop services; later launches are quick.

Requirements: **Apple Silicon Mac, macOS 15.0 or later**, about **4.5 GB free disk**
during install (Wine cache + engine + prefix), and internet access on the first run.
The bundled Wine is x86_64 and runs through Rosetta 2.

> **If you got the files through AirDrop, a browser or a chat app**, macOS may attach
> `com.apple.quarantine` to the zip. Extracted files inherit it, and macOS then kills
> the unsigned Wine binary (`Killed: 9`, exit 137) — the installer would report
> "Wine 初始化失败". The scripts clear the flag on their own folders at start, but if
> the `.command` itself is blocked, right-click → Open, or run:
>
> ```bash
> xattr -dr com.apple.quarantine "/path/to/extracted/tacview-macos-fix"
> ```

**Testing status (v0.1.0 preview, 2026-12-18):** tested on the M5 Pro macOS 27.2.1
machine: `install.command` found the existing CrossOver Steam copy of Tacview,
verified the cached Wine Libraries archive (SHA-256), extracted Wine 11.23, created a
fresh prefix in an empty install directory, and the installed launcher loaded the
Escalation recording (`2,337 complex objects`). Heartland (`1,405 complex objects`) also
loaded and displayed under the same Wine 11.23 setup. A second run correctly reused
the engine and prefix. It has **not**
been tested on a clean second Mac running macOS 15/26 or with a retail/Advanced
Tacview licence. Treat it as a preview; issues are welcome.

## Verified configuration

| Component | Value |
|---|---|
| Machine | Apple M5 Pro, arm64 |
| OS | macOS 27.2.1 (26B131) |
| Failing setup | **CrossOver 26.3.0.39832**, bottle `Steam`, Tacview launched by Steam with `-steam:true` |
| Tacview | **1.9.6.200 Demo** (Steam edition, 21 days left), built Nov 2 2026, 64-bit |
| Working engine | **Whisky Wine Libraries v4.9.0-beta.1** — `wine-11.23`, x86_64 under Rosetta 2 |
| Engine archive | `Libraries.tar.gz`, 482,478,933 bytes, SHA-256 `bf9808ec714ee516a0265dd5cf9f82a39291ca246b331e5ad39022e20c97e4ec` |
| Prefix for workaround | fresh, separate `WINEPREFIX` (not the CrossOver bottle, not Whisky's bottle) |
| OpenGL reported by Tacview | vendor `Apple`, renderer `Apple M5 Pro`, version `2.1 Metal - 91.7` |
| Workaround tested with | 2 Nuclear Option `.tmp.acmi` recordings; 2,337 and 1,405 complex objects |

Not verified: Intel Macs, macOS 15/26 on a second machine, other Tacview versions or
licences, other CrossOver versions, 32-bit `Tacview.exe`, or whether only a partial
OpenGL 2.1 context is enough for every view (see Limitations).

## Screenshots

| CrossOver 26.3: file loaded, blank window | CrossOver 26.3: bundled sample, same failure |
|---|---|
| ![](docs/images/01-crossover-blank.jpg) | ![](docs/images/02-crossover-bundled-sample-blank.jpg) |

| Whisky Wine 11.23: Escalation recording | Whisky Wine 11.23: Heartland recording |
|---|---|
| ![](docs/images/03-whisky-wine-escalation.jpg) | ![](docs/images/04-whisky-wine-heartland.jpg) |

Under Wine 11.23 the map, ships/aircraft tracks, clock and playback bar are drawn. A
red `Please update your graphics card driver` notice can remain at the bottom right
because Apple only gives this non-core request a legacy OpenGL 2.1 compatibility
context. The demo banner (`in Tacview Advanced.`) is a Tacview Demo limitation.

## Root cause in one screen

Tacview calls `wglCreateContextAttribsARB()` with
`{ WGL_CONTEXT_MAJOR_VERSION_ARB (0x2091) = 1, MINOR (0x2092) = 5, 0x31B3 = 1 }`.
`0x31B3` is `WGL_CONTEXT_OPENGL_NO_ERROR_ARB`. From CrossOver 26.3 with
`WINEDEBUG=+wgl`:

```text
trace:opengl:wglCreateContextAttribsARB hDC ..., hShareContext 0x0, attribList 0x5F969C0
trace:wgl:macdrv_context_create  Attrib 0x2091: 1 / 0x0001
trace:wgl:macdrv_context_create  Attrib 0x2092: 5 / 0x0005
trace:wgl:macdrv_context_create  Attrib 0x31b3: 1 / 0x0001
warn:wgl:macdrv_context_create   Unknown attribute  Attrib 0x31b3: 1 / 0x0001.
warn:wgl:win32u_wgl_context_reset Failed to create driver context for context 0x7fd862726a10
```

After this Tacview falls back to legacy pixel-format selection, the log shows no
further GL calls, the window stays white and a thread spins at about 52% CPU.
Tacview's own trace had already said the recording loaded: `Loaded [...Escalation...]
text acmi file in 0.03 seconds`, `2,337 complex objects`.

With Whisky's Wine 11.23, `+wgl` shows the attribute accepted and a context created:

```text
trace:wgl:macdrv_context_create attrs {format 89 major -1 minor -1 flags 0 profile 0x2 no_error 1}, ...
trace:wgl:win32u_context_create created context ... attrs {... no_error 1}
trace:wgl:opengl_context_init ... version 2.1 Metal - 91.7
```

Tacview then writes `OpenGL version: 2.1 Metal - 91.7` to its trace (the failing
CrossOver run never reaches that line) and displays the recording.

Upstream: **Wine bug 60492** — *winemac.drv: wglCreateContextAttribsARB fails for
WGL_CONTEXT_OPENGL_NO_ERROR_ARB and for 3.2+ core profiles without the
forward-compatible bit* (filed 2026-10-12, UNCONFIRMED at the time of writing).
A suggested patch is linked in the bug:
<https://github.com/codeWonderland/neutron/blob/main/tools/wine-dxmt/winemac-gl-context-attribs.patch>.

## What was ruled out

- **The `.acmi` file.** The user's recording was parsed: `1,077,256 bytes`, `2,337
  complex objects`, then 3D models loaded. Tacview's bundled
  `AddOns/Lua Tutorial 12 - IsPlaneInside/flight-01.txt.acmi` also produces the blank
  window under CrossOver.
- **Add-ons.** Temporarily moving the whole `AddOns` directory away did not change the
  CrossOver result; it was restored afterwards.
- **Steam/licence.** Steam launched Tacview, the app read the file, wrote its settings
  and exited cleanly. The `in Tacview Advanced.` banner is the Demo edition limit.
- **`WGL_ARB_context_flush_control` warning.** It appears in the successful Wine
  11.23 run as well.
- **`3D model [Hulldown1.obj] / [Hulldown2.obj] not found`.** Related only to the
  Nuclear Option recording's optional models; the bundled sample does not hit it and
  still fails in CrossOver.

## Notes on the recordings (not the cause)

- Two helper files were in-progress `.tmp.acmi` files truncated mid-record; Tacview
  loads them anyway (warnings about removing undeclared objects are non-fatal).
- A third Desktop `.acmi` was only 776 bytes and was actually a Finder alias (替身) to
  a 9.97 MB file in the Trash — not an ACMI at all. Restore the original from the
  Trash before opening it. Details: [research/file-notes.md](research/file-notes.md).

## Limitations

- Whisky's Wine 11.23 gives Tacview **OpenGL 2.1 (Metal)** compatibility context.
  Tracks, map, clock and playback work in the verified recordings, but the red
  `Please update your graphics card driver` notice stays visible and some terrain or
  newer rendering features may be incomplete. This workaround is not a substitute for
  a proper Wine fix that gives Tacview its requested modern context.
- The engine requires macOS 15+. Apple Silicon needs Rosetta 2.
- Tested only with Tacview 1.9.6.200 Demo (Steam). Retail/Advanced licences,
  other versions and Intel Macs were not tested.
- Tacview itself is not in this repository. The installer uses your existing install.

## Repository layout

```text
install.command              One-click installer: Wine 11.23 engine + prefix + launcher (v0.1.0 preview)
Tacview.command              Daily launcher: opens a file chooser or accepts an .acmi path
docs/
  README.zh-CN.md            Chinese guide and root-cause summary
  images/                    Before/after screenshots
research/
  README.md                  Index of evidence and what was ruled out
  trace-cross-original.txt   Tacview trace: recording loaded, then app closed
  trace-cross-bundled-sample.txt  Same failure with Tacview's bundled sample
  trace-cross-wgl-failure.txt     +wgl: 0x31b3 unknown attribute → context creation failed
  trace-whisky-wine-noerror-context.txt  Wine 11.23 accepts no_error and creates context
  trace-whisky-wine-success.txt   Tacview trace under Wine 11.23 with OpenGL info
  wgl-context-attributes.md  Attribute table, upstream bug and patch links
  system-info.txt            Machine, versions, hashes
  file-notes.md              Truncated .tmp.acmi files and the Finder-alias file
```

## Manual launch (without the installer)

If you already have Wine 11.23 and a prefix, the essential command is just:

```bash
WINEPREFIX="$HOME/Library/Application Support/TacviewFix/prefix" \
  "$HOME/Library/Application Support/TacviewFix/Wine/bin/wine" \
  'Z:\path\to\Tacview\Tacview64.exe' -steam:true 'Z:\path\to\recording.acmi'
```

The installer and launcher automate the path conversion, Rosetta check, quarantine
cleanup and prefix setup.

## Timeline

- **2026-12-18 09:40** — Tacview 1.9.6 Demo opened via CrossOver 26.3 on macOS 27.2.1:
  the ESP recording loaded but the window was blank and the process busy-spun.
- **Morning of 2026-12-18** — Diagnosis: CrossOver `+wgl` log shows the `0x31B3`
  rejection; a bundled sample reproduces it; Wine 11.23 from Whisky loads both test
  recordings and displays them.
- **2026-12-18 11:00** — Published this repository, the installer/launcher and the
  v0.1.0 preview release.

## Credits

- **Raia Software** — Tacview (the application and its trace log).
- **Wine / CodeWeavers** — Wine and CrossOver; the issue is Wine bug 60492 reported by
  a community user.
- **frankea/Whisky** — the community Whisky fork and its
  [Wine Libraries v4.9.0-beta.1](https://github.com/frankea/Whisky/releases/tag/v4.9.0-beta.1)
  engine, which contains Wine 11.23 and is downloaded by the installer from the
  project's official release.
- The diagnosis, logs, scripts and documentation in this repository were produced
  with AI assistance and checked on the hardware listed above.

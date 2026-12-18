# Third-party notices

This repository contains documentation, log excerpts and shell scripts only. It does
not bundle Tacview, CrossOver, Whisky.app, Wine, DXVK, MoltenVK, Steam or any game
files. The installer downloads Whisky's Wine Libraries archive from frankea/Whisky's
official GitHub release into the user's own Application Support directory.

## Tacview

Tacview is a commercial product of Raia Software Inc. — <https://www.tacview.net/>.
No Tacview binaries, database or recordings are stored in this repository. The
screenshots under `docs/images/` show the Tacview UI and test recordings for technical
documentation; all rights remain with their respective holders. If a rights holder
wants an image removed, please open an issue.

## Whisky and Wine

- **Whisky (frankea community fork)** — <https://github.com/frankea/Whisky> — GPL-3.0.
  Its Wine Libraries v4.9.0-beta.1 release is downloaded at install time, after
  SHA-256 verification, and is not stored in this repository.
- **Wine** — Wine is free software licensed under LGPL-2.1-or-later
  (<https://www.winehq.org/license>). The Wine 11.23 engine from the archive above,
  together with Wine Mono and other bundled components, keeps its own licenses and
  notices intact in the user's installation.
- **Wine Mono** — bundled inside Whisky's Wine engine; see the license files shipped
  with the engine. It is not stored in this repository.
- **DXVK, MoltenVK and other engine components** — may be present in the Whisky
  archive, with their own licenses (e.g. DXVK zlib, MoltenVK Apache-2.0). The installer
  keeps only the `Wine` directory from that archive; the rest is not installed by
  TacviewFix.

If you redistribute the downloaded engine, keep all of its licenses and source offers.
Do not ask this repository to redistribute Wine binaries.

## CrossOver

CrossOver is a commercial product of CodeWeavers — <https://www.codeweavers.com/>.
The screenshot `docs/images/*crossover*` and log excerpts show CrossOver 26.3's
failure for diagnostic commentary. CrossOver is not included in this repository and
`CrossOver.app` is not modified by the installer.

## Wine Bugzilla

Quotes and links refer to Wine Bugzilla bug 60492
(<https://bugs.winehq.org/show_bug.cgi?id=60492>) and the patch linked by its reporter
(<https://github.com/codeWonderland/neutron/blob/main/tools/wine-dxmt/winemac-gl-context-attribs.patch>).
Those patches are not part of this repository; the workaround uses Wine 11.23 as
released by frankea/Whisky.

## This repository's text and scripts

Unless otherwise stated, the documentation and shell scripts in this repository are
released under the MIT License — see [LICENSE](LICENSE). Copyright in upstream names,
projects, screenshots, logs and patches remains with the respective owners.

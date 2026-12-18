# Notes on the test files (not the cause)

The recordings that triggered the report were Nuclear Option `.tmp.acmi` files copied
to the Desktop from a chat app. Two useful observations came up while checking them;
neither explains the blank window (Tacview's bundled sample reproduced it too).

## Truncated `.tmp.acmi` files still load

| | Heartland | Escalation |
|---|---:|---:|
| File size | 583,536 B | 1,342,213 B |
| Lines | 8,703 | 17,467 |
| Header | `FileType=text/acmi/tacview`, `FileVersion=2.2` | same |
| Last line | `8F,AGL=651.20` | `431,EngineRPM=469.12` |
| Tacview 1.9.6 under Wine 11.23 | loads; `639,910 bytes`, `1,405 complex objects` | loads; `1,091,704 bytes`, `2,337 complex objects` |
| Non-fatal warnings | none important | `-432`, `-433` remove undeclared object |

The files end mid-record (no end-of-recording footer), as expected for in-progress
`.tmp.acmi` files. In CrossOver, Escalation also loaded: `1,077,256 bytes`,
`2,337 complex objects`, then the app drew nothing because of the WGL bug.

## One Desktop `.acmi` was actually a Finder alias

`Tacview-20261217-181908-NuclearOption-Cold Front.tmp.acmi` was 776 bytes and
`file` identified it as `MacOS Alias file` (`com.apple.FinderInfo` = `alisMACS`,
Spotlight kind = 替身). It resolved to a 9,969,298-byte original in `~/.Trash`.
It is not an ACMI and cannot be opened as one; the original has to be dragged back
from the Trash in Finder. This is independent of the CrossOver/Wine bug.

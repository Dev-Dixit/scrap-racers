# Sounds still to choose

Find audio in Studio (Toolbox > Audio) or upload your own, check that your place may use it, and paste the id into
`src/shared/Sounds.luau` as `"rbxassetid://<number>"` (a plain number works too). Loudness is in `Config.Volume`.
An empty slot is silent and harmless. "Loop" means the end must run into the start without a click.

| Slot | When it plays | What it needs | Length | Search for |
|---|---|---|---|---|
| `EngineLoop` **first** | The whole race; pitch goes from 0.6x standing to 1.9x flat out | Steady engine at middle revs, no gear changes | 1-3 s loop | "engine loop", "buggy idle" |
| `RaceMusic` **first** | During races | Driving, dusty rock or electronic, no vocals | 1-3 min loop | "racing rock loop" |
| `LobbyMusic` **first** | In the garage | Slower and calmer than the race: blues, desert guitar | 1-3 min loop | "desert blues loop" |
| `CountdownGo` | GO!, and when a late joiner gets the wheel | Horn or higher beep, answers the 3-2-1 beeps | under 1 s | "race start horn" |
| `FinishFanfare` | You cross the finish line | Short, cheerful; every place hears it | 2-4 s | "victory fanfare short" |
| `NitroLoop` | Nitro burning | Roaring jet or gas flame | 1-2 s loop | "rocket thruster loop" |
| `DriftLoop` | Drifting | Tyres sliding on gravel or a soft squeal | 1-2 s loop | "tire skid loop" |
| `SawLoop` | A saw is on your car, or within 90 studs (fades) | Spinning blade, not too shrill | 1-2 s loop | "circular saw loop" |
| `LapDing` | You complete a lap | Bright bell | under 1 s | "bell ding" |
| `BuyItem` | Something bought, or the daily reward taken | Coins or cash register with a clank | under 1 s | "cash register" |
| `CanyonAmbience` | Quietly all the time, softer in the garage | Desert wind, a few birds, nothing that stands out | 30-90 s loop | "desert ambience" |

The other eight slots use sounds that ship inside Roblox. `CrusherSlam` and `RamHit` share one file, and so do
`Click` and `CountdownBeep`; replace them if you find something better.

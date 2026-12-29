# Sounds

All ids are in `src/shared/Sounds.luau`. To change one, paste another as `"rbxassetid://<number>"` (a plain number works
too); an empty slot is silent and harmless. Two settings in `src/shared/Config.luau` belong to a recording, so check them
when you swap it: `Config.Volume` evens out the loudness, `Config.SoundCut` picks the part that is played.

These are free Creator Store audio from Roblox's own accounts and its two licensed libraries, APM Music and Pro Sound
Effects. They were picked by title and by measuring the files, not by ear, so listen to each one.

| Slot | When it plays, or the horn in the shop | Sound | By | Plays for |
|---|---|---|---|---|
| `EngineLoop` | The whole race; pitch follows speed | [Car-Engine-Loop](https://create.roblox.com/store/asset/80317022777602) | Roblox Resources | 9.2 s loop |
| `RaceMusic` | During races | [Lightning Strike A](https://create.roblox.com/store/asset/9043018829) | APM Music | 2:33 loop |
| `LobbyMusic` | In the garage | [Desert Blues](https://create.roblox.com/store/asset/9042655990) | APM Music | 2:39 loop |
| `CountdownGo` | GO!, and when a late joiner gets the wheel | [Ferrari 308 Car Honking Dual Air Horns 2](https://create.roblox.com/store/asset/9114402205) | Pro Sound Effects | 1.1 s |
| `FinishFanfare` | You cross the finish line | [Victory Lap (sting)](https://create.roblox.com/store/asset/1842141543) | APM Music | 4.1 s |
| `NitroLoop` | Nitro burning | [Spaceship Interior Rocket Engine Constant 1](https://create.roblox.com/store/asset/9119414091) | Pro Sound Effects | 36 s loop |
| `DriftLoop` | Drifting | [Skids Tire Screeches On Dirt Pavement 4](https://create.roblox.com/store/asset/9119186275) | Pro Sound Effects | 2.6 s loop |
| `SawLoop` | A saw is on your car, or within 90 studs | [Pneumatic Grinding Tool 8](https://create.roblox.com/store/asset/9117702866) | Pro Sound Effects | 2 s loop |
| `LapDing` | You complete a lap | [Synth Sparkle Tone High Pitch Bell Tone Ding](https://create.roblox.com/store/asset/9126073001) | Pro Sound Effects | 1.2 s |
| `BuyItem` | Something bought, or the daily reward taken | [GUI - Purchase](https://create.roblox.com/store/asset/17208380755) | Roblox | 0.9 s |
| `CanyonAmbience` | Quietly all the time, softer in the garage | [Desert Wind Whistley Light Gusts 2](https://create.roblox.com/store/asset/9114057128) | Pro Sound Effects | 1:32 loop |
| `HornBeep` | Beep Beep | [Jeep Horn Doubles Triples Various Versions 5](https://create.roblox.com/store/asset/9114887141) | Pro Sound Effects | 1.5 s |
| `HornBulb` | Clown Bulb | [Bike Horn Squeeze 4](https://create.roblox.com/store/asset/9113438543) | Pro Sound Effects | 0.6 s |
| `HornTruck` | Truck | [Diesel Truck Horn Air Horn Exterior 1](https://create.roblox.com/store/asset/9114075665) | Pro Sound Effects | 1.5 s |
| `HornBell` | Diner Bell | [Desk Bell Counter Service Single Ringing Ding](https://create.roblox.com/store/asset/9125485591) | Pro Sound Effects | 4.4 s, fading |
| `HornGoat` | Goat | [Billy Goat 1](https://create.roblox.com/store/asset/9113442869) | Pro Sound Effects | 1.0 s |
| `HornBugle` | Bugle | [Bugle Call (C)](https://create.roblox.com/store/asset/1840120155) | APM Music | 2.0 s |
| `HornTrain` | Steam Train | [Steam Whistle 4](https://create.roblox.com/store/asset/9119628289) | Pro Sound Effects | 1.8 s |
| `HornSiren` | Old Siren | [Siren Variety 2](https://create.roblox.com/store/asset/9119164100) | Pro Sound Effects | 1.8 s |

A horn is hidden from the shop while its slot is empty, so nobody can buy silence. Horns fade with distance
(`Config.Horn.Hearing`) and may sound every 1.5 seconds: keep them short and not shrill.

The remaining eight slots use sounds that ship inside Roblox. `CrusherSlam` and `RamHit` share one file, and so do
`Click` and `CountdownBeep`; replace them if you find something better.

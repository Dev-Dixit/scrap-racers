# Scrap Racers

An 8-car Roblox racer for one to eight players; bots fill the empty seats. Ram rivals, knock parts off their
buggies and bolt them onto yours. Three laps of Rustbowl Canyon.

## Play it

    rojo build -o build/ScrapRacers.rbxl

Open the file in Roblox Studio and press Play. To save progress, publish the place and turn on
*Game Settings > Security > Enable Studio Access to API Services*. Set the server size to 8 when you publish.

| | Keyboard | Gamepad | Phone |
|---|---|---|---|
| Drive | WASD / arrows | triggers + left stick | steers with buttons, drives itself |
| Drift, release for a boost | Space | RB / B | DRIFT |
| Nitro | Shift / E | A / X | NITRO |
| Back on the road | R | Y | RESET |
| Horn, once you own one | H | left stick click | HORN |
| Garage pages / start | mouse | LB, RB / X | tap |
| Watching: change car / leave | A, D / G | LB, RB / B | tap |
| Skip the tutorial | T | D-pad up | SKIP |

## Where things are

- `src/shared` - tuning (`Config`), track maths, car physics, prediction, network packets
- `src/server` - races, bots, rules, saving; `World/` builds the canyon
- `src/client` - controls, camera, cars, effects, screens
- `src/shared/Sounds.luau` - empty slots wait for your own sounds; `SOUNDS.md` says what each one needs

## Fill in before launch

- Sounds: `src/shared/Sounds.luau`, see `SOUNDS.md`
- Badges: create them in the Creator Hub, then paste the ids into `Config.Badges` (0 means "not made yet";
  players who already earned one get it on their next visit)
- Game passes: publish the place, create the passes in the Creator Hub (Monetization > Passes), then paste the ids
  into `Config.Passes`. The ROBUX page appears with the first id and shows Roblox's own price. Suggested: 199, 99, 99
- Private servers: switch them on and set the price in the Creator Hub; bots fill the empty seats
- Horns: each of the eight shows up in the shop once its `Horn...` slot in `Sounds.luau` has a sound
- Daily rewards, leaderboard size and everything else you may want to tune: `src/shared/Config.luau`

Joining while a race runs: JOIN IN takes over a bot's car (while it has a full lap to go; pay is by the share
driven, and it cannot count as a win), WATCH follows any car.

Shop: paints, trails, roof ornaments, finish effects and horns are looks only; the shop sells no new performance
parts. Every race pays its scrap a second time as experience; some looks need a driver level (`Config.Levels`,
`Level` in `Config.Shop`). Three daily goals (`Config.Goals`) are picked per player and pay out with the race.

Game passes hold looks only. Who has one is asked from Roblox at the door and after every race and is never saved, so
free trials and refunds end by themselves. Items belong to a pass through `Pass` in `Config.Shop`.

Analytics (Creator Hub > Analytics): custom events `Joined`, `RaceStart`, `RaceJoinedLate`, `RaceFinish` (value =
place), `RaceTimeout`, `RaceQuit` (value = race second), `LevelUp` (value = level), `PassBought:<pass>`, `Left` (value = seconds played); the Scrap economy with all
earnings and purchases; a first-visit funnel.

## Tests (need [Lune](https://github.com/lune-org/lune))

    lune run tests/net       prediction on a bad connection
    lune run tests/world     nothing pokes through or stands on the road
    lune run tests/session   a whole visit: garage, race, results, second race, leaving
    lune run tests/races     bot races with statistics
    lune run tests/saves     crashes, two servers, outages, shutdown, pay at the finish
    lune run tests/driving   reset, falls and other physics rules
    lune run tests/layout    no overlaps and readable text on seven screen sizes, chat included
    lune run tests/launch    joining late, watching, tutorial, daily reward, badges, leaderboards, analytics
    lune run tests/progress  old saves, prices, levels, daily goals, looks and horns
    lune run tests/passes    game passes: buying, trials, refunds, Roblox not answering
    lune run tests/garage    namesakes, sounds and music, gamepad, switching devices

`tests/fakeRoblox.luau` is the stand-in for Roblox that these run on.

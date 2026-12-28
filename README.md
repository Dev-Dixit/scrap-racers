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

## Where things are

- `src/shared` - tuning (`Config`), track maths, car physics, prediction, network packets
- `src/server` - races, bots, rules, saving; `World/` builds the canyon
- `src/client` - controls, camera, cars, effects, screens
- `src/shared/Sounds.luau` - empty slots wait for your own engine, music and fanfare sounds

## Tests (need [Lune](https://github.com/lune-org/lune))

    lune run tests/net       prediction on a bad connection
    lune run tests/world     nothing pokes through or stands on the road
    lune run tests/session   a whole visit: garage, race, results, second race, leaving
    lune run tests/races     bot races with statistics
    lune run tests/saves     crashes, two servers, outages, shutdown, pay at the finish
    lune run tests/driving   reset, falls and other physics rules
    lune run tests/layout    no overlaps and readable text on seven screen sizes, chat included
    lune run tests/garage    namesakes, sounds and music, gamepad, switching devices

`tests/fakeRoblox.luau` is the stand-in for Roblox that these run on.

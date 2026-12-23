# Rocket Bus

Launch a rocket-powered school bus off ramps, clear the gap and land on both wheels.
Open the project in Godot 4.7 and press Play. [Play in your browser](https://pwshfan1980h.github.io/rocket-bus/).

## Road Trip

One road, 77 km, from the city to the volcano. Press any key on the title screen and drive.
Eight worlds blend into each other as you go, and each one asks for more careful landings than the last.

- A wreck puts you back at the last rest stop. The game saves your place there too.
- Yellow plates show a safe speed for the edge ahead. Slow down for them, especially later on.
- Fuel is limited. Save the rocket for gaps you can't jump, and land softly to earn some back.
- Press N on the title screen to start over.

The road is written as code in `scripts/trip/trip_route.gd`. Bump `VERSION` there when you change it, so old saves start again.
Setting `ONE_LIFE` in `scripts/trip/road_trip.gd` ends the trip on the first wreck.

## Arcade

Press Tab on the title screen. Pick any of 32 routes across eight regions. Use A/D to change regions, W/S to select a route and Enter to drive.
**Next Level** follows the order on the board. Each route keeps its own stars, best score, fastest time and best grade.

- The 25 stunt routes mix climbs and drops with hazards like falling bridges, rockslides and rising lava.
- The seven pink **Job** rows add bus stops, trailers, passenger tips and a mudslide chase. Hold Space with both wheels inside a yellow stop. If a hitch snaps, reverse slowly until it reconnects.
- Every route stays in side view. Over a gap, line up the colored bar beneath the bus with the white landing slope guide. The timer shows elapsed time and par.
- For a **Comet Exit**, pick up the last fuel can and hold Shift up the blue ramp. Cross above the marker for 2,500 extra points. A lower crossing still clears a completed route.

## Controls

| Keys | Action |
| --- | --- |
| D / → and A / ← | Accelerate and brake or reverse. Tilt forward and back in the air. |
| Shift, W or ↑ | Fire the rocket |
| Space | Hard brake or hold at a stop |
| H | Honk |
| – / = | Zoom out or in |
| R | Return to the last rest stop, or retry from the latest Arcade checkpoint |
| V | Watch a crash replay on the results screen |
| Esc or P | Pause during a run. Choose Resume to continue. |
| F1 or ? | Open the field guide |

On a gamepad, use the left stick or D-pad horizontally to drive and tilt. RT accelerates, LT brakes, A/RB fires the rocket and B/LB brakes. X honks, Y retries, Start pauses and Back opens the guide. Use A to confirm and B to go back in the Garage, Options or guide.

Use **Options** or the pause menu to adjust music and sound effects separately in 25% steps.

In the **Garage**, use W/S to select a category and A/D to preview parts or crew.
Enter equips an unlocked item. T takes the current setup to the test track.
Arcade stars unlock parts and crew. Pick two crew members for perks such as ramp warnings or checkpoint repairs.
With Fox equipped, honk for up to 10 fuel and 200 points once every 12 seconds.

## Route checks

Run these from the project root after importing the project in Godot. The bot skips writing scores to the player save.

```sh
godot --headless -s tools/arcade_check.gd
godot --headless --fixed-fps 30 scenes/level.tscn -- --botall --launch --hold
godot --headless --fixed-fps 30 scenes/level.tscn -- --botjobs
```

To drive the whole Road Trip and list every wreck by place:

```sh
godot --headless --fixed-fps 60 scenes/roadtrip.tscn -- --bot
```

Add `--from=N` and `--stop=N` to test between two rest stops. `--lean --fresh` restarts from a standstill at every stop with the least fuel.
`--sloppy --reckless` drives badly on purpose. The careful driver should finish with no wrecks and the bad one should not.

The boosted Arcade run holds the rocket on the final ramp and keeps the throttle down in flight.
Look for `WON` and `COMET` on each of the 32 route results. To test an ordinary finish, use `--botall --botend=1` without the launch flags.
The bot logs up to two retries per route. If it stalls for eight seconds with a detached trailer before a checkpoint, it restarts the route. A failed route makes the batch exit with a nonzero status.

Music and most sound effects were generated with ElevenLabs. See [credits](CREDITS.md) and [audio notes](docs/audio.md).

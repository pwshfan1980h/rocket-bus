# Rocket Bus

Launch a rocket-powered school bus off ramps, clear the gap and land on both wheels.
Open the project in Godot 4.7 and press Play. [Play in your browser](https://pwshfan1980h.github.io/rocket-bus/).

## Arcade

Pick any of 32 routes across eight regions. Use A/D to change regions, W/S to select a route and Enter to drive.
**Next Level** follows the order on the board. Each route keeps its own stars, score and grade.

- The 25 stunt routes mix climbs and drops with hazards like falling bridges, rockslides and rising lava.
- The seven pink **Job** rows add bus stops, trailers, passenger tips and a mudslide chase. Hold Space with both wheels inside a yellow stop. If a hitch snaps, reverse slowly until it reconnects.
- On Express sections, tap Q/E to change lanes. Each gold ring gives 350 points and up to 12 fuel. V cycles between chase, cab and side views. Choose a default in Options. The side view returns before the next jump.
- For a **Comet Exit**, pick up the last fuel can and hold Shift up the blue ramp. Cross above the marker for 2,500 extra points. A lower crossing still clears a completed route.

## Controls

| Keys | Action |
| --- | --- |
| D / → and A / ← | Accelerate and brake or reverse. Tilt forward and back in the air. |
| Shift, W or ↑ | Fire the rocket |
| Space | Hard brake or hold at a stop |
| H | Honk |
| – / = | Zoom out or in |
| R | Retry from the latest checkpoint or the start |
| V | Change Express view or watch a crash replay on the results screen |
| Esc | Pause or go back |
| F1 or ? | Open the field guide |

In the **Garage**, use W/S to select a category and A/D to preview parts or crew.
Enter equips an unlocked item. T takes the current setup to the test track.
Arcade stars unlock parts and crew. Pick two crew members for perks such as ramp warnings or checkpoint repairs.

## Route checks

Run these from the project root after importing the project in Godot. The bot skips writing scores to the player save.

```sh
godot --headless -s tools/arcade_check.gd
godot --headless --fixed-fps 30 scenes/level.tscn -- --botall --launch --hold
godot --headless --fixed-fps 30 scenes/level.tscn -- --botjobs
```

The boosted run holds the rocket on the final ramp and keeps the throttle down in flight.
Look for `WON` and `COMET` on each of the 32 route results. To test an ordinary finish, use `--botall --botend=1` without the launch flags.

Music and most sound effects were generated with ElevenLabs. See [credits](CREDITS.md) and [audio notes](docs/audio.md).

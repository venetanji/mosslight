# Local co-op playtest

Run `./play.sh --duo --seed=4826` with Godot 4.8. Add `--top` to begin overhead. In the editor run `game/local_party.tscn`. This desktop playtest is a seeded run with two cameras. It never opens a solo save. R on the keyboard restarts the seed after defeat or victory.

| Action | Left screen | Right screen |
| --- | --- | --- |
| Move | WASD | Arrows |
| Jump / dash | Space / Shift | Numpad 0 / decimal |
| Attack / parry / dive | J / L / K | Numpad 1 / 2 / 6 |
| Use or rescue | Enter | Numpad Enter |
| Forge or back | X | Numpad 3 |
| Weapon / form | Q / E | Numpad 4 / 5 |
| Spell / cycle | F / V | Numpad 7 / 8 |
| Pause vote | P | Numpad 9 |
| Menu rows | 1–4 | Number row 7–0 |

The first connected controller plays on the right and the second plays on the left with the usual gamepad layout. Use Num Lock for keyboard play. Inherited keyboard prompts use the left player's labels. Keyboard rollover can limit simultaneous presses. Both views use the same projection and mark the partner or point offscreen. The cameras are independent. The left view plays one shared soundtrack.

The default campaign includes the western loops and three interactive groves per floor. Use `--duo --expedition` for the earlier layout. Both players gather to enter or leave a grove. Either can solve it, and the bloom heals and rewards each player once. See [private co-op](private-party.md) to use two separate clients.

Stand at the same exit or crystal and both press Use. Walking away cancels readiness. One matching form opens a seal. The vault spends one pooled key. Both players get kill parts, trial bonuses, XP and guardian unlocks. Food and optional pickups go to the collector. Forge and shop in cleared rooms. Both players vote to pause and either resumes.

Hold Use for two uninterrupted seconds within 38 pixels of a downed partner, or clear the room to revive them. There is no friendly fire. Enemies choose a target at windup. Targeted attacks resolve against that seat while contact and incoming bolts can also hit the partner. The enemy timer advances once per simulation tick.

Run `godot --fixed-fps 60 --headless --path godot --script res://tests/test_party.gd -- --seed=4826` after importing. The room driver uses real movements and attacks. Tests place actors at selected interactions and give the guardian driver its weapon. See [multiplayer proposal](multiplayer.md) for the separate networking and recovery milestones.

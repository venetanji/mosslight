# Form lessons at the spring

In a new district run, take the west door after the entrance fight. Either bank leads to the same rest stop. Clear the room and stand at a crystal. **Parry** with L, Circle, B or the touch button to try the district's form before winning it. Colored marks at your feet indicate a preview. Shifting at a crystal, changing form or leaving the room ends it.

| Guardian | Form | Side view | Overhead |
| --- | --- | --- | --- |
| Vesper | Duskwing | Jump again in midair. Keep holding Jump into the descent to glide. | Press Jump a second time after the hop approaches its peak to extend it once. |
| Cairn | Ironhorn | Parry on the ground to stop a slide and brace against recoil. | Brace to hold your position. Both views push back nearby idle foes. |
| Queen Morella | Morel | Parry on the ground to grow a sprout, then jump on it for a higher launch. | Jump on the sprout to hang above a hazard for an extra 0.18 seconds. |

The sprout lasts two seconds, supports one launch and disappears if you change form or shift. Ironhorn's brace cannot push elites or guardians and does no damage. Duskwing gains no extra invulnerability.

A preview never grants the actual form or changes your save. Defeat the matching guardian, return to the fork or spring before leaving the floor and equip the new form. Use the high Duskwing arch, brace by the Ironhorn arch or shoot beside the Morel arch. Open the crossing to collect one matching part on the first visit. The cleared shortcut works in either direction. Rimeheart and Kilnhorn use abilities learned earlier. The main route requires no extra part or practice.

## Quick practice from source

Run Godot 4.8 with one of these commands. Add `--top` for overhead. These seed launches place you at a cleared spring and bypass saves.

```sh
./play.sh --seed=4833 --districts --lesson
./play.sh --seed=4826 --districts --lesson
./play.sh --seed=4832 --districts --lesson
```

The seeds above select Duskwing, Ironhorn and Morel in that order. After importing, run `godot --fixed-fps 60 --headless --path godot --script res://tests/test_forms.gd -- --seed=4826 --districts --lesson` for the six lessons and the guardian order checks. The latter use fixtures for kills and door placement. The district campaign tests separately traverse the actual rooms.

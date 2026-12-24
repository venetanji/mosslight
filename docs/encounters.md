# District encounters

In New Run clear the entrance and leave west. For a repeatable walk use `./play.sh --seed=4826 --districts` and add `--top` for overhead. No extra profile or session flag is required for regular play.

* Watch the front hunter. On the high road it fires from range. On the low road it charges. Narrow channels and height differences encourage straight shots. The second hunter slams at short range.
* Watch the fruit. An intact fruit can attract a glowing orange circle when approached. Move outside the rim. Eating the fruit after the circle appears won't cancel that strike. Removing it before the next warning prevents another fruit lure. Warden attacks can still mark open ground.
* Try the hidden trial on the locked crossing in Stonecutters, Spore gardens, Icebound port and Kiln road. Use the matching form at the gate, clear the crossing, and take the side door. The crowned warden guards the upgrade. Dodge a blast to attack while its crown turns mint. At half health it trades its slam for a spread shot in open ground. The Western Spring air-jump shortcut keeps its original reward.

## Limits and verification

Only expanded districts use these rules. The rest stop has three residents. All other optional rooms have two. An existing trial resident becomes the warden (12 to 24 HP depending on floor), leaving the checkpoint's actor order intact. Regular HP, affinities and the five-hit ceiling on ordinary weapon hits stay unchanged. Elite rewards use the existing part and XP rules. Main-path guardians and legacy routes keep their original patterns.

One shared attack slot covers winding up, striking, a burrow, live hostile shots and the stun after a blast. Waiting hunters cannot inflict idle contact damage during those windows. Every attack windup lasts at least 740 ms. Brand locks a 36 px circle with at least 18 px of extra clearance from each shrine and doorway. Projectiles and charges can still cross those points. Terrain traversal and the existing terrain hazards remain active.

Run `godot --fixed-fps 60 --headless --path godot --script res://tests/test_ecology.gd -- --seed=4826 --districts` after import. The fixture stages floor, equipment, level and unlocked trial access. Movement along the bank, combat and door input use the game scene. The full district campaign separately tests natural progression, both trails and the guardian return. Try a physical controller and a phone to judge readability near the fruit, the stamina of the warden, and whether a player can see the escape path at a glance.

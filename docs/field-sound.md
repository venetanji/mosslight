# Field sound guide

Start with `./play.sh --seed=4826 --groves` or choose New Run in the combined playtest. Stand by a lit brazier and use Enter at the purple shrine. The perspective changes the ambient level without restarting the bed. Approach an enemy on each side. Listen for its call at the visual tell, followed by the attack. Turn Music, Effects and Ambience down independently in the pause mix to isolate Warnings. Compare Reduced, then restore your levels. In a cleared district, enter a grove and try the stone, seed and ore mechanisms. Check a region boundary, a death and retry, and a return to title.

For a rain and combat check, run `./play.sh --groves --shuffle-start --seed=1110`. Blackbriar opens with a Briar boar. Listen for the grunt, then the rush. Blackbriar rain, spring splashes and wind gusts are each 6 dB quieter. The [regional trims](../godot/game/field.gd) apply independently to each recording as rooms crossfade.

## Coverage

The old mix had six music tracks, 35 named one-shots including three family calls, and two ambience substitutes (`cast` and `slash`). The expansion keeps the music and adds 20 regional beds and 77 cuts. The [prompt and edit manifest](field-recordings.json) records the OpenAI Sound sources, SHA-256 hashes, timing, speeds and layers. Some original takes contained spoken descriptions or empty intervals. Only reviewed nonverbal cuts are included. A creature can share source material with another creature, with distinct edits and pitches. The game reads the [PCM index](../godot/sound/field/cuts.gd) and the existing biome, species and sprite IDs. Save data and encounter random draws stay independent of the mixer.

Every enemy below has a `callN` windup and `replyN` for quieter idle, short higher hit and slower death. N is the ID in the table. Regional beds use the lowercase name with spaces replaced by underscores in `godot/sound/field/`. The optional districts use the room's own region, including their groves. Weather is part of each bed. Air and spring details use the [profile table](../godot/game/soundscape.gd).

| ID | Region | Bed character | Resident | Voice character |
|---|---|---|---|---|
|0|Dewfall|Trickling grotto|Cave axolotl|Peep and glug|
|1|Cinderwood|Ember snaps, low rumble|Cinder fox|Rasping yip|
|2|Opal Reef|Washed currents and bubbles|Pearlfin|Liquid whistle|
|3|Frostpine|Cold wind in needles|Rime hare|Trembling chirrup|
|4|Amber Fen|Soft rain and pools|Bog snapper|Double throat growl|
|5|Velvet Spires|Hollow air and metal|Bell imp|Tinkling chatter|
|6|Saffron Sea|Grit blowing over stone|Dune asp|Rapid dry hiss|
|7|Roseglass|Brittle petal rustle|Petal koi|Fluting trill|
|8|Saltwind|Storm surf|Storm gull|Hoarse squawk|
|9|Sunroot|Canopy gusts and rustle|Vine cat|Sharp feline cry|
|10|Cloudforge|Steam and machinery|Cog owl|Rolling mechanical hoot|
|11|Sporeheart|Bubbling mud and fizz|Spore toad|Low rubbery pops|
|12|Moonwell|Water plinks and hollow air|Moon snail|Long suction rasp|
|13|Blackbriar|Heavy downpour|Briar boar|Grunt and squeal|
|14|Honeystep|Buzzing colony|Wax knight|Bright chitin clacks|
|15|Verdigris|Rattling gears|Chain mole|Scratch and jangle|
|16|Starfall|Ice crystals on wind|Void squid|Wavering whistle|
|17|Bone Dunes|Dry rattling debris|Skull hound|Clipped bark|
|18|Jade Delta|Fast water and rain|Reed mantis|Brittle stridulation|
|19|Ash Crown|Low rumble and hot hiss|Magma ram|Short nasal bleat|

| ID | Encounter | Voice | Release or movement |
|---|---|---|---|
|20|Rimeheart|Glass howl|Rime|
|21|Kilnhorn|Deep bellow|Kiln|
|22|Vesper|Rising shriek|Pulse|
|23|Cairn|Grinding roar|Fault|
|24|Queen Morella|Rasping croak|Bloom|
|25|Bat|Two high chirps|Wings|
|26|Beetle|Mandible scrape|Paws|
|27|Cap|Hollow pop|Dig|
|28|Moth|Wing tremolo|Wings|
|29|Crab|Low claw snap|Paws|
|30|Bud|Splitting leaves|Dig|
|31|Player slime|Gel plip|Rebound|

## Source and event registry

| Source | Event and location | Route |
|---|---|---|
| Run.start_tell, Travel.burrow | Species call at windup, deeper rumble at the locked burrow exit at RUMBLE | Warnings |
| Run.release | Rush, Slam, Fan, Bolt, Pulse, Fault and Bloom retain their matching clips. Volley uses Fan, Kiln uses Slam. Brand and Flare use Slam at the blast mark. Crown and Rime use Pulse at the mark. Other releases originate at the attacker. | Warnings |
| Run.hit | A damage reaction or death reply at the actual foe. Shield blocks keep the block clip. Existing impact, weakness, resistance and absorb cues remain separate. | Effects |
| Travel and nearest quiet animal | Wings for flyers, paws for footfall or takeoff, dig at surfacing. One nearby idle or motion every 3.1–5.8 seconds after the initial delay. Wardens and crowned foxes retain their species at a lower pitch. | Effects |
| Player | Rebound calls by form, slime 31, Duskwing 25, Ironhorn 26 and Morel 27. Reduced keeps the original bounce. Existing leap, flutter, dash, dive, weapon, guard, forge, shop, shift, door and pickup cues keep their timings. | Effects |
| Groves.update | Stone at the pushed block, seed at the station, reset at the wrong input, ore at the vein, moth_wings on release, vines at the opening gate and bloom_pick at the flower. Opening supersedes the final puzzle sound. | Effects |
| Scenery and region | Spring on approach in overhead, embers near flame props in either view, gusts from alternating sides. One foreground detail at a time. | Ambience |
| Cave.region | Two reversible players crossfade over 0.85 s, one steady bed. Danger ducks the bed. The existing 0.55 s music fades remain independent. | Ambience and Music |
| Player damage and outcome | Hurt, shatter, clear and loss retain priority. Mute, exit and end states clear world sounds. Party views stay muted. | Warnings |

The 2D listener follows the hero. Both axes determine falloff, stereo pan uses horizontal separation at event time. Ordinary cues fall by up to 18 dB over 340 world pixels. Warning falloff is capped at 4 dB even off screen. Up to eight simultaneous effects share priority eviction, five in Reduced. Reduced disables beds and optional details. Pause and atlas hold world streams while music stays adjustable. Pitch and cooldowns use presentation state only.

## Checks

Run with Godot 4.8 after importing the project.

```sh
godot --headless --path godot --import
godot --headless --audio-driver Dummy --path godot --script res://tests/test_field_audio.gd -- --groves
godot --headless --fixed-fps 60 --path godot --script res://tests/test_impact.gd
```

Acceptance captures the first test's mixer measurements in `field-audio.log`. The software master capture checks left and right energy, warning isolation, stressed peaks and mute. The web test checks exported browser sound and pause mix recovery. Physical speakers, headphones, mobile audio latency and the perceived balance during long encounters still need a listening pass.

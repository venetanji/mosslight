# Mosslight

[Compare both views](../preview/views.png) · [Play in your browser](https://venetanji.github.io/mosslight/)

## First steps

The first room gives you three short prompts. Move, jump (or dash overhead), then strike. The [Basics counter](../preview/basics.png) shows what to try next. Try each action in any order. The first enemy waits while you practice your movement. To skip or replay the basics before clearing the room, pause and press Create on PlayStation, View on Xbox or V on the keyboard. The game remembers completion on this device when local storage is available.

Hearts and a thin XP meter sit in the upper left. Small bars under the slime show weapon recovery in gold and skill recovery in mint. Pause to inspect your current floor, level, equipment, enemy matchups and controls. Open the Forge to see your ingredients.

## Voices in the well

Clear the first room of a floor and look for a creature under a gold spark. Stand nearby and press **Enter**, **Triangle** or **Y** to talk. Press **E** or the right shoulder to ask a question. Finish the conversation to accept a quest, or leave and return later. Press the same interaction button at glowing stone pillars. The main path holds a record of the night just beyond each entrance. Try the first conversation in practice with `./play.sh --story --seed=4826`.

Each new solo floor has four optional rooms past the western spring. Take either bank to reach the spring, then go west to Lantern Crossing. Its north and south branches each hold a bell. The kiln lies west of the crossing, guarded by a crowned creature. Ring both bells and meet the keeper's request before lighting the kiln. You can check your objective on pause or on the map. Finish before taking the floor gate.

| Keeper | Request | Reward |
| --- | --- | --- |
| Iri | Find both notes of her sister's tune | Two of each part |
| Nim | Ring the north bell overhead and the south bell in side view | Two Nova casts |
| Old Tallow | Bring an equipped forged weapon | Two Flurry casts |
| Sedge | Claim a bloom from any puzzle grove on this floor | One extra heart for this run |
| Pip | Take a creature form at the kiln | Full heal and two casts of each spell |

Earlier grove saves and co-op use the bells at the far ends of the original west banks and the kiln at the spring. Co-op players read at their own pace and share quest progress and rewards. Symbiosis has one quest. Its five records are spread across the main route and both banks.

## Runs and checkpoints

Press Enter, ✕ or A to skip the opening or confirm a choice. Move with Up and Down, W and S, the stick or the D-pad. Go back with X, Esc, ○ or B. Click the browser game to focus it and enable sound.

Choose **New Run** to pick a difficulty. If you have a checkpoint, you must choose **Replace** before the new run starts. The light from the title drops into a quiet pool and the slime emerges. Use Left or Right to explore. Press **Enter**, **△** or **Y** to walk through the glowing portal, or tap **Enter portal** on a phone. Pressing confirm during the awakening skips the animation. Back returns to the title and keeps your previous checkpoint until you enter the portal. **Continue** loads the last checkpoint directly. The game saves locally on floor and room entry, after a shrine shift, when you defeat a guardian and on death. Return to the title from pause to load a checkpoint or read the journal. Changes since the last checkpoint are lost when you leave.

| Difficulty | World death | Guardian death |
| --- | --- | --- |
| Easy | Keep earned progress and return to the last shrine used on this floor, or the floor entrance before the first shift. | Retry as often as needed. |
| Normal | Restore the inventory, forms, view and room state from the start of this floor. Earlier floors stay complete. | Retry once. A second loss resets the floor. Reach the guardian again for a new encounter. |
| Hard | End the run and disable Continue. | End the run and disable Continue. |

A fall that costs a heart follows these rules only when your last heart is gone. Death saves the result immediately, even during the dissolve. Reloading or shifting views cannot restore a spent retry. A retry heals both sides. Continue uses the saved view and room, at its spawn or the paired shrine landing. It restores collected rewards, defeated foes, visited rooms, equipment, forms and spells. Living enemies start fresh. Attacks in flight and temporary effects expire.

### Camp Journal

Open **Camp Journal** from the title. Switch pages with Q/E, Left/Right or the controller shoulders. Move between entries with Up/Down. On a phone, tap a page name. Back returns to the title without changing Continue.

- **Runs** keeps each seed, difficulty, deepest floor and guardian count. The latest 128 tracked runs also record play time at save events, deaths, last region, form and weapon. Earlier entries keep their original details.
- **Bestiary** remembers the first location of each creature you encounter and whether you defeated it. Look up its family and a combat tip. [See the bestiary](../preview/camp-bestiary.png).
- **Lore** collects the five stone records you finish reading in solo. Return here to reread any chapter.
- **Recipes** keeps the parts and base stats of weapons you have equipped. [See a recipe](../preview/camp-recipe.png).

Even a Hard defeat leaves these notes in camp. New runs still start with the usual gear. Notes do not grant combat bonuses. The journal, checkpoint and separate field notes stay on this device. Clearing browser site data removes them. Seeded practice sessions leave them alone.

## Forms at camp

Start as Slime. Each of the first three guardians grants one body from its family. Solo and duo campaigns draw three bodies from the seed, for **27 lineups**. Continue, retry and save transfers preserve a solo draw. Earned bodies gather at the title camp, even after a Hard defeat. Practice echoes stay at the spring.

In solo play, press **RB / R1 / E** to change shape after the first guardian. Every shape has its own health and base speed. Switching back restores the wounds you left it with. Fruit heals the active shape and a full rest heals every shape. Losing the last heart of your current shape costs a life, even if another shape is healthy.

Match a creature’s family and watch for a mint heart. You can talk and pass through while the whole room is friendly. Hit a resident and the pack remembers you, even after you switch or reload a checkpoint. Amber eyes warn of a foe. A red exclamation mark means you’re being hunted. A violet crown marks a creature bound to Nightshade until you defeat the floor guardian. Avoid clipping friendly neighbors when fighting the bound.

Each body starts at level 1 in a new campaign. Earn 6 XP to reach level 2 and another 9 XP for level 3. Each level adds 5% of base speed. Keep using the same body to unlock its special at level 3. Switching preserves progress. Pause to see the active body's level, XP and special. Slime learns to refresh its dash on a successful parry. The other nine bodies learn the moves below.

| Guardian | Family | First form | Second form | Third form |
| --- | --- | --- | --- | --- |
| Vesper | Wing | Duskwing refreshes dash and cuts remaining ability cooldown to 0.52 seconds or less on a damaging dive. | Moonveil snares ordinary enemies hit by a dive for 1.1 seconds. | Storm Gull shoots gusts ahead and behind on every dive. A gust and the dive can both hit. |
| Cairn | Horn | Ironhorn repels ordinary foes within 56 pixels on a contact, Rush or Slam block in the first 0.12 seconds of normal guard. | Reefclaw grapples with **LT / L2 / F**. It can guard and reflect from the start, but cannot cast spells at any level. | Briar Boar rams and shoves each enemy once per dash. Holding sprint after the dash ends leaves you vulnerable. |
| Queen Morella | Spore | Morel fires a long dart through up to three enemies in a line. | Thornbud trades parry for a bomb on **B / ○ / L**. It keeps its short three-way volley. | Spore Toad fires a pod that bursts on impact, damages nearby enemies and roots ordinary foes within 54 pixels for 0.85 seconds. |

Reefclaw pulls toward a ledge, foe or wall ahead within 128 pixels. Watch for spikes and contact damage. Pulling and guarding share a 1.2 second cooldown. Jump or dash to let go. Thornbud's bomb explodes on impact or after 0.56 seconds. The blast reaches 54 pixels and stops at walls. Throwing from the ground still plants a jump sprout. Wait 1.8 seconds between throws.

Each family shares its traversal skills and guardian counters. Star wand and Thorn fan keep their own shot patterns. Press **E**, **R1** or **RB** to cycle forms. In [Symbiosis](symbiosis-playtest.md), each player chooses a distinct body at a cleared crystal.

Practice with all three rewards unlocked using `./play.sh --forms --seed=1466` for Storm Gull, Briar Boar and Spore Toad. Seeds 1451 and 1490 give the first and second columns respectively. Add `--top` for the overhead view. Practice leaves Continue and the journal untouched.

## Settings and backups

Choose [Settings](../preview/settings.png) on the title screen or pause and press **O**, click the left stick or tap **Settings**. Select a row to change sound, controller icons, camera shake, the first-room Basics prompts or the minimap. During play, click the left stick (L3/LS) or press **H** to toggle the corner map. The exit beacon and pause map remain available. These choices stay on this device. Turn Basics on again to practice in the opening room. If the active controller disconnects during play, the game pauses. Reconnect it or use the keyboard, then resume when ready.

Use the title screen for file transfers. Save a copy of your current game before replacing Continue.

1. Choose **Export save**. Save the `.moss` file in the file dialog or in your browser downloads. It contains the latest checkpoint if present, the journal and camp discoveries. It excludes settings.
2. On the other device, choose **Import save** and open your own trusted backup. Check the difficulty, floor and seed in the [preview](../preview/restore.png). Cancel is selected first.
3. Confirm **Import** to merge history and discoveries. An incoming checkpoint replaces Continue. A history-only backup keeps your local Continue. The latest 128 tracked runs retain the extra camp details. Use **Back** to return to the title.

A Hard checkpoint already recorded in this device’s journal cannot be imported here again, even after defeat. Manual backups cannot enforce this across devices. Clearing site data removes local saves and settings.

## Try the same cave twice

From the project root, run either command with Godot 4.8 installed.

```sh
./play.sh --seed=4826
./play.sh --seed=4826 --top
```

Title-menu New Run uses [composed rooms](composed-campaign.md). Add `--routes` to either seed command above to practice that campaign. The unflagged commands keep the original generator for the previews.

Use plain `./play.sh` for the title menu. Seeded launches, `--top` and `--pad-check` start a separate practice session with the original replay controls and leave the checkpoint and journal alone. The same seed reproduces the map, boss order, monster assignments, door requirements and hazards in either view. The previews use 4826. Both controller layouts work in both views.

## Guardian practice builds

Use `./play.sh --build=duelist`, `./play.sh --build=ranger` or `./play.sh --build=warden`. Add `--top` for overhead. In a local web export, add `?build=duelist`, `?build=ranger` or `?build=warden` to the URL. Append `&top=1` for overhead. These drills bypass the journal and checkpoint. Pause and press R to reset your equipment and the fight.

Each drill starts at Queen Morella on seed 4832 with nine hearts at level four, the whip, one two-part weapon, one upgrade rank and two casts. Wait for Bloom and press K just before it bursts. Attack with J and cast with F while the shield is down. Q still cycles weapons. V swaps spells when both are stocked.

| Build | Gear | What to try |
| --- | --- | --- |
| Duelist | Gale twins, Haste and Flurry | Close the gap. Cut on both sides and let Flurry follow the nearest target. Wing attacks exploit Morella’s weakness. |
| Ranger | Star wand, Flight and Nova | Stay outside blade range. Aim down the lane and leave time for the dart to travel before the shield closes. |
| Warden | Sun maul, Bloom and Nova | Time the slower swing and cast from the edge of the enlarged circle. Morella resists Horn and cannot be rooted. |

Try the Warden combination in a regular room too. With the Sun maul equipped and at least one rank of Bloom, Nova snares ordinary survivors for 0.55 seconds. Three turquoise marks show the effect. It stops pursuit on the ground and lateral pursuit in flight. Recoil, attacks, leaps and vertical flight continue. Elites and guardians are immune.

Weapon recovery begins on press. A swing deals damage in the strike animation’s contact window. A target can take one hit from the entire swing, including all its darts. Attacks use no energy. Both spells spend one charge only with a target in range and share a 0.62 second recovery. Flurry makes its first cut immediately, then one every 0.105 seconds. The last cut at maximum Echo lands before recovery ends. Casts retain their starting affinity when you switch weapons.

Run `godot --fixed-fps 60 --headless --path godot --script res://tests/test_abilities.gd` after importing the project. It checks the [recipes](../godot/game/abilities.gd), old inventory IDs, effect limits and six fights using the game scene. The fight budget is 3,600 simulation ticks per attempt. It covers this encounter only. Other guardians have different resistances.

## Touch controls

The cave and map fill the screen in portrait and landscape. Tap the folded map by Pause to open the floor chart. Rotate the phone or leave the game to pause. Your local browser preview, the public site and the iOS app each keep a separate save.

- **Walk** by sliding out from the center. Small movements slow you down. You reach full walking speed about two thirds of the way out.
- **Jump** in side view by tapping the upper arrow or pushing to the upper rim. Hold for height. Angle left or right to steer. Pull inward to prepare another jump. You can also tap Jump below Strike for a second jump when your form allows it.
- **Dash and attack** by pushing out to either side and tapping Strike with your other thumb. Hold the rim to sprint. Pull inside the thin circle and push out again for another dash once it has recharged.
- **Dash jump** away by flicking diagonally up past the rim. You can also dash sideways and roll up without lifting your thumb. Hold up for more height.
- **Climb a well** by pushing diagonally up toward one wall. Wait on the vines, then roll across the top of the stick toward the opposite wall when you want to kick. Keep the stick high as you steer over the lip. Diagonal jumps at a well skip the dash.
- **Strike down** by jumping, rolling your left thumb down and tapping Strike with your right. For an upward strike, aim up inside the rim. To drop through a shelf, hold down and tap the separate Jump button.
- **Overhead**, the entire stick steers. The rim dashes in any direction. Use Jump for a hop.
- Hold Strike to keep attacking. Tap Parry just before impact. Wing forms have a separate Dive button.
- Tap the gold-outlined arch to shift at a shrine, enter a door or trade with the merchant.
- The hammer appears within reach of a merchant or votive kiln. Tap it, choose a weapon to preview, then tap Forge or Equip to confirm. Twin parts switches to recipes that use two matching parts. At the Market, tap Upgrades to spend parts on permanent boosts for the run. Dimmed choices are unavailable.
- Tap the mint burst for Nova or pink slashes for Flurry. The number counts casts left for that spell. At zero the other spell takes over, or the button dims if both are empty. The paired arrows swap spells when both have charges. The upper strip also lets you cycle weapons and forms.
- Pause at the top right for equipment, checkpoint, title and sound. Tap the speaker to mute or unmute.

<img src="../preview/portrait.png" width="300" alt="Dewfall in portrait with the stick highlighted, action buttons and equipment strip">

## Controller and keyboard

The HUD, boss instructions and menus use pixel-art buttons. Prompts follow the last keyboard or controller you use. If the active controller disconnects during play, the game pauses. Generic controllers default to Xbox symbols. Use Square or X while paused to toggle audio, or press M on the keyboard. A crossed-out speaker beside the hearts means sound is off. A late strike on the defeat screen leaves audio alone.

Press **F2** to cycle through Auto, PlayStation and Xbox icons on this device. This changes the artwork and leaves your bindings intact. To pick a layout at launch, use `./play.sh --glyphs=xbox` or `./play.sh --glyphs=ps`.

![PlayStation prompts on the left and Xbox prompts on the right](../preview/controller-prompts.png)

| Action | PlayStation | Xbox | Keyboard |
| --- | --- | --- | --- |
| Move | Left stick or D-pad | Left stick or D-pad | WASD or arrows |
| Jump | ✕ | A | Space |
| Dash | R2 | RT | Shift |
| Parry | ○ | B | L |
| Drop through a shelf | Down + ✕ | Down + A | Down + Space |
| Enter an open door or gate | △ | Y | Enter |
| Attack | Hold □ | Hold X | Hold J |
| Upward cut in side view | ↑ + □ | ↑ + X | W or ↑ + J |
| Toggle minimap during play | L3 | Click left stick | H |
| Wing dive | R2 + □ | RT + X | Shift + J or K |
| Cycle weapon / form | L1 / R1 | LB / RB | Q / E |
| Talk to merchant | △ | Y | Enter |
| Buy | Up or down, then ✕ | Up or down, then A | 1 to 4 |
| Cast the selected spell | L2 | LT | F |
| Switch spells during play, in the Forge or at the Market | R3 | Click right stick | V |
| Open Forge | Create or touchpad | View | X |
| Switch Forge or Market page | L1 or R1 | LB or RB | E |
| Preview a weapon | Up or down | Up or down | Up or down |
| Confirm / close Forge | ✕ / ○ | A / B | Enter / X or Esc |
| Shift at a violet shrine | △ | Y | Enter |
| Pause or resume | Options | Menu | P or Esc |
| Toggle sound | □ on pause | X on pause | M |
| Reload checkpoint / title from pause | L1 / R1 | LB / RB | R / N |
| Retry or continue after victory | ✕ | A | Enter |

In overhead view, doors take 0.55 seconds to reopen after you arrive. You can move immediately. To return, press △, Y or Enter again once the door icon reappears. You can hold the stick in any direction without activating the arch.

When you or a monster walk behind crystals or plants in overhead view, [the hidden parts appear as a silhouette](../preview/crystal.gif). Yours is mint and enemies appear in coral. The position of your feet determines depth, even during a jump.

## Shift shrines

Look for a violet crystal floating over a glowing pool. Stand beside it and press △, Y or Enter. The first shrine in the starting room takes you to the left crystal overhead. Walk to the right crystal and shift back to the shelf at the foot of the shaft. Each regular room has two pairs of violet shrines.

A bright crystal is ready. It dims for 1.1 seconds after a shift, during attacks and dodges, during enemy windups and strikes, during a burrow and while projectiles are in flight. There is one shrine in a boss arena. Shifting carries over the encounter, including enemy health, attack order, recovery, shield openings, collected items and hazard timing. Enemies keep their horizontal displacement from their starting point where the destination geometry permits.

## Puzzle groves

Clear the west fork or either spell cache and look for a mossy arch with three lights. Press △, Y or Enter to visit a [puzzle grove](groves.md). On touch, look for the highlighted button.

- **Weight Garden** · Stand against the chain and press Use when the needle enters the green band. Follow the stone after each catch. The band moves and narrows each time.
- **Root Choir** · Light all four pods. Each press flips the pod and its immediate neighbors. Gold brackets show which lights will change. Press the same pod again to undo a move.
- **Glowmoth Vein** · Strike the vein to free the moth. Jump through the gold hoop, then dash through the mint hoop before landing. Overhead, line up with the marks on the ground. A missed jump leaves the vein open.

Jump onto the shelf or follow the current overhead. Gather the gold bloom for a full heal and one of each part. The left arch takes you back, even if you leave a puzzle unfinished.

## Amber passages

On every floor one exit requires a platform ascent. In overhead view, follow the amber marker to a shrine, shift and climb to the summit door. After you use it, the overhead exit unlocks too.

A different room on the route to each guardian has an arch sealed with an amber crystal in both views. Clear the room and climb the platform route to the matching shrine at the summit. Press △, Y or Enter there to enter a separate overhead passage. Its entrance has no connection to the ordinary overhead floor. Use the same shrine to return if you need to.

Cross three hazard beds on the first floor, four on the second and five on each later floor. Steer around the alternating walls between jumps. A form seal on the far door still requires the matching shape. Passing through opens the original arch in both views for the rest of that floor.

## Wall climbs and crossings

Look for braided green roots and small leaves above a shelf. Jump into the opening and push against the vines to slide. Smooth stone gives no grip. Press Jump again and steer toward the opposite wall. Alternate sides until your feet clear the rim, then steer onto the ledge. At the entrance, the ledge is on the right. Hold dash and take off close to the edge to clear the wide gaps beyond it.

In shuffled solo runs, the summit door and the amber shrine each have a wall climb on every floor. The door route gains a second shaft on floor three and the shrine route gains one on floor four. Look for a torch at the turn. If you slip in the upper shaft, the landing catches you. Both routes work as Slime.

On the approach, cracked amber platforms give you one second from the first landing. The strip drains as the stone breaks up. Jumping back onto it won’t restart the timer. If you fall, wait two seconds for it to return. The launch shelf, turn and shrine stay solid.

In side-view guardian fights, the braided roots on both outer walls let you jump above a charge. Hold toward a wall to slide, then press Jump to kick away. Keep steering back toward the same vine to gain height, or steer into the arena to dive back into the fight. The walls stay climbable during Nightheart.

From floor two, start on the wall without red spikes. From floor three, watch the spiked ball above you. Jump as it crosses the middle toward the clear wall. Your first kick should take you underneath it and up the other side.

To practice on Linux, run `./play.sh --walls=4 --seed=4826`. You start on the launch shelf in a cleared room. Choose a floor from 1 to 5 or omit the seed for a random climb. Pause and press **R** to restart. Practice leaves the campaign checkpoint alone.

Silver teeth sit on a riveted metal strip. A downward strike rebounds off the tips. Touching them costs a heart and returns you to the last bank. Red crystals and leafy briars hurt on contact and cannot be used for rebounds. Look up before committing to a high jump. A short hop fits under a low cluster.

The summit gives you a Wing and heals one heart on your first visit. After beating Vesper, switch to your Wing form and press jump again in midair to reach the pocket above the summit. It restores all hearts and gives one of each part. You can finish the climb to the door in slime form regardless of boss order.

Overhead routes can bend around rock, squeeze across a bridge or split around an island. Some hazard beds have a dry path around the outside. Jump right from the edge and keep moving until you land on dry ground. You can jump and dash together to clear raised hazards. A fresh dash can cross pits or liquid. Walking or sprinting through green poison costs one heart. Lava hits for two before armor. Standing in either liquid hurts again when your brief damage immunity ends.

A pit or raised hazard costs one heart and puts you back on dry ground. After a fall or a failed spike crossing, movement pauses for 0.32 seconds after the hit. Steer away or release and move again. Release and squeeze the trigger again to resume sprinting.

Bats and moths take an extra point of base damage overhead. A downward rebound strike gets the same advantage against beetles and crabs in platform view. Guardian shields still require the correct counter.

## Dash and parry

Tap **RT**, **R2** or **Shift** to dodge. Hold it to keep dash speed through turns and jumps. Only the initial burst protects you from attacks. Release and press again once the dodge has recharged to counter another attack. Side-view dashes preserve vertical momentum. A top-down jump is a short hop over thorns and enemy bodies. Dash through Vesper’s pulse in that view.

Touching a regular enemy costs one heart. Running into a crowned enemy or hitting either at dash or sprint speed costs two before armor. A hit interrupts your attack, knocks you back and staggers you for about 83 milliseconds. Release dash to sprint again. Jump over enemies, parry, or use Duskwing’s dive to cut through them. Guardians only hurt you with their attacks.

Every form except level 3 Thornbud can parry. At level 3, Slime refreshes its dash when it blocks contact, Rush, Slam or a projectile. Tap **○**, **B** or **L** just before contact to knock a regular enemy back or reflect a projectile. Slime, Duskwing and Morel have a 0.18-second window and a 0.75-second cooldown. Ironhorn and Reefclaw hold their guard for 0.46 seconds and need 1.2 seconds between guards.

As Duskwing or Moonveil, hold dash and tap attack to dive, even mid-sprint. You can also hold attack and squeeze dash. The dive hits each enemy once with Wing damage and shares a cooldown with parry. Holding both buttons won’t repeat the dive.

![Cairn’s dive prompt on PlayStation and Xbox](../preview/dive.png)

## Jump height

In platform view, tap jump for a low hop. Keep holding to clear a shelf. Releasing during the rise shortens the arc. This also works for Duskwing's second jump. You can steer or reverse direction in the air. Jumping just before landing or just after leaving a ledge still counts.

| Time held at 60 Hz | Rise from level ground |
| --- | ---: |
| 1–4 ticks, up to 67 ms | 24 px |
| 7 ticks, 117 ms | 37 px |
| 10 ticks, 167 ms | 51 px |
| 15 ticks, 250 ms | 67 px |
| 27 ticks or more, 450 ms | 81 px |

## Explore and backtrack

The five floors contain [20 regions](../preview/biomes.png). A new solo run can start in any of them. The portal leads to one of six starting layouts. Continue brings back the same layout and biome. Earlier saves and co-op keep the original Dewfall entrance. Every floor deals three regions along the main path and a fourth on its branches. Entering a new region changes the landscape, local species, palette, weather and some overhead hazards. Pause to see the region name.

Look through the rock openings for the lighthouse and waves in [Saltwind](https://venetanji.github.io/mosslight/?demo=coast) or the flowering hills in [Honeystep](https://venetanji.github.io/mosslight/?demo=climb). Both practice links start at a shift shrine so you can explore both views without changing your campaign save.

Mint brackets mark your current room on both maps. When they surround a gold key, you're in the market. The corner map says **Market closed** until you defeat the last enemy there. Approach the merchant's lantern and use the door button. Purchases spend the most plentiful part first. Keys and charges carry across rooms and floors.

| Item | Floor 1 base price | Use |
| --- | ---: | --- |
| Nectar | 3 | Restore three hearts. |
| Vault key | 5 | Open a spring vault before earning its form. The key is spent on entry only if the form is missing. |
| Nova | 4 | Two casts. Hit all enemies within 114 pixels. |
| Flurry | 4 | Two casts. Each cut targets the nearest living foe within 88 pixels, up to four hits. |

Nectar goes up by one part each floor. Keys and spell packs go up by two. Each spare key or full pair of casts of the same spell adds another two parts on floor one, rising by one per floor. Using them brings the price back down. The Market shows the exact cost of the next purchase.

Buying a spell equips it. Pull **L2** or **LT** once to cast. Release it before casting again. An empty cast with no nearby enemy costs nothing. When you have both spells, the HUD shows the selected spell next to the trigger and the reserve next to the right stick. Click the right stick to swap without spending a charge or interrupting a spell in progress. When one spell runs out, the other equips automatically.

On the keyboard, use **F** to cast and **V** to swap spells. The previous **F** menu shortcut also works inside the Forge and Market.

Press **E** or either shoulder button in the Market to buy upgrades for this run. Rank one costs seven parts plus three per floor after the first. Rank two costs 17 plus five per floor after the first. One upgrade costs two fewer parts per rank each floor. The sale rotates as you descend.

| Upgrade | Benefit per rank |
| --- | --- |
| Haste | Reduce weapon recovery by 8% of its base duration. |
| Flight | Increase weapon projectile speed and range by 20%. |
| Bloom | Add one power and 20 pixels of reach to Nova. |
| Echo | Add one cut to Flurry. |

The five floors have 12, 14, 16, 18 and 20 rooms east of the western fork, including each entrance. The optional western paths vary with the seed and include four extra rooms per floor in new solo runs. New Run picks a seed outside your journal until all 9,000 are used. A checkpoint from the nine-room version keeps that floor’s layout until the next gate.

Look for bonus trials in two rooms after the shop, on a branch and at both bells beyond Lantern Crossing. Watch the prompt above the fight. Clear the room without taking damage, block at least one hit, or beat the countdown. The timer starts when you act and carries over when you shift views. Completing the objective and clearing the room awards one of each part. Missing the bonus leaves the exits available once the room is clear.

Regular rooms hold three enemies on the first floor, four on the second and five on each later floor. The entrance starts with fewer foes, and each guardian fights alone. The corner map appears when you clear the first room and reveals rooms as you visit them. Pause to see a larger map and a key to the door symbols.

| Mark | Meaning |
| --- | --- |
| Gold star | An open exit leads to an unexplored room. |
| Blue check | You have already used this connection. You can return in any shape. |
| Red padlock | Clear the enemies in this room. |
| Purple padlock | Defeat the matching guardian to earn the form shown on the arch. |
| Mint open lock | You have the required form. Change shape to open the door. |
| Amber crystal | Climb to the high shrine to enter the overhead passage. |

### Floor map

![Floor map with two pins and a direction to the boss](../preview/atlas.png)

Pause and press **Enter**, **Triangle** on PlayStation or **Y** on Xbox. On a phone, tap **Map**. Mint corners show your location. Gold corners show the room you selected. The region name and a local clue appear below the map. Lines connect visited rooms. A short branch ends at the symbol for a door you haven't taken.

| Map action | Keyboard | PlayStation / Xbox | Phone |
| --- | --- | --- | --- |
| Select a connected room and pan | Arrows | D-pad | Drag to pan, tap a room |
| Cycle three zoom levels | Q | L1 / LB | Zoom |
| Add or remove a numbered pin | Enter | Cross / A | Pin or Unpin |
| Guide me to the next pin | E | R1 / RB | To pin |
| Change hints or stop tracking a pin | J | Square / X | Hints |
| Return to pause | X or Esc | Circle / B | Back |

**Explore** suggests the nearest available branch. Choose **Boss** for a direction to the guardian after the fight, or **Off** to hide directional hints. A locked door still needs its form. Pin a cache or the market before leaving, then use **To pin** to follow a route through rooms you've seen. Press again to switch destinations. Pins survive shrine shifts. Moving to a new floor or loading a run clears them.

In Explore mode, when you run out of local exits, follow the moving gold dots to the nearest accessible branch on the discovered map. After every available branch is explored, the dots lead back to the cleared guardian room.

The entrance teaches wall jumps. The seed carves 10–18 chambers between it and the guardian arena. [See the four shapes in a single seeded floor](../preview/chambers.png). Viaducts have long sprint jumps, ravines double back on tight ledges, cascades mix drops with climbs and thickets hide loops around islands. Later cascades chain up to three overhead hazard beds in each arm. The two views share exits and encounters. Each has its own terrain.

**[Platform routes](../preview/platform-growth.jpg)** start on uneven banks. Look up from the lower path to spot the first ledge. Some climbs have a second way up. Follow the tunnel when the ledges double back, then drop through the opening under the summit to return to the lower path.

**[Overhead routes](../preview/overhead-growth.jpg)** bend around rock islands and widen into clearings. Follow the stepping stones through the middle or take a side passage to a shrine or door. Some paths loop back together. Use the [plants, crystals and ruins](../preview/scenery-placement.jpg) as landmarks when you return to a room or load a checkpoint.

Vesper, Cairn and Queen Morella appear in a shuffled order. Absorbing one of these three grants a smaller playable form. Rimeheart and Kilnhorn follow. Main routes can require forms from earlier floors. Every floor has a spring vault on a side branch. The first three vaults normally require the current guardian’s form. The last two reuse an earned form. Clear the vault for a full heal and an extra maximum heart for the run.

After the first four guardians, take the left arch to return to the maze or use the glowing gate to leave the floor. Descending leaves unclaimed vaults behind. Visit the fifth vault before fighting Kilnhorn. Breaking his shell starts the final battle immediately. The gate stays closed until Nightheart falls.

In side view, look for exits at ground level and at the summit. There are solid floors under every room. Glowing thorn wheels follow dotted tracks. Wait for an opening, jump, dash or guard. A hit costs one heart.

## Hunting on uneven ground

[Watch the Rime hare, Chain mole, Pearlfin, Petal koi and the first three guardians in action.](../preview/hunting.webp)

In side view, hold Up as you attack to strike above your head. You can do this while jumping. The wand and Morel shots follow the swing. Release Up after starting the attack to keep moving without turning the cut. Overhead, the stick still aims in eight directions.

- The Rime Hare, Bell imp and other ground hunters crouch, commit to a landing spot and jump across a step. You can move under them.
- Chain moles, snappers, asps and snails can dig below the floor. Watch the sparks and eyes in the dirt. Their exit stays fixed for 720 ms. Step clear, then strike as they break the surface.
- Owls, bats and both predatory fish cross banks in the air and dip toward the slime. A creature’s shape determines how it moves. Its family determines its attacks, resistances and drops.

## Crowned enemies

Each region has a fixed trio. In Cinderwood, for example, bats, Cinder foxes and thorn buds drop Wing, Horn and Spore parts. The fox lives only in Cinderwood. The route and vault crowns belong to the region's own species. Defeat a crowned enemy for two XP and three matching parts.

**Two additional rivals** roam different side rooms on each floor. Look for a gold crown beside an unexplored arch. A form seal can still apply. In Symbiosis the rival's health scales once with the party size on entry.

- **Squallwing** dives, then strikes a ring around itself. Stay inside the eye or move beyond the ring. Below half health it opens with a fan of bolts.
- **Brambletusk** charges into a slam. Parry a charge to cancel the whole combo. At half health it turns for a second charge before the slam.
- **Mirebell** fires a spread and marks your position. At half health it fires five shots and marks both a center and an outer ring. Stand in the gap between them.

| Floor | Main route crowns | Vault crowns | Guardian HP | Phases |
| --- | ---: | ---: | ---: | ---: |
| 1 | 0 | 1 | 24 | 2 |
| 2 | 1 | 1 | 36 | 2 |
| 3 | 2 | 1 | 54 | 3 |
| 4 | 3 | 1 | 72 | 3 |
| 5 | 4 | 1 | 104 | 4 |

**Brand** marks where you stood when the windup began. Move clear of the filled circle. From floor three, **Crown** also threatens a ring around the attacker. Stay close inside the hollow center or move beyond the outer rim. After either blast a miniboss needs 1.35 seconds to recover. On the last two floors, wounded minibosses fire a five-shot **Volley** before the blast.

## Read the fight

Touching a regular monster or miniboss costs one heart and knocks you away. Guardians only deal damage through attacks. When a guardian hits you, look under its health bar for the attack name and hearts lost. The defeat screen also shows the final hit.

The **Briar boar** picks a direction when it flashes. Jump over its charge, sidestep it overhead, or tap **L**, **B** or **○** just before impact to knock it back and stun it. At half health a crowned boar turns for a second charge. Parrying the first cancels the second.

The **Crowned Cinder Fox** takes half damage while its orange armor is up. Dodge its rush and punish the opening after a blast. At half health it turns for a second rush, then fires a volley before its next blast. Watch for the safe band during Flare.

Lantern moths weave through the air and fire a fan of shots. Crystal crabs rush in and retreat after a slam. Thorn buds attack from farther away. Their families determine resistances and the parts you collect.

Watch wings fold, claws rise and petals open before an attack. Moving rows of darts, bats or seeds show where Rush, Bolt and Fan will go. Step outside the rising shards before a Slam. The first room starts with a single opponent. An amber chevron points toward the nearest offscreen foe. Attack sequences get longer on later floors, and the new variants can chain attacks from the first floor. Try leading one into the other's charge or shot.

Faster enemies carry a gold lightning bolt. The fastest carry two coral bolts. Deeper floors and the XP of your most practiced shape increase the number of fast enemies. A room keeps its ranks through a level-up, a return visit or a shrine shift. Guardian timing follows the floor and phase.

A miniboss can block shots from a distant ledge or across a wall and mark your position for a blast. Move outside the circle, then shoot during its recovery. Moving close also gets past this defense.

![Ordinary, one-bolt and two-bolt enemies](../preview/tempo.png)

| Mark | Shorter warning | Shorter rest between attacks |
| --- | ---: | ---: |
| One gold bolt | 12% | 18% |
| Two coral bolts | Up to 24% | 35% |

Even the fastest warning lasts at least 420 ms. A bolt flashes white while an enemy prepares to strike.

A mint up chevron beside a damage number means you hit a weakness. A coral down chevron means the target resisted the hit. Pause to see the nearest enemy's resistance and weakness. A blue diamond marks that enemy in a group. These matchups also apply to bosses, friendly fire and your absorbed forms. Resistance halves damage rounded down to at least one. Weakness adds 50 percent rounded up. An ordinary slime takes neutral damage.

| Family | Attack type | Resists | Weak against |
| --- | --- | --- | --- |
| Bat / Lantern moth / Duskwing | Wing | Spore | Horn |
| Beetle / Crystal crab / Ironhorn | Horn | Wing | Spore |
| Mushroom / Thorn bud / Morel | Spore | Horn | Wing |

## Compare weapons

In solo play, clear the area and stand by the gold anvil at a market or votive kiln. Open the Forge with **Create** or the touchpad on PlayStation, **View** on Xbox, or **X** on the keyboard. Move up or down to preview a recipe. Press **E** or either shoulder to switch between mixed and matching parts. A lock shows what you still need. Confirm with **Enter**, **✕** or **A** to forge and equip. Re-equipping a weapon is free. Press **1 / 2 / 3** inside the Forge for a recipe. Use **Q** or the left shoulder to cycle owned weapons anywhere.

![Forge showing the ingredients and a Morel's Wingblade preview](../preview/forge.png)

**Base hit** includes your current level before enemy defenses and weaknesses. Reach measures the melee swing in pixels. Cooldown includes Haste. Mint arrows show an improvement over the equipped weapon and coral arrows show a tradeoff. Switching weapons keeps the current cooldown.

The whip takes the attack type of your form. Other weapons set their own melee type. Thornbud fires a spread. At level 3, Morel's dart pierces and Spore Toad's pod bursts and roots nearby foes. Star wand and Thorn fan use their own pattern instead. Shots deal Spore damage. The blade and its shots can hit a given enemy only once per swing. Gale twins cut both ways on horizontal swings. Sun maul increases knockback and lets Nova root ordinary foes with at least one Bloom upgrade.

| Weapon | Parts | Level 1 hit | Recovery | Attack type |
| --- | --- | ---: | ---: | --- |
| Gel whip | Starting weapon | 2 | 780 ms | Current form |
| Wingblade | Wing + horn | 2 | 580 ms | Wing |
| Briar pike | Horn + spore | 4 | 1140 ms | Horn |
| Star wand | Wing + spore | 2 | 1020 ms | Spore |
| Gale twins | Two wings | 2 | 550 ms | Wing |
| Sun maul | Two horns | 4 | 1030 ms | Horn |
| Thorn fan | Two spores | 2 | 1180 ms | Spore |

Ordinary monsters have 7 to 10 HP on the first three floors, 12 to 14 on the fourth and 15 to 17 on the fifth. You reach full weapon power at level 3. Charges and projectiles get faster with each descent.

| Weapon hits to defeat a fresh monster | Neutral or weak | Resisted |
| --- | --- | --- |
| Levels 1–2 | 3–5 | 3–5 |
| Level 3, floors 1–3 | 2 | 3 |
| Level 3, floors 4–5 | 3–4 | 3–4 |

The game applies the matchup first, then limits damage per weapon hit to keep fights in these ranges. A swing and its projectile can hit separate enemies. Each monster takes damage only once per swing. Spells and friendly fire can deal smaller amounts. Guardians use their own health and phase rules.

An ordinary defeat grants 1 XP, a miniboss 2 and a guardian 3. The body that launched the killing attack earns the XP, even if you shift before impact. Living teammates earn the same amount on their current body. Passing peacefully gives no kill XP.

| Body level | Total XP | Movement speed | Base hit bonus |
| --- | ---: | ---: | ---: |
| 1 | 0 | Base | 0 |
| 2 | 6 | +5% | +1 |
| 3 · Special unlocked | 15 | +10% | +3 |

Level 3 is the cap. Earlier campaign saves retain their shared XP track. Leveling restores up to two hearts and raises maximum health up to ten hearts plus vault rewards. Floating hearts restore two HP.

## Break a boss shield

Look beside the guardian's health bar for **Shielded** or **Open**. The violet shield flashes gold when it blocks a hit. Translucent warnings show the attack path or danger zone. They brighten as the attack approaches, then the attack lands in solid color. The strip at the bottom names the attack, shows what to do and fills as you run out of time. For Pulse and Bloom, the flash marks when to act.

Counter the guardian's special move to split the shield. When the guardian falls and gold stars circle its head, move in. The mint bar under **Open** shows how much time you have left. The shield returns when that bar empties or you reach the next mark on the health bar.

Each phase shortens the opening and changes the attack sequence. Starting in phase two, watch for Brand, Crown and Volley mixed in at random. Only the guardian's signature counter breaks the shield. Pause to review it. In Kilnhorn's fourth phase, **Flare** traps you in a marked circle with a second blast outside it. Step into the clear band between the two or dash beyond both.

![All five guardians knocked down, in platform and overhead views](../preview/knockdown.png)

| Boss | How to open the shield | Reward |
| --- | --- | --- |
| Vesper | On Pulse, jump above the shockwave or dash as the overhead pulse lands. | Duskwing or Moonveil gains a second jump, longer dash and a forward dive. |
| Cairn | Face Cairn and dive into Fault in Wing form. If you haven't earned a Wing form yet, land a close strike during Fault. Retreat outside the circle to avoid the blast if you miss. | Ironhorn or Reefclaw halves damage after resistances and extends the parry window. |
| Queen Morella | Guard against Bloom in Horn form. If the Horn form is still locked, parry as Slime. Both forms get a 0.58-second guard during Bloom. | Morel or Thornbud adds Spore shots to melee attacks. |
| Rimeheart | Escape the ring of ice before it bursts. Dash toward open space. | Two Flurry charges. |
| Kilnhorn | Hit the glowing horns twice during the windup. Flurry can break the shield and keep cutting. If you miss, get outside the marked circle. | Nightheart emerges from the broken shell. |
| Nightheart | Jump over Pulse or dash through it overhead. Stand in either beam during Eclipse. Hit twice during the Kiln windup. Each counter opens one segment of the eye. | Dawn returns to the spawning pool. |

Nightheart locks its charge onto the marked lane. Jump over it from the floor or vines, or dash across it in overhead view. The shielded eye deals 2 damage on contact. Approach when it opens and step away before the shield returns. In the second phase, move again after the five-shot volley. The next fan aims at your new position. In the final phase, wait for the return charge before closing in. Direct attacks deal 4 damage in the first two phases and 6 in the last. Missing Pulse costs 6 and getting caught in Kiln costs 8 before protection.

The first confirm during the closing scene skips to the final view. Confirm there to carry your forms and gear into a new cave, or choose Title. A boss retry earned after the shell breaks starts at Nightheart. The normal difficulty limits on retries still apply.

Winning gives three XP and heals the slime. The first three victories transform you into the newly unlocked body. Defeating Rimeheart grants two Flurry charges. A boss retry restores both sides to full health. Winning the final floor lets you start a new cave with the same level, gear and forms.

## Source and limits

BFL Studio generated the backgrounds in `worlds.png`, the six action clips for each regional monster and all five guardians, and the willow motion. The willow plays 60 keyed frames forward and back. The shader blends adjacent drawings for the willow and regional foliage, keeping roots planted. The game loads finished art locally and animates the opening cave water with a shader. See [creature animation](#creature-animation) for the timing and texture layout.

- `godot/game/cavern.gd` generates a branching room tree before placing foes or drawing either projection. A distant leaf becomes the boss arena. The two views share room identities and encounters. Side chambers start as solid rock. The generator digs the rooms, shafts and gaps on a 16-pixel grid. Collision and the cached rock artwork use those same cells. The starting rooms have their own layouts, and boss arenas fit a single screen. A separate seeded stream assigns boss order, form locks and thorn rails before either view is generated.
- `godot/game/pad.gd` translates Godot joypad events and handles the stick dead zone, trigger threshold and single-press interactions. Launch with `./play.sh --pad-check` to log the first occurrence of each mapped game action for testing.
- `godot/game/atmosphere.gd` animates moss, steam, embers and thorn wheels. `vault.gdshader` draws ripples and reflections from the existing pixel backdrop. `light.gdshader` adds screen-space glows around the avatar and braziers. These effects run locally and use the simulation clock, including pause.
- `godot/game/combat.gd` defines the resistance table, randomized attack sequences and warnings. `godot/game/run.gd` handles movement, damage, cooldowns, boss phases and progression. It adapts Bellfall Vale's buffered jump and coyote time and reuses `godot/actions.gd` for active frames.
- `godot/game/mosslight.gd` keeps a 640 × 360 camera while drawing at the selected resolution, reads v1 atlases through `godot/pack.gd` and draws equipment separately from the body. Regenerate the procedural artwork, manifests and synthesized effects from the repository root with the dependencies in `requirements.txt`.

```sh
python -m tools.actors
python -m tools.caves
python -m tools.icons
python -m tools.sound
python -m tools.foley
```

All seven form packs have 144 idle poses per second and 72 poses per half-second stride. The bestiary uses the same idle drawings. These original characters have four palettes, east, north and south rows and a mirrored west view. Each pack has 72 strike poses. Duskwing normally uses its independent wing rig and switches to its own 72-pose dive and 108-pose stagger. Six timing keys still control the strike, with the hit window stored in the pack manifest. Weapon poses sample that clock independently. Each attack has 72 samples, including downward strikes. The nine combat effects each have 144 samples. Defeat animations use 120 samples for ordinary forms and 180 for Slime. The Wingblade alternates a sweeping cut and a low rising cut. The flexible whip, thrusting pike and casting wand have their own paths.

The 16 pieces in `fragments.png` came from a BFL Studio FLUX 3.1 Image pass using `grotto.png` as a reference. Each tile measures 64 × 64 pixels. The room generator combines rocks, plants and ruins into clusters, hangs lamps beneath platforms and reflects distant arches in the water. The game reserves room for doors, pickups, torches and landmarks before placing plants. Each cluster must fit on its support. If both edges are crowded, the generator tries a smaller cluster or leaves the ledge bare. Roots and swinging hooks sit behind the opaque part of the tile. Both Studio sheets ship as finished art and are independent of the sprite generators.

The eight alternate landmarks in `grotto.png` were generated in BFL Studio with FLUX 3.1 Image using the original `landmarks.png` as a reference. The four original landmarks and eight variations are included in the game. A room keeps its selection through camera moves and return visits. The seed, depth, room and side determine which plants and ruins appear. This selection does not consume gameplay random numbers. Hanging moss shares a 64-phase sprite sheet. The overhead renderer draws the tile floor and its shadows into a texture once per room entry, then moves that texture with the camera.

This is a short keyboard and controller prototype. There are no party battles or touchscreen controls.

## Verification and reuse

`godot --fixed-fps 60 --headless --path godot --script res://tests/test_travel.gd` checks 534 uphill and downhill crossings. All 26 enemy types chase the slime across single steps and over ridges or pits with level banks. The test counts swings in 288 weapon duels across both views. It also checks the burrow warning, each power tier, upward attacks with every weapon and how airborne enemies recover from a hit. The display tests use keyboard input and simulated controller events.

`tools/check.sh` includes headless route tests, live keyboard input and simulated controller events. `tools/render.sh` renders two full runs under Xvfb. The rendered tests use PlayStation prompts in side view and Xbox prompts overhead. Pass `--glyphs=auto` to render the keyboard prompts with the scripted keyboard route. Add `movie` to record selected fights and traversal at 15 fps. The tests cover every phase of all five bosses, shield failures, boss retries, friendly fire, typed damage, cooldown preservation, fusion, form unlocks and replay. Geometry checks cover the room graph, shelf spacing, floors, doors and spawn points on 64 seeds across five floors. The default scripted combat route uses seed 4826. Run `tools/render.sh --seed=5` to try another. Seeds 1, 2, 4, 5, 6 and 12 exercise the six orders of the first three bosses.

Tested engine pin was Godot 4.8 stable `6b1d9928d`. Observed upstream engine HEAD was `1c20993ef387` and [demo HEAD](https://github.com/godotengine/godot-demo-projects/tree/64e8cd6dd1495acf1dfa1461d632b9b18abeab0e/2d/platformer) was `64e8cd6dd149`. The installed engine and original samples remain unchanged. See [third-party notices](../THIRD_PARTY_NOTICES.md).

## Audio and transitions

Pause with **P** and use the **Mix** panel on the left. Select a row with Up or Down and change the level in 10% steps with Left or Right. The D-pad works the same way. On a phone, pause and tap **Mix** on the game canvas. Tap the minus or plus side of a row, then **Back**.

| Channel | What it changes |
| --- | --- |
| Music | Exploration and guardian themes |
| Ambience | Regional weather, gusts, nearby springs and braziers |
| Effects | Movement, interaction, weapons and pickups |
| Warnings | Creature calls, attack releases, damage, shield breaks and victory or defeat cues |

**Reduced** turns off ambience and lowers the volume and number of simultaneous ordinary effects. It preserves the warning level you chose. You can also start with `./play.sh --reduced-audio`. **M** still mutes everything without changing the four levels. The four levels, master mute and Reduced audio persist on this device. They stay separate from exported runs.

A shrine shift keeps the current loop playing and replaces the door sound with the shift cue. Entering or clearing a guardian room crossfades the two tracks over 0.55 seconds. The music softens in overhead exploration and during danger. Environmental events wait while enemies wind up. Each of the 20 regions has its own ambience. Crossing into a different biome fades the sound over 0.85 seconds. Pause and the map freeze world sounds while you adjust the mix.

The score uses six original Suno v6 instrumentals. Each loop has a 2.4-second crossfade at the seam. Music continues across doors on a floor. Guardians keep their themes in every boss order and the exploration music returns when a guardian falls. The final two floors and guardians reuse the first two exploration and guardian tracks. Pause, the shop and fusion lower the music. M toggles the entire mix, as does the attack button in the pause menu.

| Encounter | Track | Loop length |
| --- | --- | --- |
| Dewfall | Dewfall Lanterns | 82 s |
| Blue Ruins | Tide under Glass | 95 s |
| Sporeheart | The Breathing Wood | 99 s |
| Vesper | Vesper in Freefall | 99 s |
| Cairn | The Mountain Strikes | 80 s |
| Queen Morella | Morella’s Wild Waltz | 96 s |

Suno also generated the victory and defeat stingers and the source sounds for doors, jumps, blades, magic, impacts and three creature calls. The edited clips are included in `godot/sound`. Run `tools.sound` to rebuild the synthesized effects, then `tools.foley` to layer them with the included clips. The [field sound guide](field-sound.md) covers the new OpenAI Sound recordings. All playback is local.

Enemy voices mark the start of a windup. Larger monsters call at a lower pitch. Related attacks share release cues. A Fan sounds like three quick notes, while a Bolt has a single sharp attack. A blocked strike, resisted hit and weakness hit each sound different.

Room entry reveals the new scene over 260 ms while accepting input. Defeated monsters shed wings, shells, caps, claws or petals and release motes that fly to the player. A finishing blow pays out immediately. Lethal damage freezes the fight for a 1.2-second animation as the slime collapses and a sprout rises from the puddle. You can retry or return to the title during the animation. Run `godot --headless --fixed-fps 60 --path godot --script res://tests/test_impact.gd` to check combat feedback, music switching, transitions and retries. Run with a display and omit `--headless` to save frames in `work/hit`.


## Creature animation

[Watch four short encounters](../preview/creatures.webp) or [compare all 20 regions](../preview/biomes.png).

Each of the 20 regional species and all five guardians has a dedicated BFL Studio Canvas. All six actions share one approved character design. Each has a separate Blender movement guide and a separate five-second Full HD video. For example, in the right-facing gallop the forepaws land ahead of the fox, sweep left on the ground, tuck up and reach to the right. The left-facing gallop mirrors the same sequence. The cobra uncoils as it moves and coils again for a bite.

The 150 source videos run at 24 fps. Slowing the guide lets each 5-second take capture 120 intervals. The offline process checks the endpoints and character outline, removes the background, aligns the feet and joins nearby loop phases with a few interpolated frames where needed. One palette serves the entire character. The game holds one regional or guardian animation texture at a time. It needs no video decoder or Studio connection.

The game uses Art C throughout. Both source sets use 24 columns and 20 rows. [Art C](../godot/game/pixel_c/) starts with 56 × 56 cells and 18 colors for regular creatures. Guardians use 100 × 100 cells and 26 colors. The renderer aligns their outlines to whole world pixels. The [original Art A source sheets](../godot/game/motion/) keep the 112 × 112 cells and (56, 88) ground pivot for asset reference. [The renderer](../godot/game/motion.gd) maps the poses to the combat clock.

| Action | Cells | Timing |
| --- | --- | --- |
| Idle | 0–119 | Breathes and blinks at 144 poses per second. |
| Travel | 120–239 | Loops at 144 poses per second while the creature moves. |
| Windup | 240–323 | Follows the actual warning window, including faster variants. |
| Strike | 324–377 | Covers the 380 ms attack window. |
| Recoil | 378–407 | Regular hit reactions and crowned enemy recovery. |
| Guardian knockdown | 422–458 | Fall for 320 ms, breathe on the ground, then rise over the final 380 ms of the opening. |
| Defeat | 408–479 | A guardian already on the ground continues from its fallen pose and fades as you absorb the reward. |

Timed actions blend neighboring poses on each display frame. A held pose or hit pause can still repeat a drawing. The camera, physics and combat timers stay fixed when you change resolution. The browser remembers your choice on devices with local storage. Smaller screens start at 720p and larger ones at 1080p. The 4K option increases the display buffer. The source clips use the same Full HD preset for every display. Slower screens skip intermediate poses.

The [frame scan](../tools/check_motion.py) checks every cell. The [timing test](../godot/tests/test_motion.gd) covers action boundaries, movement and room changes. The [render test](../godot/tests/verify_motion.gd) checks a full travel loop at 144 Hz, pause, mirrored pixels and defeat animations in both views.

## Flight animation

Mosslight draws the player, enemies, projectiles, particles and camera between 60 Hz physics updates. Cave bats and the Duskwing form use 96 separately drawn wing poses per two-thirds of a second. The other six forms at the title camp each have a one-second loop of 144 poses. The renderer picks the current pose by elapsed time, allowing a 144 Hz display to show the whole cycle. A slower display skips poses without changing attack timing. Each wing outline grows from the filled membrane at that pose, keeping the edge connected through turns.

A FLUX 3.1 Video take in BFL Studio supplied the motion reference, using the game's original violet bat. The 24 fps take extended the wingtips past its edges. The joint positions in `tools/actors.py` reconstruct a complete beat from frames 48 through 63 with the cropped tips extended. The generator interpolates elbow, fingertip and wingtip positions, then redraws the membranes, outlines and highlights on the pixel grid. Faces animate separately so a screech can begin during any wing pose.

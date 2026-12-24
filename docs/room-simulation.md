# Room simulation

`Run` is the solo API and the per-actor state. A run owns its own motion, hearts, timing, gear, spells, cosmetics and signals. Its `world` owns the two projections, encounters, projectiles, shared timers, map progress, key pool and merchant site. The forwarding properties let the renderer, checkpoint code and combat routines keep their existing field names.

`mosslight.gd` samples the controls. Both that entry point and the previous `step` API drive `World.tick`. A 60 Hz tick handles movement and queues strikes, advances room clocks once, resolves strikes and terrain, runs the encounter once, processes spells and pickups in seat order, then advances projectiles and visual effects. Button presses still enter via `action`. Combat RNG and cosmetic RNG have independent state.

For a scripted room, attach a second actor with `var b=a.room_partner()` and submit both frames together to `a.world.tick([a,b],[frame_a,frame_b],1.0/60)`. This test API assumes one room and one view. The first active actor draws attacks and resolves projectiles. Only the actor collecting an item or landing the killing hit receives the reward. The other actor can move, attack and take contact damage. Party targeting, shared rewards, transitions, retries, saves and networking remain outside this experiment. No second actor is spawned by the game.

Run `godot --headless --path godot --script res://tests/test_world.gd` after import. A change to a fixed trace should be investigated on the same Godot build before updating expectations. The reference is merged main 16d11a9, Godot 4.8 official Linux x86_64.

# GHATLINE M8 — walking, passengers and fuel stops

- Base: the M7 mechanical systems candidate, stacked on owner-approved M6.1. Active branch `feat/m8-character-npcs`. M7 and M8 are separate review commits and both remain unmerged.
- Stop, hold H and press P to step outside. Walk with WASD/arrows and mouse. Press P back at the driver's door. The same car retains M7 mechanical condition and fuel, its parking brake holds it stationary, and the car's engine/electrics can continue to run. The pause menu still pauses the world. Existing menu and driving controls were not redesigned.
- Two offline passenger routes: Larch village to Larch petrol and Bell village to Pine petrol. Stop safely, exit, and press F with the passenger and vehicle nearby. The rider is visible in the car and stays until local drop-off. Inside the actual petrol forecourt, hold F outside a stopped, engine-off car to refuel; release F to stop.
- Godot 4.8 locally verified 36 walking, 39 passenger and 32 integrated checks. The integrated test checks cameras, access blocks, mechanical state, pause, passenger pickup and drop-off, and refuelling. See `docs/testing/M8.md`. Hosted Windows startup and physical playtest are separate gates.
- No M9 work yet. No merge, tag or publication without approval. The user deferred the menu redesign. All six workers in the M7/M8 batch used GPT-6.2 Astra Ultra, three per milestone.

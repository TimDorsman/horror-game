# Caretaker source assets

Build from the project root using Blender 4.5 with `blender --background --python art/build_caretaker.py`. The Blender scene references the PNG files in the project root. Godot assigns them by material name at runtime, so the GLB has no duplicate image payload. Run Godot with `--import` after rebuilding the model.

The three original textures were made with the built-in ImageGen tool. The mask UVs and relief follow landmarks of this particular scan. A replacement scan will require new landmarks.

## Design and verification

The existing [standing](../caretaker.png) and [rush](../caretaker_rush.png) designs informed the uniform, filter hose, stance and hooked fingers. The face takes a different direction, with recessed eyes and a stitched hide drawn tight over a bony brow. [WorldWide FX's account of creature modeling](https://80.lv/articles/creature-design-in-the-offering-creating-the-abyzou-demon) informed the use of asymmetry, tooth proportions and small details around moving tissue.

The arms follow the traveling bend described by [Gutfreund and colleagues](https://pmc.ncbi.nlm.nih.gov/articles/PMC6578955/). The shader keeps each base inside the jaw until the arm clears the teeth, then bends the shaft and its two rows of suckers together. The optional ray tracer reads the resting mesh inside the throat. Its shadow rays can't follow the vertex shader's deformation.

Run these checks from the project root using Godot 4.8.

- `godot --script res://art/check_caretaker.gd` captures the approach, profile, rush and grab. Append `-- --trace` to check F7 on supported hardware.
- `godot --script res://art/check_rush.gd` runs the full physics encounter and captures all six wet cues on isolated buses. It also checks lightning interruption and camera recovery.
- `godot --fixed-fps 60 --write-movie art/encounter.avi --script res://art/record_encounter.gd` records a [short preview](Caretaker.mp4) with a scripted approach and steady hall lights.

## How the Caretaker finds you

A small state machine in [caretaker.gd](../caretaker.gd) runs on the active haunted floor. The cover planner still picks a hidden ambush. Once there, the Caretaker faces the opening and gets new information from sight and sound.

- **Sight.** The field of view spans about 140°. The Caretaker watches a distant target for 1.6 seconds before stalking. A clear lane within 5.2 m triggers a rush. While investigating a noise or searching, it can charge from 9 m. A wall blocks vision and low furniture can block movement even when the player is visible.
- **Hearing.** Walking contacts carry 2.5 m, full sprint and ordinary coughing 10 m, landings 12 m and forced coughs 15 m. An obstruction cuts range by a quarter. Each sound marks a position at that instant. The head tilts during a 0.68 second pause. Repeated footsteps update the destination without restarting the pause.
- **Search.** The Caretaker checks the last reachable sighting or sound and sweeps both sides for 3.4 seconds. It can pick up a fresh clue or give up. It checks the ambush turn and generated doorway approaches against live collision and floor support. If a complex obstacle leaves no local route, it searches where it stopped.

Try sprinting near a doorway on floor 10, then walk away before the footsteps reach the hall. Listen for the two short sniffs. Compare this with standing in sight at the same distance. Run `godot --headless --script res://art/check_perception.gd` to check perception, movement and the spatial audio cues.

### Design references

- [Frictional Games' enemy state transitions](https://github.com/FrictionalGames/AmnesiaTheDarkDescent/blob/master/amnesia/src/game/LuxEnemy_Grunt.cpp#L300-L545) separate investigating a sound, searching and hunting.
- Valve's [senses](https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/game/server/ai_senses.cpp#L88-L175) and [enemy memory](https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/game/server/ai_memory.cpp#L241-L310) illustrate range tests, view cones and memory expiry.
- [Godot's ray casting guide](https://github.com/godotengine/godot-docs/blob/master/tutorials/physics/ray-casting.rst) covers physics timing, exclusions and collision masks.

## caretaker_mask.png

Create a photoreal AAA horror game prop texture, one image. Portrait 2:3 aspect ratio. Orthographic, dead straight-on frontal scan of a terrifying original haunted caretaker's MASK made of old cracked ivory hide, lying flat. Single prop centered on dark brown-black. Entire outer contour visible with very little padding. Fill the frame. The design is a long gaunt humanoid death mask, pale like parchment, stretched almost to breaking into a silently screaming shape. The top has a broad dome like a skull forehead. The temples, bony brows, and sunken cheeks are incredibly tactile, hyper detailed. At about 32% height are two deep, completely hollow black eye sockets. Menacing almond shapes under a furrowed severe brow. A sickly grey patina and dark brown stains weep down from the eyes. NO eyeballs, no pupils. The bridge of the nose has collapsed into two small dark vertical slits like a skull. A crooked vertical stitched seam runs down the centre of its forehead and bridge of the nose, with small dark thread loops lacing it together, some snapped. From just below the nose at 50% height all the way to 94% height is one enormous long vertically elongated gaping mouth hole, a long black oval, edged by ragged torn dark wine red stretched leather. The hole is completely empty black inside, NO TEETH, no fangs, no tongue, no lips. The jaw is elongated and narrow, tapering to a rounded point. Asymmetrical age spots, tiny embossed veins, coarse cracks, wrinkles, pockmarks, and minute scuffed details. Utterly uncanny and disturbing. Color is important, warm pale grey ivory leather desaturated with nicotine, subtle mauve bruises and dirty rusty brown. Soft diffuse shadowless flat studio lighting, recorded like a museum object for use as a texture map. No directional lighting, no glare. No hair, no ears, no neck, no hood, no clothes, no other objects, no lettering.

## caretaker_tissue.png

A square seamless tileable albedo texture map for the skin of an imaginary deep-sea horror creature in a photorealistic video game. The entire image is filled from edge to edge by ONE continuous surface of richly detailed slick squid mantle with layered muscle and skin, an organic lengthwise grain that goes from the top of the image to the bottom. Viewed flat on. Fine ropey ridges flow together lengthwise vertically and soft transverse wrinkles cross them, branching capillaries visible through translucent flesh. Pale muted mauve fibrous striations over dark bruised purple burgundy, wine red and patches of dusky blue, little soft flesh colored speckles like a cuttlefish, fine pores, uneven depth. Macro photography, even soft flat ambient illumination, NO shiny reflections, no shadows, no suckers, no objects, no illustration. Absolutely no margins or text. Perfect seamless repeating square game material texture.

## caretaker_canvas.png

Square tileable seamless PBR albedo texture, edge to edge flat scan of old rotten stained waxed canvas fabric from a horrifying filthy antique olive brown military coat. Desaturated dark olive green khaki with pale mineral abrasions, dried black-brown streaks of damp and tiny flecks of bone white mold, scratches and heavy uneven mottling. Finely detailed visible coarse textile weave with frayed threads. Photorealistic, tactile. Flat surface, no seams, no folds, no buttons, no patterns, no objects, no logos, no text. Soft diffuse shadowless ambient light, no directional lighting. Entire image filled by a single continuous square texture that tiles seamlessly.

# How large games do it, and what we take from it

Asked for by the user on 28 December 2026: look at modern AAA games for every mechanic, keep improving code and structure, and never lose quality, realism, picture, physics or pictures per second by it.
Read here before a system is built or rebuilt, and add what was learned. "Said" is what the source states; "for us" is our own conclusion. Many studios do not publish details; what was not found is listed at the end.

| System | Said by the source | Mizan today | For us |
|---|---|---|---|
| Crowds | Assassin's Creed Unity: three kinds of people, under 12 m, 12 to 40 m, beyond; at most 40 complete ones [1]. Unreal Mass: high, medium, low, off, each with a distance and a largest number; far ones are instances moved in the shader [2] | All people complete at every distance, thinking less often far away | Distance stages with a fixed budget. First large step |
| Hidden things | Godot can leave out what stands behind large walls; simple large boxes work best; it costs processor time, and with our renderer the gain is smaller, since it draws depth first [3]. Horizon Zero Dawn works out what is visible in jobs beside the game [4] | Built 28 December: a plain body in every closed building hides what is behind it (`_hides` in `massing.gd`) | Measured at 6 places: 1.4 ms less per picture at night, between 0.3 ms less and 0.3 ms more elsewhere, up to a third fewer draw calls; no picture differed at 18 places. Kept |
| Broken pieces | A sleeping body still belongs to the physics, a disabled one does not, though one still sees it [5]. Control lets pieces bounce less than in reality, because bouncing gets in the way [6] | Pieces go to sleep but stay bodies | What has lain still for a while leaves the physics and stays visible; it wakes when touched. No difference to be seen |
| Reactions | Mafia III: sounds are announced, and everybody within reach with an ear for them is told; answers are chosen by score [7]. Scoring systems work well with cases kept as data [8] | A script for each case | `mind.gd` as designed in TASK_QUEUE.md. The research supports the design |
| Movement | The Last of Us Part II and For Honor pick the next moment of recorded motion that fits best, every few pictures, instead of blending fixed clips; feet stop sliding [9][10] | Recorded clips, blended by speed | Later, as a trial for the player only: we have the recordings, but the search has to be cheap. Not needed for a crowd |
| Vehicle damage | The usual cheap way: the bent form is stored with the model and blended in only where it was hit [11]. Bodies of springs and points are more real but dear [12] | Dents by blows, parts that come off (`panels.gd`, `wreck.gd`) | Bent forms from Blender per panel, blended in by place and force. Springs and points at most for the player's own car, if ever |
| Loading the world | Horizon: a large world in small pieces, always loading; nearly all code runs in jobs [4] | Tiles built on a second thread | The right way already. Move what still makes the main thread wait |

What the engine itself offers for these, with measured costs: `docs/GODOT_CAPABILITIES.md`.

## What this means for our code

- 45 scripts run in every step, and 7 use a second thread. Each that asks about everybody or everything is changed to ask less often, or only what is near (begun on 28 December, about 5 % won).
- The largest scripts (`player.gd` 1,324 lines, `rides.gd` 951, `wreck.gd` 914) are divided when they are touched anyway, not for its own sake: each change there needs the whole test.
- No change stays without a measurement before and after (`costs.gd`, `clock.gd`, `tests/lag.gd`) and pictures from the same places. If the picture gets worse, the technique changes, not the picture.

## Order

1. Done: hidden things behind buildings.
2. Lying pieces leave the physics (small; helps where many stalls are broken).
3. Distance stages for people, then vehicles.
4. Reactions with the first three situations.
5. Bent panels for vehicles.
6. Trial of matched motion for the player.

## Looked up for the brainstorm after push 3 (28 December 2026)

Read as search summaries only.

| Topic | Said by the source | Mizan today | For us |
|---|---|---|---|
| Walking | People change from walking to running at about 2.0 m/s [13] | Normal walk 2.15 m/s | Slower walk, a quick walk apart from it |
| Motion matching | The Last of Us Part II uses it [14]; an add-on for Godot 4.4 and later exists, MIT, still in development [15] | Clips switched by speed | A trial in the test street before deciding |
| Camera | It should follow what the player does with it, otherwise it frustrates (John Nesky, GDC 2014, quoted in [16]) | Rises by itself where it is tight | The mouse decides the angle |
| Vehicles | Add-ons with springs by ray and real tyre models exist for Godot [17] | Moved by code, real body only when it rolls over | One body for all of it; learn from them, check licences first |
| Unreal | Over 500 free animations with a motion matching project [18]; by a forum reply such samples may be used in Unreal only [19] | Godot | Not usable here as far as known; the licence itself was not read |

## Sources

1. Talk of Ubisoft's AI programmer at GDC 2015, report (Japanese): https://game.watch.impress.co.jp/docs/news/20150307_691715.html (read in full)
2. https://dev.epicgames.com/documentation/en-us/unreal-engine/overview-of-mass-gameplay-in-unreal-engine
3. https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html
4. https://www.slideshare.net/guerrillagames/decima-engine-visibility-in-horizon-zero-dawn
5. https://forums.unrealengine.com/t/ending-debris-physics-without-removing-the-debris-how-my-chaos-destruction-plugin-manages-fragment-lifecycle/2856012
6. Report on a GDC talk (Japanese): https://cgworld.jp/feature/202008-gdccontrol-2.html
7. https://gamedeveloper.com/design/open-world-enemy-ai-in-mafia-iii
8. https://www.wikipedia.com/wiki/Utility_system
9. https://naughtydog.com/blog/naughty_dog_at_gdc_2021
10. Report on the talk about For Honor (Japanese): https://game.watch.impress.co.jp/docs/news/749136.html
11. Patent on blending between whole and bent models: https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/7999812
12. https://arxiv.org/pdf/2304.05045
13. https://pubmed.ncbi.nlm.nih.gov/16286854/
14. https://gdcvault.com/play/1027118/Motion-Matching-in-The-Last
15. https://godotengine.org/asset-library/asset/3822
16. https://www.vice.com/en/article/lights-camera-distraction-the-problem-with-virtual-camera-systems
17. https://github.com/Dechode/Godot-AdvancedVehicle
18. https://www.unrealengine.com/blog/game-animation-sample
19. https://forums.unrealengine.com/t/can-i-use-assets-from-fab-for-godot-engine/2451166

Sources 2 to 19 were read as search summaries, not in full; read the page itself before building on a detail.
Not found: how GTA, Red Dead Redemption 2, Burnout or Wreckfest do their damage and witnesses. The studios have not published it, or it did not turn up.

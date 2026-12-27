# Bug log

Asked for by the user on 28 December 2026: glitches, flickers and bugs are mended one by one wherever they are found, and each is written down so that the user can see whether it really was a bug
and not a feature. Newest first. When it is not clear whether something is meant to be so, the user is asked before anything is changed.

| Date | Where | What one saw | Cause | What was done | State |
|---|---|---|---|---|---|
| 28 Dec 2026 | Lit windows of towers at night (`tower.gdshader`) | Whole windows broke up into black and white noise that changed with every step | The number that decides whether a lamp is on took in the direction of the wall, cut off to a whole number; walls along an axis lie exactly on the edge, so rounding errors changed it from dot to dot | Rounded to the nearest number | mended, measured at four places (8.5 before, 1.5 after) |
| 28 Dec 2026 | Wardrobe and fridge, open doors (`fitted.gd`) | One could walk through the open door and was stopped by nothing visible where it hung when shut | The solid shape did not follow its door (`sync_to_physics`) | It goes where the door goes; bot `hinges` | mended, bot |
| 28 Dec 2026 | Wardrobe, right door (`hinged.gd`) | It stopped at 40 percent when one stood close to it | The door pushed straight ahead only; with a wall behind, nobody could give way | One slides along what stands behind | mended, bot and picture |
| 28 Dec 2026 | Haze in fog (`day_light.gd`) | Far towers stood as dark brown shapes in the fog | The haze lay as a second, darker fog over the first | In fog the haze goes back | mended, picture |
| 28 Dec 2026 | Lamp post near -90, -196 by day | Thin streaks of light flicker on the foot of the post, in the shade | Light leaks through its shadow; not looked into yet | nothing yet | open, small |
| 28 Dec 2026 | Worn paint of zebra crossings | The edges of the worn spots shimmer a little | Hard edges. Cracks, stains and worn paint on roads are meant to be there (user, 28 December 2026) and stay as they are | only the shimmer of the edges may be softened | open, small |
| 28 Dec 2026 | `tools/blender/indoor.py` | Nothing in the game yet: the shop's glass-door fridge was missing from the furniture file | Two models had the same name, the later one replaced the first | One gets another name | being mended |

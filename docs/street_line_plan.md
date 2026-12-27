# Street models on the island's curved roads: plan

Not started. Proposed to the bigger-world session on 27 December 2026; not yet answered. Merge the combined main first.
Today's city must look the same afterwards. Ground places are `Vector2(x, z)`, as in `scripts/bigger/ribbons.gd`.

New file `scripts/world/street_line.gd`:

1. `edge(w, line, out, wide, deep, drains)`: kerb, gutter and paving along points. `deep` is the road height under the pavement (-0.12 on the island, 0 in the city). Replaces `_side()`.
2. `surface(w, line, half, y, kind)`: tar, alley stone or track along a line. Replaces the tar in `build_run()`.
3. `crossing(w, at, way, half, y, lights)`: stripes, dropped kerbs and stop line across one arm, at any angle. Replaces the stripes in `build_node()`.
4. `dress(w, road)`: lamps, signs, names, bollards, drains, poles, lane marks and wear by the kind of road. `road` has `id, kind, line, from, to, long, half, walk, lanes, names, ends`. Metres count along the whole road and `id` is the seed, so a road cut between tiles always gets the same pieces.
5. `StreetKit.draw(w)`: once for each tile, after everything else.

`ribbons.gd` keeps the junction ground and the trims.

Open: what a tile offers for `street`, `frail()` and `_lamp()`, and how breakable things go when a tile is let go; whether tiles
are built on a thread; who places the traffic lights; whether the ground under roads stays flat.

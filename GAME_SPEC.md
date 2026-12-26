Title: Working Title "Mizan" (3D Life & Honor Sim)

Premise: Start as a young child; live a fulfilling life by balancing good deeds vs. sins.

Core Mechanic: honor_score float from -100.0 (left / bad deeds) to +100.0 (right / good deeds), starting at 0.0.

Chapter & Aging Progression:
- Ch 1: Childhood (Age 7–10) — Family courtyard & neighborhood; honesty, helping elders, sharing.
- Ch 2: Youth / School (Age 14–17) — School & market; peer pressure, standing up for others, discipline.
- Ch 3: Early Adulthood (Age 22–28) — Work & responsibility; fair dealing, charity, anger control.
- Ch 4: Elder / Legacy (Age 45–60+) — Community leadership; mentorship, forgiveness, peace.
Each chapter contains: 2–3 Main Missions, 2–3 Side Missions, Daily Activities (repeatable habits), and Random Encounters (quick moral choices).

Vertical Slice v0.1 Scope: 1 neighborhood courtyard (courtyard.tscn), 3D player, interactive good/bad deed triggers, and horizontal Honor Slider UI.

Conventions: 1 Blender unit = 1 meter, Y-up in Godot, .glb exports go to godot_project/assets/ready/.


---
# Phase plan (updated 2026-12-26)

Phase 1, built: birth and childhood (ages 7 to 10, one day per year). Boy or girl, name, fiqh ruleset, single-life option,
adhan and aqeeqah scene, desert quarter with house, masjid, animals and family, five daily prayers with wudu and guided
salah, 10 missions, 3 encounters, a daily greeting and reflection, tawbah, saves, childhood review.
Phase 2: youth (14 to 17). Accountability begins, school and market, Ramadan with suhoor and iftar, Eid al-Fitr, grooming choices.
Phase 3: adulthood. Halal work and haram shortcuts, marriage, zakat, Eid al-Adha and qurbani, Umrah, Hajj.
Phase 4: elderhood. Mentoring, waqf, clearing debts, wasiyyah.
Phase 5: departure. Janazah salah, the Book of Deeds, legacy to children.

Where things live
- Missions and choices: godot_project/CHAPTERS.json. A step has `at` (a place id), `prompt`, `hint`, and optionally `options`, `lesson`, `carry`, `drop`, `collect`.
- Rules, ages, family, adhan and lesson text: godot_project/data/*.json
- Deen is HonorManager.honor_score. Everything else about a life is in autoload/game_state.gd.
- Childhood deeds are scaled by `deen_scale` in data/life_stages.json, and slips are marked not accountable.
- Tests: set PLAN to good, bad, walk or save, then run Godot with `--headless --path godot_project -s tests/play.gd`.

Needs a person of knowledge to review before release: Arabic text, transliteration, translations, and all point values.

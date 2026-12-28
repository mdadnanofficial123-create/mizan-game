# Phase 2 plan: characters, actions and worship

**Status, 28 December 2026:** built, kept as a record. Movement and scenes of worship were made anew since; the walk is open again (foundation F1 in `TASK_QUEUE.md`).

Status: 10 of 10 steps finished. Started 26 December 2026. The user approved all steps in one go.
Phase 1 is in PHASE_1_PLAN.md. Later phases are in PHASES_3_TO_13_PLAN.md.

## Goal

People look like individuals, the player can do much more, and wudu and namaz look natural, correct and calm.

## How the new people are made

- `blender_src/people.py` builds every body in Blender without opening a window, so any change can be repeated.
  Shapes are smooth instead of faceted. One file for each age, for men and for women: 8 in all.
- Each file holds one skeleton and many layers: head, hands, feet, hair styles, beards, cap, turban, scarf, shirt,
  trousers, thobe, abaya, jacket, shoes, glasses and bag. The game shows the layers a person wears and colours them.
- There is no body under the clothes, so nothing can poke through and nobody can ever be shown undressed.
- The skeleton keeps every old bone name, and adds neck, shoulders, hands, thumb, index finger, grouped fingers, toes,
  jaw, eyelids, eyes and eyebrows.
- Movements are written in code as poses. Hands and feet are placed by target, so a hand really reaches the knee, tap or floor.

## Steps

1. One adult man with face, hands and layered clothes.
2. All ages, men and women, used by everyone in the city. Eyes blink and look, mouths move in speech.
3. Movement: walk, run, stand, talk, pick up, carry, crouch, reach, and really sitting on seats.
4. Choose your look at the start of a life. Putting on and taking off a cap or scarf is acted out.
5. Action wheel: greet, shake hands, hug, wave, sit, give, help up, dua, comfort, tidy.
6. Attack and defend: strike, push, block, dodge, hold back, walk away and calm down, with consequences.
7. Sport: wrestling and running, with rules and respect. Football is already there.
8. Wudu on the new bodies, with correct order and counts.
9. Namaz with the right number of rak'ahs, both tashahhuds, a congregation led by an imam, and khushu shown by
   breathing, sound and camera. A full or a shorter view.
10. Testing, frame rate and documents.

## Rules for fighting

- It works on anyone, but it is never free. Hitting without cause costs Deen and trust, witnesses react, and the harmed
  person must be asked for forgiveness.
- Protecting yourself or someone weaker, with only the force needed, is not a sin.
- Walking away and calming someone down are always possible.
- No blood and no weapons (changed later on 26 December 2026: see the rules in `GAME_SPEC.md`). Children can only push, block and wrestle in play.

## Finished when

- Every prayer has the right rak'ahs and postures for every age, for men and women.
- No hands, feet or clothes visibly pass through the body or the floor.
- Ten people standing together all look different.
- Striking someone without cause always has a consequence, and defending someone does not count as a sin.
- All bots pass, and the frame rate stays above 60 on the main computer.

## Not decided by us

Postures, wording, differences between schools and between men and women, and the rules on force must be checked by a
person of knowledge. Until then they are marked as unchecked in the one-pager.

## Notes from the work

**Steps 1 and 2, 26 December 2026.** Eight bodies come out of blender_src/people.py in about 80 seconds. The layers
somebody wears are joined into one mesh, so a person is one draw. Old models moved to assets/_archive/old_characters.
The A-pose became steeper (67 degrees) because the shoulders bulged. Bags and shoes come off for wudu and prayer.
Frame rate did not drop.

**Steps 3 and 4, 26 December 2026.** Movement is written as poses and turned into clips once for each body. The new
bot, moves, checks that every age, man and woman, fits every prayer posture without going through the floor. It found
toes 3 mm too low, now fixed. Saves are version 4 and hold the chosen look. Player speeds were kept, so the normal
pace is a light jog.

**Steps 5 to 10, 26 December 2026.** The wheel is on Q. Mouse buttons strike and block, X
pushes, V holds back, Space steps aside, E calms. Harm is recorded against the person harmed, and only that person can
forgive it: tawbah with Mother no longer covers it. Trust for each person is kept in the steps of the save, so the
save version stayed at 4. The wheel also offers Calm down and Say sorry when they apply. Wudu takes about 23 seconds
the first time and 17 after that. Each prayer is shown in full the first time in a stage; after that the player picks
every rak'ah, or the first and last only. Father leads when the player is there, and otherwise the nearest man. Not
built: rolled sleeves for women and for thobes, and recitation sound.

# Plan for phases 2 to 6

Status: draft, widened on 26 December 2026 after the user asked for better characters, more actions and voices. Each phase is approved separately, just before it starts. Written 26 December 2026. Phase 1 is in PHASE_1_PLAN.md. Phase 2 has started, with its own plan in PHASE_2_PLAN.md.
Phases 7 (old age and departure) and 8 (final graphics) are planned after phase 5 is played.

## How we move from phase to phase

1. I explain the phase and you approve it.
2. I build it in small steps, each playable and saved in git.
3. The bots play the whole game so far, not only the new part.
4. You play it, and we fix what feels wrong.
   The progress files are updated after every step, not only at the end of a phase.
5. The plan for the next phase is corrected with what we learned. Then it starts.

## What each phase needs from the ones before

| Phase | Needs | Leaves ready for later |
|---|---|---|
| 1 World | - | Places, indoor areas, doors and usable objects, subtitle dialogue, minimap, life stages kept in data, save version, deed memory |
| 2 Characters | Home, masjid, wudu area, wardrobe, walking people | Models, actions and prayer system used by every age |
| 3 Consequences | Deed memory (1), posture and prayer focus (2) | Trust, signs, tawbah, events that return years later |
| 4 Adult tone | Consequences to replace the lecturing text (3) | Writing rules, voices, finished childhood prologue |
| 5 Youth | All of the above | Phone, fasting, school friends, the path chosen at 17 |
| 6 Adulthood | Friends and path from 5 | Career, family, wealth and debts for old age |

---

# Phase 2: characters, actions and worship

**Goal:** people look like individuals, the player can do much more, and wudu and namaz look natural, correct and calm.
It is built in three parts, and each part is played before the next.

## 2A: characters

- **New models** for all four ages, men and women: shaped faces with eyes that blink and look, eyebrows and mouths that
  move, real hands, several hair and beard styles, different builds.
- **New skeleton:** neck, shoulders, hands, thumb, index finger and grouped fingers, toes.
  The index finger is separate because tashahhud needs it.
- **Clothes in layers:** cap, scarf, thobe, abaya, shirt, trousers, jacket, shoes. Each comes off or changes separately,
  with an animation for putting on a cap. The wardrobe from phase 1 uses them.
- **Clothing that bends.** The dress is one stiff shape today and would cut through the legs in sujud.
- **Choose how you look** when starting a life: skin, face, hair, clothes colours.

## 2B: actions

- **Better everyday movement:** walk, run, turn, talk, pick up, carry, crouch, climb low walls. Hands reach for doors and
  objects, and the player really sits on sofas, benches and chairs.
- **Action wheel** on one key: greet, shake hands, hug, wave, sit, give, help up, make dua, comfort, tidy.
- **Attack and defend:** strike, push, block, dodge, and hold someone back. Children can only push and wrestle in play.
  - It works on anyone, but it is never free. Hitting without cause costs Deen and trust, witnesses react, people run or
    call for help, and the harmed person must be asked for forgiveness.
  - Protecting yourself or someone weaker with only the force needed is not treated as a sin.
  - Walking away and calming someone down are always possible, and can take more courage.
  - No blood and no weapons. The rules are checked by a person of knowledge.
- **Sport:** football, wrestling and running, where strength is trained with rules and respect. Archery, swimming and
  horse riding can follow.

## 2C: worship

- **Wudu at the taps,** with running water: intention and Bismillah, hands, mouth, nose, face, arms to the
  elbows, wiping the head and ears, feet to the ankles. Washing is shown three times when learning, right side first.
- **Namaz:** the correct number of rak'ahs for each prayer, smooth movement between postures, the first and final
  tashahhud, and salam. Hands rest on the knees in ruku. Forehead, nose, palms, knees and toes touch the ground in sujud.
- **Congregation:** the imam moves first and the rows follow just after.
- **Prayer focus (khushu):** measured by not rushing, as now, but shown by breathing, sound and camera, not text.

## Length of prayer

Five full prayers a day would be long. The first prayer of each life stage is played in full. After that the player may
choose the full prayer or a shorter view that shows the opening and the ending. Both count the same.

## Order of work

1. One new adult with face, hands and layered clothes. **Check with you** before the rest.
2. All ages, men and women, and choosing your look. The city's people get the new models.
3. Everyday movement and the action wheel.
4. Attack and defend, and sport. **Check with you.**
5. Wudu on one adult. **Check with you.**
6. One full two-rak'ah prayer. **Check with you.**
7. Wudu and prayer for all ages, then the congregation and testing.

## Finished when

- Every prayer has the right rak'ahs and postures for every age, for men and women.
- No hands, feet or clothes visibly pass through the body or the floor.
- Ten people standing together all look different.
- Striking someone without cause always has a consequence, and defending someone does not count as a sin.
- You are happy with a full wudu and a full prayer.

## Needed first

- **Blender** 5.3 is installed on the main computer. It can be run without a window through `blender-launcher.exe`.
- **A person of knowledge** to check postures, wording and differences between schools and between men and women.

---

# Phase 3: Mizan consequences

**Goal:** the player feels which way their life is leaning without reading a number.

## How it works

- **Deed memory.** Each important choice is remembered: what, when, who was affected, and who knows about it.
- **Private and public.** People react only to what they saw, heard or were told. A hidden sin changes only the
  inside signs.
- **Trust** is kept for each person, separately from Deen. One person may trust you while another does not.
- **Objects matter.** Taking from the shop without paying, or helping yourself at home, becomes a choice people may notice.
- **Violence is remembered.** Someone you struck fears or avoids you, their family knows, and the shopkeeper may ask you to leave.
- **Community projects:** a food bank, a water well fund, cleaning the park. The city visibly improves when you help.
- **Echoes.** A choice can return days or years later. Each important choice gets at least one.

## The signs

| Leaning | Within you | Around you |
|---|---|---|
| Strongly good | Calm breathing, clear sound, focus comes easily in prayer | People confide in you and ask you to be fair between them |
| Good | Upright walk, restful sleep | Warm greetings, small favours |
| Balanced | As normal | As normal |
| Bad | Restless sleep, distracted prayer, duller colours | Short answers, conversations stop when you arrive |
| Strongly bad | Heavy walk, muffled sound, adhan feels far away | People you wronged avoid you. Others only want something |

- The scale symbol sits in the HUD and tilts slowly. The points number leaves the screen and returns only in the life review.
- Signs change over days, not after each choice.
- Hardship is never shown as proof of sin, or wealth as proof of good. Both can be tests.
- Every visual sign has a second cue, so nothing depends on colour or sound alone.
- Childhood uses only gentle signs, because a child is not accountable.

## Tawbah

Today, one talk with Mother restores 60% of all lost points. This becomes: stop, regret, intend not to return, and give back
what was taken from someone. Proposed rule: sincere tawbah can clear the deed fully, but a person's trust returns slowly.
A person of knowledge should confirm this.

## Order of work

1. Deed memory and trust, using childhood choices.
2. Scale symbol and inside signs. **Check with you.**
3. People's reactions and echoes.
4. New tawbah, then two test lives, one good and one bad. **Check with you.**

## Finished when

- Someone watching two lives without the scale can tell which is which.
- A bad life can recover, and a good life can slip.
- Private sins never reach people who could not know.

---

# Phase 4: adult tone and voices

**Goal:** it feels like a serious life drama for adults, not a lesson for children.

## Childhood becomes a prologue

- Two days, at ages 7 and 10, instead of four. About 15 to 20 minutes.
- Kept in the main story: learning wudu, the lost toy, Grandfather's groceries, first sadaqah.
- The other missions become optional or are remembered in dialogue.
- The quiz for wudu and Al-Fatihah is replaced by doing them with Mother and Grandfather.
- A new game may start directly at 14 with a short summary of childhood.

## Rules for writing and choices

- Each option has a believable reason behind it. No option is written to look foolish.
- Some choices are between two good things, or have a cost for doing right.
- The game does not explain the moral straight after a choice. The consequence shows it later.
- Some choices are made by acting, walking away or staying silent, not by pressing a button.
- Characters speak like real people, with humour and faults.
- Qur'an and hadith are used less often, always with their source.
- Adult subjects such as debt, addiction, betrayal and grief are treated honestly but never shown explicitly.
- Prophets and angels are never depicted.

## Dialogue for every character

- Each named character gets a written personality, a way of speaking, worries of their own, and at least 20 lines that
  depend on the time, place, weather, your age, your trust with them and what you did.
- Every passer-by belongs to a type, such as student, driver, grandmother or shop worker, with greetings and small
  conversations of their own. People also talk to each other.
- The player can start a conversation and choose a subject, not only listen.

## Voices

- Every character speaks aloud, with a voice that suits their age and sex. Subtitles always stay.
- The voice system and a temporary computer voice come first, so timing can be tested at no cost.
- Final voices are made only after the text is final, because each changed line must be recorded again.
- Adhan, Qur'an and the words of prayer always come from a real reciter with permission, never from a computer voice.
- Mouths move with the speech, and each voice has its own volume setting.

## Look of the screens

- The subtitle dialogue, small text and minimap are already built in phase 1. Here they get quieter colours and type.
- Speakers face each other, with a closer camera during conversations.
- Settings for text size, subtitles, minimap and guidance markers.

## Order of work

1. Rewrite one mission in the new style. **Check with you** before the rest.
2. Dialogue for every character, and menus.
3. The two-day prologue and the start at 14.
4. A way to continue older childhood saves, by age.
5. Voices for one family member. **Check with you.** Then all characters.

## Finished when

- Two or three adults who have not seen it play the prologue and do not call it a children's game.
- Every religious statement has a source.
- Every character can be heard, and no two main characters sound the same.

---

# Phase 5: youth (14-17)

**Goal:** the first full stage of an accountable life. Eight days, two for each year.

## New places and people

- **School:** classroom, yard, corridor. **Shopping street:** cafe, phone shop, clothes shop. **Your own room.**
  All have working doors and objects, and appear on the minimap.
- **Yusuf** grows up with you, and remembers childhood. **Bilal**, the boy who was mocked, returns.
- **A charming friend** who is generous, funny and slowly leads you wrong. **A teacher** who sees your ability.
- Boys and girls have their own close friends and some of their own scenes.

## Story

| Age | Theme | Main events |
|---|---|---|
| 14 | The pen begins to write | Accountability explained by a parent. New school. Choosing friends |
| 15 | Ramadan | Suhoor, fasting, anger while hungry, iftar, taraweeh, the last ten nights, Eid al-Fitr |
| 16 | Pressure | Exam answers offered for sale, a private photo shared in a group chat, vaping, a fight |
| 17 | Direction | A friend in trouble, a parent's health scare, choosing a path |

Six main missions, six side missions, and eight surprise moments.

## New systems

- **Phone:** messages, group chats, screen time, and a full-screen city map. Backbiting, private photos and what you look at become choices.
- **Fasting:** energy through the day, valid reasons not to fast, and making up missed days.
- **City events:** rain, Ramadan lights and shared iftar tables in the street, Eid decorations, a wedding hall lit up at night.
- **Jumu'ah** at the masjid on Fridays.
- **Modesty and grooming:** clothing, hijab, and the beard rule already in the menu.
- **Accountability:** missing a required prayer now counts under every ruleset. It is not a disputed matter. The
  "from age ten" option stays for childhood only.
- **For girls:** days when prayer and fasting are not required are handled simply and respectfully. They never lower
  the score, and missed fasts are made up later.

## Ending

At 17 the player chooses university, a trade, or the family's work. Friends, trust and habits carry into phase 6.

## Order of work

1. Older player and family, and the change from childhood to youth.
2. School and shopping street. **Check with you.**
3. Phone, then ages 14 and 16.
4. Fasting, Ramadan and Eid, age 15. **Check with you.**
5. Age 17, side missions and the ending.

## Finished when

- Birth to 17 plays through as a boy and a girl, on good, bad and mixed lives.
- At least five childhood choices visibly return in youth.

---

# Phase 6: adulthood (18-44)

**Goal:** the largest part of the game: work, marriage, family, wealth and worship under real pressure.
It covers 27 years through nine key days, so there is no gap before old age at 45.
It is built in two halves, and each half is played before the next starts.

## 6A: making a life (18, 21, 24, 27, 30)

- **Three paths:** office career, skilled trade, or own business. Same tests, different situations.
- **Your own car or motorbike,** bought, fuelled, repaired and parked. Driving with care, giving lifts and taxi work become choices.
- **Workplaces and your own home,** with doors and objects to use, and furniture you can buy.
- **Money:** rent, salary, savings, debts, and a record of what was earned rightly and wrongly.
- **Temptations with a real reward:** a bribe, a false invoice, an interest loan for a family emergency, unpaid workers.
- **Marriage:** meeting with family involved, honest questions, mahr, nikah and walimah. Staying single is a complete life too.
- **Married life:** promises, anger, listening, and trust that can be lost and rebuilt.
- **Travel:** a day trip to relatives in a village, and shortening prayers on a journey.
- **Loss of Grandfather,** and a first janazah.

## 6B: carrying others (34, 38, 41, 44)

- **A clinic, an orphan to sponsor, and a neighbour in need,** as long-running side stories.
- **Children,** or a life without them, treated with equal dignity.
- **Parents grow older** and need care while work is at its hardest.
- **Zakat,** worked out from savings held for a lunar year above the minimum, and choosing who receives it.
- **Eid al-Adha** and qurbani.
- **Umrah and Hajj** as a separate journey: ihram, tawaf, sa'i, Arafah, Muzdalifah, the jamarat. Hajj depends on being
  able to go. Not affording it is never a failure.
- **Old choices return:** the friend from school, an unpaid debt, someone you helped.

## Order of work

1. Money and the three paths. **Check with you.**
2. Marriage and home life.
3. Play 6A from birth to 30. **Check with you.**
4. Children, parents, zakat and Eid al-Adha.
5. Umrah and Hajj. **Check with you.**
6. Play 6B from birth to 44.

## Finished when

- Each path, married and single, reaches 44 without getting stuck.
- An honest life can be poor and at peace, and a dishonest life can be rich and uneasy.
- Hajj is reviewed by a person of knowledge before it is called finished.

---

# Things that could cause problems later

| Problem | How we avoid it |
|---|---|
| Later phases break earlier ones | Bots replay the whole game after every step |
| Saves stop working | Saves get a version number in phase 1, and each phase converts older ones |
| Childhood is written into the code | Phase 1 moves ages, days, places and people into data |
| Too much choice to build | Choices branch, then meet again. Memory and trust carry the difference |
| Religious mistakes | Review at the end of phases 2, 3, 5 and 6, not only before release |
| Phase 6 grows too big | Two halves. Hajj can move to its own phase if needed |

# Your decisions

Nothing here stops phase 1. The suggestion is used unless you say otherwise.

| Before phase | Question | Suggestion |
|---|---|---|
| 2 | Which school's way of praying is shown? | You choose with your reviewer. Others can be added later |
| 2 | May the player strike anyone, or only defend? | Anyone, but always with consequences |
| 4 | Where do final voices come from? | Decide after hearing the temporary ones: voice actors, a paid AI voice service, or free computer voices |
| 2 | Who reviews the religious content? | Someone you trust, found during phase 1 |
| 3 | Hide the points number completely? | Yes, until the life review |
| 4 | Shorten childhood to two days? | Yes |
| 5 | Are boys' and girls' stories different? | Same main story, some different scenes |
| 6 | Is Hajj playable or a short scene? | Playable |

# Ideas for later

Suggestions that have no fixed phase yet. Each needs the user's yes before it enters a phase.

- **Phase 7:** teach a grandchild, tell your life back through places on the map, leave a lasting charity (sadaqah jariyah).
- **Phase 8:** controller support, photo mode, graphics settings, difficulty and reading aids, a trailer view of the city.
- **Any time:** adopt a street cat, garden on the balcony, cook meals step by step, collect family recipes and photos,
  Qur'an circle with progress kept over a lifetime, library, a shop of your own.

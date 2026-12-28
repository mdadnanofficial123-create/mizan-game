# Mizan: full game design

**Status, 28 December 2026:** the design stands. Target for mechanics (user): about 30 to 40 % of the depth, feel and edge cases of a modern AAA game.

Status: expanded on 26 December 2026 from the user's master design. Waiting for the user's review.
This file says **what** the game will be. The order of building is in `PHASES_3_TO_13_PLAN.md`. What exists today is in
`PROJECT_ONE_PAGER.txt` and `GAME_SPEC.md`. Items marked **(+)** are suggestions by Claude, not yet confirmed.

Mizan is a replayable open-world game for adults, not a checklist of religious chores. Every system needs friction,
trade-offs, memory and room to act freely.

## 1. The balance: one third simulator, two thirds open world

- **Simulator, one third:** gives every detour a price. Asr closes in eight minutes, the fuel light is on, the family
  expects groceries before Maghrib, and you are too tired to keep your temper.
- **Open world, two thirds:** reasons to roam, try, fail and improvise: mysteries, factions, vehicles, sport, social
  drama and expeditions.
- **Rule for every new feature:** it must connect to at least two others. Fishing gives food, calm, something to sell
  and a reason to drive out of town. A feature that stands alone is left out.

### Time

- The clock runs slower in conversations, active quests and near the end of a prayer time, and normally while exploring.
- Rest or skip time at home and on certain benches. Sleeping through a prayer means it is missed and must be made up (qada).
- **Civil calendar:** rent, salary, tax and audit letters, leases, school and work terms, vehicle registration.
- **Hijri calendar:** Ramadan (suhoor, iftar, taraweeh, zakat al-fitr), Eid al-Fitr, Dhul Hijjah and Eid al-Adha
  (choosing and sharing the qurbani), Muharram and Ashura, and Jumu'ah each Friday.
- **(+) Weather and seasons:** rain, heat, fog and wind change grip, energy, crowds, prices and archery.

### Age and body

| Age | Strengths | Limits |
|---|---|---|
| Child | Recovers fast, curious | Carries little, cannot drive, follows friends easily |
| Teen | Quick on a bicycle, first jobs | Curfew, reputation swings |
| Adult | Career, business, marriage, travel | Heaviest money, family and legal duties |
| Elder | Wisdom (hikmah) in dialogue, mentoring | Less stamina, slower recovery, debts and a will to settle |

## 2. Core mechanics the player uses all the time

- **Body:** energy, hunger, thirst, stress and temper. Low energy narrows your patience and slows driving reactions.
  Nobody dies of hunger. You become slow, short-tempered and distracted.
- **Pockets, bag and car boot:** items with weight, places to store them, and things that spoil.
- **Money:** cash, bank account, bills, debts and a record of where each coin came from.
- **Phone:** calls, messages, map, camera, bank, job board, news and screen time.
- **Journal:** open leads, promises, debts, clues and people. It replaces most floating markers.
- **Shops:** buy, sell, haggle, return goods, and correct a wrong bill, whoever it favours.
- **Cooking:** stock the fridge, cook meals that help stamina, focus or guests, and notice what you waste.
- **Skills, which grow by doing:** trade, mechanics, cooking, civic and religious knowledge, driving and riding, and
  calming people. **(+)** Also first aid and fitness.
- **(+) Movement:** climb low walls, ladders and roof stairs, swim, and carry or push heavy things together.
- **(+) Hands-on repairs:** change a wheel, fix a tap, mend a chair or patch a net, each as a short task with your hands.
- **(+) Listening and noticing:** a calm look around that shows who needs help or what is out of place. Spying through
  windows, phones or private talk works too, but it is a wrong with its own cost.
- **(+) Promises:** saying "I will be there at five" is stored. Keeping or breaking it changes trust.

## 3. The five axes of the Mizan

| Axis | Follows | Effect in play |
|---|---|---|
| Haqq Allah | Prayer on time, fasting, Qur'an, dhikr, zakat, Umrah and Hajj, tawbah | Calm and clear moments in a crisis, inner voice and reflection |
| Haqq al-Ibad | Debts, contracts, truth, safety, family care, apologies | A ledger that worship alone cannot wipe. Harmed people refuse deals, seek justice or return years later |
| Barakah | Clean income, gratitude, generosity, no waste | Quiet effect on how far money, food and time stretch. Windfalls from wrong leak away |
| Niyyah | Private or public, status or sincerity | The same act weighs differently, such as quiet sadaqah and loud sponsorship |
| Nafs and waswasa | Fatigue, anger, greed, pride, screens | Stronger temptation, less patience, rash driving, bad trades, harsh words |

- **Barakah never decides who falls ill, has an accident or is poor.** The user's text lets it lower medical costs and
  breakdowns. That would show hardship as proof of sin, against an earlier decision, so trials come to everyone and only
  how far your means stretch changes. **The user should confirm this.**
- **Niyyah:** the game never claims to know a heart. It uses what can be seen (private, public, what you gain) and
  sometimes asks the player why they did it.
- **Fiqh rules:** strict (the default), moderate or custom, with a switch for each disputed matter: beard, music,
  finance contracts, dress. The reason for each change is explained in the reflection at the end, not during play.
- **Tawbah is a quest, not a reset:** recognise the wrong, stop it, give back what was taken, and live with the memory.
  Trust returns more slowly than a clean start.
- **Witnesses and haya:** each act is private, or seen by family, street, camera or guild. A secret bribe can surface years
  later through a whistleblower.
- **No good or bad pop-ups.** The numbers stay hidden until the life review. People, sound, posture and events show the lean.

## 4. The city and beyond

| District | What it is for |
|---|---|
| Old Quarter | Lanes, rooftops, bakeries, historic masjid, courtyards with elders, hidden corners, water channels |
| Grand Bazaar | Haggling, spices, dates, barber, gold and currency, back-alley brokers, counterfeit goods |
| Downtown | Office towers, Islamic and conventional lenders, media studio, traffic jams, whistleblower stories |
| Dockyard and industrial belt | Night shifts, customs, cargo mysteries, union disputes, risky contracts |
| Suburbs and estates | Houses, schools, clinics, parks, community boards, wedding halls |
| Countryside and highways | Farms, livestock market, hill roads, camping, stars, archery and riding grounds |
| Pilgrimage | A separate journey with preparation, intention, movement, crowds and reflection. Never an arcade game |

- Today's 190 m city becomes the Old Quarter and its neighbours. New land is loaded in parts, so the frame rate holds.
- The countryside is green farmland, forest, hills and, in the south-west, a desert with dunes. The user first asked for no desert and
  approved one with the island map on 27 December 2026. See `BIGGER_WORLD_PLAN.md`.
- **(+) Interiors:** the clinic, library, bank, workshop, barber and cafes can be entered.
- **(+) People with their own day:** home, work, friends and errands. They know each other and pass on news.

### Factions

| Faction | Gives | Dislikes |
|---|---|---|
| Masjid and Waqf Council | Mediation, marriage help, grants, leading a janazah | Hypocrisy, neglect |
| Merchant Guild | Wholesale prices, licences, arbitration | Fraud, price gouging |
| Transit and Mechanics Union | Garage discounts, towing, courier contracts, convoys | Reckless driving, unpaid work |
| Shadow network | Fast cash, forged papers, grey goods | Leaving it. It costs barakah, trust and safety |
| Kin and neighbours | Weddings, childcare, care for elders, funeral turnout | Broken promises, coldness |

**(+) Law and safety:** traffic police, inspectors and a court. Fines, hearings and community service, not shootouts.

## 5. Things to do

- **Vehicles:** bicycle, car and **(+)** motorbike and van, with handling, fuel or charging, tyre wear, rain and mud,
  parking manners, and quiet near the masjid. Buy, repair, paint and upgrade them.
- **Contracts:** food and medicine runs, fragile goods, escorts and passengers, checkpoint trials.
- **Discovery:** old inscriptions, lost journals, viewpoints and hidden charity boxes that lead to someone in need.
- **Sport:** street football and tournaments, archery with wind and range, cycling, horse riding, wrestling and running.
- **(+) More activities:** fishing, swimming, camping and stargazing, kite flying, table games with friends without
  stakes, photography, gardening on the balcony, a street cat to adopt, and a Qur'an circle.
- **(+) Good works:** serving at a food bank, digging a well, planting trees, giving blood, repairing a neighbour's home, washing
  and shrouding taught with respect, and visiting the sick.
- **Home:** fridge and cooking, television with news that affects the city, wardrobe for work, Jumu'ah, Eid, ihram and
  mourning, barber, and **(+)** furniture to buy and arrange.
- **Investigations:** false charities, bad food traced to a warehouse, inheritance disputes with clues and testimony.
- **Random encounters:** see below.

### Random encounters

A director chooses events by place, hour, weather, age and what you did before. It keeps quiet stretches between them and never
repeats one soon. Every event can be ignored, and each has at least three ways through it. First set, at least forty:

- **Road:** stalled car, flat tyre, minor crash and who is at fault, blocked ambulance, lost driver, hitchhiker,
  spilled cargo, a race challenge.
- **Street:** lost wallet with an ID, wrong change, argument at a junction, lost child, stray animal, someone who
  faints, heavy bags, a street seller being moved on, false rumour, prank by children.
- **Market:** faulty scales, fake goods, a customer cheated, a pickpocket who is hungry, last loaf wanted by two people.
- **Home and neighbours:** loud music, power cut, burst pipe, unexpected guest, a neighbour short of rent, wedding noise, a
  death in the building.
- **Work and phone:** a bribe, a forwarded private photo, a fake prize, a tempting loan, a colleague blamed for your mistake.
- **Countryside:** escaped sheep, broken fence, a traveller out of fuel, sudden rain, a well that needs hands.

Gambling, stealing, fraud and interest appear as temptations with a real reward and a real price. They are never a
mini-game that is fun to win.

## 6. Family, marriage and what you leave behind

- **Marriage** rests on values, patience, family, honesty about money and shared routines, not on a gift meter. Staying
  single is a complete life too.
- **Household:** shared budget, guests, Eid preparation, and settling arguments without escalating.
- **Children copy you:** prayer, temper, honesty and generosity shape their school, friends and adult choices.
- **Hardcore mode:** big contracts and illnesses cannot be replayed.
- **Lineage mode:** play as your child in a city shaped by your waqf, your debts and your name.

## 7. Story chapters

Written after the open world works. More detail is in `STORY_NOTES.md`.

1. **Childhood, the courtyard and the corner:** birth, naming and adhan. A child takes the blame for a broken window or stolen
   fruit: cover, confess or deflect. The first mark in haqq al-ibad.
2. **Youth, fast lanes and first oaths:** bicycle crews, street wagers against honest courier work, courtship
   boundaries, a parent's scare, and a friend pulled toward smuggling, or you pulled by them.
3. **Adulthood, contracts and kin:** The Partner's Ledger (hidden interest or skimming), The Inheritance Split, and The
   Pilgrimage Call (save, clear debts, get permits, complete Umrah or Hajj).
4. **Elderhood, the long shadow:** estranged children, a waqf, an old rival, the will, then the janazah and the ledger.

## 8. Rules that do not change

- Prophets, angels and the unseen are never depicted.
- Adult subjects are treated honestly and never shown explicitly. Nobody can hurt a child.
- Changed by the user on 26 December 2026: bruises, blood and the death of adults are allowed, so that a very sinful life can bring real
  mayhem. Death always has consequences: witnesses, police, court and a claim that stays in the ledger.
- Hardship is never proof of sin, or wealth proof of good.
- Adhan and Qur'an come only from a real reciter with permission.
- A person of knowledge reviews worship, finance, inheritance, marriage and pilgrimage before release.
- **(+) Comfort settings:** needs can be made gentler or switched off, and there are options for text size, colour, controller and
  slower prompts.

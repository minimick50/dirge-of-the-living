# Bring Out the Dead

A third-person necromancer RPG made in Godot 4.8, with every model built in Blender.
You are Morrow, burned at the stake a hundred years ago. The living were happy without you. Fix that.

![Dunmere at night](screenshots/village.jpg)
![Dunmere, after](screenshots/taken.jpg)
![The first Ward of Dawn, and Harrowfield behind it](screenshots/ward.jpg)
![Harrowfield, with company](screenshots/poppies.jpg)
![The last evening before the harvest](screenshots/harvest.jpg)

## Play
**Windows:** [download the newest build](https://github.com/minimick50/dirge-of-the-living/archive/refs/heads/windows-build.zip),
unzip it and run `BringOutTheDead.exe`.

**Linux:** [download the newest build](https://github.com/minimick50/dirge-of-the-living/archive/refs/heads/linux-build.zip),
unzip it and run `BringOutTheDead.x86_64`. It wants a 64-bit system from 2018 or later and a graphics card with a Vulkan driver.
If nothing happens when you open it, the program that unzipped it dropped the permission to run it: `chmod +x BringOutTheDead.x86_64` gives it back.

Keep the two `.pck` files beside the program. Both are the same game. To take a saved game from one to the other, copy `save.json`:
it is in `%APPDATA%\Godot\app_userdata\Bring Out the Dead` on Windows and in `~/.local/share/godot/app_userdata/Bring Out the Dead` on Linux.

It used to be called Dirge of the Living; old saves are brought over by themselves. The [change log](CHANGELOG.md) begins with the newest version.

| Key | Action |
|---|---|
| W A S D, mouse | Move, look |
| Left mouse / right mouse | Staff attack / Bone Lance |
| 2 3 4 5 | Abilities |
| E | Raise the dead, use things |
| X | Devour a corpse to heal |
| V / B | Use the bottle to hand / the next bottle |
| Q / R / F / T | Horde: attack / follow / hold / recall to you |
| C | Who hears the next order: everyone, the front rank, the back rank, or the runners |
| G | Horde: change formation |
| H / hold H | Ride, once you have a horse / call the dragon, once she is up |
| Z | Step into one of your dead, and back |
| Space / Shift | Dodge / run |
| Tab, M, J, P | Grimoire, map, journal, photo mode |

A gamepad works too. Holding Q (or d-pad up) also chooses who hears the next order, holding R (or d-pad down) recalls the horde, and holding F (or d-pad left) changes its formation.

## The world
| Land | Level | Ward opens at |
|---|---|---|
| Gravemoor | 1-5 | start |
| Harrowfield | 5-10 | 5, after Captain Hale |
| Blackpine Reach | 10-15 | 10, after Saint Elowen |
| The Ashfields (optional) | 12-18 | 12 |
| Frostspire | 15-20 | 15, after Bram Thorne |
| Dawnhold | 20-25 | 20, after Archmagister Ysolde |

Everyone you kill can be raised as what they were: villagers as zombies, watchmen as skeleton warriors,
rangers as skeleton archers, clerics and mages as wraiths, crusaders as death knights, hounds as bone hounds,
standard-bearers as dirge-bearers, firebrands as plague bearers, templars as bone bulwarks, stone sentinels as grave wardens,
sextons as knells, and outriders as pale riders, horse and all.
The five heroes of humanity become your lieutenants. Servants who kill rise in rank, twice.

## How you grow
**Spells grow by being used.** At the second circle you choose one of two forms for each, which changes what it does; at the third the form goes further. There are thirty forms, and you can change them whenever you are not fighting. At the bottom of each tree is one great spell.

![The Skills page](screenshots/skills.jpg)

**Stars** are earned out in the world and lit on the Sky page. A finished figure gives you a power, and hangs in the real sky.

![The Sky page](screenshots/sky.jpg)

**The map** says what each mark on it is when you point at it.

![The map](screenshots/map.jpg)

![Three finished figures over Gravemoor, and a raven](screenshots/stars.jpg)

**Servants** choose callings as they rise in rank, lieutenants teach you something once they have walked with you long enough, and killing without a pause is worth more and more.

![The Hand](screenshots/hand.jpg)

**Four schools of magic**: Bone, Grave, Soul and Plague. Plague makes the living ill. It hurts, it adds up, and it is catching.
**Nine masks**, which you wear over your own face. Six of them are nailed to posts, one to a land.

![Rats](screenshots/rats.jpg)
![The Black Day](screenshots/black.jpg)
![A mask](screenshots/mask.jpg)

## Somebody else's shoes
**Z** takes you out of your own body and into one of your dead. You play as them until you press it again: a hound that jumps, a zombie that goes under the ground, an archer who does not miss, a wraith who does not believe in walls. There are ten kinds, each with its own three moves.

![A wraith, and some walls that mean it](screenshots/quiet.jpg)
![An archer, and what is holding it up](screenshots/gallery.jpg)

There are **six crypts**, one to a land, at levels 3, 7, 12, 14, 16 and 21. They have a dragon over the door, and you will not fit. Each is played as whoever has been waiting inside.

## Old Marigold
She kept the pass. The living loved her, and buried a piece of her in every land. Bring all six home and she gets up, and then you can **fly her**: hold **H** anywhere under the sky.

![What is left of her, in the grass](screenshots/bones.jpg)
![Over the lake](screenshots/flight.jpg)

The living send up what they have: eight sky posts, five balloons, and Captain Harriet Gale.

![The Second Wind](screenshots/gale.jpg)

## The still-room
At the edge of your graveyard there is a big black pot, and Annet Gall, a herbalist they hanged by mistake. She is in a jar. She does the talking and you do the stirring.

![The still-room](screenshots/still.jpg)
![Reading the pot](screenshots/pot.jpg)

You look down on the top of the brew. Everything you drop in pulls it a different way, and wherever you take it off the heat is what you have made.
There are **eighteen things to pick**, three to a land, and **eleven brews to find**. Each can be drunk, thrown, or poured over your dead, and does something different each way.

![Fire, thrown](screenshots/thrown.jpg)
![Fury, poured](screenshots/poured.jpg)

## The villages
Once a land has fallen, you can take your dead out of a village and leave the gate open, and the living come back to it.
Then you put your hood up, walk in alone, and say good morning. There are **thirty people** in four villages, each with a home, a trade,
three things worth knowing, and somebody that they love or cannot stand. A day goes by while you are there.

![Morning in Dunmere](screenshots/morning.jpg)
![Evening in Harrow](screenshots/evening.jpg)
![Fountain Square](screenshots/square.jpg)
![The same square, on the morning that you came](screenshots/market.jpg)

Find out what somebody wants, tell them that it is out by the last lamp, and after dark they will walk out to you.
What you do then is up to you. The rest of them notice, and the ones who come with you keep their own faces.

![Somebody with something on his mind](screenshots/goodday.jpg)
![By the last lamp](screenshots/lamp.jpg)

## Work for the dead
Your servants are for more than fighting. In each land there are seven places that want a particular kind: something heavy to shift,
something buried, a door with the lock on the inside, a cage hung too high, a well. Stand by one and it says who it wants. If you have not got them, it stays on the map.

![Zombies clearing a cellar door](screenshots/rubble.jpg)

Under some of them are **cellars**: eighteen, three to a land, each with its own situation and most with more than one way out of it.

![A wake](screenshots/wake.jpg)

The **Lands** page in your book shows how much of each land you have had, and what the rest is worth. When a land has fallen you can leave a servant in charge.

## The White Hart
Once Bram Thorne is dead, read what he wrote at the lodge, and go out into Blackpine at night. Follow the flowers.

![The White Hart](screenshots/hart.jpg)

## Tallowcross
The seventh land, for necromancers of level 14 and up: a town that shut its own gates in the spring, so that nobody else would get it.
There is a cart in the road, with nobody to push it. Take the handles, stop at the doors with a red cross on them, and say it.
Then there are the pits, and the hospital, and Doctor Sorrel, who stayed.

![Tallow Row](screenshots/row.jpg)
![Saint Orrin's](screenshots/orrins.jpg)
![Under the bell](screenshots/bell.jpg)

## The great ones
Every one of them fights in three acts, and changes the place you are in as they go: standards to knock down, candles to put out, eyes in the fog,
ice to hide behind, the light of the people you have already killed, and the dark.
- Hurt them enough and they lose their footing. Go to them and press E.
- When a second bar appears under their life, empty it and you have stopped what they were about to do.
- Dodge at the last moment and you get something back for it.

Once you have beaten all five, go down behind the crypt and make a vow or two. Or fight all five in one night.

![The Pale Mother puts the lights out](screenshots/dark.jpg)
![Five of her](screenshots/five.jpg)
![Ysolde brings up the ice](screenshots/winter.jpg)
![Captain Hale and his standards](screenshots/standards.jpg)

## Your graveyard
Kneel at the altar in the Paupers' Field to spend what you have taken.
- **The Necropolis**: six buildings, three tiers each, that make you and your dead stronger.
- **Sieges**: ring the bell and hold the crypt against wave after wave.
- **Night raids**: the living rebuild. Lead the horde back in, burn the roofs, and get out before help arrives.
- **Contracts**: repeatable jobs that pay in souls, experience and relics.
- **Paths**: at level 10, choose what kind of necromancer you are. Your magic, your dead and the lands you take all change colour with you.
- **A second playthrough**: finish the story, then let the dawn come back, stronger.

![The Bone Wall](screenshots/necropolis.jpg)

It is somewhere to live, as well. Everything below is on the **Home** page of the book.
- **Beds** for the dead you want to keep but cannot lead. They come when they are called.
- **Errands**: send a party off into one of the lands, and hear how it went when they are back.
- **Visitors** come to the gate, one at a time. Some of them stay.
- **The grounds**: lamps, roses, a bandstand, a statue. The prouder the place, the more it gives you.
- **The Hall of the Defeated**: walk in, and see everything you have done.

![The gate](screenshots/gate.jpg)
![The beds](screenshots/beds.jpg)
![The Hall of the Defeated](screenshots/hall.jpg)
![Supper](screenshots/supper.jpg)

## The lake
Every land has a landing on the lake, and something there worth taking: Low Weir (level 4), the Harvest Fair (9), Sawyer's End (13),
the Engine Yard (15), the Halcyon (18) and the Kings' Rest (22). Take the Halcyon and you can sail between them.
There is a lighthouse in the middle. Nobody living has ever landed there. Come at level 25.

Once a shore is yours, there is something else to do at it:
- **Low Weir**: walk into the water, and through the village at the bottom. They have not noticed.
- **The Harvest Fair**: four games, tickets and prizes.
- **Sawyer's End**: find out who sold the names of the seven who were hanged.
- **The Halcyon**: fit her out, and see what happens on the crossing.
- **The Kings' Rest**: hear what people still write to the queen, and answer them.
- **The Engine Yard**: aim Old Mercy yourself, when they come to take her back.
- **The last lamp**: point it at a land.

You can fish from every landing. There are twenty-one things in the lake.

![Low Weir, from the other side of the water](screenshots/weir.jpg)
![The Halcyon, in the ice](screenshots/halcyon.jpg)

## The last service
They are still singing in the cathedral at Dawnhold. They have not missed a night in a hundred years.

![The Cathedral of the Dawn](screenshots/nave.jpg)

## The long avenue
They have shut the street with their own front doors. Over your head, somebody is telling a child not to look down.

![The main street of Dawnhold, at night](screenshots/avenue.jpg)

## Weather
Every land has four skies, and they change by themselves.

![Rain in Dunmere](screenshots/rain.jpg)

## The hill before the Dawn Gate
They have put everybody they have left on one hill. You have brought everybody they had before.

![The battle before the Dawn Gate](screenshots/hill.jpg)

## The library, after hours
There is a catalogue of the dead under the College, and nobody is allowed to take it down. Your own dead will have to wait outside. They rattle.

![The library under the College](screenshots/library.jpg)

## The dead at work
Go back to a town that has fallen, and somebody is digging, or dancing, or giving the afternoon lecture. Nobody told them to.

![A lecture at the College, after](screenshots/lesson.jpg)

## Under the ground
- **The Six Barrows**: one to a land, at levels 4, 8, 12, 15, 17 and 22. Each is two levels of the Vigil's guards and a coffin nailed shut with seven gold nails.
- **The Long Stair**: behind the crypt. It goes down for as long as you can, with a gift to choose after every level and something waiting on every fifth.
- **Echoes**: the five heroes, again.

![The barrow of Saint Odran](screenshots/barrow.jpg)

## The living
They notice you, a little more with everyone you kill.
- **The ones who stayed**: six people, one to a land, who do not run away. Go and ask them why.
- **Notices**: fourteen of them, by the road. The likeness improves.
- **Candlewick, Nock and Bray**: three bounty hunters with a great deal of patience.
- **Soldiers**: twenty-one kinds, and most of them are worse to meet a second time. Lamp-sisters, halberdiers, arbalesters and stokers hold the last two lands.
- **Alarm bells**: stop whoever is running for the rope, or fight whoever comes.

![The watch at Dunmere Keep](screenshots/watch.jpg)

![The last line, in Dawnhold](screenshots/line.jpg)

![Hide and seek](screenshots/posy.jpg)

## Off the road
- **Clover**: a horse. She pulled the cart that took you to the stake.
- **Grudges**: whoever kills you will be looking for you afterwards.
- **Champions**: twelve named heroes, two to a land. Raised, they keep their gift.
- **The Restless**: six ghosts, one to a land. Let them rest, or bind them.
- **Letters**: twenty-four to find and keep in the journal.
- **The Gravedigger's Boy** and **The Titan's Bones**: longer side quests with their own scenes.
- **Small scenes**: forty-six by the roads and out in the open, each with something to notice. Signposts name the way.
- **Sun shrines**: three to a land. The living will try to relight them.
- **Voices**: your lieutenants talk as you travel, and your servants murmur what little they remember.
- **The road**: funerals, broken wagons, hunting parties and people leaving with everything they own. Townsfolk run when they see you.

## Pictures
| | |
|---|---|
| ![Title](screenshots/title.jpg) | ![The College of the Dawn](screenshots/college.jpg) |
| ![The cathedral, from the plaza](screenshots/dawnhold.jpg) | ![Terror](screenshots/terror.jpg) |
| ![The Ashfields](screenshots/ashfields.jpg) | ![The siege of Dawnhold](screenshots/siege.jpg) |
| ![The Harvest Fair, still open](screenshots/fair.jpg) | ![The lamp, pointed at Blackpine](screenshots/beam.jpg) |
| ![Old Mercy, with you behind her](screenshots/mercy.jpg) | ![Three people round a fire at Sawyer's End](screenshots/yard.jpg) |
| ![The last lamp](screenshots/lamp.jpg) | ![Gravemoor, taken by a necromancer on the Path of the Soul](screenshots/violet.jpg) |

## Rebuild
`tools/` generates every asset. It needs `bpy`, `numpy`, `scipy`, `numba`, `scikit-image`, `pillow` and the MPFB2 data
(`MPFB_DATA`), CMU motion capture files in `/opt/mocap`, FluidSynth with FluidR3 for music, and Kokoro for voices.
Open `game/` in Godot 4.8 to run or export.

`tools/engine/` explains the trimmed engine that the game ships with. `tools/ship.sh` makes the Windows and the Linux build, and
`tools/pack.sh` packs the models, the textures and the sound for it without losing a bit of them (see `tools/engine/README.md`). `tools/split.py` puts the sound and the furniture in a second file, `tools/shades.gd` makes the simple shapes that cast each character's shadow, and
`tools/dead.py` lists code nothing uses. `tools/dev/` has the small scripts for running tests and taking pictures. `PLAN.md` says what is next.

Tests (headless): `godot --headless --fixed-fps 30 --path game main.tscn -- test=bot walk=1 secs=60` walks the story by itself;
`test=walk` checks every place can be reached and every ward holds; `prove` and `same` write fingerprints of everything that is loaded, and pictures of seven scenes, to hold one build against another; `voice` speaks every line; `forms` casts every form of every spell at real soldiers (`only=lance,wall`), `village` lives in each of the villages (`v=0..3 part=day|talk|favours|walk|caught|open|last|listen|games|after`), `visit` does one whole visit with real keys and clicks, `brew` works the pot (`part=chart|gather|garden|use|well|keys|keep|dream`), `tallow` goes through Tallowcross (`part=gate|row|rowb|pits|limed|orrins|bell|bellb|after|carts`), `plague` tries the fourth school, `trades` the newest enemies and what they become, `town` looks after the graveyard (`part=beds|errands|guests|grounds|hall|clicks`), `plan` draws it from above, `halls` plays all three acts of every great one (`who=hale|elowen|bram|ysolde|cassian|mother|nan|captain|rules`), `night` the vows and all five in a row (`part=a|b`), `bout` fights any of them for real and times it (`who= lv= n= clumsy=1`), `fair`, `lake` (`part=a|b`), `below` (`end=0|1`), `court`, `gunner` (`good=0|1`) and `hands` (with real keys and clicks) play what there is to do at the seven shores once they are yours, `growth` checks practice, stars, callings, bonds, years and old saves (`part=a|b`), `toil` does all forty-two jobs with the right servants and the wrong ones (`land=0..5`), `cellars` goes down all eighteen (`from= to= way=0|1`), `realm` checks the Lands page, `hunt` follows the White Hart to both endings, and with `pretend=1` lets a pretend player fight it; `necro` checks the graveyard, contracts, paths and new units; `hold` fights a siege for real; `deep` checks everything underground, the horse, grudges and gear; `shore` plays all seven shores both ways, `riders` the mounted units, `raid` and `pillage` the night raids; `notice` checks the boards, bells, refugees and bounty hunters, `stay` all six side stories both ways, `ranks` orders for part of the horde, `remains` that a fallen hero stays fallen, `nave` the last service both ways, `quiet` the dead at work, `soldiers` the last four kinds of soldier, `streets` the long avenue, `road` the things that happen on roads and the weather, `dress` what grows where, `battle` the hill before the gate, `stacks` the library both ways, `tiptoe` whether it can be done, `moves` what the great ones keep back, `keys` every key and button pressed as a person would press it, `clicks` a new game from the title screen with nothing but a mouse and a keyboard, `choice` the questions people ask you; `delve` fights its way down for real; `sound` and `dead` stress the engine; `side`, `life`, `ghosts`, `sights`, `talk`, `edge`, `films`, `ui`, `music` and `monkey` check the rest;
`perf`, `prof` and `draw` measure speed.

## Credits
- Human anatomy: MakeHuman / MPFB2 base mesh and targets, CC0
- Movement: CMU Graphics Lab Motion Capture Database (mocap.cs.cmu.edu), BVH conversion by Bruce Hahne
- Instruments: FluidR3 GM by Frank Wen, MIT
- Voices: Kokoro-82M, Apache 2.0
- Type: Cinzel, Cormorant Garamond, SIL Open Font License
- Engine: Godot, MIT. Modelling: Blender

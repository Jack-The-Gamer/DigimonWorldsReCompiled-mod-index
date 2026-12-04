# DW1 Wild Digimon Randomizer

The wild Digimon roaming the File Island maps become **other Digimon of the same stage that share at least two of their specialties**. A Dokunemon (Earth and Air) in Native Forest can turn into a Muchomon or a Kunemon, an IceDevimon in Freezeland into a Devimon, Garurumon or Rockmon, a Tekkamon in the Back Dimension into a Giromon, SkullGreymon or Andromon.

- **Same stage**: Rookies stay Rookies, Champions stay Champions, Ultimates stay Ultimates and Megas stay Megas. Digimon World has no Mega stage of its own and counts Phoenixmon, HerculesKabuterimon, MetalEtemon and Machinedramon (and DW1 Expanded Roster's Megas, such as Gallantmon or Armageddemon) as Ultimates; the randomizer keeps them apart, so an Ultimate is never replaced by a Mega (before 0.10.0, a Vermilimon could turn into an Armageddemon). Digimon World itself counts a few Digimon a stage too low; the randomizer goes by the stage they have everywhere else: Yanmamon, SandYanmamon, Flarerizamon, Darkrizamon and Icemon (Rookies in the game) are Champions, BlueMeramon, Panjyamon and Vermilimon (Champions in the game) Ultimates, and so is Meteormon (a Rookie in the game). It changes which Digimon replace each other, and in the Arena how strong they are (the game gives an opponent stats by its stage).
- **Shared specialties**: at least two in common. A Digimon also counts the kinds of its techniques (not its finisher): BlueMeramon (Ice) has Fire and Battle techniques too, MudFrigimon (Battle) Ice ones, Saberdramon (Air and Ice) Fire ones, Darkrizamon (Fire and Air) Ice ones. Before 0.12.0 only a Digimon with a single specialty did, so Saberdramon, Akatorimon, Darkrizamon and J-Mojyamon now have more Digimon to become. One with one specialty and techniques of that kind only (Psychemon: Battle only) is replaced by Digimon that have that specialty too, and since 0.14.0 it works the other way round as well: such a Digimon can replace any wild Digimon of its stage with its specialty. Psychemon and Gotsumon (Battle) can turn up where Agumon or Goburimon roam, Otamamon (Ice) in place of SnowAgumon or ModokiBetamon, Weedmon (Earth) in place of RedVegiemon, and with DW1 Expanded Roster DemiDevimon and Wizardmon (Air), Gomamon (Ice), Chrysalimon (Mech), Veemon and Gatomon (Battle) and WaruMonzaemon (Battle, in place of the wild Ultimates), who were never wild before. With DW1 Expanded Roster installed, a Digimon has the specialties and techniques that mod gives it, also when it is a wild one, in place of the game's own: Goburimon is Battle and Fire with Expanded Roster's techniques (only Battle in the game's own tables, with Fire and Ice techniques).
- **Random techniques**: each wild Digimon fights with techniques drawn at random from all of its own, and its own finisher where the original had one. Two Greymon in one area can fight differently, and a wild Digimon that stays itself gets new techniques too. It has as many techniques as the original had.
- **Same difficulty**: HP, MP, stats and the bits you win stay those of the area, so the game's balance doesn't change (unless you turn on **Rebalance wild Digimon**, below).
- **Only wild Digimon**: story Digimon, bosses, recruits (such as the Coelamon at the Beach) and the Digimon in File City stay as they are.
- **The Arena too**: the opponents in File City's Arena tournaments are picked the same way, and each cup's rules hold: a replacement comes from that cup's own line-up and keeps the stage of the Digimon it replaces, so a Rookie Cup stays Rookies and a Fire Cup or Mech Cup keeps its fire or machine Digimon. Opponents no longer have to be Digimon you recruited, and none is your partner's own Digimon. The usual stats, prizes and medals apply.

**Options**

- **New Digimon**
  - **Every visit** (default): an area's wild Digimon are picked again each time you enter it.
  - **Fixed**: an area always has the same wild Digimon in one playthrough. Each save keeps its own: a New Game gets new ones, and loading a save brings back that save's. Saves made with 0.5.0 or older keep the Digimon they had.
- **Techniques**
  - **Random** (default): techniques drawn at random from all of the Digimon's own.
  - **Matched**: a replacement keeps a technique the original also knew, otherwise it uses one of its own of the same kind; a wild Digimon that stays itself keeps its techniques.
- **Arena opponents** (default on): randomize the Arena's tournament opponents too (see above). With **Every visit** each tournament draws new ones; with **Fixed** a cup always turns the same Digimon into the same replacement.
- **Rebalance wild Digimon** (default off): wild Digimon get stats by their stage instead of by area. In Digimon World a wild Rookie can have anything from 300 to 3100 HP and a Champion from 300 to 6100, and the few wild Ultimates (Vermilimon, BlueMeramon, Tekkamon) have about a Champion's stats; the Ancient Dino Region's Vermilimon are even weaker than the Tyrannomon beside them. With this on, every wild Rookie is about as strong as every other Rookie, wherever you meet it, and the same goes for Champions, Ultimates and Megas:

  | Stage | HP | MP | Offense | Defense | Speed | Brains |
  |---|---|---|---|---|---|---|
  | Rookie | 1000 | 2000 | 300 | 170 | 130 | 150 |
  | Champion | 2500 | 3300 | 520 | 280 | 220 | 180 |
  | Ultimate | 5000 | 4800 | 700 | 400 | 300 | 250 |
  | Mega | 8000 | 7000 | 900 | 550 | 400 | 300 |

  Each Digimon keeps its own strengths: a stat the area gave it above or below its others stays so, by up to a fifth either way, with the same strength overall (Geremon stays fast, Tankmon slow and sturdy). The early areas get tougher and the late ones easier: Native Forest's ModokiBetamon go from 300 HP and 140 Offense to 870 and 320, the Ancient Dino Region's Vermilimon from 1300 and 200 to 4210 and 650. The game has no wild Megas of its own.

  **Bosses** and the other Digimon you fight in the story (recruits such as the Beach's Coelamon, the Tyrannomon in the Ancient Dino Region) come out **1.3 to 1.7 times** as strong as a wild Digimon of their stage, counting the average of their six stats. In Digimon World they run from about half (Drimogemon 0.52, the Beach's Coelamon and Seadramon 0.62, Meteormon 0.62) to nearly double (Devimon 1.82, Digitamamon 1.96). One already within that range keeps its stats (Etemon, Piximon, Angemon, Megadramon, Mt. Infinity's MetalGreymon); the others are made stronger or weaker as a whole, so each keeps its own character: Piximon stays fast, Etemon clever. Where a stat is at the game's limit (9999 HP, 999 for the others), the rest make up for it: the final Machinedramon gets 9999 HP, 820 Defense, 500 Speed and 380 Brains. Some examples:

  | Boss | Stage | Before | After |
  |---|---|---|---|
  | Coelamon, Seadramon (Beach) | Champion | 2000 HP, 300 Offense | 4210 HP, 630 Offense |
  | Drimogemon (Drill Tunnel) | Champion | 1400 HP, 280 Offense | 3100 HP, 620 Offense |
  | Tyrannomon (Ancient Dino Region) | Champion | 3100 HP, 380 Offense | 4260 HP, 520 Offense |
  | Devimon (Mt. Infinity) | Champion | 6800 HP, 780 Offense | 6340 HP, 730 Offense |
  | WaruSeadramon | Ultimate | 4500 HP, 560 Offense | 7760 HP, 970 Offense |
  | SkullGreymon | Ultimate | 5800 HP, 650 Offense | 7790 HP, 870 Offense |
  | Digitamamon | Ultimate | 9999 HP, 999 Offense | 8660 HP, 870 Offense |

  The bits you win stay the same, and the Arena's opponents keep their own stats. It applies from the next area you enter. It replaces 0.12's **Stronger wild Ultimates**.
- **Include Expanded Roster Digimon** (default on): with DW1 Expanded Roster installed, its new Digimon can be picked too (see below).

**Notes**

- Each wild Digimon is picked on its own, so three Dokunemon in Native Forest can become a Muchomon and two Kunemon. The game loads one model per kind of Digimon in an area and has room for five, so a second or third replacement for the same kind is only picked while its model still fits; otherwise it is one of that kind's replacements again.
- A technique is only picked when the Digimon's model has its animation, so Digimon whose model was made for a few moves (Gotsumon, Tankmon, Tekkamon, the story Digimon's copies) have little to choose from.
- **More memory for the Digimon on a map.** On a PlayStation the game keeps every Digimon model of a map in about 190 KB, so bigger replacements used to turn up less often in crowded areas. The mod now gives the console the 8 MB of memory Sony's development consoles had and moves that space into the extra 6 MB, so a replacement's model always fits, whatever its size. The game itself runs as before. Without DW1 Expanded Roster, ClearAgumon still stays itself: no other Rookie shares its specialties. With it, ToyAgumon (Fire and Mech there) does.
- The game still loads at most five kinds of Digimon models on a map, so an area with many kinds of wild Digimon gives some of them the same replacement.
- A replacement loads a lighter copy of its model, made when the game starts, with only what a wild Digimon uses (Greymon, Angemon or Patamon leave out their care, training and menu motions), so a map loads faster.
- **Replacements say their own name.** A wild Digimon that talks before its battle used to give the original's name: a Guilmon in a Sharmamon's place said "I'm Sharmamon. Who are you?". Its words now use the name of the Digimon you actually meet, and a line that gets too long for the box carries on to the next line.
- **Big Digimon no longer get stuck at walls in battle.** On narrow ground (Freezeland's ice floes, the Ice Sanctuary) a big partner or opponent could start a battle wedged against the edges, unable to move. For walls and the battle's edges no Digimon counts as wider than you now; reach and hits keep its real size. Not in the Arena or Vs. mode.
- **No more freezes with big Digimon on screen.** The game has room for about 80 KB of drawing a frame and never checks it. With DW1 Expanded Roster's new Digimon in the wild, a big partner beside three big wild Digimon could go past it (a Kimeramon next to three Raremon in Factorial Town did), which broke the partner's own data and froze the game. The mod now gives each frame about twice the room, from memory the game no longer uses once its Digimon models live in the extra 6 MB. Save states made with older versions get it too.
- **Save states** made with 0.5.0 or older don't load with this version (the console has more memory now); your memory card saves are not affected.
- A map never has more than four different Digimon (three at Dragon Eye Lake), as in the game itself: the game has no room for a fifth one's pictures and draws them over the menus' and the HUD's (before 0.9.0, broken bars and menu icons until the game was started again).
- Some of the game's Digimon exist only as cut-down copies made for one story scene (Kuwagamon's, Elecmon's, Leomon's and others). Those copies can't walk and fight like wild Digimon, so the mod uses the full versions of those Digimon instead, when they fit.
- **DW1 Expanded Roster** (both the American and the European game; on the European one it needs Expanded Roster 0.26.0 or newer): the two mods work together in either order. The randomizer reads the Digimon tables where Expanded Roster moves them, and its new Digimon are part of the pool: a Guilmon pack in Toy Mansion, Renamon in Freezeland, Growlmon in Toy Town. On a map, Expanded Roster loads a lighter copy of each one, with all of its techniques from 0.20.0 on (its finisher and three others before). With Expanded Roster 0.11.0 or older, which has no such copies, they are counted at the largest size a Digimon's model can have. Where Digimon World has its own model of a Digimon (Gotsumon, Goburimon, Tankmon...), the randomizer uses that one. In the Arena, Expanded Roster's new Digimon (0.21.0 or newer, which draws them in the bracket) can take an opponent's place in the grade cups (Grade D to Grade R), which are open to every Digimon of a stage; the version and theme cups keep their own line-ups.

Made for Digimon World (USA, SLUS-01032) and checked there, alone and with DW1 Expanded Roster: areas from Native Forest to the Back Dimension, battles against the replacements, Arena cups (Rookie, Champion, Ultimate, Fire, Ice, Air and Mech), and the game's check mode.

Also works on Digimon World (Europe, SLES-02914), whose executable has the same code built differently: the mod has its own list of addresses for each release. Checked on a new European game: Native Forest's ModokiBetamon became Betamon and its RedVegiemon Ogremon, Ninjamon or Kabuterimon, a battle against one of the Betamon played through, the lighter model copies loaded, and check mode found nothing amiss. With DW1 Expanded Roster its new Digimon turn up there too: Guilmon in the Great Canyon, Renamon in Freezeland, Veedramon in Toy Town. Checked with both mods: a battle against a Guilmon, a Sharmamon and a Gabumon, Arena cups with new Digimon (their pictures and names in the bracket, a bout to its end), and check mode over both.

Needs Re:Compiled 1.10 or newer.

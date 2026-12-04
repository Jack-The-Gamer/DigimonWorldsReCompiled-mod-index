-- The optional fights (lib/fights.lua): who stands where and when, and what
-- they say. Each comes three times in the game's 30-day year: on `day`, 10
-- days later and 20 days later. `at` = {map, x, z} (a free spot off the
-- paths, research/tools/dw1spots.py, or where the game has that Digimon's
-- lower stage or its own boss); `when` = story triggers that must be set
-- (WaruMonzaemon: 350 the Toy Mansion's own is beaten, 337 Nanimon was met
-- there); `crowd`: somebody of the map's own always stands there, so it
-- doesn't wait for the place to be empty; `place` and `hint` are for Veemon's
-- tips in File City's restaurant (lib/veemon.lua). Lines are at most 27 letters
-- ("|" a new line, "||" a new page, three lines a page).

local M = {}

-- HP, MP, offense, defense, speed, brains
local ULTIMATE = { 5200, 4500, 520, 420, 380, 360 }
local MEGA = { 8500, 7500, 780, 640, 560, 520 }
local function scale(base, hp, off, def, spd)
  local s = { table.unpack(base) }
  s[1] = math.min(9999, s[1] * hp // 100)
  s[3] = math.min(999, s[3] * off // 100)
  s[4] = math.min(999, s[4] * def // 100)
  s[5] = math.min(999, s[5] * spd // 100)
  return s
end

M.list = {
  -- Megas ---------------------------------------------------------------------
  { name = "BlackWarGreymon", mega = true, at = { 85, -250, -50 }, day = 1, place = "Ancient Speedy Region", hint = "Black armor, huge claws",
    tune = { 100, 115, 110, 100 }, ask = "Weaklings only bore me.||You sure you can take me?", go = "Then come, and don't|hold back!", no = "Hmph. Wise of you.", beaten = "So this is strength..." },
  { name = "Gallantmon", mega = true, at = { 19, 2050, 2550 }, day = 2, place = "Mt. Panorama Plains", hint = "A knight in white armor",
    tune = { 105, 105, 115, 95 }, ask = "Halt, traveler! I train|here for the royal order.||Will you cross lances|with me?", go = "Have at you!", no = "Courage is knowing when|to wait.", beaten = "A fine duel. You honor me." },
  { name = "Phoenixmon", type = 59, mega = true, at = { 19, 3150, 1650 }, day = 3, place = "Mt. Panorama Plains", hint = "Sacred wings of gold",
    tune = { 95, 100, 90, 120 }, ask = "Flames that never die|burn in these wings.||Do you wish to be tested?", go = "Burn bright!", no = "Return when your heart|is ready.", beaten = "Your flame is brighter|than mine." },
  { name = "HerculesKabuterimon", type = 60, mega = true, at = { 106, 1250, -1250 }, crowd = true, day = 4, place = "Beetle Land", hint = "The king of beetles",
    tune = { 110, 100, 120, 85 }, ask = "Buzz! I am the strongest|of all the insects!||Wanna battle the king?", go = "Feel my horn!", no = "Buzz! Nobody dares!", beaten = "Bzz... my shell cracked..." },
  { name = "Machinedramon", mega = true, at = { 156, 3350, 150 }, day = 5, place = "Factorial Town", hint = "All cannons and steel",
    tune = { 115, 120, 120, 70 }, ask = "TARGET FOUND.||INITIATE BATTLE?", go = "INFINITY CANNON CHARGING.", no = "TARGET LOST.", beaten = "SYSTEM... DAMAGE...|CRITICAL." },
  { name = "HiAndromon", mega = true, at = { 155, 1550, 1150 }, crowd = true, day = 6, place = "Factorial Town", hint = "An upgraded android",
    tune = { 100, 100, 110, 105 }, ask = "My new parts need testing.||Will you be my test|subject?", go = "Beginning combat test.", no = "Test postponed.", beaten = "Test complete. I lost." },
  { name = "MetalSeadramon", mega = true, at = { 142, 1950, 1250 }, crowd = true, day = 7, place = "Secret Beach Cave", hint = "Scales of shining metal",
    tune = { 105, 110, 110, 95 }, ask = "Who disturbs the tide?||Think you can swim with|me?", go = "Sink to the depths!", no = "Back to the shallows,|then.", beaten = "The tide... has turned." },
  { name = "Plesiomon", mega = true, at = { 8, -950, 50 }, day = 8, place = "Dragon Eye Lake", hint = "A gentle sea serpent",
    tune = { 115, 85, 115, 90 }, ask = "The lake is calm today.||Shall we stir the water|a little?", go = "Gently now... or not!", no = "Then enjoy the view.", beaten = "What a splash! Thank you." },
  { name = "KingEtemon", mega = true, at = { 14, 450, -2550 }, day = 9, place = "Tropical Jungle", hint = "A cape and a big ego",
    tune = { 100, 105, 95, 115 }, ask = "I'm the king, baby!|King of showbiz, king of|fighting, king of kings!||You wanna battle the King?", go = "Thank you, thank you|very much!", no = "No autograph for you!", beaten = "The King has... left the|building..." },
  { name = "MetalEtemon", mega = true, at = { 12, 950, -3250 }, day = 10, place = "Tropical Jungle", hint = "A shiny metal monkey",
    tune = { 100, 100, 130, 95 }, ask = "Ukkiki! Solid chrome,|head to toe!||Go on, wanna take a swing?", go = "Won't leave a scratch!", no = "Ukkiki! Chicken!", beaten = "You dented my chrome!" },
  { name = "Armageddemon", mega = true, at = { 221, 1350, 850 }, day = 1, place = "Underground Lab", hint = "Something ate the data",
    tune = { 118, 120, 100, 85 }, ask = "...ERASE... ALL... DATA...||...YOU... ALSO?...", go = "...DELETING...", no = "...WAITING...", beaten = "...ERROR... ERROR..." },
  { name = "GranKuwagamon", mega = true, at = { 108, -150, -50 }, crowd = true, day = 2, place = "Beetle Land", hint = "Jaws that cut space",
    tune = { 95, 120, 100, 110 }, ask = "My jaws can cut through|space itself.||Still want to try me?", go = "I'll slice you in two!", no = "Smart little bug.", beaten = "My jaws... slipped." },
  { name = "Seraphimon", mega = true, at = { 99, 450, -150 }, day = 3, place = "Ice Sanctuary", hint = "Ten wings of light",
    tune = { 100, 100, 110, 110 }, ask = "Light guards this place.||Do you seek judgment?", go = "Let the light decide.", no = "May light guide you.", beaten = "The light has chosen you." },
  { name = "BlackSeraphimon", mega = true, at = { 63, -150, -350 }, day = 4, place = "Grey Lord's Mansion", hint = "Ten wings of shadow",
    tune = { 100, 110, 105, 105 }, ask = "Even angels fall.||Will you fall with me?", go = "Welcome to the dark.", no = "The dark is patient.", beaten = "A light... in here?" },
  { name = "AncientGreymon", mega = true, at = { 85, -250, 850 }, day = 5, place = "Ancient Speedy Region", hint = "A warrior of legend",
    tune = { 115, 115, 100, 95 }, ask = "I have slept here since|the beginning.||Will you wake my flame?", go = "ROOOAR!", no = "Then let me sleep.", beaten = "The world is in good|hands." },
  { name = "Imperialdramon", mega = true, at = { 233, 750, -650 }, day = 6, place = "Spore Area", hint = "The emperor of dragons",
    tune = { 112, 112, 112, 112 }, ask = "Few have stood before me|and not knelt.||Will you stand and fight?", go = "Positron Laser, full|power!", no = "Kneel, then.", beaten = "The emperor bows to you." },
  { name = "Pharaohmon", mega = true, at = { 36, -750, 50 }, day = 7, place = "Great Canyon Entrance", hint = "A curse in bandages",
    tune = { 108, 95, 108, 95 }, ask = "A thousand year curse|rests upon me.||Care to share it?", go = "Necro Mist!", no = "The curse can wait.", beaten = "Back to my tomb..." },
  { name = "SkullMammothmon", mega = true, at = { 87, -450, -1450 }, day = 8, place = "Ancient Speedy Region", hint = "Walking mammoth bones",
    tune = { 110, 108, 118, 80 }, ask = "Rattle, rattle... only|bones are left of me.||Wanna rattle them?", go = "Spiral Bone!", no = "Rattle... how boring.", beaten = "I'm falling apart!" },
  { name = "Rosemon", mega = true, at = { 121, -650, 2250 }, day = 9, place = "Misty Trees", hint = "The queen of flowers",
    tune = { 92, 102, 95, 118 }, ask = "Every rose has its thorns,|darling.||Do you want to feel them?", go = "Roses' Rapier!", no = "Then just admire me.", beaten = "My petals! How rude..." },
  { name = "Sakuyamon", mega = true, at = { 118, 150, 3150 }, day = 10, place = "Misty Trees", hint = "A masked shrine maiden",
    tune = { 95, 100, 100, 115 }, ask = "The spirits told me you|would come.||Will you spar with me?", go = "Spirits, lend me power!", no = "The spirits will wait.", beaten = "The spirits smile on you." },
  { name = "MetalGarurumon", mega = true, at = { 92, 450, -1550 }, day = 1, place = "Freezeland", hint = "A wolf of ice and metal",
    tune = { 98, 112, 102, 118 }, ask = "Cold enough for you?||You sure you can take me?", go = "Ice Wolf Claw!", no = "Stay warm, then.", beaten = "You've got fire in you." },
  { name = "SaberLeomon", mega = true, at = { 78, -150, 1650 }, day = 2, place = "Gear Savanna", hint = "Leomon's great ancestor",
    tune = { 102, 112, 98, 115 }, ask = "Leomon's kin have always|run on this plain.||Show me your strength?", go = "Howling Crusher!", no = "Train, and return.", beaten = "You have a lion's heart." },
  -- Ultimates -------------------------------------------------------------------
  { name = "WereGarurumon", at = { 95, -201, -98 }, day = 6, place = "Freezeland", hint = "A wolf on two legs",
    tune = { 100, 110, 95, 115 }, ask = "Grr... I'm itching for|a brawl.||You wanna battle?", go = "Wolf Claw!", no = "Grr... come on!", beaten = "Good fight! Let's do it|again." },
  { name = "WarGrowlmon", at = { 19, 3650, 750 }, day = 7, place = "Mt. Panorama Plains", hint = "Blades and a big chest",
    tune = { 110, 115, 105, 85 }, ask = "These blades are made|for battle!||Wanna see them up close?", go = "Atomic Blaster!", no = "Heh. Scared?", beaten = "My blades are dull..." },
  { name = "Paildramon", at = { 69, -450, 1550 }, crowd = true, day = 8, place = "Gear Savanna", hint = "Two guns on the hips",
    tune = { 100, 108, 105, 108 }, ask = "Two hearts beat in me.||Can one of you beat two?", go = "Desperado Blaster!", no = "We'll be waiting.", beaten = "One heart beat two!" },
  { name = "AeroVeedramon", at = { 234, 50, 1150 }, day = 9, place = "Spore Area", hint = "It rides the wind",
    tune = { 92, 105, 92, 130 }, ask = "Can you feel the wind?||Race me... with fists?", go = "V-Wing Blade!", no = "The wind won't wait!", beaten = "You're faster than wind." },
  { name = "MegaKabuterimon", at = { 2, 1250, -1450 }, day = 10, place = "Native Forest", hint = "A giant red beetle",
    tune = { 112, 100, 120, 80 }, ask = "My shell's never been|cracked. Never!||Wanna try?", go = "Horn Buster!", no = "Nobody ever does.", beaten = "Crack... I heard a crack!" },
  { name = "Okuwamon", at = { 109, -650, 50 }, day = 1, place = "Native Forest", hint = "Big snapping jaws",
    tune = { 95, 115, 100, 105 }, ask = "Snip, snip! I cut trees|all day long.||Want to be a tree?", go = "Snip, snip!", no = "Snip. Too bad.", beaten = "You blunted my jaws!" },
  { name = "Garudamon", at = { 129, 2350, -50 }, day = 2, place = "Great Canyon", hint = "A guardian of the sky",
    tune = { 102, 105, 98, 112 }, ask = "I guard the sky over|this plain.||Do you challenge me?", go = "Wing Blade!", no = "Go in peace.", beaten = "The sky is yours today." },
  { name = "Kimeramon", at = { 34, -1350, 450 }, day = 3, place = "Overdell", hint = "Parts of everybody",
    tune = { 108, 118, 100, 95 }, ask = "Grrr... hiss... buzz...||Fight... many... of us?", go = "Heat... Viper!", no = "Hiss... leave...", beaten = "We... fall... apart..." },
  { name = "Taomon", at = { 120, 1050, 1250 }, day = 4, place = "Misty Trees", hint = "A master of talismans",
    tune = { 95, 95, 105, 108 }, ask = "Calm the mind, and the|fist will follow.||Shall we practice?", go = "Talisman of Light!", no = "Patience is a skill, too.", beaten = "Well balanced." },
  { name = "WaruMonzaemon", at = { 151, -409, 459 }, when = { 350, 337 }, day = 5, place = "Toy Mansion", hint = "Not a cuddly bear",
    tune = { 108, 108, 105, 85 }, ask = "Everybody loves the other|bear. Nobody hugs me.||You wanna hug... or fight?", go = "Heartbreak Attack!", no = "See? Nobody hugs me.", beaten = "Sniff... that hurt." },
  { name = "MasterTyrannomon", at = { 85, 550, 850 }, day = 6, place = "Ancient Speedy Region", hint = "A teacher with scars",
    tune = { 105, 105, 108, 95 }, ask = "I've trained a hundred|Tyrannomon.||Want a lesson?", go = "Class begins!", no = "Skipping class, huh?", beaten = "You've learned it all." },
  { name = "MetalTyrannomon", at = { 153, 550, 550 }, day = 7, place = "Factorial Town", hint = "A dino full of missiles",
    tune = { 110, 115, 110, 80 }, ask = "Missiles loaded. Cannons|loaded. Temper loaded.||You want some?", go = "Giga Destroyer!", no = "Safety's on... for now.", beaten = "Out of ammo..." },
  { name = "Ex-Tyrannomon", at = { 149, 950, -50 }, day = 8, place = "Toy Mansion", hint = "A plush with a hard hit",
    tune = { 115, 95, 112, 85 }, ask = "I may be stuffed, but my|punch isn't!||Wanna play rough?", go = "Pretty Attack!", no = "Aww. Play with me soon!", beaten = "My stuffing is out!" },
  { name = "MagnaAngemon", at = { 97, 53, 740 }, day = 9, place = "Ice Sanctuary", hint = "It guards a holy gate",
    tune = { 98, 105, 105, 105 }, ask = "Beyond this gate, only|the worthy may go.||Are you worthy?", go = "Gate of Destiny!", no = "Then the gate stays shut.", beaten = "The gate is open to you." },
  { name = "Angewomon", at = { 8, 2050, -850 }, day = 10, place = "Dragon Eye Lake", hint = "An angel by the water",
    tune = { 92, 100, 100, 112 }, ask = "I bathe my wings in the|moonlit lake.||You want to fight, here?", go = "Celestial Arrow!", no = "Good. Let's just rest.", beaten = "Oh my. You're strong." },
  { name = "LadyDevimon", at = { 64, 750, -350 }, day = 1, place = "Grey Lord's Mansion", hint = "A lady of the night",
    tune = { 92, 112, 92, 112 }, ask = "Oh, a visitor. How sweet.||Shall I play with you?", go = "Darkness Wave!", no = "Boring! Shoo!", beaten = "You'll regret this!" },
  { name = "Mummymon", at = { 54, 350, 550 }, day = 2, place = "Grey Lord's Mansion", hint = "A gun under the wraps",
    tune = { 98, 108, 100, 98 }, ask = "Mmph! Mmmph!||(It points its gun at|you. Fight it?)", go = "Mmph!", no = "Mmph...", beaten = "Mmmmph..." },
  { name = "Mammothmon", at = { 95, -2650, 250 }, day = 3, place = "Freezeland", hint = "Thick fur, long tusks",
    tune = { 120, 100, 115, 75 }, ask = "BRRROOO! The snow shakes|when I walk!||You wanna battle?", go = "Tusk Crusher!", no = "BRRROOO... pity.", beaten = "Brrooo... my tusks..." },
  { name = "Lillymon", at = { 116, 1450, 750 }, day = 4, place = "Misty Trees", hint = "A fairy in a flower",
    tune = { 88, 100, 92, 122 }, ask = "Hee hee! You found me!||Want to play a game?", go = "Flower Cannon!", no = "Aw! You're no fun.", beaten = "You win! Hee hee!" },
  { name = "Zudomon", at = { 139, 950, 2150 }, day = 5, place = "Geko Swamp", hint = "A hammer that sparks",
    tune = { 118, 112, 118, 72 }, ask = "Thor's hammer is heavy.|Not for me, though.||Wanna feel it?", go = "Vulcan's Hammer!", no = "Your loss.", beaten = "I dropped my hammer!" },
}

-- What a win can give besides bits (the user's picks), each with its own
-- chance in 100, so several, one or none of them: its own DV item, Chain Melon,
-- Digiseabass, Deluxe Mushroom and Digipine.
local LOOT = {
  mega = { { "own", 8 }, { 70, 12 }, { 67, 15 }, { 46, 15 }, { 47, 25 } },
  ultimate = { { "own", 12 }, { 70, 8 }, { 67, 12 }, { 46, 12 }, { 47, 25 } },
}

M.ULTIMATE, M.LOOT, M.scale = ULTIMATE, LOOT, scale -- (lib/king.lua)

for i, f in ipairs(M.list) do
  f.map, f.pos = f.at[1], { f.at[2], f.at[3] }
  f.days = { f.day, f.day + 10, f.day + 20 }
  f.stats = scale(f.mega and MEGA or ULTIMATE, table.unpack(f.tune))
  f.bits = f.mega and 3000 or 1500
  f.loot = f.mega and LOOT.mega or LOOT.ultimate
end

return M

-- WASD AddOn Suite: the texts and links that are the same in DSD, WSW, AWA and DWD.
-- This file is IDENTICAL in all four addons. Change it in the suite's standard first, then copy it everywhere.
-- Standard 5.0.0, 2027-01-01.
local _, ns = ...
local Suite = {}
ns.Suite = Suite

Suite.NAME = "WASD AddOn Suite"
Suite.AUTHOR = "3mbr4ce"

-- Always all four, always in this order, also inside the addon that shows the list.
Suite.ADDONS = {
  { key = "AWA", name = "Azeroth Weighing & Assay", cmd = "/awa", url = "https://github.com/3mbr4ce/awa",
    en = "Counts the ore and herbs you gather and tells you what they are worth.",
    de = "Zählt Erz und Kräuter, die du sammelst, und sagt dir, was sie wert sind.",
    storyEn = "I farm ores and herbs on my main, and I wanted to see how much I really make in an hour or two. AWA times your farming, counts everything you gather and tells you what it is worth.",
    storyDe = "Ich farme mit meinem Main Erze und Kräuter und wollte sehen, was in ein bis zwei Stunden wirklich dabei herauskommt. AWA stoppt die Zeit, zählt alles, was du sammelst, und sagt dir, was es wert ist." },
  { key = "DSD", name = "Deal Some Death", cmd = "/dsd", url = "https://github.com/3mbr4ce/dsd",
    en = "Tracks your world PvP kills, deaths and assists, and shares them with your friends.",
    de = "Merkt sich deine Kills, Tode und Assists im World PvP und teilt sie mit deinen Freunden.",
    storyEn = "The idea came from playing with friends and challenging each other in world PvP. DSD keeps your kills, deaths and assists, shares them with your friends and calls out your streaks. Part of the credit goes to my real-life friends.",
    storyDe = "Die Idee entstand beim Spielen mit Freunden, als wir uns im World PvP gegenseitig herausgefordert haben. DSD merkt sich deine Kills, Tode und Assists, teilt sie mit deinen Freunden und ruft deine Serien aus. Ein Teil des Danks geht an meine Freunde im echten Leben." },
  { key = "DWD", name = "Ding When Done", cmd = "/dwd", url = "https://github.com/3mbr4ce/dwd",
    en = "Shows the time and kills left until your next level.",
    de = "Zeigt dir, wie viel Zeit und wie viele Kills dir bis zum nächsten Level fehlen.",
    storyEn = "A friend who plays a mage asked for this one, to compare AoE farming runs and see which packs of mobs give the most XP. DWD shows the time and kills left to your next level, and saves and compares your grinds.",
    storyDe = "Dieses Addon kam als Wunsch aus meinem Freundeskreis, von jemandem mit einem Magier: AoE-Farmrunden vergleichen und sehen, welche Mobgruppen am meisten EP bringen. DWD zeigt dir Zeit und Kills bis zum nächsten Level und speichert und vergleicht deine Grinds." },
  { key = "WSW", name = "Whisper Some Wishes", cmd = "/wsw", url = "https://github.com/3mbr4ce/wsw",
    en = "Asks players near you for buffs and portals with one click.",
    de = "Fragt Spieler in deiner Nähe mit einem Klick nach Buffs und Portalen.",
    storyEn = "I always took so long to get my buffs: my friends were waiting, and I was still in the city gathering them. WSW finds players near you who can help, asks them with one click and says thanks.",
    storyDe = "Ich habe immer ewig für meine Buffs gebraucht: Meine Freunde haben gewartet, und ich war noch in der Stadt und habe Buffs gesammelt. WSW findet Spieler in deiner Nähe, die helfen können, fragt sie mit einem Klick und bedankt sich." },
}

-- No Ko-fi and no other donation link in the game.
Suite.LINKS = {
  { en = "All my addons (CurseForge)", de = "Alle meine Addons (CurseForge)", url = "https://www.curseforge.com/members/3mbr4ce/projects" },
  { en = "Code, bugs and ideas (GitHub)", de = "Code, Fehler und Ideen (GitHub)", url = "https://github.com/3mbr4ce" },
  { en = "Linktree", de = "Linktree", url = "https://linktr.ee/3mbr4ce" },
}

Suite.TEXT = {
  en = {
    partOf = "Part of WASD AddOn Suite by 3mbr4ce",
    listTitle = "The WASD AddOn Suite",
    hello = "Hey, I'm 3mbr4ce. Right now I spend most of my time in WoW Forever. I'm a pretty casual player, but I know the game, my class and addons really well.",
    why = "I build my addons for the way I play: small, simple, and each one made for one job. I still use plenty of other addons too. If you were looking for something this simple, they are for you as well.",
    ai = "Made with the help of AI. More about that on my GitHub and CurseForge pages.",
  },
  de = {
    partOf = "Teil der WASD AddOn Suite von 3mbr4ce",
    listTitle = "Die WASD AddOn Suite",
    hello = "Hey, ich bin 3mbr4ce. Gerade verbringe ich die meiste Zeit in WoW Forever. Ich spiele eher gemütlich, kenne das Spiel, meine Klasse und Addons aber richtig gut.",
    why = "Ich baue meine Addons so, wie ich spiele: klein, einfach und jedes für genau eine Aufgabe. Viele andere Addons nutze ich natürlich auch. Wenn du so etwas Einfaches gesucht hast, sind sie auch für dich.",
    ai = "Mit Hilfe von KI gemacht. Mehr dazu auf meinen Seiten bei GitHub und CurseForge.",
  },
}

-- lang: "de" or "deDE" for German, anything else is English
local function code(lang) return (lang == "de" or lang == "deDE") and "de" or "en" end
function Suite.text(key, lang) return Suite.TEXT[code(lang)][key] end
function Suite.label(entry, lang) return entry[code(lang)] end
-- why this addon exists, for its About page: Suite.story("AWA", lang)
function Suite.story(key, lang)
  for _, a in ipairs(Suite.ADDONS) do
    if a.key == key then return code(lang) == "de" and a.storyDe or a.storyEn end
  end
end

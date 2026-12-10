// =====================================================================
//  Obsidian  -  Modern Warfare 2 (Xbox 360, TU9) trickshot menu
//  Same menu as the Black Ops 1 one, rebuilt for MW2. Runs from Obsidian.xex's GSC injector
//  (compiled on the console's main menu, or with GSC Studio / gsccompile.exe). Host only.
//
//  OPEN        : Aim (LT) + Dpad Down
//  SCROLL      : Dpad Up / Dpad Down
//  SELECT      : X (Use)
//  BACK/CLOSE  : Melee (RS)
//
//  Binds (turn them on in the Binds menu):
//    Drop canswap         : Crouch + Dpad Down
//    Refill ammo          : Crouch + Melee
//    Nac                  : Dpad Left while standing
//    Velocity bind        : pick the button in the Velocity Menu (Off / Dpad / LB / RB)
//    Auto Nac (Self menu) : nacs to your other gun after every shot (delay picked in "Auto Nac Delay")
//
//  Bot spawning / renaming from the user's TU9 script; elevator / bounce / wallbang offsets from a forum post
//  (updated to TU9 by the user). Uses Obsidian's ReadString / WriteString / WriteShort / WriteInt natives.
// =====================================================================

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

// called by Obsidian.xex when a match starts
init()
{
    cp_init();
}

cp_init()
{
    precacheShader("white");

    level.cp_title      = "^6Obsidian";
    level.cp_purple     = (0.56, 0.22, 0.92);   // title bar / scroll bar
    level.cp_purpleDark = (0.10, 0.03, 0.18);   // background
    level.cp_onColor    = (0.92, 0.62, 1.00);   // text of options that are ON

    // Menu background picture: Obsidian.xex swaps this shader's texture for obsidian\images\obsidian_modmenu_bg.dds
    // (keep it small, e.g. 512x512 DXT1 - MW2 has little memory free in a match). "" = plain purple background.
    level.cp_bgImage = "hud_javelin_bg";
    precacheShader(level.cp_bgImage);
    level.cp_freezeBots = false;
    level.cp_maxVisible = 9;   // option lines drawn at once - the list scrolls

    level.cp_botNames = maps\mp\gametypes\botnames::names();   // edit the list in botnames.gsc

    level thread cp_onConnect();
}

cp_onConnect()
{
    for (;;)
    {
        level waittill("connected", player);
        player thread cp_onSpawn();
        player thread cp_instantClass();   // always on, not in the menu
    }
}

cp_onSpawn()
{
    self endon("disconnect");
    for (;;)
    {
        self waittill("spawned_player");

        if (isDefined(self.pers["isBot"]))
        {
            self cp_botRank();   // random level + prestige (picked once per bot)
            self thread cp_autoBotName();   // names back every round (enemy bots get one automatically)
            if (isDefined(level.cp_botSpot))
                self setOrigin(level.cp_botSpot);
            if (level.cp_freezeBots)
                self freezeControls(true);
            continue;
        }

        if (!self isHost())
            continue;

        if (!isDefined(self.cp_started))
        {
            self.cp_started = true;
            self.cp_open    = false;
            self cp_setupButtons();
            self cp_buildMenus();
            self thread cp_restoreOptions();   // turns back on what was on last round / match
            self thread cp_menuLoop();
            self thread cp_bindLoop();
            self thread cp_velCfgWatch();   // "+velocity" binds in buttons_default.cfg
            self iPrintln(level.cp_title + " ^7loaded");
            self iPrintln("[{+speed_throw}] + [{+actionslot 2}] to open");
        }

        self cp_applyQueuedStats();   // anything picked in the R3+L3 pregame menu's Stats & Unlocks

        if (self cp_on("god"))
            self thread cp_god();
        self.cp_tog["ufo"] = false;   // UFO always resets on death
    }
}

// =====================================================================
//  BUTTONS
//  MW2 has no actionSlot...ButtonPressed(), so every button we use is turned into a "cp_btn" notify
//  (with the button's name) by notifyOnPlayerCommand.
// =====================================================================
cp_setupButtons()
{
    self cp_watchButton("up",    "+actionslot 1");
    self cp_watchButton("down",  "+actionslot 2");
    self cp_watchButton("left",  "+actionslot 3");
    self cp_watchButton("right", "+actionslot 4");
    self cp_watchButton("use",   "+usereload");
    self cp_watchButton("use",   "+activate");
    self cp_watchButton("melee", "+melee");
    self cp_watchButton("melee", "+melee_zoom");
    self cp_watchButton("lb",    "+smoke");
    self cp_watchButton("rb",    "+frag");
}

cp_watchButton(name, command)
{
    self notifyOnPlayerCommand("cp_" + name, command);
    if (!isDefined(self.cp_relays))
        self.cp_relays = [];
    if (isDefined(self.cp_relays[name]))
        return;
    self.cp_relays[name] = true;
    self thread cp_relay(name);
}

cp_relay(name)
{
    self endon("disconnect");
    for (;;)
    {
        self waittill("cp_" + name);
        self notify("cp_btn", name);
    }
}

// =====================================================================
//  INSTANT CLASS CHANGE (always on, every player)
// =====================================================================
// Picking a class mid-life gives it straight away instead of "your class will change next spawn". The game's own
// class handler (level.class) is run again with the grace period forced for that one call - the same thing it does
// at the start of a match - then everything is put back.
cp_instantClass()
{
    self endon("disconnect");
    for (;;)
    {
        self waittill("menuresponse", menu, response);
        if (!isDefined(game["menu_changeclass"]) || menu != game["menu_changeclass"] || response == "back")
            continue;
        if (!isDefined(level.class))
            continue;
        wait 0.05;   // the game's own handler has taken the pick by now
        if (!isAlive(self) || self.sessionstate != "playing")
            continue;
        if (isDefined(game["state"]) && game["state"] == "postgame")
            continue;
        grace = false;
        if (isDefined(level.inGracePeriod) && level.inGracePeriod)
            grace = true;
        combat = true;
        if (isDefined(self.hasDoneCombat) && !self.hasDoneCombat)
            combat = false;
        if (grace && !combat)
            continue;   // the game gave it already
        self.pers["class"] = undefined;   // so the handler doesn't skip it as "already picked"
        level.inGracePeriod = true;
        self.hasDoneCombat = false;
        self [[level.class]](response);
        level.inGracePeriod = grace;
        self.hasDoneCombat = combat;
    }
}

// =====================================================================
//  MENU STRUCTURE
// =====================================================================
cp_buildMenus()
{
    self.cp_menu   = [];
    self.cp_tog    = [];
    self.cp_cursor = [];
    self.cp_winTop = [];
    self.cp_cur    = "main";

    keys = strTok("god;ammo;ufo;snl;canswap;disco;autonac;nacbind;canbind;refbind;frzbots;grav;barriers;nofall;elev;bounce;wallbang;notime;lunge", ";");
    for (i = 0; i < keys.size; i++)
        self.cp_tog[keys[i]] = false;
    self.cp_mode = [];
    self.cp_mode["insta"] = 0;
    self.cp_mode["nacdelay"] = 0;
    self.cp_mode["camo"]  = 0;
    self.cp_mode["velbind"] = 0;

    // options you turned on stay on through the rounds of round-based modes (S&D ...): saved in self.pers
    if (isDefined(self.pers["cp_tog"]))
    {
        keys = getArrayKeys(self.pers["cp_tog"]);
        for (i = 0; i < keys.size; i++)
            self.cp_tog[keys[i]] = self.pers["cp_tog"][keys[i]];
    }
    if (isDefined(self.pers["cp_mode"]))
    {
        keys = getArrayKeys(self.pers["cp_mode"]);
        for (i = 0; i < keys.size; i++)
            self.cp_mode[keys[i]] = self.pers["cp_mode"][keys[i]];
    }
    self.cp_tog["ufo"] = false;   // UFO always starts off
    if (getDvar("cp_cfgOn") == "1")
        self.cp_tog["cfg"] = true;   // binds config was on in an earlier match

    // ---- main ----
    self cp_addMenu("main", level.cp_title, undefined);
    self cp_addSub ("main", "Self Menu",      "self");
    self cp_addSub ("main", "Trickshot Menu", "trick");
    self cp_addSub ("main", "Weapons Menu",   "weap");
    self cp_addSub ("main", "Binds Menu",     "binds");
    self cp_addSub ("main", "Velocity Menu",  "velocity");
    self cp_addSub ("main", "Bots Menu",      "bots");
    self cp_addSub ("main", "Players Menu",   "players");
    self cp_addSub ("main", "Host Options",   "host");
    self cp_addSub ("main", "Stats",          "stats");
    self cp_addSub ("main", "Controls",       "controls");

    // ---- self ----
    self cp_addMenu("self", "Self Menu", "main");
    self cp_addOpt ("self", "Drop Canswap",   ::cp_dropCanswap, undefined, undefined);
    self cp_addMode("self", "Instashoot", "insta", "Off;Snipers;All Guns;This Gun", ::cp_instashoot);
    self cp_addOpt ("self", "Always Canswap", ::cp_alwaysCan,   undefined, "canswap");
    self cp_addOpt ("self", "Fake Lunge",     ::cp_fakeLunge,   undefined, "lunge");
    self cp_addOpt ("self", "Auto Nac",       ::cp_autoNac,     undefined, "autonac");
    self cp_addMode("self", "Auto Nac Delay", "nacdelay", "0.9s;1.2s;1.6s;2.0s", ::cp_dummy);
    self cp_addSub ("self", "Killstreaks",    "streaks");

    // Every MW2 killstreak (names from the game's _killstreaks script), in streak order.
    self cp_addMenu("streaks", "Killstreaks 1/2", "self");
    self cp_addOpt ("streaks", "UAV",                ::cp_giveStreak, "uav",                 undefined);
    self cp_addOpt ("streaks", "Counter-UAV",        ::cp_giveStreak, "counter_uav",         undefined);
    self cp_addOpt ("streaks", "Care Package",       ::cp_giveStreak, "airdrop",             undefined);
    self cp_addOpt ("streaks", "Sentry Gun",         ::cp_giveStreak, "sentry",              undefined);
    self cp_addOpt ("streaks", "Predator Missile",   ::cp_giveStreak, "predator_missile",    undefined);
    self cp_addOpt ("streaks", "Precision Airstrike",::cp_giveStreak, "precision_airstrike", undefined);
    self cp_addOpt ("streaks", "Harrier Strike",     ::cp_giveStreak, "harrier_airstrike",   undefined);
    self cp_addOpt ("streaks", "Attack Helicopter",  ::cp_giveStreak, "helicopter",          undefined);
    self cp_addSub ("streaks", "Killstreaks 2/2",    "streaks2");

    self cp_addMenu("streaks2", "Killstreaks 2/2", "streaks");
    self cp_addOpt ("streaks2", "Emergency Airdrop", ::cp_giveStreak, "airdrop_mega",        undefined);
    self cp_addOpt ("streaks2", "Pave Low",          ::cp_giveStreak, "helicopter_flares",   undefined);
    self cp_addOpt ("streaks2", "Stealth Bomber",    ::cp_giveStreak, "stealth_airstrike",   undefined);
    self cp_addOpt ("streaks2", "Chopper Gunner",    ::cp_giveStreak, "helicopter_minigun",  undefined);
    self cp_addOpt ("streaks2", "AC-130",            ::cp_giveStreak, "ac130",               undefined);
    self cp_addOpt ("streaks2", "EMP",               ::cp_giveStreak, "emp",                 undefined);
    self cp_addOpt ("streaks2", "Tactical Nuke",     ::cp_giveStreak, "nuke",                undefined);

    // ---- camos ----
    // MW2 camo numbers (giveWeapon's 2nd argument): 0 None .. 8 Fall
    self cp_addMenu("camos", "Camos", "weap");
    names = strTok("None;Woodland;Desert;Arctic;Digital;Urban;Red Tiger;Blue Tiger;Fall", ";");
    for (i = 0; i < names.size; i++)
        self cp_addOpt("camos", names[i], ::cp_setCamo, i, undefined);
    // "Custom" = hidden sniper trickshot aimbot. Finish name = range:
    //   Off = off, Matte = 2nd shot (within 5 seconds) hits, Gloss = wide, Chrome = anywhere on the map
    self cp_addMode("camos", "Custom", "camo", "Off;Matte;Gloss;Chrome", ::cp_customCamo);

    // ---- trickshot ----
    self cp_addMenu("trick", "Trickshot Menu", "main");
    self cp_addOpt ("trick", "UFO Mode",              ::cp_ufo,      undefined, "ufo");
    self cp_addOpt ("trick", "God Mode",              ::cp_god,      undefined, "god");
    self cp_addOpt ("trick", "Infinite Ammo",         ::cp_infAmmo,  undefined, "ammo");
    self cp_addOpt ("trick", "Refill Ammo",           ::cp_refill,   undefined, undefined);

    // ---- weapons ----
    self cp_addMenu("weap", "Weapons Menu", "main");
    self cp_addSub ("weap", "Snipers",         "snipers");
    self cp_addSub ("weap", "Pistols",         "pistols");
    self cp_addSub ("weap", "Canswap Weapons", "cans");
    self cp_addSub ("weap", "Camos",           "camos");
    self cp_addOpt ("weap", "Disco Camo",      ::cp_discoCamo, undefined, "disco");
    self cp_addOpt ("weap", "Drop Current Weapon", ::cp_dropCur, undefined, undefined);
    self cp_addOpt ("weap", "Take Current Weapon", ::cp_takeCur, undefined, undefined);

    self cp_addMenu("snipers", "Snipers", "weap");
    self cp_addOpt ("snipers", "Intervention", ::cp_giveGun, "cheytac_mp", undefined);
    self cp_addOpt ("snipers", "Barrett .50cal", ::cp_giveGun, "barrett_mp", undefined);
    self cp_addOpt ("snipers", "WA2000",       ::cp_giveGun, "wa2000_mp",  undefined);
    self cp_addOpt ("snipers", "M21 EBR",      ::cp_giveGun, "m21_mp",     undefined);

    self cp_addMenu("pistols", "Pistols", "weap");
    self cp_addOpt ("pistols", "USP .45",      ::cp_giveGun, "usp_mp",          undefined);
    self cp_addOpt ("pistols", ".44 Magnum",   ::cp_giveGun, "coltanaconda_mp", undefined);
    self cp_addOpt ("pistols", "M9",           ::cp_giveGun, "beretta_mp",      undefined);
    self cp_addOpt ("pistols", "Desert Eagle", ::cp_giveGun, "deserteagle_mp",  undefined);
    self cp_addOpt ("pistols", "Gold Desert Eagle", ::cp_giveGun, "deserteaglegold_mp", undefined);

    self cp_addMenu("cans", "Canswap Weapons", "weap");
    self cp_addOpt ("cans", "Drop Random Canswap", ::cp_dropCanswap, undefined,         undefined);
    self cp_addOpt ("cans", "Drop Model 1887",     ::cp_dropGun,     "model1887_mp",    undefined);
    self cp_addOpt ("cans", "Drop SPAS-12",        ::cp_dropGun,     "spas12_mp",       undefined);
    self cp_addOpt ("cans", "Drop RPG",            ::cp_dropGun,     "rpg_mp",          undefined);
    self cp_addOpt ("cans", "Drop AT4",            ::cp_dropGun,     "at4_mp",          undefined);
    self cp_addOpt ("cans", "Drop TMP",            ::cp_dropGun,     "tmp_mp",          undefined);
    self cp_addOpt ("cans", "Drop Riot Shield",    ::cp_dropGun,     "riotshield_mp",   undefined);

    // ---- velocity (laid out like WhiteNoise's: X / Y / Z editors, bind, play, track, x2, /2) ----
    self cp_addMenu("velocity", "Velocity Menu", "main");
    self cp_addSub ("velocity", "Velocity X", "velx");
    self cp_addSub ("velocity", "Velocity Y", "vely");
    self cp_addSub ("velocity", "Velocity Z", "velz");
    self cp_addMode("velocity", "Velocity Bind", "velbind", "Off;Dpad Up;Dpad Down;Dpad Left;Dpad Right;LB;RB", ::cp_dummy);
    self cp_addOpt ("velocity", "Play Velocity",     ::cp_velPlay,     undefined, undefined);
    self cp_addOpt ("velocity", "Reset Velocity",    ::cp_velResetAll, undefined, undefined);
    self cp_addOpt ("velocity", "Track Velocity",    ::cp_velTrack,    undefined, undefined);
    self cp_addOpt ("velocity", "Multiply Velocity", ::cp_velScale,    2,         undefined);
    self cp_addOpt ("velocity", "Divide Velocity",   ::cp_velScale,    0.5,       undefined);

    axes = strTok("x;y;z", ";");
    axisNames = strTok("X;Y;Z", ";");
    steps = strTok("100;50;25;10;-10;-25;-50;-100", ";");
    for (a = 0; a < axes.size; a++)
    {
        id = "vel" + axes[a];
        label = "Velocity " + axisNames[a];
        self cp_addMenu(id, label, "velocity");
        for (i = 0; i < steps.size; i++)
        {
            n = int(steps[i]);
            if (n > 0) text = label + " + " + n;
            else       text = label + " - " + (0 - n);
            self cp_addOpt(id, text, ::cp_velEdit, axes[a] + "," + n, undefined);
        }
        self cp_addOpt(id, "Reset " + label, ::cp_velEdit, axes[a] + ",0", undefined);
    }

    // ---- binds ----
    self cp_addMenu("binds", "Binds Menu", "main");
    self cp_addOpt ("binds", "Load Binds Config",          ::cp_loadCfg, undefined, "cfg");
    self cp_addOpt ("binds", "Canswap Bind",               ::cp_dummy,  undefined, "canbind");
    self cp_addOpt ("binds", "Refill Ammo Bind",           ::cp_dummy,  undefined, "refbind");
    self cp_addOpt ("binds", "Set Nac Weapon 1 (current)", ::cp_setNac, 1,         undefined);
    self cp_addOpt ("binds", "Set Nac Weapon 2 (current)", ::cp_setNac, 2,         undefined);
    self cp_addOpt ("binds", "Nac Bind",                   ::cp_dummy,  undefined, "nacbind");

    // ---- bots ----
    self cp_addMenu("bots", "Bots Menu", "main");
    self cp_addOpt ("bots", "Spawn Enemy Bot",    ::cp_spawnBot,   "enemy",    undefined);
    self cp_addOpt ("bots", "Spawn Friendly Bot", ::cp_spawnBot,   "friendly", undefined);
    self cp_addOpt ("bots", "Spawn 5 Enemy Bots", ::cp_spawnBots,  5,          undefined);
    self cp_addOpt ("bots", "Rename Bots",        ::cp_renameBots, undefined,  undefined);
    self cp_addOpt ("bots", "Freeze Bots",        ::cp_freezeBots, undefined,  "frzbots");
    self cp_addOpt ("bots", "Bots To Crosshair",  ::cp_botsTo,     "cross",    undefined);
    self cp_addOpt ("bots", "Bots To Me",         ::cp_botsTo,     "me",       undefined);
    self cp_addOpt ("bots", "Kick Bots",          ::cp_kickBots,   undefined,  undefined);

    // ---- host ----
    self cp_addMenu("host", "Host Options", "main");
    self cp_addOpt ("host", "Broken Barriers",  ::cp_barriers,  undefined, "barriers");
    self cp_addSub ("host", "Change Map", "maps");

    // ---- map changer (the private match goes back to the lobby with the new map picked - press Start) ----
    self cp_addMenu("maps", "Change Map", "host");
    mapIds = strTok("mp_afghan;mp_derail;mp_estate;mp_favela;mp_highrise;mp_invasion;mp_checkpoint;mp_quarry;mp_rundown;mp_rust;mp_boneyard;mp_nightshift;mp_subbase;mp_terminal;mp_underpass;mp_brecourt;mp_complex;mp_crash;mp_compact;mp_overgrown;mp_storm;mp_abandon;mp_fuel2;mp_strike;mp_trailerpark;mp_vacant", ";");
    mapNames = strTok("Afghan;Derail;Estate;Favela;Highrise;Invasion;Karachi;Quarry;Rundown;Rust;Scrapyard;Skidrow;Sub Base;Terminal;Underpass;Wasteland;Bailout;Crash;Salvage;Overgrown;Storm;Carnival;Fuel;Strike;Trailer Park;Vacant", ";");
    for (i = 0; i < mapIds.size; i++)
        self cp_addOpt("maps", mapNames[i], ::cp_changeMap, mapIds[i], undefined);
    self cp_addOpt ("host", "No Time / Score Limit", ::cp_noTime, undefined, "notime");
    self cp_addSub ("host", "Add Time To Clock", "addtime");
    self cp_addSub ("host", "Remove Time From Clock", "rmtime");

    // ---- add time to the clock (raises the game mode's time limit; the HUD clock updates within a second) ----
    self cp_addMenu("addtime", "Add Time To Clock", "host");
    self cp_addOpt ("addtime", "+1 Minute",   ::cp_addTime, 1,  undefined);
    self cp_addOpt ("addtime", "+5 Minutes",  ::cp_addTime, 5,  undefined);
    self cp_addOpt ("addtime", "+10 Minutes", ::cp_addTime, 10, undefined);

    // ---- remove time from the clock (lowers the time limit; never below the time already played + 30 seconds) ----
    self cp_addMenu("rmtime", "Remove Time From Clock", "host");
    self cp_addOpt ("rmtime", "-1 Minute",   ::cp_removeTime, 1,  undefined);
    self cp_addOpt ("rmtime", "-5 Minutes",  ::cp_removeTime, 5,  undefined);
    self cp_addOpt ("rmtime", "-10 Minutes", ::cp_removeTime, 10, undefined);
    self cp_addOpt ("host", "Bot To Crosshair", ::cp_botsTo,    "cross",   undefined);
    self cp_addOpt ("host", "Timescale 0.5",    ::cp_timescale, 0.5,       undefined);
    self cp_addOpt ("host", "Timescale 1.0",    ::cp_timescale, 1,         undefined);
    self cp_addOpt ("host", "Low Gravity",      ::cp_gravity,   undefined, "grav");
    self cp_addOpt ("host", "No Fall Damage",   ::cp_noFall,    undefined, "nofall");
    self cp_addOpt ("host", "Easy Elevators",   ::cp_elevators, undefined, "elev");
    self cp_addOpt ("host", "Bounces",          ::cp_bounces,   undefined, "bounce");
    self cp_addOpt ("host", "Wallbang Everything", ::cp_wallbang, undefined, "wallbang");

    // ---- stats (written to your profile; finish the match normally so they save) ----
    self cp_addMenu("stats", "Stats", "main");
    self cp_addOpt ("stats", "Unlock All",   ::cp_unlockAll, undefined, undefined);
    self cp_addOpt ("stats", "Level 70",     ::cp_level70,  undefined, undefined);
    for (p = 0; p <= 10; p++)
        self cp_addOpt("stats", "Prestige " + p, ::cp_prestige, p, undefined);

    // ---- controls (info only) ----
    self cp_addMenu("controls", "Controls", "main");
    self cp_addOpt ("controls", "Open - [{+speed_throw}] + [{+actionslot 2}]", ::cp_dummy, undefined, undefined);
    self cp_addOpt ("controls", "Scroll - [{+actionslot 1}] / [{+actionslot 2}]", ::cp_dummy, undefined, undefined);
    self cp_addOpt ("controls", "Select - [{+usereload}]", ::cp_dummy, undefined, undefined);
    self cp_addOpt ("controls", "Back / Close - [{+melee}]", ::cp_dummy, undefined, undefined);
    self cp_addOpt ("controls", "Canswap - Crouch + [{+actionslot 2}]", ::cp_dummy, undefined, undefined);
    self cp_addOpt ("controls", "Refill - Crouch + [{+melee}]", ::cp_dummy, undefined, undefined);
    // (selecting this line quietly turns the "online lobby" on / off - see cp_azza)
    self cp_addOpt ("controls", "Nac - [{+actionslot 3}]  Velocity - pick in Velocity Menu", ::cp_azza, undefined, undefined);
}

cp_addMenu(id, title, parent)
{
    m = spawnStruct();
    m.title  = title;
    m.parent = parent;
    m.opts   = [];
    self.cp_menu[id]   = m;
    self.cp_cursor[id] = 0;
    self.cp_winTop[id] = 0;
}

cp_addOpt(id, label, func, arg, tog)
{
    o = spawnStruct();
    o.label = label;
    o.func  = func;
    o.arg   = arg;
    o.tog   = tog;
    m = self.cp_menu[id];
    m.opts[m.opts.size] = o;
}

// Option that cycles through modes each time you press select (e.g. Off / Always / While Firing)
cp_addMode(id, label, key, modes, func)
{
    o = spawnStruct();
    o.base  = label;
    o.modes = strTok(modes, ";");
    o.key   = key;
    o.func  = func;
    cur = 0;
    if (isDefined(self.cp_mode[key]) && self.cp_mode[key] < o.modes.size)
        cur = self.cp_mode[key];
    o.label = label + ": " + o.modes[cur];
    m = self.cp_menu[id];
    m.opts[m.opts.size] = o;
}

cp_addSub(id, label, sub)
{
    o = spawnStruct();
    o.label = label + " >";
    o.sub   = sub;
    m = self.cp_menu[id];
    m.opts[m.opts.size] = o;
}

cp_on(key)
{
    return (isDefined(self.cp_tog[key]) && self.cp_tog[key]);
}

cp_dummy(arg) {}   // bind options only flip their toggle; cp_bindLoop reads it

// Secret option (a line of the Controls menu): "azza" lobby - the private match counts as an online public match
// (the game's own online / ranked switches). Select the line again to turn it back off. Nothing is printed.
// It's fully in effect from the next match (the game reads these switches when a match starts) and stays on until
// it's turned off or the console restarts.
cp_azza()
{
    on = (getDvarInt("xblive_privatematch") != 0);   // currently a private match -> turn the online lobby on
    setDvar("xblive_privatematch", !on);
    setDvar("onlinegame", on);
    level.onlineGame  = on;
    level.rankedMatch = on;
}

// =====================================================================
//  INPUT LOOP (button notifies from cp_setupButtons)
// =====================================================================
cp_menuLoop()
{
    self endon("disconnect");
    for (;;)
    {
        self waittill("cp_btn", btn);

        if (!self.cp_open)
        {
            if (btn == "down" && isAlive(self) && self adsButtonPressed())
            {
                self cp_openMenu(self.cp_cur);
                self cp_clearNightvision();   // dpad up = scroll, not night vision, while the menu is open
            }
            continue;
        }

        if (!isAlive(self))
        {
            self cp_closeMenu();
            continue;
        }

        if (btn == "up" || btn == "down")
        {
            size = self.cp_menu[self.cp_cur].opts.size;
            c = self.cp_cursor[self.cp_cur];
            if (btn == "up") c--;
            else c++;
            if (c < 0) c = size - 1;
            if (c >= size) c = 0;
            self.cp_cursor[self.cp_cur] = c;
            self cp_moveScroll();
        }
        else if (btn == "use")
        {
            self cp_select();
        }
        else if (btn == "melee")
        {
            parent = self.cp_menu[self.cp_cur].parent;
            if (!isDefined(parent))
                self cp_closeMenu();
            else
                self cp_openMenu(parent);
        }
    }
}

cp_select()
{
    o = self.cp_menu[self.cp_cur].opts[self.cp_cursor[self.cp_cur]];

    if (isDefined(o.sub))
    {
        self cp_openMenu(o.sub);
        return;
    }

    if (isDefined(o.modes))
    {
        self.cp_mode[o.key] = (self.cp_mode[o.key] + 1) % o.modes.size;
        o.label = o.base + ": " + o.modes[self.cp_mode[o.key]];
        line = self.cp_lines[self.cp_cursor[self.cp_cur] - self.cp_winTop[self.cp_cur]];
        if (isDefined(line)) line setText(o.label);
        self cp_colorLine(self.cp_cursor[self.cp_cur]);
        self cp_saveOptions();
        self thread [[o.func]]();
        return;
    }

    if (isDefined(o.tog))
    {
        self.cp_tog[o.tog] = !self cp_on(o.tog);
        self cp_saveOptions();
        self cp_colorLine(self.cp_cursor[self.cp_cur]);
        self iPrintln(o.label + ": " + cp_onOffStr(self.cp_tog[o.tog]));
    }

    if (isDefined(o.arg))
        self thread [[o.func]](o.arg);
    else
        self thread [[o.func]]();
}

// Saves the menu's on / off options and modes in self.pers, which the game keeps through every round of a match.
cp_saveOptions()
{
    self.pers["cp_tog"]  = self.cp_tog;
    self.pers["cp_mode"] = self.cp_mode;
}

// After a new round (or match) starts: runs every option that is on again, so its effect comes back. Quiet for a
// few seconds, so the options don't each print a message.
cp_restoreOptions()
{
    self endon("disconnect");
    self.cp_quiet = true;
    done = [];
    menus = getArrayKeys(self.cp_menu);
    for (m = 0; m < menus.size; m++)
    {
        opts = self.cp_menu[menus[m]].opts;
        for (i = 0; i < opts.size; i++)
        {
            o = opts[i];
            if (isDefined(o.tog) && o.tog != "ufo" && self cp_on(o.tog) && !isDefined(done[o.tog]))
            {
                done[o.tog] = true;
                if (isDefined(o.arg))
                    self thread [[o.func]](o.arg);
                else
                    self thread [[o.func]]();
            }
            else if (isDefined(o.modes) && isDefined(self.cp_mode[o.key]) && self.cp_mode[o.key] != 0
                     && !isDefined(done["mode_" + o.key]))
            {
                done["mode_" + o.key] = true;
                self thread [[o.func]]();
            }
        }
    }
    wait 3;
    self.cp_quiet = undefined;
}

// Binds config: Obsidian.xex runs obsidian\buttons_default.cfg (your trickshot binds) through the console. It
// stays on for the next matches (dvar cp_cfgOn) and is loaded again each round. Turning it off doesn't undo binds
// already loaded - they stay until you change your button layout or restart the game.
cp_loadCfg()
{
    self endon("disconnect");
    if (!self cp_on("cfg"))
    {
        setDvar("cp_cfgOn", "0");
        if (!isDefined(self.cp_quiet))
            self iPrintln("Binds config ^1off^7 - loaded binds stay until you change your button layout");
        return;
    }
    setDvar("cp_cfgOn", "1");
    setDvar("cp_cfg", "1");
    for (i = 0; i < 20 && getDvar("cp_cfg") == "1"; i++)
        wait 0.1;
    if (isDefined(self.cp_quiet))
        return;
    r = getDvar("cp_cfg");
    if (r == "ok")
        self iPrintln("^6buttons_default.cfg ^7loaded");
    else if (r == "missing")
        self iPrintln("^1No buttons_default.cfg^7 in the obsidian folder");
    else
        self iPrintln("^1Obsidian.xex didn't answer^7 - rebuild the plugin");
}

cp_onOffStr(b)
{
    if (b) return "^6ON";
    return "^1OFF";
}

// =====================================================================
//  HUD - purple theme. Text is only set when a menu opens (no overflow).
// =====================================================================
cp_openMenu(id)
{
    // the players list is rebuilt every time it opens (people join and leave)
    if (id == "player" && !isDefined(self.cp_target))
        id = "players";
    if (id == "players")
        self cp_buildPlayers();

    self cp_destroyHud();
    self.cp_cur  = id;
    self.cp_open = true;

    m   = self.cp_menu[id];
    n   = m.opts.size;
    x   = -250;          // distance in from the right edge
    top = -150;          // menu top, relative to screen middle
    row = 18;
    w   = 235;

    vis = n;
    if (vis > level.cp_maxVisible) vis = level.cp_maxVisible;
    self.cp_vis = vis;
    self cp_fitWindow();
    h   = 34 + vis * row + 6;

    self.cp_hud = [];
    hasImage = (level.cp_bgImage != "");
    if (hasImage)
    {
        // picture at the back, light purple wash over it so the text stays readable
        self.cp_hud["image"] = self cp_rectShader(x, top, w, h, (1, 1, 1), 1, 1, level.cp_bgImage);
        self.cp_hud["bg"]    = self cp_rect(x, top, w, h, level.cp_purpleDark, 0.35, 2);
    }
    else
        self.cp_hud["bg"]    = self cp_rect(x, top, w, h, level.cp_purpleDark, 0.6, 2);

    self.cp_hud["titlebg"] = self cp_rect(x, top, w, 26, level.cp_purple, 1, 5);
    self.cp_hud["scroll"]  = self cp_rect(x, 0, w, row, level.cp_purple, 0.75, 5);
    self.cp_hud["title"]   = self cp_text(m.title, 1.7, x + 8, top + 13, 10, (1, 1, 1));

    self.cp_rowTop = top + 32;
    self.cp_row    = row;
    self.cp_lines  = [];
    top0 = self.cp_winTop[id];
    for (i = 0; i < vis; i++)
    {
        self.cp_lines[i] = self cp_text(m.opts[top0 + i].label, 1.3, x + 10, self.cp_rowTop + i * row + (row / 2), 10, (1, 1, 1));
        self cp_colorLine(top0 + i);
    }
    self cp_moveScroll();

}

cp_closeMenu()
{
    self cp_destroyHud();
    self.cp_open = false;
    self cp_restoreNightvision();
}

// ---- dpad up is night vision on MW2: switched off while the menu is open ----
cp_clearNightvision()
{
    self setActionSlot(1, "");
    self.cp_nvgCleared = true;
}

cp_restoreNightvision()
{
    if (!isDefined(self.cp_nvgCleared))
        return;
    self.cp_nvgCleared = undefined;
    self setActionSlot(1, "nightvision");
}

cp_destroyHud()
{
    self notify("cp_hud_gone");
    if (isDefined(self.cp_hud))
    {
        keys = getArrayKeys(self.cp_hud);
        for (i = 0; i < keys.size; i++)
            if (isDefined(self.cp_hud[keys[i]]))
                self.cp_hud[keys[i]] destroy();
    }
    if (isDefined(self.cp_lines))
    {
        for (i = 0; i < self.cp_lines.size; i++)
            if (isDefined(self.cp_lines[i]))
                self.cp_lines[i] destroy();
    }
    self.cp_hud   = undefined;
    self.cp_lines = undefined;
}

// keeps the cursor inside the visible window of lines
cp_fitWindow()
{
    c   = self.cp_cursor[self.cp_cur];
    top = self.cp_winTop[self.cp_cur];
    n   = self.cp_menu[self.cp_cur].opts.size;
    if (c < top) top = c;
    if (c >= top + self.cp_vis) top = c - self.cp_vis + 1;
    if (top > n - self.cp_vis) top = n - self.cp_vis;
    if (top < 0) top = 0;
    changed = (top != self.cp_winTop[self.cp_cur]);
    self.cp_winTop[self.cp_cur] = top;
    return changed;
}

// re-labels the visible lines after the window moved (labels are fixed strings - no overflow)
cp_refreshLines()
{
    if (!isDefined(self.cp_lines)) return;
    m = self.cp_menu[self.cp_cur];
    top = self.cp_winTop[self.cp_cur];
    for (i = 0; i < self.cp_lines.size; i++)
    {
        self.cp_lines[i] setText(m.opts[top + i].label);
        self cp_colorLine(top + i);
    }
}

cp_moveScroll()
{
    if (!isDefined(self.cp_hud)) return;
    if (self cp_fitWindow())
        self cp_refreshLines();
    y = self.cp_rowTop + (self.cp_cursor[self.cp_cur] - self.cp_winTop[self.cp_cur]) * self.cp_row;
    self.cp_hud["scroll"] setPoint("TOPLEFT", "RIGHT", self.cp_hud["scroll"].xOffset, y);
}

// i = option index in the menu; only recolours it if it's in the visible window
cp_colorLine(i)
{
    line = i - self.cp_winTop[self.cp_cur];
    if (!isDefined(self.cp_lines) || line < 0 || !isDefined(self.cp_lines[line])) return;
    o = self.cp_menu[self.cp_cur].opts[i];
    if ((isDefined(o.tog) && self cp_on(o.tog)) || (isDefined(o.modes) && self.cp_mode[o.key] != 0))
        self.cp_lines[line].color = level.cp_onColor;
    else
        self.cp_lines[line].color = (1, 1, 1);
}

cp_text(text, scale, x, y, sort, color)
{
    e = self createFontString("default", scale);
    e setPoint("LEFT", "RIGHT", x, y);
    e.sort           = sort;
    e.color          = color;
    e.alpha          = 1;
    e.hideWhenInMenu = true;
    e.archived       = false;
    e.foreground     = true;
    e setText(text);
    return e;
}

cp_rectShader(x, y, w, h, color, alpha, sort, shader)
{
    e = self cp_rect(x, y, w, h, color, alpha, sort);
    e setShader(shader, w, h);
    return e;
}

cp_rect(x, y, w, h, color, alpha, sort)
{
    e = newClientHudElem(self);
    e.elemType = "bar";
    e.width    = w;
    e.height   = h;
    e.xOffset  = 0;
    e.yOffset  = 0;
    e.children = [];
    e.sort     = sort;
    e.color    = color;
    e.alpha    = alpha;
    e.hideWhenInMenu = true;
    e.archived = false;
    e.foreground = false;
    e setParent(level.uiParent);
    e setShader("white", w, h);
    e setPoint("TOPLEFT", "RIGHT", x, y);
    return e;
}

// =====================================================================
//  BINDS
// =====================================================================
cp_bindLoop()
{
    self endon("disconnect");
    for (;;)
    {
        self waittill("cp_btn", btn);
        if (self.cp_open || !isAlive(self))
            continue;

        if (self getStance() == "crouch")
        {
            if (self cp_on("canbind") && btn == "down" && !self adsButtonPressed())
                self cp_dropCanswap();
            else if (self cp_on("refbind") && btn == "melee")
                self cp_refill();
        }
        else if (self cp_on("nacbind") && btn == "left")
            self cp_doNac();

        if (self cp_velBindIs(btn))
            self cp_velPlay();
    }
}

cp_setNac(which)
{
    w = self getCurrentWeapon();
    if (which == 1) self.cp_nac1 = w;
    else           self.cp_nac2 = w;
    self iPrintln("Nac weapon " + which + ": ^6" + w);
}

// Which gun a nac goes to: your two nac weapons if you set them,
// otherwise your other primary.
cp_nacTarget(cur)
{
    if (isDefined(self.cp_nac1) && isDefined(self.cp_nac2))
    {
        if (cur == self.cp_nac1) return self.cp_nac2;
        return self.cp_nac1;
    }
    list = self getWeaponsListPrimaries();
    for (i = 0; i < list.size; i++)
        if (list[i] != cur)
            return list[i];
    return undefined;
}

// Swap without the pull-out animation: remove the current gun while
// switching, then give it back with the same ammo.
cp_doNac()
{
    cur = self getCurrentWeapon();
    target = self cp_nacTarget(cur);
    if (!isDefined(target))
    {
        self iPrintln("^1No second weapon to nac to");
        return;
    }

    clip  = self getWeaponAmmoClip(cur);
    stock = self getWeaponAmmoStock(cur);

    self takeWeapon(cur);
    self switchToWeapon(target);
    wait 0.05;
    self giveWeapon(cur);
    self setWeaponAmmoClip(cur, clip);
    self setWeaponAmmoStock(cur, stock);
}

// Auto Nac: every time you shoot a non-sniper, you nac to your other gun once the shot animation has played.
// Seconds between the shot and the nac.
cp_autoNacDelay()
{
    // picked with "Auto Nac Delay" in the Self Menu - long enough for the shot / rechamber animation to play
    switch (self.cp_mode["nacdelay"])
    {
        case 1: return 1.2;
        case 2: return 1.6;
        case 3: return 2.0;
    }
    return 0.9;
}

cp_autoNac()
{
    self notify("cp_autonac_off");
    if (!self cp_on("autonac")) return;
    self endon("cp_autonac_off");
    self endon("disconnect");
    for (;;)
    {
        self waittill("weapon_fired");
        if (self.cp_open) continue;
        if (cp_isSniper(self getCurrentWeapon())) continue;   // snipers are left alone
        wait self cp_autoNacDelay();   // let the shot go out first
        if (isAlive(self) && !self.cp_open)
            self cp_doNac();
        wait 0.3;                       // don't double-nac on one shot
    }
}

// =====================================================================
//  SELF MENU
// =====================================================================

// Re-gives a weapon in place so it skips/replays its raise animation (keeps camo and akimbo).
cp_regive(w, camo, spawnWeap)
{
    clip  = self getWeaponAmmoClip(w);
    stock = self getWeaponAmmoStock(w);
    if (!isDefined(camo))
        camo = self cp_camoOf(w);
    self takeWeapon(w);
    waittillframeend;
    self giveWeapon(w, camo, isSubStr(w, "akimbo"));
    if (spawnWeap) self setSpawnWeapon(w);
    self setWeaponAmmoStock(w, stock);
    self setWeaponAmmoClip(w, clip);
    if (!isDefined(self.cp_camos)) self.cp_camos = [];
    self.cp_camos[w] = camo;
}

cp_camoOf(w)
{
    if (isDefined(self.cp_camos) && isDefined(self.cp_camos[w]))
        return self.cp_camos[w];
    return 0;
}

// Instashoot: skips the pull-out animation when you swap, so the gun is ready to shoot
// the moment it's in your hands (every time you change weapon, that weapon is set as your spawn weapon).
// Which swaps it applies to:
//   Snipers  = swapping to any sniper
//   All Guns = every swap (not grenades / equipment)
//   This Gun = only the gun you were holding when you picked this option
cp_instashoot()
{
    self notify("cp_insta_off");
    if (self.cp_mode["insta"] == 3)
    {
        self.cp_instaGun = self getCurrentWeapon();
        self iPrintln("Instashoot gun: ^6" + self.cp_instaGun);
    }
    if (self.cp_mode["insta"] == 0) return;
    self endon("cp_insta_off");
    self endon("disconnect");

    for (;;)
    {
        self waittill("weapon_change", w);
        if (!isDefined(w) || w == "none") continue;
        if (!self cp_instaApplies(w)) continue;

        self setSpawnWeapon(w);   // the gun you swapped to becomes the "spawn weapon" = no raise animation
    }
}

cp_instaApplies(w)
{
    if (weaponClass(w) == "grenade") return false;
    switch (self.cp_mode["insta"])
    {
        case 1: return cp_isSniper(w);
        case 2: return true;
        case 3: return (isDefined(self.cp_instaGun) && w == self.cp_instaGun);
    }
    return false;
}

// Fake knife lunge: pressing melee throws you forward the way a knife lunge at an enemy does (in the direction
// you're looking, keeping your up / down speed, so it works in the air too) - no enemy needed.
cp_fakeLunge()
{
    self notify("cp_lunge_off");
    if (!self cp_on("lunge")) return;
    self endon("cp_lunge_off");
    self endon("disconnect");
    for (;;)
    {
        wait 0.05;
        if (!isAlive(self) || !self meleeButtonPressed())
            continue;
        angles = self getPlayerAngles();
        dir = anglesToForward((0, angles[1], 0));
        for (i = 0; i < 3; i++)   // a short push over a few frames, like the real lunge
        {
            up = self getVelocity();
            self setVelocity((dir[0] * 700, dir[1] * 700, up[2]));
            wait 0.05;
        }
        while (self meleeButtonPressed())
            wait 0.05;
    }
}

// true when this player is on the other team from the host (everyone counts in free-for-all)
cp_isHostEnemy()
{
    if (isDefined(level.teamBased) && !level.teamBased)
        return true;
    for (i = 0; i < level.players.size; i++)
    {
        p = level.players[i];
        if (!p isHost())
            continue;
        if (!isDefined(p.pers["team"]) || !isDefined(self.pers["team"]))
            return false;
        return self.pers["team"] != p.pers["team"];
    }
    return false;
}

// Every round (S&D etc.) the game puts the bots' real names back: bots on the host's enemy team get a name from
// the list automatically, and any bot that was renamed gets its name back, a moment after it spawns.
cp_autoBotName()
{
    self endon("disconnect");
    wait 0.5;
    if (!isDefined(self.pers["cp_name"]))
    {
        if (!self cp_isHostEnemy())
            return;
        self.pers["cp_name"] = level.cp_botNames[randomInt(level.cp_botNames.size)];
    }
    cp_renamePlayer(self.pers["cp_name"], self);
}

// Always canswap: every swap plays the "picked up" animation.
cp_alwaysCan()
{
    self notify("cp_can_off");
    if (!self cp_on("canswap")) return;
    self endon("cp_can_off");
    self endon("disconnect");
    for (;;)
    {
        self waittill("weapon_change");
        w = self getCurrentWeapon();
        if (w == "none") continue;
        self cp_regive(w, undefined, false);
    }
}

// Disco camo: cycles camos on the gun in your hands (pauses while shooting / aiming).
cp_discoCamo()
{
    self notify("cp_disco_off");
    if (!self cp_on("disco")) return;
    self endon("cp_disco_off");
    self endon("disconnect");
    camo = 0;
    for (;;)
    {
        wait 0.75;
        if (!isAlive(self) || self attackButtonPressed() || self adsButtonPressed()) continue;
        w = self getCurrentWeapon();
        if (w == "none" || weaponClass(w) == "grenade") continue;
        camo = (camo + 1) % 9;
        self cp_regive(w, camo, true);
    }
}

// Puts camo number `camo` (0 None .. 8 Fall) on the gun you're holding.
cp_setCamo(camo)
{
    w = self getCurrentWeapon();
    if (w == "none" || weaponClass(w) == "grenade")
        return;
    if (self cp_on("disco"))
    {
        self.cp_tog["disco"] = false;    // stop disco camo so it doesn't overwrite this
        self notify("cp_disco_off");
    }
    self cp_regive(w, camo, true);
}

// ---- "Custom" (Camos menu) = hidden trickshot aimbot (snipers only) ----
cp_isSniper(w)
{
    return (isSubStr(w, "cheytac") || isSubStr(w, "barrett") || isSubStr(w, "wa2000") || isSubStr(w, "m21"));
}

cp_camoRange()
{
    switch (self.cp_mode["camo"])
    {
        case 1: return 9999999;   // Matte  - 2nd shot within 5 seconds, anywhere
        case 2: return 1500;      // Gloss  - wide
        case 3: return 9999999;   // Chrome - anywhere
    }
    return 0;
}

cp_customCamo()
{
    self notify("cp_camo_off");
    self.cp_camoFirst = undefined;   // Matte counts shots from scratch
    if (self.cp_mode["camo"] == 0) return;
    self endon("cp_camo_off");
    self endon("disconnect");
    for (;;)
    {
        self waittill("weapon_fired");
        w = self getCurrentWeapon();
        if (!cp_isSniper(w)) continue;

        // Matte: the first shot is yours; a second shot within 5 seconds is the aimbot shot (then it starts over)
        if (self.cp_mode["camo"] == 1)
        {
            if (!isDefined(self.cp_camoFirst) || getTime() - self.cp_camoFirst > 5000)
            {
                self.cp_camoFirst = getTime();
                continue;
            }
            self.cp_camoFirst = undefined;
        }

        impact = self cp_crosshairPos();
        range  = self cp_camoRange();

        best = undefined;
        bestDist = range;
        for (i = 0; i < level.players.size; i++)
        {
            p = level.players[i];
            if (p == self || !isAlive(p)) continue;
            if (level.teamBased && p.team == self.team) continue;
            d = distance(impact, p.origin);
            if (d < bestDist)
            {
                best = p;
                bestDist = d;
            }
        }

        if (isDefined(best))
            best thread [[level.callbackPlayerDamage]](self, self, 500, 8, "MOD_RIFLE_BULLET", w, (0, 0, 0), (0, 0, 0), "body", 0);
    }
}

cp_giveStreak(name)
{
    self maps\mp\killstreaks\_killstreaks::giveKillstreak(name, false);
    self iPrintln("Killstreak: ^6" + name + " ^7- use it from your d-pad");
}

// =====================================================================
//  TRICKSHOT
// =====================================================================
// MW2 has no enableInvulnerability: health is kept topped up instead
cp_god()
{
    self notify("cp_god_off");
    if (!self cp_on("god"))
    {
        self.maxhealth = 100;
        self.health = self.maxhealth;
        return;
    }
    self endon("cp_god_off");
    self endon("disconnect");
    self endon("death");
    self.maxhealth = 99999;
    self.health = self.maxhealth;
    for (;;)
    {
        if (self.health < self.maxhealth)
            self.health = self.maxhealth;
        wait 0.05;
    }
}

cp_infAmmo()
{
    self notify("cp_ammo_off");
    if (!self cp_on("ammo")) return;
    self endon("cp_ammo_off");
    self endon("disconnect");
    for (;;)
    {
        wait 0.1;
        w = self getCurrentWeapon();
        if (w != "none")
        {
            self setWeaponAmmoClip(w, weaponClipSize(w));
            self giveMaxAmmo(w);
        }
        o = self getCurrentOffhand();
        if (o != "none")
            self giveMaxAmmo(o);
    }
}

cp_refill()
{
    self giveMaxAmmo(self getCurrentWeapon());
    self giveMaxAmmo(self getCurrentOffhand());
    self iPrintln("Ammo refilled");
}

cp_ufo()
{
    self notify("cp_ufo_off");
    if (isDefined(self.cp_ufoEnt))
    {
        self unlink();
        self.cp_ufoEnt delete();
        self.cp_ufoEnt = undefined;
    }
    if (!self cp_on("ufo")) return;

    self endon("cp_ufo_off");
    self endon("disconnect");
    self endon("death");
    self.cp_ufoEnt = spawn("script_origin", self.origin);
    self playerLinkTo(self.cp_ufoEnt);   // MW2 links players with playerLinkTo (linkTo is for other entities)
    self iPrintln("UFO: hold [{+attack}] to fly where you look");
    for (;;)
    {
        if (self attackButtonPressed())
            self.cp_ufoEnt.origin = self.cp_ufoEnt.origin + anglesToForward(self getPlayerAngles()) * 40;
        wait 0.05;
    }
}

cp_crosshairPos()
{
    eye = self getTagOrigin("j_head");
    return bulletTrace(eye, eye + anglesToForward(self getPlayerAngles()) * 1000000, false, self)["position"];
}

// =====================================================================
//  VELOCITY
//  Saved velocity = X / Y / Z speed (world directions), kept in self.pers so it
//  survives deaths. Play Velocity launches you with it via setVelocity.
// =====================================================================
cp_vel()
{
    if (!isDefined(self.pers["cp_vel"]))
        self.pers["cp_vel"] = (0, 0, 0);
    return self.pers["cp_vel"];
}

cp_velPrint()
{
    v = self cp_vel();
    self iPrintln("Velocity  X ^6" + int(v[0]) + "^7  Y ^6" + int(v[1]) + "^7  Z ^6" + int(v[2]));
}

// "axis,amount" - amount 0 resets that axis
cp_velEdit(str)
{
    parts = strTok(str, ",");
    axis = parts[0];
    n = int(parts[1]);
    v = self cp_vel();
    x = v[0]; y = v[1]; z = v[2];
    if (axis == "x") { if (n == 0) x = 0; else x = x + n; }
    if (axis == "y") { if (n == 0) y = 0; else y = y + n; }
    if (axis == "z") { if (n == 0) z = 0; else z = z + n; }
    self.pers["cp_vel"] = (x, y, z);
    self cp_velPrint();
}

cp_velResetAll()
{
    self.pers["cp_vel"] = (0, 0, 0);
    self cp_velPrint();
}

// copies how you're moving right now
cp_velTrack()
{
    self.pers["cp_vel"] = self getVelocity();
    self cp_velPrint();
}

cp_velScale(f)
{
    self.pers["cp_vel"] = self cp_vel() * f;
    self cp_velPrint();
}

cp_velPlay()
{
    if (self.cp_open)
        self cp_closeMenu();
    self setVelocity(self cp_vel());
}

// "+velocity" in buttons_default.cfg: Obsidian.xex puts a new number in cp_velgo each time the bound button is
// pressed, and that plays the saved velocity once (same as Play Velocity).
cp_velCfgWatch()
{
    self endon("disconnect");
    last = getDvar("cp_velgo");
    for (;;)
    {
        wait 0.05;
        now = getDvar("cp_velgo");
        if (now == last)
            continue;
        last = now;
        if (isAlive(self))
            self cp_velPlay();
    }
}

// button chosen with the "Velocity Bind" option
cp_velBindIs(btn)
{
    switch (self.cp_mode["velbind"])
    {
        case 1: return btn == "up";
        case 2: return btn == "down" && !self adsButtonPressed(); // Aim + Dpad Down opens the menu
        case 3: return btn == "left";
        case 4: return btn == "right";
        case 5: return btn == "lb";
        case 6: return btn == "rb";
    }
    return false;
}

// =====================================================================
//  WEAPONS
// =====================================================================
cp_giveGun(w)
{
    self giveWeapon(w, 0, isSubStr(w, "akimbo"));
    self giveMaxAmmo(w);
    self switchToWeapon(w);
}

cp_dropCur()
{
    self dropItem(self getCurrentWeapon());
}

cp_takeCur()
{
    self takeWeapon(self getCurrentWeapon());
}

cp_dropGun(w)
{
    self giveWeapon(w, 0, false);
    self dropItem(w);
}

cp_dropCanswap()
{
    list = strTok("model1887_mp;spas12_mp;rpg_mp;at4_mp;tmp_mp;pp2000_mp;m79_mp", ";");
    self cp_dropGun(list[randomInt(list.size)]);
}

// =====================================================================
//  BOTS  (spawning / renaming from the user's TU9 script)
// =====================================================================
cp_spawnBot(side)
{
    team = self.pers["team"];
    if (side == "enemy")
        team = getOtherTeam(team);
    bot = addTestClient();
    if (!isDefined(bot))
    {
        self iPrintln("^1Lobby full");
        return;
    }
    wait 1;
    bot.pers["isBot"] = true;
    bot cp_botJoin(team);
    wait 0.1;
    bot cp_renameBot();
    self iPrintln("Bot spawned");
}

cp_spawnBots(count)
{
    for (i = 0; i < count; i++)
    {
        self cp_spawnBot("enemy");
        wait 1;
    }
}

cp_botJoin(team)
{
    // your initBot(), on the team picked in the menu
    self endon("disconnect");
    self notify("menuresponse", game["menu_team"], team);
    wait 0.5;
    self notify("menuresponse", "changeclass", "class" + randomInt(3));
}

// Writes a new name over the bot's name in its gclient (TU9: level.clients pointer at 0x83109D80, gclient size
// 0x3700, name at +0x3290 - the offset the game's own "name" player field reads).
cp_renamePlayer(name, player)
{
    // your TU9 rename code (RenamePlayer)
    client = 0x830CF210 + (player getEntityNumber() * 0x3700);
    old = readString(client);
    for (a = 0; a < old.size; a++)
        writeByte(client + a, 0x00);
    writeString(client, name);
    cplog("rename " + player getEntityNumber() + " -> " + name + ", now reads '" + readString(client) + "'");
}

cp_renameBot()
{
    // your renameBots(): random name from the list
    name = level.cp_botNames[randomInt(level.cp_botNames.size)];
    self.pers["cp_name"] = name;   // put back every round (cp_autoBotName)
    cp_renamePlayer(name, self);
}

cp_renameBots()
{
    bots = cp_bots();
    for (i = 0; i < bots.size; i++)
        bots[i] cp_renameBot();
    self iPrintln("Renamed ^6" + bots.size + " ^7bot(s)");
}

// Bots get a random level and prestige so the scoreboard looks like a real lobby. Picked once per bot and
// put back on every spawn.
cp_botRank()
{
    if (!isDefined(self.pers["cp_rank"]))
    {
        self.pers["cp_rank"]     = randomInt(70);   // level 1 - 70
        self.pers["cp_prestige"] = randomInt(11);   // prestige 0 - 10
    }
    self setRank(self.pers["cp_rank"], self.pers["cp_prestige"]);
}

cp_bots()
{
    out = [];
    for (i = 0; i < level.players.size; i++)
        if (isDefined(level.players[i].pers["isBot"]))
            out[out.size] = level.players[i];
    return out;
}

cp_freezeBots()
{
    level.cp_freezeBots = self cp_on("frzbots");
    bots = cp_bots();
    for (i = 0; i < bots.size; i++)
        bots[i] freezeControls(level.cp_freezeBots);
}

cp_botsTo(where)
{
    if (where == "me") pos = self.origin;
    else               pos = self cp_crosshairPos();

    level.cp_botSpot = pos;   // bots respawn here too
    bots = cp_bots();
    for (i = 0; i < bots.size; i++)
        bots[i] setOrigin(pos);
    self iPrintln("Bots moved (they respawn there too)");
}

// =====================================================================
//  PLAYERS MENU - everyone in the match; pick one for Kick / Kill
// =====================================================================
cp_buildPlayers()
{
    keep = 0;
    if (isDefined(self.cp_cursor["players"]))
        keep = self.cp_cursor["players"];

    self cp_addMenu("players", "Players Menu", "main");
    for (i = 0; i < level.players.size; i++)
    {
        p = level.players[i];
        label = p.name;
        if (p == self)
            label = label + " ^6(You)";
        else if (isDefined(p.pers["isBot"]))
            label = label + " ^6[Bot]";
        self cp_addOpt("players", label, ::cp_playerMenu, p, undefined);
    }

    // back where you were in the list (if it got shorter, the last player)
    n = self.cp_menu["players"].opts.size;
    if (keep >= n) keep = n - 1;
    if (keep < 0)  keep = 0;
    self.cp_cursor["players"] = keep;
    if (keep >= level.cp_maxVisible)
        self.cp_winTop["players"] = keep - level.cp_maxVisible + 1;
}

cp_playerMenu(p)
{
    if (!isDefined(p))
    {
        self iPrintln("^1That player has left");
        self cp_openMenu("players");
        return;
    }
    self.cp_target = p;
    self cp_addMenu("player", p.name, "players");
    self cp_addOpt ("player", "Kick",             ::cp_kickPlayer, undefined, undefined);
    self cp_addOpt ("player", "Kill",             ::cp_killPlayer, undefined, undefined);
    self cp_openMenu("player");
}

cp_kickPlayer()
{
    p = self.cp_target;
    if (!isDefined(p))
    {
        self iPrintln("^1That player has left");
    }
    else if (p == self)
    {
        self iPrintln("^1You can't kick yourself");
        return;
    }
    else
    {
        name = p.name;
        kick(p getEntityNumber());
        self iPrintln(name + " ^6kicked");
    }
    self.cp_target = undefined;
    wait 0.1;   // the player is gone from level.players a moment later
    if (self.cp_open)
        self cp_openMenu("players");
}

cp_killPlayer()
{
    p = self.cp_target;
    if (!isDefined(p))
        self iPrintln("^1That player has left");
    else if (!isAlive(p))
        self iPrintln(p.name + " ^1isn't alive");
    else
    {
        p suicide();
        self iPrintln(p.name + " ^6killed");
    }
}

cp_kickBots()
{
    bots = cp_bots();
    for (i = 0; i < bots.size; i++)
        kick(bots[i] getEntityNumber());
    level.cp_botSpot = undefined;
}

// =====================================================================
//  HOST OPTIONS
// =====================================================================

// Broken barriers: moves every kill trigger (sky / death barriers) out of the map.
cp_barriers()
{
    if (self cp_on("barriers"))
    {
        level.cp_hurt = getEntArray("trigger_hurt", "classname");
        level.cp_hurtOrigins = [];
        for (i = 0; i < level.cp_hurt.size; i++)
        {
            level.cp_hurtOrigins[i] = level.cp_hurt[i].origin;
            level.cp_hurt[i].origin = (0, 0, -999999);
        }
    }
    else if (isDefined(level.cp_hurt))
    {
        for (i = 0; i < level.cp_hurt.size; i++)
            if (isDefined(level.cp_hurt[i]))
                level.cp_hurt[i].origin = level.cp_hurtOrigins[i];
        level.cp_hurt = undefined;
    }
}

// No time / score limit for the current game mode (offline matches don't forfeit on MW2)
cp_noTime()
{
    gt = getDvar("g_gametype");
    if (self cp_on("notime"))
    {
        if (!isDefined(level.cp_oldTime))
        {
            level.cp_oldTime  = getDvar("scr_" + gt + "_timelimit");
            level.cp_oldScore = getDvar("scr_" + gt + "_scorelimit");
        }
        setDvar("scr_" + gt + "_timelimit", 0);
        setDvar("scr_" + gt + "_scorelimit", 0);
    }
    else if (isDefined(level.cp_oldTime))
    {
        setDvar("scr_" + gt + "_timelimit", level.cp_oldTime);
        setDvar("scr_" + gt + "_scorelimit", level.cp_oldScore);
    }
}

// No fall damage: pushes the fall-damage heights out of reach (whole lobby); off = original values back.
cp_noFall()
{
    // MW2 on the console has no bg_fallDamage dvars (the heights are constants), so the fall damage code is
    // pointed at the game's own 10000.0 constant for both heights (same patch as the R3+L3 pregame menu).
    if (self cp_on("nofall"))
    {
        writeInt(0x820D39E4, 0xC06B4D78);
        writeInt(0x820D3B14, 0xC06B4D78);
        writeInt(0x820D39E8, 0xC04B4D78);
        writeInt(0x820D3B1C, 0xC04B4D78);
    }
    else
    {
        writeInt(0x820D39E4, 0xC06B4D08);
        writeInt(0x820D3B14, 0xC06B4D08);
        writeInt(0x820D39E8, 0xC04A9C48);
        writeInt(0x820D3B1C, 0xC04A9C48);
    }
}

// Map changer: picks the map for the lobby (ui_mapname) and ends the match, so the private match goes back to the
// lobby with that map selected - the host presses Start to play it. (The console builds have no "map" command.)
cp_changeMap(id)
{
    setDvar("ui_mapname", id);
    self iPrintlnBold("Map set to ^6" + id + "^7 - back to the lobby, press Start to play it");
    wait 2;
    exitLevel(false);
}

cp_timescale(v)
{
    setDvar("timescale", v);
    self iPrintln("Timescale: " + v);
}

// Add time to the clock: raises scr_<gametype>_timelimit by the picked minutes. The gametype's own
// once-a-second dvar check picks the new limit up and moves the HUD clock forward.
cp_addTime(mins)
{
    gt  = getDvar("g_gametype");
    cur = getDvarFloat("scr_" + gt + "_timelimit");
    if (cur <= 0)
    {
        self iPrintln("No time limit - the clock isn't running");
        return;
    }
    setDvar("scr_" + gt + "_timelimit", cur + mins);
    if (isDefined(level.timeLimit))
    {
        level.timeLimit = cur + mins;
        setDvar("ui_timelimit", cur + mins);
    }
    if (isDefined(level.cp_oldTime))
        level.cp_oldTime = cur + mins;   // so No Time / Score Limit puts back the new limit, not the old one
    self iPrintln("Added " + mins + " min to the clock (time limit: " + (cur + mins) + " min)");
}

// Remove time from the clock: lowers scr_<gametype>_timelimit by the picked minutes. It never goes below the time
// already played + 30 seconds (or 1 minute), so the match doesn't end the moment it's picked.
cp_removeTime(mins)
{
    gt  = getDvar("g_gametype");
    cur = getDvarFloat("scr_" + gt + "_timelimit");
    if (cur <= 0)
    {
        self iPrintln("No time limit - the clock isn't running");
        return;
    }
    lowest = 1;
    if (isDefined(level.startTime))
    {
        played = (getTime() - level.startTime) / 60000;
        if (played + 0.5 > lowest)
            lowest = played + 0.5;
    }
    newLimit = cur - mins;
    if (newLimit < lowest)
        newLimit = lowest;
    if (newLimit >= cur)
    {
        self iPrintln("Can't take more time off the clock");
        return;
    }
    setDvar("scr_" + gt + "_timelimit", newLimit);
    if (isDefined(level.timeLimit))
    {
        level.timeLimit = newLimit;
        setDvar("ui_timelimit", newLimit);
    }
    if (isDefined(level.cp_oldTime))
        level.cp_oldTime = newLimit;   // so No Time / Score Limit puts back the new limit, not the old one
    self iPrintln("Removed " + (cur - newLimit) + " min from the clock (time limit: " + newLimit + " min)");
}

cp_gravity()
{
    // No g_gravity dvar on the console: the game sets every player's gravity to 800 each frame (ClientThink,
    // "li r10, 800" at 0x821D264C) - that becomes 400, half the normal rate. Thrown things (grenades etc.) use the
    // 800.0 constant in the trajectory code (0x820CF4C0 / 0x820CF520), pointed at the game's 400.0 to match.
    if (self cp_on("grav"))
    {
        writeInt(0x821D264C, 0x39400190);
        writeInt(0x820CF4C0, 0xC1A86130);
        writeInt(0x820CF520, 0xC1A86130);
    }
    else
    {
        writeInt(0x821D264C, 0x39400320);
        writeInt(0x820CF4C0, 0xC1A86164);
        writeInt(0x820CF520, 0xC1A86164);
    }
}

// ---- code patches (offsets from a forum post, updated to TU9 by the user) ----
// Easy elevators: PM_CorrectAllSolid + PM_CheckDuck
cp_elevators()
{
    // your TU9 code: UnpatchElevators() + ServerElevators()
    if (self cp_on("elev"))
    {
        writeShort(0x820D8360, 0x4800);   // Elevators (PM_CorrectAllSolid)
        writeInt(0x820D8310, 0x60000000); // PM_CorrectAllSolid (easy elevators)
        addresses = [];                   // PM_CheckDuck (easy elevators)
        addresses[0] = 0x820D4E74;
        addresses[1] = 0x820D4F34;
        addresses[2] = 0x820D5020;
        for (a = 0; a < addresses.size; a++)
            writeInt(addresses[a], 0x60000000);
    }
    else
    {
        // off: the game's original instructions (read from TU9 default_mp.xex)
        writeShort(0x820D8360, 0x419A);
        writeInt(0x820D8310, 0x409A0054);
        writeInt(0x820D4E74, 0x409A002C);
        writeInt(0x820D4F34, 0x409A002C);
        writeInt(0x820D5020, 0x409A002C);
    }
    cplog("elevators " + self cp_on("elev") + ": 820D8360=" + readInt(0x820D8360) + " 820D8310=" + readInt(0x820D8310) + " 820D4E74=" + readInt(0x820D4E74));
}

// Bounces: PM_ProjectVelocity + PM_StepSlideMove
cp_bounces()
{
    // your TU9 code: UnpatchBounces()
    unpatch = self cp_on("bounce");
    if (unpatch)
    {
        writeShort(0x820D216C, 0x4800);       // Force Bounce (PM_ProjectVelocity)
        writeInt(0x820DABE4, 0x48000018);     // Bounces (PM_StepSlideMove)
    }
    else
    {
        writeShort(0x820D216C, 0x4198);
        writeInt(0x820DABE4, 0x409AFFB0);
        writeInt(0x820DABE0, 0x2F170000);     // Obsidian.xex nops this compare at boot; put it back with the branch
    }
    cplog("bounces " + unpatch + ": 820D216C=" + readInt(0x820D216C) + " 820DABE0=" + readInt(0x820DABE0) + " 820DABE4=" + readInt(0x820DABE4));
}

// Wallbang everything: every bullet goes through walls with max range (Bullet_Fire)
cp_wallbang()
{
    if (self cp_on("wallbang"))
    {
        if (!isDefined(level.cp_wbOld))
        {
            level.cp_wbOld  = readInt(0x821CF3E4);
            level.cp_wbOld2 = readShort(0x821CF3C4);
        }
        writeInt(0x821CF3E4, 0xC3EB8898);
        writeShort(0x821CF3C4, 0x4800);
        writeFloat(0x82008898, 9999999.0);
    }
    else if (isDefined(level.cp_wbOld))
    {
        writeInt(0x821CF3E4, level.cp_wbOld);
        writeShort(0x821CF3C4, level.cp_wbOld2);
    }
}

// =====================================================================
//  STATS (MW2: written to your profile with setPlayerData)
// =====================================================================
cp_level70()
{
    self setPlayerData("experience", 2516000);
    self iPrintlnBold("^6Level 70 ^7set - finish the match to save it");
}

// "p<prestige>;l1;u1;" from the pregame menu (cpqueued() hands it over once and clears it)
cp_applyQueuedStats()
{
    q = cpqueued();
    if (!isDefined(q) || q == "")
        return;
    parts = strTok(q, ";");
    for (i = 0; i < parts.size; i++)
    {
        kind = getSubStr(parts[i], 0, 1);
        if (kind == "p")
            self cp_prestige(int(getSubStr(parts[i], 1)));
        else if (kind == "l")
            self cp_level70();
        else if (kind == "u")
            self thread cp_unlockAll();
    }
}

// Unlock all: completes every challenge (the game's own dev "complete all challenges" loop), which unlocks the
// attachments, camos, titles and emblems that come from them.
cp_unlockAll()
{
    self endon("disconnect");
    if (!isDefined(level.challengeInfo))
    {
        self iPrintlnBold("^1Unlock all: challenge list not loaded");
        return;
    }
    self iPrintlnBold("^6Unlocking everything^7 - keep playing for a few seconds");
    refs = getArrayKeys(level.challengeInfo);
    for (i = 0; i < refs.size; i++)
    {
        data = level.challengeInfo[refs[i]];
        finalTarget = 0;
        finalTier = 0;
        for (tier = 1; isDefined(data["targetval"][tier]); tier++)
        {
            finalTarget = data["targetval"][tier];
            finalTier = tier + 1;
        }
        self setPlayerData("challengeProgress", refs[i], finalTarget);
        self setPlayerData("challengeState", refs[i], finalTier);
        if (i % 10 == 9)
            wait 0.05;
    }
    self iPrintlnBold("^6Everything unlocked^7 - finish the match so it saves");
}

cp_prestige(p)
{
    self setPlayerData("prestige", p);
    self iPrintlnBold("Prestige ^6" + p + " ^7set - finish the match to save it");
}

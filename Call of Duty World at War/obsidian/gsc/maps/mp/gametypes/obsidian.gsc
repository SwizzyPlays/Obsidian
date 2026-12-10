// =====================================================================
//  Obsidian  -  World at War (Xbox 360, TU7) trickshot menu
//  Raw GSC, loaded by Obsidian.xex from obsidian\mods. Host only.
//  D-pad / shoulder buttons are read with the plugin's buttonPressed() (WaW has no script d-pad).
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
//    Auto Nac (Self menu) : nacs to your other gun 0.45s after every shot
//  WaW has no camos, so the Camos menu is gone; "Custom" lives in the Weapons menu.
// =====================================================================

#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\gametypes\_hud_util;

cp_init()
{
    precacheShader("white");

    level.cp_title      = "^6Obsidian";
    level.cp_purple     = (0.56, 0.22, 0.92);   // title bar / scroll bar
    level.cp_purpleDark = (0.10, 0.03, 0.18);   // background
    level.cp_onColor    = (0.92, 0.62, 1.00);   // text of options that are ON

    // menu background: Obsidian.xex shows obsidian\images\obsidian_modmenu_bg.dds in this shader's place
    // (hud_tank_body_mp is otherwise only drawn while driving a tank)
    level.cp_bgImage = "hud_tank_body_mp";
    precacheShader(level.cp_bgImage);

    level.cp_freezeBots = false;
    level.cp_maxVisible = 7;   // option lines drawn at once (on-screen element limit) - the list scrolls

    level thread cp_onConnect();
}

cp_onConnect()
{
    for (;;)
    {
        level waittill("connecting", player);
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
            if (isDefined(self.pers["cp_name"]) || self cp_isHostEnemy())
                self thread cp_keepBotName();   // names back every round (enemy bots get one automatically)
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
            self cp_buildMenus();
            self thread cp_restoreOptions();   // turns back on what was on last round / match
            self thread cp_menuLoop();
            self thread cp_bindLoop();
            self thread cp_velCfgWatch();   // "+velocity" binds in buttons_default.cfg
            self iPrintln(level.cp_title + " ^7loaded");
            self iPrintln("[{+speed_throw}] + [{+actionslot 2}] to open");
        }

        self cp_applyQueuedStats();   // prestige / level / COD points queued from the pregame menu (R3+L3)

        if (self cp_on("god"))
            self thread cp_god();
        self.cp_tog["ufo"] = false;   // UFO always resets on death
    }
}

// =====================================================================
//  INSTANT CLASS CHANGE (always on, every player)
// =====================================================================
// Picking a class mid-life gives it straight away instead of "your class will change next spawn": when the class
// the game has stored for you changes while you're alive, the loadout is given right then.
cp_instantClass()
{
    self endon("disconnect");
    while (!isDefined(self.pers))
        wait 0.05;
    last = self.pers["class"];
    for (;;)
    {
        wait 0.05;
        cur = self.pers["class"];
        if (!isAlive(self) || self.sessionstate != "playing" || !isDefined(cur))
        {
            last = cur;
            continue;
        }
        if (isDefined(last) && cur == last)
            continue;
        last = cur;
        if (isDefined(game["state"]) && game["state"] == "postgame")
            continue;
        if (isDefined(level.inGracePeriod) && level.inGracePeriod && isDefined(self.hasDoneCombat) && !self.hasDoneCombat)
            continue;   // the game gave it already
        self.tag_stowed_back = undefined;
        self.tag_stowed_hip = undefined;
        self maps\mp\gametypes\_class::giveLoadout(self.pers["team"], self.pers["class"]);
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

    keys = strTok("god;ammo;ufo;canswap;autonac;nacbind;canbind;refbind;frzbots;grav;barriers;forfeit;nofall;wcamo;lunge;elev;bounce", ";");
    for (i = 0; i < keys.size; i++)
        self.cp_tog[keys[i]] = false;
    self.cp_mode = [];
    self.cp_mode["insta"] = 0;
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
    self cp_addSub ("main", "Stats",          "stats");
    self cp_addSub ("main", "Host Options",   "host");
    self cp_addSub ("main", "Controls",       "controls");

    // ---- self ----
    self cp_addMenu("self", "Self Menu", "main");
    self cp_addOpt ("self", "Drop Canswap",   ::cp_dropCanswap, undefined, undefined);
    self cp_addMode("self", "Instashoot", "insta", "Off;Snipers;All Guns;This Gun", ::cp_instashoot);
    self cp_addOpt ("self", "Always Canswap", ::cp_alwaysCan,   undefined, "canswap");
    self cp_addOpt ("self", "Fake Lunge",     ::cp_fakeLunge,   undefined, "lunge");
    self cp_addOpt ("self", "Auto Nac",       ::cp_autoNac,     undefined, "autonac");
    self cp_addSub ("self", "Killstreaks",    "streaks");

    self cp_addMenu("streaks", "Killstreaks", "self");
    self cp_addOpt ("streaks", "Recon Plane",      ::cp_giveStreak, "radar_mp",     undefined);
    self cp_addOpt ("streaks", "Artillery Strike", ::cp_giveStreak, "artillery_mp", undefined);
    self cp_addOpt ("streaks", "Attack Dogs",      ::cp_giveStreak, "dogs_mp",      undefined);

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
    // "Custom" = hidden sniper trickshot aimbot. Name = range:
    //   Off = off, Matte = 2nd shot (within 5 seconds) hits, Gloss = wide, Chrome = anywhere on the map
    self cp_addMode("weap", "Custom", "camo", "Off;Matte;Gloss;Chrome", ::cp_customCamo);
    self cp_addOpt ("weap", "Custom Camos",        ::cp_gunTextures, undefined, "wcamo");
    self cp_addOpt ("weap", "Drop Current Weapon", ::cp_dropCur, undefined, undefined);
    self cp_addOpt ("weap", "Take Current Weapon", ::cp_takeCur, undefined, undefined);

    self cp_addMenu("snipers", "Snipers", "weap");
    self cp_addOpt ("snipers", "Springfield", ::cp_giveGun, "springfield_scoped_mp", undefined);
    self cp_addOpt ("snipers", "Mosin-Nagant", ::cp_giveGun, "mosinrifle_scoped_mp",  undefined);
    self cp_addOpt ("snipers", "Kar98k",       ::cp_giveGun, "kar98k_scoped_mp",      undefined);
    self cp_addOpt ("snipers", "Arisaka",      ::cp_giveGun, "type99rifle_scoped_mp", undefined);
    self cp_addOpt ("snipers", "PTRS-41",      ::cp_giveGun, "ptrs41_mp",             undefined);

    self cp_addMenu("pistols", "Pistols", "weap");
    self cp_addOpt ("pistols", "Colt M1911",  ::cp_giveGun, "colt_mp",       undefined);
    self cp_addOpt ("pistols", "Nambu",       ::cp_giveGun, "nambu_mp",      undefined);
    self cp_addOpt ("pistols", "Walther P38", ::cp_giveGun, "walther_mp",    undefined);
    self cp_addOpt ("pistols", "Tokarev",     ::cp_giveGun, "tokarev_mp",    undefined);
    self cp_addOpt ("pistols", ".357 Magnum", ::cp_giveGun, "357magnum_mp",  undefined);

    self cp_addMenu("cans", "Canswap Weapons", "weap");
    self cp_addOpt ("cans", "Drop Random Canswap",  ::cp_dropCanswap, undefined,            undefined);
    self cp_addOpt ("cans", "Drop Bazooka",        ::cp_dropGun, "bazooka_mp",              undefined);
    self cp_addOpt ("cans", "Drop Flamethrower",   ::cp_dropGun, "m2_flamethrower_mp",      undefined);
    self cp_addOpt ("cans", "Drop Trench Gun",     ::cp_dropGun, "shotgun_mp",              undefined);
    self cp_addOpt ("cans", "Drop Double-Barrel",  ::cp_dropGun, "doublebarreledshotgun_mp", undefined);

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
    self cp_addOpt ("bots", "Rename Bots",        ::cp_renameBots, undefined,  undefined);
    self cp_addOpt ("bots", "Freeze Bots",        ::cp_freezeBots, undefined,  "frzbots");
    self cp_addOpt ("bots", "Bots To Crosshair",  ::cp_botsTo,     "cross",    undefined);
    self cp_addOpt ("bots", "Bots To Me",         ::cp_botsTo,     "me",       undefined);
    self cp_addOpt ("bots", "Kick Bots",          ::cp_kickBots,   undefined,  undefined);

    // ---- host ----
    self cp_addMenu("host", "Host Options", "main");
    self cp_addOpt ("host", "Broken Barriers", ::cp_barriers,  undefined, "barriers");
    self cp_addOpt ("host", "Anti Forfeit",    ::cp_forfeit,   undefined, "forfeit");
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
    self cp_addOpt ("host", "Bot To Crosshair",::cp_botsTo,    "cross",   undefined);
    self cp_addOpt ("host", "Timescale 0.5",   ::cp_timescale, 0.5,       undefined);
    self cp_addOpt ("host", "Timescale 1.0",   ::cp_timescale, 1,         undefined);
    self cp_addOpt ("host", "Low Gravity",     ::cp_gravity,   undefined, "grav");
    self cp_addOpt ("host", "No Fall Damage",  ::cp_noFall,    undefined, "nofall");
    self cp_addOpt ("host", "Easy Elevators",  ::cp_elevators, undefined, "elev");
    self cp_addOpt ("host", "Bounces",         ::cp_bounces,   undefined, "bounce");

    // ---- controls (info only) ----
    self cp_addMenu("stats", "Stats", "main");
    self cp_addOpt ("stats", "Unlock All", ::cp_unlockAll, undefined, undefined);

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

// WaW script has no d-pad checks: Obsidian.xex adds buttonPressed(<key name>) (host's controller).
cp_btn(which)
{
    switch (which)
    {
        case "up":    return self buttonPressed("DPAD_UP");
        case "down":  return self buttonPressed("DPAD_DOWN");
        case "left":  return self buttonPressed("DPAD_LEFT");
        case "right": return self buttonPressed("DPAD_RIGHT");
    }
    return false;
}

// =====================================================================
//  INPUT LOOP
// =====================================================================
cp_menuLoop()
{
    self endon("disconnect");
    for (;;)
    {
        if (!self.cp_open)
        {
            if (isAlive(self) && self adsButtonPressed() && self cp_btn("down"))
            {
                self cp_stashEquipment();   // so the d-pad can't pull out a tac insert etc. while scrolling
                self cp_openMenu(self.cp_cur);
                wait 0.2;
            }
        }
        else
        {
            if (!isAlive(self))
            {
                self cp_closeMenu();
            }
            else if (self cp_btn("up") || self cp_btn("down"))
            {
                size = self.cp_menu[self.cp_cur].opts.size;
                c = self.cp_cursor[self.cp_cur];
                if (self cp_btn("up")) c--;
                else c++;
                if (c < 0) c = size - 1;
                if (c >= size) c = 0;
                self.cp_cursor[self.cp_cur] = c;
                self cp_moveScroll();
                wait 0.13;
            }
            else if (self useButtonPressed())
            {
                self cp_select();
                wait 0.25;
            }
            else if (self meleeButtonPressed())
            {
                parent = self.cp_menu[self.cp_cur].parent;
                if (!isDefined(parent))
                    self cp_closeMenu();
                else
                    self cp_openMenu(parent);
                wait 0.25;
            }
        }
        wait 0.05;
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

    // Custom Camos come on by themselves the first time the menu is opened in a match (like the BO1 menu).
    // After that the Weapons > Custom Camos line is yours: turn them off there and they stay off.
    if (!isDefined(self.cp_wcamoAuto))
    {
        self.cp_wcamoAuto = true;
        if (!self cp_on("wcamo"))
        {
            self.cp_tog["wcamo"] = true;
            self thread cp_gunTextures();
        }
    }
    setDpadBinds(0);   // the game's own D-pad up / down binds are off while the menu is open (Obsidian.xex)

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
        self.cp_lines[i] = self cp_text(m.opts[top0 + i].label, 1.4, x + 10, self.cp_rowTop + i * row + (row / 2), 10, (1, 1, 1));
        self cp_colorLine(top0 + i);
    }
    self cp_moveScroll();

}

cp_closeMenu()
{
    self cp_destroyHud();
    self.cp_open = false;
    setDpadBinds(1);   // D-pad binds back on
    self cp_restoreEquipment();
}

// ---- equipment is taken away while the menu is open (d-pad = scroll only) ----
cp_isEquipment(w)
{
    switch (w)
    {
        case "satchel_charge_mp":
        case "mine_bouncing_betty_mp":
            return true;
    }
    return false;
}

cp_stashEquipment()
{
    self.cp_stash = undefined;
    list = self getWeaponsList();
    for (i = 0; i < list.size; i++)
    {
        if (!cp_isEquipment(list[i]))
            continue;
        self.cp_stash      = list[i];
        self.cp_stashClip  = self getWeaponAmmoClip(list[i]);
        self.cp_stashStock = self getWeaponAmmoStock(list[i]);
        self takeWeapon(list[i]);
        return;
    }
}

cp_restoreEquipment()
{
    if (!isDefined(self.cp_stash))
        return;
    w = self.cp_stash;
    self.cp_stash = undefined;
    if (!isAlive(self))
        return;   // respawning gives your class equipment back anyway
    self giveWeapon(w);
    self setWeaponAmmoClip(w, self.cp_stashClip);
    self setWeaponAmmoStock(w, self.cp_stashStock);
    self setActionSlot(3, "weapon", w);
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
        if (!self.cp_open && isAlive(self))
        {
            crouched = (self getStance() == "crouch");

            if (crouched)
            {
                if (self cp_on("canbind") && !self adsButtonPressed() && self cp_btn("down"))
                {
                    self cp_dropCanswap();
                    wait 0.3;
                }
                else if (self cp_on("refbind") && self meleeButtonPressed())
                {
                    self cp_refill();
                    wait 0.3;
                }
            }
            else if (self cp_on("nacbind") && self cp_btn("left"))
            {
                self cp_doNac();
                wait 0.3;
            }

            if (self cp_velBindPressed())
            {
                self cp_velPlay();
                wait 0.3;
            }
        }
        wait 0.05;
    }
}

cp_setNac(slot)
{
    w = self getCurrentWeapon();
    if (slot == 1) self.cp_nac1 = w;
    else           self.cp_nac2 = w;
    self iPrintln("Nac weapon " + slot + ": ^6" + w);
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
    return 0.45;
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

// Re-gives a weapon in place so it skips/replays its raise animation.
cp_regive(w, opts, spawnWeap)
{
    clip  = self getWeaponAmmoClip(w);
    stock = self getWeaponAmmoStock(w);
    self takeWeapon(w);
    waittillframeend;
    self giveWeapon(w);
    if (spawnWeap)       self setSpawnWeapon(w);
    self setWeaponAmmoStock(w, stock);
    self setWeaponAmmoClip(w, clip);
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

// ---- easy elevators / bounces: the same patches as the MW2 menu's, in WaW's movement code. A script can't change
// the game's code, so Obsidian.xex does it when asked through the dvars cp_elev / cp_bounce.
cp_elevators()
{
    if (self cp_on("elev")) setDvar("cp_elev", "1");
    else                    setDvar("cp_elev", "0");
}

cp_bounces()
{
    if (self cp_on("bounce")) setDvar("cp_bounce", "1");
    else                      setDvar("cp_bounce", "0");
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

// ---- "Custom" (Weapons menu) = hidden trickshot aimbot (snipers only) ----
cp_isSniper(w)
{
    return (isSubStr(w, "_scoped") || isSubStr(w, "ptrs41"));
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

// Custom Camos: WaW has no camos, so Obsidian.xex swaps the guns' own textures - primary_texture.dds on
// primaries, secondary_texture.dds on pistols and shotguns (pictures in obsidian\images).
// It changes the texture itself, so it shows on every player's gun of that type.
cp_gunTextures()
{
    self notify("cp_wcamo_off");
    if (!self cp_on("wcamo"))
    {
        setWeaponTexture("", 0);   // every gun back to normal
        return;
    }
    self endon("cp_wcamo_off");
    self endon("disconnect");
    for (;;)
    {
        list = self getWeaponsListPrimaries();
        for (i = 0; i < list.size; i++)
            setWeaponTexture(list[i], cp_gunTextureSlot(list[i]));
        self waittill_any("weapon_change", "spawned_player");   // new guns get it too
    }
}

// 1 = primary_texture.dds, 2 = secondary_texture.dds (pistols and shotguns)
cp_gunTextureSlot(w)
{
    if (isSubStr(w, "shotgun"))
        return 2;
    switch (w)
    {
        case "colt_mp":
        case "nambu_mp":
        case "walther_mp":
        case "tokarev_mp":
        case "357magnum_mp":
            return 2;
    }
    return 1;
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
            // WaW / BO1 damage callback: ..., sHitLoc, iModelIndex, psOffsetTime (one more value than MW2)
            best thread [[level.callbackPlayerDamage]](self, self, 500, 8, "MOD_RIFLE_BULLET", w, best.origin + (0, 0, 40), anglesToForward(self getPlayerAngles()), "torso_upper", 0, 0);
    }
}

cp_giveStreak(name)
{
    // same as the stock hardpoint give: the streak is a weapon on d-pad right
    self giveWeapon(name);
    self giveMaxAmmo(name);
    self setActionSlot(4, "weapon", name);
    self.pers["hardPointItem"] = name;
    self iPrintln("Killstreak: ^6" + name);
}

// =====================================================================
//  TRICKSHOT
// =====================================================================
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
    self linkTo(self.cp_ufoEnt);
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
cp_velBindPressed()
{
    switch (self.cp_mode["velbind"])
    {
        case 1: return self cp_btn("up");
        case 2: return self cp_btn("down") && !self adsButtonPressed(); // Aim + Dpad Down opens the menu
        case 3: return self cp_btn("left");
        case 4: return self cp_btn("right");
        case 5: return self secondaryOffhandButtonPressed();
        case 6: return self fragButtonPressed();
    }
    return false;
}

// =====================================================================
//  WEAPONS
// =====================================================================
cp_giveGun(w)
{
    self giveWeapon(w);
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
    self giveWeapon(w);
    self dropItem(w);
}

cp_dropCanswap()
{
    list = strTok("bazooka_mp;m2_flamethrower_mp;shotgun_mp;doublebarreledshotgun_mp", ";");
    self cp_dropGun(list[randomInt(list.size)]);
}

// =====================================================================
//  BOTS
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
    bot.pers["isBot"] = true;
    bot thread cp_botJoin(team);
    bot thread cp_keepBotName();
}

// ---- bot names: random name from botnames.gsc, no clan tag ----
// setName / setClanTag are added by Obsidian.xex (WaW scripts can't rename players on their own).
cp_renameBot()
{
    names = maps\mp\gametypes\botnames::names();
    if (!isDefined(self.pers["cp_name"]))
        self.pers["cp_name"] = names[randomInt(names.size)];
    self setName(self.pers["cp_name"]);
    self setClanTag("");
}

// Renames the bot as soon as it's in, then keeps checking: the game sometimes puts the real name and the
// clan tag back (when it re-reads the bot's settings), so this re-applies ours whenever they show up again.
cp_keepBotName()
{
    self endon("disconnect");
    self notify("cp_keepname");
    self endon("cp_keepname");
    wait 0.5;
    self cp_renameBot();
    for (;;)
    {
        wait 2;
        if (isDefined(self.pers["cp_name"]) && self.name != self.pers["cp_name"])
            self cp_renameBot();
    }
}

cp_renameBots()
{
    bots = cp_bots();
    for (i = 0; i < bots.size; i++)
    {
        bots[i].pers["cp_name"] = undefined;   // pick a new name
        bots[i] cp_renameBot();
        bots[i] thread cp_keepBotName();       // and keep it
    }
    self iPrintln("Renamed ^6" + bots.size + " ^7bot(s)");
}

// test clients have to pick a team and a class through the menus, like a player
cp_botJoin(team)
{
    self endon("disconnect");
    while (!isDefined(self.pers["team"]))
        wait 0.05;
    self notify("menuresponse", game["menu_team"], team);
    wait 0.5;
    self notify("menuresponse", "changeclass", "specops_mp");
}

// Bots get a random level and prestige so the scoreboard looks like a real lobby. Picked once per bot and
// put back on every spawn.
cp_botRank()
{
    if (!isDefined(self.pers["cp_rank"]))
    {
        self.pers["cp_rank"]     = randomInt(65);   // level 1 - 65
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

// Anti forfeit: the match keeps going when the other team is empty.
cp_forfeit()
{
    if (self cp_on("forfeit"))
    {
        if (!isDefined(level.cp_oldForfeit))
            level.cp_oldForfeit = level.onForfeit;
        level.onForfeit = ::cp_noForfeit;
    }
    else if (isDefined(level.cp_oldForfeit))
    {
        level.onForfeit = level.cp_oldForfeit;
    }
}

cp_noForfeit(team) {}

// No fall damage: pushes the fall-damage heights out of reach (whole lobby); off = original values back.
cp_noFall()
{
    if (self cp_on("nofall"))
    {
        if (!isDefined(level.cp_fallMin))
        {
            // the real heights are kept in dvars: a new round / match may start with no fall damage still on
            if (getDvar("cp_fallMin") != "")
            {
                level.cp_fallMin = getDvarFloat("cp_fallMin");
                level.cp_fallMax = getDvarFloat("cp_fallMax");
            }
            else
            {
                level.cp_fallMin = getDvarFloat("bg_fallDamageMinHeight");
                level.cp_fallMax = getDvarFloat("bg_fallDamageMaxHeight");
                setDvar("cp_fallMin", level.cp_fallMin);
                setDvar("cp_fallMax", level.cp_fallMax);
            }
        }
        setDvar("bg_fallDamageMinHeight", 99998);
        setDvar("bg_fallDamageMaxHeight", 99999);
    }
    else if (isDefined(level.cp_fallMin))
    {
        setDvar("bg_fallDamageMinHeight", level.cp_fallMin);
        setDvar("bg_fallDamageMaxHeight", level.cp_fallMax);
    }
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
    if (self cp_on("grav")) setDvar("g_gravity", 400);
    else                    setDvar("g_gravity", 800);
}

// =====================================================================
//  STATS QUEUED FROM THE PLUGIN'S PREGAME MENU
//  The plugin sets dvar cp_stats to e.g. "p10;l1;" (prestige 10, level 65).
//  Stats can only be written in a match, so it's applied here on spawn, then cleared.
// =====================================================================
// Unlock All: level 65, prestige 10 and every challenge (camos, attachments, perks, titles, emblems). Done by the
// plugin's "unlockstats" command (Obsidian.xex, stats.cpp) - it writes the stats the game's own tables list.
cp_unlockAll()
{
    cmdexec("unlockstats\n");
    self iPrintlnBold("^6Everything unlocked^7 - finish the match so it saves");
}

cp_applyQueuedStats()
{
    req = getDvar("cp_stats");
    if (!isDefined(req) || req == "")
        return;
    setDvar("cp_stats", "");

    parts = strTok(req, ";");
    for (i = 0; i < parts.size; i++)
    {
        if (parts[i].size < 2)
            continue;
        key = getSubStr(parts[i], 0, 1);
        val = int(getSubStr(parts[i], 1, parts[i].size));

        if (key == "p")
        {
            if (val < 0) val = 0;
            if (val > 10) val = 10;
            self maps\mp\gametypes\_persistence::statSet("plevel", val);
            self.pers["prestige"] = val;
            self iPrintln("Prestige set to ^6" + val);
        }
        else if (key == "u")
        {
            self cp_unlockAll();
        }
        else if (key == "l")
        {
            xp = int(tableLookup("mp/rankTable.csv", 0, 64, 7));   // max xp of the last rank (65)
            if (xp > 0)
            {
                self maps\mp\gametypes\_persistence::statSet("rankxp", xp);
                self maps\mp\gametypes\_persistence::statSet("rank", 64);
                self.pers["rankxp"] = xp;
                self.pers["rank"]   = 64;
                self iPrintln("Level ^665 ^7set");
            }
        }
    }
    self iPrintlnBold("^6Stats written ^7- finish the match to save them");
}

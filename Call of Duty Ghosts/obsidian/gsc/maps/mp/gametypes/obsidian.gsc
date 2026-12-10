// =====================================================================
//  Obsidian  -  Ghosts (Xbox 360, TU17) trickshot menu
//  Same menu as the MW2 / MW3 / AW / Black Ops 1 ones, rebuilt for Ghosts. Raw GSC: Obsidian.xex
//  compiles it on the console when the game starts (obsidian\gsc\maps\mp\gametypes). Host only.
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
//  The game's stock scripts are compiled with numbered names, so this file does NOT #include any of them:
//  it only uses engine builtins, its own HUD helpers, and explicit maps\mp\...::function() calls whose
//  names are in obsidian\gsc\iw6_tokens.txt.
// =====================================================================

// called from codescripts\struct.gsc (InitStructs) when a match is being set up
cp_init()
{
    // the character room (the squad screen between matches) runs scripts too: no menu there
    if (getDvar("mapname") == "mp_character_room" || (isDefined(level.script) && level.script == "mp_character_room"))
        return;

    precacheShader("white");

    level.cp_title      = "^6Obsidian";
    level.cp_purple     = (0.56, 0.22, 0.92);   // title bar / scroll bar
    level.cp_purpleDark = (0.10, 0.03, 0.18);   // background

    level.cp_onColor    = (0.92, 0.62, 1.00);   // text of options that are ON

    // Menu background picture: Obsidian.xex draws obsidian\images\obsidian_modmenu_bg.dds wherever the menu
    // draws "white" in this exact colour (1, 1, 254/255) - the game's own white isn't touched. With no picture
    // (or an older Obsidian.xex) it's drawn plain dark purple. "" = no picture layer at all.
    level.cp_bgImage = "white";
    level.cp_bgMarker = (1, 1, 0.9962);
    // Ghosts' bots are real AI players: frozen by default so they stand still for trickshots
    // (Bots Menu > Freeze Bots lets them play).
    level.cp_freezeBots = true;
    level.cp_maxVisible = 9;   // option lines drawn at once - the list scrolls

    // HUD text: every different string drawn takes one of the game's text slots, and Ghosts leaves very
    // few free ("G_FindConfigstringIndex: overflow"). An invisible marker is set first; once the menu holds 10
    // different strings, every slot after the marker is freed and the texts on screen are drawn again.
    level.cp_anchor = newHudElem();
    level.cp_anchor.alpha = 0;
    level.cp_anchor.archived = false;
    level.cp_anchor setText("cp");
    level.cp_texts = [];
    level.cp_textCount = 0;

    level thread cp_onConnect();
}

cp_onConnect()
{
    for (;;)
    {
        level waittill("connected", player);
        player thread cp_onSpawn();
        player thread cp_instantClass();   // does nothing until "Instant Class Change" is turned on in the Self Menu
    }
}

cp_onSpawn()
{
    self endon("disconnect");
    for (;;)
    {
        self waittill("spawned_player");

        if (isBot(self))
        {
            self cp_botRank();   // random level + prestige (picked once per bot)
            if (isDefined(level.cp_botSpot))
                self setOrigin(level.cp_botSpot);
            if (level.cp_freezeBots)
                self thread cp_freezeBot();
            continue;
        }

        if (!self isHost())
            continue;

        self cp_applyQueuedStats();   // prestige / max level queued in the pregame menu (R3+L3)

        if (!isDefined(self.cp_started))
        {
            self.cp_started = true;
            self.cp_open    = false;
            self cp_setupButtons();
            self cp_buildMenus();
            self thread cp_restoreOptions();   // turns back on what was on last round
            self.cp_tog["frzbots"] = level.cp_freezeBots;
            if (getDvarInt("scr_teambalance") == 0)
            {
                self.cp_tog["imbal"] = true;   // still on from an earlier match
                cp_stopBotBalance();
            }
            if (getDvarFloat("bg_fallDamageMinHeight") > 9000)
                self.cp_tog["nofall"] = true;   // still on from an earlier match
            self thread cp_menuLoop();
            self thread cp_bindLoop();
            self thread cp_velCfgWatch();   // "+velocity" binds in buttons_default.cfg
            self iPrintln(level.cp_title + " ^7loaded");
            self iPrintln("[{+speed_throw}] + [{+actionslot 2}] to open");
        }

        if (self cp_on("god"))
            self thread cp_god();
        self.cp_tog["ufo"] = false;   // UFO always resets on death
    }
}

// =====================================================================
//  BUTTONS
//  There's no actionSlot...ButtonPressed(), so every button we use is turned into a "cp_btn" notify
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
// Picking a class mid-life gives it straight away instead of "your class will change next spawn": when the class
// the game has stored for you changes while you're alive, the game's own give-class function is run again with the
// grace period forced for that one call (it loads the new weapons, then gives the class), then everything is put
// back.
cp_instantClass()
{
    self endon("disconnect");
    level endon("game_ended");
    if (isBot(self))
        return;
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
        grace = false;
        if (isDefined(level.ingraceperiod) && level.ingraceperiod)
            grace = true;
        combat = true;
        if (isDefined(self.hasdonecombat) && !self.hasdonecombat)
            combat = false;
        if (grace && !combat)
            continue;   // the game gives it already
        // off unless turned on in the Self Menu: on the console the respawn below crashed once the round's own
        // class-change time was over, so by default the new class comes with the next spawn, as in the stock game
        if (!self cp_on("instclass"))
            continue;
        // Ghosts: the class menu has stored the new class in self.class / pers["class"]. It is given with the game's
        // own "faux spawn" - what Search and Destroy, Infected and Extinction's revive do to re-equip a living
        // player: every per-life thread is told to stop ("faux_spawn"), then spawnPlayer(true) spawns you again
        // where you stand, in the same stance, with the new class. (Calling _class::giveLoadout directly in the
        // middle of a life, as the game only does in the first seconds of a round, froze the console.)
        wait 0.2;   // the class menu has closed by now
        if (!isAlive(self) || self.sessionstate != "playing")
            continue;
        self.forcespawnorigin = self.origin;
        self.forcespawnangles = self getPlayerAngles();
        self notify("faux_spawn");
        self.faux_spawn_stance = self getStance();
        self thread maps\mp\gametypes\_playerlogic::spawnPlayer(true);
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

    keys = strTok("god;ammo;ufo;snl;canswap;autonac;nacbind;canbind;refbind;frzbots;barriers;notime;nofall;lunge", ";");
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
    self cp_addOpt ("self", "Instant Class Change", ::cp_dummy, undefined, "instclass");
    self cp_addOpt ("self", "Auto Nac",       ::cp_autoNac,     undefined, "autonac");
    self cp_addMode("self", "Auto Nac Delay", "nacdelay", "0.9s;1.2s;1.6s;2.0s", ::cp_dummy);
    self cp_addSub ("self", "Killstreaks",    "streaks");

    // Killstreaks (names from the game's own killstreak scripts). Given to your D-pad like an earned one.
    self cp_addMenu("streaks", "Killstreaks 1/2", "self");
    self cp_addOpt ("streaks", "UAV",              ::cp_giveStreak, "uav_3dping",       undefined);
    self cp_addOpt ("streaks", "Care Package",     ::cp_giveStreak, "airdrop_assault",  undefined);
    self cp_addOpt ("streaks", "Guard Dog",        ::cp_giveStreak, "guard_dog",        undefined);
    self cp_addOpt ("streaks", "IMS",              ::cp_giveStreak, "ims",              undefined);
    self cp_addOpt ("streaks", "SATCOM",           ::cp_giveStreak, "uplink",           undefined);
    self cp_addOpt ("streaks", "Vulture",          ::cp_giveStreak, "drone_hive",       undefined);
    self cp_addOpt ("streaks", "Maniac",           ::cp_giveStreak, "airdrop_juggernaut_maniac", undefined);
    self cp_addSub ("streaks", "Killstreaks 2/2",  "streaks2");

    self cp_addMenu("streaks2", "Killstreaks 2/2", "streaks");
    self cp_addOpt ("streaks2", "Helo Scout",       ::cp_giveStreak, "heli_sniper",     undefined);
    self cp_addOpt ("streaks2", "Loki",             ::cp_giveStreak, "odin_assault",    undefined);
    self cp_addOpt ("streaks2", "Oracle",           ::cp_giveStreak, "odin_support",    undefined);
    self cp_addOpt ("streaks2", "Gryphon",          ::cp_giveStreak, "vanguard",        undefined);
    self cp_addOpt ("streaks2", "Battle Hind",      ::cp_giveStreak, "heli_pilot",      undefined);
    self cp_addOpt ("streaks2", "Juggernaut",       ::cp_giveStreak, "airdrop_juggernaut", undefined);
    self cp_addOpt ("streaks2", "K.E.M. Strike",    ::cp_giveStreak, "nuke",            undefined);

    // ---- camos ----
    // The camo is a number in the weapon's name (_camoNN). Step through them on the gun you're holding.
    self cp_addMenu("camos", "Camos", "weap");
    self cp_addOpt ("camos", "Next Camo",     ::cp_camoStep, 1,  undefined);
    self cp_addOpt ("camos", "Previous Camo", ::cp_camoStep, -1, undefined);
    self cp_addOpt ("camos", "No Camo",       ::cp_setCamo,  0,  undefined);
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
    self cp_addOpt ("weap", "Drop Current Weapon", ::cp_dropCur, undefined, undefined);
    self cp_addOpt ("weap", "Take Current Weapon", ::cp_takeCur, undefined, undefined);

    self cp_addMenu("snipers", "Snipers", "weap");
    self cp_addOpt ("snipers", "L115",   ::cp_giveGun, "iw6_l115a3_mp_l115a3scope",       undefined);
    self cp_addOpt ("snipers", "USR",    ::cp_giveGun, "iw6_usr_mp_usrscope",             undefined);
    self cp_addOpt ("snipers", "Lynx",   ::cp_giveGun, "iw6_gm6_mp_gm6scope",             undefined);
    self cp_addOpt ("snipers", "VKS",    ::cp_giveGun, "iw6_vks_mp_vksscope",             undefined);
    self cp_addOpt ("snipers", "MR-28 (DLC)", ::cp_giveGun, "iw6_dlcweap03_mp_dlcweap03scope", undefined);

    self cp_addMenu("pistols", "Pistols", "weap");
    self cp_addOpt ("pistols", "P226",       ::cp_giveGun, "iw6_p226_mp",   undefined);
    self cp_addOpt ("pistols", "M9A1",       ::cp_giveGun, "iw6_m9a1_mp",   undefined);
    self cp_addOpt ("pistols", "MP-443 Grach", ::cp_giveGun, "iw6_mp443_mp", undefined);
    self cp_addOpt ("pistols", ".44 Magnum", ::cp_giveGun, "iw6_magnum_mp", undefined);
    self cp_addOpt ("pistols", "PDW",        ::cp_giveGun, "iw6_pdw_mp",    undefined);

    self cp_addMenu("cans", "Canswap Weapons", "weap");
    self cp_addOpt ("cans", "Drop Random Canswap", ::cp_dropCanswap, undefined,              undefined);
    self cp_addOpt ("cans", "Drop Bulldog",        ::cp_dropGun,     "iw6_maul_mp",          undefined);
    self cp_addOpt ("cans", "Drop FP6",            ::cp_dropGun,     "iw6_fp6_mp",           undefined);
    self cp_addOpt ("cans", "Drop MTS-255",        ::cp_dropGun,     "iw6_mts255_mp",        undefined);
    self cp_addOpt ("cans", "Drop Tac 12",         ::cp_dropGun,     "iw6_uts15_mp",         undefined);
    self cp_addOpt ("cans", "Drop Panzerfaust",    ::cp_dropGun,     "iw6_panzerfaust3_mp",  undefined);
    self cp_addOpt ("cans", "Drop MK32",           ::cp_dropGun,     "iw6_mk32_mp",          undefined);
    self cp_addOpt ("cans", "Drop MAAWS",          ::cp_dropGun,     "iw6_maaws_mp",         undefined);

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
    self cp_addOpt ("bots", "Freeze Bots",        ::cp_freezeBots, undefined,  "frzbots");
    self cp_addOpt ("bots", "Bots To Crosshair",  ::cp_botsTo,     "cross",    undefined);
    self cp_addOpt ("bots", "Bots To Me",         ::cp_botsTo,     "me",       undefined);
    self cp_addOpt ("bots", "Rename Bots",        ::cp_renameBots, undefined,  undefined);
    self cp_addOpt ("bots", "Kick Bots",          ::cp_kickBots,   undefined,  undefined);

    // ---- host ----
    self cp_addMenu("host", "Host Options", "main");
    self cp_addOpt ("host", "Broken Barriers",  ::cp_barriers,  undefined, "barriers");
    self cp_addSub ("host", "Change Map", "maps");

    // ---- map changer (the private match goes back to the lobby with the new map picked - press Start) ----
    self cp_addMenu("maps", "Change Map", "host");
    mapIds = strTok("mp_chasm;mp_flooded;mp_frag;mp_hashima;mp_lonestar;mp_dart;mp_zebra;mp_prisonbreak;mp_sovereign;mp_skeleton;mp_fahrenheit;mp_strikezone;mp_warhawk;mp_snow", ";");
    mapNames = strTok("Chasm;Flooded;Freight;Siege;Tremor;Octane;Overlord;Prison Break;Sovereign;Stonehaven;Stormfront;Strikezone;Warhawk;Whiteout", ";");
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
    self cp_addOpt ("host", "Team Imbalance",   ::cp_imbalance, undefined, "imbal");
    self cp_addOpt ("host", "Bot To Crosshair", ::cp_botsTo,    "cross",   undefined);
    self cp_addOpt ("host", "Timescale 0.5",    ::cp_timescale, 0.5,       undefined);
    self cp_addOpt ("host", "Timescale 1.0",    ::cp_timescale, 1,         undefined);
    self cp_addOpt ("host", "No Fall Damage",   ::cp_noFall,    undefined, "nofall");

    // ---- stats (written to your profile; finish the match normally so they save) ----
    self cp_addMenu("stats", "Stats", "main");
    // (Unlock All comes with the Ghosts unlock all in Obsidian.xex)
    self cp_addOpt ("stats", "Max Level",    ::cp_maxLevel, undefined, undefined);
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
        if (isDefined(line)) line cp_setText(o.label);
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

// After a new round starts: runs every option that is on again, so its effect comes back.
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
        self.cp_hud["image"] = self cp_rectShader(x, top, w, h, level.cp_bgMarker, 1, 1, level.cp_bgImage);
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
        self.cp_lines[i] cp_setText(m.opts[top + i].label);
        self cp_colorLine(top + i);
    }
}

cp_moveScroll()
{
    if (!isDefined(self.cp_hud)) return;
    if (self cp_fitWindow())
        self cp_refreshLines();
    y = self.cp_rowTop + (self.cp_cursor[self.cp_cur] - self.cp_winTop[self.cp_cur]) * self.cp_row;
    self.cp_hud["scroll"].y = 240 + y;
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

// x / y are relative to the middle of the screen's right edge (640x480 virtual screen), like the other games' menus
cp_text(text, scale, x, y, sort, color)
{
    e = newClientHudElem(self);
    e.horzAlign      = "fullscreen";
    e.vertAlign      = "fullscreen";
    e.alignX         = "left";
    e.alignY         = "middle";
    e.x              = 640 + x;
    e.y              = 240 + y;
    e.font           = "default";
    e.fontScale      = scale;
    e.sort           = sort;
    e.color          = color;
    e.alpha          = 1;
    e.hideWhenInMenu = true;
    e.archived       = false;
    e.foreground     = true;
    e cp_setText(text);
    return e;
}

// setText for the menu's HUD texts (self = the HUD element), with the text-slot recycling described in cp_init
cp_setText(text)
{
    if (!isDefined(level.cp_texts[text]))
    {
        // the game leaves only a handful of text slots free: the menu never holds more than one page's worth
        // (title + 9 lines); past that, its slots are freed and what's on screen is drawn again
        if (level.cp_textCount >= 10)
        {
            level.cp_anchor clearAllTextAfterHudElem();
            level.cp_texts = [];
            level.cp_textCount = 0;
            self.cp_str = text;
            cp_redrawTexts();
            // (this element may not be in the menu's lists yet - it's being drawn right now)
            if (!isDefined(level.cp_texts[text]))
            {
                level.cp_texts[text] = true;
                level.cp_textCount++;
            }
            self setText(text);
            return;
        }
        level.cp_texts[text] = true;
        level.cp_textCount++;
    }
    self.cp_str = text;
    self setText(text);
}

// after the slots were freed: every menu text still on screen is set again
cp_redrawTexts()
{
    for (p = 0; p < level.players.size; p++)
    {
        pl = level.players[p];
        elems = [];
        if (isDefined(pl.cp_hud) && isDefined(pl.cp_hud["title"]))
            elems[elems.size] = pl.cp_hud["title"];
        if (isDefined(pl.cp_lines))
            for (i = 0; i < pl.cp_lines.size; i++)
                elems[elems.size] = pl.cp_lines[i];
        for (i = 0; i < elems.size; i++)
        {
            e = elems[i];
            if (!isDefined(e) || !isDefined(e.cp_str))
                continue;
            if (!isDefined(level.cp_texts[e.cp_str]))
            {
                level.cp_texts[e.cp_str] = true;
                level.cp_textCount++;
            }
            e setText(e.cp_str);
        }
    }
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
    e.horzAlign      = "fullscreen";
    e.vertAlign      = "fullscreen";
    e.alignX         = "left";
    e.alignY         = "top";
    e.x              = 640 + x;
    e.y              = 240 + y;
    e.sort           = sort;
    e.color          = color;
    e.alpha          = alpha;
    e.hideWhenInMenu = true;
    e.archived       = false;
    e.foreground     = false;
    e setShader("white", w, h);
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
    self cp_give(cur);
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

// Re-gives a weapon in place so it skips/replays its raise animation.
// camo (optional): the camo is the _camoNN part of the weapon's name, so the gun is
// swapped for the same gun with that camo.
cp_regive(w, camo, spawnWeap)
{
    clip  = self getWeaponAmmoClip(w);
    stock = self getWeaponAmmoStock(w);
    nw = w;
    if (isDefined(camo))
        nw = cp_camoName(w, camo);
    self takeWeapon(w);
    waittillframeend;
    self cp_give(nw);
    if (spawnWeap) self setSpawnWeapon(nw);
    self setWeaponAmmoStock(nw, stock);
    self setWeaponAmmoClip(nw, clip);
    if (nw != w && !spawnWeap)
        self switchToWeapon(nw);
}

// weapon name without its _camoNN part
cp_baseName(w)
{
    w = cp_noReticle(w);
    at = -1;
    for (i = 0; i + 5 <= w.size; i++)
        if (getSubStr(w, i, i + 5) == "_camo")
            at = i;
    if (at < 0)
        return w;
    return getSubStr(w, 0, at) + getSubStr(w, at + 7, w.size);
}

// the "_scopeN" (reticle number) a weapon's name can end in
cp_reticle(w)
{
    for (i = w.size - 7; i >= 0 && i >= w.size - 9; i--)
        if (getSubStr(w, i, i + 6) == "_scope" && int(getSubStr(w, i + 6, w.size)) > 0)
            return getSubStr(w, i, w.size);
    return "";
}

cp_noReticle(w)
{
    r = cp_reticle(w);
    if (r == "")
        return w;
    return getSubStr(w, 0, w.size - r.size);
}

// Gives a weapon the way the game's own scripts do: -1 = "take the camo from the weapon's name".
cp_give(w)
{
    self giveWeapon(w, -1, isSubStr(w, "akimbo"));   // Ghosts: (weapon, variant, akimbo); -1 = camo from the name
}

cp_camoName(w, camo)
{
    if (!isSubStr(w, "iw6_"))
        return w;                 // no camos on these
    reticle = cp_reticle(w);      // the camo goes in front of the reticle part
    base = cp_baseName(w);
    if (camo <= 0) return base + reticle;
    if (camo < 10) return base + "_camo0" + camo + reticle;
    return base + "_camo" + camo + reticle;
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

// Puts camo number `camo` (0 = none) on the gun you're holding. The camo is part of the weapon's name, so the
// gun is swapped for the same gun with that camo. If there's no such weapon (a camo number the gun doesn't
// have), the swap is undone and the gun you had comes back.
cp_setCamo(camo)
{
    w = self getCurrentWeapon();
    if (w == "none" || weaponClass(w) == "grenade")
        return;
    nw = cp_camoName(w, camo);
    if (nw == w)
    {
        if (!isSubStr(w, "iw6_"))
            self iPrintln("^1This weapon has no camos");
        else if (camo == 0)
            self iPrintln("No camo on this gun");
        return;
    }

    clip  = self getWeaponAmmoClip(w);
    stock = self getWeaponAmmoStock(w);
    self takeWeapon(w);
    self cp_give(nw);
    if (!self hasWeapon(nw))
    {
        // no such weapon: that camo number doesn't exist for this gun
        self cp_give(w);
        nw = w;
        self iPrintln("^1No camo " + camo + " for this weapon");
    }
    else
    {
        self.cp_camoNum = camo;
        if (camo == 0) self iPrintln("Camo removed");
        else           self iPrintln("Camo ^6" + camo);
    }
    self setWeaponAmmoStock(nw, stock);
    self setWeaponAmmoClip(nw, clip);
    self setSpawnWeapon(nw);
    self switchToWeaponImmediate(nw);
}

// Next / Previous Camo
cp_camoStep(d)
{
    if (!isDefined(self.cp_camoNum))
        self.cp_camoNum = 0;
    n = self.cp_camoNum + d;
    if (n < 0) n = 0;
    self cp_setCamo(n);
}

// ---- "Custom" (Camos menu) = hidden trickshot aimbot (snipers only) ----
cp_isSniper(w)
{
    return (weaponClass(w) == "sniper");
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

// Scorestreaks: the game keeps each streak's "use it" function in level.killstreakfuncs, so the menu calls that
// (the streak is called in straight away). Calling the game's scorestreak script directly would make our script 913
// link to it, and script 913 is also loaded for the lobby, where that link crashes the game.
cp_giveStreak(name)
{
    if (!isDefined(level.killstreakfuncs) || !isDefined(level.killstreakfuncs[name]))
    {
        self iPrintln("^1Killstreak not available here: " + name);
        return;
    }
    self cp_closeMenu();
    self maps\mp\killstreaks\_killstreaks::giveKillstreak(name, false, false, self);
    self iPrintln("Killstreak: ^6" + name);
}

// =====================================================================
//  TRICKSHOT
// =====================================================================
// health is kept topped up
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
    self playerLinkTo(self.cp_ufoEnt);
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
    self cp_give(w);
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
    self cp_give(w);
    self dropItem(w);
}

cp_dropCanswap()
{
    list = strTok("iw6_maul_mp;iw6_fp6_mp;iw6_mts255_mp;iw6_uts15_mp;iw6_panzerfaust3_mp;iw6_mk32_mp", ";");
    self cp_dropGun(list[randomInt(list.size)]);
}

// Bots: added with a name from botnames.gsc (edit the list there), then brought into the match the way the game's
// own bot script does it (maps\mp\bots\_bots::spawn_bot_latent), using only built-in commands and the game's
// level.bot_funcs table - calling the bot script directly would make our script 913 link to it, and script 913 is also
// loaded for the lobby, where that link crashes the game.
cp_spawnBot(side)
{
    team = self.pers["team"];
    if (side == "enemy")
    {
        if (team == "allies") team = "axis";
        else                  team = "allies";
    }
    if (!isDefined(level.bot_funcs) || !isDefined(level.bot_funcs["think"]))
    {
        self iPrintln("^1Bots aren't available in this match");
        return;
    }
    cp_stopBotBalance();   // the game's own bot manager kicks bots it didn't ask for ("bot balance")
    names = maps\mp\gametypes\botnames::cp_botNames();
    bot = addBot(names[randomInt(names.size)], 0, 0, 0);
    if (!isDefined(bot))
    {
        self iPrintln("^1Couldn't add a bot (lobby full?)");
        return;
    }
    bot thread cp_botJoin(team);
    self iPrintln("Bot joining: ^6" + bot.name);
}

// the game's spawn_bot_latent, step for step
cp_botJoin(team)
{
    self endon("disconnect");
    giveUp = getTime() + 60000;
    while (!self canSpawnTestClient())
    {
        if (getTime() >= giveUp)
        {
            kick(self getEntityNumber());
            return;
        }
        wait 0.05;
    }
    wait 0.5;
    self spawnTestClient();
    self.pers["isBot"] = true;
    self.equipment_enabled = true;
    self.bot_team = team;
    self thread [[ level.bot_funcs["think"] ]]();
}


cp_spawnBots(count)
{
    for (i = 0; i < count; i++)
    {
        self cp_spawnBot("enemy");
        wait 1;
    }
}


// Bots get a random level and prestige so the scoreboard looks like a real lobby. Picked once per bot and
// put back on every spawn.
cp_botRank()
{
    if (!isDefined(self.pers["cp_rank"]))
    {
        self.pers["cp_rank"]     = randomInt(60);   // level 1 - 60
        self.pers["cp_prestige"] = randomInt(11);   // prestige 0 - 10
    }
    self setRank(self.pers["cp_rank"], self.pers["cp_prestige"]);
}

cp_bots()
{
    out = [];
    for (i = 0; i < level.players.size; i++)
        if (isBot(level.players[i]))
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

// a bot that just spawned: frozen once it's on the ground and has its gun out
cp_freezeBot()
{
    self endon("disconnect");
    self endon("death");
    wait 0.5;
    if (level.cp_freezeBots)
        self freezeControls(true);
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
        else if (isBot(p))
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

// New random name (from botnames.gsc) for every bot. Ghosts has no way to change a player's name from a script, so each
// bot is swapped for a fresh one with the new name, on the same team (its score for this match starts over).
cp_renameBots()
{
    if (!isDefined(level.bot_funcs) || !isDefined(level.bot_funcs["think"]))
    {
        self iPrintln("^1Bots aren't available in this match");
        return;
    }
    names = maps\mp\gametypes\botnames::cp_botNames();
    bots = cp_bots();
    if (bots.size == 0)
    {
        self iPrintln("^1No bots to rename");
        return;
    }
    done = 0;
    for (i = 0; i < bots.size; i++)
    {
        if (!isDefined(bots[i]))
            continue;
        old = bots[i].name;
        team = bots[i].pers["team"];
        if (!isDefined(team) || (team != "allies" && team != "axis"))
            team = "axis";
        name = names[randomInt(names.size)];
        for (tries = 0; name == old && tries < 5; tries++)
            name = names[randomInt(names.size)];
        kick(bots[i] getEntityNumber());
        wait 0.25; // its slot is free again
        bot = addBot(name, 0, 0, 0);
        if (!isDefined(bot))
            continue;
        bot thread cp_botJoin(team);
        done++;
    }
    self iPrintln("Renamed ^6" + done + " ^7bot(s)");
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

// No time / score limit for the current game mode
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

// Map changer: picks the map for the lobby (ui_mapname) and ends the match, so the private match goes back to the
// lobby with that map selected - the host presses Start to play it. (The console builds have no "map" command.)
cp_changeMap(id)
{
    setDvar("ui_mapname", id);
    self iPrintlnBold("Map set to ^6" + id + "^7 - back to the lobby, press Start to play it");
    wait 2;
    exitLevel(false);
}

// No fall damage: the game's own fall-damage heights are raised so high that no fall reaches them (128 / 300 are
// the game's normal values). The setting stays for later matches until it's turned off or the console restarts,
// so the option shows ON again when a new match starts with it still in effect.
cp_noFall()
{
    if (self cp_on("nofall"))
    {
        setDvar("bg_fallDamageMinHeight", 99998);
        setDvar("bg_fallDamageMaxHeight", 99999);
    }
    else
    {
        setDvar("bg_fallDamageMinHeight", 128);
        setDvar("bg_fallDamageMaxHeight", 300);
    }
}

cp_timescale(v)
{
    setSlowMotion(v, v, 0);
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

// =====================================================================
//  STATS (written to your profile; finish the match normally so they save)
// =====================================================================
cp_maxLevel()
{
    maxRank = int(tableLookup("mp/rankTable.csv", 0, "maxrank", 1));
    xp = int(tableLookup("mp/rankTable.csv", 0, maxRank, 7));
    self setRankedPlayerData("experience", xp);
    self iPrintlnBold("^6Max level ^7set - finish the match to save it");
}

// Unlock All: every supply drop item (weapon variants, outfits and gear, camos, reticles) counts as owned in
// Create-a-Class, Customization and matches. Obsidian.xex does it (unlock_all.cpp) when asked through dvar
// cp_unlockall (until the game is closed). Nothing is written to your save or online inventory.
cp_unlockAll(on)
{
    setDvar("cp_unlockall", on);
    if (on == "1")
        self iPrintlnBold("^6Unlock All on^7 - supply drop items show as owned (stays on after a reboot)");
    else
        self iPrintlnBold("Unlock All ^6off");
}

// The pregame menu (R3+L3, Obsidian.xex) queues stats in the dvar cp_stats: "p<prestige>;l1;" - written here when the
// host spawns, then cleared. (Unlock All is done by the plugin itself, not here.)
cp_applyQueuedStats()
{
    q = getDvar("cp_stats");
    if (!isDefined(q) || q == "")
        return;
    setDvar("cp_stats", "");
    parts = strTok(q, ";");
    for (i = 0; i < parts.size; i++)
    {
        kind = getSubStr(parts[i], 0, 1);
        if (kind == "p")
            self cp_prestige(int(getSubStr(parts[i], 1)));
        else if (kind == "l")
            self cp_maxLevel();
    }
}

cp_prestige(p)
{
    self setRankedPlayerData("prestige", p);
    self iPrintlnBold("Prestige ^6" + p + " ^7set - finish the match to save it");
}

// The game's bot manager (maps\mp\bots\_bots::bot_connect_monitor) keeps the bot count to the lobby's bot
// settings and kicks any bot over that ("EXE_PLAYERKICKED_BOT_BALANCE") - so menu bots were kicked straight away.
// It's stopped for the rest of the match (it ends on this notify) and told to ignore team sizes.
cp_stopBotBalance()
{
    if (isDefined(level.cp_botBalanceOff))
        return;
    level.cp_botBalanceOff = true;
    level notify("bot_connect_monitor");
    level.pausing_bot_connect_monitor = true;
    level.bots_ignore_team_balance = true;
}

// Team Imbalance: no auto team balance (players aren't moved between rounds and any team can be joined, however
// big), and bots are never kicked to even the teams. Stays on for later matches until turned off.
cp_imbalance()
{
    if (self cp_on("imbal"))
    {
        setDvar("scr_teambalance", 0);
        level.teamBalance = 0;
        cp_stopBotBalance();
        self iPrintln("Team imbalance ^6on^7 - teams can be any size");
    }
    else
    {
        setDvar("scr_teambalance", 1);
        level.teamBalance = 1;
        self iPrintln("Team imbalance ^6off");
    }
}

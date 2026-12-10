// Obsidian entry point - overrides the stock _clientids.gsc (stock logic kept below)
init()
{
    level thread maps\mp\gametypes\obsidian::cp_init();

    level.clientid = 0;
    level thread onPlayerConnect();
}

onPlayerConnect()
{
    for (;;)
    {
        level waittill("connecting", player);
        player.clientid = level.clientid;
        level.clientid++;
    }
}

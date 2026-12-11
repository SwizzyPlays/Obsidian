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
        level waittill("connected", player);
        player.clientid = level.clientid;
        level.clientid++;
    }
}

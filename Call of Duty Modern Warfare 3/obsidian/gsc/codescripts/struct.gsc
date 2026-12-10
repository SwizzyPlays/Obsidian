// Obsidian entry point for MW3.
// MW3 has no _clientids.gsc (the script the other games' menus start from), so the menu starts from this
// one instead: codescripts/struct is one of the first scripts the game loads on every map, and the game
// itself calls InitStructs() when a match is being set up. The stock script's two functions are kept as
// they are; the only addition is the line that starts the menu.

InitStructs()
{
    level.struct = [];

    level thread maps\mp\gametypes\obsidian::cp_init();
}

CreateStruct()
{
    struct = spawnstruct();
    level.struct[level.struct.size] = struct;
    return struct;
}

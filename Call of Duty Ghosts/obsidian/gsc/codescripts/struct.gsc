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

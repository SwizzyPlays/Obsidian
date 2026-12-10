// =====================================================================
//  Obsidian - BOT NAMES
// =====================================================================
// The menu gives every bot it spawns a random name from this list
// (and "Rename Bots" picks new ones from it).
//
// To edit: one name per line, written like the ones below -
//     n[n.size] = "YourName";
// Keep the quotes and the ; at the end. Add or remove as many lines as you like.
// Keep names to 15 characters or less.
// (Advanced Warfare: the function is cp_botNames(), not names() - "names" is one of the game's own script
//  names, and a function with that name in our script 6 looks like what stopped the lobby loading.)
// =====================================================================

cp_botNames()
{
    n = [];
    n[n.size] = "DoughChaser915";
    n[n.size] = "xKiltBoy";
    n[n.size] = "CouncilCutter67";
    n[n.size] = "AuthorsBussy";
    n[n.size] = "Saunders1307";
    n[n.size] = "Silly6674";
    return n;
}

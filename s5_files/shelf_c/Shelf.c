// The shelf plugin in C: a shelf of texts, one of which is its cover. It tells files what it does with the files that the panel shows, as ../shelf
// does in Lua: its handlers are C functions, which files keeps and calls later (OpenECS DESIGN 10.4). files' and fs's headers give their functions;
// the build writes them with the standard plugins' headers.

#include "OpenECS.h"
#include "files.h"
#include "fs.h"

#include <stdio.h>
#include <string.h>

#define SHELF_PATH 512
#define SHELF_RENAMES 16

static struct
{
    ECSPlugin plugin;
    FilesFunctions files;
    FsFunctions fs;
    char folder[SHELF_PATH];
    char cover[SHELF_PATH];  // the cover's path in the folder, which a rename changes too
    char lost[SHELF_PATH];   // the cover that a change of the panel's took away
    int lostChange;          // that change's number
    char opened[SHELF_PATH]; // what the panel gave last
    char chosen[SHELF_PATH];
    usz count;
    int followed;               // the number of the panel's last change
    int renames[SHELF_RENAMES]; // the numbers of the changes that the renames were part of
    usz renameCount;
    bool full; // whether a dropped text took the shelf's place for one
} SHELF = {0};

static void ShelfPath(char *retPath, usz size, const char *folder, const char *name)
{
    snprintf(retPath, size, "%s%s%s", SHELF.folder, folder, name);
}

// a click, a key or a rectangle chose files: the first, and all of them
static void ShelfChoose(const char *path, const ECSValue *paths)
{
    snprintf(SHELF.chosen, sizeof(SHELF.chosen), "%s", path);
    SHELF.count = ECSValue_GetListCount(paths);
}

// a double click on a text opens it here, as no plugin opens its kind
static void ShelfOpen(const char *path)
{
    snprintf(SHELF.opened, sizeof(SHELF.opened), "%s", path);
}

// the tool renames in place of the panel, so what names the file follows; the panel shows why it does not. ShelfFollow gets the change's number next, and
// an undo and a redo have it too
static bool ShelfRename(const char *from, const char *target, int change, const char **retError)
{
    bool isCover = strcmp(from, SHELF.cover) == 0;
    usz length = strlen(target);

    if (SHELF.renameCount < SHELF_RENAMES)
    {
        SHELF.renames[SHELF.renameCount++] = change;
    }

    if (isCover && (length < 4 || strcmp(target + length - 4, ".txt") != 0))
    {
        ECS_Fail(SHELF.plugin, retError, "The cover is a text, so its name ends with .txt.");
        return false;
    }

    char fromPath[SHELF_PATH * 2];
    char targetPath[SHELF_PATH * 2];
    ShelfPath(fromPath, sizeof(fromPath), "", from);
    ShelfPath(targetPath, sizeof(targetPath), "", target);

    if (!SHELF.fs.move(fromPath, targetPath, retError))
    {
        return false;
    }

    if (isCover)
    {
        snprintf(SHELF.cover, sizeof(SHELF.cover), "%s", target);
    }

    return true;
}

// a text that the question before a delete adds; an empty one adds nothing
static const char *ShelfDeleteNote(const char *path)
{
    return strcmp(path, SHELF.cover) == 0 ? "It is the shelf's cover." : "";
}

static bool ShelfHas(const ECSValue *paths, const char *path)
{
    for (usz i = 0; i < ECSValue_GetListCount(paths); i++)
    {
        if (strcmp(ECSValue_GetString(ECSValue_GetListItem(paths, i), ""), path) == 0)
        {
            return true;
        }
    }

    return false;
}

// the panel made a change, or an undo or a redo of one: a shelf whose cover is deleted has none, until an undo of that change brings it back
static void ShelfFollow(const ECSValue *gone, const ECSValue *came, int change)
{
    SHELF.followed = change;

    if (SHELF.cover[0] != '\0' && ShelfHas(gone, SHELF.cover))
    {
        snprintf(SHELF.lost, sizeof(SHELF.lost), "%s", SHELF.cover);
        SHELF.lostChange = change;
        SHELF.cover[0] = '\0';
    }
    else if (SHELF.lost[0] != '\0' && change == SHELF.lostChange && ShelfHas(came, SHELF.lost))
    {
        snprintf(SHELF.cover, sizeof(SHELF.cover), "%s", SHELF.lost);
    }
}

// text dropped from another application becomes a file in the folder that it lands in; the panel shows why it does not
static bool ShelfDrop(const ECSValue *data, const char *folder, const char **retError)
{
    if (SHELF.full)
    {
        ECS_Fail(SHELF.plugin, retError, "The shelf has room for one dropped text.");
        return false;
    }

    char path[SHELF_PATH * 2];
    const char *text = ECSValue_GetString(data, "");
    ShelfPath(path, sizeof(path), folder, "dropped.txt");
    SHELF.full = SHELF.fs.write(path, (SHUSlice){.data = (void *)text, .size = strlen(text)}, retError);
    return SHELF.full;
}

// the tool's entry in the menu of a file or a folder: a text becomes the cover, and for anything else a menu of the tool's says why it does not
static void ShelfMakeCover(const char *path, ECSPanel panel)
{
    usz length = strlen(path);

    if (length >= 4 && strcmp(path + length - 4, ".txt") == 0)
    {
        snprintf(SHELF.cover, sizeof(SHELF.cover), "%s", path);
        return;
    }

    const ECSMenuEntry entry = {.label = "Only a text can be the cover", .disabled = true};
    SHUResult result = ECSPanel_OpenMenu(panel, &entry, 1);
    (void)ECS_Check(SHELF.plugin, result == SHUResult_Ok, "The shelf's menu does not open: %s", SHUResult_String(result));
}

static void ShelfStart(const char *folder, const char *cover)
{
    snprintf(SHELF.folder, sizeof(SHELF.folder), "%s", folder);
    snprintf(SHELF.cover, sizeof(SHELF.cover), "%s", cover);
    SHELF.opened[0] = SHELF.chosen[0] = SHELF.lost[0] = '\0';
    SHELF.count = SHELF.renameCount = 0;
    SHELF.full = false;
    SHELF.files.setFolder(folder);
    SHELF.files.setHandlers(ShelfChoose, ShelfOpen, ShelfRename, ShelfDeleteNote, ShelfFollow);
    SHELF.files.acceptDrops("text", ShelfDrop);
    SHELF.files.setMenuEntry("Make it the cover", "Put this text on the shelf's front", ShelfMakeCover);
}

static void ShelfStop(void)
{
    SHELF.files.setHandlers(nullptr, nullptr, nullptr, nullptr, nullptr);
    SHELF.files.acceptDrops("text", nullptr);
    SHELF.files.setMenuEntry("Make it the cover", "", nullptr);
}

static SHUResult ShelfTell(ECSValue *retSeen)
{
    const char *const names[] = {"opened", "chosen", "cover"};
    const char *const texts[] = {SHELF.opened, SHELF.chosen, SHELF.cover};
    ECSValue *field = nullptr;
    ECSValue_SetTable(retSeen);

    for (usz i = 0; i < sizeof(names) / sizeof(names[0]); i++)
    {
        SHU_ReturnResult(ECSValue_SetTableField(retSeen, names[i], &field));
        SHU_ReturnResult(ECSValue_SetString(field, texts[i]));
    }

    SHU_ReturnResult(ECSValue_SetTableField(retSeen, "count", &field));
    ECSValue_SetInteger(field, (i64)SHELF.count);
    SHU_ReturnResult(ECSValue_SetTableField(retSeen, "followed", &field));
    ECSValue_SetInteger(field, SHELF.followed);

    ECSValue *numbers = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retSeen, "renames", &numbers));
    ECSValue_SetTable(numbers);

    for (usz i = 0; i < SHELF.renameCount; i++)
    {
        SHU_ReturnResult(ECSValue_AddListItem(numbers, &field));
        ECSValue_SetInteger(field, SHELF.renames[i]);
    }

    return SHUResult_Ok;
}

static void ShelfSeen(ECSValue *retSeen)
{
    if (ShelfTell(retSeen) != SHUResult_Ok)
    {
        ECSValue_SetNil(retSeen);
    }
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHELF.plugin = plugin;
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(FilesFunctions_Get(plugin, &SHELF.files));
    SHU_ReturnResult(FsFunctions_Get(plugin, &SHELF.fs));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "start", (ECSFunction)ShelfStart, "void(string folder, string cover)",
                                                 "Show the shelf's folder in the files panel\n@param folder The folder's path, ending with a slash\n@param cover The cover's path in the folder"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "stop", (ECSFunction)ShelfStop, "void()", "Leave the files to the panel, which does what it does without a tool"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "seen", (ECSFunction)ShelfSeen, "void(out value seen)",
                                                 "Give what the files panel gave last: the opened file, the chosen one and how many were chosen; the cover; and the numbers of the last change and of each rename"));
    return SHUResult_Ok;
}

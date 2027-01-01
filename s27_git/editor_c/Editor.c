// A tool's side of the Git panel, written in C: it keeps edits of files that it has not saved, and gives git's handlers, which say which
// files those are, save them before a commit or a switch, and open a file at a double click, and its merger, which merges its lists line by
// line (OpenECS-std DESIGN 35). git's header gives git's functions, and its handlers are C functions, which git keeps and calls later; the
// build writes the header with the standard plugins'.

#include "OpenECS.h"
#include "fs.h"
#include "git.h"

#include <stdio.h>
#include <string.h>

#define EDITOR_MAX 16
#define EDITOR_PATH 256
#define EDITOR_TEXT 1024

static struct
{
    ECSPlugin plugin;
    FsFunctions fs;
    GitFunctions git;
    char paths[EDITOR_MAX][EDITOR_PATH]; // the files with edits that are not saved, by their paths in git's folder
    char texts[EDITOR_MAX][EDITOR_TEXT]; // each one's new text
    usz count;
    i32 saves;                // how many times git asked for a save
    char opened[EDITOR_PATH]; // the file that git opened last
    char merged[EDITOR_TEXT]; // the text that the merger gave last
} EDITOR = {0};

// git asks which files are not saved before a commit or a switch, and gets their paths, as a list
static void EditorUnsaved(ECSValue *retFiles)
{
    ECSValue_SetTable(retFiles);

    for (usz i = 0; i < EDITOR.count; i++)
    {
        ECSValue *item = nullptr;

        if (ECSValue_AddListItem(retFiles, &item) != SHUResult_Ok || ECSValue_SetString(item, EDITOR.paths[i]) != SHUResult_Ok)
        {
            return;
        }
    }
}

// Save and commit, or Save and switch, writes each edit into its file in git's folder
static bool EditorSave(const char **retError)
{
    EDITOR.saves++;

    for (usz i = 0; i < EDITOR.count; i++)
    {
        char path[EDITOR_PATH * 2];
        snprintf(path, sizeof(path), "%s%s", EDITOR.git.folder(), EDITOR.paths[i]);

        if (!EDITOR.fs.write(path, (SHUSlice){.data = EDITOR.texts[i], .size = strlen(EDITOR.texts[i])}, retError))
        {
            return false;
        }
    }

    EDITOR.count = 0;
    return true;
}

static void EditorOpen(const char *path)
{
    snprintf(EDITOR.opened, sizeof(EDITOR.opened), "%s", path);
}

// the length of a text's line, without its end, and the start of the next one, or nullptr after the last
static usz EditorLine(const char *line, const char **retNext)
{
    const usz length = strcspn(line, "\n");
    *retNext = line[length] == '\n' && line[length + 1] != 0 ? line + length + 1 : nullptr;
    return length;
}

// tells git of a line that both sides changed, named by the number that it starts with
static void EditorAddClash(ECSValue *clashes, const char *key, usz keyLength, const char *mine, const char *theirs)
{
    const struct
    {
        const char *name;
        const char *text;
        usz length;
    } fields[] = {
        {"key", key, keyLength},
        {"label", key, keyLength},
        {"mine", mine, strcspn(mine, "\n")},
        {"theirs", theirs, strcspn(theirs, "\n")},
    };
    ECSValue *clash = nullptr;

    if (ECSValue_AddListItem(clashes, &clash) != SHUResult_Ok)
    {
        return;
    }

    ECSValue_SetTable(clash);

    for (usz i = 0; i < sizeof(fields) / sizeof(fields[0]); i++)
    {
        char text[EDITOR_PATH];
        snprintf(text, sizeof(text), "%.*s", (int)fields[i].length, fields[i].text);
        ECSValue *field = nullptr;

        if (ECSValue_SetTableField(clash, fields[i].name, &field) != SHUResult_Ok || ECSValue_SetString(field, text) != SHUResult_Ok)
        {
            return;
        }
    }
}

// git gives the three texts of a conflict: of a .list, whose lines are each a name and its value and never move, each line comes from the side
// that changed it; a line that both changed is a clash, and has the user's value until they choose
static const char *EditorMerge(const char *path, const char *base, const char *mine, const char *theirs, const ECSValue *picks, ECSValue *retClashes)
{
    if (strstr(path, ".list") == nullptr || base == nullptr)
    {
        return nullptr;
    }

    usz size = 0;
    ECSValue_SetTable(retClashes);

    while (base != nullptr && mine != nullptr && theirs != nullptr)
    {
        const char *nextBase = nullptr;
        const char *nextMine = nullptr;
        const char *nextTheirs = nullptr;
        const usz baseLength = EditorLine(base, &nextBase);
        const usz mineLength = EditorLine(mine, &nextMine);
        const usz theirsLength = EditorLine(theirs, &nextTheirs);
        const bool isMineNew = baseLength != mineLength || strncmp(base, mine, mineLength) != 0;
        const bool isTheirsNew = baseLength != theirsLength || strncmp(base, theirs, theirsLength) != 0;
        bool isTheirs = !isMineNew;

        if (isMineNew && isTheirsNew && (mineLength != theirsLength || strncmp(mine, theirs, mineLength) != 0))
        {
            char key[EDITOR_PATH];
            snprintf(key, sizeof(key), "%.*s", (int)strcspn(mine, " \n"), mine);
            EditorAddClash(retClashes, key, strlen(key), mine, theirs);
            isTheirs = strcmp(ECSValue_GetString(ECSValue_GetTableField(picks, key), ""), "theirs") == 0;
        }

        const int length = (int)(isTheirs ? theirsLength : mineLength);
        size += (usz)snprintf(EDITOR.merged + size, EDITOR_TEXT - size, "%.*s\n", length, isTheirs ? theirs : mine);

        if (size >= EDITOR_TEXT)
        {
            return nullptr;
        }

        base = nextBase;
        mine = nextMine;
        theirs = nextTheirs;
    }

    return EDITOR.merged;
}

// what the test does in the tool: an edit of a file that stays unsaved until git asks for a save
static void EditorEdit(const char *path, const char *text)
{
    if (EDITOR.count < EDITOR_MAX)
    {
        snprintf(EDITOR.paths[EDITOR.count], EDITOR_PATH, "%s", path);
        snprintf(EDITOR.texts[EDITOR.count], EDITOR_TEXT, "%s", text);
        EDITOR.count++;
    }
}

static void EditorSeen(ECSValue *retSeen)
{
    ECSValue *field = nullptr;
    ECSValue_SetTable(retSeen);

    if (ECSValue_SetTableField(retSeen, "saves", &field) == SHUResult_Ok)
    {
        ECSValue_SetInteger(field, EDITOR.saves);
    }

    if (ECSValue_SetTableField(retSeen, "opened", &field) == SHUResult_Ok && ECSValue_SetString(field, EDITOR.opened) != SHUResult_Ok)
    {
        ECSValue_SetNil(field);
    }

    if (ECSValue_SetTableField(retSeen, "unsaved", &field) == SHUResult_Ok)
    {
        ECSValue_SetInteger(field, (i64)EDITOR.count);
    }
}

// a plugin may be disabled at any time, without a word to git, which lets its functions go and does by itself what it does without them
static void EditorLeave(void)
{
    SHUResult result = ECSPlugins_Disable("editor_c");
    (void)ECS_Check(EDITOR.plugin, result == SHUResult_Ok, "The editor is not disabled: %s", SHUResult_String(result));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    EDITOR.plugin = plugin;
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(FsFunctions_Get(plugin, &EDITOR.fs));
    SHU_ReturnResult(GitFunctions_Get(plugin, &EDITOR.git));

    // git keeps the functions and calls them later, from its panel's buttons, and the merger when it finds a conflict
    EDITOR.git.setHandlers(EditorUnsaved, EditorSave, EditorOpen);
    EDITOR.git.setMerger(EditorMerge);

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "edit", (ECSFunction)EditorEdit, "void(string path, string text)",
                                                 "Edits a file in memory, so it is not saved until git asks for a save\n@param path Its path in git's folder\n@param text Its new text"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "leave", (ECSFunction)EditorLeave, "void()", "Disables the editor"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "seen", (ECSFunction)EditorSeen, "void(out value seen)",
                                                 "Gives how many times git asked for a save, the file it opened last, and how many files are not saved"));
    return SHUResult_Ok;
}

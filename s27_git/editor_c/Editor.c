// A tool's side of the Git panel, written in C: it keeps edits of files that it has not saved, and gives git's handlers, which say which
// files those are, save them before a commit or a switch, and open a file at a double click (OpenECS-std DESIGN 35). git's header gives git's
// functions, and its handlers are C functions, which git keeps and calls later; the build writes the header with the standard plugins'.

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

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    EDITOR.plugin = plugin;
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(FsFunctions_Get(plugin, &EDITOR.fs));
    SHU_ReturnResult(GitFunctions_Get(plugin, &EDITOR.git));

    // git keeps the three functions and calls them later, from its panel's buttons
    EDITOR.git.setHandlers(EditorUnsaved, EditorSave, EditorOpen);

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "edit", (ECSFunction)EditorEdit, "void(string path, string text)",
                                                 "Edits a file in memory, so it is not saved until git asks for a save\n@param path Its path in git's folder\n@param text Its new text"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "seen", (ECSFunction)EditorSeen, "void(out value seen)",
                                                 "Gives how many times git asked for a save, the file it opened last, and how many files are not saved"));
    return SHUResult_Ok;
}

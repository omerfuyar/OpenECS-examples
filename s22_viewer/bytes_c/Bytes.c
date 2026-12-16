// The bytes_c plugin: a view of the viewer's, registered from C, which shows a file's bytes, sixteen to a row, a page at a time, as the gallery's
// palette view does from Lua (OpenECS-std DESIGN 30). It registers a kind of fs's for its files, dumps, whose view names its own. The view describes
// its elements with ui's UI_DESCRIBE, in place of UI_SHOW, and gives them to the viewer, which places them below its header; its macros take what
// their elements got in the viewer's panel, so its Next button turns the page.

#include "fs.h"
#include "ui.h" // ui's functions and macros; it includes OpenECS.h
#include "viewer.h"

#include <stdio.h>

#define BYTES_ROW 16
#define BYTES_ROWS 8
// the panels whose pages it keeps
#define BYTES_PANELS 8

/// @brief The bytes of a page.
static const i64 BYTES_PAGE = (i64)BYTES_ROW * BYTES_ROWS;

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief The page that a panel shows.
typedef struct BytesPage
{
    ECSPanel panel;
    i64 from;
} BytesPage;

static struct
{
    ECSPlugin plugin;
    FsFunctions fs;
    ViewerFunctions viewer;
    BytesPage pages[BYTES_PANELS];
    ECSPanel last;    // the panel that showed a page last, for state
    char caption[64]; // the caption that it gave last
} BYTES = {0};

/// @brief The page of a panel, which starts at the file's start the first time: the data holds only what is the file's, as its data is a copy at
/// each call, and the page is the panel's.
static BytesPage *BytesPageOf(ECSPanel panel)
{
    BytesPage *free = &BYTES.pages[0];

    for (usz i = 0; i < BYTES_PANELS; i++)
    {
        if (BYTES.pages[i].panel == panel)
        {
            return &BYTES.pages[i];
        }

        free = BYTES.pages[i].panel == nullptr ? &BYTES.pages[i] : free;
    }

    *free = (BytesPage){.panel = panel};
    return free;
}

// reads a file for a panel: its data is its path, and an empty file is false, which the viewer shows by its size
static void BytesLoad(const char *path, ECSPanel panel, ECSValue *retData, const char **retError)
{
    ECSValue *part = nullptr;
    const char *error = nullptr;

    if (ECSValue_Create(&part) != SHUResult_Ok)
    {
        ECS_Fail(BYTES.plugin, retError, "memory ran out");
        return;
    }

    BYTES.fs.readPart(path, 0, 1, part, &error);

    if (error != nullptr)
    {
        ECS_Fail(BYTES.plugin, retError, "%s", error);
    }
    else if (ECSValue_GetBuffer(part, (SHUSlice){0}).size == 0)
    {
        ECSValue_SetBool(retData, false);
    }
    else
    {
        ECSValue *field = nullptr;
        ECSValue_SetTable(retData);

        if (ECSValue_SetTableField(retData, "path", &field) != SHUResult_Ok || ECSValue_SetString(field, path) != SHUResult_Ok)
        {
            ECS_Fail(BYTES.plugin, retError, "memory ran out");
        }

        BytesPageOf(panel)->from = 0;
    }

    ECSValue_Destroy(&part);
}

// the rows of a page: each starts with where it is in the file, then its bytes
static void BytesRows(SHUSlice bytes, i64 from)
{
    const u8 *data = bytes.data;

    for (usz row = 0; row * BYTES_ROW < bytes.size; row++)
    {
        char line[16 + BYTES_ROW * 3] = {0};
        usz length = (usz)snprintf(line, sizeof(line), "%08llx ", (unsigned long long)from + (unsigned long long)(row * BYTES_ROW));

        for (usz i = row * BYTES_ROW; i < bytes.size && i < (row + 1) * BYTES_ROW && length < sizeof(line); i++)
        {
            length += (usz)snprintf(line + length, sizeof(line) - length, " %02x", data[i]);
        }

        UI_TEXT(line, .font = "mono");
    }
}

// describes a page of the file: Next first, so a click turns the page before the rows are read, and past the end it starts again
static void BytesView(const ECSValue *data, ECSPanel panel, ECSSurface *surface, ECSValue *retElements)
{
    (void)surface;
    const char *path = ECSValue_GetString(ECSValue_GetTableField(data, "path"), "");
    BytesPage *page = BytesPageOf(panel);
    ECSValue *part = nullptr;
    const char *error = nullptr;
    BYTES.last = panel;

    if (ECSValue_Create(&part) != SHUResult_Ok)
    {
        return;
    }

    UI_DESCRIBE(&UI_PLUGIN, panel, retElements)
    {
        UI_COLUMN(.gap = 4)
        {
            if (UI_BUTTON("Next", .id = "next"))
            {
                page->from += BYTES_PAGE;
            }

            BYTES.fs.readPart(path, page->from, BYTES_PAGE, part, &error);

            if (error == nullptr && page->from > 0 && ECSValue_GetBuffer(part, (SHUSlice){0}).size == 0)
            {
                page->from = 0;
                BYTES.fs.readPart(path, 0, BYTES_PAGE, part, &error);
            }

            BytesRows(ECSValue_GetBuffer(part, (SHUSlice){0}), page->from);
        }
    }

    ECSValue_Destroy(&part);
}

// the header's caption: where the page starts
static const char *BytesCaption(const ECSValue *data, ECSSurface *surface)
{
    (void)data;
    (void)surface;
    snprintf(BYTES.caption, sizeof(BYTES.caption), "from byte %lld", (long long)(BYTES.last != nullptr ? BytesPageOf(BYTES.last)->from : 0));
    return BYTES.caption;
}

// the panel it showed last: where its page starts, and the rectangle of its Next button, in layout units, for the test
static void BytesState(ECSValue *retState)
{
    ECSValue *field = nullptr;
    ECSValue_SetTable(retState);

    if (BYTES.last == nullptr || ECSValue_SetTableField(retState, "from", &field) != SHUResult_Ok)
    {
        return;
    }

    ECSValue_SetInteger(field, BytesPageOf(BYTES.last)->from);
    const ECSValue *rect = UI_PLUGIN.functions.rect(BYTES.last, "next");

    if (rect != nullptr && ECSValue_SetTableField(retState, "next", &field) == SHUResult_Ok && ECSValue_Copy(field, rect) != SHUResult_Ok)
    {
        ECS_LogWarn(BYTES.plugin, "bytes_c: the button's rectangle cannot be given, as memory ran out");
    }
}

static SHUResult BytesSet(ECSValue *table, const char *name, const char *text)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    return ECSValue_SetString(field, text);
}

// the kind of dumps, whose view is the plugin's own
static SHUResult BytesRegisterKind(void)
{
    ECSValue *kind = nullptr;
    ECSValue *extensions = nullptr;
    ECSValue *ending = nullptr;
    SHU_ReturnResult(ECSValue_Create(&kind));
    SHUResult result = BytesSet(kind, "name", "bytes_c");
    result = result ? result : BytesSet(kind, "label", "Dump");
    result = result ? result : BytesSet(kind, "icon", "fileData");
    result = result ? result : BytesSet(kind, "view", "bytes");
    result = result ? result : ECSValue_SetTableField(kind, "extensions", &extensions);
    result = result ? result : ECSValue_AddListItem(extensions, &ending);
    result = result ? result : ECSValue_SetString(ending, "dump");

    if (!result)
    {
        BYTES.fs.registerKind(kind, nullptr, nullptr);
    }

    ECSValue_Destroy(&kind);
    return result;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    BYTES.plugin = plugin;
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));
    SHU_ReturnResult(FsFunctions_Get(plugin, &BYTES.fs));
    SHU_ReturnResult(ViewerFunctions_Get(plugin, &BYTES.viewer));
    SHU_ReturnResult(BytesRegisterKind());

    // the view keeps its functions, which the viewer forgets when this plugin stops; it has nothing to let go, so no unload
    BYTES.viewer.registerView("bytes_c", "bytes", BytesLoad, BytesView, nullptr, BytesCaption);

    return ECSService_RegisterFunction(plugin, "state", (ECSFunction)BytesState, "void(out value state)",
                                       "Gives where the page of the panel that showed one last starts, and the rectangle of its Next button, in layout units");
}

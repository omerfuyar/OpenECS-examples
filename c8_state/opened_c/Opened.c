// The tools that were opened, the last one first, as the plugin opened, in C: ECSSession_ListPresets fills a value, which the plugin reads, and
// ECSSession_ForgetPreset gives a result, which says why it did nothing (OpenECS DESIGN 13.7).

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define OPENED_MAX 64

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

static struct
{
    ECSValue *known;                     // the presets that OpenECS knows, a list of tables
    const ECSValue *presets[OPENED_MAX]; // those that were opened, which are in known
    char why[256];                       // why the last one was not opened or forgotten, or empty
} OPENED = {0};

static const char *OpenedGet(const ECSValue *preset, const char *field)
{
    return ECSValue_GetString(ECSValue_GetTableField(preset, field), "");
}

/// @brief Orders presets by when they were opened, the last one first.
static int OpenedCompare(const void *first, const void *second)
{
    i64 before = ECSValue_GetInteger(ECSValue_GetTableField(*(const ECSValue *const *)first, "lastUsed"), 0);
    i64 after = ECSValue_GetInteger(ECSValue_GetTableField(*(const ECSValue *const *)second, "lastUsed"), 0);
    return before < after ? 1 : before > after ? -1
                                               : 0;
}

/// @brief Reads the presets that were opened, out of all that OpenECS knows.
/// @return Their count.
static usz OpenedRead(void)
{
    usz count = 0;

    if (ECSSession_ListPresets(OPENED.known))
    {
        return 0;
    }

    for (usz i = 0; i < ECSValue_GetListCount(OPENED.known) && count < OPENED_MAX; i++)
    {
        const ECSValue *preset = ECSValue_GetListItem(OPENED.known, i);

        if (ECSValue_GetTableField(preset, "lastUsed") != nullptr)
        {
            OPENED.presets[count++] = preset;
        }
    }

    qsort(OPENED.presets, count, sizeof(OPENED.presets[0]), OpenedCompare);
    return count;
}

/// @brief Keeps why a preset was not opened or forgotten, or that it was.
/// @return true if it was.
static bool OpenedTell(const char *path, const char *what, SHUResult result)
{
    OPENED.why[0] = '\0';

    if (result)
    {
        snprintf(OPENED.why, sizeof(OPENED.why), "%s is not %s: %s", path, what, SHUResult_String(result));
    }

    return !result;
}

static void OpenedView(void *data, ECSSurface *surface)
{
    (void)data;
    (void)surface;

    usz count = OpenedRead();

    UI_COLUMN(.style = &UI_PLUGIN.styles.view)
    {
        UI_COLUMN(.gap = 4)
        {
            for (usz i = 0; i < count; i++)
            {
                const ECSValue *preset = OPENED.presets[i];
                const char *path = OpenedGet(preset, "path");
                char open[512];
                char forget[512];
                snprintf(open, sizeof(open), "open:%s", OpenedGet(preset, "name"));
                snprintf(forget, sizeof(forget), "forget:%s", OpenedGet(preset, "name"));

                // the click is taken before the row is described, so a row that is forgotten is gone at once
                if (UI_CLICKED(forget) && OpenedTell(path, "forgotten", ECSSession_ForgetPreset(path)))
                {
                    continue;
                }

                UI_PROPERTY(OpenedGet(preset, "appName"), .tooltip = path)
                {
                    if (UI_BUTTON("Open", .id = open))
                    {
                        (void)OpenedTell(path, "opened", ECSSession_OpenPreset(path));
                    }

                    (void)UI_BUTTON("×", .id = forget, .tooltip = "Forget it");
                }
            }
        }

        UI_TEXT(OPENED.why[0] == '\0' && count == 0 ? "No tool was opened." : OPENED.why, .wrap = true, .color = "textDim");
    }
}

/// @brief Sets a field of a table to a copy of a value, or to a text when there is no value.
static SHUResult OpenedSet(ECSValue *table, const char *name, const ECSValue *value, const char *text)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    return value != nullptr ? ECSValue_Copy(field, value) : ECSValue_SetString(field, text);
}

/// @brief For a test: the presets of the rows, each with where its × is.
static SHUResult OpenedTestState(void *data, ECSValue *retTestState)
{
    ECSValue *rows = nullptr;
    ECSValue_SetTable(retTestState);
    SHU_ReturnResult(OpenedSet(retTestState, "why", nullptr, OPENED.why));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rows", &rows));
    ECSValue_SetTable(rows);
    usz count = OpenedRead();

    for (usz i = 0; i < count; i++)
    {
        const char *name = OpenedGet(OPENED.presets[i], "name");
        char forget[512];
        ECSValue *row = nullptr;
        snprintf(forget, sizeof(forget), "forget:%s", name);
        SHU_ReturnResult(ECSValue_AddListItem(rows, &row));
        ECSValue_SetTable(row);
        SHU_ReturnResult(OpenedSet(row, "name", nullptr, name));
        SHU_ReturnResult(OpenedSet(row, "forget", UI_PLUGIN.functions.rect(data, forget), nullptr));
    }

    return SHUResult_Ok;
}

/// @brief The panel's state is the panel itself, which is all that its test state needs.
static SHUResult OpenedCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    *retState = panel;
    return SHUResult_Ok;
}

static void OpenedDestroy(void *data)
{
    (void)data;
    ECSValue_Destroy(&OPENED.known);
    memset(&OPENED, 0, sizeof(OPENED));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    const ECSPluginDesc desc = {.Destroy = OpenedDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSValue_Create(&OPENED.known));
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));

    const UiPanelTypeDesc panel = {
        .type = {.name = "panel", .title = "Opened in C", .Create = OpenedCreate, .TestState = OpenedTestState},
        .View = OpenedView,
    };
    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &panel));
}

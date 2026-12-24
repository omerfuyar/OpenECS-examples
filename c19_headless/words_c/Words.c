// Counts the words of text files as the words plugin does, in C: in a panel, or without windows for a script (OpenECS DESIGN 13.6).
// ECSApp_IsHeadless tells which; background work, and everything else but what shows, runs the same.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <ctype.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define WORDS_FILES 64

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief A file: a thread of the pool counts it, and the main thread reads it once counted is set.
typedef struct WordsFile
{
    char *path;
    bool counted;
    i64 words;
    char why[128]; // why the file has no words, or empty
} WordsFile;

/// @brief An open panel, which each count draws again.
typedef struct WordsPanel
{
    ECSPanel panel;
    struct WordsPanel *next;
} WordsPanel;

static struct
{
    ECSPlugin plugin;
    WordsFile files[WORDS_FILES]; // in the order they came
    usz count;
    usz counting;       // the files whose work still runs
    WordsPanel *panels; // the open panels; without windows there are none
} WORDS = {0};

/// @brief Counts a file's words, on a thread of the pool, so the tool goes on meanwhile.
static void WordsCount(void *data)
{
    WordsFile *file = data;
    FILE *opened = fopen(file->path, "rb");
    bool inWord = false;

    if (opened == nullptr)
    {
        snprintf(file->why, sizeof(file->why), "%s", strerror(errno));
        return;
    }

    for (int letter = fgetc(opened); letter != EOF; letter = fgetc(opened))
    {
        bool space = isspace(letter) != 0;
        file->words += !space && !inWord ? 1 : 0;
        inWord = !space;
    }

    (void)fclose(opened);
}

/// @brief Writes a count for the script that started the run: standard output is the tool's own, as the log goes to standard error.
static void WordsWrite(const WordsFile *file)
{
    if (file->why[0] != '\0')
    {
        ECS_LogError(WORDS.plugin, "%s: %s", file->path, file->why);
        return;
    }

    printf("%lld %s\n", (long long)file->words, file->path);
}

/// @brief Runs on the main thread once a file is counted, or dropped when the program exits before.
static void WordsCounted(void *data, bool dropped)
{
    WordsFile *file = data;
    file->counted = !dropped;
    WORDS.counting--;

    if (dropped)
    {
        return;
    }

    if (ECSApp_IsHeadless())
    {
        WordsWrite(file);
    }

    // the run without windows did all it was asked for; it ends once this function has returned
    if (ECSApp_IsHeadless() && WORDS.counting == 0)
    {
        ECSApp_Quit();
    }

    for (const WordsPanel *open = WORDS.panels; open != nullptr; open = open->next)
    {
        ECSPanel_Redraw(open->panel);
    }
}

// the preset names it in open, so the core calls it for each file of the command line, with its full path, once the tool has started
static void WordsOpen(const char *path)
{
    char *copy = WORDS.count < WORDS_FILES ? strdup(path) : nullptr;

    if (copy == nullptr)
    {
        ECS_LogWarn(WORDS.plugin, "There is no room to count '%s'.", path);
        return;
    }

    WordsFile *file = &WORDS.files[WORDS.count];
    *file = (WordsFile){.path = copy};

    if (ECS_RunInBackground(WORDS.plugin, WordsCount, WordsCounted, file))
    {
        ECS_LogWarn(WORDS.plugin, "'%s' cannot be counted.", path);
        free(copy);
        return;
    }

    WORDS.count++;
    WORDS.counting++;
}

/// @brief The part of a path after its last separator.
static const char *WordsName(const char *path)
{
    const char *separator = ECSPath_FindLastSeparator(path);
    return separator == nullptr ? path : separator + 1;
}

/// @brief Writes what the panel says of a file. Until it is counted, a thread writes its words and why, so nothing else reads them.
static void WordsDescribe(const WordsFile *file, char *text, usz capacity)
{
    if (!file->counted)
    {
        snprintf(text, capacity, "Counting");
    }
    else if (file->why[0] != '\0')
    {
        snprintf(text, capacity, "%s", file->why);
    }
    else
    {
        snprintf(text, capacity, "%lld words", (long long)file->words);
    }
}

static void WordsView(void *data, ECSSurface *surface)
{
    (void)data;
    (void)surface;

    UI_COLUMN(.style = &UI_PLUGIN.styles.view, .grow = 1)
    {
        if (WORDS.count == 0)
        {
            UI_TEXT("Drop text files here to count their words.", .wrap = true);
        }

        for (usz i = 0; i < WORDS.count; i++)
        {
            char text[128];
            WordsDescribe(&WORDS.files[i], text, sizeof(text));

            UI_PROPERTY(WordsName(WORDS.files[i].path))
            {
                UI_TEXT(text);
            }
        }
    }
}

static void WordsEvent(void *data, const ECSPanelEvent *event)
{
    (void)data;

    if (event->type != ECSPanelEventType_Drop)
    {
        return;
    }

    const ECSValue *paths = ECSDropData_GetValue(event->drop.data);

    for (usz i = 0; i < ECSValue_GetListCount(paths); i++)
    {
        WordsOpen(ECSValue_GetString(ECSValue_GetListItem(paths, i), ""));
    }
}

static SHUResult WordsCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    static const char *const TYPES[] = {"file-list"};
    WordsPanel *open = malloc(sizeof(WordsPanel));

    if (open == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *open = (WordsPanel){.panel = panel, .next = WORDS.panels};
    WORDS.panels = open;
    *retState = open;
    return ECSPanel_AcceptDrops(panel, TYPES, 1);
}

static void WordsPanelDestroy(void *data)
{
    WordsPanel **link = &WORDS.panels;

    while (*link != data)
    {
        link = &(*link)->next;
    }

    *link = (*link)->next;
    free(data);
}

/// @brief Writes a field of a file into a table, for the test.
static SHUResult WordsSave(ECSValue *table, const char *name, const char *text, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));

    if (text != nullptr)
    {
        return ECSValue_SetString(field, text);
    }

    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

// what the panel shows, for the test
static SHUResult WordsTestState(void *data, ECSValue *retTestState)
{
    (void)data;
    ECSValue_SetTable(retTestState);

    for (usz i = 0; i < WORDS.count; i++)
    {
        ECSValue *file = nullptr;
        SHU_ReturnResult(ECSValue_AddListItem(retTestState, &file));
        ECSValue_SetTable(file);
        SHU_ReturnResult(WordsSave(file, "path", WORDS.files[i].path, 0.0));

        if (WORDS.files[i].counted)
        {
            bool failed = WORDS.files[i].why[0] != '\0';
            SHU_ReturnResult(WordsSave(file, failed ? "why" : "words", failed ? WORDS.files[i].why : nullptr, (f64)WORDS.files[i].words));
        }
    }

    return SHUResult_Ok;
}

static void WordsDestroy(void *data)
{
    (void)data;

    for (usz i = 0; i < WORDS.count; i++)
    {
        free(WORDS.files[i].path);
    }

    memset(&WORDS, 0, sizeof(WORDS));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    WORDS.plugin = plugin;
    const ECSPluginDesc desc = {.Destroy = WordsDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));

    // a type is registered without windows too, and nothing makes a panel of it then
    const UiPanelTypeDesc panel = {
        .type =
            {
                .name = "panel",
                .title = "Words in C",
                .Create = WordsCreate,
                .Destroy = WordsPanelDestroy,
                .Event = WordsEvent,
                .TestState = WordsTestState,
            },
        .View = WordsView,
    };
    SHU_ReturnResult(ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &panel)));
    return ECSService_RegisterFunction(plugin, "open", (ECSFunction)WordsOpen, "void(string path)", "Counts the words of a file");
}

// The counters of the components plugin, in C: a component is a function that describes elements with ui's macros, which a panel calls as
// often as it likes. UI_SCOPE keeps the ids of its elements apart, so every counter has an "add" button, and UI_SAVED_STATE keeps each
// counter's number in the panel, so the plugin keeps no table of counters; the macros that take an id, such as UI_BUTTON, take it in the scope.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <stdio.h>
#include <stdlib.h>

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief A counter's state, which ui keeps.
typedef struct Count
{
    i32 value;
} Count;

/// @brief The panel's state: what it shows, and what the test reads.
typedef struct Components
{
    ECSPanel panel;
    bool others;
    bool locked;
    char file[256];
    i32 counts[3]; // the counters' numbers at the last draw
    bool swapped;  // the second counter stands before the first
    i32 before;
    f64 scale;
} Components;

static const char *const NAMES[] = {"first", "second", "third"};

// the drag of a counter's heading carries the id of its section, which is in the counter's scope, such as "first.card"
static bool CounterDrag(void *user, const ECSValue *item, const char **retType, ECSValue *retValue)
{
    (void)user;
    *retType = "components_c.counter";
    return ECSValue_SetString(retValue, ECSValue_GetString(item, "")) == SHUResult_Ok;
}

static bool CounterDragOver(void *user, UiDrop *drop)
{
    (void)user;
    return strcmp(drop->dataType, "components_c.counter") == 0;
}

// dropBeside makes ui say on which side of the section the drag was dropped; the first counter dropped after the second, or the second dropped
// before the first, stand the other way round
static void CounterDrop(void *user, const UiDrop *drop)
{
    Components *components = user;
    const char *dragged = ECSValue_GetString(drop->value, "");
    const char *other = ECSValue_GetString(drop->item, "");

    if (strcmp(dragged, other) != 0)
    {
        components->swapped = (strcmp(dragged, "first.card") == 0) == (drop->where == UI_AFTER);
        ECSPanel_Redraw(components->panel);
    }
}

/// @brief A counter: a section of a number and a button, in a scope of its name. Its state lives while a draw describes it, so a counter that
/// goes and comes back starts again at 0. A closed section's children are described too, so folding only hides a counter.
static void Counter(Components *components, usz index)
{
    UI_SCOPE(NAMES[index])
    {
        Count *count = UI_SAVED_STATE(Count, "count");

        if (count == nullptr)
        {
            continue;
        }

        const bool moves = index < 2; // the third counter stays where it is

        UI_SECTION(nullptr, NAMES[index], .id = "card", .user = components, .onDrag = moves ? CounterDrag : nullptr, .onDragOver = CounterDragOver, .onDrop = moves ? CounterDrop : nullptr, .dropBeside = UI_TRUE)
        {
            char text[32];
            snprintf(text, sizeof(text), "Count: %d", count->value);
            UI_TEXT(text, .id = "count");

            if (UI_BUTTON("Add", .id = "add"))
            {
                count->value++;
                ECSPanel_Redraw(components->panel);
            }
        }

        components->counts[index] = count->value;
    }
}

// a property takes a drop anywhere on its row; onDragOver says whether one may land: one file only, and says why, so it does not pass to the
// column around
static bool FileDragOver(void *user, UiDrop *drop)
{
    (void)user;

    if (strcmp(drop->dataType, "file-list") != 0)
    {
        return false;
    }

    if (ECSValue_GetListCount(drop->value) > 1)
    {
        drop->why = "One file only";
        return false;
    }

    return true;
}

// a file dropped anywhere: the counters' sections let it pass to the element around, as it is not their kind
static bool ViewDragOver(void *user, UiDrop *drop)
{
    (void)user;
    return strcmp(drop->dataType, "file-list") == 0;
}

static void FileDrop(void *user, const UiDrop *drop)
{
    Components *components = user;
    snprintf(components->file, sizeof(components->file), "%s", ECSValue_GetString(ECSValue_GetListItem(drop->value, 0), ""));
}

static void ComponentsView(void *data, ECSSurface *surface)
{
    Components *components = data;
    components->scale = surface->scale;
    components->counts[1] = 0;
    components->counts[2] = 0;

    UI_COLUMN(.id = "view", .style = &UI_PLUGIN.styles.view, .grow = 1, .user = components, .onDragOver = ViewDragOver, .onDrop = FileDrop)
    {
        UI_TOGGLE(&components->others, .id = "others", .label = "Show the other counters");
        UI_TOGGLE(&components->locked, .id = "locked", .label = "Lock the counters");

        // disabled passes down to every element inside, so the counters' buttons are locked too
        UI_COLUMN(.id = "counters", .disabled = components->locked ? UI_TRUE : UI_FALSE, .gap = 8)
        {
            for (usz place = 0; place < 2; place++)
            {
                const usz index = components->swapped ? 1 - place : place;

                if (index == 0 || components->others)
                {
                    Counter(components, index);
                }
            }

            if (components->others)
            {
                // the counter goes on from its number when both sections are open again
                UI_SECTION(nullptr, "More", .id = "more")
                {
                    UI_SECTION(nullptr, "Deeper", .id = "deeper")
                    {
                        Counter(components, 2);
                    }
                }
            }
        }

        // a control of the component's own that sets fills grows in the property as a field does
        UI_PROPERTY("File", .id = "file", .user = components, .onDragOver = FileDragOver, .onDrop = FileDrop)
        {
            UI_ROW(.id = "shown", .fills = UI_TRUE, .border = "frame", .padding = 4)
            {
                UI_TEXT(components->file[0] != '\0' ? components->file : "Drop a file");
            }
        }

        UI_PROPERTY("Plain")
        {
            UI_ROW(.id = "plain", .border = "frame", .padding = 4)
            {
                UI_TEXT("Kept");
            }
        }

        // a label too long for its part goes on to a second line, and no further: the last is cut there with an ellipsis
        UI_COLUMN(.width = 240, .gap = 4)
        {
            UI_PROPERTY("Speed", .id = "short")
            {
                UI_TEXT("1");
            }

            UI_PROPERTY("Radial acceleration", .id = "long")
            {
                UI_TEXT("2");
            }

            UI_PROPERTY("Radial acceleration of every particle at its birth", .id = "longer")
            {
                UI_TEXT("3");
            }
        }
    }
}

// each event comes here before ui: F2 is taken, so ui never sees it
static bool ComponentsBeforeEvent(void *data, const ECSPanelEvent *event)
{
    Components *components = data;

    if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "F2") == 0)
    {
        components->before++;
        return true;
    }

    return false;
}

static SHUResult ComponentsCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    Components *components = calloc(1, sizeof(Components));

    if (components == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *components = (Components){.panel = panel, .others = true, .scale = 1.0};
    // files dropped from another application arrive as file-list, which the panel accepts
    static const char *const TYPES[] = {"file-list", "components_c.counter"};
    SHU_ReturnResult(ECSPanel_AcceptDrops(panel, TYPES, COUNT(TYPES)));
    *retState = components;
    return SHUResult_Ok;
}

static void ComponentsDestroy(void *data)
{
    free(data);
}

static SHUResult SetNumber(ECSValue *table, const char *name, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

/// @brief Saves an element's rectangle in the panel's pixels, when it is shown.
static SHUResult SaveRect(const Components *components, ECSValue *rects, const char *id)
{
    static const char *const SIDES[] = {"x", "y", "width", "height"};
    const ECSValue *rect = UI_PLUGIN.functions.rect(components->panel, id);
    ECSValue *saved = nullptr;

    if (ECSValue_GetType(rect) != ECSValueType_Table)
    {
        return SHUResult_Ok;
    }

    SHU_ReturnResult(ECSValue_SetTableField(rects, id, &saved));
    ECSValue_SetTable(saved);

    for (usz i = 0; i < COUNT(SIDES); i++)
    {
        SHU_ReturnResult(SetNumber(saved, SIDES[i], ECSValue_GetNumber(ECSValue_GetTableField(rect, SIDES[i]), 0.0) * components->scale));
    }

    return SHUResult_Ok;
}

// the rectangles, as the Lua plugin saves them, the counters' numbers, the dropped file and the keys that came before ui, for the test
static SHUResult ComponentsTestState(void *data, ECSValue *retTestState)
{
    static const char *const IDS[] = {"others", "locked", "first.card:heading", "first.add", "first.count", "second.card:heading", "second.add", "more:heading", "deeper:heading", "third.add", "file", "shown", "plain", "short", "long", "longer"};
    Components *components = data;
    ECSValue *rects = nullptr, *counts = nullptr, *file = nullptr;
    ECSValue_SetTable(retTestState);
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rects", &rects));
    ECSValue_SetTable(rects);

    for (usz i = 0; i < COUNT(IDS); i++)
    {
        SHU_ReturnResult(SaveRect(components, rects, IDS[i]));
    }

    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "counts", &counts));
    ECSValue_SetTable(counts);

    for (usz i = 0; i < COUNT(components->counts); i++)
    {
        SHU_ReturnResult(SetNumber(counts, NAMES[i], components->counts[i]));
    }

    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "file", &file));
    SHU_ReturnResult(ECSValue_SetString(file, components->file));
    return SetNumber(retTestState, "before", components->before);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));

    const UiPanelTypeDesc desc = {
        .type =
            {
                .name = "panel",
                .title = "Components in C",
                .Create = ComponentsCreate,
                .Destroy = ComponentsDestroy,
                .TestState = ComponentsTestState,
            },
        .View = ComponentsView,
        .BeforeEvent = ComponentsBeforeEvent,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &desc));
}

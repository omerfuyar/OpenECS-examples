// The diagram of the states plugin, in C: the same boxes, arrows, ids and state as the Lua plugin in ../states. UI_BOARD's props hold the arrows, whose
// choice ui writes back as it writes a block's, and UI_CONNECTED takes what a drag from a box's edge made.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))

/// @brief The most states and events that the example holds; ui's board has no such limit.
#define MOST 32

static Ui UI_PLUGIN;

typedef struct State
{
    char name[16];
    f64 x;
    f64 y;
    bool chosen;
} State;

typedef struct Event
{
    char id[16]; // its name too
    char from[16];
    char to[16];
    char tooltip[64];
    bool chosen;
} Event;

typedef struct Diagram
{
    ECSPanel panel;
    f32 scale;
    State states[MOST];
    usz stateCount;
    Event events[MOST];
    usz eventCount;
    char opened[16];
    i32 made;
} Diagram;

static void AddState(Diagram *diagram, const char *name, f64 x, f64 y)
{
    if (diagram->stateCount < MOST)
    {
        State *state = &diagram->states[diagram->stateCount++];
        *state = (State){.x = x, .y = y};
        snprintf(state->name, sizeof(state->name), "%s", name);
    }
}

static void AddEvent(Diagram *diagram, const char *id, const char *from, const char *target)
{
    if (diagram->eventCount < MOST)
    {
        Event event = {0};
        snprintf(event.id, sizeof(event.id), "%s", id);
        snprintf(event.from, sizeof(event.from), "%s", from);
        snprintf(event.to, sizeof(event.to), "%s", target);
        snprintf(event.tooltip, sizeof(event.tooltip), "%s, from %s to %s", id, from, target);
        diagram->events[diagram->eventCount++] = event;
    }
}

static SHUResult DiagramCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    Diagram *diagram = calloc(1, sizeof(*diagram));

    if (diagram == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    diagram->panel = panel;
    diagram->scale = 1.0F;
    AddState(diagram, "closed", 80, 160);
    AddState(diagram, "open", 400, 160);
    AddState(diagram, "locked", 80, 352);
    AddEvent(diagram, "push", "closed", "open");
    AddEvent(diagram, "pull", "open", "closed");
    AddEvent(diagram, "lock", "closed", "locked");
    AddEvent(diagram, "knock", "closed", "closed");
    *retState = diagram;
    return SHUResult_Ok;
}

static void DiagramDestroy(void *data)
{
    free(data);
}

static bool IsChosen(const Diagram *diagram, const char *name)
{
    for (usz i = 0; i < diagram->stateCount; i++)
    {
        if (strcmp(diagram->states[i].name, name) == 0)
        {
            return diagram->states[i].chosen;
        }
    }

    return false;
}

// Delete takes the chosen boxes and arrows away, and the arrows of a box with it
static void Remove(Diagram *diagram)
{
    usz kept = 0;

    for (usz i = 0; i < diagram->eventCount; i++)
    {
        const Event event = diagram->events[i];

        if (!event.chosen && !IsChosen(diagram, event.from) && !IsChosen(diagram, event.to))
        {
            diagram->events[kept++] = event;
        }
    }

    diagram->eventCount = kept;
    kept = 0;

    for (usz i = 0; i < diagram->stateCount; i++)
    {
        const State state = diagram->states[i];

        if (!state.chosen)
        {
            diagram->states[kept++] = state;
        }
    }

    diagram->stateCount = kept;
    ECSPanel_Redraw(diagram->panel);
}

static void DiagramEvent(void *data, const ECSPanelEvent *event)
{
    if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "Delete") == 0)
    {
        Remove(data);
    }
}

// a drag from a box's edge makes an arrow to the box where it ends, the same one for a loop, or to a new box when it ends beside them
static void Connect(Diagram *diagram)
{
    const char *from = nullptr, *target = nullptr;
    f64 x = 0.0, y = 0.0;

    if (!UI_CONNECTED("board", &from, &target, &x, &y))
    {
        return;
    }

    char state[16], event[16];
    snprintf(event, sizeof(event), "event%d", ++diagram->made);
    snprintf(state, sizeof(state), "state%d", diagram->made);

    if (target == nullptr)
    {
        AddState(diagram, state, (f64)(i64)(x / 16 + 0.5) * 16, (f64)(i64)(y / 16 + 0.5) * 16);
        target = state;
    }

    AddEvent(diagram, event, from, target);
}

static void DiagramView(void *data, ECSSurface *surface)
{
    Diagram *diagram = data;
    diagram->scale = surface->scale;
    Connect(diagram);
    const char *opened = UI_OPENED_BLOCK("board");

    if (opened != nullptr)
    {
        snprintf(diagram->opened, sizeof(diagram->opened), "%s", opened);
    }

    UiArrow arrows[MOST + 1] = {0};

    for (usz i = 0; i < diagram->eventCount; i++)
    {
        Event *event = &diagram->events[i];
        arrows[i] = (UiArrow){.id = event->id, .from = event->from, .to = event->to, .label = event->id, .tooltip = event->tooltip, .chosen = &event->chosen};
    }

    UI_BOARD(nullptr, .id = "board", .arrows = arrows, .onConnect = true, .onOpen = true)
    {
        for (usz i = 0; i < diagram->stateCount; i++)
        {
            State *state = &diagram->states[i];

            // a block without a title is its children alone
            UI_BLOCK(&state->x, &state->y, &state->chosen, .id = state->name, .padding = 12)
            {
                UI_TEXT(state->name);
            }
        }
    }
}

static SHUResult AddTextTo(ECSValue *list, const char *text)
{
    ECSValue *item = nullptr;
    SHU_ReturnResult(ECSValue_AddListItem(list, &item));
    return ECSValue_SetString(item, text);
}

static SHUResult SetNumber(ECSValue *table, const char *name, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

static SHUResult SaveRect(const Diagram *diagram, ECSValue *rects, const char *id)
{
    static const char *const NAMES[] = {"x", "y", "width", "height"};
    const ECSValue *rect = UI_PLUGIN.functions.rect(diagram->panel, id);
    ECSValue *saved = nullptr;

    if (ECSValue_GetType(rect) != ECSValueType_Table)
    {
        return SHUResult_Ok;
    }

    SHU_ReturnResult(ECSValue_SetTableField(rects, id, &saved));
    ECSValue_SetTable(saved);

    for (usz i = 0; i < COUNT(NAMES); i++)
    {
        SHU_ReturnResult(SetNumber(saved, NAMES[i], ECSValue_GetNumber(ECSValue_GetTableField(rect, NAMES[i]), 0.0) * diagram->scale));
    }

    return SHUResult_Ok;
}

static int CompareTexts(const void *first, const void *second)
{
    return strcmp(*(const char *const *)first, *(const char *const *)second);
}

// the same as the Lua plugin saves, so the same checks read it
static SHUResult DiagramTestState(void *data, ECSValue *retTestState)
{
    Diagram *diagram = data;
    ECSValue_SetTable(retTestState);
    ECSValue *rects = nullptr, *places = nullptr, *chosen = nullptr, *events = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rects", &rects));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "places", &places));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "chosen", &chosen));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "events", &events));
    ECSValue_SetTable(rects);
    ECSValue_SetTable(places);
    ECSValue_SetTable(chosen);
    ECSValue_SetTable(events);
    SHU_ReturnResult(SaveRect(diagram, rects, "board"));
    const char *ids[2 * MOST];
    usz count = 0;

    for (usz i = 0; i < diagram->stateCount; i++)
    {
        const State *state = &diagram->states[i];
        ECSValue *place = nullptr;
        SHU_ReturnResult(SaveRect(diagram, rects, state->name));
        SHU_ReturnResult(ECSValue_SetTableField(places, state->name, &place));
        ECSValue_SetTable(place);
        SHU_ReturnResult(SetNumber(place, "x", state->x));
        SHU_ReturnResult(SetNumber(place, "y", state->y));

        if (state->chosen)
        {
            ids[count++] = state->name;
        }
    }

    for (usz i = 0; i < diagram->eventCount; i++)
    {
        const Event *event = &diagram->events[i];
        char text[64];
        snprintf(text, sizeof(text), "%s: %s>%s", event->id, event->from, event->to);
        SHU_ReturnResult(SaveRect(diagram, rects, event->id));
        SHU_ReturnResult(AddTextTo(events, text));

        if (event->chosen)
        {
            ids[count++] = event->id;
        }
    }

    qsort(ids, count, sizeof(ids[0]), CompareTexts);

    for (usz i = 0; i < count; i++)
    {
        SHU_ReturnResult(AddTextTo(chosen, ids[i]));
    }

    if (diagram->opened[0] != '\0')
    {
        ECSValue *opened = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "opened", &opened));
        SHU_ReturnResult(ECSValue_SetString(opened, diagram->opened));
    }

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));
    const UiPanelTypeDesc desc = {
        .type =
            {
                .name = "panel",
                .title = "States in C",
                .Create = DiagramCreate,
                .Destroy = DiagramDestroy,
                .Event = DiagramEvent,
                .TestState = DiagramTestState,
            },
        .View = DiagramView,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &desc));
}

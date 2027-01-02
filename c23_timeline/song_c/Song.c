// The song of the song plugin, in C: the same strip of time, marks, ids and state as the Lua plugin in ../song. UI_TIMELINE writes the time of a press on
// its ruler into the plugin's place, and where a drag puts a mark into the marks; onDraw is a function of the plugin that draws the song at each show.

#include "draw.h"
#include "gpu.h"
#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))

/// @brief How long the song is, in seconds.
#define LENGTH 90.0

/// @brief A bar of the drawn loudness, and the room to the next, in layout units.
#define BAR 3.0
#define STEP 4.0

static Ui UI_PLUGIN;
static DrawFunctions DRAW;
static GpuFunctions GPU;

typedef struct Song
{
    ECSPanel panel;
    f32 scale;
    f64 at; // where the song is, in seconds
    UiTimeMark marks[5];
    bool dragging; // the ruler is dragged
    bool drawn;
    i32 submitted; // how many drags of a mark ended
    char pressed[16];
} Song;

static SHUResult SongCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    Song *song = calloc(1, sizeof(*song));

    if (song == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *song = (Song){
        .panel = panel,
        .scale = 1.0F,
        .at = 30.0,
        // a list of marks ends with one without an id
        .marks = {{.id = "verse", .at = 10.0, .color = "accent"},
                  {.id = "chorus", .at = 40.0, .color = "info", .tooltip = "Where everybody sings"},
                  // its flag stands before its time, as it ends what is before it
                  {.id = "end", .at = 80.0, .before = true},
                  {.id = "start", .color = "textDim", .fixed = true}},
    };
    *retState = song;
    return SHUResult_Ok;
}

static void SongDestroy(void *data)
{
    free(data);
}

// how loud the song is at a time, from 0 to 1, which stands for a real song's sound
static f64 Loudness(f64 time)
{
    return 0.5 + 0.3 * sin(time * 0.7) * cos(time * 0.11) + 0.15 * sin(time * 9.1);
}

// the bars, each at its own time, so they stay on it while the view moves and zooms; the room clips them
static void DrawBars(void *user, ECSSurface *surface, const UiRoom *room)
{
    Song *song = user;
    song->drawn = true;
    ECSColor color = 0;
    (void)ECSColor_Parse("selected", &color);
    f64 every = STEP / room->zoom;

    for (i64 i = (i64)fmax(0.0, floor(room->left / every)); (f64)i * every < fmin(LENGTH, room->left + room->width / room->zoom); i++)
    {
        f64 time = (f64)i * every, height = Loudness(time) * room->height;
        f32 x = (f32)(room->x + (time - room->left) * room->zoom), y = (f32)(room->y + (room->height - height) / 2.0);

        if (surface->type == ECSSurfaceType_Gpu)
        {
            GPU.fill(surface, x, y, (f32)BAR, (f32)height, color);
        }
        else
        {
            DRAW.fill(surface, x, y, (f32)BAR, (f32)height, color);
        }
    }
}

static void SongView(void *data, ECSSurface *surface)
{
    Song *song = data;
    song->scale = surface->scale;

    UI_COLUMN(.grow = 1)
    {
        UI_ROW(.style = &UI_PLUGIN.styles.bar)
        {
            char time[32];
            snprintf(time, sizeof(time), "%.1f s of %d s", song->at, (i32)LENGTH);
            UI_TEXT(time, .id = "time");
        }

        bool dragging = false;

        if (UI_TIMELINE_DRAG(song->marks, &song->at, &dragging, .id = "strip", .length = LENGTH, .onDraw = DrawBars, .user = song))
        {
            song->dragging = dragging;
        }

        // the release of a mark's drag ends it, or Escape, which puts the mark back where it was
        if (UI_SUBMITTED("strip"))
        {
            song->submitted++;
        }

        const char *pressed = UI_SELECTED_MARK("strip");

        if (pressed != nullptr)
        {
            snprintf(song->pressed, sizeof(song->pressed), "%s", pressed);
        }
    }
}

// the room is the plugin's own, so a press in it comes here: it goes to its time too, which the room's place and zoom tell
static void SongEvent(void *data, const ECSPanelEvent *event)
{
    Song *song = data;

    if (event->type == ECSPanelEventType_PointerDown && event->pointer.button == 1)
    {
        f64 x = event->pointer.x / song->scale, y = event->pointer.y / song->scale;
        UiRoom room = Ui_RoomOf(UI_PLUGIN.functions.room(song->panel, "strip"));

        if (x >= room.x && x < room.x + room.width && y >= room.y && y < room.y + room.height)
        {
            song->at = fmax(0.0, fmin(LENGTH, room.left + (x - room.x) / room.zoom));
            ECSPanel_Redraw(song->panel);
        }
    }
    else if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "F") == 0)
    {
        UI_PLUGIN.functions.fit(song->panel, "strip", nullptr);
    }
}

static SHUResult SetNumber(ECSValue *table, const char *name, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

// saves a rectangle that ui gives, in the panel's pixels
static SHUResult SaveRect(const Song *song, ECSValue *rects, const char *name, const ECSValue *rect)
{
    static const char *const NAMES[] = {"x", "y", "width", "height"};
    ECSValue *saved = nullptr;

    if (ECSValue_GetType(rect) != ECSValueType_Table)
    {
        return SHUResult_Ok;
    }

    SHU_ReturnResult(ECSValue_SetTableField(rects, name, &saved));
    ECSValue_SetTable(saved);

    for (usz i = 0; i < COUNT(NAMES); i++)
    {
        SHU_ReturnResult(SetNumber(saved, NAMES[i], ECSValue_GetNumber(ECSValue_GetTableField(rect, NAMES[i]), 0.0) * song->scale));
    }

    return SHUResult_Ok;
}

// the same as the Lua plugin saves, so the same checks read it
static SHUResult SongTestState(void *data, ECSValue *retTestState)
{
    Song *song = data;
    ECSValue_SetTable(retTestState);
    ECSValue *rects = nullptr, *marks = nullptr, *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rects", &rects));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "marks", &marks));
    ECSValue_SetTable(rects);
    ECSValue_SetTable(marks);
    SHU_ReturnResult(SaveRect(song, rects, "strip", UI_PLUGIN.functions.rect(song->panel, "strip")));
    const ECSValue *room = UI_PLUGIN.functions.room(song->panel, "strip");

    if (ECSValue_GetType(room) == ECSValueType_Table)
    {
        SHU_ReturnResult(SetNumber(retTestState, "left", ECSValue_GetNumber(ECSValue_GetTableField(room, "left"), 0.0)));
        SHU_ReturnResult(SetNumber(retTestState, "zoom", ECSValue_GetNumber(ECSValue_GetTableField(room, "zoom"), 0.0) * song->scale));
        SHU_ReturnResult(SaveRect(song, rects, "room", room));
    }

    for (const UiTimeMark *mark = song->marks; mark->id != nullptr; mark++)
    {
        // a mark's flag has the strip's id and its own
        char id[32];
        snprintf(id, sizeof(id), "strip:%s", mark->id);
        SHU_ReturnResult(SaveRect(song, rects, mark->id, UI_PLUGIN.functions.rect(song->panel, id)));
        SHU_ReturnResult(SetNumber(marks, mark->id, mark->at));
    }

    SHU_ReturnResult(SetNumber(retTestState, "at", song->at));
    SHU_ReturnResult(SetNumber(retTestState, "submitted", song->submitted));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "dragging", &field));
    ECSValue_SetBool(field, song->dragging);
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "drawn", &field));
    ECSValue_SetBool(field, song->drawn);

    if (song->pressed[0] != '\0')
    {
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "pressed", &field));
        SHU_ReturnResult(ECSValue_SetString(field, song->pressed));
    }

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));
    SHU_ReturnResult(DrawFunctions_Get(plugin, &DRAW));
    SHU_ReturnResult(GpuFunctions_Get(plugin, &GPU));
    const UiPanelTypeDesc desc = {
        .type =
            {
                .name = "panel",
                .title = "Song in C",
                .Create = SongCreate,
                .Destroy = SongDestroy,
                .Event = SongEvent,
                .TestState = SongTestState,
            },
        .View = SongView,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &desc));
}

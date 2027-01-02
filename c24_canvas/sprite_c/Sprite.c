// The picture of the sprite plugin, in C: the same pixels, ids and state as the Lua plugin in ../sprite. UI_CANVAS moves and zooms the picture, its
// onDraw is a function of the plugin that draws the pixels, and ui's room says where they are, for a click.

#include "draw.h"
#include "gpu.h"
#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <math.h>
#include <stdlib.h>

#define WIDTH 10
#define HEIGHT 6

static Ui UI_PLUGIN;
static DrawFunctions DRAW;
static GpuFunctions GPU;

/// @brief The picture at first, a row a line: a heart.
static const char *const HEART[HEIGHT] = {
    "..##..##..",
    ".########.",
    ".########.",
    "..######..",
    "...####...",
    "....##....",
};

typedef struct Sprite
{
    ECSPanel panel;
    f32 scale;
    char pixels[HEIGHT][WIDTH + 1]; // '#' where a pixel is painted
} Sprite;

static SHUResult SpriteCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    Sprite *sprite = calloc(1, sizeof(*sprite));

    if (sprite == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    sprite->panel = panel;
    sprite->scale = 1.0F;

    for (usz row = 0; row < HEIGHT; row++)
    {
        memcpy(sprite->pixels[row], HEART[row], WIDTH);
    }

    *retState = sprite;
    return SHUResult_Ok;
}

static void SpriteDestroy(void *data)
{
    free(data);
}

static void Fill(ECSSurface *surface, f64 x, f64 y, f64 width, f64 height, const char *name)
{
    ECSColor color = 0;
    (void)ECSColor_Parse(name, &color);

    if (surface->type == ECSSurfaceType_Gpu)
    {
        GPU.fill(surface, (f32)x, (f32)y, (f32)width, (f32)height, color);
    }
    else
    {
        DRAW.fill(surface, (f32)x, (f32)y, (f32)width, (f32)height, color);
    }
}

// draws the pixels at the room's place and zoom: a pixel's left is at room->x + (column - room->left) * room->zoom
static void DrawPixels(void *user, ECSSurface *surface, const UiRoom *room)
{
    const Sprite *sprite = user;
    f64 left = room->x - room->left * room->zoom, top = room->y - room->top * room->zoom;
    Fill(surface, left, top, WIDTH * room->zoom, HEIGHT * room->zoom, "field");

    for (i32 row = 0; row < HEIGHT; row++)
    {
        for (i32 column = 0; column < WIDTH; column++)
        {
            if (sprite->pixels[row][column] == '#')
            {
                Fill(surface, left + column * room->zoom, top + row * room->zoom, room->zoom, room->zoom, "error");
            }
        }
    }
}

static void SpriteView(void *data, ECSSurface *surface)
{
    Sprite *sprite = data;
    sprite->scale = surface->scale;
    UI_CANVAS(nullptr, .id = "picture", .contentWidth = WIDTH, .contentHeight = HEIGHT, .fitZoom = 64, .maxZoom = 128, .onDraw = DrawPixels, .user = sprite);
}

// the presses that do not move the canvas are the plugin's: one on a pixel paints it, or takes it away
static void SpriteEvent(void *data, const ECSPanelEvent *event)
{
    Sprite *sprite = data;

    if (event->type == ECSPanelEventType_PointerDown && event->pointer.button == 1)
    {
        UiRoom room = Ui_RoomOf(UI_PLUGIN.functions.room(sprite->panel, "picture"));
        i32 column = (i32)floor((event->pointer.x / sprite->scale - room.x) / room.zoom + room.left);
        i32 row = (i32)floor((event->pointer.y / sprite->scale - room.y) / room.zoom + room.top);

        if (column >= 0 && column < WIDTH && row >= 0 && row < HEIGHT)
        {
            char *pixel = &sprite->pixels[row][column];
            *pixel = *pixel == '#' ? '.' : '#';
            ECSPanel_Redraw(sprite->panel);
        }
    }
    else if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "F") == 0)
    {
        UI_PLUGIN.functions.fit(sprite->panel, "picture", nullptr);
    }
}

static SHUResult SetNumber(ECSValue *table, const char *name, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

// the same as the Lua plugin saves, so the same checks read it
static SHUResult SpriteTestState(void *data, ECSValue *retTestState)
{
    Sprite *sprite = data;
    ECSValue_SetTable(retTestState);
    ECSValue *rows = nullptr, *saved = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rows", &rows));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "room", &saved));
    ECSValue_SetTable(rows);
    ECSValue_SetTable(saved);

    for (usz row = 0; row < HEIGHT; row++)
    {
        ECSValue *text = nullptr;
        SHU_ReturnResult(ECSValue_AddListItem(rows, &text));
        SHU_ReturnResult(ECSValue_SetString(text, sprite->pixels[row]));
    }

    UiRoom room = Ui_RoomOf(UI_PLUGIN.functions.room(sprite->panel, "picture"));
    SHU_ReturnResult(SetNumber(saved, "x", room.x * sprite->scale));
    SHU_ReturnResult(SetNumber(saved, "y", room.y * sprite->scale));
    SHU_ReturnResult(SetNumber(saved, "width", room.width * sprite->scale));
    SHU_ReturnResult(SetNumber(saved, "height", room.height * sprite->scale));
    SHU_ReturnResult(SetNumber(saved, "left", room.left));
    SHU_ReturnResult(SetNumber(saved, "top", room.top));
    return SetNumber(saved, "zoom", room.zoom * sprite->scale);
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
                .title = "Sprite in C",
                .Create = SpriteCreate,
                .Destroy = SpriteDestroy,
                .Event = SpriteEvent,
                .TestState = SpriteTestState,
            },
        .View = SpriteView,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &desc));
}

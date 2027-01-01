// The view of the look plugin, in C: a press, or F, locks the pointer to the panel with ECSPanel_LockPointer, the mouse then turns the view by how far it moves, past the screen's
// edges too, and the wheel zooms. Escape gives the pointer back with ECSPanel_UnlockPointer. The core gives it back too, whenever the user needs it elsewhere, and the panel hears
// PointerUnlocked, whatever ended the lock. W, A, S and D turn it too: the keys at their places on a US keyboard, so they lie together on every layout. It hides the pointer over it,
// as it shows where it looks in its middle.
// draw.h, which OpenECS --definitions writes (OpenECS DESIGN 10.10), gives the functions of the draw plugin.

#include "draw.h" // draw's functions; it includes OpenECS.h

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define LOOK_TURN 0.2f    // how many degrees the view turns for each pixel that the mouse moves
#define LOOK_NARROW 20.0f // the least degrees that the view shows across
#define LOOK_WIDE 120.0f  // the most
#define LOOK_STEEP 80.0f  // how many degrees the view looks up and down at most
#define LOOK_STEP 10.0f   // how many degrees a key turns it
#define LOOK_COLOR 0xFFECEFF4

/// @brief The functions of draw, which DrawFunctions_Get looks up, and its font of the interface.
static DrawFunctions DRAW;
static void *FONT;

typedef struct Look
{
    ECSPanel panel;
    f32 heading; // degrees right of north
    f32 pitch;   // degrees up
    f32 field;   // how many degrees the view shows across
    bool locked;
    i32 unlocks; // for the test: how often the lock ended, how often the pointer left, and the place of the last event that has one
    i32 leaves;
    f32 x;
    f32 y;
} Look;

static SHUResult LookCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;

    Look *look = calloc(1, sizeof(Look));

    if (look == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *look = (Look){.panel = panel, .field = 90.0f};
    ECSPanel_SetCursor(panel, ECSCursor_None);
    *retState = look;
    return SHUResult_Ok;
}

static void LookDestroy(void *data)
{
    free(data);
}

static void LookDraw(void *data, ECSSurface *surface, f64 seconds)
{
    static const char *const names[] = {"N", "E", "S", "W"};
    (void)seconds;
    Look *look = data;

    // in layout units
    f32 width = (f32)surface->width / surface->scale, height = (f32)surface->height / surface->scale;
    f32 perDegree = width / look->field;
    f32 horizon = height / 2.0f + look->pitch * perDegree;
    DRAW.fill(surface, 0.0f, 0.0f, width, height, 0xFF24344D);
    DRAW.fill(surface, 0.0f, horizon, width, height, 0xFF2C3A2C);

    // a line for every 15 degrees along the horizon
    for (i32 heading = 0; heading < 360; heading += 15)
    {
        char label[16];
        (void)snprintf(label, sizeof(label), "%d", (int)heading);
        f32 right = fmodf((f32)heading - look->heading + 540.0f, 360.0f) - 180.0f;
        f32 x = width / 2.0f + right * perDegree;
        DRAW.fill(surface, x, horizon - 8.0f, 1.0f, 16.0f, LOOK_COLOR);
        DRAW.text(surface, FONT, heading % 90 == 0 ? names[heading / 90] : label, x + 4.0f, horizon - 24.0f, 13.0f, LOOK_COLOR);
    }

    // the middle, where the view looks
    DRAW.fill(surface, width / 2.0f - 8.0f, height / 2.0f, 17.0f, 1.0f, LOOK_COLOR);
    DRAW.fill(surface, width / 2.0f, height / 2.0f - 8.0f, 1.0f, 17.0f, LOOK_COLOR);
    DRAW.text(surface, FONT, look->locked ? "Escape gives the pointer back" : "Press to look around", 12.0f, height - 28.0f, 13.0f, LOOK_COLOR);
}

/// @brief Turns the view by some degrees to the right and up.
static void LookTurn(Look *look, f32 right, f32 up)
{
    look->heading = fmodf(look->heading + fmodf(right, 360.0f) + 360.0f, 360.0f);
    look->pitch = fmaxf(-LOOK_STEEP, fminf(LOOK_STEEP, look->pitch + up));
}

/// @brief Turns the view by a key at the place of W, A, S or D on a US keyboard, whatever the layout types with it.
static void LookPress(Look *look, const char *place)
{
    const struct
    {
        const char *place;
        f32 right;
        f32 up;
    } keys[] = {{"W", 0.0f, LOOK_STEP}, {"A", -LOOK_STEP, 0.0f}, {"S", 0.0f, -LOOK_STEP}, {"D", LOOK_STEP, 0.0f}};

    for (usz i = 0; i < sizeof(keys) / sizeof(*keys); i++)
    {
        if (strcmp(place, keys[i].place) == 0)
        {
            LookTurn(look, keys[i].right, keys[i].up);
        }
    }
}

static void LookEvent(void *data, const ECSPanelEvent *event)
{
    Look *look = data;
    bool key = event->type == ECSPanelEventType_KeyDown;

    if (event->type == ECSPanelEventType_PointerDown || (key && strcmp(event->key.name, "F") == 0))
    {
        // it fails while the user needs the pointer elsewhere, such as for a divider that they drag, and does nothing while it is locked already
        look->locked = ECSPanel_LockPointer(look->panel) == SHUResult_Ok;
    }
    else if (key && strcmp(event->key.name, "Escape") == 0)
    {
        ECSPanel_UnlockPointer(look->panel);
    }
    else if (event->type == ECSPanelEventType_PointerMove && look->locked)
    {
        LookTurn(look, event->pointer.moveX * LOOK_TURN, -event->pointer.moveY * LOOK_TURN);
    }
    else if (key)
    {
        LookPress(look, event->key.place);
    }
    else if (event->type == ECSPanelEventType_Wheel && look->locked)
    {
        look->field = fmaxf(LOOK_NARROW, fminf(LOOK_WIDE, look->field - event->wheel.scrollY * 5.0f));
    }
    else if (event->type == ECSPanelEventType_PointerUnlocked)
    {
        // whatever ended the lock, ECSPanel_UnlockPointer too, so this is the only place that forgets it
        look->locked = false;
        look->unlocks++;
    }
    else if (event->type == ECSPanelEventType_PointerLeave)
    {
        look->leaves++;
    }

    if (event->type == ECSPanelEventType_PointerDown || event->type == ECSPanelEventType_PointerMove)
    {
        // it stays while the pointer is locked
        look->x = event->pointer.x;
        look->y = event->pointer.y;
    }

    ECSPanel_Redraw(look->panel);
}

// what a test reads of the panel
static SHUResult LookTestState(void *data, ECSValue *retTestState)
{
    const Look *look = data;
    const struct
    {
        const char *name;
        f64 value;
    } numbers[] = {{"heading", look->heading}, {"pitch", look->pitch}, {"field", look->field}, {"unlocks", look->unlocks}, {"leaves", look->leaves}, {"x", look->x}, {"y", look->y}};
    ECSValue *field = nullptr;
    ECSValue_SetTable(retTestState);
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "locked", &field));
    ECSValue_SetBool(field, look->locked);

    for (usz i = 0; i < sizeof(numbers) / sizeof(*numbers); i++)
    {
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, numbers[i].name, &field));
        ECSValue_SetNumber(field, numbers[i].value);
    }

    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "cursor", &field));
    SHU_ReturnResult(ECSValue_SetString(field, ECSPanel_GetCursor(look->panel) == ECSCursor_None ? "none" : "shown"));

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(DrawFunctions_Get(plugin, &DRAW));
    // an out argument is always given; the error stays nothing when there is a font
    const char *error = nullptr;
    FONT = DRAW.font("ui", &error);

    if (FONT == nullptr)
    {
        ECS_LogError(plugin, "Cannot make the font: %s", error);
        return SHUResult_ErrAllocation;
    }

    const ECSPanelTypeDesc view = {
        .name = "view",
        .title = "Look around in C",
        .Create = LookCreate,
        .Destroy = LookDestroy,
        .Draw = LookDraw,
        .Event = LookEvent,
        .TestState = LookTestState,
    };

    return ECSPanelType_Register(plugin, &view);
}

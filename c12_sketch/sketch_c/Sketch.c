// Sketch in C: canvases to draw on with the mouse, and a clock. The sketch_lua plugin does the same in Lua, so the two can be compared.

#include "OpenECS.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#pragma region Source Only

/// @brief Makes the full name of a name of this plugin, such as "sketch_c.canvas", to look it up; declaring takes the local name alone.
#define SKETCH_NAME(local) "sketch_c." local

/// @brief Colours a brush can have, in ARGB8888, and their names in the setting sketch_c.brushColor.
static const char *const SKETCH_COLOR_NAMES[] = {"white", "red", "green", "blue", "yellow", nullptr};
static const ECSColor SKETCH_COLORS[] = {0xFFECEFF4, 0xFFBF616A, 0xFFA3BE8C, 0xFF5E81AC, 0xFFEBCB8B};
#define SKETCH_BACKGROUND 0xFF2E3440

// the brush chip at the canvas's top left, in its surface pixels: a square in the brush's colour, a control that opens the canvas's menu, which
// the core's grip does not cover (ECSPanel_SetControls)
static const ECSRect SKETCH_CHIP = {8.0f, 2.0f, 20.0f, 20.0f};
#define SKETCH_CLOCK_HAND 0xFF88C0D0

/// @brief The clipboard type of strokes; both sketch plugins use it, so strokes copied in one paste into the other.
#define SKETCH_CLIPBOARD_TYPE "application/x-openecs-strokes"

/// @brief Version of the saved state of a canvas, and of the plugin's own state.
#define SKETCH_STATE_VERSION 1

/// @brief Smallest and largest brush.
#define SKETCH_MIN_SIZE 1
#define SKETCH_MAX_SIZE 64

/// @brief The type of sketch_c.stats, as callers look it up: int(out value).
typedef i32 (*SketchStatsFunction)(ECSValue *retStats);

/// @brief A brush that services hand out as a handle<sketch_c.brush>. Lua's handle and each canvas that uses it hold a reference.
typedef struct SketchBrush
{
    i32 size;
    u32 color;
    u32 references;
} SketchBrush;

/// @brief One stroke: its brush and the points the pointer passed, as x, y pairs in surface pixels.
typedef struct SketchStroke
{
    i32 size;
    u32 color;
    f32 *points;
    usz count; // numbers in points: two per point
    usz capacity;
} SketchStroke;

/// @brief A canvas panel.
typedef struct SketchCanvas
{
    ECSPanel panel;
    SketchStroke *strokes;
    usz strokeCount;
    usz strokeCapacity;
    bool drawing;       // the main button is held, and the last stroke grows
    bool unsaved;       // changed since the last save
    usz changes;        // changes since the last save, which the canvas's badge shows
    SketchBrush *brush; // a brush from sketch_c.useBrush, or nullptr for the settings' brush
    i32 width;          // size of the last surface, for exporting
    i32 height;
    ECSTimer reminder;
    bool painted;       // the surface's pixels show the strokes up to paintedStrokes and paintedPoints; false after a clear
    usz paintedStrokes; // the strokes painted
    usz paintedPoints;  // the numbers of the last stroke's points painted
} SketchCanvas;

/// @brief A clock panel: a hand that turns once a minute.
typedef struct SketchClock
{
    ECSPanel panel;
    f64 time;
    i64 shownSeconds; // the seconds its title shows
} SketchClock;

/// @brief A canvas being exported in the background: a copy of what it needs, so the canvas may close meanwhile.
typedef struct SketchExportJob
{
    char *path;
    u32 panelID;
    i32 width;
    i32 height;
    SketchStroke *strokes;
    usz strokeCount;
    bool written;
} SketchExportJob;

/// @brief A callback of sketch_c.eachCanvas: a canvas and its number of strokes.
typedef void (*SketchCanvasFunction)(ECSPanel panel, i32 strokes);

/// @brief The type of sketch_c.eachCanvas, as callers look it up: int(fn<void(handle<ecs.panel>, int)>).
typedef i32 (*SketchEachCanvasFunction)(SketchCanvasFunction function);

static struct
{
    ECSPlugin plugin;
    SketchCanvas **canvases; // every open canvas, to find a canvas from its panel
    usz canvasCount;
    usz canvasCapacity;
    i64 openCanvases; // counted from the core's events
    i64 total;        // strokes drawn in every session; the plugin's own state
    i64 saves;        // canvases saved in every session; the plugin's own state
    u8 *pixels;       // the buffer sketch_c.pixels returned last; valid until its next call
    ECSTimer statsTimer;
    SketchEachCanvasFunction eachCanvas; // sketch_c.eachCanvas, through its lookup
    bool highlighting;                   // the brush is yellow for this run, in the settings' run layer
} SKETCH = {0};

#pragma region Strokes

static bool SketchGrow(void **items, usz *capacity, usz needed, usz itemSize)
{
    if (needed <= *capacity)
    {
        return true;
    }

    usz grown = *capacity == 0 ? 8 : *capacity * 2;
    grown = grown < needed ? needed : grown;
    void *moved = realloc(*items, grown * itemSize);

    if (moved == nullptr)
    {
        return false;
    }

    *items = moved;
    *capacity = grown;
    return true;
}

static bool SketchStrokeAddPoint(SketchStroke *stroke, f32 x, f32 y)
{
    if (!SketchGrow((void **)&stroke->points, &stroke->capacity, stroke->count + 2, sizeof(f32)))
    {
        return false;
    }

    stroke->points[stroke->count++] = x;
    stroke->points[stroke->count++] = y;
    return true;
}

/// @brief Adds an empty stroke to a list of strokes.
static SketchStroke *SketchAddStroke(SketchStroke **strokes, usz *count, usz *capacity, i32 size, u32 color)
{
    if (!SketchGrow((void **)strokes, capacity, *count + 1, sizeof(SketchStroke)))
    {
        return nullptr;
    }

    SketchStroke *stroke = &(*strokes)[(*count)++];
    *stroke = (SketchStroke){.size = size, .color = color};
    return stroke;
}

static void SketchFreeStrokes(SketchStroke *strokes, usz count)
{
    for (usz i = 0; i < count; i++)
    {
        free(strokes[i].points);
    }

    free(strokes);
}

/// @brief Pixels to paint into, and the rectangle around what was painted.
typedef struct SketchTarget
{
    u32 *pixels;
    i32 width;
    i32 height;
    usz stride; // pixels from one row to the next
    i32 left;   // the painted rectangle; right < left while nothing is painted
    i32 top;
    i32 right;
    i32 bottom;
} SketchTarget;

/// @brief Paints a filled circle, clipped to the pixels.
static void SketchDab(SketchTarget *target, f32 centerX, f32 centerY, i32 size, u32 color)
{
    f32 radius = (f32)size / 2.0f;
    i32 left = (i32)floorf(centerX - radius);
    i32 top = (i32)floorf(centerY - radius);
    i32 right = (i32)ceilf(centerX + radius);
    i32 bottom = (i32)ceilf(centerY + radius);
    left = left < 0 ? 0 : left;
    top = top < 0 ? 0 : top;
    right = right >= target->width ? target->width - 1 : right;
    bottom = bottom >= target->height ? target->height - 1 : bottom;

    for (i32 y = top; y <= bottom; y++)
    {
        for (i32 x = left; x <= right; x++)
        {
            f32 offsetX = (f32)x + 0.5f - centerX;
            f32 offsetY = (f32)y + 0.5f - centerY;

            if (offsetX * offsetX + offsetY * offsetY <= radius * radius)
            {
                target->pixels[(usz)y * target->stride + (usz)x] = color;
            }
        }
    }

    if (left > right || top > bottom)
    {
        return;
    }

    if (target->right < target->left)
    {
        target->left = left;
        target->top = top;
        target->right = right;
        target->bottom = bottom;
        return;
    }

    target->left = left < target->left ? left : target->left;
    target->top = top < target->top ? top : target->top;
    target->right = right > target->right ? right : target->right;
    target->bottom = bottom > target->bottom ? bottom : target->bottom;
}

/// @brief Paints strokes over what the pixels show: dabs at every point, and between points every half brush. It starts at the stroke from,
/// and in that stroke at the number first of its points, so a draw paints only what is new.
static void SketchPaintFrom(SketchTarget *target, const SketchStroke *strokes, usz count, usz from, usz first)
{
    for (usz i = from; i < count; i++)
    {
        const SketchStroke *stroke = &strokes[i];
        f32 step = stroke->size > 2 ? (f32)stroke->size / 2.0f : 1.0f;

        for (usz j = i == from ? first : 0; j + 1 < stroke->count; j += 2)
        {
            f32 x = stroke->points[j];
            f32 y = stroke->points[j + 1];
            SketchDab(target, x, y, stroke->size, stroke->color);

            if (j + 3 < stroke->count)
            {
                f32 deltaX = stroke->points[j + 2] - x;
                f32 deltaY = stroke->points[j + 3] - y;
                i32 steps = (i32)(sqrtf(deltaX * deltaX + deltaY * deltaY) / step);

                for (i32 k = 1; k < steps; k++)
                {
                    SketchDab(target, x + deltaX * (f32)k / (f32)steps, y + deltaY * (f32)k / (f32)steps, stroke->size, stroke->color);
                }
            }
        }
    }
}

/// @brief Paints strokes over a background into tightly packed pixels.
static void SketchPaint(u32 *pixels, i32 width, i32 height, const SketchStroke *strokes, usz count)
{
    for (usz i = 0; i < (usz)width * (usz)height; i++)
    {
        pixels[i] = SKETCH_BACKGROUND;
    }

    SketchTarget target = {pixels, width, height, (usz)width, 0, 0, -1, -1};
    SketchPaintFrom(&target, strokes, count, 0, 0);
}

/// @brief Writes strokes as text, one stroke per line: "size color x y x y ...". The clipboard uses it.
static char *SketchStrokesToText(const SketchStroke *strokes, usz count)
{
    usz length = 1;

    for (usz i = 0; i < count; i++)
    {
        length += 32 + strokes[i].count * 16;
    }

    char *text = malloc(length);

    if (text == nullptr)
    {
        return nullptr;
    }

    usz used = 0;
    text[0] = '\0';

    for (usz i = 0; i < count; i++)
    {
        used += (usz)snprintf(text + used, length - used, "%d %u", strokes[i].size, strokes[i].color);

        for (usz j = 0; j < strokes[i].count; j++)
        {
            used += (usz)snprintf(text + used, length - used, " %.1f", (double)strokes[i].points[j]);
        }

        used += (usz)snprintf(text + used, length - used, "\n");
    }

    return text;
}

/// @brief Reads strokes written by SketchStrokesToText and adds them to a canvas.
/// @return Number of strokes read.
static usz SketchStrokesFromText(SketchCanvas *canvas, SHUSliceView bytes)
{
    usz added = 0;
    const char *text = bytes.data;
    const char *end = text + bytes.size;

    while (text < end)
    {
        const char *lineEnd = memchr(text, '\n', (usz)(end - text));
        lineEnd = lineEnd == nullptr ? end : lineEnd;

        char *cursor = nullptr;
        long size = strtol(text, &cursor, 10);
        unsigned long color = cursor < lineEnd ? strtoul(cursor, &cursor, 10) : 0;

        if (cursor < lineEnd && size >= SKETCH_MIN_SIZE && size <= SKETCH_MAX_SIZE)
        {
            SketchStroke *stroke = SketchAddStroke(&canvas->strokes, &canvas->strokeCount, &canvas->strokeCapacity, (i32)size, (u32)color);

            while (stroke != nullptr && cursor < lineEnd)
            {
                char *next = nullptr;
                f32 x = strtof(cursor, &next);
                f32 y = next < lineEnd ? strtof(next, &next) : 0.0f;

                if (next == cursor || next > lineEnd || !SketchStrokeAddPoint(stroke, x, y))
                {
                    break;
                }

                cursor = next;
            }

            added += stroke != nullptr ? 1 : 0;
        }

        text = lineEnd + 1;
    }

    return added;
}

#pragma endregion Strokes

#pragma region Canvas

static SketchCanvas *SketchFindCanvas(ECSPanel panel)
{
    for (usz i = 0; i < SKETCH.canvasCount; i++)
    {
        if (SKETCH.canvases[i]->panel == panel)
        {
            return SKETCH.canvases[i];
        }
    }

    ECS_LogWarn(SKETCH.plugin, "That panel is not a sketch_c canvas.");
    return nullptr;
}

/// @brief The brush's size, which the setting's limits keep within the sizes a brush may have.
static i32 SketchSettingSize(void)
{
    return (i32)ECSValue_GetInteger(ECSSetting_Get(SKETCH_NAME("brushSize")), 6);
}

static u32 SketchSettingColor(void)
{
    const char *name = ECSValue_GetString(ECSSetting_Get(SKETCH_NAME("brushColor")), "white");

    for (usz i = 0; SKETCH_COLOR_NAMES[i] != nullptr; i++)
    {
        if (strcmp(SKETCH_COLOR_NAMES[i], name) == 0)
        {
            return SKETCH_COLORS[i];
        }
    }

    return SKETCH_COLORS[0];
}

/// @brief Shows the number of strokes in the canvas's title.
static void SketchCanvasTitle(SketchCanvas *canvas)
{
    char title[64];
    snprintf(title, sizeof(title), "C canvas (%zu)", canvas->strokeCount);
    ECSPanel_SetTitle(canvas->panel, title);
}

/// @brief Shows how many changes the canvas has since its last save in a badge after its title, in the theme's warning colour; none once it is saved.
static void SketchCanvasBadge(SketchCanvas *canvas)
{
    char badge[32] = "";
    ECSColor color = 0;
    (void)ECSColor_Parse("warning", &color);

    if (canvas->changes > 0)
    {
        snprintf(badge, sizeof(badge), "%zu", canvas->changes);
    }

    ECSPanel_SetBadge(canvas->panel, badge, color);
}

/// @brief Marks a canvas changed: unsaved, retitled, badged and redrawn.
static void SketchCanvasChanged(SketchCanvas *canvas)
{
    canvas->unsaved = true;
    canvas->changes++;
    ECSPanel_SetUnsaved(canvas->panel, true);
    SketchCanvasTitle(canvas);
    SketchCanvasBadge(canvas);
    ECSPanel_Redraw(canvas->panel);
}

static void SketchReleaseBrush(SketchBrush *brush)
{
    if (brush != nullptr && --brush->references == 0)
    {
        free(brush);
    }
}

/// @brief Reminds the user of unsaved strokes; a panel timer, so it stops when the canvas closes.
static void SketchCanvasRemind(void *data)
{
    SketchCanvas *canvas = data;

    if (canvas->unsaved)
    {
        ECS_LogInfo(SKETCH.plugin, "%s has unsaved strokes.", ECSPanel_GetTitle(canvas->panel));
    }
}

static SHUResult SketchCanvasCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    SketchCanvas *state = calloc(1, sizeof(SketchCanvas));

    if (state == nullptr || !SketchGrow((void **)&SKETCH.canvases, &SKETCH.canvasCapacity, SKETCH.canvasCount + 1, sizeof(SketchCanvas *)))
    {
        free(state);
        return SHUResult_ErrAllocation;
    }

    state->panel = panel;

    // strokes = { { size = 6, color = 0xFFECEFF4, points = { x, y, ... } }, ... }; older versions are not read
    const ECSValue *strokes = version == SKETCH_STATE_VERSION ? ECSValue_GetTableField(savedState, "strokes") : nullptr;

    for (usz i = 0; i < ECSValue_GetListCount(strokes); i++)
    {
        const ECSValue *saved = ECSValue_GetListItem(strokes, i);
        const ECSValue *points = ECSValue_GetTableField(saved, "points");
        i64 size = ECSValue_GetInteger(ECSValue_GetTableField(saved, "size"), 6);
        SketchStroke *stroke = SketchAddStroke(&state->strokes, &state->strokeCount, &state->strokeCapacity, (i32)size, (u32)ECSValue_GetInteger(ECSValue_GetTableField(saved, "color"), SKETCH_COLORS[0]));

        for (usz j = 0; stroke != nullptr && j + 1 < ECSValue_GetListCount(points); j += 2)
        {
            SketchStrokeAddPoint(stroke, (f32)ECSValue_GetNumber(ECSValue_GetListItem(points, j), 0.0), (f32)ECSValue_GetNumber(ECSValue_GetListItem(points, j + 1), 0.0));
        }
    }

    SKETCH.canvases[SKETCH.canvasCount++] = state;
    SketchCanvasTitle(state);

    // a canvas takes strokes dragged from a canvas, text in their format, and files of it
    const char *accepted[] = {SKETCH_CLIPBOARD_TYPE, "text", "file-list"};

    if (ECSPanel_AcceptDrops(panel, accepted, sizeof(accepted) / sizeof(*accepted)))
    {
        ECS_LogWarn(SKETCH.plugin, "A canvas cannot take dropped strokes.");
    }

    ECSPanel_SetControls(panel, &SKETCH_CHIP, 1);

    if (ECSTimer_Start(SKETCH.plugin, &state->reminder, ECSValue_GetNumber(ECSSetting_Get(SKETCH_NAME("reminderSeconds")), 30.0), true, SketchCanvasRemind, state))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot start a canvas's reminder.");
    }

    *retState = state;
    return SHUResult_Ok;
}

static void SketchCanvasDestroy(void *data)
{
    SketchCanvas *state = data;

    for (usz i = 0; i < SKETCH.canvasCount; i++)
    {
        if (SKETCH.canvases[i] == state)
        {
            SKETCH.canvases[i] = SKETCH.canvases[--SKETCH.canvasCount];
            break;
        }
    }

    // the plugin owns the canvas's timer, so the canvas stops it
    ECSTimer_Stop(&state->reminder);
    SketchReleaseBrush(state->brush);
    SketchFreeStrokes(state->strokes, state->strokeCount);
    free(state);
}

/// @brief Paints the brush chip in the colour of the canvas's brush.
static void SketchPaintChip(ECSSurface *surface, const SketchCanvas *state)
{
    u32 color = state->brush != nullptr ? state->brush->color : SketchSettingColor();
    ECSSurface_Fill(surface, (i32)SKETCH_CHIP.x, (i32)SKETCH_CHIP.y, (i32)SKETCH_CHIP.width, (i32)SKETCH_CHIP.height, color);
}

/// @brief Paints the brush chip again, over what a draw painted, and adds its rectangle to the painted one.
static void SketchRepaintChip(ECSSurface *surface, const SketchCanvas *state, SketchTarget *target)
{
    SketchPaintChip(surface, state);
    i32 right = (i32)(SKETCH_CHIP.x + SKETCH_CHIP.width) - 1;
    i32 bottom = (i32)(SKETCH_CHIP.y + SKETCH_CHIP.height) - 1;
    target->left = target->left < (i32)SKETCH_CHIP.x ? target->left : (i32)SKETCH_CHIP.x;
    target->top = target->top < (i32)SKETCH_CHIP.y ? target->top : (i32)SKETCH_CHIP.y;
    target->right = target->right > right ? target->right : right;
    target->bottom = target->bottom > bottom ? target->bottom : bottom;
}

static void SketchCanvasDraw(void *data, ECSSurface *surface, f64 seconds)
{
    (void)seconds;
    SketchCanvas *state = data;
    state->width = surface->width;
    state->height = surface->height;

    // the surface's rows may be padded, so a row is pitch bytes apart
    SketchTarget target = {(u32 *)surface->pixels.data, surface->width, surface->height, (usz)surface->pitch / sizeof(u32), 0, 0, -1, -1};

    // the surface keeps the last picture while its size stays the same, so while the strokes only grew, the draw paints from the last point
    // it painted, and tells the core the rectangle it changed, which is all the core shows again
    if (surface->kept && state->painted && state->strokeCount >= state->paintedStrokes)
    {
        usz from = state->paintedStrokes > 0 ? state->paintedStrokes - 1 : 0;
        usz first = state->paintedStrokes > 0 && state->paintedPoints >= 2 ? state->paintedPoints - 2 : 0;
        SketchPaintFrom(&target, state->strokes, state->strokeCount, from, first);
        bool any = target.right >= target.left;

        // the chip is painted again over a new stroke, and its rectangle changed with it
        if (any)
        {
            SketchRepaintChip(surface, state, &target);
        }

        ECSSurface_Changed(surface, target.left, target.top, any ? target.right - target.left + 1 : 0, any ? target.bottom - target.top + 1 : 0);
    }
    else
    {
        ECSSurface_Fill(surface, 0, 0, surface->width, surface->height, SKETCH_BACKGROUND);
        SketchPaintFrom(&target, state->strokes, state->strokeCount, 0, 0);
        SketchPaintChip(surface, state);
    }

    state->painted = true;
    state->paintedStrokes = state->strokeCount;
    state->paintedPoints = state->strokeCount > 0 ? state->strokes[state->strokeCount - 1].count : 0;
}

/// @brief Tells subscribers that a canvas has a new stroke.
static void SketchEmitStroke(SketchCanvas *canvas)
{
    ECSValue *value = nullptr;
    ECSValue *field = nullptr;

    if (ECSValue_Create(&value))
    {
        return;
    }

    if (ECSValue_SetTableField(value, "panel", &field) == SHUResult_Ok)
    {
        ECSValue_SetInteger(field, ECSPanel_GetID(canvas->panel));
    }

    if (ECSValue_SetTableField(value, "strokes", &field) == SHUResult_Ok)
    {
        ECSValue_SetInteger(field, (i64)canvas->strokeCount);
    }

    if (ECSEvent_Emit(SKETCH.plugin, SKETCH_NAME("strokeAdded"), value))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot emit sketch_c.strokeAdded.");
    }

    ECSValue_Destroy(&value);
}

/// @brief Reads a whole file, ending it with a zero, because strtol reads the strokes.
/// @return The text, or nullptr. Free it with free.
static char *SketchReadFile(const char *path, usz *retSize)
{
    FILE *file = fopen(path, "rb");
    char *text = nullptr;
    long size = -1;

    if (file != nullptr && fseek(file, 0, SEEK_END) == 0 && (size = ftell(file)) >= 0 && fseek(file, 0, SEEK_SET) == 0)
    {
        text = malloc((size_t)size + 1);
        size = text != nullptr ? (long)fread(text, 1, (size_t)size, file) : -1;
    }

    if (file != nullptr)
    {
        fclose(file);
    }

    if (size < 0)
    {
        free(text);
        return nullptr;
    }

    text[size] = '\0';
    *retSize = (usz)size;
    return text;
}

/// @brief Starts dragging a canvas's strokes, in the text format of copy.
static void SketchDragStrokes(SketchCanvas *canvas)
{
    char *text = SketchStrokesToText(canvas->strokes, canvas->strokeCount);
    ECSValue *value = nullptr;

    if (text == nullptr || ECSValue_Create(&value) || ECSValue_SetString(value, text) || ECSPanel_StartDrag(canvas->panel, SKETCH_CLIPBOARD_TYPE, value))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot drag the strokes.");
    }

    ECSValue_Destroy(&value);
    free(text);
}

/// @brief Adds dropped strokes to a canvas: strokes or text in the format of copy, or the strokes of each dropped file.
static void SketchCanvasDrop(SketchCanvas *canvas, ECSDropData data)
{
    const ECSValue *value = ECSDropData_GetValue(data);
    usz added = 0;

    if (strcmp(ECSDropData_GetType(data), "file-list") == 0)
    {
        for (usz i = 0; i < ECSValue_GetListCount(value); i++)
        {
            usz size = 0;
            char *text = SketchReadFile(ECSValue_GetString(ECSValue_GetListItem(value, i), ""), &size);
            added += text != nullptr ? SketchStrokesFromText(canvas, (SHUSliceView){.data = text, .size = size}) : 0;
            free(text);
        }
    }
    else
    {
        const char *text = ECSValue_GetString(value, "");
        added = SketchStrokesFromText(canvas, (SHUSliceView){.data = text, .size = strlen(text)});
    }

    ECS_LogInfo(SKETCH.plugin, "Dropped %zu strokes.", added);

    if (added > 0)
    {
        SketchCanvasChanged(canvas);
    }
}

/// @brief Starts a stroke where the left button presses the canvas; with Shift, the press drags the canvas's strokes, in the text format of copy.
static void SketchCanvasPress(SketchCanvas *canvas, const ECSPanelEvent *event)
{
    // a right press, or a left one on the brush chip, opens the core's menu at the pointer, with the canvas's own functions, which run on it; an
    // entry without a label shows its function's description and keys. The menu takes the release, and the canvas still gets its PointerUp
    f32 x = event->pointer.x;
    f32 y = event->pointer.y;
    bool chip = x >= SKETCH_CHIP.x && x < SKETCH_CHIP.x + SKETCH_CHIP.width && y >= SKETCH_CHIP.y && y < SKETCH_CHIP.y + SKETCH_CHIP.height;

    if (event->pointer.button == 3 || (event->pointer.button == 1 && chip))
    {
        const ECSMenuEntry entries[] = {{.function = SKETCH_NAME("clear")}, {.function = SKETCH_NAME("export")}};
        if (ECSPanel_OpenMenu(canvas->panel, entries, sizeof(entries) / sizeof(entries[0])) != SHUResult_Ok)
        {
            ECS_LogWarn(SKETCH.plugin, "Cannot open the canvas's menu.");
        }

        return;
    }

    if (event->pointer.button != 1)
    {
        return;
    }

    if ((event->modifiers & (u32)ECSModifier_Shift) != 0)
    {
        SketchDragStrokes(canvas);
        return;
    }

    i32 size = canvas->brush != nullptr ? canvas->brush->size : SketchSettingSize();
    u32 color = canvas->brush != nullptr ? canvas->brush->color : SketchSettingColor();
    SketchStroke *stroke = SketchAddStroke(&canvas->strokes, &canvas->strokeCount, &canvas->strokeCapacity, size, color);
    canvas->drawing = stroke != nullptr && SketchStrokeAddPoint(stroke, event->pointer.x, event->pointer.y);
    ECSPanel_Redraw(canvas->panel);
}

/// @brief Makes the brush size setting a step bigger or smaller, within the sizes a brush may have.
static void SketchStepBrushSize(i32 step)
{
    ECSValue *size = nullptr;

    if (ECSValue_Create(&size))
    {
        return;
    }

    i32 next = SketchSettingSize() + step;
    next = next < SKETCH_MIN_SIZE ? SKETCH_MIN_SIZE : next;
    next = next > SKETCH_MAX_SIZE ? SKETCH_MAX_SIZE : next;
    ECSValue_SetInteger(size, next);

    if (ECSSetting_Set(SKETCH_NAME("brushSize"), size))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot change the brush size.");
    }

    ECSValue_Destroy(&size);
}

static void SketchCanvasEvent(void *data, const ECSPanelEvent *event)
{
    SketchCanvas *state = data;

    switch (event->type)
    {
    case ECSPanelEventType_PointerDown:
        SketchCanvasPress(state, event);
        break;

    case ECSPanelEventType_PointerMove:
        if (state->drawing && SketchStrokeAddPoint(&state->strokes[state->strokeCount - 1], event->pointer.x, event->pointer.y))
        {
            ECSPanel_Redraw(state->panel);
        }
        break;

    case ECSPanelEventType_PointerUp:
        if (state->drawing)
        {
            state->drawing = false;
            SketchCanvasChanged(state);
            SketchEmitStroke(state);
        }
        break;

    case ECSPanelEventType_Wheel:
        // the wheel changes the setting, so every canvas and the settings window see the new size; a wheel across, as Shift gives, does not
        if (event->wheel.scrollY != 0.0f)
        {
            SketchStepBrushSize(event->wheel.scrollY > 0.0f ? 1 : -1);
        }
        break;

    case ECSPanelEventType_Focused:
    case ECSPanelEventType_Unfocused:
        ECS_LogDebug(SKETCH.plugin, "%s is %s.", ECSPanel_GetTitle(state->panel), event->type == ECSPanelEventType_Focused ? "focused" : "unfocused");
        break;

    case ECSPanelEventType_Shown:
    case ECSPanelEventType_Resized:
        ECS_LogDebug(SKETCH.plugin, "%s is %s at %.0fx%.0f.", ECSPanel_GetTitle(state->panel), event->type == ECSPanelEventType_Shown ? "shown" : "resized", (double)event->size.width, (double)event->size.height);
        break;

    case ECSPanelEventType_Hidden:
        ECS_LogDebug(SKETCH.plugin, "%s is hidden.", ECSPanel_GetTitle(state->panel));
        break;

    case ECSPanelEventType_Drop:
        SketchCanvasDrop(state, event->drop.data);
        break;

    default:
        break;
    }
}

static SHUResult SketchCanvasSaveState(void *data, ECSValue *retSavedState)
{
    SketchCanvas *state = data;
    ECSValue *strokes = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retSavedState, "strokes", &strokes));
    ECSValue_SetTable(strokes);

    for (usz i = 0; i < state->strokeCount; i++)
    {
        const SketchStroke *stroke = &state->strokes[i];
        ECSValue *saved = nullptr;
        ECSValue *field = nullptr;
        ECSValue *points = nullptr;

        SHU_ReturnResult(ECSValue_AddListItem(strokes, &saved));
        SHU_ReturnResult(ECSValue_SetTableField(saved, "size", &field));
        ECSValue_SetInteger(field, stroke->size);
        SHU_ReturnResult(ECSValue_SetTableField(saved, "color", &field));
        ECSValue_SetInteger(field, stroke->color);
        SHU_ReturnResult(ECSValue_SetTableField(saved, "points", &points));
        ECSValue_SetTable(points);

        for (usz j = 0; j < stroke->count; j++)
        {
            SHU_ReturnResult(ECSValue_AddListItem(points, &field));
            ECSValue_SetNumber(field, stroke->points[j]);
        }
    }

    return SHUResult_Ok;
}

/// @brief Saves a canvas's unsaved work. Its strokes are already in its saved state, so saving only counts it.
static SHUResult SketchCanvasSave(void *data)
{
    SketchCanvas *state = data;
    state->unsaved = false;
    state->changes = 0;
    SKETCH.saves++;
    ECSPanel_SetUnsaved(state->panel, false);
    SketchCanvasBadge(state);
    ECS_LogInfo(SKETCH.plugin, "%s is saved.", ECSPanel_GetTitle(state->panel));
    return SHUResult_Ok;
}

#pragma endregion Canvas

#pragma region Clock

static SHUResult SketchClockCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;

    SketchClock *state = calloc(1, sizeof(SketchClock));

    if (state == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    state->panel = panel;
    state->shownSeconds = -1;
    *retState = state;
    return SHUResult_Ok;
}

static void SketchClockDestroy(void *state)
{
    free(state);
}

/// @brief Draws a dark face with twelve marks and a hand that turns once a minute; a continuous panel, so it is drawn every frame.
static void SketchClockDraw(void *data, ECSSurface *surface, f64 seconds)
{
    SketchClock *state = data;
    state->time += seconds;

    ECSSurface_Fill(surface, 0, 0, surface->width, surface->height, SKETCH_BACKGROUND);

    f32 centerX = (f32)surface->width / 2.0f;
    f32 centerY = (f32)surface->height / 2.0f;
    f32 radius = (centerX < centerY ? centerX : centerY) * 0.8f;
    u32 *pixels = surface->pixels.data;
    i32 stride = surface->pitch / 4;

    // the marks and the hand are dabs along lines from the centre
    for (i32 mark = 0; mark < 12; mark++)
    {
        f32 angle = (f32)mark * 3.14159265f / 6.0f;
        f32 x = centerX + sinf(angle) * radius;
        f32 y = centerY - cosf(angle) * radius;

        for (i32 offsetY = -2; offsetY <= 2; offsetY++)
        {
            for (i32 offsetX = -2; offsetX <= 2; offsetX++)
            {
                i32 pixelX = (i32)x + offsetX;
                i32 pixelY = (i32)y + offsetY;

                if (pixelX >= 0 && pixelY >= 0 && pixelX < surface->width && pixelY < surface->height)
                {
                    pixels[pixelY * stride + pixelX] = SKETCH_COLORS[0];
                }
            }
        }
    }

    f32 angle = (f32)(fmod(state->time, 60.0) / 60.0 * 2.0 * 3.14159265);

    for (i32 step = 0; (f32)step < radius; step++)
    {
        f32 distance = (f32)step;
        i32 pixelX = (i32)(centerX + sinf(angle) * distance);
        i32 pixelY = (i32)(centerY - cosf(angle) * distance);

        if (pixelX >= 0 && pixelY >= 0 && pixelX < surface->width && pixelY < surface->height)
        {
            pixels[pixelY * stride + pixelX] = SKETCH_CLOCK_HAND;
        }
    }

    // the title changes once a second, not every frame
    i64 whole = (i64)state->time;

    if (whole != state->shownSeconds)
    {
        char title[32];
        snprintf(title, sizeof(title), "C clock %lld:%02lld", (long long)(whole / 60), (long long)(whole % 60));
        ECSPanel_SetTitle(state->panel, title);
        state->shownSeconds = whole;
    }
}

#pragma endregion Clock

#pragma region Export

static void SketchExportFree(SketchExportJob *job)
{
    SketchFreeStrokes(job->strokes, job->strokeCount);
    free(job->path);
    free(job);
}

/// @brief Writes pixels as a binary PPM file.
static bool SketchWritePpm(const char *path, const u32 *pixels, i32 width, i32 height)
{
    FILE *file = fopen(path, "wb");

    if (file == nullptr)
    {
        return false;
    }

    fprintf(file, "P6\n%d %d\n255\n", width, height);

    for (usz i = 0; i < (usz)width * (usz)height; i++)
    {
        u8 rgb[3] = {(u8)(pixels[i] >> 16U), (u8)(pixels[i] >> 8U), (u8)pixels[i]};
        fwrite(rgb, 1, sizeof(rgb), file);
    }

    return fclose(file) == 0;
}

/// @brief Logs, on the main thread, that the worker painted the canvas and is writing it.
static void SketchExportProgress(void *data)
{
    char *message = data;
    ECS_LogDebug(SKETCH.plugin, "%s", message);
    free(message);
}

/// @brief Paints and writes the canvas on a worker thread. Only thread-safe functions are called here.
static void SketchExportWork(void *data)
{
    SketchExportJob *job = data;
    u32 *pixels = malloc((usz)job->width * (usz)job->height * sizeof(u32));

    if (pixels == nullptr)
    {
        return;
    }

    SketchPaint(pixels, job->width, job->height, job->strokes, job->strokeCount);

    char *message = malloc(256);

    if (message != nullptr)
    {
        snprintf(message, 256, "Canvas %u is painted; writing %s.", job->panelID, job->path);

        if (ECS_RunOnMainThread(SketchExportProgress, message))
        {
            free(message);
        }
    }

    job->written = SketchWritePpm(job->path, pixels, job->width, job->height);
    free(pixels);
}

/// @brief Reports the export on the main thread, and finds the canvas again by its id, because it may have closed.
/// It runs once for each export, also for one that was dropped before it ran, when the plugin is disabled or the program exits, so it frees the job.
static void SketchExportDone(void *data, bool dropped)
{
    SketchExportJob *job = data;
    ECSPanel panel = ECSLayout_FindPanel(job->panelID);

    if (dropped)
    {
        SketchExportFree(job);
        return;
    }

    ECS_Log(SKETCH.plugin, job->written ? ECSLogLevel_Info : ECSLogLevel_Warning, "%s %s %s.", panel == nullptr ? "A closed canvas" : ECSPanel_GetTitle(panel), job->written ? "was exported to" : "could not be exported to", job->path);
    SketchExportFree(job);
}

/// @brief Starts the export of a canvas to the file the user chose.
// the file of the last export, where Import's dialog starts: an open dialog given a file starts in its folder (OpenECS DESIGN 7.7)
static char SKETCH_LAST_EXPORT[4096];

static void SketchExportChosen(void *data, const char *const *files, usz count)
{
    u32 panelID = (u32)(uintptr_t)data;
    ECSPanel panel = ECSLayout_FindPanel(panelID);
    SketchCanvas *canvas = panel == nullptr || count == 0 ? nullptr : SketchFindCanvas(panel);

    if (files == nullptr || canvas == nullptr || canvas->width <= 0)
    {
        return;
    }

    // the worker gets copies, because the canvas may change or close meanwhile
    SketchExportJob *job = calloc(1, sizeof(SketchExportJob));
    usz capacity = 0;

    if (job == nullptr || (job->path = strdup(files[0])) == nullptr)
    {
        free(job);
        return;
    }

    snprintf(SKETCH_LAST_EXPORT, sizeof(SKETCH_LAST_EXPORT), "%s", files[0]);
    job->panelID = panelID;
    job->width = canvas->width;
    job->height = canvas->height;

    for (usz i = 0; i < canvas->strokeCount; i++)
    {
        const SketchStroke *source = &canvas->strokes[i];
        SketchStroke *stroke = SketchAddStroke(&job->strokes, &job->strokeCount, &capacity, source->size, source->color);

        for (usz j = 0; stroke != nullptr && j + 1 < source->count; j += 2)
        {
            SketchStrokeAddPoint(stroke, source->points[j], source->points[j + 1]);
        }
    }

    if (ECS_RunInBackground(SKETCH.plugin, SketchExportWork, SketchExportDone, job))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot start the export.");
        SketchExportFree(job);
    }
}

#pragma endregion Export

#pragma region Services

static i32 SketchStrokeCount(ECSPanel panel)
{
    SketchCanvas *canvas = SketchFindCanvas(panel);
    return canvas == nullptr ? 0 : (i32)canvas->strokeCount;
}

/// @brief Clears a canvas. If it has unsaved strokes, the user is asked first.
static void SketchClear(ECSPanel panel)
{
    SketchCanvas *canvas = SketchFindCanvas(panel);

    if (canvas == nullptr || canvas->strokeCount == 0)
    {
        return;
    }

    const char *const buttons[] = {"Clear", "Keep"};
    usz button = 0;

    // without a dialog, the canvas is cleared
    if (canvas->unsaved && ECSDialog_ShowMessage("Clear canvas", "This canvas has unsaved strokes. Clear them?", buttons, 2, &button) == SHUResult_Ok && button != 0)
    {
        return;
    }

    SketchFreeStrokes(canvas->strokes, canvas->strokeCount);
    canvas->strokes = nullptr;
    canvas->strokeCount = 0;
    canvas->strokeCapacity = 0;
    canvas->painted = false; // the next draw paints the whole canvas again
    SketchCanvasChanged(canvas);
}

static void SketchExport(ECSPanel panel)
{
    static const ECSDialogFilter filters[] = {{"PPM images", "ppm"}};

    ECSDialogDesc desc = {
        .type = ECSDialogType_SaveFile,
        .filters = filters,
        .filterCount = 1,
        .location = "canvas.ppm",
        .Done = SketchExportChosen,
        .data = (void *)(uintptr_t)ECSPanel_GetID(panel),
    };

    if (SketchFindCanvas(panel) != nullptr && ECSDialog_Show(SKETCH.plugin, &desc))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot show the export dialog.");
    }
}

static void SketchCopy(ECSPanel panel)
{
    SketchCanvas *canvas = SketchFindCanvas(panel);
    char *text = canvas == nullptr ? nullptr : SketchStrokesToText(canvas->strokes, canvas->strokeCount);

    if (text != nullptr && ECSClipboard_SetData(SKETCH_CLIPBOARD_TYPE, (SHUSliceView){.data = text, .size = strlen(text)}) == SHUResult_Ok)
    {
        ECS_LogInfo(SKETCH.plugin, "Copied %zu strokes.", canvas->strokeCount);
    }

    free(text);
}

/// @brief Pastes strokes from the clipboard: strokes data if there is some, otherwise text in the same format.
static void SketchPaste(ECSPanel panel)
{
    SketchCanvas *canvas = SketchFindCanvas(panel);
    SHUSlice data = {0};

    if (canvas == nullptr)
    {
        return;
    }

    usz added = 0;

    if (ECSClipboard_GetData(SKETCH_CLIPBOARD_TYPE, &data) == SHUResult_Ok)
    {
        added = SketchStrokesFromText(canvas, csv(data));
    }
    else
    {
        const char *text = ECSClipboard_GetText();
        added = text == nullptr ? 0 : SketchStrokesFromText(canvas, (SHUSliceView){.data = text, .size = strlen(text)});
    }

    ECS_LogInfo(SKETCH.plugin, "Pasted %zu strokes.", added);

    if (added > 0)
    {
        SketchCanvasChanged(canvas);
    }
}

/// @brief Opens a canvas with the strokes of a file in the text format of copy; the function a preset opens files with.
static void SketchOpen(const char *path)
{
    usz size = 0;
    char *text = SketchReadFile(path, &size);
    ECSPanel panel = nullptr;

    if (text == nullptr || ECSLayout_Open(SKETCH.plugin, &panel, SKETCH_NAME("canvas"), nullptr, nullptr, ECSZone_Default))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot open '%s'.", path);
        free(text);
        return;
    }

    SketchCanvas *canvas = SketchFindCanvas(panel);
    usz added = canvas != nullptr ? SketchStrokesFromText(canvas, (SHUSliceView){.data = text, .size = size}) : 0;
    free(text);

    if (canvas == nullptr)
    {
        return;
    }

    ECS_LogInfo(SKETCH.plugin, "Opened %zu strokes from '%s'.", added, path);
    SketchCanvasTitle(canvas);
    ECSPanel_Redraw(panel);
}

static void SketchImportChosen(void *data, const char *const *files, usz count)
{
    (void)data;

    if (files != nullptr && count > 0)
    {
        SketchOpen(files[0]);
    }
}

/// @brief Opens a canvas with the strokes of a file that the system's open dialog chooses, which starts where the last export went.
static void SketchImport(ECSPanel panel)
{
    (void)panel;
    static const ECSDialogFilter filters[] = {{"Strokes", "txt"}};

    ECSDialogDesc desc = {
        .type = ECSDialogType_OpenFile,
        .filters = filters,
        .filterCount = 1,
        .location = SKETCH_LAST_EXPORT[0] != '\0' ? SKETCH_LAST_EXPORT : nullptr,
        .Done = SketchImportChosen,
    };

    if (ECSDialog_Show(SKETCH.plugin, &desc))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot show the import dialog.");
    }
}

static void SketchOpenBeside(ECSPanel panel)
{
    ECSPanel opened = nullptr;

    if (ECSLayout_Open(SKETCH.plugin, &opened, SKETCH_NAME("canvas"), nullptr, panel, ECSZone_Right))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot open a canvas.");
    }
}

/// @brief Focuses an open canvas of the current workspace, or opens one in it, as a menu entry that shows a panel does: a canvas in
/// another workspace is left there.
static void SketchShowCanvas(void)
{
    ECSPanel shown = ECSLayout_FindByType(SKETCH_NAME("canvas"));

    if (shown != nullptr && ECSPanel_GetWorkspace(shown) == ECSWorkspace_GetCurrent())
    {
        ECSLayout_Focus(shown);
    }
    else if (ECSLayout_Open(SKETCH.plugin, &shown, SKETCH_NAME("canvas"), nullptr, nullptr, ECSZone_Default))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot open a canvas.");
    }
}

/// @brief Moves every other canvas into the group of a panel, and focuses the panel.
static void SketchGather(ECSPanel panel)
{
    for (usz i = 0; i < SKETCH.canvasCount; i++)
    {
        if (SKETCH.canvases[i]->panel != panel && ECSLayout_Move(SKETCH.canvases[i]->panel, panel, ECSZone_Center))
        {
            ECS_LogWarn(SKETCH.plugin, "Cannot move %s.", ECSPanel_GetTitle(SKETCH.canvases[i]->panel));
        }
    }

    ECSLayout_Focus(panel);
}

/// @brief Closes every other canvas; each may ask about unsaved work.
static i32 SketchCloseOthers(ECSPanel panel)
{
    i32 closed = 0;

    // a closed canvas is destroyed after this call, so the list does not change while it is walked
    for (usz i = 0; i < SKETCH.canvasCount; i++)
    {
        closed += SKETCH.canvases[i]->panel != panel && ECSLayout_Close(SKETCH.canvases[i]->panel) ? 1 : 0;
    }

    return closed;
}

/// @brief Draws in yellow with a wide brush for this run only, in the settings' run layer, which no file keeps; again, the brush's own
/// colour and size come back.
static void SketchHighlight(void)
{
    ECSValue *color = nullptr;
    ECSValue *size = nullptr;

    if (ECSValue_Create(&color) || ECSValue_Create(&size))
    {
        ECSValue_Destroy(&color);
        return;
    }

    SKETCH.highlighting = !SKETCH.highlighting;

    // nil takes the run's values away, so the values of the layers below apply again
    if (SKETCH.highlighting)
    {
        ECSValue_SetInteger(size, 12);
    }

    if (SKETCH.highlighting && ECSValue_SetString(color, "yellow"))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot make the highlight's colour.");
    }
    else if (ECSSetting_SetForRun(SKETCH_NAME("brushColor"), color) || ECSSetting_SetForRun(SKETCH_NAME("brushSize"), size))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot change the brush for this run.");
    }

    ECSValue_Destroy(&color);
    ECSValue_Destroy(&size);
}

static void SketchNextWorkspace(void)
{
    // the workspaces' numbers may have gaps, so the list gives the ones they have, in order
    ECSValue *list = nullptr;

    if (ECSValue_Create(&list) || ECSWorkspace_List(list))
    {
        ECS_LogWarn(SKETCH.plugin, "Cannot list the workspaces.");
        ECSValue_Destroy(&list);
        return;
    }

    // the first workspace after the current one, or the first of all after the last
    usz current = ECSWorkspace_GetCurrent();
    const ECSValue *next = ECSValue_GetListItem(list, 0);

    for (usz i = 0; i < ECSValue_GetListCount(list); i++)
    {
        const ECSValue *entry = ECSValue_GetListItem(list, i);

        if ((usz)ECSValue_GetInteger(ECSValue_GetTableField(entry, "number"), 0) > current)
        {
            next = entry;
            break;
        }
    }

    usz number = (usz)ECSValue_GetInteger(ECSValue_GetTableField(next, "number"), 0);
    ECSWorkspace_Switch(number);
    ECS_LogInfo(SKETCH.plugin, "Workspace %zu, '%s'.", number, ECSValue_GetString(ECSValue_GetTableField(next, "name"), ""));
    ECSValue_Destroy(&list);
}

/// @brief Calls a function with every open canvas and its number of strokes. The function is valid only during the call.
/// @return The number of open canvases.
static i32 SketchEachCanvas(SketchCanvasFunction function)
{
    for (usz i = 0; function != nullptr && i < SKETCH.canvasCount; i++)
    {
        function(SKETCH.canvases[i]->panel, (i32)SKETCH.canvases[i]->strokeCount);
    }

    return (i32)SKETCH.canvasCount;
}

/// @brief Gives the number of strokes drawn in every session, and fills a table of numbers about the plugin.
static i32 SketchStats(ECSValue *retStats)
{
    ECSValue *field = nullptr;
    ECSValue *settings = nullptr;
    ECSPanel focus = ECSLayout_GetFocus();
    i64 own = 0;

    // the plugin's settings are counted from the list of every setting
    if (ECSValue_Create(&settings) == SHUResult_Ok && ECSSetting_List(settings) == SHUResult_Ok)
    {
        for (usz i = 0; i < ECSValue_GetListCount(settings); i++)
        {
            own += strncmp(ECSValue_GetString(ECSValue_GetListItem(settings, i), ""), "sketch_c.", 9) == 0 ? 1 : 0;
        }
    }

    ECSValue_Destroy(&settings);

    const struct
    {
        const char *name;
        i64 value;
    } numbers[] = {
        {"canvases", SKETCH.openCanvases},
        {"strokes", SKETCH.total},
        {"saves", SKETCH.saves},
        {"settings", own},
        {"focus", focus == nullptr ? 0 : ECSPanel_GetID(focus)},
        {"workspace", (i64)ECSWorkspace_GetCurrent()},
    };

    for (usz i = 0; i < sizeof(numbers) / sizeof(*numbers); i++)
    {
        if (ECSValue_SetTableField(retStats, numbers[i].name, &field) == SHUResult_Ok)
        {
            ECSValue_SetInteger(field, numbers[i].value);
        }
    }

    return (i32)SKETCH.total;
}

/// @brief Gives a canvas's pixels as a PPM image. The buffer is valid until the next call.
static SHUSlice SketchPixels(ECSPanel panel)
{
    SketchCanvas *canvas = SketchFindCanvas(panel);

    if (canvas == nullptr || canvas->width <= 0)
    {
        return (SHUSlice){0};
    }

    usz count = (usz)canvas->width * (usz)canvas->height;
    u32 *pixels = malloc(count * sizeof(u32));
    char header[32];
    usz headerLength = (usz)snprintf(header, sizeof(header), "P6\n%d %d\n255\n", canvas->width, canvas->height);
    u8 *buffer = realloc(SKETCH.pixels, headerLength + count * 3);

    if (pixels == nullptr || buffer == nullptr)
    {
        free(pixels);
        SKETCH.pixels = buffer;
        return (SHUSlice){0};
    }

    SKETCH.pixels = buffer;
    SketchPaint(pixels, canvas->width, canvas->height, canvas->strokes, canvas->strokeCount);
    memcpy(buffer, header, headerLength);

    for (usz i = 0; i < count; i++)
    {
        buffer[headerLength + i * 3] = (u8)(pixels[i] >> 16U);
        buffer[headerLength + i * 3 + 1] = (u8)(pixels[i] >> 8U);
        buffer[headerLength + i * 3 + 2] = (u8)pixels[i];
    }

    free(pixels);
    return (SHUSlice){.data = buffer, .size = headerLength + count * 3};
}

/// @brief Makes a brush, which a canvas can use instead of the settings' brush.
static void *SketchNewBrush(i32 size, const char *color)
{
    SketchBrush *brush = calloc(1, sizeof(SketchBrush));

    if (brush == nullptr)
    {
        return nullptr;
    }

    brush->size = size < SKETCH_MIN_SIZE ? SKETCH_MIN_SIZE : size > SKETCH_MAX_SIZE ? SKETCH_MAX_SIZE
                                                                                    : size;
    brush->color = SKETCH_COLORS[0];
    brush->references = 1;

    for (usz i = 0; SKETCH_COLOR_NAMES[i] != nullptr; i++)
    {
        brush->color = strcmp(SKETCH_COLOR_NAMES[i], color) == 0 ? SKETCH_COLORS[i] : brush->color;
    }

    return brush;
}

/// @brief Destroys a brush handle; a canvas that uses the brush keeps it.
static void SketchBrushDestroy(void *object)
{
    SketchReleaseBrush(object);
}

/// @brief Frees a brush now, before Lua lets go of its handle: the handle becomes invalid, so using it raises an error, and a canvas that uses
/// the brush keeps it. A Lua plugin's handle has no such function; it lives until Lua lets go of it.
static void SketchFreeBrush(void *brush)
{
    ECSHandle_Free(SKETCH.plugin, "brush", brush);
}

static void SketchUseBrush(void *brushHandle, ECSPanel panel)
{
    SketchBrush *brush = brushHandle;

    SketchCanvas *canvas = SketchFindCanvas(panel);

    // no brush gives the canvas the settings' brush again
    if (canvas != nullptr)
    {
        if (brush != nullptr)
        {
            brush->references++;
        }

        SketchReleaseBrush(canvas->brush);
        canvas->brush = brush;
    }
}

#pragma endregion Services

#pragma region Events

/// @brief Redraws every canvas when a brush setting changes.
static void SketchBrushChanged(void *data)
{
    (void)data;

    for (usz i = 0; i < SKETCH.canvasCount; i++)
    {
        ECSPanel_Redraw(SKETCH.canvases[i]->panel);
    }

    ECS_LogDebug(SKETCH.plugin, "The brush is %d, %s.", SketchSettingSize(), ECSValue_GetString(ECSSetting_Get(SKETCH_NAME("brushColor")), "?"));
}

static void SketchOnEvent(void *data, const char *name, const ECSValue *value)
{
    (void)data;
    const char *type = ECSValue_GetString(ECSValue_GetTableField(value, "type"), "");

    if (strcmp(name, SKETCH_NAME("strokeAdded")) == 0)
    {
        SKETCH.total++;
    }
    else if (strcmp(name, "ecs.panelOpened") == 0 && strcmp(type, SKETCH_NAME("canvas")) == 0)
    {
        SKETCH.openCanvases++;
    }
    else if (strcmp(name, "ecs.panelClosed") == 0 && strcmp(type, SKETCH_NAME("canvas")) == 0)
    {
        SKETCH.openCanvases--;
    }
    else if (strcmp(name, "ecs.workspaceSwitched") == 0)
    {
        i64 number = ECSValue_GetInteger(ECSValue_GetTableField(value, "workspace"), 0);
        ECS_LogDebug(SKETCH.plugin, "Workspace %lld, '%s', is shown.", (long long)number, ECSWorkspace_GetName((usz)number));
    }
}

/// @brief Logs a canvas's number of strokes; a callback of sketch_c.eachCanvas.
static void SketchLogCanvas(ECSPanel panel, i32 strokes)
{
    ECS_LogDebug(SKETCH.plugin, "%s has %d strokes.", ECSPanel_GetTitle(panel), strokes);
}

/// @brief Logs the numbers of sketch_c.stats now and then, and each canvas through sketch_c.eachCanvas; a plugin timer.
static void SketchLogStats(void *data)
{
    (void)data;
    ECSValue *stats = nullptr;

    if (ECSValue_Create(&stats) == SHUResult_Ok)
    {
        i32 total = SketchStats(stats);
        ECS_LogDebug(SKETCH.plugin, "%d strokes in all, %lld canvases open.", total, (long long)ECSValue_GetInteger(ECSValue_GetTableField(stats, "canvases"), 0));
    }

    ECSValue_Destroy(&stats);
    SKETCH.eachCanvas(SketchLogCanvas);
}

static SHUResult SketchSaveState(void *data, ECSValue *retSavedState)
{
    (void)data;
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retSavedState, "total", &field));
    ECSValue_SetInteger(field, SKETCH.total);
    SHU_ReturnResult(ECSValue_SetTableField(retSavedState, "saves", &field));
    ECSValue_SetInteger(field, SKETCH.saves);
    return SHUResult_Ok;
}

static SHUResult SketchRestoreState(void *data, const ECSValue *state, u32 version)
{
    (void)data;
    (void)version;
    SKETCH.total = ECSValue_GetInteger(ECSValue_GetTableField(state, "total"), 0);
    SKETCH.saves = ECSValue_GetInteger(ECSValue_GetTableField(state, "saves"), 0);
    ECS_LogInfo(SKETCH.plugin, "Restored: %lld strokes and %lld saves so far.", (long long)SKETCH.total, (long long)SKETCH.saves);
    return SHUResult_Ok;
}

/// @brief Frees what the plugin holds before the program exits; the Destroy function of the plugin.
static void SketchDestroy(void *data)
{
    (void)data;
    ECSTimer_Stop(&SKETCH.statsTimer);
    ECS_LogInfo(SKETCH.plugin, "Goodbye after %lld strokes.", (long long)SKETCH.total);
    free(SKETCH.canvases);
    free(SKETCH.pixels);

    // the plugin may start again in this run, and a system may keep its library, with these variables, in memory (OpenECS DESIGN 9.7); only its handle
    // stays, as what an export's thread sent to the main thread, such as SketchExportProgress, still runs after this and logs with it
    ECSPlugin plugin = SKETCH.plugin;
    memset(&SKETCH, 0, sizeof(SKETCH));
    SKETCH.plugin = plugin;
}

#pragma endregion Events

#pragma endregion Source Only

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SKETCH.plugin = plugin;

    const ECSSettingDesc settings[] = {
        {.name = "brushSize", .type = ECSSettingType_Integer, .description = "Size of the brush, in pixels; the wheel over a canvas changes it", .defaultInteger = 6, .min = SKETCH_MIN_SIZE, .max = SKETCH_MAX_SIZE, .Changed = SketchBrushChanged},
        {.name = "brushColor", .type = ECSSettingType_Choice, .description = "Colour of the brush", .defaultString = "white", .choices = SKETCH_COLOR_NAMES, .Changed = SketchBrushChanged},
        {.name = "reminderSeconds", .type = ECSSettingType_Number, .description = "How often a canvas with unsaved strokes says so", .defaultNumber = 30.0, .min = 1.0, .max = INFINITY}, // INFINITY leaves a side open
    };

    for (usz i = 0; i < sizeof(settings) / sizeof(*settings); i++)
    {
        SHU_ReturnResult(ECSSetting_Declare(plugin, &settings[i]));
    }

    const ECSPanelTypeDesc canvas = {
        .name = "canvas",
        .title = "C canvas",
        .stateVersion = SKETCH_STATE_VERSION,
        .Create = SketchCanvasCreate,
        .Destroy = SketchCanvasDestroy,
        .Draw = SketchCanvasDraw,
        .Event = SketchCanvasEvent,
        .SaveState = SketchCanvasSaveState,
        .Save = SketchCanvasSave,
    };

    const ECSPanelTypeDesc clock = {
        .name = "clock",
        .title = "C clock",
        .continuous = true,
        .Create = SketchClockCreate,
        .Destroy = SketchClockDestroy,
        .Draw = SketchClockDraw,
    };

    SHU_ReturnResult(ECSPanelType_Register(plugin, &canvas));
    SHU_ReturnResult(ECSPanelType_Register(plugin, &clock));
    SHU_ReturnResult(ECSHandle_RegisterType(plugin, "brush", SketchBrushDestroy));

    const struct
    {
        const char *name;
        ECSFunction function;
        const char *signature;
        const char *description;
    } services[] = {
        {"strokeCount", (ECSFunction)SketchStrokeCount, "int(handle<ecs.panel>)", "Counts a canvas's strokes"},
        {"clear", (ECSFunction)SketchClear, "void(handle<ecs.panel>)", "Clear the canvas"},
        {"export", (ECSFunction)SketchExport, "void(handle<ecs.panel>)", "Export the canvas as an image"},
        {"copy", (ECSFunction)SketchCopy, "void(handle<ecs.panel>)", "Copy the canvas's strokes"},
        {"paste", (ECSFunction)SketchPaste, "void(handle<ecs.panel>)", "Paste strokes"},
        {"open", (ECSFunction)SketchOpen, "void(string)", "Open a canvas with the strokes of a file"},
        {"import", (ECSFunction)SketchImport, "void(handle<ecs.panel>)", "Open a canvas with the strokes of a file that a dialog chooses"},
        {"openBeside", (ECSFunction)SketchOpenBeside, "void(handle<ecs.panel>)", "Open a canvas beside this one"},
        {"showCanvas", (ECSFunction)SketchShowCanvas, "void()", "Focus an open canvas of this workspace, or open one here"},
        {"gather", (ECSFunction)SketchGather, "void(handle<ecs.panel>)", "Gather every canvas into this group"},
        {"closeOthers", (ECSFunction)SketchCloseOthers, "int(handle<ecs.panel>)", "Close the other canvases"},
        {"nextWorkspace", (ECSFunction)SketchNextWorkspace, "void()", "Switch to the next workspace"},
        {"highlight", (ECSFunction)SketchHighlight, "void()", "Draw in yellow for this run, or with the brush's own colour again"},
        {"stats", (ECSFunction)SketchStats, "int(out value)", "Counts strokes, canvases and saves"},
        {"eachCanvas", (ECSFunction)SketchEachCanvas, "int(fn<void(handle<ecs.panel>, int)>)", "Calls a function with every canvas and its number of strokes"},
        {"pixels", (ECSFunction)SketchPixels, "buffer(handle<ecs.panel>)", "Gives a canvas as a PPM image"},
        {"brush", (ECSFunction)SketchNewBrush, "handle<sketch_c.brush>(int, string)", "Makes a brush of a size and a colour"},
        {"useBrush", (ECSFunction)SketchUseBrush, "void(handle<sketch_c.brush>? brush, handle<ecs.panel>)", "Makes a canvas draw with a brush, or with the settings' brush again for nil"},
        {"freeBrush", (ECSFunction)SketchFreeBrush, "void(handle<sketch_c.brush>)", "Frees a brush now; its handle becomes invalid, and a canvas that uses it keeps it"},
    };

    for (usz i = 0; i < sizeof(services) / sizeof(*services); i++)
    {
        SHU_ReturnResult(ECSService_RegisterFunction(plugin, services[i].name, services[i].function, services[i].signature, services[i].description));
    }

    // default keys that work while a canvas has the focus; the canvas's menu, a menu of ECSMenu_Add named by the panel type, shows the same
    // functions with their keys, after the core's entries
    const char *const bindings[][2] = {
        {"Delete", SKETCH_NAME("clear")},
        {"Ctrl+E", SKETCH_NAME("export")},
        {"Ctrl+C", SKETCH_NAME("copy")},
        {"Ctrl+V", SKETCH_NAME("paste")},
        {"Ctrl+B", SKETCH_NAME("openBeside")},
        {"Ctrl+G", SKETCH_NAME("gather")},
        {"Ctrl+O", SKETCH_NAME("import")},
    };

    for (usz i = 0; i < sizeof(bindings) / sizeof(*bindings); i++)
    {
        const ECSMenuItemDesc item = {.menu = SKETCH_NAME("canvas"), .function = bindings[i][1], .order = (i32)i};
        SHU_ReturnResult(ECSKey_Bind(plugin, SKETCH_NAME("canvas"), bindings[i][0], bindings[i][1]));
        SHU_ReturnResult(ECSMenu_Add(plugin, &item));
    }

    // nullptr as the scope binds a key for the whole tool, which works whichever panel has the focus, the Lua plugin's too
    SHU_ReturnResult(ECSKey_Bind(plugin, nullptr, "Ctrl+Shift+H", SKETCH_NAME("highlight")));

    // the plugin's own name as the scope binds a key for all of its panel types: Ctrl+H highlights while the canvas or the clock has the focus
    SHU_ReturnResult(ECSKey_Bind(plugin, "sketch_c", "Ctrl+H", SKETCH_NAME("highlight")));

    SHU_ReturnResult(ECSEvent_Declare(plugin, "strokeAdded", "A canvas has a new stroke: { panel = id, strokes = count }"));

    const char *const events[] = {SKETCH_NAME("strokeAdded"), "ecs.panelOpened", "ecs.panelClosed", "ecs.workspaceSwitched"};

    for (usz i = 0; i < sizeof(events) / sizeof(*events); i++)
    {
        ECSSubscription subscription = nullptr;
        SHU_ReturnResult(ECSEvent_Subscribe(plugin, &subscription, events[i], SketchOnEvent, nullptr));
    }

    const ECSPluginDesc desc = {.stateVersion = SKETCH_STATE_VERSION, .SaveState = SketchSaveState, .RestoreState = SketchRestoreState, .Destroy = SketchDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSTimer_Start(plugin, &SKETCH.statsTimer, 60.0, true, SketchLogStats, nullptr));

    // a service is called through its lookup like any other plugin would call it
    SketchStatsFunction stats = nullptr;
    ECSValue *numbers = nullptr;
    ECSValue *explanation = nullptr;
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&stats, SKETCH_NAME("stats"), "int(out value)"));
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&SKETCH.eachCanvas, SKETCH_NAME("eachCanvas"), "int(fn<void(handle<ecs.panel>, int)>)"));
    SHU_ReturnResult(ECSValue_Create(&numbers));
    SHU_ReturnResult(ECSValue_Create(&explanation), ECSValue_Destroy(&numbers););

    if (ECSSetting_Explain(SKETCH_NAME("brushSize"), explanation) == SHUResult_Ok)
    {
        ECS_LogDebug(plugin, "brushSize comes from the %s layer.", ECSValue_GetString(ECSValue_GetTableField(explanation, "layer"), "?"));
    }

    i32 total = stats(numbers);
    ECS_LogInfo(plugin, "Ready with %lld settings; %d strokes so far.", (long long)ECSValue_GetInteger(ECSValue_GetTableField(numbers, "settings"), 0), total);
    ECSValue_Destroy(&explanation);
    ECSValue_Destroy(&numbers);
    return SHUResult_Ok;
}

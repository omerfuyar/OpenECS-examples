// A small picture that an agent paints and looks at, as the pixels plugin's, in C. Its functions are offered outside the tool (OpenECS DESIGN 10.12), and that is
// all it does: the mcp plugin serves whatever a tool offers, from C and from Lua alike.

#include "OpenECS.h"

#include <stdio.h>
#include <string.h>

#define PIXELS_SIZE 8                             // the picture's width and height
#define PIXELS_SCALE 16                           // how large show makes each pixel, as an agent sees little in a picture of 8 by 8
#define PIXELS_WIDTH (PIXELS_SIZE * PIXELS_SCALE) // the width and height of what show gives

/// @brief A rectangle, laid out as the fields of the struct type pixels_c.area.
typedef struct PixelsArea
{
    i32 x;
    i32 y;
    i32 width;
    i32 height;
} PixelsArea;

static struct
{
    ECSPlugin plugin;
    ECSColor colors[PIXELS_SIZE * PIXELS_SIZE]; // each pixel's, row after row
    ECSColor shown[PIXELS_WIDTH * PIXELS_WIDTH];
    ECSValue *counts; // what the last call of count gave

    // draw's and image's functions
    void *(*NewImage)(i32 width, i32 height, SHUSlice pixels, const char **retError);
    void (*FreeImage)(void *image);
    SHUSlice (*Encode)(void *image, const char *format, const char **retError);
} PIXELS = {0};

static void PixelsPaint(const PixelsArea *area, ECSColor color, const char **retError)
{
    *retError = nullptr;

    if (area->x < 0 || area->y < 0 || area->width < 1 || area->height < 1 || area->width > PIXELS_SIZE - area->x || area->height > PIXELS_SIZE - area->y)
    {
        ECS_Fail(PIXELS.plugin, retError, "the picture has %d by %d pixels, from 0 to %d", PIXELS_SIZE, PIXELS_SIZE, PIXELS_SIZE - 1);
        return;
    }

    for (i32 row = area->y; row < area->y + area->height; row++)
    {
        for (i32 column = area->x; column < area->x + area->width; column++)
        {
            PIXELS.colors[row * PIXELS_SIZE + column] = color;
        }
    }
}

// how many pixels each colour has; the signature says that the value is a table
static const ECSValue *PixelsCount(void)
{
    ECSValue_SetTable(PIXELS.counts);

    for (i32 i = 0; i < PIXELS_SIZE * PIXELS_SIZE; i++)
    {
        char name[16];
        snprintf(name, sizeof(name), "#%06X", PIXELS.colors[i] & 0xffffffU);
        i64 count = ECSValue_GetInteger(ECSValue_GetTableField(PIXELS.counts, name), 0);
        ECSValue *field = nullptr;

        if (ECSValue_SetTableField(PIXELS.counts, name, &field) == SHUResult_Ok)
        {
            ECSValue_SetInteger(field, count + 1);
        }
    }

    return PIXELS.counts;
}

// the picture as a PNG file's bytes, which an agent sees as a picture; the image plugin keeps them until its next encode
static SHUSlice PixelsShow(const char **retError)
{
    for (i32 i = 0; i < PIXELS_WIDTH * PIXELS_WIDTH; i++)
    {
        i32 row = i / PIXELS_WIDTH / PIXELS_SCALE;
        i32 column = i % PIXELS_WIDTH / PIXELS_SCALE;
        PIXELS.shown[i] = PIXELS.colors[row * PIXELS_SIZE + column];
    }

    const SHUSlice pixels = {.data = PIXELS.shown, .size = sizeof(PIXELS.shown)};
    void *image = PIXELS.NewImage(PIXELS_WIDTH, PIXELS_WIDTH, pixels, retError);

    if (image == nullptr)
    {
        return (SHUSlice){0};
    }

    SHUSlice file = PIXELS.Encode(image, "png", retError);
    PIXELS.FreeImage(image);
    return file;
}

static void PixelsDestroy(void *data)
{
    (void)data;
    ECSValue_Destroy(&PIXELS.counts);
}

static SHUResult PixelsGetFunctions(ECSPlugin plugin)
{
    const struct
    {
        ECSFunction *function;
        const char *name;
        const char *signature;
    } functions[] = {
        {(ECSFunction *)&PIXELS.NewImage, "draw.newImage", "handle<draw.image>(int width, int height, buffer pixels, out string error)"},
        {(ECSFunction *)&PIXELS.FreeImage, "draw.freeImage", "void(handle<draw.image> image)"},
        {(ECSFunction *)&PIXELS.Encode, "image.encode", "buffer(handle<draw.image> image, string format, out string error)"},
    };

    for (usz i = 0; i < sizeof(functions) / sizeof(functions[0]); i++)
    {
        SHU_ReturnResult(ECSService_GetFunction(plugin, functions[i].function, functions[i].name, functions[i].signature));
    }

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PIXELS.plugin = plugin;
    memset(PIXELS.colors, 0xff, sizeof(PIXELS.colors));
    const ECSPluginDesc desc = {.Destroy = PixelsDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSValue_Create(&PIXELS.counts));
    SHU_ReturnResult(PixelsGetFunctions(plugin));

    // a rectangle, which a call gives as a table of its fields
    SHU_ReturnResult(ECSStruct_Register(plugin, "area", "int x, int y, int width, int height"));

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "paint", (ECSFunction)PixelsPaint, "void(struct<pixels_c.area> area, color color, out string error)", "Paints a rectangle of the picture in one colour\n@param area Its place and size, in pixels\n@param color Such as #53A548"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "count", (ECSFunction)PixelsCount, "value<table>()", "Counts the pixels of each colour\n@return The number of pixels, by the colour"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "show", (ECSFunction)PixelsShow, "buffer(out string error)", "Shows the picture, larger than it is"));

    SHU_ReturnResult(ECSService_OfferOutside(plugin, "paint"));
    SHU_ReturnResult(ECSService_OfferOutside(plugin, "count"));
    return ECSService_OfferOutside(plugin, "show");
}

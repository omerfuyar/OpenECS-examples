// A panel that draws, with the GPU and in C, the picture that the Lua plugin shapes draws: gpu's shapes, which take draw's arguments, two clips, one
// inside the other, a texture of two pixels drawn larger, sharp and smooth, by its filter, text in a font and in its bold style, which draw gives
// and gpu draws, and an icon of ui's.

#include "draw.h" // draw's functions, for the fonts; it includes OpenECS.h
#include "gpu.h"  // gpu's functions
#include "ui.h"   // ui's functions, for the icon

#include <stdlib.h>

static struct
{
    DrawFunctions draw;
    GpuFunctions gpu;
    UiFunctions ui;
    void *regular;
    void *bold;
    void *sharp;         // a texture of two pixels whose filter is "nearest", or nullptr without a GPU device
    void *soft;          // the same pixels, with the filter "linear" that a texture has when made
    ECSSurface *surface; // the surface that the clips' functions draw into, while the panel draws
} SHAPES = {0};

static SHUResult ShapesCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)panel;
    (void)savedState;
    (void)version;
    *retState = nullptr;
    return SHUResult_Ok;
}

static void ShapesDestroy(void *data)
{
    (void)data;
}

// a clip's function takes nothing, so the surface is kept while the panel draws
static void ShapesInner(void)
{
    SHAPES.gpu.clear(SHAPES.surface, 0xFFD08770);
}

static void ShapesOuter(void)
{
    SHAPES.gpu.fill(SHAPES.surface, 150.0f, 60.0f, 40.0f, 40.0f, 0xFFB48EAD);
    SHAPES.gpu.clip(SHAPES.surface, 150.0f, 60.0f, 40.0f, 10.0f, ShapesInner);
}

static void ShapesDraw(void *data, ECSSurface *surface, f64 seconds)
{
    (void)data;
    (void)seconds;
    GpuFunctions *gpu = &SHAPES.gpu;
    gpu->clear(surface, 0xFF1B2A4A);
    gpu->rounded(surface, 10.0f, 10.0f, 60.0f, 40.0f, 12.0f, 0xFFBF616A);
    gpu->roundedOutline(surface, 80.0f, 10.0f, 60.0f, 40.0f, 12.0f, 4.0f, 0xFFA3BE8C);
    gpu->circle(surface, 40.0f, 80.0f, 20.0f, 0.0f, 0xFFEBCB8B);
    gpu->circle(surface, 110.0f, 80.0f, 20.0f, 4.0f, 0xFF5E81AC);
    gpu->outline(surface, 150.0f, 10.0f, 40.0f, 40.0f, 3.0f, 0xFF88C0D0);

    SHAPES.surface = surface;
    gpu->clip(surface, 150.0f, 60.0f, 20.0f, 40.0f, ShapesOuter);
    SHAPES.surface = nullptr;

    if (SHAPES.sharp != nullptr && SHAPES.soft != nullptr)
    {
        gpu->image(surface, SHAPES.sharp, 250.0f, 10.0f, 40.0f, 20.0f);
        gpu->image(surface, SHAPES.soft, 250.0f, 40.0f, 40.0f, 20.0f);
    }

    // an icon of ui's, a square of 32 units; ui says false for a name that no plugin registered, so another is drawn in its place
    if (!SHAPES.ui.drawIcon(surface, "shapes_c.none", 80.0f, 112.0f, 32.0f, 0xFFEBCB8B))
    {
        SHAPES.ui.drawIcon(surface, "stop", 80.0f, 112.0f, 32.0f, 0xFFEBCB8B);
    }

    gpu->text(surface, SHAPES.regular, "Wide", 10.0f, 110.0f, 16.0f, 0xFFECEFF4);
    gpu->text(surface, SHAPES.bold, "Wide", 10.0f, 130.0f, 16.0f, 0xFFECEFF4);
}

// the textures go before gpu, which the plugin depends on
static void ShapesFree(void *data)
{
    (void)data;

    if (SHAPES.sharp != nullptr)
    {
        SHAPES.gpu.freeTexture(SHAPES.sharp);
    }

    if (SHAPES.soft != nullptr)
    {
        SHAPES.gpu.freeTexture(SHAPES.soft);
    }
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(DrawFunctions_Get(plugin, &SHAPES.draw));
    SHU_ReturnResult(GpuFunctions_Get(plugin, &SHAPES.gpu));
    SHU_ReturnResult(UiFunctions_Get(plugin, &SHAPES.ui));
    // an out argument is always given; the error stays nothing when there is a font
    const char *error = nullptr;
    SHAPES.regular = SHAPES.draw.font("ui", &error);
    SHAPES.bold = SHAPES.draw.styledFont("ui", "bold", &error);

    if (SHAPES.regular == nullptr || SHAPES.bold == nullptr)
    {
        ECS_LogError(plugin, "Cannot make the fonts: %s", error);
        return SHUResult_ErrAllocation;
    }

    // two pixels, red and blue, ARGB with premultiplied alpha in the native byte order: blue, green, red, then alpha; without a GPU device
    // there are no textures, and the panel draws the rest
    static const u8 pixels[] = {0x6A, 0x61, 0xBF, 0xFF, 0xAC, 0x81, 0x5E, 0xFF};
    SHAPES.sharp = SHAPES.gpu.texture(2, 1, (SHUSlice){.data = (void *)pixels, .size = sizeof(pixels)}, &error);
    SHAPES.soft = SHAPES.gpu.texture(2, 1, (SHUSlice){.data = (void *)pixels, .size = sizeof(pixels)}, &error);

    if (SHAPES.sharp != nullptr)
    {
        SHAPES.gpu.setTextureFilter(SHAPES.sharp, "nearest");
    }

    const ECSPluginDesc desc = {.Destroy = ShapesFree};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc), ShapesFree(nullptr););

    const ECSPanelTypeDesc panel = {
        .name = "panel",
        .title = "Shapes in C",
        .surface = ECSSurfaceType_Gpu,
        .Create = ShapesCreate,
        .Destroy = ShapesDestroy,
        .Draw = ShapesDraw,
    };

    return ECSPanelType_Register(plugin, &panel);
}

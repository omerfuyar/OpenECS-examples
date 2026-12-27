// A panel whose text stands on a wave, a line at a time that draw.text cannot draw: draw.glyphs says where each glyph of the text goes, and draw.glyph gives a
// glyph's picture, so a plugin draws the text itself. gpu draws its text so, from pictures that it keeps on the GPU; here the glyphs go into pixels.

#include "draw.h" // draw's functions; it includes OpenECS.h

#include <math.h>
#include <stdlib.h>
#include <string.h>

#define WAVE_GLYPHS 64
#define WAVE_TEXT "On a wave"

/// @brief A glyph of a text, as draw.glyphs gives it.
typedef struct WavePlace
{
    i32 number; // 0 for a filled rectangle, such as an underline, which this text has none of
    i32 x;      // in pixels, from the text's top left
    i32 y;
    i32 width;
    i32 height;
    i32 colored;
} WavePlace;

/// @brief A glyph's picture, kept by its number, which no other glyph ever has: draw gives it once.
typedef struct WaveGlyph
{
    i32 number;
    i32 width;
    i32 height;
    u8 *cover; // how much of each pixel the glyph covers, from 0 to 255
} WaveGlyph;

static struct
{
    DrawFunctions draw;
    void *font;
    WaveGlyph glyphs[WAVE_GLYPHS];
    usz count;
} WAVE = {0};

/// @brief Finds a glyph's picture, which it asks draw for the first time, or gives nullptr for one without a picture.
static const WaveGlyph *WaveFindOrAskGlyph(i32 number)
{
    for (usz i = 0; i < WAVE.count; i++)
    {
        if (WAVE.glyphs[i].number == number)
        {
            return &WAVE.glyphs[i];
        }
    }

    if (WAVE.count == WAVE_GLYPHS)
    {
        return nullptr;
    }

    WaveGlyph glyph = {.number = number};
    SHUSlice pixels = WAVE.draw.glyph(number, &glyph.width, &glyph.height);
    usz size = (usz)glyph.width * (usz)glyph.height;
    glyph.cover = size == 0 ? nullptr : malloc(size);

    if (glyph.cover == nullptr)
    {
        return nullptr;
    }

    // the glyph is white, with what it covers as its alpha
    for (usz i = 0; i < size; i++)
    {
        glyph.cover[i] = (u8)(((const u32 *)pixels.data)[i] >> 24U);
    }

    WAVE.glyphs[WAVE.count] = glyph;
    return &WAVE.glyphs[WAVE.count++];
}

/// @brief Draws a glyph in a colour with its top left at a pixel, over what is there.
static void WaveDrawGlyph(ECSSurface *surface, const WaveGlyph *glyph, i32 left, i32 top, ECSColor color)
{
    for (i32 y = 0; y < glyph->height; y++)
    {
        for (i32 x = 0; x < glyph->width; x++)
        {
            i32 toX = left + x;
            i32 toY = top + y;

            if (toX < 0 || toY < 0 || toX >= surface->width || toY >= surface->height)
            {
                continue;
            }

            u32 *pixel = (u32 *)((u8 *)surface->pixels.data + (usz)toY * (usz)surface->pitch) + toX;
            u32 cover = glyph->cover[(usz)y * (usz)glyph->width + (usz)x];
            u32 mixed = 0;

            for (u32 shift = 0; shift < 32; shift += 8)
            {
                u32 from = (*pixel >> shift) & 0xFFU;
                u32 ink = (color >> shift) & 0xFFU;
                mixed |= ((ink * cover + from * (255 - cover) + 127) / 255) << shift;
            }

            *pixel = mixed;
        }
    }
}

static SHUResult WaveCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)panel;
    (void)savedState;
    (void)version;
    *retState = nullptr;
    return SHUResult_Ok;
}

static void WaveDestroy(void *data)
{
    (void)data;
}

static void WaveDraw(void *data, ECSSurface *surface, f64 seconds)
{
    (void)data;
    (void)seconds;
    f32 scale = surface->scale;
    f32 width = 0.0f;
    f32 height = 0.0f;
    WAVE.draw.fill(surface, 0.0f, 0.0f, (f32)surface->width / scale, (f32)surface->height / scale, 0xFF1B2A4A);

    // the places and a glyph's pixels stay as they are until the next call of the same function
    SHUSlice list = WAVE.draw.glyphs(WAVE.font, WAVE_TEXT, 40.0f * scale, &width, &height);
    const WavePlace *places = list.data;
    f32 left = ((f32)surface->width - width) / 2.0f;
    f32 top = ((f32)surface->height - height) / 2.0f;

    for (usz i = 0; i < list.size / sizeof(WavePlace); i++)
    {
        const WaveGlyph *glyph = places[i].number == 0 ? nullptr : WaveFindOrAskGlyph(places[i].number);

        if (glyph != nullptr)
        {
            f32 along = ((f32)places[i].x + (f32)glyph->width / 2.0f) / width;
            f32 lift = sinf(along * 6.2832f) * 30.0f * scale;
            WaveDrawGlyph(surface, glyph, (i32)(left + (f32)places[i].x), (i32)(top + (f32)places[i].y - lift), 0xFFEBCB8B);
        }
    }
}

static void WaveFree(void *data)
{
    (void)data;

    for (usz i = 0; i < WAVE.count; i++)
    {
        free(WAVE.glyphs[i].cover);
    }

    memset(&WAVE, 0, sizeof(WAVE));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(DrawFunctions_Get(plugin, &WAVE.draw));
    const char *error = nullptr;
    WAVE.font = WAVE.draw.font("ui", &error);

    if (WAVE.font == nullptr)
    {
        ECS_LogError(plugin, "Cannot make the font: %s", error);
        return SHUResult_ErrAllocation;
    }

    const ECSPluginDesc desc = {.Destroy = WaveFree};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));

    const ECSPanelTypeDesc panel = {
        .name = "panel",
        .title = "Wave",
        .Create = WaveCreate,
        .Destroy = WaveDestroy,
        .Draw = WaveDraw,
    };

    return ECSPanelType_Register(plugin, &panel);
}

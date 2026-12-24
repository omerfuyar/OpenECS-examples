// The thumbnail_c plugin: small pictures of files, from C, which image reads in the background, so a large file does not hold the tool up.
// image.loadThumbnail gives a handle at once, and the picture later, on the main thread, to a function that gets the same handle, by which a plugin
// in C tells the thumbnails it waits for apart. The picture is the plugin's then, to free with draw. And as image holds the function's raw pointer,
// the plugin stops the thumbnails that it still waits for in its Destroy (OpenECS DESIGN 10.4, OpenECS-std DESIGN 6).

#include "draw.h"
#include "image.h" // the generated headers include OpenECS.h

#include <string.h>

#define SHEET_MAX 8

/// @brief A file whose small picture the plugin keeps.
typedef struct SheetFile
{
    void *thumbnail; // the thumbnail while it is read, or nullptr
    void *picture;   // the picture, an image of draw, once it is read, or nullptr if the file cannot be
} SheetFile;

static struct
{
    ECSPlugin plugin;
    DrawFunctions draw;
    ImageFunctions image;
    SheetFile files[SHEET_MAX];
    usz count;
} SHEET = {0};

// a picture comes, or nothing and why, which image has logged
static void SheetGot(void *picture, const char *error, void *thumbnail)
{
    (void)error;

    for (usz i = 0; i < SHEET.count; i++)
    {
        if (SHEET.files[i].thumbnail == thumbnail)
        {
            SHEET.files[i] = (SheetFile){.picture = picture};
        }
    }
}

// asks for a file's picture, at most side pixels long, and gives its place in the sheet, from 1, or 0 if the sheet has no room
static i32 SheetAdd(const char *path, i32 side)
{
    if (SHEET.count == SHEET_MAX)
    {
        return 0;
    }

    const char *error = nullptr;
    SHEET.files[SHEET.count++] = (SheetFile){.thumbnail = SHEET.image.loadThumbnail(path, side, SheetGot, &error)};
    return (i32)SHEET.count;
}

static i32 SheetWaiting(void)
{
    i32 waiting = 0;

    for (usz i = 0; i < SHEET.count; i++)
    {
        waiting += SHEET.files[i].thumbnail == nullptr ? 0 : 1;
    }

    return waiting;
}

static void SheetSize(i32 place, i32 *retWidth, i32 *retHeight)
{
    *retWidth = 0;
    *retHeight = 0;

    if (ECS_Check(SHEET.plugin, place > 0 && (usz)place <= SHEET.count, "The sheet has no place %d.", place) && SHEET.files[place - 1].picture != nullptr)
    {
        SHEET.draw.imageSize(SHEET.files[place - 1].picture, retWidth, retHeight);
    }
}

static void SheetDestroy(void *data)
{
    (void)data;

    for (usz i = 0; i < SHEET.count; i++)
    {
        if (SHEET.files[i].thumbnail != nullptr)
        {
            SHEET.image.stopThumbnail(SHEET.files[i].thumbnail);
        }

        if (SHEET.files[i].picture != nullptr)
        {
            SHEET.draw.freeImage(SHEET.files[i].picture);
        }
    }

    memset(&SHEET, 0, sizeof(SHEET));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHEET.plugin = plugin;
    SHU_ReturnResult(DrawFunctions_Get(plugin, &SHEET.draw));
    SHU_ReturnResult(ImageFunctions_Get(plugin, &SHEET.image));

    const ECSPluginDesc desc = {.Destroy = SheetDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "add", (ECSFunction)SheetAdd, "int(string path, int side)", "Asks for a small picture of a file, and gives its place in the sheet, or 0 without room"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "waiting", (ECSFunction)SheetWaiting, "int()", "Tells how many pictures are still read"));
    return ECSService_RegisterFunction(plugin, "size", (ECSFunction)SheetSize, "void(int place, out int width, out int height)", "Gives the size of the picture in a place, in pixels, 0 before it is there");
}

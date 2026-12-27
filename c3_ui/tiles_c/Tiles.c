// The tiles plugin in C: the same lists, ids and state as the Lua plugin in ../tiles, so both behave the same: a shelf of colours, four in a row,
// above a palette of a thousand, as many beside each other as fit. The arrows choose in all four ways, and go on from the shelf to the palette. In the
// palette, Ctrl and Shift choose several colours, and a double click or Return puts one on the shelf, where a drag gives it another place.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define COLORS 1000
#define SHELF 64
#define SEEN 40 // how many tiles of each list a test sees

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief A panel's state.
typedef struct Tiles
{
    ECSPanel panel;
    f32 scale;
    i32 shelf[SHELF]; // the numbers of the shelf's colours, in its order
    i32 shelfCount;
    i32 place;           // the shelf's chosen colour, by its place, from 1; 0 for none
    bool chosen[COLORS]; // whether each of the palette's colours is chosen
    i32 selected;        // the one chosen first, from 1; 0 for none
    i32 presses;         // how many presses and arrows chose in the palette
    i32 changes;         // how many of them chose something else
    i32 built;           // how many of the palette's tiles the last view built
} Tiles;

static SHUResult TilesCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    Tiles *tiles = calloc(1, sizeof(Tiles));

    if (tiles == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    tiles->panel = panel;
    tiles->scale = 1.0F;
    tiles->shelfCount = 10;
    tiles->place = 1;

    for (i32 i = 0; i < tiles->shelfCount; i++)
    {
        tiles->shelf[i] = i + 1;
    }

    static const char *const DROPS[] = {"example.color"};
    *retState = tiles;
    return ECSPanel_AcceptDrops(panel, DROPS, 1);
}

static void TilesDestroy(void *data)
{
    free(data);
}

/// @brief A tile: a colour with room around it, where the list shows that it is chosen, or under the pointer.
static void Tile(const char *list, i32 item, i32 number)
{
    char id[32];
    char color[16];
    snprintf(id, sizeof(id), "%s:%d", list, (int)item);
    snprintf(color, sizeof(color), "#%02X%02X%02X", (unsigned)(number * 53 % 256), (unsigned)(number * 97 % 256), (unsigned)(number * 29 % 256));

    UI_COLUMN(.id = id, .padding = 3)
    {
        UI_COLUMN(.height = 24, .background = color)
        {
        }
    }
}

static bool ShelfDrag(void *user, const ECSValue *item, const char **retType, ECSValue *retValue)
{
    (void)user;
    *retType = "example.color";
    ECSValue_SetInteger(retValue, ECSValue_GetInteger(item, 0));
    return true;
}

// a colour of the shelf dropped before or after another one, at its left or its right half, stands there
static void ShelfDrop(void *user, const UiDrop *drop)
{
    Tiles *tiles = user;
    i32 from = (i32)ECSValue_GetInteger(drop->value, 0);
    i32 place = (i32)ECSValue_GetInteger(drop->item, 0);

    if (from < 1 || from > tiles->shelfCount)
    {
        return;
    }

    i32 number = tiles->shelf[from - 1];
    i32 target = place == 0 ? tiles->shelfCount : place - (from < place ? 1 : 0) + (drop->where == UI_AFTER ? 1 : 0);
    memmove(&tiles->shelf[from - 1], &tiles->shelf[from], (usz)(tiles->shelfCount - from) * sizeof(i32));
    memmove(&tiles->shelf[target], &tiles->shelf[target - 1], (usz)(tiles->shelfCount - target) * sizeof(i32));
    tiles->shelf[target - 1] = number;
    tiles->place = target;
}

static void TilesView(void *data, ECSSurface *surface)
{
    Tiles *tiles = data;
    tiles->scale = surface->scale;
    // a long list builds the items in view and near it; it knows its columns from its last show
    i32 first = 0;
    i32 last = 0;
    UI_PLUGIN.functions.range(tiles->panel, "palette", COLORS, &first, &last);
    tiles->built = last - first + 1;

    UI_COLUMN(.style = &UI_PLUGIN.styles.view)
    {
        // columns says how many stand beside each other, and they share the list's width
        UI_LIST(&tiles->place, .id = "shelf", .columns = 4, .gap = 4, .maxHeight = 160, .grow = UI_FIXED, .user = tiles, .onDrag = ShelfDrag, .onDrop = ShelfDrop)
        {
            for (i32 i = 0; i < tiles->shelfCount; i++)
            {
                Tile("shelf", i + 1, tiles->shelf[i]);
            }
        }

        UI_SEPARATOR();

        // columnWidth says how wide each is, and as many stand beside each other as fit; of a list with UI_LIST_MANY, several items may be chosen,
        // which a press writes into the array
        UI_LIST_MANY(&tiles->selected, tiles->chosen, COLORS, .id = "palette", .columnWidth = 40, .gap = 4, .count = COLORS, .first = first, .onOpen = true)
        {
            for (i32 number = first; number <= last; number++)
            {
                Tile("palette", number, number);
            }
        }

        // UI_SELECTED says after the list's block whether a press or an arrow chose, also what was chosen already, and UI_CHANGED whether the choice is another
        tiles->presses += UI_SELECTED("palette") ? 1 : 0;
        tiles->changes += UI_CHANGED("palette") ? 1 : 0;
    }

    i32 opened = UI_OPENED("palette");

    if (opened != 0 && tiles->shelfCount < SHELF)
    {
        tiles->shelf[tiles->shelfCount++] = opened;
        ECSPanel_Redraw(tiles->panel);
    }
}

/// @brief Sets a field of a table to a number.
static SHUResult SetNumber(ECSValue *table, const char *name, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

/// @brief Saves an element's rectangle, in pixels, under its id; nothing for one that is not built.
static SHUResult SaveRect(const Tiles *tiles, ECSValue *retRects, const char *list, i32 item)
{
    static const char *const SIDES[] = {"x", "y", "width", "height"};
    char id[32];
    snprintf(id, sizeof(id), item == 0 ? "%s" : "%s:%d", list, (int)item);
    const ECSValue *rect = UI_PLUGIN.functions.rect(tiles->panel, id);

    if (ECSValue_GetType(rect) != ECSValueType_Table)
    {
        return SHUResult_Ok;
    }

    ECSValue *saved = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retRects, id, &saved));
    ECSValue_SetTable(saved);

    for (usz i = 0; i < 4; i++)
    {
        SHU_ReturnResult(SetNumber(saved, SIDES[i], ECSValue_GetNumber(ECSValue_GetTableField(rect, SIDES[i]), 0.0) * tiles->scale));
    }

    return SHUResult_Ok;
}

/// @brief Saves the shelf's colours and the chosen ones of the palette, each as a list of numbers.
static SHUResult SaveNumbers(const Tiles *tiles, ECSValue *retTestState)
{
    ECSValue *shelf = nullptr;
    ECSValue *chosen = nullptr;
    ECSValue *item = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "shelf", &shelf));
    ECSValue_SetTable(shelf);

    for (i32 i = 0; i < tiles->shelfCount; i++)
    {
        SHU_ReturnResult(ECSValue_AddListItem(shelf, &item));
        ECSValue_SetNumber(item, tiles->shelf[i]);
    }

    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "chosen", &chosen));
    ECSValue_SetTable(chosen);

    for (i32 i = 0; i < COLORS; i++)
    {
        if (tiles->chosen[i])
        {
            SHU_ReturnResult(ECSValue_AddListItem(chosen, &item));
            ECSValue_SetNumber(item, i + 1);
        }
    }

    return SHUResult_Ok;
}

/// @brief What a test reads of the panel: the choices, how often the palette's was pressed and changed, which list has the keys, how many tiles of the
/// palette are built, and where tiles are, in pixels: the lists' first ones, and the one chosen first.
static SHUResult TilesTestState(void *data, ECSValue *retTestState)
{
    const Tiles *tiles = data;
    ECSValue_SetTable(retTestState);
    SHU_ReturnResult(SaveNumbers(tiles, retTestState));
    SHU_ReturnResult(SetNumber(retTestState, "place", tiles->place));
    SHU_ReturnResult(SetNumber(retTestState, "built", tiles->built));
    SHU_ReturnResult(SetNumber(retTestState, "presses", tiles->presses));
    SHU_ReturnResult(SetNumber(retTestState, "changes", tiles->changes));

    if (tiles->selected != 0)
    {
        SHU_ReturnResult(SetNumber(retTestState, "first", tiles->selected));
    }

    ECSValue *rects = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rects", &rects));
    ECSValue_SetTable(rects);
    SHU_ReturnResult(SaveRect(tiles, rects, "palette", tiles->selected));

    for (i32 i = 0; i <= SEEN; i++)
    {
        SHU_ReturnResult(SaveRect(tiles, rects, "shelf", i));
        SHU_ReturnResult(SaveRect(tiles, rects, "palette", i));
    }

    // whether an element, or one in it, has the keys
    const char *keys = UI_PLUGIN.functions.hasKeys(tiles->panel, "shelf") ? "shelf" : nullptr;
    keys = UI_PLUGIN.functions.hasKeys(tiles->panel, "palette") ? "palette" : keys;

    if (keys != nullptr)
    {
        ECSValue *field = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "keys", &field));
        SHU_ReturnResult(ECSValue_SetString(field, keys));
    }

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));

    const UiPanelTypeDesc tiles = {
        .type = {.name = "panel", .title = "Tiles in C", .Create = TilesCreate, .Destroy = TilesDestroy, .TestState = TilesTestState},
        .View = TilesView,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &tiles));
}

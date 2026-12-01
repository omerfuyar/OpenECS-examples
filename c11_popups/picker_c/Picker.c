// The picker of picker in C: a right-click menu chooses the panel's colour, and its row More opens a submenu beside it, a popup opened
// from the menu's popup with ECSPopup_OpenFrom.

#include "OpenECS.h"

#include <stdlib.h>
#include <string.h>

#define PICKER_ROW 28.0f    // a row's height, in layout units
#define PICKER_WIDTH 160.0f // a menu's width, in layout units
#define PICKER_COUNT(array) (sizeof(array) / sizeof((array)[0]))

/// @brief A row of a menu: a colour, or none for the row that opens the submenu.
typedef struct PickerRow
{
    const char *label;
    ECSColor color;
} PickerRow;

static const PickerRow PICKER_CHOICES[] = {{"Red", 0xFFBF616A}, {"Green", 0xFFA3BE8C}, {"Blue", 0xFF5E81AC}, {"Yellow", 0xFFEBCB8B}, {"More", 0}};
static const PickerRow PICKER_MORE[] = {{"Orange", 0xFFD08770}, {"Purple", 0xFFB48EAD}};

typedef struct Picker Picker;

/// @brief An open menu: its popup, its rows and the row under the pointer. Its Closed function frees it.
typedef struct PickerMenu
{
    Picker *picker;
    ECSPopup popup;
    const PickerRow *rows;
    usz count;
    i32 hover; // -1 for none
    bool sub;  // it is the submenu
} PickerMenu;

struct Picker
{
    ECSPanel panel;
    ECSColor color;
    f32 scale;
    PickerMenu *menu; // the open menu, or nullptr
    PickerMenu *more; // its open submenu, or nullptr
};

static void PickerMenuDraw(void *data, ECSSurface *surface)
{
    PickerMenu *menu = data;
    i32 row = (i32)(PICKER_ROW * surface->scale);
    ECSPopupItem items[PICKER_COUNT(PICKER_CHOICES)] = {0};

    for (usz i = 0; i < menu->count; i++)
    {
        // the rows it shows, which a test reads with test.menu
        items[i] = (ECSPopupItem){.label = menu->rows[i].label, .enabled = true, .chosen = (i32)i == menu->hover};
        ECSSurface_Fill(surface, 0, (i32)i * row, surface->width, row, (i32)i == menu->hover ? 0xFF4C566A : 0xFF3B4252);

        // a swatch of the colour, or an arrow for the row that opens the submenu
        i32 mark = row / 3;
        i32 x = menu->rows[i].color != 0 ? mark : surface->width - 2 * mark;
        ECSSurface_Fill(surface, x, (i32)i * row + mark, mark, mark, menu->rows[i].color != 0 ? menu->rows[i].color : 0xFFD8DEE9);
    }

    // only a test reads them, so the menu works without them
    if (ECSPopup_SetItems(menu->popup, items, menu->count) != SHUResult_Ok)
    {
        return;
    }
}

static void PickerMenuClosed(void *data)
{
    PickerMenu *menu = data;
    Picker *picker = menu->picker;
    picker->menu = picker->menu == menu ? nullptr : picker->menu;
    picker->more = picker->more == menu ? nullptr : picker->more;
    free(menu);
}

static void PickerMenuEvent(void *data, const ECSPanelEvent *event);

/// @brief Opens a menu of rows: from the panel at a point of it, or from another menu beside it, when parent is not nullptr.
/// @return The menu, or nullptr if it cannot open.
static PickerMenu *PickerOpenMenu(Picker *picker, ECSPopup parent, const PickerRow *rows, usz count, f32 anchorX, f32 anchorY)
{
    PickerMenu *menu = calloc(1, sizeof(PickerMenu));

    if (menu == nullptr)
    {
        return nullptr;
    }

    *menu = (PickerMenu){.picker = picker, .rows = rows, .count = count, .hover = -1, .sub = parent != nullptr};
    const ECSPopupDesc desc = {
        .type = ECSPopupType_Menu,
        .anchorX = anchorX, // in the surface pixels of the panel, or of the menu it opens from
        .anchorY = anchorY,
        .width = PICKER_WIDTH,
        .height = PICKER_ROW * (f32)count,
        .Draw = PickerMenuDraw,
        .Event = PickerMenuEvent,
        .Closed = PickerMenuClosed,
        .data = menu,
    };

    // a submenu opens beside its menu, and closes with it, before it
    SHUResult result = parent != nullptr ? ECSPopup_OpenFrom(parent, &menu->popup, &desc) : ECSPopup_Open(picker->panel, &menu->popup, &desc);

    if (result != SHUResult_Ok)
    {
        free(menu);
        return nullptr;
    }

    return menu;
}

/// @brief Opens the submenu beside the menu, at the top of a row, unless it is open.
static void PickerOpenMore(Picker *picker, i32 row)
{
    if (picker->more == nullptr && picker->menu != nullptr)
    {
        picker->more = PickerOpenMenu(picker, picker->menu->popup, PICKER_MORE, PICKER_COUNT(PICKER_MORE), 0.0f, (f32)row * PICKER_ROW * picker->scale);
    }
}

/// @brief Closes the submenu, if it is open.
static void PickerCloseMore(Picker *picker)
{
    if (picker->more != nullptr)
    {
        ECSPopup_Close(&picker->more->popup);
    }
}

/// @brief Chooses a row's colour, and closes the menu, with its submenu.
static void PickerChoose(Picker *picker, ECSColor color)
{
    picker->color = color;
    ECSPanel_Redraw(picker->panel);

    if (picker->menu != nullptr)
    {
        ECSPopup_Close(&picker->menu->popup);
    }
}

/// @brief Handles the pointer in a menu: pointing at a row marks it, and a release chooses it.
static void PickerMenuPointer(PickerMenu *menu, const ECSPanelEvent *event)
{
    Picker *picker = menu->picker;
    f32 y = event->pointer.y;
    i32 row = y >= 0.0f && y < PICKER_ROW * picker->scale * (f32)menu->count ? (i32)(y / (PICKER_ROW * picker->scale)) : -1;

    if (event->type == ECSPanelEventType_PointerMove && row != menu->hover)
    {
        menu->hover = row;
        ECSPopup_Redraw(menu->popup);

        // pointing at More opens its submenu, and pointing at another row closes it
        if (row >= 0 && menu->rows[row].color == 0)
        {
            PickerOpenMore(picker, row);
        }
        else if (row >= 0 && !menu->sub)
        {
            PickerCloseMore(picker);
        }
    }
    else if (event->type == ECSPanelEventType_PointerUp && row >= 0 && menu->rows[row].color != 0)
    {
        PickerChoose(picker, menu->rows[row].color);
    }
}

/// @brief Handles a key in a menu, the newest one, which takes the keys.
static void PickerMenuKey(PickerMenu *menu, const char *key)
{
    i32 count = (i32)menu->count;
    bool more = menu->hover >= 0 && menu->rows[menu->hover].color == 0;

    if (strcmp(key, "Up") == 0 || strcmp(key, "Down") == 0)
    {
        i32 step = strcmp(key, "Up") == 0 ? -1 : 1;
        i32 from = menu->hover >= 0 ? menu->hover : (step > 0 ? -1 : count);
        menu->hover = (from + step + count) % count;
        ECSPopup_Redraw(menu->popup);
    }
    else if ((strcmp(key, "Right") == 0 || strcmp(key, "Return") == 0) && more)
    {
        PickerOpenMore(menu->picker, menu->hover);
    }
    else if (strcmp(key, "Return") == 0 && menu->hover >= 0)
    {
        PickerChoose(menu->picker, menu->rows[menu->hover].color);
    }
    else if (strcmp(key, "Left") == 0 && menu->sub)
    {
        // the submenu closes, and its menu takes the keys again
        ECSPopup_Close(&menu->popup);
    }
}

static void PickerMenuEvent(void *data, const ECSPanelEvent *event)
{
    if (event->type == ECSPanelEventType_PointerMove || event->type == ECSPanelEventType_PointerUp)
    {
        PickerMenuPointer(data, event);
    }
    else if (event->type == ECSPanelEventType_KeyDown)
    {
        PickerMenuKey(data, event->key.name);
    }
}

static SHUResult PickerCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;

    Picker *picker = calloc(1, sizeof(Picker));

    if (picker == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    picker->panel = panel;
    picker->color = 0xFF4C566A;
    picker->scale = 1.0f;
    *retState = picker;
    return SHUResult_Ok;
}

static void PickerDestroy(void *state)
{
    // the core closed its popups and ran their Closed functions before
    free(state);
}

static void PickerDraw(void *state, ECSSurface *surface, f64 seconds)
{
    (void)seconds;

    Picker *picker = state;
    picker->scale = surface->scale;
    ECSSurface_Fill(surface, 0, 0, surface->width, surface->height, picker->color);
}

static void PickerEvent(void *state, const ECSPanelEvent *event)
{
    Picker *picker = state;

    if (event->type != ECSPanelEventType_PointerDown || event->pointer.button != 3)
    {
        return;
    }

    // at most one menu is open
    if (picker->menu != nullptr)
    {
        ECSPopup_Close(&picker->menu->popup);
    }

    picker->menu = PickerOpenMenu(picker, nullptr, PICKER_CHOICES, PICKER_COUNT(PICKER_CHOICES), event->pointer.x, event->pointer.y);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    const ECSPanelTypeDesc picker = {
        .name = "panel",
        .title = "Picker in C",
        .Create = PickerCreate,
        .Destroy = PickerDestroy,
        .Draw = PickerDraw,
        .Event = PickerEvent,
    };

    return ECSPanelType_Register(plugin, &picker);
}

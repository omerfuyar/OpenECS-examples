// The picker of picker in C: a right-click menu chooses the panel's colour, and its row More opens a submenu beside it, a popup opened
// from the menu's popup with ECSPopup_OpenFrom. The title bar's field Find a colour, or Ctrl+F, opens a finder below the field, which
// ECSPanel_FindTitleButton finds: a popup that takes typed text, with ECSPopup_SetTextInput, and shows the colours whose names hold it. The
// menu Colour of the title bar, which the preset names, holds the plugin's items, added with ECSMenu_Add: a submenu made each time it opens,
// the finder, a colour picked from the screen, and a reset that is dimmed while it has nothing to do.

#include "OpenECS.h"

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PICKER_ROW 28.0f    // a row's height, in layout units
#define PICKER_WIDTH 160.0f // a menu's width, in layout units
#define PICKER_COUNT(array) (sizeof(array) / sizeof((array)[0]))
#define PICKER_FIND_WIDTH 220.0f // the finder's width, in layout units
#define PICKER_QUERY_SIZE 64     // the most bytes of typed text the finder keeps, with its end
#define PICKER_MAX 8             // the most pickers the finder knows of
#define PICKER_FIRST 0xFF4C566A  // a new picker's colour

/// @brief A row of a menu: a colour, or none for the row that opens the submenu.
typedef struct PickerRow
{
    const char *label;
    ECSColor color;
} PickerRow;

static const PickerRow PICKER_CHOICES[] = {{"Red", 0xFFBF616A}, {"Green", 0xFFA3BE8C}, {"Blue", 0xFF5E81AC}, {"Yellow", 0xFFEBCB8B}, {"More", 0}};
static const PickerRow PICKER_MORE[] = {{"Orange", 0xFFD08770}, {"Purple", 0xFFB48EAD}};

typedef struct Picker Picker;

/// @brief The open finder: its popup, the typed text, the colours whose names hold it and the chosen one. Its Closed function frees it.
typedef struct PickerFinder
{
    Picker *picker;
    ECSPopup popup;
    char query[PICKER_QUERY_SIZE];
    const PickerRow *found[PICKER_COUNT(PICKER_CHOICES) + PICKER_COUNT(PICKER_MORE)];
    usz count;
    i32 chosen; // from 0
} PickerFinder;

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
    PickerMenu *menu;     // the open menu, or nullptr
    PickerMenu *more;     // its open submenu, or nullptr
    PickerFinder *finder; // the open finder, or nullptr
};

static Picker *PICKERS[PICKER_MAX]; // the open pickers, so the finder opens for the focused one, or the first
static ECSColor PICKER_FORGOTTEN;   // the colour that Delete took out of the finder last, which it finds no more, or 0
static ECSPlugin PICKER_PLUGIN;     // the plugin, which adds its items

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

/// @brief Whether a colour's name holds the typed text, whatever their case.
static bool PickerHolds(const char *name, const char *query)
{
    for (usz start = 0; name[start] != '\0' || query[0] == '\0'; start++)
    {
        usz i = 0;

        while (query[i] != '\0' && name[start + i] != '\0' && tolower((unsigned char)name[start + i]) == tolower((unsigned char)query[i]))
        {
            i++;
        }

        if (query[i] == '\0')
        {
            return true;
        }
    }

    return false;
}

/// @brief Finds the colours whose names hold the typed text, and sizes the finder to show them below the text's row.
static void PickerFindColors(PickerFinder *finder)
{
    const PickerRow *const lists[] = {PICKER_CHOICES, PICKER_MORE};
    const usz counts[] = {PICKER_COUNT(PICKER_CHOICES), PICKER_COUNT(PICKER_MORE)};
    finder->count = 0;

    for (usz list = 0; list < 2; list++)
    {
        for (usz i = 0; i < counts[list]; i++)
        {
            if (lists[list][i].color != 0 && lists[list][i].color != PICKER_FORGOTTEN && PickerHolds(lists[list][i].label, finder->query))
            {
                finder->found[finder->count++] = &lists[list][i];
            }
        }
    }

    finder->chosen = finder->chosen < (i32)finder->count ? finder->chosen : (i32)finder->count - 1;
    finder->chosen = finder->chosen < 0 ? 0 : finder->chosen;
    ECSPopup_SetSize(finder->popup, PICKER_FIND_WIDTH, PICKER_ROW * (f32)(finder->count + 1));
}

static void PickerFinderDraw(void *data, ECSSurface *surface)
{
    PickerFinder *finder = data;
    i32 row = (i32)(PICKER_ROW * surface->scale);
    ECSPopupItem items[PICKER_COUNT(finder->found)] = {0};
    ECSSurface_Fill(surface, 0, 0, surface->width, surface->height, 0xFF3B4252);

    // the first row is the typed text's, which this example does not draw; the colours found follow
    for (usz i = 0; i < finder->count; i++)
    {
        items[i] = (ECSPopupItem){.label = finder->found[i]->label, .enabled = true, .chosen = (i32)i == finder->chosen};
        ECSSurface_Fill(surface, 0, (i32)(i + 1) * row, surface->width, row, (i32)i == finder->chosen ? 0xFF4C566A : 0xFF3B4252);
        ECSSurface_Fill(surface, row / 3, (i32)(i + 1) * row + row / 3, row / 3, row / 3, finder->found[i]->color);
    }

    if (ECSPopup_SetItems(finder->popup, items, finder->count) != SHUResult_Ok)
    {
        return;
    }
}

static void PickerFinderClosed(void *data)
{
    PickerFinder *finder = data;
    finder->picker->finder = nullptr;
    free(finder);
}

/// @brief Takes a colour found, and closes the finder.
static void PickerTake(PickerFinder *finder, i32 index)
{
    if (index >= 0 && (usz)index < finder->count)
    {
        finder->picker->color = finder->found[index]->color;
        ECSPanel_Redraw(finder->picker->panel);
        ECSPopup_Close(&finder->popup);
    }
}

/// @brief Takes a colour found out of the finder, after asking. The finder stays open: the core hides it while the dialog waits, so it does not cover the question.
static void PickerForget(PickerFinder *finder, i32 index)
{
    static const char *const BUTTONS[] = {"Forget", "Keep"};
    usz button = 1;

    if (index < 0 || (usz)index >= finder->count)
    {
        return;
    }

    char question[64];
    snprintf(question, sizeof(question), "Take %s out of the finder?", finder->found[index]->label);

    if (ECSDialog_ShowMessage("Forget a colour", question, BUTTONS, 2, &button) == SHUResult_Ok && button == 0)
    {
        PICKER_FORGOTTEN = finder->found[index]->color;
        PickerFindColors(finder);
    }
}

static void PickerFinderEvent(void *data, const ECSPanelEvent *event)
{
    PickerFinder *finder = data;
    usz length = strlen(finder->query);

    if (event->type == ECSPanelEventType_Text && length + strlen(event->text.text) < PICKER_QUERY_SIZE)
    {
        strcat(finder->query, event->text.text);
        PickerFindColors(finder);
        ECSPopup_Redraw(finder->popup);
    }
    else if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "Backspace") == 0 && length > 0)
    {
        // a character's bytes after its first are 10xxxxxx
        do
        {
            length--;
        } while (length > 0 && ((unsigned char)finder->query[length] & 0xC0U) == 0x80U);

        finder->query[length] = '\0';
        PickerFindColors(finder);
        ECSPopup_Redraw(finder->popup);
    }
    else if (event->type == ECSPanelEventType_KeyDown && (strcmp(event->key.name, "Up") == 0 || strcmp(event->key.name, "Down") == 0) && finder->count > 0)
    {
        i32 step = strcmp(event->key.name, "Up") == 0 ? -1 : 1;
        finder->chosen = (finder->chosen + step + (i32)finder->count) % (i32)finder->count;
        ECSPopup_Redraw(finder->popup);
    }
    else if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "Return") == 0)
    {
        PickerTake(finder, finder->chosen);
    }
    else if (event->type == ECSPanelEventType_KeyDown && strcmp(event->key.name, "Delete") == 0)
    {
        PickerForget(finder, finder->chosen);
    }
    else if (event->type == ECSPanelEventType_PointerUp)
    {
        PickerTake(finder, (i32)(event->pointer.y / (PICKER_ROW * finder->picker->scale)) - 1);
    }
}

/// @brief Opens the finder below the title bar's field Find a colour, or at the panel's corner when the title bar does not show it.
static void PickerOpenFinder(Picker *picker)
{
    PickerFinder *finder = calloc(1, sizeof(PickerFinder));

    if (finder == nullptr)
    {
        return;
    }

    // where the field is, from the panel's corner, so the finder opens below it
    f32 x = 0.0f;
    f32 y = 0.0f;
    f32 width = 0.0f;
    f32 height = 0.0f;
    bool shown = ECSPanel_FindTitleButton(picker->panel, "picker_c.find", &x, &y, &width, &height);

    finder->picker = picker;
    const ECSPopupDesc desc = {
        .type = ECSPopupType_Menu,
        .anchorX = shown ? x : 0.0f,
        .anchorY = shown ? y : 0.0f,
        .anchorHeight = shown ? height : 0.0f,
        .width = PICKER_FIND_WIDTH,
        .height = PICKER_ROW,
        .Draw = PickerFinderDraw,
        .Event = PickerFinderEvent,
        .Closed = PickerFinderClosed,
        .data = finder,
    };

    if (ECSPopup_Open(picker->panel, &finder->popup, &desc) != SHUResult_Ok)
    {
        free(finder);
        return;
    }

    // the text cursor is at the start of the typed text's row, where the input method shows its window
    picker->finder = finder;
    ECSPopup_SetTextInput(finder->popup, true, 8.0f * picker->scale, 0.0f, 1.0f, PICKER_ROW * picker->scale);
    PickerFindColors(finder);
}

/// @brief Gives the picker that the title bar's menus act on: the focused one, or the first, or nullptr.
static Picker *PickerCurrent(void)
{
    ECSPanel focus = ECSLayout_GetFocus();
    Picker *picker = nullptr;

    for (usz i = 0; i < PICKER_MAX; i++)
    {
        picker = PICKERS[i] != nullptr && (picker == nullptr || PICKERS[i]->panel == focus) ? PICKERS[i] : picker;
    }

    return picker;
}

/// @brief Opens the finder of the focused picker, or of the first, unless it is open.
static void PickerFind(void)
{
    Picker *picker = PickerCurrent();

    if (picker != nullptr && picker->finder == nullptr)
    {
        PickerOpenFinder(picker);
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
    picker->color = PICKER_FIRST;
    picker->scale = 1.0f;

    for (usz i = 0; i < PICKER_MAX; i++)
    {
        if (PICKERS[i] == nullptr)
        {
            PICKERS[i] = picker;
            break;
        }
    }

    *retState = picker;
    return SHUResult_Ok;
}

static void PickerDestroy(void *state)
{
    // the core closed its popups and ran their Closed functions before
    for (usz i = 0; i < PICKER_MAX; i++)
    {
        PICKERS[i] = PICKERS[i] == state ? nullptr : PICKERS[i];
    }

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

/// @brief Gets the colour that the user picked, or nullptr when they cancelled. data is the picker that asked, which may be closed by now.
static void PickerPicked(void *data, const ECSColor *color)
{
    for (usz i = 0; color != nullptr && i < PICKER_MAX; i++)
    {
        if (PICKERS[i] != nullptr && PICKERS[i] == data)
        {
            PICKERS[i]->color = *color;
            ECSPanel_Redraw(PICKERS[i]->panel);
        }
    }
}

/// @brief Lets the user pick the current picker's colour from the screen, with the next click.
static void PickerPick(void)
{
    Picker *picker = PickerCurrent();

    if (picker != nullptr && ECSDialog_PickColor(PICKER_PLUGIN, PickerPicked, picker) != SHUResult_Ok)
    {
        ECS_LogWarn(PICKER_PLUGIN, "No colour can be picked.");
    }
}

/// @brief Sets the current picker's colour back to the first.
static void PickerReset(void)
{
    Picker *picker = PickerCurrent();

    if (picker != nullptr)
    {
        picker->color = PICKER_FIRST;
        ECSPanel_Redraw(picker->panel);
    }
}

/// @brief An entry of the submenu Choose runs this, with the colour's row as its data.
static void PickerTakeChoice(void *data)
{
    Picker *picker = PickerCurrent();

    if (picker != nullptr)
    {
        picker->color = ((const PickerRow *)data)->color;
        ECSPanel_Redraw(picker->panel);
    }
}

/// @brief The submenu Choose, made each time the menu opens: every colour, the current one marked. The entries stay valid until the next call.
static usz PickerChoices(ECSPanel panel, void *data, const ECSMenuEntry **retEntries)
{
    (void)panel;
    (void)data;
    static ECSMenuEntry entries[PICKER_COUNT(PICKER_CHOICES) - 1 + PICKER_COUNT(PICKER_MORE)];
    const Picker *picker = PickerCurrent();
    usz count = 0;

    for (usz i = 0; i < PICKER_COUNT(PICKER_CHOICES) + PICKER_COUNT(PICKER_MORE); i++)
    {
        const PickerRow *row = i < PICKER_COUNT(PICKER_CHOICES) ? &PICKER_CHOICES[i] : &PICKER_MORE[i - PICKER_COUNT(PICKER_CHOICES)];

        if (row->color != 0)
        {
            entries[count++] = (ECSMenuEntry){.label = row->label, .Click = PickerTakeChoice, .data = (void *)row, .checked = picker != nullptr && picker->color == row->color};
        }
    }

    *retEntries = entries;
    return count;
}

/// @brief The reset's label, which says what it would do.
static const char *PickerResetLabel(ECSPanel panel, void *data)
{
    (void)panel;
    (void)data;
    const Picker *picker = PickerCurrent();
    return picker != nullptr && picker->color != PICKER_FIRST ? "Reset to grey" : "Reset";
}

/// @brief The reset is dimmed, with why, while the colour is the first one.
static bool PickerResetEnabled(ECSPanel panel, void *data, const char **retWhy)
{
    (void)panel;
    (void)data;
    const Picker *picker = PickerCurrent();
    *retWhy = "The colour is grey already.";
    return picker != nullptr && picker->color != PICKER_FIRST;
}

/// @brief Adds buttons to the right of the title bar, as a test does to fill the title bar: a field Find without a width, then plain buttons, each
/// named by its number.
static void PickerAddButtons(i32 count)
{
    const ECSMenuItemDesc field = {.menu = "ecs.titleBar", .function = "picker_c.find", .label = "Find", .order = 10, .right = true, .field = true};
    if (ECSMenu_Add(PICKER_PLUGIN, &field))
    {
        return;
    }

    for (i32 i = 1; i <= count; i++)
    {
        char label[16];
        (void)snprintf(label, sizeof(label), "%d", (int)i);
        // the core copies the item's texts
        const ECSMenuItemDesc button = {.menu = "ecs.titleBar", .function = "picker_c.find", .label = label, .order = 10 + i, .right = true};
        if (ECSMenu_Add(PICKER_PLUGIN, &button))
        {
            return;
        }
    }
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PICKER_PLUGIN = plugin;
    const ECSPanelTypeDesc picker = {
        .name = "panel",
        .title = "Picker in C",
        .Create = PickerCreate,
        .Destroy = PickerDestroy,
        .Draw = PickerDraw,
        .Event = PickerEvent,
    };

    SHU_ReturnResult(ECSPanelType_Register(plugin, &picker));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "find", (ECSFunction)PickerFind, "void()", "Find a colour by its name"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "pick", (ECSFunction)PickerPick, "void()", "Pick a colour from the screen"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "reset", (ECSFunction)PickerReset, "void()", "Reset the colour"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "addButtons", (ECSFunction)PickerAddButtons, "void(int count)",
                                                 "Add a field Find and buttons named by their numbers to the right of the title bar, as a test does to fill the title bar"));

    // the items of the menus, as picker in Lua adds them: the title bar's field, the menu Colour's items in their groups, which lines set
    // apart, and the panel type's own item, which a right click on its tab shows after the core's
    const ECSMenuItemDesc items[] = {
        {.menu = "ecs.titleBar", .function = "picker_c.find", .label = "Find a colour", .right = true, .field = true, .width = 200.0f},
        {.menu = "Colour", .label = "Choose", .group = "choose", .order = 10, .Entries = PickerChoices},
        {.menu = "Colour", .function = "picker_c.find", .label = "Find…", .group = "choose", .order = 20},
        {.menu = "Colour", .function = "picker_c.pick", .label = "Pick from the screen", .group = "choose", .order = 30},
        {.menu = "Colour", .function = "picker_c.reset", .group = "reset", .order = 40, .Label = PickerResetLabel, .Enabled = PickerResetEnabled},
        {.menu = "picker_c.panel", .function = "picker_c.reset"},
    };

    for (usz i = 0; i < PICKER_COUNT(items); i++)
    {
        SHU_ReturnResult(ECSMenu_Add(plugin, &items[i]));
    }

    return SHUResult_Ok;
}

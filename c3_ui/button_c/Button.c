// The controls of the button plugin, in C: the same elements, ids and state as the Lua plugin in ../button, so both behave the same. ui's header,
// which the build writes from ui's functions (OpenECS DESIGN 10.10), has macros that describe the elements in the manner of Clay's CLAY: a container's
// block holds its children, and each draw describes them anew. ui builds them with the same functions as for Lua. An element with an id keeps what
// happened to it, and its macro takes that at the next draw; where ui needs an answer at once, as a drag does, the props take C functions.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <ctype.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief draw's functions that make an image of pixels in memory and free it.
static struct
{
    void *(*NewImage)(i32 width, i32 height, SHUSlice pixels, const char **retError);
    void (*FreeImage)(void *image);
} DRAW;

// a style is a UiProps of look props, kept in a variable so elements share it, and .style points to it; UI_PLUGIN.styles holds ui's own
static const UiProps LABELED = {.gap = 8};

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))

static const char *const FRUITS[] = {"Apple", "Banana", "Cherry", nullptr};
// choices in folders, by "/": the dropdown opens the core's menu, with a submenu for each folder
static const char *const SNACKS[] = {"Fruit/Apple", "Fruit/Cherry", "Nut/Almond", nullptr};
// more choices than a window holds, so the dropdown's popup scrolls; the last shows the same as the first, as a choice's number tells it apart
static const char *const ITEMS[] = {"Item 1", "Item 2", "Item 3", "Item 4", "Item 5", "Item 6", "Item 7", "Item 8", "Item 9", "Item 10", "Item 11", "Item 12", "Item 13", "Item 14", "Item 15", "Item 16", "Item 17", "Item 18", "Item 19", "Item 20", "Item 21", "Item 22", "Item 23", "Item 24", "Item 25", "Item 26", "Item 27", "Item 28", "Item 29", "Item 30", "Item 31", "Item 32", "Item 33", "Item 34", "Item 35", "Item 36", "Item 37", "Item 38", "Item 39", "Item 40", "Item 1", nullptr};
static const char *const SIZES[] = {"S", "M", "L", nullptr};
static const char *const TABS[] = {"Options", "About", "Table", nullptr};
// the tools of a scene's editor, which a selector of icons chooses between, as its bar does
static const char *const TOOLS[] = {"Move", "Turn", "Scale", nullptr};
// the icons for a tool's bar: a tool's mark, and a player's buttons
static const char *const BAR_ICONS[] = {"move", "turn", "scale", "rect", "shape", "play", "playNode", "pause", "step", "stop", "grid", "window", "axes", "target", "sparkle", "motion", "eyedropper"};
// the pictures of files and folders, which a files panel draws large in its grid
static const char *const FILE_ICONS[] = {"folder", "folderPackage", "file", "fileText", "fileCode", "fileData", "fileNode", "fileSound", "fileFont", "fileShader", "fileSettings"};
static const char *const FILE_ICON_IDS[] = {"icon:folder", "icon:folderPackage", "icon:file", "icon:fileText", "icon:fileCode", "icon:fileData", "icon:fileNode", "icon:fileSound", "icon:fileFont", "icon:fileShader", "icon:fileSettings"};
static const char *const BAR_ICON_IDS[] = {"icon:move", "icon:turn", "icon:scale", "icon:rect", "icon:shape", "icon:play", "icon:playNode", "icon:pause", "icon:step", "icon:stop", "icon:grid", "icon:window", "icon:axes", "icon:target", "icon:sparkle", "icon:motion", "icon:eyedropper"};
#define ITEM_COUNT 40
static const char *const TAGS[] = {"Lua", "C", "SDL", "Clay", "libffi", "stb"};
static const char *const TAG_IDS[] = {"tag:1", "tag:2", "tag:3", "tag:4", "tag:5", "tag:6"};
// the days of a plan, whose hours are wider than the panel
static const char *const DAYS[] = {"Mon", "Tue", "Wed", "Thu"};
// a curve's point's blend as Lua names it, nullptr for the curve's own
static const char *const BLENDS[] = {nullptr, "smooth", "linear", "steps"};

/// @brief The Table tab's columns and rows; the panel sorts the rows, and the table shows them in its order.
static const UiColumn COLUMNS[] = {{.id = "name", .title = "Fruit"}, {.id = "price", .title = "Price"}, {.id = "stock", .title = "In stock"}, {0}};

typedef struct FruitRow
{
    const char *name;
    f64 price;
    f64 stock;
    f64 ordered;
    const char *priceText;
    const char *stockText;
} FruitRow;

static const FruitRow FRUIT_ROWS[] = {{"Cherry", 4.5, 12, 20, "4.5", "12"}, {"Apple", 1.2, 40, 0, "1.2", "40"}, {"Banana", 0.8, 25, 10, "0.8", "25"}};

/// @brief The files in the About tab's tree's lib: a hundred, so the tree is long when it is open.
#define FILE_COUNT 100

/// @brief The nodes of the tree that show while lib is closed.
typedef enum TreeNodeName
{
    NODE_SRC,
    NODE_MAIN,
    NODE_LIB,
    NODE_README,
    NODE_COUNT,
} TreeNodeName;

static const char *const NODE_IDS[NODE_COUNT] = {"src", "main", "lib", "readme"};
static char FILE_IDS[FILE_COUNT][16];
static char FILE_LABELS[FILE_COUNT][24];

/// @brief The elements the test clicks, by id; their rectangles are saved, so the test finds them.
static const char *const IDS[] = {"stand", "title", "button", "twice", "tab", "sound", "dark", "volume", "size", "fruit", "item", "snack", "basket", "count", "ratio", "fade", "ramp", "item:2", "name", "password", "code", "note", "beside", "table", "tree", "tree:src", "tree:src:arrow",
                                  "tree:main", "tree:lib", "tree:f100", "tree:readme:star", "tree:readme:lock", "icon:eye", "icon:eyeClosed", "icon:lock", "icon:lockOpen", "lockButton", "icon:move", "icon:turn", "icon:scale", "icon:rect", "icon:shape", "icon:play", "icon:playNode", "icon:pause", "icon:step", "icon:stop", "icon:grid", "icon:window", "icon:axes", "icon:target", "icon:sparkle", "icon:motion", "icon:eyedropper", "icon:folder", "icon:folderPackage", "icon:file", "icon:fileText", "icon:fileCode", "icon:fileData", "icon:fileNode", "icon:fileSound", "icon:fileFont", "icon:fileShader", "icon:fileSettings", "icon:label", "icon:ring", "icon:dot", "tool", "table:header", "table:1", "table:2", "table:3", "table:title:name", "table:title:price", "graph", "about",
                                  "tint", "tint:code", "noTint", "noTint:code", "swatch", "swatchReset", "colors:heading", "find", "tag:1", "tag:2", "tag:6", "file", "file:browse", "list", "cut", "lines", "cutLines", "cutSpans",
                                  "countRow", "resetCount", "placeRow", "placeX", "placeY", "both", "bothSwitch", "bothPlaces", "bothSlide", "options", "notes", "notes:heading", "clear", "warn", "fix", "remarks", "remark", "remarkClear", "story", "picture", "tree:readme:name", "plan", "hour:1:1", "hour:1:12", "hour:4:1", "hour:4:12",
                                  "shortcut", "shortcut:question", "shortcut:use", "shortcut:cancel"};

static const char *const NOTE = "Tab gives the keys to the next control and Shift+Tab to the one before. Return or Space presses the control that has them, "
                                "Left and Right change a selector or a slider, and Escape takes the keys away. A field takes typing as soon as it has the keys. "
                                "In a field, Home and End move the cursor to its start and end, Shift with them selects, and Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste.";

/// @brief A panel's state: the value of each control, and the surface's scale at the last draw, for the rectangles.
typedef struct Controls
{
    ECSPanel panel;
    f32 scale;
    bool gpu; // the surface is a GPU one, as the setting ui.gpu puts ui's panels on the GPU
    i32 clicks;
    i32 doubled; // the double clicks on the clickable row
    i32 untaken; // the keys that reached the panel's own Event, which ui did not take
    bool sound;
    bool dark;
    f64 volume;
    f64 kept;              // the volume that the slider's drag ended on
    bool volumeDragging;   // whether a drag gave the volume's last change
    const char *cancelled; // the id of the control whose drag Escape ended last, or nullptr
    bool countDragging;    // whether a drag sideways gave the count's last change
    i32 size;              // the chosen size's number in SIZES, from 1
    i32 fruit;             // the chosen fruit's number in FRUITS, from 1
    i32 fruitChanges;      // the times the user chose another fruit in the dropdown
    i32 listChanges;       // the times a press chose another item of the list
    i32 item;              // the chosen item's number in ITEMS, from 1
    i32 snack;             // the chosen snack's number in SNACKS, from 1
    char basket[32];       // the basket's name, chosen in the dropdown's own menu
    char shortcut[32];     // a key after the core prefix
    f64 count;
    f64 ratio;  // a number shown with 2 digits after the point, or NAN for none
    f64 placeX; // two numbers that share a property
    f64 placeY;
    UiPoint fade[16]; // a curve's points, and their count
    i32 fadeCount;
    bool fadeDragging; // whether a drag gave the curve's last change
    UiStop ramp[8];    // a gradient's stops, their count, and the chosen one's number, from 1, 0 for none
    i32 rampCount;
    i32 rampChosen;
    UiStop rampKept[8]; // the stops that the last edit ended on, which Escape puts back
    i32 rampKeptCount;
    i32 tab;      // the chosen tab's number in TABS, from 1
    i32 tool;     // the chosen tool's number in TOOLS, from 1
    i32 selected; // the list's chosen item, from 1
    char name[64];
    char submitted[64]; // the name when Return was last pressed in its field
    char password[64];  // what the field that shows dots holds
    char code[16];      // what the disabled field holds, which nothing types in
    char remark[256];   // what the fields of several lines hold
    char story[256];
    char file[256];
    const char *node;             // the id of the tree's node chosen first, or nullptr
    bool nodesChosen[NODE_COUNT]; // whether each of the tree's nodes is chosen, and each of the files in its lib
    bool filesChosen[FILE_COUNT];
    const char *opened; // the tree's node last opened, with a double click or Return
    bool srcOpen;       // the tree's open nodes
    bool libOpen;
    bool starred;     // whether README.md's mark is on
    bool locked;      // whether README.md's padlock is locked
    const char *sort; // the id of the column the rows are sorted by
    bool ascending;
    i32 row; // the table's row chosen first, from 1, or 0 for none
    bool rowsChosen[COUNT(FRUIT_ROWS)];
    char link[96];     // the link last clicked in the About tab's text
    char tint[10];     // a colour, "#RRGGBB"
    bool colors;       // whether the Colour section is open
    bool cleared;      // whether the Notes section's Clear was clicked
    bool fixed;        // whether the warning's Fix was clicked
    i32 bar;           // the graph's bar under the pointer, from 1, or 0 for none
    char hour[16];     // the plan's hour last clicked, its day and its hour, such as "1:12"
    void *swatch;      // the tint's swatch, an image of draw
    char swatchOf[10]; // the tint the swatch is of
    struct
    {
        char node[16]; // the node dropped on the tree
        char where[8]; // where it landed: before, after or into
        char on[16];   // the node it landed on
    } dropped;
    char menuNode[16]; // the node a right click gave to the tree's onMenu
    char renaming[16]; // the node whose name is typed in its row, after its menu's Rename, or empty
    char renamed[16];  // the node that was renamed last, and its new name
    char newName[256];
    char picture[32]; // a file's name, what its field holds, and how often that was left as it was
    char typed[32];
    i32 left;
    char marked[8];  // what the menu's submenu Mark as marked the node as: done or draft
    ECSPopup finder; // the finder's popup while it is open, or nullptr
    char query[32];  // the finder's field
} Controls;

static SHUResult ControlsCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;

    Controls *state = calloc(1, sizeof(Controls));

    if (state == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *state = (Controls){.panel = panel, .scale = 1.0f, .dark = true, .volume = 0.5, .kept = 0.5, .size = 2, .fruit = 1, .item = 1, .snack = 1, .basket = "Small", .shortcut = "B", .tab = 1, .tool = 1, .count = 3, .ratio = 2.0 / 3.0, .placeX = 128.25, .placeY = -1234.567, .fade = {{0.0, 0.0}, {1.0, 1.0}}, .fadeCount = 2, .ramp = {{0.0, "#000000FF"}, {1.0, "#FFFFFFFF"}}, .rampCount = 2, .rampKept = {{0.0, "#000000FF"}, {1.0, "#FFFFFFFF"}}, .rampKeptCount = 2, .selected = 1, .node = "readme", .nodesChosen[NODE_README] = true, .sort = "name", .ascending = true, .tint = "#3366CC", .colors = true, .picture = "holiday.png", .typed = "holiday.png"};
    *retState = state;

    // the panel takes the tree's nodes and the finder's fruits that are dragged onto it, as data of the core's drag and drop
    const char *const drops[] = {"example.node", "example.fruit"};
    return ECSPanel_AcceptDrops(panel, drops, COUNT(drops));
}

// the panel's own Event gets only the events that ui did not take, such as a key while no element has the keys; it counts those keys
static void ControlsEvent(void *data, const ECSPanelEvent *event)
{
    Controls *state = data;

    if (event->type == ECSPanelEventType_KeyDown)
    {
        state->untaken++;
    }
}

// ui forgets the panel before its Destroy runs
static void ControlsDestroy(void *data)
{
    Controls *state = data;

    if (state->swatch != nullptr)
    {
        DRAW.FreeImage(state->swatch);
    }

    free(state);
}

/// @brief The tint's swatch: an image of two pixels side by side, which draw's NewImage makes in memory and UI_PICTURE shows as UI_IMAGE shows an
/// image file. ui only borrows the image: when the tint changes, the panel makes a new one and frees the old one; ui frees what it kept of the old
/// one, such as its texture on the GPU, after the show that no longer draws it.
static void *Swatch(Controls *state)
{
    if (state->swatch == nullptr || strcmp(state->swatchOf, state->tint) != 0)
    {
        // each pixel is ARGB: opaque, then the tint's red, green and blue
        u32 pixel = 0xFF000000U | (u32)strtoul(state->tint + 1, nullptr, 16);
        const u32 pixels[] = {pixel, pixel};
        const char *error = nullptr;
        void *made = DRAW.NewImage(2, 1, (SHUSlice){(void *)pixels, sizeof(pixels)}, &error);

        if (made != nullptr)
        {
            if (state->swatch != nullptr)
            {
                DRAW.FreeImage(state->swatch);
            }

            state->swatch = made;
            snprintf(state->swatchOf, sizeof(state->swatchOf), "%s", state->tint);
        }
    }

    return state->swatch;
}

/// @brief Whether a row comes before another in the order the panel sorts them: by its sort column, up or down.
static bool RowBefore(const Controls *controls, const FruitRow *row, const FruitRow *other)
{
    int order = strcmp(controls->sort, "name") == 0    ? strcmp(row->name, other->name)
                : strcmp(controls->sort, "price") == 0 ? (row->price > other->price) - (row->price < other->price)
                                                       : (row->stock > other->stock) - (row->stock < other->stock);
    return controls->ascending ? order < 0 : order > 0;
}

/// @brief The rows of the Table tab, in the order the panel sorts them.
static void SortRows(const Controls *controls, FruitRow *retRows)
{
    for (usz i = 0; i < COUNT(FRUIT_ROWS); i++)
    {
        usz position = i;

        while (position > 0 && RowBefore(controls, &FRUIT_ROWS[i], &retRows[position - 1]))
        {
            retRows[position] = retRows[position - 1];
            position--;
        }

        retRows[position] = FRUIT_ROWS[i];
    }
}

// a table lines its cells up below its columns' titles; a click on a title sorts by that column, and a second one reverses the order
static void DescribeTable(Controls *controls)
{
    const char *column = UI_SORTED("table");

    for (usz i = 0; column != nullptr && COLUMNS[i].id != nullptr; i++)
    {
        if (strcmp(column, COLUMNS[i].id) == 0)
        {
            controls->ascending = strcmp(COLUMNS[i].id, controls->sort) != 0 || !controls->ascending;
            controls->sort = COLUMNS[i].id;
            controls->row = 0;
            memset(controls->rowsChosen, 0, sizeof(controls->rowsChosen));
        }
    }

    FruitRow rows[COUNT(FRUIT_ROWS)];
    const char *cells[COUNT(FRUIT_ROWS) * 3];
    f64 supplies[COUNT(FRUIT_ROWS) * 2];
    SortRows(controls, rows);

    for (usz i = 0; i < COUNT(FRUIT_ROWS); i++)
    {
        cells[i * 3] = rows[i].name;
        cells[i * 3 + 1] = rows[i].priceText;
        cells[i * 3 + 2] = rows[i].stockText;
        supplies[i * 2] = rows[i].stock;
        supplies[i * 2 + 1] = rows[i].ordered;
    }

    // of UI_TABLE_MANY, several rows may be chosen, as of the tree: a press writes a bool for each row, and the number of the one chosen first
    UI_TABLE_MANY(&controls->row, controls->rowsChosen, COLUMNS, cells, COUNT(FRUIT_ROWS), .id = "table", .maxHeight = 90, .grow = UI_FIXED, .stretch = true, .border = "frame",
                  .onSort = true, .sort = controls->sort, .ascending = controls->ascending ? UI_TRUE : UI_FALSE);

    // a graph draws a bar for each row, as high as its share of the highest; a bar of several numbers, one for each of .colors, stacks them, here the
    // stock and what is ordered on top of it; a line marks a value across the bars, with its label at its right end; UI_HOVERED takes the number of
    // the bar under the pointer, which ui lights, and 0 once the pointer is over none
    UI_HOVERED("graph", &controls->bar);
    UI_GRAPH(supplies, COUNT(FRUIT_ROWS), .id = "graph", .height = 46, .colors = (const char *const[]){"#61AFEF", "#98C379", nullptr},
             .lines = (const UiGraphLine[]){{20.0, "#E06C75", "20"}, {}}, .onHover = true);

    // a section without a place for open is kept by ui, open at first, in the panel's saved state; an icon stands before its title, and
    // a child with .slot = "heading" at its heading's right. A notice is a line of a kind, info, done, warning or error, with its icon
    // and colour, and its block's elements at its right
    UI_SECTION(nullptr, "Notes", .id = "notes", .icon = "info")
    {
        controls->cleared = UI_BUTTON("Clear", .id = "clear", .slot = "heading") || controls->cleared;

        UI_NOTICE("warning", "The file is missing.", .id = "warn")
        {
            controls->fixed = UI_BUTTON("Fix", .id = "fix") || controls->fixed;
        }

        UI_NOTICE("done", "Saved.", .id = "saved")
        {
        }
    }

    // UI_KEY shows a key combination, which a click on it and a key press change, whatever the key runs, and writes it into its buffer. With .asks, for
    // a key that will run something of the panel's, one that runs something already is asked about first, in a line under the row; .scope is where the
    // key would work, here after the core prefix
    UI_PROPERTY("Key after the prefix")
    {
        UI_KEY(controls->shortcut, sizeof(controls->shortcut), .id = "shortcut", .grow = 1, .asks = UI_TRUE, .scope = "prefix");
    }
}

/// @brief The parent of a node of the tree, or nullptr for src and README.md, at the top; lib holds every file but main.c.
static const char *ParentOf(const char *id)
{
    if (strcmp(id, "main") == 0 || strcmp(id, "lib") == 0)
    {
        return "src";
    }

    return strcmp(id, "src") == 0 || strcmp(id, "readme") == 0 ? nullptr : "lib";
}

/// @brief Whether a node is the one with an id, or one of its parents.
static bool Holds(const char *node, const char *id)
{
    for (; id != nullptr; id = ParentOf(id))
    {
        if (strcmp(id, node) == 0)
        {
            return true;
        }
    }

    return false;
}

// a press on a node and a move of the pointer drag what onDrag gives, as data of the core's drag and drop: the node's id
static bool TreeDrag(void *user, const ECSValue *item, const char **retType, ECSValue *retValue)
{
    (void)user;
    *retType = "example.node";
    return ECSValue_SetString(retValue, ECSValue_GetString(item, "")) == SHUResult_Ok;
}

// while a node is dragged, the tree asks where it may land, with what onDrop would get: a node may not land on itself or inside itself, so false
// refuses it, and the tree marks nothing there; a file holds nothing, so a node dropped into one goes after it
static bool TreeDragOver(void *user, UiDrop *drop)
{
    (void)user;
    const char *id = ECSValue_GetString(drop->item, nullptr);

    if (id != nullptr && Holds(ECSValue_GetString(drop->value, ""), id))
    {
        return false;
    }

    if (drop->where == UI_INTO && strcmp(id, "src") != 0 && strcmp(id, "lib") != 0)
    {
        drop->where = UI_AFTER;
    }

    return true;
}

// a node dropped on the tree gives the node it landed on, and where: before it, into it, or after it, by where on its row
static void TreeDrop(void *user, const UiDrop *drop)
{
    Controls *controls = user;
    static const char *const WHERE[] = {"", "before", "after", "into"};
    snprintf(controls->dropped.node, sizeof(controls->dropped.node), "%s", ECSValue_GetString(drop->value, ""));
    snprintf(controls->dropped.where, sizeof(controls->dropped.where), "%s", WHERE[drop->where]);
    snprintf(controls->dropped.on, sizeof(controls->dropped.on), "%s", ECSValue_GetString(drop->item, ""));
}

static void TreeRename(void *user)
{
    Controls *controls = user;
    snprintf(controls->renaming, sizeof(controls->renaming), "%s", controls->menuNode);
    // the menu runs its entry outside the panel's own events, after which ui draws, so the panel asks for a draw
    ECSPanel_Redraw(controls->panel);
}

static void TreeMarkDone(void *user)
{
    Controls *controls = user;
    snprintf(controls->marked, sizeof(controls->marked), "done");
}

static void TreeMarkDraft(void *user)
{
    Controls *controls = user;
    snprintf(controls->marked, sizeof(controls->marked), "draft");
}

// a right click on a node chooses it, unless it is chosen, and gives its id, and the tree opens the core's menu about the node at the pointer;
// typing into the menu searches its entries and its submenus' (OpenECS DESIGN 6.8)
static void TreeMenu(void *user, const ECSValue *item, f64 x, f64 y)
{
    (void)x;
    (void)y;
    Controls *controls = user;
    snprintf(controls->menuNode, sizeof(controls->menuNode), "%s", ECSValue_GetString(item, ""));
    const ECSMenuEntry marks[] = {{.label = "Done", .Click = TreeMarkDone, .data = controls}, {.label = "Draft", .Click = TreeMarkDraft, .data = controls}};
    const ECSMenuEntry entries[] = {{.label = "Rename", .Click = TreeRename, .data = controls}, {.label = "Mark as", .entries = marks, .count = COUNT(marks)}};
    SHUResult result = ECSPanel_OpenMenu(controls->panel, entries, COUNT(entries));
    (void)ECS_Check(UI_PLUGIN.plugin, result == SHUResult_Ok, "The tree's menu does not open: %s", SHUResult_String(result));
}

// a basket named by the menu's search
static void NewBasket(void *user)
{
    Controls *controls = user;
    const char *name = ECSMenu_GetSearch();
    snprintf(controls->basket, sizeof(controls->basket), "%s", name != nullptr ? name : "");
    ECSPanel_Redraw(controls->panel);
}

static void SmallBasket(void *user)
{
    Controls *controls = user;
    snprintf(controls->basket, sizeof(controls->basket), "Small");
    ECSPanel_Redraw(controls->panel);
}

/// @brief Describes a day of the plan, from 1: its hours in a row, each a button.
static void DescribeDay(Controls *controls, i32 day)
{
    UI_ROW(.gap = 4)
    {
        UI_TEXT(DAYS[day - 1], .width = 40);

        for (i32 hour = 1; hour <= 12; hour++)
        {
            char label[16];
            char id[32];
            snprintf(label, sizeof(label), "%02d:00", hour + 7);
            snprintf(id, sizeof(id), "hour:%d:%d", day, hour);

            if (UI_BUTTON(label, .id = id))
            {
                snprintf(controls->hour, sizeof(controls->hour), "%d:%d", day, hour);
            }
        }
    }
}

/// @brief The label of a node of the tree, or the name that the user gave it.
static const char *NameOf(const Controls *controls, const char *id, const char *label)
{
    return strcmp(controls->renamed, id) == 0 ? controls->newName : label;
}

/// @brief How many bytes of a file's name are before its ending.
static i32 StemLength(const char *name)
{
    const char *ending = strrchr(name, '.');
    return (i32)(ending != nullptr ? (usz)(ending - name) : strlen(name));
}

// a tree shows its open nodes' children below them; the panel keeps which nodes are open, and which are chosen
static void DescribeTree(Controls *controls)
{
    // lib holds a hundred files, so its tree is long when it is open; the tree builds only the rows in view and near it
    UiTreeNode lib[FILE_COUNT + 1] = {0};

    for (usz i = 0; i < FILE_COUNT; i++)
    {
        if (FILE_IDS[i][0] == '\0')
        {
            snprintf(FILE_IDS[i], sizeof(FILE_IDS[i]), i == 0 ? "util" : "f%zu", i + 1);
            snprintf(FILE_LABELS[i], sizeof(FILE_LABELS[i]), i == 0 ? "util.c" : "file%zu.c", i + 1);
        }

        lib[i] = (UiTreeNode){.id = FILE_IDS[i], .label = FILE_LABELS[i], .chosen = &controls->filesChosen[i]};
    }

    bool *chosen = controls->nodesChosen;
    const UiTreeNode src[] = {{.id = "main", .label = NameOf(controls, "main", "main.c"), .chosen = &chosen[NODE_MAIN]}, {.id = "lib", .label = NameOf(controls, "lib", "lib"), .children = lib, .open = &controls->libOpen, .chosen = &chosen[NODE_LIB]}, {0}};
    // a node's marks are short labels at the end of its row, on or off; README.md has a star, and a padlock that shows locked or open,
    // which UI_TREE turns in the panel's bools
    const UiTreeMark marks[] = {{.id = "star", .label = "Star", .on = &controls->starred, .tooltip = "A click stars the file, or takes the star off"},
                                {.id = "lock", .spans = UI_LABEL({.icon = controls->locked ? "lock" : "lockOpen"}), .on = &controls->locked, .tooltip = "A click locks the file, or unlocks it"},
                                {0}};
    const UiTreeNode nodes[] = {{.id = "src", .label = NameOf(controls, "src", "src"), .children = src, .open = &controls->srcOpen, .chosen = &chosen[NODE_SRC]}, {.id = "readme", .label = NameOf(controls, "readme", "README.md"), .marks = marks, .chosen = &chosen[NODE_README]}, {0}};

    UI_COLUMN(.gap = 8)
    {
        // a text of spans mixes styles; UI_SPANS gives the link of a span that was clicked
        const UiSpan about[] = {{.text = "The controls of "}, {.text = "ui", .bold = true}, {.text = ", each changing the panel's state: "}, {.text = "ui's design", .link = "https://github.com/omerfuyar/OpenECS-std/blob/dev/docs/design/01-draw-and-ui.md#5-ui"}};
        const char *link = UI_SPANS(about, COUNT(about), .id = "about", .color = "textDim");

        if (link != nullptr)
        {
            snprintf(controls->link, sizeof(controls->link), "%s", link);
        }

        // icons are small pictures drawn from shapes, a line of text high, in a colour
        UI_ROW(.gap = 8)
        {
            UI_ICON("eye", .id = "icon:eye", .tooltip = "Shown");
            UI_ICON("eyeClosed", .id = "icon:eyeClosed", .tooltip = "Hidden");
            UI_ICON("lock", .id = "icon:lock", .color = "accent", .tooltip = "Locked");
            UI_ICON("lockOpen", .id = "icon:lockOpen", .tooltip = "Open");

            // a label is a text, or spans of words and pictures, wherever one shows: a button's, a tree's node and mark, a section's title
            if (UI_BUTTON("lockButton", .spans = UI_LABEL({.icon = controls->locked ? "lock" : "lockOpen"}, {.text = controls->locked ? " Unlock" : " Lock"})))
            {
                controls->locked = !controls->locked;
            }
        }

        // the icons of a tool's bar, and a selector of tools by their icons: .labels gives each choice a label of spans in place of its text,
        // so an icon alone makes a choice as narrow as the icon with padding beside it; .tooltips and .choiceKeys, one for each choice, name
        // each in the tooltip over it, and a choice whose text is nullptr shows .tooltip
        UI_ROW(.gap = 8)
        {
            for (usz i = 0; i < COUNT(BAR_ICONS); i++)
            {
                UI_ICON(BAR_ICONS[i], .id = BAR_ICON_IDS[i], .color = "#E5C07B");
            }

            UI_SELECTOR(&controls->tool, TOOLS, .id = "tool", .tooltip = "The tool", .tooltips = (const char *const[]){"Move", "Turn", nullptr},
                        .choiceKeys = (const char *const[]){"W", "E", "R"},
                        .labels = (const UiSpan *const[]){UI_LABEL({.icon = "move"}), UI_LABEL({.icon = "turn"}), UI_LABEL({.icon = "scale"})});
        }

        // files' and folders' pictures, drawn large with a width and a height; a label is written small inside one, as a file's ending on its page
        UI_ROW(.gap = 4, .wrap = true)
        {
            for (usz i = 0; i < COUNT(FILE_ICONS); i++)
            {
                UI_ICON(FILE_ICONS[i], .id = FILE_ICON_IDS[i], .color = "#E5C07B", .width = 32, .height = 32);
            }

            UI_ICON("file", .id = "icon:label", .label = "ZIP", .color = "#E5C07B", .width = 32, .height = 32);
            UI_ICON("button_c.ring", .id = "icon:ring", .color = "#E5C07B", .width = 32, .height = 32);
            UI_ICON("button_c.dot", .id = "icon:dot", .color = "#E5C07B", .width = 32, .height = 32);
        }

        // C functions in the props give what ui asks at once, such as where a dragged node may land, and get what the user did, with the props'
        // user, the panel's state. The node that .renaming names shows a field in place of its label, which gets the keys with the name selected.
        // Of UI_TREE_MANY, several nodes may be chosen, where UI_TREE chooses one: a press alone chooses a node, with Ctrl adds it or takes it out, and
        // with Shift chooses the shown nodes from the first chosen one to it
        UI_TREE_MANY(&controls->node, nodes, .id = "tree", .maxHeight = 110, .grow = UI_FIXED, .border = "frame", .user = controls, .onOpen = true,
                     .renaming = controls->renaming[0] != '\0' ? controls->renaming : nullptr, .onDrag = TreeDrag, .onDragOver = TreeDragOver, .onDrop = TreeDrop, .onMenu = TreeMenu);

        // a double click on a node, or Return, opens it (OpenECS-std DESIGN 5)
        const char *opened = UI_OPENED_NODE("tree", nodes);

        if (opened != nullptr)
        {
            controls->opened = opened;
        }

        // once the user is done with a name, UI_RENAMED gives it, empty when it was left as it was; the tree shows it at the next draw
        char name[256];

        if (UI_RENAMED("tree", name, sizeof(name)))
        {
            if (name[0] != '\0')
            {
                snprintf(controls->renamed, sizeof(controls->renamed), "%s", controls->renaming);
                snprintf(controls->newName, sizeof(controls->newName), "%s", name);
            }

            controls->renaming[0] = '\0';
            ECSPanel_Redraw(controls->panel);
        }

        // a row with wrap = true puts the children that do not fit the rest of a line on the next line, as a toolbar does in a narrow panel;
        // this one is in a narrow column, so its buttons take two lines
        UI_ROW(.gap = 8)
        {
            UI_COLUMN(.width = 160)
            {
                UI_ROW(.wrap = true, .gap = 4)
                {
                    for (usz i = 0; i < COUNT(TAGS); i++)
                    {
                        (void)UI_BUTTON(TAGS[i], .id = TAG_IDS[i]);
                    }
                }
            }

            // selectTo selects the start of a field's text once Tab or edit gives it the keys, here a file's name without its ending, which most
            // renames keep. With onCancel = true, every edit ends in UI_SUBMITTED or in UI_CANCELLED, which says that the user left the field without a
            // new text, with Escape or by going elsewhere
            UI_TEXT("Picture");
            UI_FIELD(controls->typed, sizeof(controls->typed), .id = "picture", .width = 160, .selectTo = StemLength(controls->typed), .onCancel = true);

            if (UI_SUBMITTED("picture"))
            {
                snprintf(controls->picture, sizeof(controls->picture), "%s", controls->typed);
            }
            else if (UI_CANCELLED("picture"))
            {
                snprintf(controls->typed, sizeof(controls->typed), "%s", controls->picture);
                controls->left++;
                ECSPanel_Redraw(controls->panel);
            }
        }

        // a text with maxLines wraps, and shows at most that many lines; the last one ends with an ellipsis when more follow, as a long
        // file's name does under its icon. Spans do the same
        UI_COLUMN(.width = 160)
        {
            UI_TEXT(NOTE, .id = "cut", .maxLines = 2);
            UI_TEXT("Lua\nLua", .id = "lines");
            UI_TEXT("Lua\nLua\nC", .id = "cutLines", .maxLines = 2);
            const UiSpan cutSpans[] = {{.text = "Lua\n"}, {.text = "Lua\nC"}};
            (void)UI_SPANS(cutSpans, COUNT(cutSpans), .id = "cutSpans", .maxLines = 2);
        }

        // a field with wrap holds several lines, which Shift+Return starts, as its tooltip says after its own text, and is as tall as they are;
        // with maxLines, it is at most that many lines tall, and scrolls while it is edited. What stands beside it is centred on its first line,
        // and the scroll element around it keeps the cursor in view
        UI_ROW(.gap = 8)
        {
            UI_SCROLL(.id = "remarks", .height = 72, .gap = 6)
            {
                UI_PROPERTY("Remark")
                {
                    if (UI_BUTTON("Clear", .id = "remarkClear", .slot = "end"))
                    {
                        controls->remark[0] = '\0';
                    }

                    UI_FIELD(controls->remark, sizeof(controls->remark), .id = "remark", .maxLines = 3, .placeholder = "A few lines", .tooltip = "What to remember");
                }

                UI_PROPERTY("Story")
                {
                    UI_FIELD(controls->story, sizeof(controls->story), .id = "story", .wrap = true);
                }
            }

            // with horizontal = true, a scroll element scrolls sideways too, so its rows are as wide as they need: Shift and the wheel, a sideways
            // swipe or the bar at its bottom shows the hours that do not fit
            UI_SCROLL(.id = "plan", .horizontal = true, .width = 320, .height = 72, .grow = UI_FIXED, .gap = 4)
            {
                for (i32 day = 1; day <= (i32)COUNT(DAYS); day++)
                {
                    DescribeDay(controls, day);
                }
            }

            // with .vertical, a slider stands, as a mixer's fader; .level points to a number that it shows beside it and the user does not set,
            // here half of the volume, and a double click gives the slider its .reset
            f64 level = controls->volume / 2.0;
            UI_SLIDER(&controls->volume, .id = "stand", .vertical = UI_TRUE, .height = 72, .step = 0.1, .level = &level, .reset = 0.5);

            if (UI_SUBMITTED("stand"))
            {
                controls->kept = controls->volume;
                ECSPanel_Redraw(controls->panel);
            }
        }
    }
}

/// @brief Whether a text holds another, ignoring case.
static bool HoldsText(const char *text, const char *part)
{
    for (; *text != '\0'; text++)
    {
        usz i = 0;

        while (part[i] != '\0' && tolower((unsigned char)text[i]) == tolower((unsigned char)part[i]))
        {
            i++;
        }

        if (part[i] == '\0')
        {
            return true;
        }
    }

    return part[0] == '\0';
}

/// @brief Writes the numbers in FRUITS, from 1, of the fruits whose names hold a text, ignoring case, and gives how many there are.
static usz Matching(const char *query, i32 *retFound)
{
    usz count = 0;

    for (i32 i = 0; FRUITS[i] != nullptr; i++)
    {
        if (HoldsText(FRUITS[i], query))
        {
            retFound[count++] = i + 1;
        }
    }

    return count;
}

static void FinderChoose(Controls *controls, i32 fruit)
{
    controls->fruit = fruit;
    ECSPopup_Close(&controls->finder);
    ECSPanel_Redraw(controls->panel);
}

// a press on a fruit of the finder and a move of the pointer drag the fruit out of the popup, as a panel's list drags its items
static bool FinderDrag(void *user, const ECSValue *item, const char **retType, ECSValue *retValue)
{
    Controls *controls = user;
    i32 found[COUNT(FRUITS)];
    usz count = Matching(controls->query, found);
    i32 index = (i32)ECSValue_GetNumber(item, 0.0);

    if (index < 1 || (usz)index > count)
    {
        return false;
    }

    *retType = "example.fruit";
    ECSValue_SetNumber(retValue, found[index - 1]);
    return true;
}

// a fruit dragged from the finder and dropped on the Fruit dropdown chooses it
static void FruitDrop(void *user, const UiDrop *drop)
{
    Controls *controls = user;
    controls->fruit = (i32)ECSValue_GetNumber(drop->value, controls->fruit);
}

// the finder's elements, which ui shows in its popup as it does a panel's: a field and the fruits that hold its text; Return chooses the first
// fruit, and a click on a row chooses it
static void FinderView(void *user, ECSSurface *surface)
{
    (void)surface;
    Controls *controls = user;
    i32 found[COUNT(FRUITS)];
    i32 chosen = 0;

    // a container's macro closes it at the end of its block, so the view chooses after the blocks, never by leaving one
    // ui gives the popup its background and frame, so its elements need only room around them
    UI_COLUMN(.padding = 8, .gap = 4, .grow = 1)
    {
        // UI_FIELD writes what was typed since the last draw into the buffer, and gives whether it changed; UI_SUBMITTED whether Return was pressed in it
        UI_FIELD(controls->query, sizeof(controls->query), .id = "query", .placeholder = "A fruit");
        usz count = Matching(controls->query, found);

        if (UI_SUBMITTED("query") && count > 0)
        {
            chosen = found[0];
        }

        // each row shows a tooltip, as an element of a panel does; the list's .onClick = true makes its rows clicked, which UI_CLICKED_ITEM
        // gives, and its onDrag drags a fruit out of the popup, onto the Fruit dropdown;
        // a list scrolls, so it grows into the popup's room
        // the list chooses nothing, so it gets nullptr for its chosen item: a click on a row chooses the fruit, and closes the popup
        i32 clicked = UI_CLICKED_ITEM("matches");

        if (clicked >= 1 && (usz)clicked <= count)
        {
            chosen = found[clicked - 1];
        }

        UI_LIST(nullptr, .id = "matches", .grow = 1, .onClick = true, .user = controls, .onDrag = FinderDrag)
        {
            for (usz i = 0; i < count; i++)
            {
                static const char *const MATCH_IDS[] = {"match:1", "match:2", "match:3"};

                UI_ROW(.id = MATCH_IDS[i], .tooltip = "Drag it onto Fruit to choose it")
                {
                    UI_TEXT(FRUITS[found[i] - 1]);
                }
            }
        }
    }

    // a popup closes after its draw, so it may close in one
    if (chosen > 0)
    {
        FinderChoose(controls, chosen);
    }
}

static void FinderClosed(void *user)
{
    Controls *controls = user;
    controls->finder = nullptr;
}

// opens the finder below the Find button, with Ui_OpenPopup, as Lua's ui.popup does; its field has the keys at once
static void OpenFinder(Controls *controls)
{
    const ECSValue *rect = UI_PLUGIN.functions.rect(controls->panel, "find");
    f32 scale = controls->scale;
    controls->query[0] = '\0';
    const UiPopupDesc desc = {
        .anchorX = (f32)ECSValue_GetNumber(ECSValue_GetTableField(rect, "x"), 0.0) * scale,
        .anchorY = (f32)ECSValue_GetNumber(ECSValue_GetTableField(rect, "y"), 0.0) * scale,
        .anchorHeight = (f32)ECSValue_GetNumber(ECSValue_GetTableField(rect, "height"), 0.0) * scale,
        .width = 160,
        .height = 120,
        .View = FinderView,
        .Closed = FinderClosed,
        .edit = "query",
        // its look: the colour selected behind its elements, and no line around it, in place of ui's overlay and frame
        .background = "selected",
        .border = "",
        .user = controls,
    };

    if (Ui_OpenPopup(&UI_PLUGIN, controls->panel, &desc, &controls->finder) != SHUResult_Ok)
    {
        controls->finder = nullptr;
    }
}

static void DescribeOptions(Controls *controls)
{
    // a section with .fold = UI_FALSE is a box whose heading does not fold
    UI_SECTION(nullptr, "Options", .id = "options", .fold = UI_FALSE)
    {
        UI_ROW(.gap = 16)
        {
            UI_TOGGLE(&controls->sound, .id = "sound", .label = "Sound");
            UI_TOGGLE(&controls->dark, .id = "dark", .label = "Dark", .look = "switch");
        }

        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Volume");
            // UI_SLIDER_DRAG also writes whether a drag gave the change, as a tool shows a dragged value at once
            bool dragging = false;

            if (UI_SLIDER_DRAG(&controls->volume, &dragging, .id = "volume", .step = 0.1, .grow = 1, .onCancel = true))
            {
                controls->volumeDragging = dragging;
            }

            // with .onCancel, UI_CANCELLED tells that Escape ended a drag, and the plugin puts the old value back
            if (UI_CANCELLED("volume"))
            {
                controls->volume = controls->kept;
                controls->cancelled = "volume";
                ECSPanel_Redraw(controls->panel);
            }

            // UI_SUBMITTED tells when a drag of the slider ended, as a tool keeps one change for it
            if (UI_SUBMITTED("volume"))
            {
                controls->kept = controls->volume;
            }
        }

        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Size");
            UI_SELECTOR(&controls->size, SIZES, .id = "size");
        }

        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Fruit");
            // a fruit dragged from the finder and dropped on the dropdown chooses it
            // UI_DROPDOWN gives whether the user chose another fruit, so choosing the chosen one again counts nothing
            if (UI_DROPDOWN(&controls->fruit, FRUITS, .id = "fruit", .user = controls, .onDrop = FruitDrop))
            {
                controls->fruitChanges++;
            }

            // Ui_OpenPopup opens a popup of ui's elements, which a function describes with the macros, as a panel's View does
            if (UI_BUTTON("Find", .id = "find"))
            {
                OpenFinder(controls);
            }
        }

        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Item");
            UI_DROPDOWN(&controls->item, ITEMS, .id = "item");
            UI_DROPDOWN(&controls->snack, SNACKS, .id = "snack", .folders = "/");

            // a dropdown with onOpen opens a menu of the plugin's own below it, here one whose first entry makes a basket named by the menu's
            // search; it shows the chosen one's text
            const char *const basket[] = {controls->basket, nullptr};
            i32 shown = 1;
            f32 menuX = 0.0f, menuY = 0.0f;
            UI_DROPDOWN(&shown, basket, .id = "basket", .onOpen = true);

            if (UI_OPENED_DROPDOWN("basket", &menuX, &menuY))
            {
                const ECSMenuEntry entries[] = {{.label = "New basket", .named = true, .Click = NewBasket, .data = controls},
                                                {.label = "Small", .Click = SmallBasket, .data = controls, .checked = strcmp(controls->basket, "Small") == 0}};
                SHUResult result = ECSPanel_OpenMenuAt(controls->panel, entries, COUNT(entries), menuX, menuY);
                (void)ECS_Check(UI_PLUGIN.plugin, result == SHUResult_Ok, "The basket's menu does not open: %s", SHUResult_String(result));
            }
        }

        // a property is a label and its controls, at the row's right edge; the label takes two fifths of the row, so every property's controls start at one place.
        // A number field takes a number from min to max: Return gives what is typed, and Up and Down change it by step; it shows at most
        // 3 digits after the point, and .unit shows dimmed beside it; .note is a dimmed line under the row, such as
        // a description that must be read, not only hovered
        UI_PROPERTY("Count", .id = "countRow", .tooltip = "How many, from 0 to 10", .note = "Up and Down change it by one")
        {
            bool dragging = false;

            if (UI_NUMBER_DRAG(&controls->count, &dragging, .id = "count", .min = 0, .max = 10, .step = 1, .unit = "px"))
            {
                controls->countDragging = dragging;
            }

            // .digits shows at most 2 digits after the point while the number is not typed in
            // .valid = UI_FALSE marks a number as wrong, here one below 0, and keeps Return from giving it, as it does a field's text
            // the props were read before the number changed, so the panel draws again to mark it
            if (UI_NUMBER(&controls->ratio, .id = "ratio", .digits = 2, .width = 90, .optional = UI_TRUE, .placeholder = "none", .valid = controls->ratio < 0.0 ? UI_FALSE : UI_TRUE))
            {
                ECSPanel_Redraw(controls->panel);
            }

            // a child with .slot = "end" stands after the others, such as a button that resets the value
            if (UI_BUTTON("resetCount", .spans = UI_LABEL({.icon = "reset"}), .slot = "end", .tooltip = "Reset"))
            {
                controls->count = 3;
            }
        }

        // two numbers share the controls' part. In a narrow panel their digits after the point go first, and the tooltip then shows the whole
        // number; where four digits of each have no room beside each other, the second goes on to a line of its own
        UI_PROPERTY("Place", .id = "placeRow")
        {
            UI_NUMBER(&controls->placeX, .id = "placeX");
            UI_NUMBER(&controls->placeY, .id = "placeY");
        }

        // one control of several things, as of the things that are chosen: here of Sound and Dark, and of the two numbers above. While one of the
        // two is on, .mixed shows a dash, or the switch's knob in the middle, and a click then turns both on; and while the two numbers differ,
        // NAN gives an empty field and a slider without a knob, until the user types or presses one number for both
        UI_PROPERTY("Both")
        {
            bool both = controls->sound && controls->dark;
            const UiFlag mixed = controls->sound != controls->dark ? UI_TRUE : UI_FALSE;
            f64 place = controls->placeX == controls->placeY ? controls->placeX : NAN;
            bool changed = UI_TOGGLE(&both, .id = "both", .mixed = mixed);
            changed = UI_TOGGLE(&both, .id = "bothSwitch", .look = "switch", .mixed = mixed) || changed;
            UI_NUMBER(&place, .id = "bothPlaces", .min = -200, .max = 1e9, .onCancel = true);
            UI_SLIDER(&place, .id = "bothSlide", .min = -200, .max = 200, .step = 1);

            // the controls above were described before the change came, so the panel draws again to show it
            if (changed)
            {
                controls->sound = both;
                controls->dark = both;
                ECSPanel_Redraw(controls->panel);
            }

            if (UI_CANCELLED("bothPlaces"))
            {
                controls->cancelled = "bothPlaces";
            }

            // Escape during the drag of a slider that had no value gives NAN back
            if ((UI_SUBMITTED("bothPlaces") || UI_SUBMITTED("bothSlide")) && !isnan(place))
            {
                controls->placeX = place;
                controls->placeY = place;
                ECSPanel_Redraw(controls->panel);
            }
        }

        // a curve through points, as many as the array holds: a press on the empty part adds a point and drags it, a double click takes one
        // away, the chosen point's handle sets its slope, and a right click on a point opens a menu of its blend and its slope; UI_CURVE_DRAG
        // writes the points, with their blends and slopes, and whether a drag gave them; lines divide its field into 7 columns across and 2 rows up
        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Fade");
            bool dragging = false;

            if (UI_CURVE_DRAG(controls->fade, &controls->fadeCount, (i32)COUNT(controls->fade), &dragging, .id = "fade", .height = 48, .grow = 1, .smooth = UI_TRUE, .columns = 7, .rows = 2))
            {
                controls->fadeDragging = dragging;
            }
        }

        // a colour ramp, as many stops as the array holds: a press on the bar adds a stop and drags it, a press on a marker chooses it, and a
        // marker dragged off below, or Delete, takes it away; UI_GRADIENT writes the stops and the chosen one's number
        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Ramp");
            UI_GRADIENT(controls->ramp, &controls->rampCount, (i32)COUNT(controls->ramp), &controls->rampChosen, .id = "ramp", .grow = 1, .onCancel = true);

            if (UI_SUBMITTED("ramp"))
            {
                memcpy(controls->rampKept, controls->ramp, sizeof(controls->ramp));
                controls->rampKeptCount = controls->rampCount;
            }

            if (UI_CANCELLED("ramp"))
            {
                memcpy(controls->ramp, controls->rampKept, sizeof(controls->ramp));
                controls->rampCount = controls->rampKeptCount;
                controls->cancelled = "ramp";
                ECSPanel_Redraw(controls->panel);
            }
        }

        // a section's heading shows and hides what is below it, at a click, which UI_SECTION writes into the bool, as UI_TOGGLE does
        // a colour element is a swatch, which a click opens in a picker, and a field of its code; UI_COLOR writes the colour a press in
        // the picker ends on, or a typed code. The heading is a label, which holds pictures a line high beside its words: here the tint's
        // swatch, an image of draw as UI_PICTURE takes, so a closed section shows the tint too
        UI_SECTION(&controls->colors, "Colour", .id = "colors", .spans = UI_LABEL({.text = "Colour "}, {.picture = controls->swatch}))
        {
            UI_ROW(.style = &LABELED)
            {
                UI_TEXT("Tint");
                // the swatch at the top was described before the new colour came, so the panel draws again to show it
                if (UI_COLOR(controls->tint, sizeof(controls->tint), .id = "tint"))
                {
                    ECSPanel_Redraw(controls->panel);
                }
            }

            // an empty text is an empty swatch, as values that differ show; in a property, the swatch fills the controls' part, as a field does
            UI_PROPERTY("None")
            {
                char none[10] = "";
                UI_COLOR(none, sizeof(none), .id = "noTint", .tooltip = "No colour");
            }
        }
    }
}

// each draw describes every element, which ui shows; a macro that takes a pointer writes into it what the user changed since the last draw
static void ControlsView(void *data, ECSSurface *surface)
{
    Controls *state = data;
    state->scale = surface->scale;
    state->gpu = surface->type == ECSSurfaceType_Gpu;
    char clicked[64];
    snprintf(clicked, sizeof(clicked), "Clicked %d times", state->clicks);

    UI_COLUMN(.style = &UI_PLUGIN.styles.view)
    {
        // an image of draw, made in memory, fits its width and height keeping its shape, as an image file does: two pixels by one fill the width
        UI_ROW(.gap = 8, .align = "center")
        {
            // a title is larger than the text, and a note smaller, by the textScale of ui's styles, so both keep their size beside the text when
            // the user changes ecs.fontSize
            UI_TEXT(clicked, .id = "title", .style = &UI_PLUGIN.styles.title);

            // a clickable row is a control: near the panel's top edge, ui tells the core where it is, so the core's grip does not cover it; cursor
            // gives the pointer another shape over it, here the hand
            UI_ROW(.id = "swatchReset", .cursor = "pointer", .onClick = true, .tooltip = "The tint; a click gives back the first")
            {
                if (Swatch(state) != nullptr)
                {
                    UI_PICTURE(state->swatch, .id = "swatch", .width = 24, .height = 24);
                }
            }
        }

        if (UI_CLICKED("swatchReset"))
        {
            snprintf(state->tint, sizeof(state->tint), "%s", "#3366CC");
            ECSPanel_Redraw(state->panel);
        }

        // UI_BUTTON gives whether the button was clicked since the last draw; a tooltip shows when the pointer rests on its element
        if (UI_BUTTON("Click me", .id = "button", .tooltip = "Counts the clicks in the panel's title"))
        {
            char title[64];
            snprintf(title, sizeof(title), "Controls in C (%d)", ++state->clicks);
            ECSPanel_SetTitle(state->panel, title);
        }

        // UI_CLICKS gives how many quick presses in a row made a clickable row's click, as the system counts them: 2 for a double click
        if (UI_CLICKS("twice") >= 2)
        {
            state->doubled++;
        }

        char doubled[64];
        snprintf(doubled, sizeof(doubled), "Double-clicked %d times", state->doubled);

        UI_ROW(.id = "twice", .onClick = true, .tooltip = "Counts double clicks")
        {
            UI_TEXT(doubled);
        }

        UI_SEPARATOR();

        // tabs choose what shows below them; the panel keeps the chosen one and describes only its elements
        UI_TABS(&state->tab, TABS, .id = "tab");

        if (strcmp(TABS[state->tab - 1], "Table") == 0)
        {
            DescribeTable(state);
        }
        else if (strcmp(TABS[state->tab - 1], "About") == 0)
        {
            DescribeTree(state);
        }
        else
        {
            DescribeOptions(state);
        }

        // a long list describes only the items in view and near it, which ui's range gives; the list gets count, its number of items, and first
        i32 first = 0;
        i32 last = 0;
        // the list has .anchor = "start", so it keeps the item at the top of its view in place as items come before it
        UI_PLUGIN.functions.range(state->panel, "list", ITEM_COUNT, &first, &last);

        UI_LIST(&state->selected, .id = "list", .anchor = "start", .count = ITEM_COUNT, .first = first, .height = 90, .grow = UI_FIXED, .border = "frame")
        {
            for (i32 i = first; i <= last; i++)
            {
                char id[16];
                char text[16];
                snprintf(id, sizeof(id), "item:%d", (int)i);
                snprintf(text, sizeof(text), "Item %d", (int)i);
                UI_TEXT(text, .id = id);
            }
        }

        // UI_LIST opens a block, so UI_CHANGED says after it whether a press chose another item, as every macro that writes a value gives it
        if (UI_CHANGED("list"))
        {
            state->listChanges++;
        }

        // a path is a field with a button that opens the system's file dialog; UI_PATH writes the typed or chosen path into its buffer
        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("File");
            UI_PATH(state->file, sizeof(state->file), .id = "file", .grow = 1, .pattern = "lua");
        }

        // a field keeps what is typed while it has the keys; Left, Right, Home and End move its cursor, Shift with them selects, and Ctrl+C, Ctrl+X and Ctrl+V copy, cut and paste
        UI_ROW(.style = &LABELED)
        {
            UI_TEXT("Name");
            UI_FIELD(state->name, sizeof(state->name), .id = "name", .grow = 1, .placeholder = "Your name");

            // UI_SUBMITTED says whether Return was pressed in the field, which UI_FIELD described before
            if (UI_SUBMITTED("name"))
            {
                snprintf(state->submitted, sizeof(state->submitted), "%s", state->name);
            }

            // a field with .secret = true shows a dot for each character, and Ctrl+C and Ctrl+X copy nothing from it
            UI_TEXT("Password");
            UI_FIELD(state->password, sizeof(state->password), .id = "password", .grow = 1, .secret = true);

            // a disabled element is dimmed, and takes neither the pointer nor the keys, nor a stop of Tab
            UI_TEXT("Code");
            UI_FIELD(state->code, sizeof(state->code), .id = "code", .width = 60, .disabled = true);
        }

        // text with wrap = true breaks into lines at the width of its column
        UI_TEXT(NOTE, .id = "note", .style = &UI_PLUGIN.styles.note, .wrap = true);

        // in a row, wrapped text and columns share what the other children leave, and a growing column's text breaks at the width it grows to
        UI_ROW(.gap = 8)
        {
            UI_TEXT("Keys", .wrap = true);

            UI_COLUMN(.grow = 1)
            {
                UI_TEXT(NOTE, .id = "beside", .style = &UI_PLUGIN.styles.note, .wrap = true);
            }
        }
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

/// @brief Sets a field of a table to a text; nullptr leaves it nil.
static SHUResult SetString(ECSValue *table, const char *name, const char *text)
{
    ECSValue *field = nullptr;

    if (text == nullptr)
    {
        return SHUResult_Ok;
    }

    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    return ECSValue_SetString(field, text);
}

/// @brief Sets a field of a table to a bool.
static SHUResult SetBool(ECSValue *table, const char *name, bool value)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetBool(field, value);
    return SHUResult_Ok;
}

/// @brief Saves the rectangles of the elements the test clicks, in the panel's surface pixels; ui.rect gives nothing for an element that is not
/// shown, such as one on another tab.
static SHUResult SaveRects(const Controls *controls, ECSValue *retRects)
{
    static const char *const NAMES[] = {"x", "y", "width", "height"};
    ECSValue_SetTable(retRects);

    for (usz i = 0; i < COUNT(IDS); i++)
    {
        const ECSValue *rect = UI_PLUGIN.functions.rect(controls->panel, IDS[i]);
        ECSValue *saved = nullptr;

        if (ECSValue_GetType(rect) != ECSValueType_Table)
        {
            continue;
        }

        SHU_ReturnResult(ECSValue_SetTableField(retRects, IDS[i], &saved));
        ECSValue_SetTable(saved);

        for (usz j = 0; j < COUNT(NAMES); j++)
        {
            SHU_ReturnResult(SetNumber(saved, NAMES[j], ECSValue_GetNumber(ECSValue_GetTableField(rect, NAMES[j]), 0.0) * controls->scale));
        }
    }

    return SHUResult_Ok;
}

/// @brief Saves how large ui draws its texts, which a panel that draws text itself asks for.
static SHUResult SaveTextSizes(ECSValue *retSizes)
{
    ECSValue_SetTable(retSizes);
    SHU_ReturnResult(SetNumber(retSizes, "text", UI_PLUGIN.functions.textSize(1.0)));
    SHU_ReturnResult(SetNumber(retSizes, "title", UI_PLUGIN.functions.textSize(UI_PLUGIN.styles.title.textScale)));
    return SetNumber(retSizes, "note", UI_PLUGIN.functions.textSize(UI_PLUGIN.styles.note.textScale));
}

/// @brief Saves the ids of the tree's chosen nodes, and the numbers of the table's chosen rows, as lists.
static SHUResult SaveChosen(const Controls *controls, ECSValue *retTestState)
{
    ECSValue *nodes = nullptr;
    ECSValue *rows = nullptr;
    ECSValue *item = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "nodes", &nodes));
    ECSValue_SetTable(nodes);

    for (usz i = 0; i < NODE_COUNT + FILE_COUNT; i++)
    {
        if (i < NODE_COUNT ? controls->nodesChosen[i] : controls->filesChosen[i - NODE_COUNT])
        {
            SHU_ReturnResult(ECSValue_AddListItem(nodes, &item));
            SHU_ReturnResult(ECSValue_SetString(item, i < NODE_COUNT ? NODE_IDS[i] : FILE_IDS[i - NODE_COUNT]));
        }
    }

    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rows", &rows));
    ECSValue_SetTable(rows);

    for (usz i = 0; i < COUNT(controls->rowsChosen); i++)
    {
        if (controls->rowsChosen[i])
        {
            SHU_ReturnResult(ECSValue_AddListItem(rows, &item));
            ECSValue_SetNumber(item, (f64)(i + 1));
        }
    }

    return SHUResult_Ok;
}

// the values and the rectangles are saved, so the test can read them
/// @brief What a test reads of the panel; the panel reads nothing back when it opens again, so it saves nothing, and the session keeps none of
/// this (OpenECS DESIGN 4.1).
static SHUResult ControlsTestState(void *data, ECSValue *retTestState)
{
    Controls *state = data;
    ECSValue_SetTable(retTestState);
    SHU_ReturnResult(SetString(retTestState, "surface", state->gpu ? "gpu" : "pixels"));
    ECSValue *sizes = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "textSizes", &sizes));
    SHU_ReturnResult(SaveTextSizes(sizes));

    // the pointer's shape that ui gave the panel, two arrows across over the number, and the hand over the swatch (OpenECS DESIGN 4)
    const char *shapes[ECSCursor_Count] = {[ECSCursor_Default] = "default", [ECSCursor_Pointer] = "pointer", [ECSCursor_ResizeX] = "resizeX"};
    SHU_ReturnResult(SetString(retTestState, "cursor", shapes[ECSPanel_GetCursor(state->panel)]));
    SHU_ReturnResult(SetNumber(retTestState, "clicks", state->clicks));
    SHU_ReturnResult(SetNumber(retTestState, "doubled", state->doubled));
    SHU_ReturnResult(SetNumber(retTestState, "untaken", state->untaken));
    SHU_ReturnResult(SetBool(retTestState, "sound", state->sound));
    SHU_ReturnResult(SetBool(retTestState, "dark", state->dark));
    SHU_ReturnResult(SetString(retTestState, "cancelled", state->cancelled));
    SHU_ReturnResult(SetNumber(retTestState, "volume", state->volume));
    SHU_ReturnResult(SetNumber(retTestState, "kept", state->kept));
    SHU_ReturnResult(SetBool(retTestState, "volumeDragging", state->volumeDragging));
    SHU_ReturnResult(SetBool(retTestState, "countDragging", state->countDragging));
    SHU_ReturnResult(SetString(retTestState, "size", SIZES[state->size - 1]));
    SHU_ReturnResult(SetString(retTestState, "fruit", FRUITS[state->fruit - 1]));
    SHU_ReturnResult(SetNumber(retTestState, "fruitChanges", state->fruitChanges));
    SHU_ReturnResult(SetNumber(retTestState, "listChanges", state->listChanges));
    SHU_ReturnResult(SetString(retTestState, "submitted", state->submitted[0] != '\0' ? state->submitted : nullptr));
    SHU_ReturnResult(SetString(retTestState, "finding", state->finder != nullptr ? state->query : nullptr));

    // the second row of the finder, in its popup's pixels
    const ECSValue *second = state->finder != nullptr ? UI_PLUGIN.functions.popupRect(state->finder, "match:2") : nullptr;

    if (ECSValue_GetType(second) == ECSValueType_Table)
    {
        static const char *const NAMES[] = {"x", "y", "width", "height"};
        ECSValue *saved = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "secondMatch", &saved));
        ECSValue_SetTable(saved);

        for (usz j = 0; j < COUNT(NAMES); j++)
        {
            SHU_ReturnResult(SetNumber(saved, NAMES[j], ECSValue_GetNumber(ECSValue_GetTableField(second, NAMES[j]), 0.0) * state->scale));
        }
    }
    SHU_ReturnResult(SetString(retTestState, "item", ITEMS[state->item - 1]));
    SHU_ReturnResult(SetNumber(retTestState, "itemNumber", state->item));
    SHU_ReturnResult(SetString(retTestState, "snack", SNACKS[state->snack - 1]));
    SHU_ReturnResult(SetString(retTestState, "basket", state->basket));
    SHU_ReturnResult(SetNumber(retTestState, "count", state->count));
    SHU_ReturnResult(SetNumber(retTestState, "ratio", state->ratio));
    SHU_ReturnResult(SetNumber(retTestState, "placeX", state->placeX));
    SHU_ReturnResult(SetNumber(retTestState, "placeY", state->placeY));
    SHU_ReturnResult(SetBool(retTestState, "fadeDragging", state->fadeDragging));

    // the curve's points, as the Lua plugin saves them: a list of { x = , y = , blend = , slope = }
    ECSValue *fade = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "fade", &fade));
    ECSValue_SetTable(fade);

    for (i32 i = 0; i < state->fadeCount; i++)
    {
        ECSValue *point = nullptr;
        SHU_ReturnResult(ECSValue_AddListItem(fade, &point));
        ECSValue_SetTable(point);
        SHU_ReturnResult(SetNumber(point, "x", state->fade[i].x));
        SHU_ReturnResult(SetNumber(point, "y", state->fade[i].y));
        SHU_ReturnResult(SetString(point, "blend", BLENDS[state->fade[i].blend]));

        if (state->fade[i].sloped)
        {
            SHU_ReturnResult(SetNumber(point, "slope", state->fade[i].slope));
        }
    }

    // the gradient's stops, as the Lua plugin saves them: a list of { position = , color = }
    ECSValue *ramp = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "ramp", &ramp));
    ECSValue_SetTable(ramp);

    for (i32 i = 0; i < state->rampCount; i++)
    {
        ECSValue *stop = nullptr;
        SHU_ReturnResult(ECSValue_AddListItem(ramp, &stop));
        ECSValue_SetTable(stop);
        SHU_ReturnResult(SetNumber(stop, "position", state->ramp[i].position));
        SHU_ReturnResult(SetString(stop, "color", state->ramp[i].color));
    }

    SHU_ReturnResult(SetNumber(retTestState, "rampChosen", state->rampChosen));
    SHU_ReturnResult(SetString(retTestState, "tab", TABS[state->tab - 1]));
    SHU_ReturnResult(SetString(retTestState, "tool", TOOLS[state->tool - 1]));
    SHU_ReturnResult(SetString(retTestState, "tip", ECSValue_GetString(UI_PLUGIN.functions.tooltip(state->panel), nullptr)));
    SHU_ReturnResult(SetNumber(retTestState, "selected", state->selected));
    SHU_ReturnResult(SetString(retTestState, "name", state->name));
    SHU_ReturnResult(SetString(retTestState, "password", state->password));
    SHU_ReturnResult(SetString(retTestState, "code", state->code));
    SHU_ReturnResult(SetString(retTestState, "remark", state->remark));
    SHU_ReturnResult(SetString(retTestState, "story", state->story));
    SHU_ReturnResult(SetString(retTestState, "file", state->file));
    SHU_ReturnResult(SetString(retTestState, "link", state->link[0] != '\0' ? state->link : nullptr));
    SHU_ReturnResult(SetString(retTestState, "tint", state->tint));
    SHU_ReturnResult(SetBool(retTestState, "colors", state->colors));
    SHU_ReturnResult(SetBool(retTestState, "cleared", state->cleared));
    SHU_ReturnResult(SetBool(retTestState, "fixed", state->fixed));
    SHU_ReturnResult(SetNumber(retTestState, "bar", state->bar));
    SHU_ReturnResult(SetString(retTestState, "shortcut", state->shortcut));
    // what the key element asks
    SHU_ReturnResult(SetString(retTestState, "question", ECSValue_GetString(UI_PLUGIN.functions.question(state->panel), nullptr)));
    SHU_ReturnResult(SetString(retTestState, "hour", state->hour[0] != '\0' ? state->hour : nullptr));
    SHU_ReturnResult(SetString(retTestState, "node", state->node));
    SHU_ReturnResult(SetString(retTestState, "opened", state->opened));
    // anchored names the list's item that it keeps in place while it is scrolled away from its start, and anchorMoved, before range,
    // would give its number when items came
    SHU_ReturnResult(SetString(retTestState, "anchored", ECSValue_GetString(UI_PLUGIN.functions.anchored(state->panel, "list"), nullptr)));
    SHU_ReturnResult(SetBool(retTestState, "starred", state->starred));
    SHU_ReturnResult(SetBool(retTestState, "locked", state->locked));
    SHU_ReturnResult(SetString(retTestState, "sort", state->sort));
    SHU_ReturnResult(SetBool(retTestState, "ascending", state->ascending));

    SHU_ReturnResult(SetString(retTestState, "menuNode", state->menuNode[0] != '\0' ? state->menuNode : nullptr));
    SHU_ReturnResult(SetString(retTestState, "renaming", state->renaming[0] != '\0' ? state->renaming : nullptr));
    SHU_ReturnResult(SetString(retTestState, "newName", state->newName[0] != '\0' ? state->newName : nullptr));
    SHU_ReturnResult(SetString(retTestState, "picture", state->picture));
    SHU_ReturnResult(SetNumber(retTestState, "left", state->left));
    SHU_ReturnResult(SetString(retTestState, "renamed", state->renamed[0] != '\0' ? state->renamed : nullptr));
    SHU_ReturnResult(SetString(retTestState, "marked", state->marked[0] != '\0' ? state->marked : nullptr));

    if (state->dropped.node[0] != '\0')
    {
        ECSValue *dropped = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "dropped", &dropped));
        ECSValue_SetTable(dropped);
        SHU_ReturnResult(SetString(dropped, "node", state->dropped.node));
        SHU_ReturnResult(SetString(dropped, "where", state->dropped.where));
        SHU_ReturnResult(SetString(dropped, "on", state->dropped.on));
    }

    ECSValue *open = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "open", &open));
    ECSValue_SetTable(open);

    if (state->srcOpen)
    {
        SHU_ReturnResult(SetBool(open, "src", true));
    }

    if (state->libOpen)
    {
        SHU_ReturnResult(SetBool(open, "lib", true));
    }

    SHU_ReturnResult(SaveChosen(state, retTestState));

    if (state->row > 0)
    {
        SHU_ReturnResult(SetNumber(retTestState, "row", state->row));
    }

    if (strcmp(TABS[state->tab - 1], "Table") == 0)
    {
        FruitRow rows[COUNT(FRUIT_ROWS)];
        SortRows(state, rows);
        SHU_ReturnResult(SetString(retTestState, "first", rows[0].name));
    }

    ECSValue *rects = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rects", &rects));
    return SaveRects(state, rects);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    // Ui_Init looks up ui's functions, which the manifest's dependency on ui makes sure exist
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));
    // the plugin's own icon, as the Lua panel registers its own: a grid of characters, # a covered cell and . an empty one
    UI_PLUGIN.functions.registerIcon("button_c.ring", "..####..\n.#....#.\n#......#\n#......#\n#......#\n#......#\n.#....#.\n..####..");
    // and one in SVG, a square viewBox in currentColor, which ui draws smooth at any size in the element's colour
    UI_PLUGIN.functions.registerIcon("button_c.dot", "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 16 16\"><circle cx=\"8\" cy=\"8\" r=\"5\" fill=\"currentColor\"/></svg>");
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&DRAW.NewImage, "draw.newImage", "handle<draw.image>(int width, int height, buffer pixels, out string error)"));
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&DRAW.FreeImage, "draw.freeImage", "void(handle<draw.image> image)"));

    // Ui_PanelType completes the type with ui's part: its Draw shows what View describes, and its events go to ui, which calls the callbacks of the
    // elements they reach; Up and Down choose a list's or the tree's next item and the one before, and Right and Left open and close the tree's chosen
    // node
    const UiPanelTypeDesc controls = {
        .type =
            {
                .name = "panel",
                .title = "Controls in C",
                .Create = ControlsCreate,
                .Destroy = ControlsDestroy,
                .Event = ControlsEvent,
                .TestState = ControlsTestState,
            },
        .View = ControlsView,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &controls));
}

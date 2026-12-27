// The board of the board plugin, in C: the same blocks, frame, wires, ids and state as the Lua plugin in ../board, so both behave the same. UI_BOARD opens a
// board, and each UI_BLOCK a block at its place; ui writes a block's new place and whether it is chosen back into the plugin's variables at the next
// draw, as UI_TREE writes a tree's choice. The pins drag and take wires with the props' C functions, which ui calls at once, as a drag needs.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <stdio.h>
#include <stdlib.h>

#define COUNT(array) (sizeof(array) / sizeof((array)[0]))

/// @brief The most blocks and wires the example's board holds; ui's board has no such limit.
#define MOST_BLOCKS 64
#define MOST_WIRES 64

/// @brief The type of a pin's drag: the pin's id.
#define PIN "board.pin"

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief A show's picture: a square of pixels made in memory, whose grey is what the show gets, a tenth of white for each 1.
#define PICTURE_SIDE 16

/// @brief draw's functions that make an image of pixels in memory, change its pixels and free it.
static struct
{
    void *(*NewImage)(i32 width, i32 height, SHUSlice pixels, const char **retError);
    void (*SetImagePixels)(void *image, SHUSlice pixels);
    void (*FreeImage)(void *image);
} DRAW;

/// @brief A kind of block: its title, its colour, and its pins' names, inputs on the left and outputs on the right.
typedef struct Kind
{
    const char *name;
    const char *title;
    const char *color;
    const char *ins[2]; // nullptr ends them
    const char *out;    // nullptr for none
} Kind;

/// @brief What an add does with its inputs, which its dropdown chooses; only adding is built.
static const char *const HOWS[] = {"adds", "adds again", nullptr};

static const Kind KINDS[] = {
    {"number", "Number", "#3B5B7E", {nullptr}, "value"},
    {"add", "Add", "#4E6B3A", {"a", "b"}, "sum"},
    {"show", "Show", "#7A5233", {"value"}, nullptr},
};

/// @brief A block of the board, with the ids of its elements, which ui keeps until the next draw.
typedef struct Block
{
    char id[16];
    const Kind *kind;
    f64 x;
    f64 y;
    bool chosen;
    f64 value;          // a number's value
    char valueId[24];   // its number's id
    char shownId[24];   // a show's text's id
    char pictureId[24]; // a show's picture's id
    char howId[24];     // an add's dropdown's id
    char eyeId[24];     // a show's eye's id, at its title's end
    i32 how;            // what an add's dropdown chose, from 1
    bool hidden;        // a show's picture is hidden
    void *picture;      // a show's picture, an image of draw, which the block keeps
    i32 grey;           // the grey of the picture's pixels, or -1 before it has any
    char pinIds[3][24]; // its inputs', then its output's
} Block;

/// @brief A wire from an output's pin to an input's, by their ids.
typedef struct Wire
{
    char from[24];
    char to[24];
} Wire;

typedef struct Board Board;

/// @brief What an entry of the board's menu adds: a kind of block, on a board.
typedef struct Adding
{
    Board *board;
    const Kind *kind;
} Adding;

/// @brief A frame of the board: a titled box behind the blocks, at its place and of its size, which ui writes back as blocks' places.
typedef struct Frame
{
    f64 x;
    f64 y;
    f64 width;
    f64 height;
    bool chosen;
} Frame;

/// @brief A panel's state: its blocks, its frame and its wires, and what the checks read.
struct Board
{
    ECSPanel panel;
    f32 scale;
    Frame frame; // the frame behind the add, "adding"
    Block blocks[MOST_BLOCKS];
    usz blockCount;
    Wire wires[MOST_WIRES];
    usz wireCount;
    i32 moves;       // the drags and arrows that moved blocks
    i32 presses;     // the presses that chose on the board
    i32 changes;     // the draws that found a block or a frame moved, or its choice changed
    char opened[16]; // the block opened last
    i32 made;        // the blocks the menu added
    f64 menuX;       // where on the board the menu opened
    f64 menuY;
    Adding adding[COUNT(KINDS)];
};

/// @brief Adds a block of a kind at a place, with its elements' ids.
static void AddBlock(Board *board, const char *id, const Kind *kind, f64 x, f64 y, f64 value)
{
    if (board->blockCount == MOST_BLOCKS)
    {
        return;
    }

    Block *block = &board->blocks[board->blockCount++];
    *block = (Block){.kind = kind, .x = x, .y = y, .value = value};
    snprintf(block->id, sizeof(block->id), "%s", id);
    snprintf(block->valueId, sizeof(block->valueId), "%s:value", id);
    snprintf(block->shownId, sizeof(block->shownId), "%s:shown", id);
    snprintf(block->pictureId, sizeof(block->pictureId), "%s:picture", id);
    snprintf(block->howId, sizeof(block->howId), "%s:how", id);
    snprintf(block->eyeId, sizeof(block->eyeId), "%s:eye", id);
    block->how = 1;
    block->grey = -1;

    for (usz i = 0; i < 2 && kind->ins[i] != nullptr; i++)
    {
        snprintf(block->pinIds[i], sizeof(block->pinIds[i]), "%s.%s", id, kind->ins[i]);
    }

    if (kind->out != nullptr)
    {
        snprintf(block->pinIds[2], sizeof(block->pinIds[2]), "%s.%s", id, kind->out);
    }
}

static void AddWire(Board *board, const char *from, const char *target)
{
    if (board->wireCount < MOST_WIRES)
    {
        Wire *wire = &board->wires[board->wireCount++];
        snprintf(wire->from, sizeof(wire->from), "%s", from);
        snprintf(wire->to, sizeof(wire->to), "%s", target);
    }
}

static Block *FindBlock(Board *board, const char *id, usz length)
{
    for (usz i = 0; i < board->blockCount; i++)
    {
        if (strlen(board->blocks[i].id) == length && strncmp(board->blocks[i].id, id, length) == 0)
        {
            return &board->blocks[i];
        }
    }

    return nullptr;
}

/// @brief The length of a pin's block's id: the part before its last dot.
static usz BlockPart(const char *pin)
{
    const char *dot = strrchr(pin, '.');
    return dot != nullptr ? (usz)(dot - pin) : strlen(pin);
}

static bool Input(Board *board, const char *pin, f64 *retValue, i32 depth);

/// @brief What an output gives: a number's value, an add's sum of what its inputs get.
static bool ValueOf(Board *board, const char *pin, f64 *retValue, i32 depth)
{
    Block *block = FindBlock(board, pin, BlockPart(pin));

    if (block == nullptr || depth > MOST_BLOCKS)
    {
        return false;
    }

    if (block->kind == &KINDS[0])
    {
        *retValue = block->value;
        return true;
    }

    if (block->kind == &KINDS[1])
    {
        f64 first = 0.0, second = 0.0;
        Input(board, block->pinIds[0], &first, depth + 1);
        Input(board, block->pinIds[1], &second, depth + 1);
        *retValue = first + second;
        return true;
    }

    return false;
}

/// @brief What an input gets: the value of the output wired to it.
static bool Input(Board *board, const char *pin, f64 *retValue, i32 depth)
{
    for (usz i = 0; i < board->wireCount; i++)
    {
        if (strcmp(board->wires[i].to, pin) == 0)
        {
            return ValueOf(board, board->wires[i].from, retValue, depth);
        }
    }

    return false;
}

/// @brief Takes away the wires of a pin: those it leaves, and those it reaches.
static void Unwire(Board *board, const char *pin)
{
    usz kept = 0;

    for (usz i = 0; i < board->wireCount; i++)
    {
        if (strcmp(board->wires[i].from, pin) != 0 && strcmp(board->wires[i].to, pin) != 0)
        {
            board->wires[kept++] = board->wires[i];
        }
    }

    board->wireCount = kept;
}

static SHUResult BoardCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;

    Board *board = calloc(1, sizeof(Board));

    if (board == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    board->panel = panel;
    board->scale = 1.0f;

    for (usz i = 0; i < COUNT(KINDS); i++)
    {
        board->adding[i] = (Adding){.board = board, .kind = &KINDS[i]};
    }

    AddBlock(board, "one", &KINDS[0], 32, 32, 2);
    AddBlock(board, "two", &KINDS[0], 32, 160, 3);
    AddBlock(board, "add", &KINDS[1], 240, 80, 0);
    board->frame = (Frame){.x = 224, .y = 32, .width = 176, .height = 208};
    AddBlock(board, "show", &KINDS[2], 432, 96, 0);
    AddWire(board, "one.value", "add.a");
    AddWire(board, "add.sum", "show.value");
    *retState = board;

    const char *const drops[] = {PIN};
    return ECSPanel_AcceptDrops(panel, drops, COUNT(drops));
}

static void BoardDestroy(void *data)
{
    Board *board = data;

    for (usz i = 0; i < board->blockCount; i++)
    {
        if (board->blocks[i].picture != nullptr)
        {
            DRAW.FreeImage(board->blocks[i].picture);
        }
    }

    free(board);
}

// Delete takes the chosen blocks away, with their wires; the panel's own Event gets the keys that ui did not take
static void BoardEvent(void *data, const ECSPanelEvent *event)
{
    Board *board = data;

    if (event->type != ECSPanelEventType_KeyDown || strcmp(event->key.name, "Delete") != 0)
    {
        return;
    }

    usz kept = 0;

    for (usz i = 0; i < board->blockCount; i++)
    {
        Block *block = &board->blocks[i];

        if (!block->chosen)
        {
            board->blocks[kept++] = *block;
            continue;
        }

        if (block->picture != nullptr)
        {
            DRAW.FreeImage(block->picture);
        }

        for (usz pin = 0; pin < COUNT(block->pinIds); pin++)
        {
            Unwire(board, block->pinIds[pin]);
        }
    }

    board->blockCount = kept;
    ECSPanel_Redraw(board->panel);
}

// an output's pin drags its id, which an input of another block takes
static bool PinDrag(void *user, const ECSValue *item, const char **retType, ECSValue *retValue)
{
    (void)user;
    *retType = PIN;
    return ECSValue_SetString(retValue, ECSValue_GetString(item, "")) == SHUResult_Ok;
}

// an input takes a pin's wire from another block; one from its own says why by the pointer
static bool PinDragOver(void *user, UiDrop *drop)
{
    (void)user;
    const char *from = ECSValue_GetString(drop->value, "");
    const char *target = ECSValue_GetString(drop->item, "");

    if (strcmp(drop->dataType, PIN) != 0)
    {
        return false;
    }

    if (BlockPart(from) == BlockPart(target) && strncmp(from, target, BlockPart(target)) == 0)
    {
        drop->why = "A block cannot wire into itself";
        return false;
    }

    return true;
}

// an input takes one wire: a wire dropped on it takes the place of the one it had
static void PinDrop(void *user, const UiDrop *drop)
{
    Board *board = user;
    const char *target = ECSValue_GetString(drop->item, "");
    usz kept = 0;

    for (usz i = 0; i < board->wireCount; i++)
    {
        if (strcmp(board->wires[i].to, target) != 0)
        {
            board->wires[kept++] = board->wires[i];
        }
    }

    board->wireCount = kept;
    AddWire(board, ECSValue_GetString(drop->value, ""), target);
    ECSPanel_Redraw(board->panel);
}

// a right click on a pin takes its wires away
static void PinMenu(void *user, const ECSValue *item, f64 x, f64 y)
{
    (void)x;
    (void)y;
    Board *board = user;
    Unwire(board, ECSValue_GetString(item, ""));
    ECSPanel_Redraw(board->panel);
}

static void AddFromMenu(void *data)
{
    Adding *adding = data;
    Board *board = adding->board;
    char id[16];
    snprintf(id, sizeof(id), "%s%d", adding->kind->name, ++board->made);
    AddBlock(board, id, adding->kind, board->menuX, board->menuY, 0);
    ECSPanel_Redraw(board->panel);
}

// a named entry makes a block named by what was typed into the menu's search, which is empty when nothing was (OpenECS DESIGN 6.8)
static void AddNamedFromMenu(void *data)
{
    Adding *adding = data;
    Board *board = adding->board;
    const char *search = ECSMenu_GetSearch();
    char id[16];
    snprintf(id, sizeof(id), "%s%d", adding->kind->name, ++board->made);
    AddBlock(board, search[0] != '\0' ? search : id, adding->kind, board->menuX, board->menuY, 0);
    ECSPanel_Redraw(board->panel);
}

// a right click beside the blocks adds a block where it was; ui's boardPoint gives the place on the board
static void BoardMenu(void *user, const ECSValue *item, f64 x, f64 y)
{
    Board *board = user;

    if (ECSValue_GetType(item) == ECSValueType_String)
    {
        return;
    }

    UI_PLUGIN.functions.boardPoint(board->panel, "board", x, y, &board->menuX, &board->menuY);
    const ECSMenuEntry entries[] = {
        {.label = "Add a number", .Click = AddFromMenu, .data = &board->adding[0]},
        {.label = "Add an add", .Click = AddFromMenu, .data = &board->adding[1]},
        {.label = "Add a show", .Click = AddFromMenu, .data = &board->adding[2]},
        {.label = "Add a number named", .Click = AddNamedFromMenu, .data = &board->adding[0], .named = true},
    };
    // the menu does not open when the panel is not shown, which a right click on it cannot be
    if (ECSPanel_OpenMenu(board->panel, entries, COUNT(entries)) != SHUResult_Ok)
    {
        return;
    }
}

/// @brief A show's picture of what it gets. draw's NewImage makes an image of pixels in memory, and UI_PICTURE shows it as UI_IMAGE shows an image
/// file; when the value changes, SetImagePixels gives the image new pixels, which ui draws at its next show, as it notices the image's new version.
/// ui only borrows the image, so the block keeps it while its picture is hidden, and frees it when it goes. With fill, it is as wide as the block, as
/// its widest row, and as tall as its square shape gives.
static void Picture(Block *block, f64 value)
{
    f64 scaled = value * 25.5 + 0.5;
    i32 grey = scaled <= 0.0 ? 0 : scaled >= 255.0 ? 255
                                                   : (i32)scaled;

    // no pixels make it transparent; a picture that cannot be made shows nothing
    if (block->picture == nullptr)
    {
        const char *error = nullptr;
        block->picture = DRAW.NewImage(PICTURE_SIDE, PICTURE_SIDE, (SHUSlice){0}, &error);
    }

    if (block->picture == nullptr)
    {
        return;
    }

    if (block->grey != grey)
    {
        // each pixel is ARGB: opaque, and the same grey in red, green and blue
        u32 pixels[PICTURE_SIDE * PICTURE_SIDE];

        for (usz i = 0; i < COUNT(pixels); i++)
        {
            pixels[i] = 0xFF000000U | (u32)grey * 0x10101U;
        }

        block->grey = grey;
        DRAW.SetImagePixels(block->picture, (SHUSlice){pixels, sizeof(pixels)});
    }

    UI_PICTURE(block->picture, .id = block->pictureId, .fill = true);
}

/// @brief A pin and its name in a row: an input's on the left, an output's on the right.
static void PinRow(Board *board, const char *id, const char *name, bool input)
{
    UI_ROW(.gap = 6, .align = "center")
    {
        if (input)
        {
            UI_PIN(id, .side = "in", .shape = "triangle", .tooltip = "Drop an output's wire here; a right click takes its wire away", .user = board,
                   .onDragOver = PinDragOver, .onDrop = PinDrop, .onMenu = PinMenu);
            UI_TEXT(name);
        }
        else
        {
            UI_SPACE(.grow = 1);
            UI_TEXT(name);
            UI_PIN(id, .side = "out", .shape = "dot", .tooltip = "Drag to an input to wire them", .user = board, .onDrag = PinDrag, .onMenu = PinMenu);
        }
    }
}

static void BoardView(void *data, ECSSurface *surface)
{
    Board *board = data;
    board->scale = surface->scale;

    // the block that a double click or Return opened since the last draw
    const char *opened = UI_OPENED_BLOCK("board");

    if (opened != nullptr)
    {
        snprintf(board->opened, sizeof(board->opened), "%s", opened);
    }

    UiWire wires[MOST_WIRES + 1] = {0};

    for (usz i = 0; i < board->wireCount; i++)
    {
        wires[i] = (UiWire){.from = board->wires[i].from, .to = board->wires[i].to};
    }

    char count[48];
    snprintf(count, sizeof(count), "%zu blocks, %zu wires", board->blockCount, board->wireCount);
    bool moved = false;

    UI_COLUMN(.id = "root", .grow = 1)
    {
        UI_ROW(.style = &UI_PLUGIN.styles.bar)
        {
            if (UI_BUTTON("Fit", .id = "fit", .tooltip = "Show every block"))
            {
                UI_PLUGIN.functions.fit(board->panel, "board", nullptr);
            }

            UI_TEXT(count, .id = "count", .color = "textDim");
        }

        // UI_BLOCK writes a block's new place and whether it is chosen, which a drag, an arrow, a press or a rectangle on the board gave
        UI_BOARD(wires, .id = "board", .onOpen = true, .user = board, .onMenu = BoardMenu)
        {
            // the frame, behind the blocks: a drag of its title writes its new place, as the blocks inside it write theirs, and its corner its size
            Frame *frame = &board->frame;
            f64 frameX = frame->x, frameY = frame->y, frameWidth = frame->width, frameHeight = frame->height;
            UI_FRAME(&frame->x, &frame->y, &frame->width, &frame->height, &frame->chosen, .id = "adding", .title = "Adding", .color = "#4E6B3A");
            moved = frameX != frame->x || frameY != frame->y || frameWidth != frame->width || frameHeight != frame->height;

            for (usz i = 0; i < board->blockCount; i++)
            {
                Block *block = &board->blocks[i];
                f64 x = block->x, y = block->y;

                UI_BLOCK(&block->x, &block->y, &block->chosen, .id = block->id, .title = block->kind->title, .color = block->kind->color)
                {
                    for (usz input = 0; input < 2 && block->kind->ins[input] != nullptr; input++)
                    {
                        PinRow(board, block->pinIds[input], block->kind->ins[input], true);
                    }

                    if (block->kind == &KINDS[0])
                    {
                        UI_NUMBER(&block->value, .id = block->valueId, .width = 80);
                    }
                    else if (block->kind == &KINDS[1])
                    {
                        // a dropdown on the board opens its choices at the board's zoom, and they close when the board moves
                        UI_DROPDOWN(&block->how, HOWS, .id = block->howId, .width = 80);
                    }
                    else if (block->kind == &KINDS[2])
                    {
                        f64 value = 0.0;
                        char shown[32] = "nothing";

                        if (Input(board, block->pinIds[0], &value, 0))
                        {
                            snprintf(shown, sizeof(shown), "%g", value);
                        }

                        // in a row, so the text is as wide as it is, which the checks read
                        UI_ROW()
                        {
                            UI_TEXT(shown, .id = block->shownId);
                        }

                        // the eye at the title's end hides the picture and shows it again
                        if (UI_BUTTON(block->eyeId, .id = block->eyeId, .slot = "title", .spans = UI_LABEL({.icon = block->hidden ? "eyeClosed" : "eye"}),
                                      .tooltip = block->hidden ? "Show the picture" : "Hide the picture"))
                        {
                            block->hidden = !block->hidden;
                            ECSPanel_Redraw(board->panel);
                        }

                        if (!block->hidden)
                        {
                            Picture(block, value);
                        }
                    }

                    if (block->kind->out != nullptr)
                    {
                        PinRow(board, block->pinIds[2], block->kind->out, false);
                    }
                }

                moved = moved || x != block->x || y != block->y;
            }
        }
    }

    board->moves += moved ? 1 : 0;

    // UI_SELECTED says whether a press chose on the board, also what was chosen already, and UI_CHANGED whether any block or frame moved, or its choice changed
    board->presses += UI_SELECTED("board") ? 1 : 0;
    board->changes += UI_CHANGED("board") ? 1 : 0;
}

static SHUResult SetNumber(ECSValue *table, const char *name, f64 number)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    ECSValue_SetNumber(field, number);
    return SHUResult_Ok;
}

static SHUResult AddString(ECSValue *list, const char *text)
{
    ECSValue *item = nullptr;
    SHU_ReturnResult(ECSValue_AddListItem(list, &item));
    return ECSValue_SetString(item, text);
}

/// @brief Saves an element's rectangle in the panel's pixels, when it is shown.
static SHUResult SaveRect(const Board *board, ECSValue *rects, const char *id)
{
    static const char *const NAMES[] = {"x", "y", "width", "height"};
    const ECSValue *rect = UI_PLUGIN.functions.rect(board->panel, id);
    ECSValue *saved = nullptr;

    if (ECSValue_GetType(rect) != ECSValueType_Table || id[0] == '\0')
    {
        return SHUResult_Ok;
    }

    SHU_ReturnResult(ECSValue_SetTableField(rects, id, &saved));
    ECSValue_SetTable(saved);

    for (usz j = 0; j < COUNT(NAMES); j++)
    {
        SHU_ReturnResult(SetNumber(saved, NAMES[j], ECSValue_GetNumber(ECSValue_GetTableField(rect, NAMES[j]), 0.0) * board->scale));
    }

    return SHUResult_Ok;
}

static int CompareTexts(const void *first, const void *second)
{
    return strcmp(*(const char *const *)first, *(const char *const *)second);
}

// the rectangles, the places, the chosen blocks and the wires are saved, sorted as the Lua plugin saves them, so the test can read them
static SHUResult BoardTestState(void *data, ECSValue *retTestState)
{
    Board *board = data;
    ECSValue_SetTable(retTestState);
    ECSValue *rects = nullptr, *places = nullptr, *chosen = nullptr, *wires = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "rects", &rects));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "places", &places));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "chosen", &chosen));
    SHU_ReturnResult(ECSValue_SetTableField(retTestState, "wires", &wires));
    ECSValue_SetTable(rects);
    ECSValue_SetTable(places);
    ECSValue_SetTable(chosen);
    ECSValue_SetTable(wires);
    SHU_ReturnResult(SaveRect(board, rects, "board"));
    SHU_ReturnResult(SaveRect(board, rects, "fit"));
    SHU_ReturnResult(SaveRect(board, rects, "adding"));
    SHU_ReturnResult(SaveRect(board, rects, "adding:title"));
    const char *chosenIds[MOST_BLOCKS + 1];
    usz chosenCount = 0;
    ECSValue *framePlace = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(places, "adding", &framePlace));
    ECSValue_SetTable(framePlace);
    SHU_ReturnResult(SetNumber(framePlace, "x", board->frame.x));
    SHU_ReturnResult(SetNumber(framePlace, "y", board->frame.y));
    SHU_ReturnResult(SetNumber(framePlace, "width", board->frame.width));
    SHU_ReturnResult(SetNumber(framePlace, "height", board->frame.height));

    if (board->frame.chosen)
    {
        chosenIds[chosenCount++] = "adding";
    }

    for (usz i = 0; i < board->blockCount; i++)
    {
        Block *block = &board->blocks[i];
        const char *ids[] = {block->id, block->valueId, block->shownId, block->pictureId, block->howId, block->eyeId, block->pinIds[0], block->pinIds[1], block->pinIds[2]};

        for (usz j = 0; j < COUNT(ids); j++)
        {
            SHU_ReturnResult(SaveRect(board, rects, ids[j]));
        }

        ECSValue *place = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(places, block->id, &place));
        ECSValue_SetTable(place);
        SHU_ReturnResult(SetNumber(place, "x", block->x));
        SHU_ReturnResult(SetNumber(place, "y", block->y));

        if (block->chosen)
        {
            chosenIds[chosenCount++] = block->id;
        }
    }

    qsort(chosenIds, chosenCount, sizeof(chosenIds[0]), CompareTexts);

    for (usz i = 0; i < chosenCount; i++)
    {
        SHU_ReturnResult(AddString(chosen, chosenIds[i]));
    }

    char wireTexts[MOST_WIRES][50];
    const char *wireIds[MOST_WIRES];

    for (usz i = 0; i < board->wireCount; i++)
    {
        snprintf(wireTexts[i], sizeof(wireTexts[i]), "%s>%s", board->wires[i].from, board->wires[i].to);
        wireIds[i] = wireTexts[i];
    }

    qsort(wireIds, board->wireCount, sizeof(wireIds[0]), CompareTexts);

    for (usz i = 0; i < board->wireCount; i++)
    {
        SHU_ReturnResult(AddString(wires, wireIds[i]));
    }

    SHU_ReturnResult(SetNumber(retTestState, "moves", board->moves));
    SHU_ReturnResult(SetNumber(retTestState, "presses", board->presses));
    SHU_ReturnResult(SetNumber(retTestState, "changes", board->changes));
    f64 shown = 0.0;

    if (Input(board, "show.value", &shown, 0))
    {
        SHU_ReturnResult(SetNumber(retTestState, "shown", shown));
    }

    const char *note = ECSValue_GetString(UI_PLUGIN.functions.dropNote(board->panel), "");

    if (note[0] != '\0')
    {
        ECSValue *noted = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "note", &noted));
        SHU_ReturnResult(ECSValue_SetString(noted, note));
    }

    if (board->opened[0] != '\0')
    {
        ECSValue *opened = nullptr;
        SHU_ReturnResult(ECSValue_SetTableField(retTestState, "opened", &opened));
        SHU_ReturnResult(ECSValue_SetString(opened, board->opened));
    }

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&DRAW.NewImage, "draw.newImage", "handle<draw.image>(int width, int height, buffer pixels, out string error)"));
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&DRAW.SetImagePixels, "draw.setImagePixels", "void(handle<draw.image> image, buffer pixels)"));
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&DRAW.FreeImage, "draw.freeImage", "void(handle<draw.image> image)"));

    const UiPanelTypeDesc desc = {
        .type =
            {
                .name = "panel",
                .title = "Board in C",
                .Create = BoardCreate,
                .Destroy = BoardDestroy,
                .Event = BoardEvent,
                .TestState = BoardTestState,
            },
        .View = BoardView,
    };

    return ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &desc));
}

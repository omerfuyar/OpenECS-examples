// A panel in C that hears the log: the core emits each line logged, by any plugin or the core, as the event ecs.logged.
// Its panels draw again whenever the plugin's own event heard_c.poked is emitted, without a list of them.
// Its event heard_c.marked carries an object of the plugin's, by a handle, also one that is gone before the event is delivered.

#include "OpenECS.h"

#include <stdlib.h>
#include <string.h>

/// @brief A mark, an object of this plugin's that an event carries; Lua holds it by a handle of the type heard_c.mark.
typedef struct Mark
{
    i32 number;
} Mark;

static ECSPlugin PLUGIN = nullptr;

static i64 HEARD = 0;        // this plugin's own warnings that the event brought
static i64 ECHOED = 0;       // the lines that the handler logged itself, which the event leaves out
static i64 DRAWN = 0;        // how often a panel drew, which heard_c.poked makes it do again
static i64 MARKS = 0;        // the marks that there are
static Mark *LENT = nullptr; // the mark of the last heard_c.marked, while there is one

// ecs.logged's value is a table: time, level ("debug", "info", "warn" or "error"), plugin ("ecs" for the core) and message
static void Logged(void *data, const char *name, const ECSValue *value)
{
    (void)data;
    (void)name;

    const char *level = ECSValue_GetString(ECSValue_GetTableField(value, "level"), "");
    const char *plugin = ECSValue_GetString(ECSValue_GetTableField(value, "plugin"), "");
    const char *message = ECSValue_GetString(ECSValue_GetTableField(value, "message"), "");
    const char *time = ECSValue_GetString(ECSValue_GetTableField(value, "time"), "");

    if (strcmp(plugin, "heard_c") != 0)
    {
        return;
    }

    if (strcmp(message, "A line the handler logs.") == 0)
    {
        ECHOED++;
        return;
    }

    if (strcmp(level, "warn") == 0 && strcmp(message, "A greeting warns.") == 0 && time[0] != '\0')
    {
        HEARD++;
        // a line logged while a handler of ecs.logged runs goes to the log, but not to the event, so a handler that logs does not hear itself
        ECS_LogWarn(PLUGIN, "A line the handler logs.");
    }
}

static SHUResult PanelCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)panel;
    (void)savedState;
    (void)version;

    ECS_LogWarn(PLUGIN, "A greeting warns.");
    *retState = nullptr;
    return SHUResult_Ok;
}

static void PanelDestroy(void *state)
{
    (void)state;
}

static SHUResult PanelSaveState(void *state, ECSValue *retSavedState)
{
    (void)state;
    ECSValue_SetTable(retSavedState);

    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(retSavedState, "heard", &field));
    ECSValue_SetInteger(field, HEARD);
    SHU_ReturnResult(ECSValue_SetTableField(retSavedState, "echoed", &field));
    ECSValue_SetInteger(field, ECHOED);
    SHU_ReturnResult(ECSValue_SetTableField(retSavedState, "drawn", &field));
    ECSValue_SetInteger(field, DRAWN);
    return SHUResult_Ok;
}

static void PanelDraw(void *state, ECSSurface *surface, f64 seconds)
{
    (void)state;
    (void)seconds;
    DRAWN++;
    ECSSurface_Fill(surface, 0, 0, surface->width, surface->height, 0xFF434C5E);
}

// the handle type's Destroy: the core calls it once for a mark, when Lua's last handle of it is collected, or when ECSHandle_Free frees it
static void MarkDestroy(void *mark)
{
    LENT = LENT == mark ? nullptr : LENT;
    MARKS--;
    free(mark);
}

// a function takes a handle as a pointer to its object, and the core gives it no other type's, and none of an object that is gone
static i32 MarkNumber(void *mark)
{
    return ((const Mark *)mark)->number;
}

static i32 MarkCount(void)
{
    return (i32)MARKS;
}

// frees the last mark while its handles still are: the core, told so, gives none of them to anyone from now on
static void MarkFree(void)
{
    if (LENT != nullptr)
    {
        ECSHandle_Free(PLUGIN, "mark", LENT); // it calls MarkDestroy
    }
}

// the same for a plugin that frees its object in a way of its own: ECSHandle_Forget does not call MarkDestroy
static void MarkForget(void)
{
    if (LENT != nullptr)
    {
        Mark *mark = LENT;
        LENT = nullptr;
        ECSHandle_Forget(mark);
        MARKS--;
        free(mark);
    }
}

// emits heard_c.marked with a new mark; the subscribers hear it once this function, and whoever called it, has returned
static void MarkSend(i32 number)
{
    Mark *mark = malloc(sizeof(Mark));
    ECSValue *value = nullptr;
    ECSValue *field = nullptr;

    if (mark == nullptr)
    {
        return;
    }

    *mark = (Mark){.number = number};
    MARKS++;
    LENT = mark;

    if (ECSValue_Create(&value))
    {
        MarkDestroy(mark);
        return;
    }

    ECSValue_SetTable(value);

    // the value does not own the mark: Lua does, by the handle that it gets, and a mark that no one hears of is the plugin's still
    if (ECSValue_SetTableField(value, "mark", &field) || ECSValue_SetHandle(field, "heard_c.mark", mark) || ECSEvent_Emit(PLUGIN, "heard_c.marked", value))
    {
        ECS_LogWarn(PLUGIN, "Cannot emit heard_c.marked.");
        MarkDestroy(mark);
    }

    ECSValue_Destroy(&value);
}

// a mark that is gone before its event is delivered: the event's value holds none then, in place of a pointer to what was freed
static void MarkSendGone(bool forget)
{
    MarkSend(0);

    if (forget)
    {
        MarkForget();
    }
    else
    {
        MarkFree();
    }
}

static void Poke(void)
{
    // the panels hear nothing of it themselves: their type's redrawOn names the event, so the core draws them again
    if (ECSEvent_Emit(PLUGIN, "heard_c.poked", nullptr))
    {
        ECS_LogWarn(PLUGIN, "Cannot emit heard_c.poked.");
    }
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PLUGIN = plugin;

    // the core's events need no dependency; the subscription lasts as long as the plugin
    ECSSubscription subscription = nullptr;
    SHU_ReturnResult(ECSEvent_Subscribe(plugin, &subscription, "ecs.logged", Logged, nullptr));

    // the events whose every emission draws each panel of the type again; an event is found by its name when it is emitted, so it may be
    // declared after the type, as heard_c.poked is below, and a name that nothing declares draws nothing
    static const char *const REDRAW_ON[] = {"heard_c.poked", "nobody.declares"};

    const ECSPanelTypeDesc heard = {
        .name = "panel",
        .title = "Heard in C",
        .redrawOn = REDRAW_ON,
        .redrawOnCount = sizeof(REDRAW_ON) / sizeof(*REDRAW_ON),
        .Create = PanelCreate,
        .Destroy = PanelDestroy,
        .SaveState = PanelSaveState,
        .Draw = PanelDraw,
    };

    SHU_ReturnResult(ECSPanelType_Register(plugin, &heard));
    SHU_ReturnResult(ECSEvent_Declare(plugin, "poked", "Asks every Heard in C panel to draw again"));
    SHU_ReturnResult(ECSEvent_Declare(plugin, "marked", "Lends a mark: { mark = its handle }, or an empty table when the mark is gone already"));
    SHU_ReturnResult(ECSHandle_RegisterType(plugin, "mark", MarkDestroy));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "number", (ECSFunction)MarkNumber, "int(handle<heard_c.mark> mark)", "Gives a mark's number"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "marks", (ECSFunction)MarkCount, "int()", "Tells how many marks there are"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "send", (ECSFunction)MarkSend, "void(int number)", "Lend a new mark with heard_c.marked"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "sendGone", (ECSFunction)MarkSendGone, "void(bool forget)", "Lend a mark that is gone before heard_c.marked is delivered"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "forget", (ECSFunction)MarkForget, "void()", "Free the last mark while Lua holds it"));
    return ECSService_RegisterFunction(plugin, "poke", (ECSFunction)Poke, "void()", "Draw every Heard in C panel again");
}

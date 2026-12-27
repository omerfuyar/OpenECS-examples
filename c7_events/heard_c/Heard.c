// A panel in C that hears the log: the core emits each line logged, by any plugin or the core, as the event ecs.logged.
// Its panels draw again whenever the plugin's own event heard_c.poked is emitted, without a list of them.
// Its event heard_c.marked carries an object of the plugin's, by a handle: one that it gives to Lua, one that it lends and keeps, and one that is
// gone before the event is delivered. It may run a thread of its own too, which its Destroy ends.

#include "OpenECS.h"

#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <pthread.h>
#include <time.h>
#endif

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
static Mark *LAST = nullptr; // the mark of the last heard_c.marked, while there is one

static atomic_bool WATCH_ENDS = false; // the plugin's thread, which reads it, ends
static bool WATCHING = false;          // the thread runs
#ifdef _WIN32
static HANDLE WATCH = nullptr;
#else
static pthread_t WATCH;
#endif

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
    LAST = LAST == mark ? nullptr : LAST;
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

// frees the last mark while its handles still are: the core, told so, gives none of them to anyone from now on. A lent mark is freed so too, as
// Lua does not own it
static void MarkFree(void)
{
    if (LAST != nullptr)
    {
        ECSHandle_Free(PLUGIN, "mark", LAST); // it calls MarkDestroy
    }
}

// the same for a plugin that frees its object in a way of its own: ECSHandle_Forget does not call MarkDestroy
static void MarkForget(void)
{
    if (LAST != nullptr)
    {
        Mark *mark = LAST;
        LAST = nullptr;
        ECSHandle_Forget(mark);
        MARKS--;
        free(mark);
    }
}

// makes a mark, the last one from now on
static bool MarkMake(i32 number)
{
    Mark *mark = malloc(sizeof(Mark));

    if (mark == nullptr)
    {
        return false;
    }

    *mark = (Mark){.number = number};
    MARKS++;
    LAST = mark;
    return true;
}

// emits heard_c.marked with the last mark; the subscribers hear it once this function, and whoever called it, has returned
static void MarkEmit(bool lend)
{
    ECSValue *value = nullptr;
    ECSValue *field = nullptr;

    if (ECSValue_Create(&value))
    {
        return;
    }

    // Lua owns a mark that ECSValue_SetHandle gives it, by the handle that it gets: the mark goes once Lua lets its handle go. One that
    // ECSValue_LendHandle lends stays the plugin's, which frees it
    ECSValue_SetTable(value);
    SHUResult result = ECSValue_SetTableField(value, "mark", &field);
    result = result ? result : (lend ? ECSValue_LendHandle(field, "heard_c.mark", LAST) : ECSValue_SetHandle(field, "heard_c.mark", LAST));
    result = result ? result : ECSEvent_Emit(PLUGIN, "heard_c.marked", value);

    if (result)
    {
        ECS_LogWarn(PLUGIN, "Cannot emit heard_c.marked.");
    }

    ECSValue_Destroy(&value);
}

static void MarkSend(i32 number)
{
    if (MarkMake(number))
    {
        MarkEmit(false);
    }
}

static void MarkLend(i32 number)
{
    if (MarkMake(number))
    {
        MarkEmit(true);
    }
}

// a function that gives a handle: a new mark, which Lua owns
static void *MarkNew(i32 number)
{
    return MarkMake(number) ? LAST : nullptr;
}

// and the last mark again, while there is one, though Lua may have let its handle go and not collected it yet: the mark lives on with the new handle
static void *MarkLast(void)
{
    return LAST;
}

// gives Lua the mark that the plugin lent it before: it is Lua's from now on
static void MarkGive(void)
{
    if (LAST != nullptr)
    {
        MarkEmit(false);
    }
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

// what the plugin's own thread sends as it ends; it frees what the thread leaves
static void WatchEnded(void *data)
{
    ECS_LogDebug(PLUGIN, "The watch looked %lld times.", (long long)*(const i64 *)data);
    free(data);
}

// the work of a thread of the plugin's own, as one that waits for a device would be. A function that it sends to the main thread runs at a step of
// the loop; one that it sends at its very end, while Destroy waits for it, runs too, before the plugin's library is unloaded
static void Watch(void)
{
    i64 looks = 0;

    while (!atomic_load(&WATCH_ENDS))
    {
        looks++;
#ifdef _WIN32
        Sleep(1);
#else
        nanosleep(&(struct timespec){.tv_nsec = 1000000}, nullptr);
#endif
    }

    i64 *left = malloc(sizeof(i64));

    if (left != nullptr)
    {
        *left = looks;

        if (ECS_RunOnMainThread(WatchEnded, left))
        {
            free(left);
        }
    }
}

#ifdef _WIN32
static DWORD WINAPI WatchRun(void *data)
{
    (void)data;
    Watch();
    return 0;
}
#else
static void *WatchRun(void *data)
{
    (void)data;
    Watch();
    return nullptr;
}
#endif

static bool WatchStart(void)
{
    if (!WATCHING)
    {
        atomic_store(&WATCH_ENDS, false);
#ifdef _WIN32
        WATCH = CreateThread(nullptr, 0, WatchRun, nullptr, 0, nullptr);
        WATCHING = WATCH != nullptr;
#else
        WATCHING = pthread_create(&WATCH, nullptr, WatchRun, nullptr) == 0;
#endif
    }

    return WATCHING;
}

static void WatchStop(void)
{
    if (!WATCHING)
    {
        return;
    }

    atomic_store(&WATCH_ENDS, true);
#ifdef _WIN32
    WaitForSingleObject(WATCH, INFINITE);
    CloseHandle(WATCH);
#else
    pthread_join(WATCH, nullptr);
#endif
    WATCHING = false;
}

// a mark that is still lent when the plugin goes is the plugin's to free, and no code of the plugin's runs once its Destroy has returned
static void Destroy(void *data)
{
    (void)data;
    MarkFree();
    WatchStop();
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

    const ECSPluginDesc desc = {.Destroy = Destroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));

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
    SHU_ReturnResult(ECSEvent_Declare(plugin, "marked", "Carries a mark: { mark = its handle }, or an empty table when the mark is gone already"));
    SHU_ReturnResult(ECSHandle_RegisterType(plugin, "mark", MarkDestroy));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "number", (ECSFunction)MarkNumber, "int(handle<heard_c.mark> mark)", "Gives a mark's number"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "marks", (ECSFunction)MarkCount, "int()", "Tells how many marks there are"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "send", (ECSFunction)MarkSend, "void(int number)", "Give Lua a new mark with heard_c.marked"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "sendGone", (ECSFunction)MarkSendGone, "void(bool forget)", "Send a mark that is gone before heard_c.marked is delivered"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "lend", (ECSFunction)MarkLend, "void(int number)", "Lend Lua a new mark with heard_c.marked, and keep it"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "give", (ECSFunction)MarkGive, "void()", "Give Lua the lent mark with heard_c.marked"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "new", (ECSFunction)MarkNew, "handle<heard_c.mark>(int number)", "Makes a mark"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "last", (ECSFunction)MarkLast, "handle<heard_c.mark>()", "Gives the last mark, or nothing when it is gone"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "watch", (ECSFunction)WatchStart, "bool()", "Start the plugin's own thread, which runs until the plugin goes"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "free", (ECSFunction)MarkFree, "void()", "Free the last mark"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "forget", (ECSFunction)MarkForget, "void()", "Free the last mark while Lua holds it"));
    return ECSService_RegisterFunction(plugin, "poke", (ECSFunction)Poke, "void()", "Draw every Heard in C panel again");
}

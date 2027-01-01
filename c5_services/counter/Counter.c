// Named counters, in C. Other plugins, in any language, call its functions by name and signature.
// A function registered by name is a service: keys, menus, presets and other plugins can run it.

#include "OpenECS.h"

#include <stdio.h>
#include <string.h>

#define COUNTER_MAX 16
#define COUNTER_NAME_SIZE 32
#define COUNTER_WATCHERS 8

/// @brief A function that hears each change of a counter: void(string name, int value).
typedef void (*CounterWatchFunction)(const char *name, i32 value);

static struct
{
    ECSPlugin plugin;
    char names[COUNTER_MAX][COUNTER_NAME_SIZE];
    i64 values[COUNTER_MAX];
    usz count;
    CounterWatchFunction watchers[COUNTER_WATCHERS];
    usz watcherCount;
    ECSSubscription pluginsChanged;
} COUNTERS = {0};

/// @brief Finds a counter.
/// @return The counter, or nullptr if there is none of the name.
static i64 *CounterFind(const char *name)
{
    for (usz i = 0; i < COUNTERS.count; i++)
    {
        if (strcmp(COUNTERS.names[i], name) == 0)
        {
            return &COUNTERS.values[i];
        }
    }

    return nullptr;
}

// the string is valid only during the call, so it is copied if kept
static i32 CounterAdd(const char *name, i32 amount, const char **retError)
{
    *retError = nullptr;

    // a misuse is the caller's mistake: ECS_Check reports it, fails the callback that made the call, and gives false, so the function returns at once
    if (!ECS_Check(COUNTERS.plugin, strlen(name) < COUNTER_NAME_SIZE, "A counter's name is shorter than %d bytes.", COUNTER_NAME_SIZE))
    {
        return 0;
    }

    i64 *value = CounterFind(name);

    // a failure is not the caller's mistake: ECS_Fail writes why into the out string error, which Lua gets as nil and why
    if (value == nullptr && COUNTERS.count == COUNTER_MAX)
    {
        ECS_Fail(COUNTERS.plugin, retError, "There is no room for the counter '%s'.", name);
        return 0;
    }

    if (value == nullptr)
    {
        strcpy(COUNTERS.names[COUNTERS.count], name);
        value = &COUNTERS.values[COUNTERS.count++];
    }

    *value += amount;

    for (usz i = 0; i < COUNTERS.watcherCount; i++)
    {
        COUNTERS.watchers[i](name, (i32)*value);
    }

    return (i32)*value;
}

static i32 CounterGet(const char *name)
{
    i64 *value = CounterFind(name);
    return value == nullptr ? 0 : (i32)*value;
}

// the tool's data folder, which every plugin of the tool shares, for what it keeps or downloads; the core owns the text
static const char *CounterFolder(void)
{
    return ECSPath_GetData();
}

// a folder of OpenECS that it knows, here the program's, and a URL opened with the system's program for it, which a test only logs
static const char *CounterProgram(void)
{
    const char *folder = ECSPath_GetKnown(ECSKnownPath_Install);
    return folder != nullptr && ECSApp_OpenURL("https://example.org/") == SHUResult_Ok ? folder : "";
}

// the folder of the examples beside the program, whose presets a tool can offer, or "" when the program is installed without them
static const char *CounterExamples(void)
{
    const char *folder = ECSPath_GetKnown(ECSKnownPath_Examples);
    return folder != nullptr ? folder : "";
}

// whether OpenECS runs fresh, with an empty folder that goes at quit (OpenECS DESIGN 13.6); a test never is
static bool CounterFresh(void)
{
    return ECSApp_IsFresh();
}

// whether a test runs the tool, so a plugin leaves the user's own things alone, such as their speakers
static bool CounterTest(void)
{
    return ECSApp_IsTest();
}

// whether a window of the tool has the keyboard's focus, so what the user does with a device that every program hears, such as a gamepad, is meant for it
static bool CounterFocused(void)
{
    return ECSApp_IsFocused();
}

// the tool's name, version and id, which its preset gives
static const char *CounterTool(void)
{
    static char tool[128];
    snprintf(tool, sizeof(tool), "%s %s (%s)", ECSApp_GetName(), ECSApp_GetVersion(), ECSApp_GetID());
    return tool;
}

// a callback of type "keep fn<...>" stays valid after the call, so the plugin can call it later; a plain "fn<...>" is valid only during the call
static bool CounterWatch(CounterWatchFunction watcher, const char **retError)
{
    *retError = nullptr;

    // a watcher that is not stored is released at once, as nothing calls it later
    if (COUNTERS.watcherCount == COUNTER_WATCHERS)
    {
        ECSService_ReleaseCallback((ECSFunction)watcher);
        ECS_Fail(COUNTERS.plugin, retError, "%d functions watch the counters already.", COUNTER_WATCHERS);
        return false;
    }

    COUNTERS.watchers[COUNTERS.watcherCount++] = watcher;
    return true;
}

static i32 CounterWatchers(void)
{
    return (i32)COUNTERS.watcherCount;
}

// a watcher whose plugin stopped runs nothing any more, so it is released, and leaves its room to others (OpenECS DESIGN 10.4)
static void CounterPluginsChanged(void *data, const char *name, const ECSValue *value)
{
    (void)data;
    (void)name;
    (void)value;
    usz kept = 0;

    for (usz i = 0; i < COUNTERS.watcherCount; i++)
    {
        if (ECSService_IsGone((ECSFunction)COUNTERS.watchers[i]))
        {
            ECSService_ReleaseCallback((ECSFunction)COUNTERS.watchers[i]);
        }
        else
        {
            COUNTERS.watchers[kept++] = COUNTERS.watchers[i];
        }
    }

    COUNTERS.watcherCount = kept;
}

// a kept callback is released once it is no longer called: one that a Lua function gave is freed then
// the plugin may start again in this run, and a system may keep its library, with its variables, in memory, so they are emptied (OpenECS DESIGN 9.7)
static void CounterDestroy(void *data)
{
    (void)data;

    for (usz i = 0; i < COUNTERS.watcherCount; i++)
    {
        ECSService_ReleaseCallback((ECSFunction)COUNTERS.watchers[i]);
    }

    ECSEvent_Unsubscribe(&COUNTERS.pluginsChanged);
    memset(&COUNTERS, 0, sizeof(COUNTERS));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    COUNTERS.plugin = plugin;
    const ECSPluginDesc desc = {.Destroy = CounterDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSEvent_Subscribe(plugin, &COUNTERS.pluginsChanged, "ecs.pluginsChanged", CounterPluginsChanged, nullptr));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "watchers", (ECSFunction)CounterWatchers, "int()", "Gives how many functions watch the counters"));

    // the signature tells the core how to pass the arguments: the result's type, then each parameter's type and name
    // the function is cast to ECSFunction, the type of any function; the signature says its real type
    // a function that can fail says why in "out string error", its last parameter
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "add", (ECSFunction)CounterAdd, "int(string name, int amount, out string error)", "Adds to a named counter, and gives its new value"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "get", (ECSFunction)CounterGet, "int(string name)", "Gives a named counter's value"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "folder", (ECSFunction)CounterFolder, "string()", "Gives the tool's data folder"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "program", (ECSFunction)CounterProgram, "string()", "Gives the program's folder, and opens a web page"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "examples", (ECSFunction)CounterExamples, "string()", "Gives the folder of the examples"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "fresh", (ECSFunction)CounterFresh, "bool()", "Tells whether OpenECS runs fresh"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "test", (ECSFunction)CounterTest, "bool()", "Tells whether a test runs the tool"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "focused", (ECSFunction)CounterFocused, "bool()", "Tells whether a window of the tool has the focus"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "tool", (ECSFunction)CounterTool, "string()", "Gives the tool's name, version and id"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "watch", (ECSFunction)CounterWatch, "bool(keep fn<void(string name, int value)> watcher, out string error)", "Calls a function with each change of a counter, until the program exits"));
    return SHUResult_Ok;
}

// Calls a Lua plugin's function from C. C gets a Lua function as a C function pointer of its signature.

#include "OpenECS.h"

/// @brief tally.addTo, in C: int(string name, int amount, out string error).
typedef i32 (*BonusAddToFunction)(const char *name, i32 amount, const char **retError);

/// @brief What tally.watchSwitch keeps: void(bool on), and the function itself: void(keep fn<void(bool on)> watcher).
typedef void (*BonusWatcherFunction)(bool on);
typedef void (*BonusWatchFunction)(BonusWatcherFunction watcher);

static struct
{
    ECSPlugin plugin;
    BonusAddToFunction addTo;
    i32 heard; // how often the switch was used since bonus started
} BONUS = {0};

static void BonusHear(bool on)
{
    (void)on;
    BONUS.heard++;
}

static i32 BonusHeard(void)
{
    return BONUS.heard;
}

static void BonusGive(void)
{
    const char *error = nullptr;

    // the Lua function fails as a C one does: when it works, error is nullptr
    if (BONUS.addTo("clicks", 10, &error) == 0 && error != nullptr)
    {
        ECS_Log(BONUS.plugin, ECSLogLevel_Warning, "No bonus: %s", error);
    }
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    // the plugin may start again in this run, with its variables still in memory
    BONUS.plugin = plugin;
    BONUS.heard = 0;
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));

    // a plugin looks up the functions of the plugins its manifest depends on, by name and the signature it expects
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&BONUS.addTo, "tally.addTo", "int(string, int, out string)"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "give", (ECSFunction)BonusGive, "void()", "Adds 10 clicks"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "heard", (ECSFunction)BonusHeard, "int()", "Gives how often the switch was used since bonus started"));

    // tally gives this function on to the switch, which calls it as long as bonus and tally run
    BonusWatchFunction watch = nullptr;
    SHU_ReturnResult(ECSService_GetFunction(plugin, (ECSFunction *)&watch, "tally.watchSwitch", "void(keep fn<void(bool)>)"));
    watch(BonusHear);
    return SHUResult_Ok;
}

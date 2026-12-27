// A counter with no panel, whose keys for the whole tool are the stepper's too: two plugins that bind one key for the whole tool are an error,
// and neither runs until the preset or the user's settings bind the key, as preset.lua does for Ctrl+Q. In C, as keys work there as in Lua.

#include "OpenECS.h"

static struct
{
    ECSPlugin plugin;
    i32 counted;
} RIVAL = {0};

static void RivalCount(void)
{
    RIVAL.counted++;
}

static i32 RivalCounted(void)
{
    return RIVAL.counted;
}

/// @brief Takes a key for its own function, in the user's settings, whose keys win over the preset's and the plugins', or lets go of it again. The list
/// of keys, Alt+W, then K, changes keys in the same way.
/// @param forTool Whether it is for this tool alone, whose keys win over the user's for every tool.
static void RivalTake(const char *key, bool taken, bool forTool)
{
    // a function's name binds the key; nil, which a new value holds, takes the user's binding away
    ECSValue *function = nullptr;

    if (ECSValue_Create(&function) || (taken && ECSValue_SetString(function, "rival.count")) || (forTool ? ECSKey_SetForTool : ECSKey_Set)(nullptr, key, function))
    {
        ECS_LogWarn(RIVAL.plugin, "The key is not changed.");
    }

    ECSValue_Destroy(&function);
}

/// @brief Gives a text as a panel or a message would show it: with the key of each function that it names in braces.
static const char *RivalSay(const char *text)
{
    return ECSKey_GetText(text);
}

/// @brief Gives keys as the user's keyboard labels them, such as "Ctrl+-" for "Ctrl+/" on a German one.
static const char *RivalLabel(const char *keys)
{
    return ECSKey_GetLabel(keys);
}

/// @brief Asks for the next key press for the focused panel, which gets it as an event, whatever the key runs.
static void RivalAsk(ECSPanel panel)
{
    ECSPanel_TakeNextKey(panel, true);
}

/// @brief Tells what a press of a key runs now where a key of a scope works: the names of the functions, each with the scope of its binding, in retUses; an empty scope is the whole tool.
static void RivalUses(const char *scope, const char *key, ECSValue *retUses)
{
    ECSValue *uses = nullptr;
    ECSValue_SetTable(retUses);

    if (ECSValue_Create(&uses) || ECSKey_ListUses(scope[0] != '\0' ? scope : nullptr, key, uses))
    {
        ECS_LogWarn(RIVAL.plugin, "What the key runs cannot be told.");
    }

    for (usz i = 0; i < ECSValue_GetListCount(uses); i++)
    {
        // a binding is a table, as ECSKey_List gives it; one for the whole tool has no scope
        const ECSValue *binding = ECSValue_GetListItem(uses, i);
        ECSValue *place = nullptr;

        if (ECSValue_SetTableField(retUses, ECSValue_GetString(ECSValue_GetTableField(binding, "function"), ""), &place) ||
            ECSValue_SetString(place, ECSValue_GetString(ECSValue_GetTableField(binding, "scope"), "everywhere")))
        {
            ECS_LogWarn(RIVAL.plugin, "A function of the key is left out.");
        }
    }

    ECSValue_Destroy(&uses);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    RIVAL.plugin = plugin;
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "count", (ECSFunction)RivalCount, "void()", "Count once"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "counted", (ECSFunction)RivalCounted, "int()", "How many times it counted"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "take", (ECSFunction)RivalTake, "void(string key, bool taken, bool forTool)", "Take a key for counting, or let go of it, for every tool or for this one"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "say", (ECSFunction)RivalSay, "string(string text)", "Say a text, with the keys of the functions that it names"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "label", (ECSFunction)RivalLabel, "string(string keys)", "Give keys as the user's keyboard labels them"));

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "ask", (ECSFunction)RivalAsk, "void(handle<ecs.panel>)", "Give the next key to the focused panel"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "uses", (ECSFunction)RivalUses, "void(string scope, string key, out value uses)", "Tell what a key runs where a key of a scope works, by function"));

    // nullptr binds a key for the whole tool, below the preset and the user's settings; only to the plugin's own functions
    SHU_ReturnResult(ECSKey_Bind(plugin, nullptr, "F3", "rival.ask"));
    SHU_ReturnResult(ECSKey_Bind(plugin, nullptr, "Ctrl+R", "rival.count"));
    return ECSKey_Bind(plugin, nullptr, "Ctrl+Q", "rival.count");
}

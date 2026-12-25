// A list of guests in a setting, declared and read in C. Its function greets them one after another, by the greeter's own setting.

#include "OpenECS.h"

static struct
{
    ECSPlugin plugin;
    usz greeted; // how many guests were greeted
} GUESTS = {0};

static void GuestsGreetNext(void)
{
    // the setting's value in effect, whichever layer gives it; it is valid until the setting changes, so it is read again each time
    const ECSValue *names = ECSSetting_Get("guests_c.names");
    usz count = ECSValue_GetListCount(names);

    if (count == 0)
    {
        ECS_LogInfo(GUESTS.plugin, "There is no guest to greet.");
        return;
    }

    // a value set for the run stands above the user's, and no file keeps it
    if (ECSSetting_SetForRun("greeter.name", ECSValue_GetListItem(names, GUESTS.greeted++ % count)))
    {
        ECS_LogWarn(GUESTS.plugin, "The guest is not greeted.");
    }
}

/// @brief Greets the guest from now on, in this tool alone: the name goes into the user's settings file for the tool, and the run's value away.
static void GuestsKeep(void)
{
    if (ECSSetting_SetForTool("greeter.name", ECSSetting_Get("greeter.name")) || ECSSetting_SetForRun("greeter.name", nullptr))
    {
        ECS_LogWarn(GUESTS.plugin, "The guest is not kept.");
    }
}

/// @brief The setting's Check: it takes a list whose items are all names. Why it does not is a text that stays valid until the next call, here a constant.
static bool GuestsCheck(const ECSValue *value, void *data, const char **retWhy)
{
    (void)data;

    for (usz i = 0; i < ECSValue_GetListCount(value); i++)
    {
        const char *name = ECSValue_GetString(ECSValue_GetListItem(value, i), "");

        if (name[0] == '\0')
        {
            *retWhy = "every guest needs a name";
            return false;
        }
    }

    return true;
}

/// @brief Makes the names that the setting has by default. A list or a table is a value (ECSValue), and the other types have a field each in
/// ECSSettingDesc, such as defaultBool.
static SHUResult GuestsAddNames(ECSValue *names)
{
    static const char *const NAMES[] = {"Ada", "Grace", "Katherine"};

    for (usz i = 0; i < sizeof(NAMES) / sizeof(NAMES[0]); i++)
    {
        ECSValue *name = nullptr;
        SHU_ReturnResult(ECSValue_AddListItem(names, &name));
        SHU_ReturnResult(ECSValue_SetString(name, NAMES[i]));
    }

    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    GUESTS.plugin = plugin;

    // the core copies the default, so it goes once the setting is declared
    ECSValue *names = nullptr;
    SHU_ReturnResult(ECSValue_Create(&names));
    SHU_ReturnResult(GuestsAddNames(names), ECSValue_Destroy(&names););
    SHUResult declared = ECSSetting_Declare(plugin, &(ECSSettingDesc){.name = "names", .type = ECSSettingType_List, .description = "Whom N greets, one after another", .defaultValue = names, .Check = GuestsCheck});
    ECSValue_Destroy(&names);
    SHU_ReturnResult(declared);

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "greetNext", (ECSFunction)GuestsGreetNext, "void()", "Greet the next guest"));
    return ECSService_RegisterFunction(plugin, "keep", (ECSFunction)GuestsKeep, "void()", "Greet this guest from now on, in this tool");
}

// The runner's side of the console in C: it adds an entry with links, as ../runner does in Lua. console's header gives its functions, and the
// function that a click on a link calls is a C function, which console keeps with the entry (OpenECS DESIGN 10.4); the build writes the header with
// the standard plugins'.

#include "OpenECS.h"
#include "console.h"

static struct
{
    ConsoleFunctions console;
    i32 followed; // the robot whose link was clicked last, since the last entry
} RUNNER = {0};

// a click on a link gives what the link holds as its link: here a robot's number
static void RunnerFollow(const ECSValue *link)
{
    RUNNER.followed = (i32)ECSValue_GetInteger(link, 0);
}

static SHUResult RunnerAddLink(ECSValue *links, const char *text, const char *tooltip, i32 robot)
{
    ECSValue *item = nullptr;
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_AddListItem(links, &item));
    ECSValue_SetTable(item);
    SHU_ReturnResult(ECSValue_SetTableField(item, "text", &field));
    SHU_ReturnResult(ECSValue_SetString(field, text));
    SHU_ReturnResult(ECSValue_SetTableField(item, "tooltip", &field));
    SHU_ReturnResult(ECSValue_SetString(field, tooltip));
    SHU_ReturnResult(ECSValue_SetTableField(item, "link", &field));
    ECSValue_SetInteger(field, robot);
    return SHUResult_Ok;
}

static void RunnerAdd(void)
{
    ECSValue *links = nullptr;
    RUNNER.followed = 0;

    if (ECSValue_Create(&links) != SHUResult_Ok)
    {
        return;
    }

    ECSValue_SetTable(links);

    if (RunnerAddLink(links, "Robot 7", "Show the robot that hit another", 7) == SHUResult_Ok && RunnerAddLink(links, "Robot 9", "Show the robot that was hit", 9) == SHUResult_Ok)
    {
        RUNNER.console.add("Two robots met.", "warn", links, "robots", RunnerFollow);
    }

    ECSValue_Destroy(&links);
}

static i32 RunnerFollowed(void)
{
    return RUNNER.followed;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ConsoleFunctions_Get(plugin, &RUNNER.console));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "add", (ECSFunction)RunnerAdd, "void()", "Add an entry with a link to each of two robots"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "followed", (ECSFunction)RunnerFollowed, "int()", "Give the number of the robot whose link was clicked since the last entry, or 0"));
    return SHUResult_Ok;
}

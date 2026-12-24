// What the asks plugin asks for, in C: what would show something gives SHUResult_ErrPrivileges without windows (OpenECS DESIGN 13.6).

#include "OpenECS.h"

#include <stdio.h>

static ECSPlugin PLUGIN;

/// @brief A panel's state, which holds nothing: the core keeps its address only.
static bool STATE;

static SHUResult AsksCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)panel;
    (void)savedState;
    (void)version;
    *retState = &STATE;
    return SHUResult_Ok;
}

static void AsksDestroy(void *data)
{
    (void)data;
}

static void AsksDraw(void *data, ECSSurface *surface, f64 seconds)
{
    (void)data;
    (void)surface;
    (void)seconds;
}

static void AsksDone(void *data, const char *const *files, usz count)
{
    (void)data;
    (void)files;
    (void)count;
}

static void AsksWrite(const char *what, SHUResult result)
{
    printf("c: %s: %s\n", what, SHUResult_String(result));
}

// the asks plugin quits the run in the same pass of the loop, after its own questions
static void AsksAsk(void *data)
{
    (void)data;

    if (!ECSApp_IsHeadless())
    {
        return;
    }

    static const char *const BUTTONS[] = {"Yes", "No"};
    const ECSDialogDesc dialog = {.type = ECSDialogType_OpenFile, .Done = AsksDone};
    ECSPanel panel = nullptr;
    usz button = 0;
    AsksWrite("a panel", ECSLayout_Open(PLUGIN, &panel, "asks_c.panel", nullptr, nullptr, ECSZone_Center));
    AsksWrite("a file dialog", ECSDialog_Show(PLUGIN, &dialog));
    AsksWrite("a message", ECSDialog_ShowMessage("Asks", "Go on?", BUTTONS, 2, &button));
    AsksWrite("a session", ECSSession_Save("asks.session.lua"));
    AsksWrite("a preset", ECSSession_OpenPreset("launcher"));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PLUGIN = plugin;
    const ECSPanelTypeDesc panel = {.name = "panel", .title = "Asks in C", .Create = AsksCreate, .Destroy = AsksDestroy, .Draw = AsksDraw};
    SHU_ReturnResult(ECSPanelType_Register(plugin, &panel));

    // the plugins start before the tool has its panels, so the first timer asks, which runs once the tool has started
    ECSTimer timer = nullptr;
    return ECSTimer_Start(plugin, &timer, 0.0, false, AsksAsk, nullptr);
}

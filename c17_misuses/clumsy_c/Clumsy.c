// Mistakes in what a plugin gives the core, in C. The core says what is wrong with each, in the log, and the function gives nothing, or
// SHUResult_ErrAssertion. C code cannot be stopped, so it runs on to the end of its callback; then the core disables the plugin.

#include "OpenECS.h"

static ECSPlugin PLUGIN = nullptr;

// the panel is there to show what the core says once the plugin is disabled
static SHUResult ClumsyCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)panel;
    (void)savedState;
    (void)version;
    *retState = nullptr;
    return SHUResult_Ok;
}

static void ClumsyDestroy(void *state)
{
    (void)state;
}

static void ClumsyDraw(void *state, ECSSurface *surface, f64 seconds)
{
    (void)state;
    (void)seconds;
    ECSSurface_Fill(surface, 0, 0, surface->width, surface->height, 0xFF5E81AC);
}

static void ClumsyTick(void *data)
{
    (void)data;
}

static void ClumsyHear(void *data, const char *name, const ECSValue *value)
{
    (void)data;
    (void)name;
    (void)value;
}

/// @brief Logs a mistake that the core took: each function here must say that it is a misuse.
static void ClumsyExpect(const char *mistake, SHUResult result)
{
    if (result != SHUResult_ErrAssertion)
    {
        ECS_LogError(PLUGIN, "The core takes %s for nothing.", mistake);
    }
}

// what must be there is nullptr
static void ClumsyForget(void)
{
    ECSTimer timer = nullptr;
    ECSSubscription subscription = nullptr;
    const ECSDialogDesc dialog = {.type = ECSDialogType_OpenFile};

    ClumsyExpect("a timer without a function", ECSTimer_Start(PLUGIN, &timer, 1.0, false, nullptr, nullptr));
    ClumsyExpect("a timer without a place for its handle", ECSTimer_Start(PLUGIN, nullptr, 1.0, false, ClumsyTick, nullptr));
    ClumsyExpect("a subscription to no event", ECSEvent_Subscribe(PLUGIN, &subscription, nullptr, ClumsyHear, nullptr));
    ClumsyExpect("a panel type without a description", ECSPanelType_Register(PLUGIN, nullptr));
    ClumsyExpect("a plugin without a description", ECSPlugin_Register(PLUGIN, nullptr));
    ClumsyExpect("a file dialog that tells nobody", ECSDialog_Show(PLUGIN, &dialog));
    ClumsyExpect("enabling no plugin", ECSPlugins_Enable(nullptr));
}

// what is there does not fit
static void ClumsyMistake(void)
{
    ECSTimer timer = nullptr;
    const ECSSettingDesc unknown = {.name = "color", .type = (ECSSettingType)99};
    const ECSSettingDesc choice = {.name = "look", .type = ECSSettingType_Choice};
    const ECSSettingDesc grid = {.name = "grid", .type = ECSSettingType_Bool};

    ClumsyExpect("a timer that repeats without end at once", ECSTimer_Start(PLUGIN, &timer, 0.0, true, ClumsyTick, nullptr));
    ClumsyExpect("a setting of no type", ECSSetting_Declare(PLUGIN, &unknown));
    ClumsyExpect("a choice of nothing", ECSSetting_Declare(PLUGIN, &choice));
    ClumsyExpect("a second setting of a name", ECSSetting_Declare(PLUGIN, &grid));

    // functions that give no SHUResult give nothing
    ECSWorkspace_Switch(11);

    if (ECSWorkspace_GetName(0) != nullptr)
    {
        ECS_LogError(PLUGIN, "Workspace 0 has a name.");
    }
}

static void ClumsyMakeMistakes(void)
{
    ClumsyForget();
    ClumsyMistake();
}

// runs on a worker thread, where only the functions that say Thread-safe may be called; ECS_RunOnMainThread runs the others where they belong
static void ClumsyWork(void *data)
{
    (void)data;

    if (ECSWorkspace_GetCount() != 0)
    {
        ECS_LogError(PLUGIN, "The core counts the workspaces on another thread.");
    }
}

static void ClumsyWorkElsewhere(void)
{
    if (ECS_RunInBackground(PLUGIN, ClumsyWork, nullptr, nullptr))
    {
        ECS_LogWarn(PLUGIN, "The work does not start.");
    }
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PLUGIN = plugin;

    const ECSSettingDesc grid = {.name = "grid", .type = ECSSettingType_Bool, .description = "Nothing reads it; it is there for the second one of its name", .defaultBool = true};
    SHU_ReturnResult(ECSSetting_Declare(plugin, &grid));
    const ECSPanelTypeDesc view = {.name = "view", .title = "Clumsy in C", .Create = ClumsyCreate, .Destroy = ClumsyDestroy, .Draw = ClumsyDraw};
    SHU_ReturnResult(ECSPanelType_Register(plugin, &view));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "makeMistakes", (ECSFunction)ClumsyMakeMistakes, "void()", "Make every mistake, which disables the plugin"));
    return ECSService_RegisterFunction(plugin, "workElsewhere", (ECSFunction)ClumsyWorkElsewhere, "void()", "Count the workspaces on another thread, which disables the plugin");
}

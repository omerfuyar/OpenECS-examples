// Mistakes in what a plugin gives the core, in C. The core says what is wrong with each, in the log, and the function gives nothing, or
// SHUResult_ErrAssertion. C code cannot be stopped, so it runs on to the end of its callback; then the core disables the plugin.

#include "OpenECS.h"

#include <stdatomic.h>
#include <time.h>

static ECSPlugin PLUGIN = nullptr;
static ECSPanel VIEW = nullptr;   // the plugin's panel that is there from the start
static ECSValue *COUNT = nullptr; // a number that only the main thread may read

typedef void (*ClumsyToldFunction)(void);
static ClumsyToldFunction TOLD = nullptr; // the function that waits for its call

static bool WORKING = false;       // the work until the panel closes has started
static atomic_bool CLOSED = false; // the panel is closed, which the work on another thread reads

// the panel is there to show what the core says once the plugin is disabled
static SHUResult ClumsyCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    VIEW = panel;
    *retState = nullptr;
    return SHUResult_Ok;
}

// the core never tells it the answer, as no dialog opens
static void ClumsyAnswered(void *data, const char *const *files, usz count)
{
    (void)data;
    (void)files;
    (void)count;
}

// makes a mistake as it opens
static SHUResult ClumsyCreateBroken(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    ECSWorkspace_Switch(12);
    return ClumsyCreate(panel, savedState, version, retState);
}

static void ClumsyDestroyBroken(void *state)
{
    (void)state;
}

static void ClumsyDestroy(void *state)
{
    (void)state;
    atomic_store(&CLOSED, true);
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

    // one of a list's items is missing
    const ECSDialogFilter filters[] = {{"Images", nullptr}};
    const ECSDialogDesc images = {.type = ECSDialogType_OpenFile, .filters = filters, .filterCount = 1, .Done = ClumsyAnswered};
    const char *const buttons[] = {"Yes", nullptr};
    const char *const types[] = {nullptr};
    usz button = 0;

    ClumsyExpect("a filter without endings", ECSDialog_Show(PLUGIN, &images));
    ClumsyExpect("a button without a label", ECSDialog_ShowMessage("Mistakes", "Make another?", buttons, 2, &button));
    ClumsyExpect("drops of no type", ECSPanel_AcceptDrops(VIEW, types, 1));
}

// what is there does not fit
static void ClumsyMistake(void)
{
    ECSTimer timer = nullptr;
    const ECSSettingDesc unknown = {.name = "color", .type = (ECSSettingType)99};
    const ECSSettingDesc choice = {.name = "look", .type = ECSSettingType_Choice};
    const ECSSettingDesc grid = {.name = "grid", .type = ECSSettingType_Bool};
    const u32 code[1] = {0};
    const ECSGpuShaderDesc shader = {.stage = ECSGpuStage_Fragment, .code = ECSGpuShaderCode_Spirv, .bytes = {code, sizeof(code)}, .samplerCount = 2};
    ECSGpuBuffer buffer = nullptr;
    ECSGpuShader made = nullptr;

    ClumsyExpect("a timer that repeats without end at once", ECSTimer_Start(PLUGIN, &timer, 0.0, true, ClumsyTick, nullptr));
    ClumsyExpect("a file dialog of no type", ECSDialog_Show(PLUGIN, &(ECSDialogDesc){.type = (ECSDialogType)9, .Done = ClumsyAnswered}));
    ClumsyExpect("a setting of no type", ECSSetting_Declare(PLUGIN, &unknown));
    ClumsyExpect("a choice of nothing", ECSSetting_Declare(PLUGIN, &choice));
    ClumsyExpect("a second setting of a name", ECSSetting_Declare(PLUGIN, &grid));
    ClumsyExpect("a function that is offered before it is registered", ECSService_OfferOutside(PLUGIN, "count"));
    ClumsyExpect("a part of an index", ECSGpu_CreateBuffer(PLUGIN, &buffer, ECSGpuBufferUsage_Indices, (SHUSliceView){code, 3}, nullptr));
    ClumsyExpect("a shader of two textures", ECSGpu_CreateShader(PLUGIN, &made, &shader, nullptr));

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

// the mistake of the panel that opens is the panel's alone, so this function, and the Lua code that calls it, go on
static bool ClumsyOpenBroken(void)
{
    ECSPanel panel = nullptr;
    return !ECSLayout_Open(PLUGIN, &panel, "clumsy_c.broken", nullptr, nullptr, ECSZone_Right);
}

// runs on a worker thread, where only the functions that say Thread-safe may be called; ECS_RunOnMainThread runs the others where they belong
static void ClumsyWork(void *data)
{
    // a value is the main thread's too: what the work needs of it is read before the work starts, and given as the work's data
    if (data != nullptr && ECSValue_GetInteger(data, 0) != 0)
    {
        ECS_LogError(PLUGIN, "The core reads a value on another thread.");
    }

    if (data == nullptr && ECSWorkspace_GetCount() != 0)
    {
        ECS_LogError(PLUGIN, "The core counts the workspaces on another thread.");
    }
}

static void ClumsyWorkElsewhere(bool value)
{
    if (ECS_RunInBackground(PLUGIN, ClumsyWork, nullptr, value ? COUNT : nullptr))
    {
        ECS_LogWarn(PLUGIN, "The work does not start.");
    }
}

static void ClumsyStarted(void *data)
{
    (void)data;
    WORKING = true;
}

// makes its mistake while the program quits, which closes the panels, then waits for the work that runs
static void ClumsyWorkWhileOpen(void *data)
{
    if (ECS_RunOnMainThread(ClumsyStarted, nullptr))
    {
        ECS_LogWarn(PLUGIN, "The work cannot say that it started.");
    }

    // a panel that stays open holds the program for ten seconds at most
    clock_t start = clock();

    while (!atomic_load(&CLOSED) && clock() - start < 10 * CLOCKS_PER_SEC)
    {
    }

    ClumsyWork(data);
}

static void ClumsyWorkUntilQuit(void)
{
    if (ECS_RunInBackground(PLUGIN, ClumsyWorkWhileOpen, nullptr, nullptr))
    {
        ECS_LogWarn(PLUGIN, "The work does not start.");
    }
}

static bool ClumsyIsWorking(void)
{
    return WORKING;
}

static void ClumsyTell(void *data)
{
    (void)data;
    ClumsyToldFunction Told = TOLD;
    TOLD = nullptr;
    Told();
    ECSService_ReleaseCallback((ECSFunction)Told);
}

// calls a function that another plugin gives, from a timer of this one's: what the function misuses is the other plugin's mistake
static void ClumsyTellLater(ClumsyToldFunction Told)
{
    ECSTimer timer = nullptr;
    TOLD = Told;

    if (ECSTimer_Start(PLUGIN, &timer, 0.0, false, ClumsyTell, nullptr))
    {
        ECS_LogWarn(PLUGIN, "The function is not called.");
    }
}

static void ClumsyFree(void *data)
{
    (void)data;
    ECSValue_Destroy(&COUNT);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PLUGIN = plugin;
    SHU_ReturnResult(ECSValue_Create(&COUNT));
    ECSValue_SetInteger(COUNT, 3);
    SHU_ReturnResult(ECSPlugin_Register(plugin, &(ECSPluginDesc){.Destroy = ClumsyFree}));

    const ECSSettingDesc grid = {.name = "grid", .type = ECSSettingType_Bool, .description = "Nothing reads it; it is there for the second one of its name", .defaultBool = true};
    SHU_ReturnResult(ECSSetting_Declare(plugin, &grid));
    const ECSPanelTypeDesc view = {.name = "view", .title = "Clumsy in C", .Create = ClumsyCreate, .Destroy = ClumsyDestroy, .Draw = ClumsyDraw};
    SHU_ReturnResult(ECSPanelType_Register(plugin, &view));
    const ECSPanelTypeDesc broken = {.name = "broken", .title = "Broken", .Create = ClumsyCreateBroken, .Destroy = ClumsyDestroyBroken, .Draw = ClumsyDraw};
    SHU_ReturnResult(ECSPanelType_Register(plugin, &broken));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "makeMistakes", (ECSFunction)ClumsyMakeMistakes, "void()", "Make every mistake, which disables the plugin"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "workElsewhere", (ECSFunction)ClumsyWorkElsewhere, "void(bool value)", "Count the workspaces, or read a value, on another thread, which disables the plugin"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "workUntilQuit", (ECSFunction)ClumsyWorkUntilQuit, "void()", "Work on another thread until the panel closes, then count the workspaces there"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "openBroken", (ECSFunction)ClumsyOpenBroken, "bool()", "Open a panel that makes a mistake as it opens\n@return Whether it is there"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "tellLater", (ECSFunction)ClumsyTellLater, "void(keep fn<void()> told)", "Call a function once the call returned"));
    return ECSService_RegisterFunction(plugin, "isWorking", (ECSFunction)ClumsyIsWorking, "bool()", "Whether the work until the panel closes has started");
}

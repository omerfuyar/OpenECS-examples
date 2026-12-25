// Calls what a tool offers outside it, as a server in C would (OpenECS DESIGN 10.12). It needs no dependency on the plugins of the functions, as whoever
// is outside names them.

#include "OpenECS.h"

#include <stdlib.h>

/// @brief Gets what a call gave, or why it failed: void(value result, string error).
typedef void (*RemoteAnswerFunction)(const ECSValue *result, const char *error);

static struct
{
    ECSPlugin plugin;
    ECSValue *offered; // what the last call of list gave
} REMOTE = {0};

/// @brief Who waits for a call's end.
typedef struct RemoteCall
{
    RemoteAnswerFunction Answer;
} RemoteCall;

/// @brief Runs once for each call, whatever becomes of it, so it frees what the call holds.
static void RemoteDone(void *data, const ECSValue *result, const char *error)
{
    RemoteCall *call = data;
    call->Answer(result, error);
    ECSService_ReleaseCallback((ECSFunction)call->Answer);
    free(call);
}

static void RemoteCallOffered(const char *name, const ECSValue *arguments, RemoteAnswerFunction Answer)
{
    RemoteCall *call = malloc(sizeof(RemoteCall));

    if (call != nullptr)
    {
        *call = (RemoteCall){.Answer = Answer};
        ECSService_CallOffered(REMOTE.plugin, name, arguments, RemoteDone, call);
    }
}

static const ECSValue *RemoteList(void)
{
    return ECSService_ListOffered(REMOTE.offered) == SHUResult_Ok ? REMOTE.offered : nullptr;
}

static void RemoteDestroy(void *data)
{
    (void)data;
    ECSValue_Destroy(&REMOTE.offered);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    REMOTE.plugin = plugin;
    const ECSPluginDesc desc = {.Destroy = RemoteDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSValue_Create(&REMOTE.offered));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "list", (ECSFunction)RemoteList, "value<ecs.OfferedFunction[]>()", "Gives the functions that the tool offers"));
    return ECSService_RegisterFunction(plugin, "call", (ECSFunction)RemoteCallOffered, "void(string name, value arguments, keep fn<void(value result, string error)> done)", "Calls an offered function with arguments, a list or a table by their names");
}

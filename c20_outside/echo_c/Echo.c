// Offered functions in C that give back what they get, of every type that comes from outside, and that end in each way, for test_types.lua and test_call.lua.

#include "OpenECS.h"

#include <stdio.h>
#include <string.h>

#define ECHO_TYPES "bool on, int count, int64 big, float ratio, double exact, color tint, string text, buffer bytes, value any, struct<echo_c.point> point"

typedef struct EchoPoint
{
    f32 x;
    f32 y;
    i32 marks[2];
} EchoPoint;

typedef void (*EchoBackFunction)(bool isOn, i32 count, i64 big, f32 ratio, f64 exact, ECSColor tint, const char *text, SHUSlice bytes, const ECSValue *any, const EchoPoint *point, const char *error);
typedef void (*EchoFinishFunction)(const char *way, const char *error);

static struct
{
    ECSPlugin plugin;
    EchoFinishFunction waiting; // the done of a call that has not ended, which answer calls
    char text[64];              // what the last call of measure gave
} ECHO = {0};

static void EchoBack(bool isOn, i32 count, i64 big, f32 ratio, f64 exact, ECSColor tint, const char *text, SHUSlice bytes, const ECSValue *any, const EchoPoint *point, EchoBackFunction Done)
{
    Done(isOn, count, big, ratio, exact, tint, text, bytes, any, point, nullptr);
    ECSService_ReleaseCallback((ECSFunction)Done);
}

static const char *EchoMeasure(const char *text, const ECSValue *suffix, i32 *retLength, EchoPoint *retHalf)
{
    snprintf(ECHO.text, sizeof(ECHO.text), "%s%s", text, ECSValue_GetString(suffix, ""));
    *retLength = (i32)strlen(ECHO.text);
    *retHalf = (EchoPoint){(f32)*retLength / 2.0f, 0.5f, {1, 2}};
    return ECHO.text;
}

// the bytes are the caller's, who still has them once the function returns
static SHUSlice EchoBytes(SHUSlice bytes)
{
    return bytes;
}

static void EchoFinish(const char *way, EchoFinishFunction Done, const char **retError)
{
    *retError = nullptr;

    if (strcmp(way, "later") == 0)
    {
        ECHO.waiting = Done;
        return;
    }

    if (strcmp(way, "refuse") == 0)
    {
        ECS_Fail(ECHO.plugin, retError, "it does not start");
    }
    else if (strcmp(way, "misuse") == 0)
    {
        (void)ECS_Check(ECHO.plugin, false, "it is misused");
    }
    else if (strcmp(way, "fail") == 0)
    {
        Done(nullptr, "it failed");
    }
    else
    {
        Done(strcmp(way, "twice") == 0 ? "first" : way, nullptr);
        Done("second", nullptr);
    }

    ECSService_ReleaseCallback((ECSFunction)Done);
}

static void EchoAnswer(void)
{
    ECHO.waiting("late", nullptr);
    ECSService_ReleaseCallback((ECSFunction)ECHO.waiting);
    ECHO.waiting = nullptr;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    ECHO.plugin = plugin;
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSStruct_Register(plugin, "point", "float x, float y, int marks[2]"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "back", (ECSFunction)EchoBack, "void(" ECHO_TYPES ", keep fn<void(" ECHO_TYPES ", string error)> done)", "Gives back what it gets, of every type"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "measure", (ECSFunction)EchoMeasure, "string(string text, value<string?> suffix, out int length, out struct<echo_c.point> half)", "Gives a result and two outputs\n@param text Any text\n@param suffix What follows it\n@return The text with its suffix"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "bytes", (ECSFunction)EchoBytes, "buffer(buffer bytes)", "Gives back bytes"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "finish", (ECSFunction)EchoFinish, "void(string way, keep fn<void(string way, string error)> done, out string error)", "Ends its call in a way"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "answer", (ECSFunction)EchoAnswer, "void()", "Ends the call that waits"));

    SHU_ReturnResult(ECSService_OfferOutside(plugin, "back"));
    SHU_ReturnResult(ECSService_OfferOutside(plugin, "measure"));
    SHU_ReturnResult(ECSService_OfferOutside(plugin, "bytes"));
    return ECSService_OfferOutside(plugin, "finish");
}

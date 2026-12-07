// The kinds_c plugin: a kind of file of its own, lists, registered with fs from C, and fields and functions that it gives other plugins'
// kinds, as ../notes does in Lua (OpenECS-std DESIGN 10). fs's header gives its functions; the build writes it with the standard plugins' headers.

#include "OpenECS.h"
#include "fs.h"

#include <stdio.h>

static struct
{
    ECSPlugin plugin;
    FsFunctions fs;
    char opened[256]; // the last file that its open opened, by its path as fs gave it
} KINDS = {0};

// fs calls it at a double click on a list or an image in the files panel, with the file's path as the panel gives it; a kept callback of C
// stays the plugin's, so fs forgets it when the plugin stops (OpenECS DESIGN 10.4)
static void KindsOpen(const char *path)
{
    snprintf(KINDS.opened, sizeof(KINDS.opened), "%s", path);
}

// fs calls it at the files panel's New; a maker that fails gives why, which the panel shows
static bool KindsMake(const char *path, const char **retError)
{
    ECS_Fail(KINDS.plugin, retError, "lists are written by hand, not made as %s", path);
    return false;
}

static const char *KindsOpened(void)
{
    return KINDS.opened;
}

// a second opener for notes' kind, whose plugin gives one already: fs refuses it as a misuse, and the core disables this plugin, as C code
// cannot be stopped in the middle (OpenECS DESIGN 1.4); then fs forgets what the plugin registered and gave
static void KindsClash(void)
{
    KINDS.fs.extendKind("kinds_c", "notes", nullptr, KindsOpen, nullptr);
}

static SHUResult KindsSet(ECSValue *table, const char *name, const char *text)
{
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(table, name, &field));
    return ECSValue_SetString(field, text);
}

// a kind is a table, which C makes as a value: its name is the plugin's own, so the kind goes when the plugin stops; fields, to extend a kind,
// are a table too
static SHUResult KindsRegister(ECSValue *kind, ECSValue *fields)
{
    ECSValue *extensions = nullptr;
    ECSValue *ending = nullptr;
    SHU_ReturnResult(KindsSet(kind, "name", "kinds_c"));
    SHU_ReturnResult(KindsSet(kind, "label", "List"));
    SHU_ReturnResult(KindsSet(kind, "icon", "fileData"));
    SHU_ReturnResult(ECSValue_SetTableField(kind, "extensions", &extensions));
    SHU_ReturnResult(ECSValue_AddListItem(extensions, &ending));
    SHU_ReturnResult(ECSValue_SetString(ending, "list"));
    SHU_ReturnResult(KindsSet(fields, "color", "#98c379"));

    // the kind of lists, with the functions that open and make them; nullptr for a function that the kind has not
    KINDS.fs.registerKind(kind, KindsOpen, KindsMake);
    // notes' kind gets a colour, which it lacks, and image's kind an opener; each extension names the plugin that gives it
    KINDS.fs.extendKind("kinds_c", "notes", fields, nullptr, nullptr);
    KINDS.fs.extendKind("kinds_c", "image", nullptr, KindsOpen, nullptr);
    return SHUResult_Ok;
}

// a kind of files by their names, without extensions: a recipe is a file named RECIPE, in any case, under a folder kitchen/, wherever that is
static SHUResult KindsRegisterRecipe(ECSValue *kind)
{
    ECSValue *names = nullptr;
    ECSValue *name = nullptr;
    SHU_ReturnResult(KindsSet(kind, "name", "kinds_c.recipe"));
    SHU_ReturnResult(KindsSet(kind, "label", "Recipe"));
    SHU_ReturnResult(KindsSet(kind, "folder", "kitchen/"));
    SHU_ReturnResult(ECSValue_SetTableField(kind, "names", &names));
    SHU_ReturnResult(ECSValue_AddListItem(names, &name));
    SHU_ReturnResult(ECSValue_SetString(name, "RECIPE"));
    KINDS.fs.registerKind(kind, nullptr, nullptr);
    return SHUResult_Ok;
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    KINDS.plugin = plugin;
    const ECSPluginDesc desc = {0};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(FsFunctions_Get(plugin, &KINDS.fs));

    ECSValue *kind = nullptr;
    ECSValue *fields = nullptr;
    ECSValue *recipe = nullptr;
    SHUResult result = ECSValue_Create(&kind);
    result = result ? result : ECSValue_Create(&fields);
    result = result ? result : ECSValue_Create(&recipe);
    result = result ? result : KindsRegister(kind, fields);
    result = result ? result : KindsRegisterRecipe(recipe);
    ECSValue_Destroy(&kind);
    ECSValue_Destroy(&fields);
    ECSValue_Destroy(&recipe);
    SHU_ReturnResult(result);

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "opened", (ECSFunction)KindsOpened, "string()", "Gives the last file that the plugin's open opened, by its path as fs gave it"));
    return ECSService_RegisterFunction(plugin, "clash", (ECSFunction)KindsClash, "void()", "Gives notes' kind a second opener, which fs refuses");
}

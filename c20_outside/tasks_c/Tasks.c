// A to-do list whose functions a script, or another program, uses too, as the tasks plugin's, in C: ECSService_OfferOutside offers a registered function
// outside the tool (OpenECS DESIGN 10.12). What such a function takes and gives is data with names, which any program can write. Its arguments come from
// anybody, so it says why it fails with ECS_Fail, where a function that only plugins call checks them with ECS_Check.

#include "ui.h" // ui's functions and macros; it includes OpenECS.h

#include <ctype.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define TASKS_MAX 64
#define TASKS_TEXT 128

/// @brief ui's functions, and what the macros describe into.
static Ui UI_PLUGIN;

/// @brief A day, laid out as the fields of the struct type tasks_c.date.
typedef struct TasksDate
{
    i32 year;
    i32 month;
    i32 day;
} TasksDate;

typedef struct Task
{
    i32 number;
    char text[TASKS_TEXT];
    bool urgent;
    TasksDate due; // its month is 0 for a task without a day
} Task;

/// @brief An open panel, which each change draws again.
typedef struct TasksPanel
{
    ECSPanel panel;
    struct TasksPanel *next;
} TasksPanel;

/// @brief Gets the number of tasks that a file holds, or why it holds none: void(int count, string error).
typedef void (*TasksSavedFunction)(i32 count, const char *error);

/// @brief A file to write, for a thread of the pool.
typedef struct TasksFile
{
    char *path;
    char *text;
    i32 count;
    char why[128]; // why the file is not written, or empty
    TasksSavedFunction Done;
} TasksFile;

static struct
{
    ECSPlugin plugin;
    Task tasks[TASKS_MAX];
    usz count;
    i32 lastNumber;
    char typed[TASKS_TEXT]; // the text of a new task
    ECSValue *list;         // what the last call of list gave
    TasksPanel *panels;
} TASKS = {0};

static void TasksChanged(void)
{
    for (const TasksPanel *open = TASKS.panels; open != nullptr; open = open->next)
    {
        ECSPanel_Redraw(open->panel);
    }
}

static i32 TasksAdd(const char *text, bool urgent, const char **retError)
{
    *retError = nullptr;

    while (isspace((unsigned char)*text))
    {
        text++;
    }

    if (*text == '\0')
    {
        ECS_Fail(TASKS.plugin, retError, "a task needs a text");
        return 0;
    }

    if (TASKS.count == TASKS_MAX)
    {
        ECS_Fail(TASKS.plugin, retError, "the list holds %d tasks already", TASKS_MAX);
        return 0;
    }

    Task *task = &TASKS.tasks[TASKS.count++];
    *task = (Task){.number = ++TASKS.lastNumber, .urgent = urgent};
    snprintf(task->text, sizeof(task->text), "%s", text);
    TasksChanged();
    return task->number;
}

// a struct comes by its pointer; the core made it from the table that the call gave
static void TasksSetDue(i32 number, const TasksDate *due, const char **retError)
{
    *retError = nullptr;

    if (due->month < 1 || due->month > 12 || due->day < 1 || due->day > 31)
    {
        ECS_Fail(TASKS.plugin, retError, "no month %d has a day %d", due->month, due->day);
        return;
    }

    for (usz i = 0; i < TASKS.count; i++)
    {
        if (TASKS.tasks[i].number == number)
        {
            TASKS.tasks[i].due = *due;
            TasksChanged();
            return;
        }
    }

    ECS_Fail(TASKS.plugin, retError, "no task has the number %d", number);
}

/// @brief Adds a day to a task's table: a struct in a value is a table of its fields.
static SHUResult TasksWriteDate(ECSValue *task, const TasksDate *date)
{
    const char *const names[] = {"year", "month", "day"};
    const i32 values[] = {date->year, date->month, date->day};
    ECSValue *due = nullptr;
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_SetTableField(task, "due", &due));

    for (usz i = 0; i < 3; i++)
    {
        SHU_ReturnResult(ECSValue_SetTableField(due, names[i], &field));
        ECSValue_SetInteger(field, values[i]);
    }

    return SHUResult_Ok;
}

static SHUResult TasksWrite(ECSValue *list, const Task *task)
{
    ECSValue *entry = nullptr;
    ECSValue *field = nullptr;
    SHU_ReturnResult(ECSValue_AddListItem(list, &entry));
    SHU_ReturnResult(ECSValue_SetTableField(entry, "number", &field));
    ECSValue_SetInteger(field, task->number);
    SHU_ReturnResult(ECSValue_SetTableField(entry, "text", &field));
    SHU_ReturnResult(ECSValue_SetString(field, task->text));
    SHU_ReturnResult(ECSValue_SetTableField(entry, "urgent", &field));
    ECSValue_SetBool(field, task->urgent);
    return task->due.month > 0 ? TasksWriteDate(entry, &task->due) : SHUResult_Ok;
}

// the plugin keeps the value that it gives, until the next call
static const ECSValue *TasksList(void)
{
    ECSValue_SetTable(TASKS.list);

    for (usz i = 0; i < TASKS.count; i++)
    {
        if (TasksWrite(TASKS.list, &TASKS.tasks[i]))
        {
            ECS_LogError(TASKS.plugin, "The list of tasks is not complete: out of memory.");
        }
    }

    return TASKS.list;
}

/// @brief Writes the file, on a thread of the pool, as a plugin never waits for the disk.
static void TasksWriteFile(void *data)
{
    TasksFile *file = data;
    FILE *opened = fopen(file->path, "wb");

    if (opened == nullptr || fputs(file->text, opened) < 0)
    {
        snprintf(file->why, sizeof(file->why), "%s", strerror(errno));
    }

    if (opened != nullptr && fclose(opened) != 0)
    {
        snprintf(file->why, sizeof(file->why), "%s", strerror(errno));
    }
}

/// @brief Says what became of the file, on the main thread: the call from outside ends once done runs.
static void TasksWrote(void *data, bool dropped)
{
    TasksFile *file = data;
    const char *error = nullptr;

    if (dropped || file->why[0] != '\0')
    {
        ECS_Fail(TASKS.plugin, &error, "%s", dropped ? "the tool stopped first" : file->why);
    }

    file->Done(error == nullptr ? file->count : 0, error);

    // the function was kept after the call that gave it, so it is released
    ECSService_ReleaseCallback((ECSFunction)file->Done);
    free(file->path);
    free(file->text);
    free(file);
}

static void TasksSave(const char *path, TasksSavedFunction Done)
{
    TasksFile *file = calloc(1, sizeof(TasksFile));
    char *text = calloc(TASKS.count + 1, TASKS_TEXT + 1);
    char *copy = strdup(path);

    if (file != nullptr && text != nullptr && copy != nullptr)
    {
        usz length = 0;

        for (usz i = 0; i < TASKS.count; i++)
        {
            length += (usz)sprintf(text + length, "%s\n", TASKS.tasks[i].text);
        }

        *file = (TasksFile){.path = copy, .text = text, .count = (i32)TASKS.count, .Done = Done};

        if (ECS_RunInBackground(TASKS.plugin, TasksWriteFile, TasksWrote, file) == SHUResult_Ok)
        {
            return;
        }
    }

    // done also says that nothing started
    Done(0, "there is no memory for the file");
    ECSService_ReleaseCallback((ECSFunction)Done);
    free(copy);
    free(text);
    free(file);
}

static void TasksClear(void)
{
    TASKS.count = 0;
    TasksChanged();
}

static void TasksView(void *data, ECSSurface *surface)
{
    (void)data;
    (void)surface;

    UI_COLUMN(.style = &UI_PLUGIN.styles.view)
    {
        UI_FIELD(TASKS.typed, sizeof(TASKS.typed), .id = "text", .placeholder = "A new task");

        if (UI_SUBMITTED("text"))
        {
            const char *error = nullptr;
            TASKS.typed[0] = TasksAdd(TASKS.typed, false, &error) > 0 ? '\0' : TASKS.typed[0];
        }

        UI_COLUMN(.gap = 4)
        {
            for (usz i = 0; i < TASKS.count; i++)
            {
                const Task *task = &TASKS.tasks[i];
                char label[TASKS_TEXT + 16];
                char due[48] = "";
                snprintf(label, sizeof(label), "%d  %s", task->number, task->text);

                if (task->due.month > 0)
                {
                    snprintf(due, sizeof(due), "%d-%02d-%02d", task->due.year, task->due.month, task->due.day);
                }

                UI_PROPERTY(label)
                {
                    UI_TEXT(due[0] == '\0' && task->urgent ? "Now" : due);
                }
            }
        }
    }
}

static SHUResult TasksCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)savedState;
    (void)version;
    TasksPanel *open = malloc(sizeof(TasksPanel));

    if (open == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *open = (TasksPanel){.panel = panel, .next = TASKS.panels};
    TASKS.panels = open;
    *retState = open;
    return SHUResult_Ok;
}

static void TasksPanelDestroy(void *data)
{
    TasksPanel **link = &TASKS.panels;

    while (*link != data)
    {
        link = &(*link)->next;
    }

    *link = (*link)->next;
    free(data);
}

static void TasksDestroy(void *data)
{
    (void)data;
    ECSValue_Destroy(&TASKS.list);
    memset(&TASKS, 0, sizeof(TASKS));
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    TASKS.plugin = plugin;
    const ECSPluginDesc desc = {.Destroy = TasksDestroy};
    SHU_ReturnResult(ECSPlugin_Register(plugin, &desc));
    SHU_ReturnResult(ECSValue_Create(&TASKS.list));
    SHU_ReturnResult(Ui_Init(&UI_PLUGIN, plugin));

    const UiPanelTypeDesc panel = {
        .type = {.name = "panel", .title = "Tasks in C", .Create = TasksCreate, .Destroy = TasksPanelDestroy},
        .View = TasksView,
    };
    SHU_ReturnResult(ECSPanelType_Register(plugin, Ui_PanelType(&UI_PLUGIN, &panel)));

    // a day, which a call from outside gives as a table of its fields; it is registered before the functions whose signatures name it
    SHU_ReturnResult(ECSStruct_Register(plugin, "date", "int year, int month, int day"));

    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "add", (ECSFunction)TasksAdd, "int(string text, bool urgent, out string error)", "Adds a task\n@param text What is to be done\n@param urgent Whether it cannot wait\n@return The task's number"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "setDue", (ECSFunction)TasksSetDue, "void(int number, struct<tasks_c.date> due, out string error)", "Says by which day a task is to be done\n@param number The task's number"));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "list", (ECSFunction)TasksList, "value<tasks.Task[]>()", "Gives the tasks"));

    // its work ends after it returned, so a last done gives what it gives. string<path> says that a text is a path: whatever is outside writes one from the
    // folder that it is in, as a script does, and the function gets a full path
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "save", (ECSFunction)TasksSave, "void(string<path> path, keep fn<void(int count, string error)> done)", "Writes the tasks into a file, each on a line\n@param path The file's path\n@param done Gets the number of tasks"));

    // not offered below: a key or another plugin runs it, and nothing outside does
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "clear", (ECSFunction)TasksClear, "void()", "Removes every task"));

    SHU_ReturnResult(ECSService_OfferOutside(plugin, "add"));
    SHU_ReturnResult(ECSService_OfferOutside(plugin, "setDue"));
    SHU_ReturnResult(ECSService_OfferOutside(plugin, "list"));
    return ECSService_OfferOutside(plugin, "save");
}

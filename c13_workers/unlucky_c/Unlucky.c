// A C plugin whose start fails while its work runs in the background. The core waits until the work ends, runs its done function, and unloads the
// plugin's library only then (OpenECS DESIGN 9.7, 9.10). No preset names it: the test enables it.

#include "OpenECS.h"

#include <stdatomic.h>
#include <stdlib.h>
#include <time.h>

static ECSPlugin PLUGIN;
static atomic_bool WORKING; // the work runs

// counts the primes below a number by trying every divisor, which takes so long that the start fails meanwhile
static void UnluckyWork(void *data)
{
    i32 *number = data;
    i32 primes = 0;
    atomic_store(&WORKING, true);

    for (i32 i = 2; i < *number; i++)
    {
        i32 divisor = 2;

        while (divisor < i && i % divisor != 0)
        {
            divisor++;
        }

        primes += divisor == i ? 1 : 0;
    }

    *number = primes;
}

static void UnluckyDone(void *data, bool dropped)
{
    i32 *number = data;

    if (dropped)
    {
        ECS_LogInfo(PLUGIN, "The work was dropped before it ran.");
    }
    else
    {
        ECS_LogInfo(PLUGIN, "The work counted %d primes.", *number);
    }

    free(number);
}

SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    PLUGIN = plugin;
    i32 *number = malloc(sizeof(*number));

    if (number == nullptr)
    {
        return SHUResult_ErrAllocation;
    }

    *number = 20000;
    SHUResult result = ECS_RunInBackground(plugin, UnluckyWork, UnluckyDone, number);

    if (result)
    {
        free(number);
        return result;
    }

    // work that did not start yet would be dropped; ten seconds at most, so a thread that never comes does not hold the program
    clock_t start = clock();

    while (!atomic_load(&WORKING) && clock() - start < 10 * CLOCKS_PER_SEC)
    {
    }

    return SHUResult_ErrBadData; // on purpose
}

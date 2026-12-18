#include "SteinPermissions.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <errno.h>
#include <mach-o/dyld.h>
#include <signal.h>
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>

// macOS has no public App Management preflight. Resolve only the self-service
// functions at runtime and fail closed if a symbol or its service is missing.
typedef int (*Preflight)(CFStringRef, CFDictionaryRef);
typedef void (*Request)(CFStringRef, CFDictionaryRef, void (^)(Boolean));
static CFStringRef service;
static Preflight preflight;
static Request request;

static void loadTCC(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *lib = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_LAZY | RTLD_LOCAL);
        if (!lib) return;
        CFStringRef const *key = dlsym(lib, "kTCCServiceSystemPolicyAppBundles");
        if (!key || !*key || !CFEqual(*key, CFSTR("kTCCServiceSystemPolicyAppBundles"))) return;
        service = *key;
        preflight = (Preflight)dlsym(lib, "TCCAccessPreflight");
        request = (Request)dlsym(lib, "TCCAccessRequest");
    });
}

bool stein_request_app_management(void) {
    loadTCC();
    if (!request) return false;
    // Completion can precede the user's choice. Only a fresh preflight updates the UI.
    request(service, NULL, ^(Boolean granted) { (void)granted; });
    return true;
}

// Never interpret a generic successful exit, signal or launch error as permission.
enum { firstResult = 80, invalidResult = 83 };

int stein_permission_child(void) {
    signal(SIGALRM, SIG_DFL);
    alarm(3);
    loadTCC();
    int value = preflight ? preflight(service, NULL) : -1;
    return value >= 0 && value <= 2 ? firstResult + value : invalidResult;
}

// A new process avoids the stale per-process TCC answer after a Settings change.
// No command interpreter, other executable, user-supplied client ID or open pipes.
int stein_read_app_management(void) {
    char executable[4096];
    uint32_t size = sizeof(executable);
    if (_NSGetExecutablePath(executable, &size) != 0) return -1;
    char *args[] = {executable, STEIN_PERMISSION_PROBE, NULL};
    char *environment[] = {NULL};
    posix_spawnattr_t attr;
    if (posix_spawnattr_init(&attr) != 0) return -1;
    sigset_t mask;
    sigemptyset(&mask);
    int error = posix_spawnattr_setsigmask(&attr, &mask);
    if (!error) error = posix_spawnattr_setflags(&attr, POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGMASK);
    pid_t pid = -1;
    if (!error) error = posix_spawn(&pid, executable, NULL, &attr, args, environment);
    posix_spawnattr_destroy(&attr);
    if (error) return -1;

    int status = 0;
    pid_t result;
    do {
        result = waitpid(pid, &status, 0);
    } while (result < 0 && errno == EINTR);
    if (result != pid || !WIFEXITED(status)) return -1;
    int code = WEXITSTATUS(status);
    return code >= firstResult && code < invalidResult ? code - firstResult : -1;
}

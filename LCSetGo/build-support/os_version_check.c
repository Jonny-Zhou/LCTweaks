// Availability checks with real Darwin semantics, replacing
// the previous stub that answered "yes" for every major <= 27
// regardless of the running OS (which sends pre-iOS-26 devices
// down iOS 26 code paths such as UIGlassEffect /
// UICornerConfiguration with weak symbols resolved to nil).
//
// Primary path: libSystem's __availability_version_check,
// weak-imported exactly as the stable 1.23.0 build binds it.
// Fallback (older OS without that entry point): parse
// ProductVersion from SystemVersion.plist once and compare
// numerically. All entry points are hidden-visibility so they
// stay local to this dylib, like the compiler-rt copy linked
// into the stable build, instead of being exported where
// weak-lookup references from other images could bind to them.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct {
    uint32_t platform;
    uint32_t version; // (major << 16) | (minor << 8) | subminor
} LCVersionEntry;

// Mach-O name is exactly __availability_version_check (the
// stable build binds that name in libSystem); without the asm
// label C would emit a third leading underscore.
extern int __availability_version_check(uint32_t count,
                                        LCVersionEntry *versions)
    __asm__("__availability_version_check")
    __attribute__((weak_import));

extern void dispatch_once_f(long *predicate, void *context,
                            void (*function)(void *));

#define LC_PLATFORM_IOS 2

static uint32_t lc_current_version; // encoded as above, 0 = unknown
static long lc_once_predicate;

static const char *lc_find(const char *haystack, long length,
                           const char *needle) {
    long needle_len = 0;
    while (needle[needle_len]) needle_len++;
    for (long i = 0; i + needle_len <= length; i++) {
        long j = 0;
        while (j < needle_len && haystack[i + j] == needle[j]) j++;
        if (j == needle_len) return haystack + i;
    }
    return 0;
}

static void lc_load_current_version(void *context) {
    (void)context;
    FILE *file = fopen("/System/Library/CoreServices/SystemVersion.plist", "r");
    if (!file) return;
    if (fseek(file, 0, SEEK_END) != 0) { fclose(file); return; }
    long length = ftell(file);
    if (length <= 0) { fclose(file); return; }
    rewind(file);
    char *buffer = (char *)malloc((size_t)length + 1);
    if (!buffer) { fclose(file); return; }
    size_t read = fread(buffer, 1, (size_t)length, file);
    fclose(file);
    buffer[read] = '\0';
    const char *key = lc_find(buffer, (long)read, "ProductVersion");
    if (key) {
        long remaining = (long)read - (long)(key - buffer);
        const char *open = lc_find(key, remaining, "<string>");
        if (open) {
            unsigned major = 0, minor = 0, subminor = 0;
            if (sscanf(open + 8, "%u.%u.%u", &major, &minor, &subminor) >= 1) {
                lc_current_version =
                    (major << 16) | (minor << 8) | subminor;
            }
        }
    }
    free(buffer);
}

__attribute__((visibility("hidden")))
int __isPlatformVersionAtLeast(uint32_t platform, uint32_t major,
                               uint32_t minor, uint32_t subminor) {
    uint32_t wanted = (major << 16) | (minor << 8) | subminor;
    if (__availability_version_check) {
        LCVersionEntry entry = {platform, wanted};
        return __availability_version_check(1, &entry);
    }
    // The plist only describes this device's OS; a query for a
    // different platform cannot be answered from it. Availability
    // queries in this dylib are for iOS, the running platform.
    if (platform != LC_PLATFORM_IOS) return 0;
    dispatch_once_f(&lc_once_predicate, 0, lc_load_current_version);
    if (lc_current_version == 0) return 0;
    return lc_current_version >= wanted;
}

__attribute__((visibility("hidden")))
int __isOSVersionAtLeast(uint32_t major, uint32_t minor,
                         uint32_t subminor) {
    return __isPlatformVersionAtLeast(LC_PLATFORM_IOS, major, minor,
                                      subminor);
}

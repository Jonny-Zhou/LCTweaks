// DockGo LiveContainer UIAddOn constructor.
// Host identity check mirrors SourceBox AddOn / built-in source
// AddOn: URL scheme, not bundle ID (sideload suffix).
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <mach-o/dyld.h>
#include <string.h>

extern void DockGoStart(void);

static void DockGoLog(NSString *message) {
    @try {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSURL *documents = [fm URLsForDirectory:NSDocumentDirectory
                                      inDomains:NSUserDomainMask].firstObject;
        if (!documents) return;
        NSURL *dir = [documents URLByAppendingPathComponent:@"DockGo" isDirectory:YES];
        [fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSURL *logURL = [dir URLByAppendingPathComponent:@"dockgo.log"];
        NSString *line = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], message];
        FILE *file = fopen(logURL.fileSystemRepresentation, "a");
        if (file) { fputs(line.UTF8String, file); fclose(file); }
    } @catch (__unused NSException *exception) {}
}

__attribute__((constructor))
static void DockGoConstructor(void) {
    @autoreleasepool {
        NSBundle *mainBundle = [NSBundle mainBundle];
        NSString *bundleID = mainBundle.bundleIdentifier ?: @"(nil)";
        NSMutableArray<NSString *> *schemes = [NSMutableArray array];
        for (NSDictionary *urlType in mainBundle.infoDictionary[@"CFBundleURLTypes"]) {
            if ([urlType isKindOfClass:[NSDictionary class]]) {
                for (NSString *scheme in urlType[@"CFBundleURLSchemes"]) {
                    if ([scheme isKindOfClass:[NSString class]]) [schemes addObject:scheme];
                }
            }
        }
        BOOL schemeMatch = [schemes containsObject:@"livecontainer"];
        BOOL bundleIDMatch = [bundleID isEqualToString:@"com.kdt.livecontainer"] ||
                             [bundleID hasPrefix:@"com.kdt.livecontainer."];
        DockGoLog([NSString stringWithFormat:
            @"constructor bundleID=%@ schemeMatch=%d bundleIDMatch=%d",
            bundleID, schemeMatch, bundleIDMatch]);
        // Duplicate-load self-stop (LCStrengthen lesson): two
        // copies hooking the same methods crash LC.
        int dockGoImages = 0;
        for (uint32_t i = 0; i < _dyld_image_count(); i++) {
            const char *name = _dyld_get_image_name(i);
            if (name && strstr(name, "DockGo")) dockGoImages++;
        }
        DockGoLog([NSString stringWithFormat:@"dockgo images=%d", dockGoImages]);
        if (dockGoImages > 1) {
            DockGoLog(@"duplicate DockGo loaded, self-stop");
            return;
        }
        if (!schemeMatch && !bundleIDMatch) {
            DockGoLog(@"not LiveContainer host, skip");
            return;
        }
        // Constructor only logs + schedules; UI start delayed 2s so
        // LC first frame is fully up before any hook/overlay work.
        DockGoLog(@"constructor done, start scheduled +2.0s");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            DockGoLog(@"starting DockGo UI (delayed)");
            @try { DockGoStart(); }
            @catch (NSException *e) {
                DockGoLog([NSString stringWithFormat:@"DockGoStart exception %@ %@", e.name, e.reason]);
            }
        });
    }
}

// Fail-open KVC/perform: host interface drift must never crash LC.
id DockGoSafeValueForKey(id obj, NSString *key) {
    @try { return [obj valueForKey:key]; } @catch (__unused NSException *e) { return nil; }
}
id DockGoSafePerform(id obj, SEL sel) {
    @try {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        return [obj performSelector:sel];
#pragma clang diagnostic pop
    } @catch (__unused NSException *e) { return nil; }
}

void DockGoSafeSetValue(id obj, id value, NSString *key) {
    @try { [obj setValue:value forKey:key]; } @catch (__unused NSException *e) {}
}

// Run a Swift closure under @try/@catch. Returns exception name or nil.
// Swift code cannot @try; every host-touching step goes through here.
NSString *DockGoRunSafely(void (^block)(void)) {
    @try { block(); return nil; }
    @catch (NSException *e) { return [NSString stringWithFormat:@"%@ %@", e.name, e.reason]; }
}

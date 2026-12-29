// LCSetGo LiveContainer AddOn constructor.
//
// Registration only: verify this is a LiveContainer host, log,
// then hand off to the Swift side on the main queue. No UI, no
// swizzle, no window work here — the constructor runs before
// SwiftUI and a crash here is a host launch crash loop
// (DockGo lesson). Everything is guarded; a changed host
// interface must fail closed, never take LiveContainer down.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <dlfcn.h>

extern void LCSetGoStart(const char *ownPath);

static BOOL LCSetGoLogToGroup = NO;

static NSURL *LCSetGoLogBase(void) {
    if (!LCSetGoLogToGroup) {
        return [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                    inDomains:NSUserDomainMask].firstObject;
    }
    // 1.9.1: a classic guest's HOME/Documents are the
    // guest container's, so guest-side lines written
    // there are invisible from the host. Prefer the
    // app-group container (shared host<->guest); the
    // host's LCSharedUtils class is in the main
    // executable, present in guest processes too.
    @try {
        Class utils = NSClassFromString(@"LCSharedUtils");
        if (utils && [utils respondsToSelector:@selector(appGroupID)]) {
            NSString *gid = [utils performSelector:@selector(appGroupID)];
            if ([gid isKindOfClass:[NSString class]] && gid.length) {
                NSURL *group = [[NSFileManager defaultManager]
                    containerURLForSecurityApplicationGroupIdentifier:gid];
                if (group) return group;
            }
        }
    } @catch (__unused NSException *exception) {
    }
    return [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                inDomains:NSUserDomainMask].firstObject;
}

static void LCSetGoLog(NSString *message) {
    @try {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSURL *documents = LCSetGoLogBase();
        if (!documents) return;
        NSURL *dir = [documents URLByAppendingPathComponent:@"LCSetGo" isDirectory:YES];
        [fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSURL *logURL = [dir URLByAppendingPathComponent:@"addon.log"];
        NSString *line = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], message];
        FILE *file = fopen(logURL.fileSystemRepresentation, "a");
        if (file) {
            fputs(line.UTF8String, file);
            fclose(file);
        }
    } @catch (__unused NSException *exception) {
    }
}

__attribute__((constructor))
static void LCSetGoConstructor(void) {
    @autoreleasepool {
        @try {
            NSBundle *mainBundle = [NSBundle mainBundle];
            NSString *bundleID = mainBundle.bundleIdentifier ?: @"(nil)";
            NSMutableArray<NSString *> *schemes = [NSMutableArray array];
            for (NSDictionary *urlType in mainBundle.infoDictionary[@"CFBundleURLTypes"]) {
                if (![urlType isKindOfClass:[NSDictionary class]]) continue;
                for (NSString *scheme in urlType[@"CFBundleURLSchemes"]) {
                    if ([scheme isKindOfClass:[NSString class]]) {
                        [schemes addObject:scheme];
                    }
                }
            }
            // Same host check as the built-in source AddOn and
            // SourceBox: scheme anywhere in CFBundleURLTypes, or
            // bundle-ID prefix (sideload signing appends team ID).
            BOOL schemeMatch = [schemes containsObject:@"livecontainer"];
            BOOL bundleIDMatch = [bundleID isEqualToString:@"com.kdt.livecontainer"] ||
                                 [bundleID hasPrefix:@"com.kdt.livecontainer."];
            // Own path lets Swift tell the UIAddOn copy
            // from the Tweaks/global copy (1.9.0): both
            // load in the host, only one may run there.
            Dl_info info;
            const char *ownPath = dladdr((void *)LCSetGoConstructor, &info)
                ? info.dli_fname : "";
            NSString *pathCopy = ownPath ? @(ownPath) : @"";
            BOOL isGlobalCopy = [pathCopy containsString:@"/Tweaks/global/"];
            // Host lines stay in host Documents; only a
            // guest-side global copy logs to the group.
            LCSetGoLogToGroup = isGlobalCopy && !schemeMatch && !bundleIDMatch;
            LCSetGoLog([NSString stringWithFormat:
                @"constructor reached (LCSetGo) bundleID=%@ schemes=%@ host=%d global=%d",
                bundleID, [schemes componentsJoinedByString:@","],
                schemeMatch || bundleIDMatch, isGlobalCopy]);
            // 1.9.1 root cause: in a classic guest the
            // main bundle is the guest's, so the host
            // check always failed and the global copy
            // stayed inactive — lights never showed and
            // the log line landed in the guest container.
            // The global copy is only ever loaded by
            // TweakLoader (host or guest), so it may
            // proceed; Swift re-checks guestAppId and
            // stays fail-closed there.
            if (!schemeMatch && !bundleIDMatch && !isGlobalCopy) {
                LCSetGoLog(@"not LiveContainer host, LCSetGo stays inactive");
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                LCSetGoStart(pathCopy.UTF8String);
            });
        } @catch (NSException *exception) {
            LCSetGoLog([NSString stringWithFormat:@"constructor exception: %@", exception]);
        }
    }
}

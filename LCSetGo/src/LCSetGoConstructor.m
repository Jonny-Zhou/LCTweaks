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

static void LCSetGoLog(NSString *message) {
    @try {
        NSFileManager *fm = [NSFileManager defaultManager];
        NSURL *documents = [fm URLsForDirectory:NSDocumentDirectory
                                      inDomains:NSUserDomainMask].firstObject;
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
            LCSetGoLog([NSString stringWithFormat:
                @"constructor reached (LCSetGo) bundleID=%@ schemes=%@ host=%d",
                bundleID, [schemes componentsJoinedByString:@","],
                schemeMatch || bundleIDMatch]);
            if (!schemeMatch && !bundleIDMatch) {
                LCSetGoLog(@"not LiveContainer host, LCSetGo stays inactive");
                return;
            }
            // Own path lets Swift tell the UIAddOn copy
            // from the Tweaks/global copy (1.9.0): both
            // load in the host, only one may run there.
            Dl_info info;
            const char *ownPath = dladdr((void *)LCSetGoConstructor, &info)
                ? info.dli_fname : "";
            NSString *pathCopy = ownPath ? @(ownPath) : @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                LCSetGoStart(pathCopy.UTF8String);
            });
        } @catch (NSException *exception) {
            LCSetGoLog([NSString stringWithFormat:@"constructor exception: %@", exception]);
        }
    }
}

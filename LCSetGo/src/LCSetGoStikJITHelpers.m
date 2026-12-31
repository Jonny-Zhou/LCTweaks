// LCSetGo StikJIT ObjC helpers (1.27.0).
//
// Ported from standalone LCStikJIT 0.1.0 (proven on
// Jonny's device 2026-12-31, multitask mode), minus
// its constructor: Set's own constructor stays the
// only registration point, fail-closed. Helpers are
// only called from Swift after the panel switch is
// on, in the host UI process only.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <stdio.h>
#include <dlfcn.h>
#include <string.h>

// MARK: - openURL hook (installed from Swift start)

typedef BOOL (*LCStikJITURLCallback)(const char *url);
static LCStikJITURLCallback gURLCallback = NULL;
static IMP gOriginalOpenURL = NULL;

BOOL LCStikJITInstallOpenURLHook(LCStikJITURLCallback callback) {
    @try {
        if (!callback) return NO;
        if (gOriginalOpenURL) return YES;
        SEL sel = @selector(openURL:options:completionHandler:);
        Method method = class_getInstanceMethod(
            [UIApplication class], sel);
        if (!method) return NO;
        gURLCallback = callback;
        IMP hook = imp_implementationWithBlock(
            ^BOOL(UIApplication *app, NSURL *url,
                  NSDictionary *options,
                  void (^completion)(BOOL)) {
                BOOL handled = NO;
                @try {
                    if (gURLCallback && url) {
                        handled = gURLCallback(
                            url.absoluteString.UTF8String);
                    }
                } @catch (__unused NSException *e) {
                    handled = NO;
                }
                if (handled) {
                    if (completion) completion(YES);
                    return YES;
                }
                typedef BOOL (*OrigFn)(id, SEL, NSURL *,
                                       NSDictionary *,
                                       void (^)(BOOL));
                return ((OrigFn)gOriginalOpenURL)(
                    app, sel, url, options, completion);
            });
        gOriginalOpenURL = method_setImplementation(method, hook);
        return gOriginalOpenURL != NULL;
    } @catch (__unused NSException *exception) {
        return NO;
    }
}

void LCStikJITOpenOriginalURL(const char *urlString) {
    @try {
        if (!urlString) return;
        NSURL *url = [NSURL URLWithString:@(urlString)];
        if (!url) return;
        SEL sel = @selector(openURL:options:completionHandler:);
        if (gOriginalOpenURL) {
            typedef BOOL (*OrigFn)(id, SEL, NSURL *,
                                   NSDictionary *,
                                   void (^)(BOOL));
            ((OrigFn)gOriginalOpenURL)(
                [UIApplication sharedApplication], sel,
                url, @{}, nil);
        } else {
            [[UIApplication sharedApplication]
                openURL:url options:@{}
                completionHandler:nil];
        }
    } @catch (__unused NSException *exception) {
    }
}

// MARK: - Fake LiveProcessHandler (host process only)
//
// ZCJITMain reads appInfo via
// [LiveProcessHandler retrievedAppInfo] and reports
// via [LiveProcessHandler extensionContext]. The
// real class lives in the LiveProcess appex; the
// host process has none. Register a minimal class
// dynamically, only when absent. extensionContext
// returns nil, so payload completion maps to its
// exit code (0 success / 1 failure).

static NSDictionary *gAppInfo = nil;

BOOL LCStikJITSetAppInfo(NSDictionary *info) {
    @try {
        if (!info) return NO;
        Class existing = NSClassFromString(@"LiveProcessHandler");
        if (existing) {
            // Our own dynamically registered class has
            // no beginRequestWithExtensionContext:;
            // the real appex class does. Refuse to
            // shadow the real one.
            if ([existing instancesRespondToSelector:
                    @selector(beginRequestWithExtensionContext:)]) {
                return NO;
            }
            gAppInfo = [info copy];
            return YES;
        }
        Class cls = objc_allocateClassPair(
            [NSObject class], "LiveProcessHandler", 0);
        if (!cls) return NO;
        Class meta = object_getClass(cls);
        IMP infoIMP = imp_implementationWithBlock(
            ^NSDictionary *(id self) {
                return gAppInfo;
            });
        IMP ctxIMP = imp_implementationWithBlock(
            ^id(id self) {
                return nil;
            });
        if (!class_addMethod(meta,
                NSSelectorFromString(@"retrievedAppInfo"),
                infoIMP, "@@:") ||
            !class_addMethod(meta,
                NSSelectorFromString(@"extensionContext"),
                ctxIMP, "@@:")) {
            objc_disposeClassPair(cls);
            return NO;
        }
        objc_registerClassPair(cls);
        gAppInfo = [info copy];
        return YES;
    } @catch (__unused NSException *exception) {
        return NO;
    }
}

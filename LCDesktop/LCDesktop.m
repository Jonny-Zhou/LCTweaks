// LCDesktop 1.0.22 — LiveContainer 桌面模式模块（2026-12-17 从零重建）
//
// 目标线：LCDesktop 模块（只属于 LC 本体），注入 LC 进程运行。
// 宿主接口全部按 LC 3.8.15.x 源码核实（lc-restart-src）：
//   - 客体枚举：Documents/Applications 与 AppGroup/LiveContainer/Applications，
//     名称/图标/相对路径/隐藏状态走 LC 自己的 LCAppInfo（ObjC 类，运行时取类）。
//   - 客体启动：livecontainer://livecontainer-launch?bundle-name=<relativeBundlePath>
//     （LCAppListView.handleURL 按 relativeBundlePath 匹配，锁定客体由 LC 自己弹认证）。
//   - 卸载：照 LCAppBannerViewController.uninstall 的步骤（删 bundle、可选删数据、
//     删钥匙串 alis=dataUUID 的条目）。
//   - 壁纸：Application Support/LCWallpaper/Wallpaper.jpg + Wallpaper.{mp4,mov,m4v}，
//     UserDefaults 键 LCWallpaperMediaType / LCWallpaperDimmed（LCWallpaperStore）。
//     单一数据源：壁纸以 LC 本体文件为准，本模块不持独立壁纸状态——改壁纸先写 LC 文件，
//     再从 LC 文件回读刷新桌面/设置。回读只发生在转场时刻（进桌面、打开设置、本模块写完壁纸）：
//     先 stat 文件比对已装载戳记（mtime+大小），没变零开销，变了才在后台解码、就绪后换图，
//     不阻塞转场动画、无轮询、不增加功耗。
//   - 签名校验：LC 主程序导出的 checkCodeSignature（dlsym 取，取不到则只靠 SHA-256）。
// 纪律：不 KVC 读 Swift @Published；客体覆盖状态对齐 LC 地面真值（frontmostVisibleWindow /
// _viewDelegate / MultitaskManager.isMultitasking / AppSceneVC 场景扫描 / key 窗口多信号）；
// 启动钮可见 ⇔ App 页最前 && 非桌面模式 && 无客体覆盖，不确定即隐藏；窗口永不成为 key window。

#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>
#import <PhotosUI/PhotosUI.h>
#import <Photos/Photos.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <UserNotifications/UserNotifications.h>
#import <signal.h>

// LCAppInfo 的编译期声明（运行时按名取类，方法签名照 LCAppInfo.h 核实）
@interface LCAppInfo : NSObject
@property (nonatomic, copy) NSString *relativeBundlePath;
@property (nonatomic, readonly) BOOL isHidden;
@property (nonatomic, strong) NSDate *installationDate;
@property (nonatomic, copy) NSString *dataUUID;
@property (nonatomic, copy) NSArray<NSDictionary *> *containerInfo;
- (instancetype)initWithBundlePath:(NSString *)bundlePath;
- (NSString *)displayName;
- (NSString *)bundlePath;
- (NSString *)bundleIdentifier;
- (UIImage *)iconIsDarkIcon:(BOOL)isDarkIcon;
@end

static NSString *const LCDVersion = @"1.0.32";

// MARK: - 日志

static dispatch_queue_t LCDLogQueue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("com.jonny.lcdesktop.log", DISPATCH_QUEUE_SERIAL); });
    return q;
}

static NSString *LCDDocumentsPath(void) {
    return NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).lastObject;
}

static NSString *LCDHomePath(void) {
    NSString *dir = [LCDDocumentsPath() stringByAppendingPathComponent:@"LCDesktop"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static void LCDLog(NSString *format, ...) {
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    dispatch_async(LCDLogQueue(), ^{
        static NSDateFormatter *fmt;
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            fmt = [[NSDateFormatter alloc] init];
            fmt.dateFormat = @"yyyy-MM-dd HH:mm:ss.SSS";
        });
        NSString *line = [NSString stringWithFormat:@"[%@] %@\n", [fmt stringFromDate:[NSDate date]], msg];
        NSString *path = [LCDHomePath() stringByAppendingPathComponent:@"log.txt"];
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) {
            [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
            return;
        }
        [fh seekToEndOfFile];
        [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
        [fh closeFile];
    });
}

// MARK: - 主线程纪律

// LC 会从后台队列回调（SecuritySigner 签名完成、客体启动/签名通知等），
// NSNotificationCenter 按发帖线程同步投递。本模块一切碰 UIKit 的入口必须经此切回主队列：
// 已在主线程则内联执行（保同步语义与顺序），否则记日志后派发。
// 1.0.6 的闪退即此病：签名回调在后台发 LCDUpdateInstalled，重启弹窗在后台 present 被 UIKit 抛异常。
static void LCDRunOnMain(NSString *what, dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
        return;
    }
    LCDLog(@"thread: %@ arrived off-main, marshalling to main", what);
    dispatch_async(dispatch_get_main_queue(), block);
}

// 同步返回值的 UI 辅助（无法派发）：只记日志，调用方必须先经 LCDRunOnMain。
static void LCDAssertMain(NSString *what) {
    if (![NSThread isMainThread]) {
        LCDLog(@"thread: WARNING %@ called off-main (caller failed to marshal)", what);
    }
}

// 桌面显隐通知：LC 本体靠它暂停被桌面盖住的视频壁纸，
// 并在桌面隐藏时重读壁纸文件（桌面盖在 LC 之上时，LC 的 App 页既不消失、
// 场景也不变，不发这条通知本体就永远等不到重读时机）。
// 两条路并行：Darwin 通知（跨进程语义）+ 本进程 NSNotification
// （同步投递，run loop 模式再忙也不会被饿死；1.0.23 真机日志里
// Darwin 到了但 LC 侧重读/重绘被退出后的主线程拥堵拖住，本进程
// 通知让 LC 能立刻排上重读与延迟复查）。
static void LCDPostDesktopDarwin(BOOL shown) {
    CFStringRef name = shown ? CFSTR("com.kdt.livecontainer.lcdDesktopShown")
                             : CFSTR("com.kdt.livecontainer.lcdDesktopHidden");
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, NULL, NULL, true);
    [[NSNotificationCenter defaultCenter] postNotificationName:shown ? @"LCDDesktopDidShow" : @"LCDDesktopDidHide" object:nil];
    LCDLog(@"desktop: darwin+local %@ posted", shown ? @"shown" : @"hidden");
}

// 壁纸文件落盘后把修改时间钉到当前时刻：LC 的重读判定比对
// 大小+修改时间，move 落盘保留的是转码完成时刻，两次写入若
// 落在同一时间粒度内会被误判「没变」。
static void LCDTouchWallpaperFile(NSString *path) {
    [[NSFileManager defaultManager] setAttributes:@{NSFileModificationDate: [NSDate date]}
                                     ofItemAtPath:path error:nil];
}

// MARK: - 设置（自有 plist，与 LC 本体设置隔离）

@interface LCDSettings : NSObject
@property (nonatomic) BOOL defaultDesktop;   // 默认进入桌面模式（默认关）
@property (nonatomic) BOOL swipeUpExit;      // 全屏上滑返回桌面→LC（默认关；关时底部点按/底边上滑退出仍在）
@property (nonatomic) BOOL autoCheckUpdate;  // 自动检查更新：打开软件设置、LC 主界面在前台时触发（默认开，与 LCHome 一致）
@property (nonatomic) BOOL launcherCustomPosition; // 启动钮是否被拖动过（有自定义位置）
@property (nonatomic) double launcherCenterFX;     // 启动钮中心 x（占根视图宽度的比例，旋转后仍成立）
@property (nonatomic) double launcherCenterFY;     // 启动钮中心 y（占根视图高度的比例）
+ (instancetype)shared;
- (void)save;
- (void)applyDefaultDesktop:(BOOL)value; // 用户在设置里拨动开关时调用：记为显式选择并落盘
- (void)applySwipeUpExit:(BOOL)value;    // 全屏上滑返回开关落盘
- (void)applyAutoCheckUpdate:(BOOL)value; // 自动检查更新开关落盘
- (void)saveLauncherCenterFractionX:(double)fx y:(double)fy; // 拖动结束时落盘
@end

static BOOL LCDSettingsBoolValue(id value) {
    return [value respondsToSelector:@selector(boolValue)] ? [value boolValue] : NO;
}
static double LCDSettingsFractionValue(id value) {
    double v = [value respondsToSelector:@selector(doubleValue)] ? [value doubleValue] : 0.5;
    return isfinite(v) ? MAX(0.0, MIN(1.0, v)) : 0.5;
}

@implementation LCDSettings {
    BOOL _defaultDesktopExplicit; // 用户是否显式拨过开关（旧版无此标记，升级时旧的开一律按未显式处理→关）
}
+ (instancetype)shared {
    static LCDSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [[LCDSettings alloc] init];
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[LCDHomePath() stringByAppendingPathComponent:@"settings.plist"]];
        s->_defaultDesktopExplicit = LCDSettingsBoolValue(d[@"defaultDesktopExplicit"]);
        // 默认关：只有显式选择过才采信存盘值；旧版存盘的开（无显式标记）一律回落为关，防卡死
        s.defaultDesktop = s->_defaultDesktopExplicit ? LCDSettingsBoolValue(d[@"defaultDesktop"]) : NO;
        s.swipeUpExit = LCDSettingsBoolValue(d[@"swipeUpExit"]); // 默认关（无键即关）
        s.autoCheckUpdate = d[@"autoCheckUpdate"] ? LCDSettingsBoolValue(d[@"autoCheckUpdate"]) : YES; // 默认开（无键即开）
        s.launcherCustomPosition = LCDSettingsBoolValue(d[@"launcherCustom"]);
        s.launcherCenterFX = LCDSettingsFractionValue(d[@"launcherFX"]);
        s.launcherCenterFY = LCDSettingsFractionValue(d[@"launcherFY"]);
        // 旧版 dockMaterial 键已废弃（1.0.4 起 Dock 固定真液态玻璃），读到也忽略
        if (!s->_defaultDesktopExplicit && LCDSettingsBoolValue(d[@"defaultDesktop"])) {
            LCDLog(@"settings: legacy defaultDesktop=YES without explicit flag, reset to NO");
            [s save];
        }
    });
    return s;
}
- (void)save {
    NSDictionary *d = @{@"defaultDesktop": @(self.defaultDesktop),
                        @"defaultDesktopExplicit": @(_defaultDesktopExplicit),
                        @"swipeUpExit": @(self.swipeUpExit),
                        @"autoCheckUpdate": @(self.autoCheckUpdate),
                        @"launcherCustom": @(self.launcherCustomPosition),
                        @"launcherFX": @(self.launcherCenterFX),
                        @"launcherFY": @(self.launcherCenterFY)};
    [d writeToFile:[LCDHomePath() stringByAppendingPathComponent:@"settings.plist"] atomically:YES];
}
- (void)saveLauncherCenterFractionX:(double)fx y:(double)fy {
    self.launcherCustomPosition = YES;
    self.launcherCenterFX = LCDSettingsFractionValue(@(fx));
    self.launcherCenterFY = LCDSettingsFractionValue(@(fy));
    [self save];
}
- (void)applyDefaultDesktop:(BOOL)value {
    self.defaultDesktop = value;
    _defaultDesktopExplicit = YES;
    [self save];
}
- (void)applySwipeUpExit:(BOOL)value {
    self.swipeUpExit = value;
    [self save];
}
- (void)applyAutoCheckUpdate:(BOOL)value {
    self.autoCheckUpdate = value;
    [self save];
}
@end

// MARK: - 布局持久化（条目顺序数组，Dock = 前 dockCount 个；文件夹为条目）
//
// 模型照 ZC 原版（Reiko zContainer 1.1，commit d166a95 的
// HomeLayout/HomeItem/HomeFolder）：条目 id 为 "app:<relativeBundlePath>"
// 或 "folder:<uuid>"，文件夹只装 app、永不嵌套，页内无空位。
// layout.json v2：{"order":[条目 id...], "folders":{"<uuid>":{"name":…,"items":[app 条目 id...]}}}。
// v1（纯 rel 路径数组）读入时迁移为 app 条目。
// 1.0.30 起另存 "dockCount"：Dock 实际条目数（可为 0）。旧版无此键时按旧语义
// （前 _cols 个在 Dock）迁移；首次运行与重置布局 dockCount=0，Dock 保持空。

static NSString *LCDLayoutPath(void) { return [LCDHomePath() stringByAppendingPathComponent:@"layout.json"]; }

// 读布局：返回 {"order": [条目 id], "folders": {id: {"name":…, "items":[条目 id]}}, "dockCount": 数}。
// dockCount 为 -1 表示旧版布局（无此键），按旧语义迁移。
static NSDictionary *LCDLoadLayoutDict(void) {
    NSData *data = [NSData dataWithContentsOfFile:LCDLayoutPath()];
    if (!data) return @{@"order": @[], @"folders": @{}, @"dockCount": @0};
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSArray class]]) {
        // v1 迁移：rel 路径数组 → app 条目
        NSMutableArray *order = [NSMutableArray array];
        for (id v in obj) if ([v isKindOfClass:[NSString class]] && [v length]) [order addObject:[@"app:" stringByAppendingString:v]];
        return @{@"order": order, @"folders": @{}, @"dockCount": @-1};
    }
    if ([obj isKindOfClass:[NSDictionary class]]) {
        NSMutableArray *order = [NSMutableArray array];
        id rawOrder = obj[@"order"];
        if ([rawOrder isKindOfClass:[NSArray class]]) {
            for (id v in rawOrder) if ([v isKindOfClass:[NSString class]] && [v length]) [order addObject:v];
        }
        NSMutableDictionary *folders = [NSMutableDictionary dictionary];
        id rawFolders = obj[@"folders"];
        if ([rawFolders isKindOfClass:[NSDictionary class]]) {
            for (NSString *fid in rawFolders) {
                id f = rawFolders[fid];
                if (![f isKindOfClass:[NSDictionary class]]) continue;
                NSMutableArray *items = [NSMutableArray array];
                id rawItems = f[@"items"];
                if ([rawItems isKindOfClass:[NSArray class]]) {
                    for (id v in rawItems) if ([v isKindOfClass:[NSString class]] && [v hasPrefix:@"app:"]) [items addObject:v];
                }
                NSString *name = [f[@"name"] isKindOfClass:[NSString class]] ? f[@"name"] : @"文件夹";
                folders[fid] = @{@"name": name, @"items": items};
            }
        }
        id rawDock = obj[@"dockCount"];
        NSInteger dockCount = [rawDock isKindOfClass:[NSNumber class]] ? [rawDock integerValue] : -1;
        return @{@"order": order, @"folders": folders, @"dockCount": @(dockCount)};
    }
    return @{@"order": @[], @"folders": @{}, @"dockCount": @-1};
}

static void LCDSaveLayoutDict(NSDictionary *layout) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:layout options:0 error:nil];
    [data writeToFile:LCDLayoutPath() atomically:YES];
}

// MARK: - 客体条目

@interface LCDAppItem : NSObject
@property (nonatomic, copy) NSString *relativeBundlePath; // LC 的匹配键，如 "Foo.app"
@property (nonatomic, copy) NSString *bundlePath;         // 绝对路径
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *bundleIdentifier;
@property (nonatomic, strong) UIImage *iconLight;
@property (nonatomic, strong) UIImage *iconDark;
@property (nonatomic, strong) NSDate *installationDate;
@property (nonatomic, copy) NSString *dataUUID;           // 首个数据容器的 folderName，可为 nil
@property (nonatomic, copy) NSArray<NSString *> *containerFolderNames;
@end
@implementation LCDAppItem
@end

// 默认排列的名称排序（重置布局与首次运行）：本地化标准比较，数字/拉丁/中文
// 顺序与 iOS 一致；同名时以相对路径稳定排序。
static NSComparisonResult LCDCompareAppNames(LCDAppItem *a, LCDAppItem *b) {
    NSComparisonResult r = [(a.displayName ?: @"") localizedStandardCompare:(b.displayName ?: @"")];
    if (r != NSOrderedSame) return r;
    return [(a.relativeBundlePath ?: @"") localizedStandardCompare:(b.relativeBundlePath ?: @"")];
}

// MARK: - 文件夹与桌面条目（照 ZC 原版 HomeFolder/HomeItem）

// 文件夹：名称 + 有序 app 条目（只装 app，永不嵌套）。每页 9 个（3×3），无空位。
@interface LCDFolder : NSObject
@property (nonatomic, copy) NSString *folderID;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSMutableArray<LCDAppItem *> *items;
- (NSInteger)pageCount; // 至少 1 页
@end
@implementation LCDFolder
- (NSInteger)pageCount { return MAX((NSInteger)((self.items.count + 8) / 9), 1); }
@end

// 桌面条目：一个 app 或一个文件夹。id 与持久化格式一致（app:<rel> / folder:<uuid>）。
@interface LCDEntry : NSObject
@property (nonatomic, strong) LCDAppItem *app;     // app 条目时非 nil
@property (nonatomic, strong) LCDFolder *folder;   // 文件夹条目时非 nil
+ (instancetype)entryWithApp:(LCDAppItem *)app;
+ (instancetype)entryWithFolder:(LCDFolder *)folder;
- (NSString *)entryID;
- (BOOL)isFolder;
@end
@implementation LCDEntry
+ (instancetype)entryWithApp:(LCDAppItem *)app {
    LCDEntry *e = [[LCDEntry alloc] init];
    e.app = app;
    return e;
}
+ (instancetype)entryWithFolder:(LCDFolder *)folder {
    LCDEntry *e = [[LCDEntry alloc] init];
    e.folder = folder;
    return e;
}
- (NSString *)entryID {
    return self.folder ? [@"folder:" stringByAppendingString:self.folder.folderID]
                       : [@"app:" stringByAppendingString:self.app.relativeBundlePath ?: @""];
}
- (BOOL)isFolder { return self.folder != nil; }
@end

// LC 的客体目录：Documents/Applications 与 AppGroup/LiveContainer/Applications（LCPath）。
static NSArray<NSString *> *LCDBundleDirectories(void) {
    NSMutableArray *dirs = [NSMutableArray array];
    [dirs addObject:[LCDDocumentsPath() stringByAppendingPathComponent:@"Applications"]];
    Class utils = NSClassFromString(@"LCSharedUtils");
    if (utils && [utils respondsToSelector:@selector(appGroupPath)]) {
        NSURL *group = ((NSURL *(*)(id, SEL))objc_msgSend)(utils, @selector(appGroupPath));
        if (group) [dirs addObject:[[group.path stringByAppendingPathComponent:@"LiveContainer"] stringByAppendingPathComponent:@"Applications"]];
    }
    return dirs;
}

// 扫描客体：全部走 LCAppInfo（名称/图标/隐藏/容器），取不到类则返回空（fail closed）。
static NSArray<LCDAppItem *> *LCDScanApps(void) {
    Class infoClass = NSClassFromString(@"LCAppInfo");
    if (!infoClass || ![infoClass instancesRespondToSelector:@selector(initWithBundlePath:)]) {
        LCDLog(@"scan: LCAppInfo interface unavailable, desktop stays empty");
        return @[];
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<LCDAppItem *> *items = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSString *dir in LCDBundleDirectories()) {
        NSArray<NSString *> *names = [fm contentsOfDirectoryAtPath:dir error:nil];
        for (NSString *name in names) {
            if (![name hasSuffix:@".app"]) continue;
            NSString *path = [dir stringByAppendingPathComponent:name];
            id info = [[infoClass alloc] initWithBundlePath:path];
            if (!info) continue;
            if (![info respondsToSelector:@selector(relativeBundlePath)] ||
                ![info respondsToSelector:@selector(isHidden)] ||
                ![info respondsToSelector:@selector(bundlePath)] ||
                ![info respondsToSelector:@selector(displayName)] ||
                ![info respondsToSelector:@selector(bundleIdentifier)] ||
                ![info respondsToSelector:@selector(installationDate)] ||
                ![info respondsToSelector:@selector(iconIsDarkIcon:)] ||
                ![info respondsToSelector:@selector(containerInfo)] ||
                ![info respondsToSelector:@selector(dataUUID)]) {
                LCDLog(@"scan: LCAppInfo getters unavailable for %@, skipping", name);
                continue;
            }
            id relValue = [info relativeBundlePath];
            NSString *rel = [relValue isKindOfClass:[NSString class]] && [relValue length] ? relValue : name;
            if ([seen containsObject:rel]) continue;
            [seen addObject:rel];
            if ([info isHidden]) continue; // 尊重 LC 的隐藏客体，不上桌面
            LCDAppItem *item = [[LCDAppItem alloc] init];
            item.relativeBundlePath = rel;
            id bundlePathValue = [info bundlePath];
            item.bundlePath = [bundlePathValue isKindOfClass:[NSString class]] && [bundlePathValue length] ? bundlePathValue : path;
            id displayNameValue = [info displayName];
            item.displayName = [displayNameValue isKindOfClass:[NSString class]] && [displayNameValue length] ? displayNameValue : name.stringByDeletingPathExtension;
            id bundleIDValue = [info bundleIdentifier];
            item.bundleIdentifier = [bundleIDValue isKindOfClass:[NSString class]] ? bundleIDValue : @"";
            id installationDateValue = [info installationDate];
            item.installationDate = [installationDateValue isKindOfClass:[NSDate class]] ? installationDateValue : nil;
            id iconLightValue = [info iconIsDarkIcon:NO];
            id iconDarkValue = [info iconIsDarkIcon:YES];
            item.iconLight = [iconLightValue isKindOfClass:[UIImage class]] ? iconLightValue : nil;
            item.iconDark = [iconDarkValue isKindOfClass:[UIImage class]] ? iconDarkValue : nil;
            NSMutableArray<NSString *> *containers = [NSMutableArray array];
            id containerInfoValue = [info containerInfo];
            if ([containerInfoValue isKindOfClass:[NSArray class]]) {
                for (id c in containerInfoValue) {
                    if (![c isKindOfClass:[NSDictionary class]]) continue;
                    id folderValue = c[@"folderName"];
                    if ([folderValue isKindOfClass:[NSString class]] && [folderValue length]) [containers addObject:folderValue];
                }
            }
            item.containerFolderNames = containers;
            id dataUUIDValue = [info dataUUID];
            item.dataUUID = [dataUUIDValue isKindOfClass:[NSString class]] && [dataUUIDValue length] ? dataUUIDValue : containers.firstObject;
            [items addObject:item];
        }
    }
    // 顺序由桌面按持久化布局排（条目模型）；扫描只给全集，按安装时间排作新客体的默认序
    NSArray<LCDAppItem *> *ordered = [items sortedArrayUsingComparator:^NSComparisonResult(LCDAppItem *a, LCDAppItem *b) {
        NSDate *da = a.installationDate ?: [NSDate distantPast];
        NSDate *db = b.installationDate ?: [NSDate distantPast];
        NSComparisonResult r = [da compare:db];
        return r != NSOrderedSame ? r : [a.displayName localizedStandardCompare:b.displayName];
    }];
    LCDLog(@"scan: %lu apps", (unsigned long)ordered.count);
    return ordered;
}

// MARK: - LC 壁纸文件（与 LCWallpaperFile 同路径同格式）

static NSString *LCDWallpaperDir(void) {
    NSString *sup = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
    return [sup stringByAppendingPathComponent:@"LCWallpaper"];
}
static NSString *LCDWallpaperImagePath(void) { return [LCDWallpaperDir() stringByAppendingPathComponent:@"Wallpaper.jpg"]; }
static NSString *LCDWallpaperVideoPath(void) {
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        NSString *p = [LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]];
        if ([[NSFileManager defaultManager] fileExistsAtPath:p]) return p;
    }
    return nil;
}
static BOOL LCDWallpaperIsVideo(void) {
    return [[NSUserDefaults standardUserDefaults] stringForKey:@"LCWallpaperMediaType"] != nil &&
           [[[NSUserDefaults standardUserDefaults] stringForKey:@"LCWallpaperMediaType"] isEqualToString:@"video"] &&
           LCDWallpaperVideoPath() != nil;
}
// 与 LCWallpaperFile 同键：视频分辨率/帧率选择、实况照片来源标记、保留的原文件
static NSInteger LCDWallpaperVideoResolution(void) {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:@"LCWallpaperVideoResolution"];
    return (v == 480 || v == 720 || v == 1080) ? v : 720;
}
static NSInteger LCDWallpaperVideoFPS(void) {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:@"LCWallpaperVideoFPS"];
    if (v == 25) return 30; // 25 已被 30 取代（与 LC 本体一致）
    return (v == 30 || v == 60 || v == 120) ? v : 60;
}
// 当前视频壁纸的源帧率（与 LC 同键 LCWallpaperVideoSourceFPS）；0 = 未知。
// 有效帧率 = min(源帧率, 所选上限)：转码不补帧，源慢于上限时按源帧率播放。
static NSInteger LCDWallpaperVideoSourceFPS(void) {
    return [[NSUserDefaults standardUserDefaults] integerForKey:@"LCWallpaperVideoSourceFPS"];
}
// 源帧率稳健读取（与 LC 本体一致）：nominalFrameRate 对插帧/VFR 轨道会低报
// （120fps 文件可报 30），取 nominal、minFrameDuration 倒数、前两秒采样计数
// 三者的最大值，再吸附到标准帧率。
static NSInteger LCDSnappedFrameRate(double rate) {
    static const double standards[] = {12, 15, 24, 25, 30, 48, 50, 60, 90, 120, 240};
    double nearest = standards[0];
    for (NSUInteger i = 1; i < sizeof(standards) / sizeof(standards[0]); i++) {
        if (fabs(standards[i] - rate) < fabs(nearest - rate)) nearest = standards[i];
    }
    if (fabs(nearest - rate) / nearest <= 0.06) return (NSInteger)nearest;
    return MAX(1, (NSInteger)lround(rate));
}
static double LCDCountedFrameRate(AVAssetTrack *track, AVAsset *asset) {
    double duration = CMTimeGetSeconds(asset.duration);
    if (!(duration > 0)) return 0;
    double span = MIN(2.0, duration);
    AVAssetReader *reader = [[AVAssetReader alloc] initWithAsset:asset error:nil];
    if (!reader) return 0;
    reader.timeRange = CMTimeRangeMake(kCMTimeZero, CMTimeMakeWithSeconds(span, 600));
    AVAssetReaderTrackOutput *output = [[AVAssetReaderTrackOutput alloc] initWithTrack:track outputSettings:nil];
    output.alwaysCopiesSampleData = NO;
    if (![reader canAddOutput:output]) return 0;
    [reader addOutput:output];
    if (![reader startReading]) return 0;
    NSInteger count = 0;
    double lastPTS = 0;
    CMSampleBufferRef sample;
    while (count < 600 && (sample = [output copyNextSampleBuffer])) {
        count++;
        lastPTS = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample));
        CFRelease(sample);
    }
    [reader cancelReading];
    if (count <= 1 || !(lastPTS > 0)) return 0;
    return (double)(count - 1) / lastPTS;
}
static NSInteger LCDWallpaperTrackFrameRate(AVAssetTrack *track, AVAsset *asset) {
    if (!track) return 0;
    double best = 0;
    if (track.nominalFrameRate > 0) best = MAX(best, (double)track.nominalFrameRate);
    CMTime minDur = track.minFrameDuration;
    if (CMTIME_IS_VALID(minDur)) {
        double secs = CMTimeGetSeconds(minDur);
        if (secs > 0) best = MAX(best, 1.0 / secs);
    }
    best = MAX(best, LCDCountedFrameRate(track, asset));
    if (!(best > 0)) return 0;
    return LCDSnappedFrameRate(best);
}
static NSInteger LCDWallpaperSourceFrameRate(NSString *path) {
    if (!path.length) return 0;
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
    AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
    return LCDWallpaperTrackFrameRate(track, asset);
}
static NSInteger LCDWallpaperSourceFPSForBadge(void);
// 当前源可用的最高帧率档：源≤30→30，≤60→60，>60→120；未知→120（与 LC 本体一致）。
static NSInteger LCDWallpaperMaxSelectableFPS(void) {
    NSInteger src = LCDWallpaperSourceFPSForBadge();
    if (src <= 0) src = LCDWallpaperVideoSourceFPS();
    if (src <= 0) return 120;
    return src <= 30 ? 30 : src <= 60 ? 60 : 120;
}
static BOOL LCDWallpaperSourceIsLivePhoto(void) {
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"LCWallpaperSourceIsLivePhoto"];
}
static NSString *LCDWallpaperOriginalPath(void) {
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        NSString *p = [LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper-original.%@", ext]];
        if ([[NSFileManager defaultManager] fileExistsAtPath:p]) return p;
    }
    return nil;
}
// 预览帧率徽标显示源帧率：优先读保留的原文件（Wallpaper-original），
// 不显示转码产物的帧率；无原文件时用保存时记录的源帧率，再退到存盘视频。
static NSInteger LCDWallpaperSourceFPSForBadge(void) {
    if (!LCDWallpaperIsVideo() || LCDWallpaperSourceIsLivePhoto()) return 0;
    NSString *original = LCDWallpaperOriginalPath();
    if (original) {
        NSInteger fps = LCDWallpaperSourceFrameRate(original);
        if (fps > 0) return fps;
    }
    NSInteger stored = LCDWallpaperVideoSourceFPS();
    if (stored > 0) return stored;
    return LCDWallpaperSourceFrameRate(LCDWallpaperVideoPath());
}
static void LCDWallpaperRemoveOriginals(void) {
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        [[NSFileManager defaultManager] removeItemAtPath:
            [LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper-original.%@", ext]] error:nil];
    }
}
static BOOL LCDWallpaperDimsInDark(void) {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:@"LCWallpaperDimmed"];
    return v ? [v boolValue] : YES;
}
// 写 LC 本体同键（LCWallpaperStore.dimsInDarkMode 的 didSet 写的就是 LCWallpaperDimmed），
// 两边开关控制同一设置；本模块每次显示都回读该键，桌面立即生效。
static void LCDWallpaperSetDimsInDark(BOOL dims) {
    [[NSUserDefaults standardUserDefaults] setBool:dims forKey:@"LCWallpaperDimmed"];
    LCDLog(@"wallpaper: dimsInDark=%d (LCWallpaperDimmed)", dims);
}
// 是否已设壁纸（与 LC 的 isCustom 对应：Wallpaper.jpg 在即已设；视频壁纸的 poster 也是它）
static BOOL LCDWallpaperHasCustom(void) {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:LCDWallpaperImagePath() error:nil];
    return attrs && [attrs fileSize] > 0;
}
// LC 壁纸文件的指纹（图片/视频的路径+大小+修改时间、媒体类型、调暗开关）：
// 设置打开时靠它判断 LC 本体有没有在底下改过壁纸（含调暗开关）。
static NSString *LCDWallpaperFingerprint(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *jpg = [fm attributesOfItemAtPath:LCDWallpaperImagePath() error:nil];
    NSString *videoPath = LCDWallpaperVideoPath();
    NSDictionary *vid = videoPath ? [fm attributesOfItemAtPath:videoPath error:nil] : nil;
    NSString *type = [[NSUserDefaults standardUserDefaults] stringForKey:@"LCWallpaperMediaType"] ?: @"";
    return [NSString stringWithFormat:@"jpg:%llu@%.3f|vid:%@:%llu@%.3f|type:%@|dim:%d",
            jpg ? [jpg fileSize] : 0, jpg ? [jpg fileModificationDate].timeIntervalSince1970 : 0,
            videoPath.lastPathComponent ?: @"-", vid ? [vid fileSize] : 0,
            vid ? [vid fileModificationDate].timeIntervalSince1970 : 0,
            type, LCDWallpaperDimsInDark()];
}
// 媒体戳记（不含调暗开关）：桌面判断要不要重新解码/重建播放器只看它——
// 调暗开关变化只刷调暗层显隐，绝不触发解码。stat 两个文件即可，转场时刻调用、零轮询。
static NSString *LCDWallpaperMediaStamp(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *jpg = [fm attributesOfItemAtPath:LCDWallpaperImagePath() error:nil];
    NSString *videoPath = LCDWallpaperVideoPath();
    NSDictionary *vid = videoPath ? [fm attributesOfItemAtPath:videoPath error:nil] : nil;
    NSString *type = [[NSUserDefaults standardUserDefaults] stringForKey:@"LCWallpaperMediaType"] ?: @"";
    return [NSString stringWithFormat:@"jpg:%llu@%.3f|vid:%@:%llu@%.3f|type:%@",
            jpg ? [jpg fileSize] : 0, jpg ? [jpg fileModificationDate].timeIntervalSince1970 : 0,
            videoPath.lastPathComponent ?: @"-", vid ? [vid fileSize] : 0,
            vid ? [vid fileModificationDate].timeIntervalSince1970 : 0,
            type];
}
static CGSize LCDWallpaperVideoPixelSize(NSString *path) {
    if (!path.length) return CGSizeZero;
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:path] options:nil];
    AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
    if (!track) return CGSizeZero;
    CGSize size = CGSizeApplyAffineTransform(track.naturalSize, track.preferredTransform);
    return CGSizeMake(fabs(size.width), fabs(size.height));
}
// 源媒体的像素尺寸（设置预览左上角徽标）：普通视频取保留原文件
// （Wallpaper-original）的轨道尺寸，无原文件才取存盘视频；图片/实况照片
// 取 poster 的像素尺寸。只读属性、不解码，设置页构建时同步取即可。
// 无壁纸返回 CGSizeZero。
static CGSize LCDWallpaperSourceResolution(void) {
    if (LCDWallpaperIsVideo() && !LCDWallpaperSourceIsLivePhoto()) {
        NSString *original = LCDWallpaperOriginalPath();
        CGSize size = LCDWallpaperVideoPixelSize(original ?: LCDWallpaperVideoPath());
        if (size.width > 0) return size;
        if (original) {
            size = LCDWallpaperVideoPixelSize(LCDWallpaperVideoPath());
            if (size.width > 0) return size;
        }
    }
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:LCDWallpaperImagePath()], NULL);
    if (!src) return CGSizeZero;
    NSDictionary *props = (__bridge_transfer NSDictionary *)CGImageSourceCopyPropertiesAtIndex(src, 0, NULL);
    CFRelease(src);
    NSNumber *w = props[(id)kCGImagePropertyPixelWidth];
    NSNumber *h = props[(id)kCGImagePropertyPixelHeight];
    if (!w || !h) return CGSizeZero;
    // EXIF 方向 5-8 为横竖互换，与显示尺寸一致
    NSInteger orientation = [props[(id)kCGImagePropertyOrientation] integerValue];
    return orientation >= 5 ? CGSizeMake(h.doubleValue, w.doubleValue) : CGSizeMake(w.doubleValue, h.doubleValue);
}
// 后台解码壁纸图（ImageIO 缩略图解码到显示所需像素，不在主线程解 3000px 原图；
// maxPixel 为目标长边像素）。文件不存在/解不出返回 nil。
static UIImage *LCDDecodeWallpaperImage(NSString *path, CGFloat maxPixel) {
    if (!path.length) return nil;
    CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
    if (!src) return nil;
    NSDictionary *opts = @{(id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
                           (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
                           (id)kCGImageSourceThumbnailMaxPixelSize: @(MAX(1, (NSInteger)ceil(maxPixel)))};
    CGImageRef cg = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)opts);
    CFRelease(src);
    if (!cg) return nil;
    UIImage *img = [UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    return img;
}

// 壁纸图片的 JPEG：≤3000px、质量 0.9（与 LCWallpaperFile.make 一致；LC 在 iPad 上
// 会按短边覆盖需求放大到 4096，桌面与本体共用同一文件时以本体下次设置为准，此处保持 3000）。
static NSData *LCDMakeWallpaperJPEG(UIImage *image) {
    if (!image) return nil;
    CGFloat maxSide = 3000;
    CGSize size = image.size;
    CGFloat scale = image.scale;
    CGFloat pxW = size.width * scale, pxH = size.height * scale;
    CGFloat longest = MAX(pxW, pxH);
    UIImage *out = image;
    if (longest > maxSide) {
        CGFloat f = maxSide / longest;
        CGSize target = CGSizeMake(floor(pxW * f) / scale, floor(pxH * f) / scale);
        UIGraphicsBeginImageContextWithOptions(target, YES, scale);
        [image drawInRect:CGRectMake(0, 0, target.width, target.height)];
        out = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    }
    return UIImageJPEGRepresentation(out, 0.9);
}

// LCD 选图 → 先写 LC 的壁纸文件（删视频、mediaType=image，与 LCWallpaperFile.save 一致），
// 写完桌面/设置再从 LC 文件回读刷新（单一数据源，不用自有副本）。
static BOOL LCDWriteWallpaperImage(UIImage *image) {
    NSData *jpeg = LCDMakeWallpaperJPEG(image);
    if (!jpeg) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:LCDWallpaperDir() withIntermediateDirectories:YES attributes:nil error:nil];
    if (![jpeg writeToFile:LCDWallpaperImagePath() options:NSDataWritingAtomic error:nil]) return NO;
    LCDTouchWallpaperFile(LCDWallpaperImagePath());
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        [fm removeItemAtPath:[LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]] error:nil];
    }
    LCDWallpaperRemoveOriginals();
    [[NSUserDefaults standardUserDefaults] setObject:@"image" forKey:@"LCWallpaperMediaType"];
    [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"LCWallpaperSourceIsLivePhoto"];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"LCWallpaperVideoSourceFPS"];
    LCDLog(@"wallpaper: wrote image (%lu bytes)", (unsigned long)jpeg.length);
    return YES;
}

static void LCDClearWallpaper(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:LCDWallpaperImagePath() error:nil];
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        [fm removeItemAtPath:[LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]] error:nil];
    }
    LCDWallpaperRemoveOriginals();
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"LCWallpaperMediaType"];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"LCWallpaperSourceIsLivePhoto"];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"LCWallpaperVideoSourceFPS"];
    LCDLog(@"wallpaper: cleared to default");
}

// MARK: 视频/实况照片壁纸（与 LC 本体 LCWallpaperVideo 同参数：
// 转码 H.264 MP4，长边 >1920→720p、1280<长边≤1920→1080p、≤1280→720p 预设；
// 转码产物 >200MB 拒绝；转码不了时原片 ≤50MB 才保留。实况照片取配对视频，静图作 poster。）

// 失败文案与 LC 本体一致（lc.settings.wallpaper.*）
static NSString *const LCDWallpaperErrUnreadableMedia = @"这个媒体文件无法用作壁纸。";
static NSString *const LCDWallpaperErrTooLarge = @"这个视频太大了，无法用作壁纸。";

static NSString *LCDWallpaperTempPath(NSString *ext) {
    return [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"LCDWallpaper-%@.%@", NSUUID.UUID.UUIDString, ext.length ? ext : @"mov"]];
}
static unsigned long long LCDWallpaperFileSize(NSString *path) {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    return attrs ? [attrs fileSize] : 0;
}

// 转码不了时保留原片（≤50MB 且扩展名 mp4/mov/m4v），否则拒绝。返回临时副本路径，失败 nil + 错误文案。
static NSString *LCDWallpaperKeepOriginal(NSString *source, NSString **errMsg) {
    NSString *ext = source.pathExtension.lowercaseString;
    unsigned long long size = LCDWallpaperFileSize(source);
    if (![@[@"mp4", @"mov", @"m4v"] containsObject:ext] || size == 0 || size > 50ull * 1024 * 1024) {
        if (errMsg) *errMsg = LCDWallpaperErrTooLarge;
        return nil;
    }
    NSString *copy = LCDWallpaperTempPath(ext);
    if (![[NSFileManager defaultManager] copyItemAtPath:source toPath:copy error:nil]) {
        if (errMsg) *errMsg = LCDWallpaperErrUnreadableMedia;
        return nil;
    }
    return copy;
}

// poster：实况照片静图优先，否则取视频起始附近一帧（与 LCWallpaperVideo.makePoster 一致）。
static NSData *LCDWallpaperMakePosterJPEG(AVAsset *asset, NSData *stillData) {
    if (stillData.length) {
        UIImage *still = [UIImage imageWithData:stillData];
        NSData *jpeg = LCDMakeWallpaperJPEG(still);
        if (jpeg) return jpeg;
    }
    AVAssetImageGenerator *gen = [[AVAssetImageGenerator alloc] initWithAsset:asset];
    gen.appliesPreferredTrackTransform = YES;
    gen.maximumSize = CGSizeMake(3000, 3000);
    double seconds = CMTimeGetSeconds(asset.duration);
    CMTime at = CMTimeMakeWithSeconds(MIN(0.1, seconds / 2), 600);
    CGImageRef frame = [gen copyCGImageAtTime:at actualTime:NULL error:nil];
    if (!frame) return nil;
    UIImage *img = [UIImage imageWithCGImage:frame];
    CGImageRelease(frame);
    return LCDMakeWallpaperJPEG(img);
}

// 准备视频壁纸（后台执行）：转码 + poster。progress 在任意线程回调 0..1；
// completion 在任意线程回调（preparedPath 为临时文件，调用方落盘后负责移动；失败时 errMsg 非空）。
// source 是 picker 的临时副本，调用方在 completion 后删除（与 LC 本体一致）。
static void LCDPrepareWallpaperVideo(NSString *source, NSData *stillData,
                                     void (^progress)(double),
                                     void (^completion)(NSString *preparedPath, NSData *posterJPEG, NSString *errMsg)) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:source] options:nil];
        AVAssetTrack *track = [asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
        double duration = CMTimeGetSeconds(asset.duration);
        if (!track || !(duration > 0) || !isfinite(duration)) {
            completion(nil, nil, LCDWallpaperErrUnreadableMedia);
            return;
        }
        // 转码参数与 LC 本体一致（LCWallpaperVideo.currentSettings）：按保存的
        // 分辨率/帧率选择封顶（默认 720p60），videoComposition 缩放+限帧。
        NSInteger resChoice = LCDWallpaperVideoResolution();
        NSInteger fpsCap = LCDWallpaperVideoFPS();
        NSInteger longEdgeCap = resChoice == 480 ? 854 : (resChoice == 1080 ? 1920 : 1280);
        NSString *preset = resChoice == 480 ? AVAssetExportPreset960x540
                         : (resChoice == 1080 ? AVAssetExportPreset1920x1080 : AVAssetExportPreset1280x720);
        NSString *output = LCDWallpaperTempPath(@"mp4");
        AVAssetExportSession *session = [[AVAssetExportSession alloc] initWithAsset:asset presetName:preset];
        NSString *prepared = nil;
        NSString *errMsg = nil;
        if (!session) {
            if (progress) progress(1);
            prepared = LCDWallpaperKeepOriginal(source, &errMsg);
        } else {
            // videoComposition：长边封顶（不放大）、帧率取源与上限的较小者（与 LC 本体一致）
            CGSize natural = track.naturalSize;
            if (natural.width > 0 && natural.height > 0) {
                CGSize displayed = CGSizeApplyAffineTransform(natural, track.preferredTransform);
                displayed = CGSizeMake(fabs(displayed.width), fabs(displayed.height));
                CGFloat longSide = MAX(displayed.width, displayed.height);
                if (longSide > 0) {
                    CGFloat scale = MIN(1.0, (CGFloat)longEdgeCap / longSide);
                    CGFloat (^even)(CGFloat) = ^CGFloat(CGFloat v) { return MAX(2, floor(v / 2) * 2); };
                    CGSize renderSize = CGSizeMake(even(displayed.width * scale), even(displayed.height * scale));
                    AVMutableVideoCompositionLayerInstruction *layerIns =
                        [AVMutableVideoCompositionLayerInstruction videoCompositionLayerInstructionWithAssetTrack:track];
                    CGAffineTransform t = CGAffineTransformConcat(track.preferredTransform,
                        CGAffineTransformMakeScale(renderSize.width / displayed.width, renderSize.height / displayed.height));
                    [layerIns setTransform:t atTime:kCMTimeZero];
                    AVMutableVideoCompositionInstruction *ins = [AVMutableVideoCompositionInstruction videoCompositionInstruction];
                    ins.timeRange = CMTimeRangeMake(kCMTimeZero, asset.duration);
                    ins.layerInstructions = @[layerIns];
                    AVMutableVideoComposition *comp = [AVMutableVideoComposition videoComposition];
                    comp.instructions = @[ins];
                    comp.renderSize = renderSize;
                    comp.renderScale = 1;
                    NSInteger robustFPS = LCDWallpaperTrackFrameRate(track, asset);
                    double sourceFPS = robustFPS > 0 ? (double)robustFPS : fpsCap;
                    NSInteger fps = MAX(1, (NSInteger)lround(MIN(sourceFPS, (double)fpsCap)));
                    comp.frameDuration = CMTimeMake(1, (CMTimeScale)fps);
                    session.videoComposition = comp;
                }
            }
            session.outputURL = [NSURL fileURLWithPath:output];
            session.outputFileType = AVFileTypeMPEG4;
            session.shouldOptimizeForNetworkUse = NO;
            // 导出本身不报进度，轮询（与 LC 本体一致，200ms 一次）
            dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0,
                                                             dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
            dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 0), 200 * NSEC_PER_MSEC, 50 * NSEC_PER_MSEC);
            dispatch_source_set_event_handler(timer, ^{ if (progress) progress(session.progress); });
            dispatch_resume(timer);
            dispatch_semaphore_t done = dispatch_semaphore_create(0);
            [session exportAsynchronouslyWithCompletionHandler:^{ dispatch_semaphore_signal(done); }];
            dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
            dispatch_source_cancel(timer);
            if (progress) progress(1);
            if (session.status != AVAssetExportSessionStatusCompleted && session.videoComposition) {
                // 带 composition 导出失败：去掉 composition 按预设再试一次（与 LC 本体一致）
                [[NSFileManager defaultManager] removeItemAtPath:output error:nil];
                AVAssetExportSession *retry = [[AVAssetExportSession alloc] initWithAsset:asset presetName:preset];
                if (retry) {
                    retry.outputURL = [NSURL fileURLWithPath:output];
                    retry.outputFileType = AVFileTypeMPEG4;
                    retry.shouldOptimizeForNetworkUse = NO;
                    dispatch_semaphore_t done2 = dispatch_semaphore_create(0);
                    [retry exportAsynchronouslyWithCompletionHandler:^{ dispatch_semaphore_signal(done2); }];
                    dispatch_semaphore_wait(done2, DISPATCH_TIME_FOREVER);
                    session = retry;
                }
            }
            if (session.status != AVAssetExportSessionStatusCompleted) {
                [[NSFileManager defaultManager] removeItemAtPath:output error:nil];
                prepared = LCDWallpaperKeepOriginal(source, &errMsg);
            } else if (LCDWallpaperFileSize(output) > 200ull * 1024 * 1024) {
                [[NSFileManager defaultManager] removeItemAtPath:output error:nil];
                errMsg = LCDWallpaperErrTooLarge;
            } else {
                prepared = output;
            }
        }
        if (!prepared) {
            completion(nil, nil, errMsg ?: LCDWallpaperErrUnreadableMedia);
            return;
        }
        NSData *poster = LCDWallpaperMakePosterJPEG(asset, stillData);
        if (!poster) {
            [[NSFileManager defaultManager] removeItemAtPath:prepared error:nil];
            completion(nil, nil, LCDWallpaperErrUnreadableMedia);
            return;
        }
        completion(prepared, poster, nil);
    });
}

// 暂存原文件（与 LCWallpaperFile.stageOriginal 一致：≤200MB 才保留，供改分辨率/帧率时重转码）
static NSString *LCDStageWallpaperOriginal(NSString *source) {
    NSString *ext = source.pathExtension.lowercaseString;
    unsigned long long size = LCDWallpaperFileSize(source);
    if (![@[@"mp4", @"mov", @"m4v"] containsObject:ext] || size == 0 || size > 200ull * 1024 * 1024) return nil;
    NSString *staged = LCDWallpaperTempPath(ext);
    return [[NSFileManager defaultManager] copyItemAtPath:source toPath:staged error:nil] ? staged : nil;
}

// 只重转码（改分辨率/帧率时用，poster 不动）：从保留的原文件按当前选择转码，
// 成功返回临时文件路径，失败 nil。后台执行，completion 任意线程。
static void LCDRetranscodeWallpaperVideo(NSString *original, void (^progress)(double),
                                         void (^completion)(NSString *preparedPath, NSString *errMsg)) {
    // 复用准备流程的转码段（stillData=nil 时 poster 仍会生成但此处不用其结果；
    // 为省一次解码直接走同一函数，poster 丢弃——原文件不变时 poster 本就一致）
    LCDPrepareWallpaperVideo(original, nil, progress, ^(NSString *prepared, NSData *poster, NSString *errMsg) {
        completion(prepared, errMsg);
    });
}

// 落盘视频壁纸（主线程调用，与 LCWallpaperFile.saveVideo + store 提交序一致：poster 先落，
// 删旧视频，视频移到位，原文件落位，最后写 mediaType 与实况照片来源标记）。
static BOOL LCDSaveWallpaperVideo(NSString *preparedPath, NSData *posterJPEG, NSString *stagedOriginal, BOOL isLivePhoto) {
    NSString *ext = preparedPath.pathExtension.lowercaseString;
    if (![@[@"mp4", @"mov", @"m4v"] containsObject:ext] || !posterJPEG) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:LCDWallpaperDir() withIntermediateDirectories:YES attributes:nil error:nil];
    if (![posterJPEG writeToFile:LCDWallpaperImagePath() options:NSDataWritingAtomic error:nil]) return NO;
    LCDTouchWallpaperFile(LCDWallpaperImagePath());
    for (NSString *e in @[@"mp4", @"mov", @"m4v"]) {
        [fm removeItemAtPath:[LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", e]] error:nil];
    }
    NSString *dest = [LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]];
    if (![fm moveItemAtPath:preparedPath toPath:dest error:nil]) return NO;
    LCDTouchWallpaperFile(dest);
    // 原文件落位（与 LCWallpaperFile.saveOriginal 一致：先清旧的，有暂存才移入）
    LCDWallpaperRemoveOriginals();
    if (stagedOriginal) {
        NSString *oext = stagedOriginal.pathExtension.lowercaseString;
        NSString *odest = [LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper-original.%@", oext]];
        if (![fm moveItemAtPath:stagedOriginal toPath:odest error:nil]) {
            [fm removeItemAtPath:stagedOriginal error:nil];
        }
    }
    [[NSUserDefaults standardUserDefaults] setObject:@"video" forKey:@"LCWallpaperMediaType"];
    [[NSUserDefaults standardUserDefaults] setBool:isLivePhoto forKey:@"LCWallpaperSourceIsLivePhoto"];
    NSInteger sourceFPS = LCDWallpaperSourceFrameRate(stagedOriginal ?: dest);
    if (sourceFPS > 0) {
        [[NSUserDefaults standardUserDefaults] setInteger:sourceFPS forKey:@"LCWallpaperVideoSourceFPS"];
    } else {
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"LCWallpaperVideoSourceFPS"];
    }
    // 新源更慢时旧帧率选择失效：钳到最高可用档（与 LC 本体一致）。
    NSInteger maxFPS = LCDWallpaperMaxSelectableFPS();
    if (LCDWallpaperVideoFPS() > maxFPS) {
        [[NSUserDefaults standardUserDefaults] setInteger:maxFPS forKey:@"LCWallpaperVideoFPS"];
        LCDLog(@"wallpaper: fps selection clamped to %ld for source %ldfps", (long)maxFPS, (long)sourceFPS);
    }
    LCDLog(@"wallpaper: wrote video (%@, %llu bytes, livePhoto=%d, original=%d)", ext, LCDWallpaperFileSize(dest), isLivePhoto, LCDWallpaperOriginalPath() != nil);
    return YES;
}

// 重转码落盘：只换视频文件（与 LCWallpaperFile.replaceVideo 一致），poster 与原文件不动。
static BOOL LCDReplaceWallpaperVideo(NSString *preparedPath) {
    NSString *ext = preparedPath.pathExtension.lowercaseString;
    if (![@[@"mp4", @"mov", @"m4v"] containsObject:ext]) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:LCDWallpaperDir() withIntermediateDirectories:YES attributes:nil error:nil];
    for (NSString *e in @[@"mp4", @"mov", @"m4v"]) {
        [fm removeItemAtPath:[LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", e]] error:nil];
    }
    NSString *dest = [LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]];
    if (![fm moveItemAtPath:preparedPath toPath:dest error:nil]) return NO;
    LCDTouchWallpaperFile(dest);
    LCDLog(@"wallpaper: replaced video (%@, %llu bytes)", ext, LCDWallpaperFileSize(dest));
    return YES;
}

// MARK: - 真液态玻璃（照 ZC 的 HomeGlass / HomeButtonGlass 移植）
//
// ZC 的做法：iOS 26+ 用系统 Liquid Glass（SwiftUI glassEffect），Dock 用
// clear 玻璃（浅色模式带 white 0.12 染色、跟随深浅色），圆形按钮用
// regular 玻璃 + black 0.32 染色 + interactive（HomeButtonGlass，恒暗读得出形）；
// iOS 26 以下回退深色填充 + 亮色 rim。本模块是 ObjC，等价物是 UIKit 的
// UIGlassEffect + UIVisualEffectView，圆角走 cornerConfiguration（与 ZC 的
// HomeFolderGlass 同路），回退路径照 ZC 的 fallback 参数。
// 1.0.8：启动钮按 Jonny 要求改清透——clear 玻璃 + 浅白染色 + 亮 rim + 顶部高光，
// 跟随深浅色（不再恒暗）；可见性靠亮边 + 按钮阴影。

typedef NS_ENUM(NSInteger, LCDGlassKind) {
    LCDGlassDock = 0,     // Dock：clear 玻璃，跟随深浅色（ZC HomeGlassStyle.dock）
    LCDGlassLauncher = 1, // 启动钮：clear 玻璃 + 浅白染色 + 亮 rim/高光 + interactive（1.0.8 清透版）
    LCDGlassFolder = 2,   // 文件夹瓷砖/面板：clear 玻璃不染色、跟随深浅色（ZC HomeFolderGlass）；回退 ultraThin + rim 白 0.16/0.75
};

@interface LCDGlassView : UIView
@property (nonatomic) LCDGlassKind kind;
@property (nonatomic) CGFloat cornerRadius;
- (instancetype)initWithKind:(LCDGlassKind)kind cornerRadius:(CGFloat)radius;
@end

@implementation LCDGlassView {
    UIVisualEffectView *_effectView;
    UIView *_fallbackTint;
    CAShapeLayer *_rim;
    CAGradientLayer *_highlight;
    BOOL _usesRealGlass;
}
- (instancetype)initWithKind:(LCDGlassKind)kind cornerRadius:(CGFloat)radius {
    if ((self = [super initWithFrame:CGRectZero])) {
        _kind = kind;
        _cornerRadius = radius;
        self.userInteractionEnabled = NO;
        _effectView = [[UIVisualEffectView alloc] initWithEffect:nil];
        _effectView.userInteractionEnabled = NO;
        _fallbackTint = [[UIView alloc] init];
        _fallbackTint.userInteractionEnabled = NO;
        _fallbackTint.hidden = YES;
        _rim = [CAShapeLayer layer];
        _rim.fillColor = nil;
        _rim.hidden = YES;
        _highlight = [CAGradientLayer layer];
        _highlight.hidden = YES;
        [self addSubview:_effectView];
        [self addSubview:_fallbackTint];
        [self.layer addSublayer:_highlight];
        [self.layer addSublayer:_rim];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.masksToBounds = YES;
        [self applyStyle];
    }
    return self;
}
- (void)applyStyle {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    _usesRealGlass = NO;
    // 运行时取类（不用 @available：交叉编译链缺 __isPlatformVersionAtLeast 符号；
    // iOS 26 以下取不到类自动走回退，与 ZC 的 #available 分支等价）
    Class glassClass = NSClassFromString(@"UIGlassEffect");
    if (glassClass && [glassClass respondsToSelector:@selector(effectWithStyle:)]) {
        id glass;
        if (_kind == LCDGlassFolder) {
            // ZC HomeFolderGlass：clear 玻璃，不染色，深浅色跟随桌面外观
            glass = ((id (*)(id, SEL, NSInteger))objc_msgSend)(glassClass, @selector(effectWithStyle:), 1 /* UIGlassEffectStyleClear */);
            if ([glass respondsToSelector:@selector(setInteractive:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(glass, @selector(setInteractive:), NO);
            }
            _effectView.overrideUserInterfaceStyle = dark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
        } else if (_kind == LCDGlassDock) {
            // ZC dock：clear 玻璃，浅色模式 lit 一点（white 0.12），深色不染色
            glass = ((id (*)(id, SEL, NSInteger))objc_msgSend)(glassClass, @selector(effectWithStyle:), 1 /* UIGlassEffectStyleClear */);
            if ([glass respondsToSelector:@selector(setTintColor:)]) {
                ((void (*)(id, SEL, id))objc_msgSend)(glass, @selector(setTintColor:), dark ? nil : [[UIColor whiteColor] colorWithAlphaComponent:0.12]);
            }
            if ([glass respondsToSelector:@selector(setInteractive:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(glass, @selector(setInteractive:), NO);
            }
            _effectView.overrideUserInterfaceStyle = dark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
        } else {
            // 启动钮清透版（1.0.8）：clear 玻璃 + 浅白染色（浅色 0.10 / 深色 0.06）+ interactive，
            // 跟随深浅色；亮 rim + 顶部高光在下方统一加，浅色界面上靠亮边与按钮阴影读形。
            glass = ((id (*)(id, SEL, NSInteger))objc_msgSend)(glassClass, @selector(effectWithStyle:), 1 /* UIGlassEffectStyleClear */);
            if ([glass respondsToSelector:@selector(setTintColor:)]) {
                ((void (*)(id, SEL, id))objc_msgSend)(glass, @selector(setTintColor:),
                    [[UIColor whiteColor] colorWithAlphaComponent:dark ? 0.06 : 0.10]);
            }
            if ([glass respondsToSelector:@selector(setInteractive:)]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(glass, @selector(setInteractive:), YES);
            }
            _effectView.overrideUserInterfaceStyle = dark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
        }
        if (glass) {
            _effectView.effect = glass;
            _usesRealGlass = YES;
        }
    }
    if (!_usesRealGlass) {
        // iOS 26 以下回退（照 ZC fallback：ultraThin 材质 + 染色 + 亮 rim）
        _effectView.effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
        _effectView.overrideUserInterfaceStyle = dark ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
        _fallbackTint.backgroundColor = _kind == LCDGlassFolder
            ? [UIColor clearColor] // ZC 回退：纯 ultraThin 材质，不加染色
            : (_kind == LCDGlassLauncher
            ? [[UIColor whiteColor] colorWithAlphaComponent:dark ? 0.06 : 0.10]
            : (dark ? [[UIColor blackColor] colorWithAlphaComponent:0.20]
                    : [[UIColor whiteColor] colorWithAlphaComponent:0.12]));
    }
    _fallbackTint.hidden = _usesRealGlass;
    if (_kind == LCDGlassLauncher) {
        // 清透版亮边 + 顶部镜面高光（真玻璃与回退路径都加，参数一致）
        _rim.strokeColor = [[UIColor whiteColor] colorWithAlphaComponent:dark ? 0.45 : 0.60].CGColor;
        _rim.lineWidth = 1.25;
        _rim.hidden = NO;
        _highlight.colors = @[(id)[[UIColor whiteColor] colorWithAlphaComponent:dark ? 0.22 : 0.35].CGColor,
                              (id)[[UIColor whiteColor] colorWithAlphaComponent:0.0].CGColor];
        _highlight.locations = @[@0.0, @0.55];
        _highlight.startPoint = CGPointMake(0.5, 0.0);
        _highlight.endPoint = CGPointMake(0.5, 1.0);
        _highlight.hidden = NO;
    } else if (_kind == LCDGlassFolder) {
        // ZC folderGlassRim：白 0.16、宽 0.75（真玻璃路径不描边，与 ZC 一致）
        _rim.strokeColor = [[UIColor whiteColor] colorWithAlphaComponent:0.16].CGColor;
        _rim.lineWidth = 0.75;
        _rim.hidden = _usesRealGlass;
        _highlight.hidden = YES;
    } else {
        _rim.strokeColor = [[UIColor whiteColor] colorWithAlphaComponent:0.24].CGColor;
        _rim.lineWidth = 1.0;
        _rim.hidden = _usesRealGlass;
        _highlight.hidden = YES;
    }
    self.layer.cornerRadius = _cornerRadius;
    [self setNeedsLayout];
}
- (void)setKind:(LCDGlassKind)kind { _kind = kind; [self applyStyle]; }
- (void)setCornerRadius:(CGFloat)r { _cornerRadius = r; [self applyStyle]; }
- (void)traitCollectionDidChange:(UITraitCollection *)prev {
    [super traitCollectionDidChange:prev];
    if (prev.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self applyStyle];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _effectView.frame = self.bounds;
    _fallbackTint.frame = self.bounds;
    if (_usesRealGlass) {
        // 与 ZC HomeFolderGlass 一致：玻璃圆角走 cornerConfiguration（运行时取类，同上）
        Class radiusClass = NSClassFromString(@"UICornerRadius");
        Class configClass = NSClassFromString(@"UICornerConfiguration");
        if (radiusClass && configClass &&
            [radiusClass respondsToSelector:@selector(fixedRadius:)] &&
            [configClass respondsToSelector:@selector(configurationWithRadius:)] &&
            [_effectView respondsToSelector:@selector(setCornerConfiguration:)]) {
            id radius = ((id (*)(id, SEL, CGFloat))objc_msgSend)(radiusClass, @selector(fixedRadius:), _cornerRadius);
            id config = radius ? ((id (*)(id, SEL, id))objc_msgSend)(configClass, @selector(configurationWithRadius:), radius) : nil;
            if (config) {
                ((void (*)(id, SEL, id))objc_msgSend)(_effectView, @selector(setCornerConfiguration:), config);
            }
        }
    }
    _effectView.layer.cornerRadius = _cornerRadius;
    _effectView.layer.cornerCurve = kCACornerCurveContinuous;
    _effectView.layer.masksToBounds = YES;
    _fallbackTint.layer.cornerRadius = _cornerRadius;
    _fallbackTint.layer.cornerCurve = kCACornerCurveContinuous;
    _fallbackTint.layer.masksToBounds = YES;
    CGRect rimRect = CGRectInset(self.bounds, 0.5, 0.5);
    _rim.path = [UIBezierPath bezierPathWithRoundedRect:rimRect cornerRadius:MAX(0, _cornerRadius - 0.5)].CGPath;
    _highlight.frame = self.bounds;
}
@end

// MARK: - 图标视图（ZC 原版管线：圆角 0.26 连续、rim 白 0.035 双描边 plusLighter、标签 12pt medium、按压变暗、无阴影）
//
// 参数照 ZC 原版 HomeDesign/HomeIconRim/HomeJiggle/HomeMinusBadge：
//   - rim：白 0.035，线宽 1.0 与 0.5 两层，plusLighter 混合（边缘提亮约 18/255）
//   - 抖动：倾斜 0.03 rad + 位移 0.4pt，三路不同周期（0.128/0.134/0.142s），
//     bezier(0.36,0)-(0.63,1) 缓动，种子相位错开
//   - 卸载角标：22pt，中心距图标左上角 3pt
//   - 文件夹瓷砖：玻璃 + 前 9 个小图标 3×3（mini 13pt、gap 3pt，按 iconSize/68 缩放，下限 1）

static const CGFloat LCDIconCornerFraction = 0.26;

// ZC folderMini：mini 尺寸与间隙（iconSize<68 时不缩小）
static void LCDFolderMiniMetrics(CGFloat iconSize, CGFloat *mini, CGFloat *gap) {
    CGFloat scale = MAX(iconSize / 68.0, 1.0);
    *mini = 13 * scale;
    *gap = 3 * scale;
}

@interface LCDIconView : UIView
@property (nonatomic, strong) LCDEntry *entry;
@property (nonatomic, readonly) LCDAppItem *item; // app 条目时为客体，文件夹时 nil
@property (nonatomic) BOOL showsLabel;
@property (nonatomic) BOOL editing;
@property (nonatomic) BOOL showsBadge; // 文件夹不显示卸载角标（文件夹内 app 的角标在面板里）
@property (nonatomic, copy) void (^onBadgeTap)(LCDIconView *);
- (void)setIconSize:(CGFloat)size;
- (void)refreshIcon;
- (void)setPressed:(BOOL)pressed;
- (void)startJiggle;
- (void)stopJiggle;
// 合并高亮（拖动悬停待入文件夹）：app 目标长出玻璃瓷砖（1.25 倍）且图标缩到 0.82；
// 文件夹目标整体放大 1.12。照 ZC mergeTileScale/mergeIconScale/mergeFolderScale。
- (void)setMergeHighlight:(BOOL)on;
@end

@implementation LCDIconView {
    UIImageView *_imageView;
    UIView *_pressOverlay;
    CAShapeLayer *_rim1;
    CAShapeLayer *_rim2;
    UILabel *_label;
    UIButton *_badge;
    CGFloat _iconSize;
    // 文件夹瓷砖
    LCDGlassView *_folderGlass;
    NSMutableArray<UIImageView *> *_miniViews;
    // 合并高亮的瓷砖背板（app 目标专用）
    LCDGlassView *_mergeTile;
    BOOL _mergeHighlight;
    NSUInteger _jiggleSeed;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _iconSize = 68;
        _showsBadge = YES;
        _jiggleSeed = arc4random_uniform(100000);
        _mergeTile = [[LCDGlassView alloc] initWithKind:LCDGlassFolder cornerRadius:68 * LCDIconCornerFraction];
        _mergeTile.hidden = YES;
        _mergeTile.alpha = 0;
        [self addSubview:_mergeTile];
        _folderGlass = [[LCDGlassView alloc] initWithKind:LCDGlassFolder cornerRadius:68 * LCDIconCornerFraction];
        _folderGlass.hidden = YES;
        [self addSubview:_folderGlass];
        _miniViews = [NSMutableArray array];
        for (int i = 0; i < 9; i++) {
            UIImageView *mv = [[UIImageView alloc] init];
            mv.contentMode = UIViewContentModeScaleAspectFill;
            mv.layer.cornerCurve = kCACornerCurveContinuous;
            mv.layer.masksToBounds = YES;
            mv.hidden = YES;
            [_miniViews addObject:mv];
            [self addSubview:mv];
        }
        _imageView = [[UIImageView alloc] init];
        _imageView.contentMode = UIViewContentModeScaleAspectFill;
        _imageView.layer.cornerCurve = kCACornerCurveContinuous;
        _imageView.layer.masksToBounds = YES;
        _pressOverlay = [[UIView alloc] init];
        _pressOverlay.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.3];
        _pressOverlay.alpha = 0;
        _pressOverlay.userInteractionEnabled = NO;
        _pressOverlay.layer.cornerCurve = kCACornerCurveContinuous;
        _pressOverlay.layer.masksToBounds = YES;
        _rim1 = [CAShapeLayer layer];
        _rim1.fillColor = nil;
        _rim1.strokeColor = [[UIColor whiteColor] colorWithAlphaComponent:0.035].CGColor;
        _rim1.lineWidth = 1.0;
        _rim2 = [CAShapeLayer layer];
        _rim2.fillColor = nil;
        _rim2.strokeColor = [[UIColor whiteColor] colorWithAlphaComponent:0.035].CGColor;
        _rim2.lineWidth = 0.5;
        // ZC rim 用 plusLighter 混合：无论底色都等量提亮边缘
        @try {
            _rim1.compositingFilter = (id)@"plusLighter";
            _rim2.compositingFilter = (id)@"plusLighter";
        } @catch (NSException *e) {}
        _label = [[UILabel alloc] init];
        _label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        _label.textColor = [UIColor whiteColor];
        _label.textAlignment = NSTextAlignmentCenter;
        _label.lineBreakMode = NSLineBreakByTruncatingTail;
        _label.numberOfLines = 1;
        _label.layer.shadowColor = [UIColor blackColor].CGColor;
        _label.layer.shadowOpacity = 0.45;
        _label.layer.shadowRadius = 2.0;
        _label.layer.shadowOffset = CGSizeMake(0, 0.5);
        _badge = [UIButton buttonWithType:UIButtonTypeCustom];
        _badge.hidden = YES;
        [_badge addTarget:self action:@selector(badgeTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_imageView];
        [self addSubview:_pressOverlay];
        [self.layer addSublayer:_rim1];
        [self.layer addSublayer:_rim2];
        [self addSubview:_label];
        [self addSubview:_badge];
    }
    return self;
}
- (LCDAppItem *)item { return _entry.app; }
- (void)setEntry:(LCDEntry *)entry {
    _entry = entry;
    _label.text = entry.folder ? entry.folder.name : entry.app.displayName;
    [self refreshIcon];
    [self setNeedsLayout];
}
- (void)setShowsLabel:(BOOL)v { _showsLabel = v; _label.hidden = !v; [self setNeedsLayout]; }
- (void)setIconSize:(CGFloat)size { _iconSize = size; [self setNeedsLayout]; }
- (UIImage *)iconImageForItem:(LCDAppItem *)item {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    UIImage *img = dark ? (item.iconDark ?: item.iconLight) : (item.iconLight ?: item.iconDark);
    return img ?: [self placeholderIconForItem:item];
}
- (void)refreshIcon {
    BOOL isFolder = _entry.folder != nil;
    _folderGlass.hidden = !isFolder;
    _imageView.hidden = isFolder;
    _pressOverlay.hidden = isFolder;
    _rim1.hidden = isFolder;
    _rim2.hidden = isFolder;
    if (isFolder) {
        NSArray<LCDAppItem *> *items = _entry.folder.items;
        for (NSInteger i = 0; i < 9; i++) {
            UIImageView *mv = _miniViews[i];
            if (i < (NSInteger)items.count) {
                mv.image = [self iconImageForItem:items[i]];
                mv.hidden = NO;
            } else {
                mv.hidden = YES;
            }
        }
    } else {
        for (UIImageView *mv in _miniViews) mv.hidden = YES;
        _imageView.image = _entry.app ? [self iconImageForItem:_entry.app] : nil;
    }
}
- (UIImage *)placeholderIconForItem:(LCDAppItem *)item {
    CGFloat s = 180;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), YES, 1);
    [[UIColor systemGray3Color] setFill];
    UIRectFill(CGRectMake(0, 0, s, s));
    NSString *letter = item.displayName.length ? [item.displayName substringToIndex:1] : @"?";
    NSDictionary *attrs = @{NSFontAttributeName: [UIFont systemFontOfSize:84 weight:UIFontWeightSemibold],
                            NSForegroundColorAttributeName: [UIColor whiteColor]};
    CGSize ts = [letter sizeWithAttributes:attrs];
    [letter drawAtPoint:CGPointMake((s - ts.width) / 2, (s - ts.height) / 2) withAttributes:attrs];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}
- (void)setPressed:(BOOL)pressed { _pressOverlay.alpha = pressed ? 1 : 0; }
- (void)setEditing:(BOOL)editing {
    _editing = editing;
    _badge.hidden = !(editing && _showsBadge && !_entry.folder);
    if (editing) [self startJiggle]; else [self stopJiggle];
}
// ZC HomeJiggle：倾斜 0.03 rad（周期 0.128s）+ 横移 0.4pt（0.134s）+ 纵移 0.4pt（0.142s），
// bezier(0.36,0)-(0.63,1)，种子相位错开（0~0.99s）。
- (void)startJiggle {
    if ([self.layer animationForKey:@"jiggleTilt"]) return;
    CAMediaTimingFunction *curve = [CAMediaTimingFunction functionWithControlPoints:0.36 :0 :0.63 :1];
    CFTimeInterval now = CACurrentMediaTime();
    CABasicAnimation *tilt = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    tilt.fromValue = @(-0.03);
    tilt.toValue = @(0.03);
    tilt.duration = 0.128;
    tilt.autoreverses = YES;
    tilt.repeatCount = HUGE_VALF;
    tilt.timingFunction = curve;
    tilt.beginTime = now + ((_jiggleSeed * 2654435761u) % 100) / 100.0;
    [self.layer addAnimation:tilt forKey:@"jiggleTilt"];
    CABasicAnimation *sx = [CABasicAnimation animationWithKeyPath:@"transform.translation.x"];
    sx.fromValue = @(-0.4);
    sx.toValue = @(0.4);
    sx.duration = 0.134;
    sx.autoreverses = YES;
    sx.repeatCount = HUGE_VALF;
    sx.timingFunction = curve;
    sx.beginTime = now + (((_jiggleSeed + 37) * 2246822519u) % 100) / 100.0;
    [self.layer addAnimation:sx forKey:@"jiggleX"];
    CABasicAnimation *sy = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
    sy.fromValue = @(-0.4);
    sy.toValue = @(0.4);
    sy.duration = 0.142;
    sy.autoreverses = YES;
    sy.repeatCount = HUGE_VALF;
    sy.timingFunction = curve;
    sy.beginTime = now + (((_jiggleSeed + 71) * 3266489917u) % 100) / 100.0;
    [self.layer addAnimation:sy forKey:@"jiggleY"];
}
- (void)stopJiggle {
    [self.layer removeAnimationForKey:@"jiggleTilt"];
    [self.layer removeAnimationForKey:@"jiggleX"];
    [self.layer removeAnimationForKey:@"jiggleY"];
}
- (void)setMergeHighlight:(BOOL)on {
    if (_mergeHighlight == on) return;
    _mergeHighlight = on;
    BOOL isFolder = _entry.folder != nil;
    if (on && !isFolder) {
        _mergeTile.hidden = NO;
        [self bringSubviewToFront:_mergeTile];
        [self sendSubviewToBack:_mergeTile];
    }
    [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        if (isFolder) {
            self.transform = on ? CGAffineTransformMakeScale(1.12, 1.12) : CGAffineTransformIdentity;
        } else {
            self->_mergeTile.alpha = on ? 1 : 0;
            CGAffineTransform t = on ? CGAffineTransformMakeScale(0.82, 0.82) : CGAffineTransformIdentity;
            self->_imageView.transform = t;
            self->_pressOverlay.transform = t;
        }
    } completion:^(BOOL finished) {
        if (!on) self->_mergeTile.hidden = YES;
    }];
}
- (void)badgeTapped { if (self.onBadgeTap) self.onBadgeTap(self); }
- (UIImage *)badgeImage {
    CGFloat s = 22;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 0.5), 1.5, [[UIColor blackColor] colorWithAlphaComponent:0.35].CGColor);
    [[UIColor colorWithRed:0.92 green:0.92 blue:0.94 alpha:1] setFill];
    CGContextFillEllipseInRect(ctx, CGRectMake(1, 1, s - 2, s - 2));
    CGContextSetShadowWithColor(ctx, CGSizeZero, 0, nil);
    [[UIColor darkGrayColor] setFill];
    CGContextFillRect(ctx, CGRectMake(6, s / 2 - 1.1, s - 12, 2.2));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat iconX = (w - _iconSize) / 2;
    CGRect iconFrame = CGRectMake(iconX, 0, _iconSize, _iconSize);
    _imageView.frame = iconFrame;
    _imageView.layer.cornerRadius = _iconSize * LCDIconCornerFraction;
    _pressOverlay.frame = iconFrame;
    _pressOverlay.layer.cornerRadius = _iconSize * LCDIconCornerFraction;
    CGRect rimRect = CGRectInset(iconFrame, 0.5, 0.5);
    _rim1.path = [UIBezierPath bezierPathWithRoundedRect:rimRect cornerRadius:_iconSize * LCDIconCornerFraction - 0.5].CGPath;
    CGRect rimRect2 = CGRectInset(iconFrame, 0.25, 0.25);
    _rim2.path = [UIBezierPath bezierPathWithRoundedRect:rimRect2 cornerRadius:_iconSize * LCDIconCornerFraction - 0.25].CGPath;
    // 文件夹瓷砖：玻璃与图标同框同圆角；mini 3×3 居中（ZC HomeFolderIcon）
    _folderGlass.frame = iconFrame;
    _folderGlass.cornerRadius = _iconSize * LCDIconCornerFraction;
    CGFloat mini = 0, gap = 0;
    LCDFolderMiniMetrics(_iconSize, &mini, &gap);
    CGFloat gridSide = mini * 3 + gap * 2;
    CGFloat gridX = iconX + (_iconSize - gridSide) / 2;
    CGFloat gridY = (_iconSize - gridSide) / 2;
    for (NSInteger i = 0; i < 9; i++) {
        UIImageView *mv = _miniViews[i];
        mv.frame = CGRectMake(gridX + (i % 3) * (mini + gap), gridY + (i / 3) * (mini + gap), mini, mini);
        mv.layer.cornerRadius = mini * LCDIconCornerFraction;
    }
    // 合并瓷砖：以图标中心放大 1.25 倍（ZC mergeTileScale）
    CGFloat tileSide = _iconSize * 1.25;
    _mergeTile.frame = CGRectMake(iconX + (_iconSize - tileSide) / 2, (_iconSize - tileSide) / 2, tileSide, tileSide);
    _mergeTile.cornerRadius = tileSide * LCDIconCornerFraction;
    // 标签：图标下 5pt，行高 14.3（ZC labelSpacing/labelLineHeight）
    _label.frame = CGRectMake(-6, _iconSize + 5, w + 12, 14.3);
    [_badge setImage:[self badgeImage] forState:UIControlStateNormal];
    // 角标中心距图标左上角 3pt（ZC minusBadgeInset）
    _badge.frame = CGRectMake(iconX + 3 - 11, 3 - 11, 22, 22);
}
- (void)traitCollectionDidChange:(UITraitCollection *)prev {
    [super traitCollectionDidChange:prev];
    if (prev.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self refreshIcon];
}
@end

// MARK: - 在线更新（手动检查、版本比对、SHA-256 校验、对话框确认、覆盖安装）

static NSString *LCDSHA256Hex(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [hex appendFormat:@"%02x", digest[i]];
    return hex;
}

// 版本比对：逐段数字比较，remote > installed 才算有更新。
static NSComparisonResult LCDCompareVersions(NSString *a, NSString *b) {
    NSArray<NSString *> *pa = [a componentsSeparatedByString:@"."];
    NSArray<NSString *> *pb = [b componentsSeparatedByString:@"."];
    NSUInteger n = MAX(pa.count, pb.count);
    for (NSUInteger i = 0; i < n; i++) {
        NSInteger va = i < pa.count ? pa[i].integerValue : 0;
        NSInteger vb = i < pb.count ? pb[i].integerValue : 0;
        if (va != vb) return va > vb ? NSOrderedDescending : NSOrderedAscending;
    }
    return NSOrderedSame;
}

// LC 主程序的 checkCodeSignature（LCMachOUtils）：签名存在且 LV 校验通过才为真。
// 未签名包返回假——LC 会在装载时给 tweak 签名，故这里只作记录，完整性以 SHA-256 为准。
static BOOL LCDCheckCodeSignature(NSString *path) {
    typedef bool (*Fn)(const char *);
    static Fn fn;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ fn = (Fn)dlsym(RTLD_DEFAULT, "checkCodeSignature"); });
    if (!fn) { LCDLog(@"update: checkCodeSignature symbol not found"); return NO; }
    return fn(path.UTF8String);
}

static NSString *LCDOwnDylibPath(void) {
    Dl_info info;
    if (dladdr((const void *)LCDOwnDylibPath, &info) && info.dli_fname) {
        return [NSString stringWithUTF8String:info.dli_fname];
    }
    return nil;
}

// MARK: 回退备份存放（Documents/LCDesktop/backup，不进 LC 模块文件夹）
//
// 1.0.11 及以前把备份写在模块同目录（LCDesktop.dylib.bak），会出现在 LC 模块列表里。
// 1.0.12 起备份与更新/回退临时文件都放自有数据目录；旧备份在载入时迁移（保最新一份）。

static NSString *LCDBackupDirectoryPath(void) {
    NSString *dir = [LCDHomePath() stringByAppendingPathComponent:@"backup"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static NSString *LCDNewBackupPath(void) {
    NSString *name = LCDOwnDylibPath().lastPathComponent;
    if (!name.length) name = @"LCDesktop.dylib";
    return [LCDBackupDirectoryPath() stringByAppendingPathComponent:[name stringByAppendingString:@".bak"]];
}

static BOOL LCDFileNonEmpty(NSString *path) {
    if (!path.length) return NO;
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    return attrs && [attrs fileSize] > 0;
}

static NSDate *LCDFileModDate(NSString *path) {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    return [attrs fileModificationDate];
}

// 把 src 的内容替换到 dst（先落暂存文件再换入，失败时 dst 与 src 都保持原样）；
// removeSource 为真时成功后删 src。跨目录 move 失败时回退 copy+remove。
static BOOL LCDReplaceFileWithFile(NSString *src, NSString *dst, BOOL removeSource) {
    if (!src.length || !dst.length) return NO;
    if ([src isEqualToString:dst]) return LCDFileNonEmpty(dst);
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:dst.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *staging = [dst stringByAppendingString:@".migrating"];
    [fm removeItemAtPath:staging error:nil];
    NSError *err = nil;
    if (![fm copyItemAtPath:src toPath:staging error:&err] || !LCDFileNonEmpty(staging)) {
        LCDLog(@"backup: stage copy failed %@ -> %@ (%@)", src, staging, err.localizedDescription);
        [fm removeItemAtPath:staging error:nil];
        return NO;
    }
    [fm removeItemAtPath:dst error:nil];
    if (![fm moveItemAtPath:staging toPath:dst error:&err]) {
        // 同卷 move 一般不会失败；兜底再 copy 一次
        if (![fm copyItemAtPath:staging toPath:dst error:&err]) {
            LCDLog(@"backup: replace failed %@ -> %@ (%@)", staging, dst, err.localizedDescription);
            [fm removeItemAtPath:staging error:nil];
            return NO;
        }
        [fm removeItemAtPath:staging error:nil];
    }
    if (removeSource) [fm removeItemAtPath:src error:nil];
    return LCDFileNonEmpty(dst);
}

// 载入时迁移旧备份并清理 LCD 自有残留文件（只动按自身路径派生的确切文件名）。
// 只跑一次；backupPath 首次被问时也会触发，保证设置页/更新/回退读到的都是新位置。
static void LCDMigrateLegacyBackupIfNeeded(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *own = LCDOwnDylibPath();
        if (!own.length) return;
        NSFileManager *fm = [NSFileManager defaultManager];
        NSString *newBak = LCDNewBackupPath();
        NSString *newMeta = [newBak stringByAppendingString:@".version"];
        NSString *legacyBak = [own stringByAppendingString:@".bak"];
        NSString *legacyMeta = [legacyBak stringByAppendingString:@".version"];

        if (LCDFileNonEmpty(legacyBak)) {
            BOOL preferLegacy = !LCDFileNonEmpty(newBak);
            if (!preferLegacy) {
                NSDate *ld = LCDFileModDate(legacyBak);
                NSDate *nd = LCDFileModDate(newBak);
                preferLegacy = ld && (!nd || [ld compare:nd] == NSOrderedDescending);
            }
            if (preferLegacy) {
                if (LCDReplaceFileWithFile(legacyBak, newBak, YES)) {
                    if ([fm fileExistsAtPath:legacyMeta]) {
                        LCDReplaceFileWithFile(legacyMeta, newMeta, YES);
                    } else {
                        [fm removeItemAtPath:newMeta error:nil]; // 旧元数据不描述新备份，删掉走二进制扫描
                    }
                    LCDLog(@"backup: migrated legacy backup %@ -> %@", legacyBak, newBak);
                } else {
                    LCDLog(@"backup: legacy migration failed %@ -> %@", legacyBak, newBak);
                }
            } else {
                [fm removeItemAtPath:legacyBak error:nil];
                [fm removeItemAtPath:legacyMeta error:nil];
                LCDLog(@"backup: removed legacy backup %@ (newer backup kept at %@)", legacyBak, newBak);
            }
        } else {
            if ([fm fileExistsAtPath:legacyBak]) {
                [fm removeItemAtPath:legacyBak error:nil];
                LCDLog(@"backup: removed empty legacy backup %@", legacyBak);
            }
            if ([fm fileExistsAtPath:legacyMeta]) {
                if (LCDFileNonEmpty(newBak) && ![fm fileExistsAtPath:newMeta]) {
                    LCDReplaceFileWithFile(legacyMeta, newMeta, YES);
                    LCDLog(@"backup: migrated orphan legacy metadata -> %@", newMeta);
                } else {
                    [fm removeItemAtPath:legacyMeta error:nil];
                    LCDLog(@"backup: removed orphan legacy metadata %@", legacyMeta);
                }
            }
        }

        // 残留的回退交换文件：备份缺失时它就是被换下的版本，回收为备份；否则是过期残留，删除。
        for (NSString *swap in @[[own stringByAppendingString:@".swap"], [newBak stringByAppendingString:@".swap"]]) {
            if (![fm fileExistsAtPath:swap]) continue;
            if (!LCDFileNonEmpty(newBak) && LCDFileNonEmpty(swap)) {
                if (LCDReplaceFileWithFile(swap, newBak, YES)) {
                    [fm removeItemAtPath:newMeta error:nil];
                    LCDLog(@"backup: recovered interrupted swap %@ as backup", swap);
                }
            } else {
                [fm removeItemAtPath:swap error:nil];
                LCDLog(@"backup: removed stale swap file %@", swap);
            }
        }
        // 残留的下载临时文件（载入时不可能有更新在跑，一律过期）
        NSString *newTmp = [LCDBackupDirectoryPath() stringByAppendingPathComponent:[own.lastPathComponent stringByAppendingString:@".new"]];
        for (NSString *tmp in @[[own stringByAppendingString:@".new"], newTmp,
                                [own stringByAppendingString:@".migrating"],
                                [newBak stringByAppendingString:@".migrating"], [newMeta stringByAppendingString:@".migrating"],
                                [[newBak stringByAppendingString:@".swap"] stringByAppendingString:@".migrating"]]) {
            if ([fm fileExistsAtPath:tmp]) {
                [fm removeItemAtPath:tmp error:nil];
                LCDLog(@"backup: removed stale temp file %@", tmp);
            }
        }
    });
}

typedef NS_ENUM(NSInteger, LCDUpdateState) {
    LCDUpdateIdle = 0,
    LCDUpdateChecking,
    LCDUpdateDownloading,
    LCDUpdateReadyToInstall, // 已下载校验通过，待用户确认安装（实际替换在确认后）
    LCDUpdateFailed,
};

@interface LCDUpdater : NSObject <NSURLSessionDownloadDelegate>
@property (nonatomic, readonly) LCDUpdateState state;
@property (nonatomic, copy, readonly) NSString *statusText;
@property (nonatomic, copy, readonly) NSString *remoteVersion;
@property (nonatomic, copy, readonly) NSString *remoteNotes;
@property (nonatomic, strong, readonly) NSDate *lastCheckDate; // 上次成功检查时间（面板「上次…」展示，持久化）
@property (nonatomic) double downloadProgress; // -1 不定
@property (nonatomic, copy) void (^onStateChange)(void);
+ (instancetype)shared;
- (void)checkForUpdate;      // 手动触发；已在检查/下载时直接回调当前状态，不重复发起
- (void)downloadAndInstall;  // 用户在对话框确认后调用：下载→校验→覆盖→提示重启
- (BOOL)hasBackup;           // 是否有可回退的备份（Documents/LCDesktop/backup）
- (NSString *)backupVersion; // 备份版本（元数据优先，其次扫二进制内嵌版本；读不出返回 nil）
- (void)rollbackToBackup;    // 与备份互换（可逆）→自动签名→重启弹窗
@end

@implementation LCDUpdater {
    NSURLSession *_session;
    NSURLSessionDownloadTask *_task;
    NSDictionary *_remoteInfo;
    NSString *_baseUsed;
    NSMutableArray<NSString *> *_bases;
    NSUInteger _baseIndex;
    BOOL _installMode;
}
+ (instancetype)shared {
    static LCDUpdater *u;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ u = [[LCDUpdater alloc] init]; });
    return u;
}
- (instancetype)init {
    if ((self = [super init])) {
        _state = LCDUpdateIdle;
        _statusText = [NSString stringWithFormat:@"当前版本 %@", LCDVersion];
        _downloadProgress = -1;
        // 面板展示用：恢复上次检查的最新版本/时间（下载仍需本次检查拿到的完整信息，不凭持久化值直接装）
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        id lastCheck = [ud objectForKey:@"LCDUpdateLastCheck"];
        _lastCheckDate = [lastCheck isKindOfClass:[NSDate class]] ? lastCheck : nil;
        id savedRemote = [ud objectForKey:@"LCDUpdateRemoteVersion"];
        _remoteVersion = [savedRemote isKindOfClass:[NSString class]] ? savedRemote : nil;
        id savedNotes = [ud objectForKey:@"LCDUpdateRemoteNotes"];
        _remoteNotes = [savedNotes isKindOfClass:[NSString class]] ? savedNotes : @"";
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 30;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:[NSOperationQueue mainQueue]];
    }
    return self;
}
- (void)setState:(LCDUpdateState)state status:(NSString *)status {
    // 状态扇出点：onStateChange 直达设置页 UIKit、通知直达 LCDManager 的弹窗逻辑，
    // 无论调用方在哪个队列，整体切回主队列（主线程调用时内联，顺序不变）。
    LCDRunOnMain(@"updater setState", ^{
        self->_state = state;
        self->_statusText = status;
        LCDLog(@"update: state=%ld %@", (long)state, status);
        if (self.onStateChange) self.onStateChange();
        [[NSNotificationCenter defaultCenter] postNotificationName:@"LCDUpdateStateChanged" object:nil];
    });
}
- (NSArray<NSString *> *)bases {
    // 主源 raw，兜底 jsDelivr；都带时间戳防缓存
    return @[@"https://raw.githubusercontent.com/Jonny-Zhou/LCTweaks/main/LCDesktop/",
             @"https://cdn.jsdelivr.net/gh/Jonny-Zhou/LCTweaks@main/LCDesktop/"];
}
- (void)checkForUpdate {
    if (_state == LCDUpdateChecking || _state == LCDUpdateDownloading) {
        LCDRunOnMain(@"updater checkForUpdate busy", ^{
            if (self.onStateChange) self.onStateChange();
        });
        return;
    }
    _installMode = NO;
    _bases = [[self bases] mutableCopy];
    _baseIndex = 0;
    [self setState:LCDUpdateChecking status:@"正在检查更新…"];
    [self fetchVersionInfo];
}
- (void)fetchVersionInfo {
    if (_baseIndex >= _bases.count) {
        [self setState:LCDUpdateFailed status:@"检查失败：无法获取更新信息"];
        return;
    }
    NSString *base = _bases[_baseIndex];
    NSString *urlStr = [NSString stringWithFormat:@"%@version.json?t=%lld", base, (long long)[NSDate date].timeIntervalSince1970];
    NSURL *url = [NSURL URLWithString:urlStr];
    __weak typeof(self) weak = self;
    [[_session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        typeof(self) self = weak;
        if (!self) return;
        // 回调队列不作假设：改 ivar + setState 扇出全部切回主队列
        LCDRunOnMain(@"updater fetchVersionInfo completion", ^{
        NSHTTPURLResponse *http = (NSHTTPURLResponse *)resp;
        NSDictionary *info = nil;
        if (data && http.statusCode == 200) info = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        // 字段不全的 version.json（旧缓存/坏源）直接跳过，换下一个源
        if (![info isKindOfClass:[NSDictionary class]] || ![info[@"version"] isKindOfClass:[NSString class]] ||
            ![info[@"sha256"] isKindOfClass:[NSString class]] || ![info[@"sha256"] length] ||
            ![info[@"size"] isKindOfClass:[NSNumber class]]) {
            LCDLog(@"update: version.json bad from %@ (status %ld, err %@)", base, (long)http.statusCode, err.localizedDescription);
            self->_baseIndex++;
            [self fetchVersionInfo];
            return;
        }
        self->_remoteInfo = info;
        self->_baseUsed = base;
        self->_remoteVersion = info[@"version"];
        self->_remoteNotes = info[@"notes"] ?: @"";
        self->_lastCheckDate = [NSDate date];
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        [ud setObject:self->_lastCheckDate forKey:@"LCDUpdateLastCheck"];
        [ud setObject:self->_remoteVersion forKey:@"LCDUpdateRemoteVersion"];
        [ud setObject:self->_remoteNotes forKey:@"LCDUpdateRemoteNotes"];
        if (LCDCompareVersions(self->_remoteVersion, LCDVersion) == NSOrderedDescending) {
            [self setState:LCDUpdateReadyToInstall status:[NSString stringWithFormat:@"发现新版本 %@", self->_remoteVersion]];
        } else {
            [self setState:LCDUpdateIdle status:[NSString stringWithFormat:@"已是最新版本 %@", LCDVersion]];
        }
        });
    }] resume];
}
- (void)downloadAndInstall {
    if (_state == LCDUpdateDownloading) return;
    if (!_remoteInfo) { [self checkForUpdate]; return; }
    if (LCDCompareVersions(_remoteVersion, LCDVersion) != NSOrderedDescending) return;
    _installMode = YES;
    _downloadProgress = -1;
    [self setState:LCDUpdateDownloading status:@"正在下载更新…"];
    [self startDownload];
}
- (void)startDownload {
    NSString *file = _remoteInfo[@"dylib"] ?: @"LCDesktop.dylib";
    NSString *urlStr = [NSString stringWithFormat:@"%@%@?t=%lld", _baseUsed, file, (long long)[NSDate date].timeIntervalSince1970];
    _task = [_session downloadTaskWithURL:[NSURL URLWithString:urlStr]];
    [_task resume];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
      didWriteData:(int64_t)written totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected {
    _downloadProgress = expected > 0 ? (double)total / (double)expected : -1;
    LCDRunOnMain(@"updater download progress", ^{
        if (self.onStateChange) self.onStateChange();
    });
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didFinishDownloadingToURL:(NSURL *)location {
    NSData *data = [NSData dataWithContentsOfURL:location];
    NSString *expectSHA = [_remoteInfo[@"sha256"] lowercaseString];
    NSNumber *expectSize = _remoteInfo[@"size"];
    if (!data.length) {
        [self failOrFallback:@"下载内容为空"];
        return;
    }
    if (expectSize && data.length != expectSize.unsignedLongLongValue) {
        LCDLog(@"update: size mismatch got %lu expect %@", (unsigned long)data.length, expectSize);
        [self failOrFallback:@"文件大小校验失败"];
        return;
    }
    NSString *sha = LCDSHA256Hex(data);
    if (expectSHA.length && ![sha isEqualToString:expectSHA]) {
        LCDLog(@"update: sha mismatch got %@ expect %@", sha, expectSHA);
        [self failOrFallback:@"文件校验失败"];
        return;
    }
    // 落盘到自有数据目录的临时文件（不进模块文件夹），校验签名（记录用），再覆盖
    NSString *ownPath = LCDOwnDylibPath();
    if (!ownPath.length) {
        [self setState:LCDUpdateFailed status:@"更新失败：找不到模块文件位置"];
        return;
    }
    NSString *tmpPath = [LCDBackupDirectoryPath() stringByAppendingPathComponent:[ownPath.lastPathComponent stringByAppendingString:@".new"]];
    if (![data writeToFile:tmpPath options:NSDataWritingAtomic error:nil]) {
        [self setState:LCDUpdateFailed status:@"更新失败：写入失败"];
        return;
    }
    BOOL sigOK = LCDCheckCodeSignature(tmpPath);
    LCDLog(@"update: downloaded %@ sha ok, checkCodeSignature=%d (unsigned packages rely on SHA-256; LC signs tweaks on load)", _remoteVersion, sigOK);
    NSString *bakPath = [self backupPath];
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:bakPath error:nil];
    NSError *bakErr = nil;
    if (!bakPath.length || ![fm copyItemAtPath:ownPath toPath:bakPath error:&bakErr]) {
        // 备份写不进去就不替换当前版，保住可回退性
        [fm removeItemAtPath:tmpPath error:nil];
        LCDLog(@"update: backup write failed %@ (%@)", bakPath, bakErr.localizedDescription);
        [self setState:LCDUpdateFailed status:@"更新失败：备份失败"];
        return;
    }
    // 记录备份版本（被替换的当前版本），设置页回退按钮据此显示
    [LCDVersion writeToFile:[bakPath stringByAppendingString:@".version"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    LCDLog(@"update: backup written to %@", bakPath);
    [fm removeItemAtPath:ownPath error:nil];
    if (!LCDReplaceFileWithFile(tmpPath, ownPath, YES)) {
        // 回滚
        [fm removeItemAtPath:ownPath error:nil];
        [fm copyItemAtPath:bakPath toPath:ownPath error:nil];
        [self setState:LCDUpdateFailed status:@"更新失败：替换文件失败，已回滚"];
        return;
    }
    [self autoSignPath:ownPath targetVersion:_remoteVersion verb:@"更新"];
}

// 自动签名：调 LC 的 LCUtils signFilesWithURLs 给新 dylib 签名（与 LC 模块页刷新同入口），
// 签完重启即载入新版，无需手动去模块页刷新。取不到入口/签名失败则回退到 LC 载入时签名。
// 更新与回退共用此路径；完成后发 LCDUpdateInstalled（带目标版本与动词），管理器弹重启窗。
- (void)autoSignPath:(NSString *)ownPath targetVersion:(NSString *)target verb:(NSString *)verb {
    [self setState:LCDUpdateDownloading status:@"正在签名…"];
    Class lcUtils = NSClassFromString(@"LCUtils");
    SEL signSel = NSSelectorFromString(@"signFilesWithURLs:completionHandler:");
    if (lcUtils && [lcUtils respondsToSelector:signSel]) {
        NSURL *fileURL = [NSURL fileURLWithPath:ownPath];
        void (^done)(BOOL, NSError *) = ^(BOOL success, NSError *error) {
            // LC 的签名回调在后台队列触发（SecuritySigner signWithFileURLs 派发到 global 队列，
            // signFiles 直接在该队列调 completion，无主队列派发）。setState 会触发设置页
            // refreshUpdatePanel→reloadData，LCDUpdateInstalled 的观察者会 presentViewController，
            // 这些 UIKit 操作必须切回主队列，否则弹窗会被静默丢弃（1.0.6 重启弹窗不出现的根源）。
            LCDLog(@"update: sign completion on %@ thread", [NSThread isMainThread] ? @"main" : @"background");
            BOOL verified = success && LCDCheckCodeSignature(ownPath);
            LCDLog(@"update: auto-sign success=%d verified=%d err=%@", success, verified, error.localizedDescription);
            LCDRunOnMain(@"updater sign completion", ^{
                [self setState:LCDUpdateIdle status:verified
                    ? [NSString stringWithFormat:@"已%@到 %@ 并完成签名，重启 LC 后生效", verb, target]
                    : [NSString stringWithFormat:@"已%@到 %@，重启 LC 时将自动签名生效", verb, target]];
                [[NSNotificationCenter defaultCenter] postNotificationName:@"LCDUpdateInstalled" object:nil
                                                                  userInfo:@{@"signed": @(verified), @"version": target ?: @"", @"verb": verb}];
            });
        };
        ((void (*)(id, SEL, id, id))objc_msgSend)(lcUtils, signSel, @[fileURL], done);
    } else {
        LCDLog(@"update: LCUtils sign entry not reachable, fallback to sign-on-load");
        // 与签名路径一致切回主队列再发状态/通知（此路径当前已在主队列，派发无害且防未来回归）
        LCDRunOnMain(@"updater sign fallback", ^{
            [self setState:LCDUpdateIdle status:[NSString stringWithFormat:@"已%@到 %@，重启 LC 时将自动签名生效", verb, target]];
            [[NSNotificationCenter defaultCenter] postNotificationName:@"LCDUpdateInstalled" object:nil
                                                              userInfo:@{@"signed": @NO, @"version": target ?: @"", @"verb": verb}];
        });
    }
}

// MARK: 回退到上一版本（与备份互换，可逆）

- (NSString *)backupPath {
    LCDMigrateLegacyBackupIfNeeded();
    return LCDOwnDylibPath().length ? LCDNewBackupPath() : nil;
}
- (BOOL)hasBackup {
    NSString *bak = [self backupPath];
    if (!bak) return NO;
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:bak error:nil];
    return attrs && [attrs fileSize] > 0;
}
- (NSString *)backupVersion {
    NSString *bak = [self backupPath];
    if (!bak) return nil;
    NSString *meta = [NSString stringWithContentsOfFile:[bak stringByAppendingString:@".version"] encoding:NSUTF8StringEncoding error:nil];
    meta = [meta stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (meta.length) return meta;
    // 旧备份无元数据：扫二进制里的内嵌版本串（形如 1.0.7 的独立串），唯一才采信
    NSData *data = [NSData dataWithContentsOfFile:bak];
    if (!data.length) return nil;
    NSString *text = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"(?<![0-9.])1\\.0\\.[0-9]+(?![0-9.])" options:0 error:nil];
    NSMutableSet<NSString *> *found = [NSMutableSet set];
    [re enumerateMatchesInString:text options:0 range:NSMakeRange(0, text.length) usingBlock:^(NSTextCheckingResult *m, NSMatchingFlags f, BOOL *stop) {
        [found addObject:[text substringWithRange:m.range]];
    }];
    return found.count == 1 ? found.anyObject : nil;
}
- (void)rollbackToBackup {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"updater rollback", ^{ [self rollbackToBackup]; }); return; }
    if (_state == LCDUpdateChecking || _state == LCDUpdateDownloading) {
        LCDLog(@"rollback: busy (state=%ld), ignored", (long)_state);
        return;
    }
    NSString *ownPath = LCDOwnDylibPath();
    NSString *bakPath = [self backupPath];
    if (!ownPath.length || ![self hasBackup]) {
        [self setState:LCDUpdateFailed status:@"回退失败：没有可用的备份"];
        return;
    }
    NSString *target = [self backupVersion] ?: @"上一版本";
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *tmpPath = [bakPath stringByAppendingString:@".swap"]; // 交换文件也放备份目录，不进模块文件夹
    [fm removeItemAtPath:tmpPath error:nil];
    // 互换：当前→tmp，备份→当前，tmp→备份（回退后仍可再回退回来）
    if (!LCDReplaceFileWithFile(ownPath, tmpPath, YES)) {
        [self setState:LCDUpdateFailed status:@"回退失败：替换文件失败"];
        LCDLog(@"rollback: move current failed");
        return;
    }
    if (!LCDReplaceFileWithFile(bakPath, ownPath, YES)) {
        LCDReplaceFileWithFile(tmpPath, ownPath, YES); // 还原
        [self setState:LCDUpdateFailed status:@"回退失败：替换文件失败，已还原"];
        LCDLog(@"rollback: move backup failed");
        return;
    }
    LCDReplaceFileWithFile(tmpPath, bakPath, YES);
    // 新备份 = 刚被换下的当前版本（运行中的 LCDVersion）
    [LCDVersion writeToFile:[bakPath stringByAppendingString:@".version"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    _remoteVersion = target;
    LCDLog(@"rollback: swapped to %@ (backup now %@)", target, LCDVersion);
    [self autoSignPath:ownPath targetVersion:target verb:@"回退"];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (error && _state == LCDUpdateDownloading) {
        LCDLog(@"update: download error %@", error.localizedDescription);
        [self failOrFallback:@"下载失败"];
    }
}
- (void)failOrFallback:(NSString *)reason {
    // 当前源失败则换下一个源重试一次下载
    NSUInteger next = [_bases indexOfObject:_baseUsed] + 1;
    if (_installMode && next < _bases.count) {
        _baseUsed = _bases[next];
        LCDLog(@"update: %@, retrying via %@", reason, _baseUsed);
        [self startDownload];
        return;
    }
    [self setState:LCDUpdateFailed status:[NSString stringWithFormat:@"更新失败：%@", reason]];
}
@end

// MARK: - 桌面

@class LCDManager;

@interface LCDDesktopViewController : UIViewController
@property (nonatomic, weak) LCDManager *manager;
- (void)reloadData;       // 重扫客体 + 壁纸 + 布局
- (void)reloadWallpaper:(NSString *)reason; // 转场时刻回读 LC 壁纸：戳记没变零开销，变了后台解码就绪后换
- (void)desktopDidShow;
- (void)desktopDidHide;
- (void)resetHomeLayout; // 重置主屏幕布局（设置里确认后调用）
@end

// LC 悬浮按钮点按监听：只观察、不拦截（cancelsTouchesInView=NO + 同时识别），
// 点按判定照 LC 本体参数（位移 ≤10pt、时长 <0.5s；长按关闭全部不算点按）。
// LC 悬浮窗层级 1000 高于本模块窗口（Normal+1），点按本就能到达 LC 按钮，
// 本监听挂在 LC 悬浮窗上，点按成立即让桌面让路回 LC 本体。
@interface LCDTapWatchRecognizer : UIGestureRecognizer
@property (nonatomic, copy) void (^onTap)(void);
@end

@implementation LCDTapWatchRecognizer {
    NSTimeInterval _beganTime;
    CGPoint _beganPoint;
    BOOL _tracking;
}
- (instancetype)initWithTarget:(id)target action:(SEL)action {
    if ((self = [super initWithTarget:target action:action])) {
        self.cancelsTouchesInView = NO;
        self.delaysTouchesBegan = NO;
        self.delaysTouchesEnded = NO;
    }
    return self;
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (touches.count != 1) { self.state = UIGestureRecognizerStateFailed; return; }
    UITouch *t = touches.anyObject;
    _beganTime = t.timestamp;
    _beganPoint = [t locationInView:self.view];
    _tracking = YES;
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_tracking) return;
    UITouch *t = touches.anyObject;
    CGPoint p = [t locationInView:self.view];
    if (hypot(p.x - _beganPoint.x, p.y - _beganPoint.y) > 10) self.state = UIGestureRecognizerStateFailed;
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_tracking) { self.state = UIGestureRecognizerStateFailed; return; }
    _tracking = NO;
    UITouch *t = touches.anyObject;
    CGPoint p = [t locationInView:self.view];
    NSTimeInterval dt = t.timestamp - _beganTime;
    CGFloat dist = hypot(p.x - _beganPoint.x, p.y - _beganPoint.y);
    if (dt < 0.5 && dist <= 10) {
        self.state = UIGestureRecognizerStateRecognized;
        if (self.onTap) self.onTap();
    } else {
        self.state = UIGestureRecognizerStateFailed;
    }
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    _tracking = NO;
    self.state = UIGestureRecognizerStateFailed;
}
- (void)reset {
    [super reset];
    _tracking = NO;
}
@end

@interface LCDManager : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)refreshVisibility;
- (void)repositionLauncherSoon;
- (void)showDesktop:(NSString *)reason;
- (void)exitDesktop;
- (void)presentSettings;
- (void)presentUpdateFlow;
- (void)autoCheckForUpdateOnSettingsOpen; // 设置打开时自动检查：发现新版本直接弹窗，已是最新/失败不打扰
- (void)maybeAutoCheckForUpdateOnBodyFrontmost:(NSString *)reason; // LC 主界面在前台时自动检查：发现新版本直接在本体弹窗（同版本本次运行只弹一次）
- (void)scheduleBodyAutoCheck:(NSString *)reason delay:(NSTimeInterval)delay;
- (void)presentAutoUpdateDialogAttempt:(NSInteger)attempt;
- (void)launchApp:(LCDAppItem *)item;
- (void)cancelLaunchCover; // 遮罩上滑取消：撤罩回桌面（客体可能已在后台启动，覆盖判定会接管）
@end

// MARK: - 文件夹覆盖层（照 ZC 原版 HomeFolderContent/Panel/Title/Zoom）
//
// 打开的文件夹：桌面模糊+压暗 0.3，玻璃面板居中（HomeFolderMetrics 公式），
// 标题 34pt 粗体在面板上方与第一列对齐，图标 3×3 分页（每页 9 个），
// 打开时玻璃从文件夹图标框长到面板框、图标从 mini 位置放大到面板位置
// （spring 0.42），关闭反向。编辑模式标题变玻璃输入框，清空回默认名「文件夹」。

@interface LCDFolderOverlayView : UIView <UITextFieldDelegate, UIScrollViewDelegate>
@property (nonatomic, copy) void (^onBackdropTap)(void);
@property (nonatomic, copy) void (^onLaunchApp)(LCDAppItem *);
@property (nonatomic, copy) void (^onBadgeApp)(LCDAppItem *);
@property (nonatomic, copy) void (^onRename)(NSString *);
@property (nonatomic, copy) void (^onLongPress)(UILongPressGestureRecognizer *);
@property (nonatomic, readonly) CGRect panelFrame; // self 坐标
- (void)openWithFolder:(LCDFolder *)folder iconFrame:(CGRect)iconFrame iconSize:(CGFloat)iconSize pitch:(CGSize)pitch cellHeight:(CGFloat)cellHeight editing:(BOOL)editing completion:(void (^)(void))completion;
- (void)closeToIconFrame:(CGRect)iconFrame animated:(BOOL)animated completion:(void (^)(void))completion;
- (void)refreshWithFolder:(LCDFolder *)folder appsByRel:(NSDictionary *)appsByRel iconSize:(CGFloat)iconSize pitch:(CGSize)pitch cellHeight:(CGFloat)cellHeight editing:(BOOL)editing;
- (void)setEditing:(BOOL)editing;
- (void)finishRenaming;
// 拖动预览：被拖 app 在预览序中占位（其面板视图隐藏，浮动副本在桌面层）
- (void)beginDragPreviewWithItem:(LCDAppItem *)item atIndex:(NSInteger)index;
- (void)updateDragPreviewAtCenter:(CGPoint)center; // center 为桌面 VC 坐标（与本视图同坐标系）
- (NSArray<LCDAppItem *> *)endDragPreview; // 返回提交后的文件夹内容序
- (LCDAppItem *)appAtPoint:(CGPoint)p; // 本视图坐标
- (CGRect)iconFrameForApp:(LCDAppItem *)app; // 本视图坐标（图标框）
@end

@implementation LCDFolderOverlayView {
    UIVisualEffectView *_backdrop;
    UIView *_dimView;
    LCDGlassView *_glass;
    UILabel *_titleLabel;
    UITextField *_nameField;
    LCDGlassView *_nameFieldGlass;
    UIButton *_clearButton;
    UIScrollView *_scrollView;
    UIView *_iconsLayer;
    UIView *_dotsView;
    NSMutableDictionary<NSString *, LCDIconView *> *_iconViews;
    LCDFolder *_folder;
    CGFloat _iconSize;
    CGSize _pitch;
    CGFloat _cellHeight;
    CGFloat _cellWidth;
    BOOL _editing;
    BOOL _isOut;
    // 面板指标（HomeFolderMetrics）
    CGRect _panel;
    CGFloat _panelCorner;
    CGFloat _inset;
    CGFloat _verticalInset;
    NSInteger _page;
    // 拖动预览
    NSMutableArray<LCDAppItem *> *_previewItems;
    LCDAppItem *_previewDragItem;
    NSInteger _previewIndex;
    NSInteger _pendingPreviewIndex;
    NSTimer *_previewReflowTimer;
    // zoom 副本
    NSMutableArray<LCDIconView *> *_zoomViews;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _backdrop = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
        [self addSubview:_backdrop];
        _dimView = [[UIView alloc] init];
        _dimView.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.3]; // ZC folderDim
        [self addSubview:_dimView];
        _glass = [[LCDGlassView alloc] initWithKind:LCDGlassFolder cornerRadius:40];
        [self addSubview:_glass];
        _titleLabel = [[UILabel alloc] init];
        _titleLabel.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];
        _titleLabel.textColor = [UIColor whiteColor];
        _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [self addSubview:_titleLabel];
        _nameFieldGlass = [[LCDGlassView alloc] initWithKind:LCDGlassFolder cornerRadius:22];
        _nameFieldGlass.hidden = YES;
        [self addSubview:_nameFieldGlass];
        _nameField = [[UITextField alloc] init];
        _nameField.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];
        _nameField.textColor = [UIColor whiteColor];
        _nameField.returnKeyType = UIReturnKeyDone;
        _nameField.delegate = self;
        _nameField.hidden = YES;
        [_nameField addTarget:self action:@selector(nameFieldChanged) forControlEvents:UIControlEventEditingChanged];
        [self addSubview:_nameField];
        _clearButton = [UIButton buttonWithType:UIButtonTypeCustom];
        [_clearButton setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
        _clearButton.tintColor = [[UIColor whiteColor] colorWithAlphaComponent:0.6];
        _clearButton.hidden = YES;
        [_clearButton addTarget:self action:@selector(clearName) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_clearButton];
        _scrollView = [[UIScrollView alloc] init];
        _scrollView.pagingEnabled = YES;
        _scrollView.showsHorizontalScrollIndicator = NO;
        _scrollView.delegate = self;
        _scrollView.backgroundColor = [UIColor clearColor];
        _scrollView.clipsToBounds = YES;
        [self addSubview:_scrollView];
        _iconsLayer = [[UIView alloc] init];
        _iconsLayer.backgroundColor = [UIColor clearColor];
        [_scrollView addSubview:_iconsLayer];
        _dotsView = [[UIView alloc] init];
        [self addSubview:_dotsView];
        _iconViews = [NSMutableDictionary dictionary];
        _zoomViews = [NSMutableArray array];
        _previewIndex = -1;
        _pendingPreviewIndex = -1;

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
        // 长按由桌面 VC 的识别器承接（触摸穿过覆盖层到达祖先识别器），
        // 保证拖出文件夹、覆盖层隐藏后拖动不断。
    }
    return self;
}
- (CGRect)panelFrame { return _panel; }

// HomeFolderMetrics 公式
- (void)computePanelMetrics {
    CGSize size = self.bounds.size;
    _inset = MAX(_pitch.width - _iconSize, 0);
    _panelCorner = _iconSize * (40.0 / 64.0);
    CGFloat width = 2 * _inset + 2 * _pitch.width + _iconSize;
    CGFloat rowsHeight = 2 * _pitch.height + _cellHeight;
    CGFloat titleRoom = 26.67 + 34 + 4; // folderTitleGap + folderTitleSize + fieldVerticalPadding
    CGFloat room = size.height - titleRoom - 16;
    CGFloat leastInset = 10 + 7; // folderPageDotsInset + folderPageDotSize
    _verticalInset = MIN(_inset, MAX((room - rowsHeight) / 2, leastInset));
    CGFloat height = 2 * _verticalInset + rowsHeight + 12; // + folderPageDotsRoom
    _panel = CGRectMake((size.width - width) / 2, MAX((size.height - height) / 2, titleRoom), width, height);
    _cellWidth = MAX(_pitch.width - 6, _iconSize);
}

- (CGPoint)localIconCenterAtIndex:(NSInteger)index {
    return CGPointMake(_inset + _iconSize / 2 + (index % 3) * _pitch.width,
                       _verticalInset + _iconSize / 2 + (index / 3) * _pitch.height);
}

- (NSInteger)indexNearestPanelPoint:(CGPoint)p {
    CGPoint first = [self localIconCenterAtIndex:0];
    NSInteger col = (NSInteger)llround((p.x - first.x) / _pitch.width);
    NSInteger row = (NSInteger)llround((p.y - first.y) / _pitch.height);
    col = MAX(0, MIN(col, 2));
    row = MAX(0, MIN(row, 2));
    return row * 3 + col;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _backdrop.frame = self.bounds;
    _dimView.frame = self.bounds;
    if (!_folder) return;
    [self computePanelMetrics];
    if (_isOut) {
        _glass.frame = _panel;
        _glass.cornerRadius = _panelCorner;
    }
    // 标题：与第一列对齐（titleLeading = panel.minX + inset - 4.5），基线在面板上 26.67
    CGFloat titleLeading = _panel.origin.x + _inset - 4.5;
    CGFloat titleBaseline = _panel.origin.y - 26.67;
    _titleLabel.frame = CGRectMake(titleLeading, titleBaseline - 34, _panel.size.width - _inset, 42);
    _nameFieldGlass.frame = CGRectMake(_panel.origin.x, titleBaseline - 38, _panel.size.width, 46);
    _nameField.frame = CGRectMake(_panel.origin.x + (_inset - 4.5), titleBaseline - 38, _panel.size.width - (_inset - 4.5) - 44, 46);
    _clearButton.frame = CGRectMake(CGRectGetMaxX(_panel) - 44, titleBaseline - 38, 44, 46);
    _scrollView.frame = _panel;
    _scrollView.layer.cornerRadius = _panelCorner;
    _scrollView.layer.cornerCurve = kCACornerCurveContinuous;
    NSInteger pageCount = _folder.pageCount;
    _scrollView.contentSize = CGSizeMake(_panel.size.width * pageCount, _panel.size.height);
    _iconsLayer.frame = CGRectMake(0, 0, _panel.size.width * pageCount, _panel.size.height);
    [self layoutPanelIconsAnimated:NO];
    [self layoutDots];
}

- (void)layoutDots {
    for (UIView *v in _dotsView.subviews.copy) [v removeFromSuperview];
    NSInteger pageCount = _folder ? _folder.pageCount : 1;
    if (pageCount <= 1) { _dotsView.hidden = YES; return; }
    _dotsView.hidden = NO;
    CGFloat dot = 7, spacing = 8;
    CGFloat totalW = pageCount * dot + (pageCount - 1) * spacing;
    _dotsView.frame = CGRectMake(CGRectGetMidX(_panel) - totalW / 2, CGRectGetMaxY(_panel) - 10 - dot, totalW, dot);
    for (NSInteger i = 0; i < pageCount; i++) {
        UIView *d = [[UIView alloc] initWithFrame:CGRectMake(i * (dot + spacing), 0, dot, dot)];
        d.backgroundColor = [UIColor whiteColor];
        d.alpha = i == _page ? 1 : 0.35;
        d.layer.cornerRadius = dot / 2;
        [_dotsView addSubview:d];
    }
}

- (NSArray<LCDAppItem *> *)displayItems {
    return _previewItems ?: _folder.items;
}

- (void)layoutPanelIconsAnimated:(BOOL)animated {
    NSArray<LCDAppItem *> *items = [self displayItems];
    void (^place)(void) = ^{
        for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
            LCDAppItem *app = items[i];
            LCDIconView *v = self->_iconViews[app.relativeBundlePath];
            if (!v) continue;
            NSInteger page = i / 9;
            CGPoint c = [self localIconCenterAtIndex:i % 9];
            c.x += page * self->_panel.size.width;
            v.frame = CGRectMake(c.x - self->_cellWidth / 2, c.y - self->_iconSize / 2, self->_cellWidth, self->_cellHeight);
            v.hidden = (app == self->_previewDragItem);
        }
    };
    if (animated) {
        [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:place completion:nil];
    } else {
        place();
    }
}

- (void)rebuildIconViews {
    NSMutableSet *alive = [NSMutableSet set];
    for (LCDAppItem *app in _folder.items) {
        [alive addObject:app.relativeBundlePath];
        LCDIconView *v = _iconViews[app.relativeBundlePath];
        if (!v) {
            v = [[LCDIconView alloc] init];
            __weak typeof(self) weak = self;
            v.onBadgeTap = ^(LCDIconView *iv) { if (weak.onBadgeApp) weak.onBadgeApp(iv.item); };
            _iconViews[app.relativeBundlePath] = v;
            [_iconsLayer addSubview:v];
        }
        v.entry = [LCDEntry entryWithApp:app];
        [v setIconSize:_iconSize];
        v.showsLabel = YES;
        v.editing = _editing;
    }
    for (NSString *rel in _iconViews.allKeys.copy) {
        if (![alive containsObject:rel]) {
            [_iconViews[rel] removeFromSuperview];
            [_iconViews removeObjectForKey:rel];
        }
    }
}

- (void)refreshWithFolder:(LCDFolder *)folder appsByRel:(NSDictionary *)appsByRel iconSize:(CGFloat)iconSize pitch:(CGSize)pitch cellHeight:(CGFloat)cellHeight editing:(BOOL)editing {
    _folder = folder;
    _iconSize = iconSize;
    _pitch = pitch;
    _cellHeight = cellHeight;
    _editing = editing;
    _titleLabel.text = folder.name;
    _nameField.text = folder.name;
    [self rebuildIconViews];
    [self setNeedsLayout];
    [self layoutIfNeeded];
}

- (void)setEditing:(BOOL)editing {
    _editing = editing;
    for (LCDIconView *v in _iconViews.allValues) v.editing = editing;
    _titleLabel.hidden = editing;
    _nameFieldGlass.hidden = !editing;
    _nameField.hidden = !editing;
    _clearButton.hidden = !editing || !_nameField.text.length;
    if (!editing) [self finishRenaming];
}

- (void)openWithFolder:(LCDFolder *)folder iconFrame:(CGRect)iconFrame iconSize:(CGFloat)iconSize pitch:(CGSize)pitch cellHeight:(CGFloat)cellHeight editing:(BOOL)editing completion:(void (^)(void))completion {
    _folder = folder;
    _iconSize = iconSize;
    _pitch = pitch;
    _cellHeight = cellHeight;
    _page = 0;
    _previewItems = nil;
    _previewDragItem = nil;
    _titleLabel.text = folder.name;
    _nameField.text = folder.name;
    [self rebuildIconViews];
    [self computePanelMetrics];
    [self setEditing:editing];
    _scrollView.contentOffset = CGPointZero;
    // 初始态：玻璃在图标框，背景/标题透明，面板图标隐藏，zoom 副本在 mini 位置
    _isOut = NO;
    _glass.frame = iconFrame;
    _glass.cornerRadius = _iconSize * LCDIconCornerFraction;
    _backdrop.alpha = 0;
    _dimView.alpha = 0;
    _titleLabel.alpha = 0;
    _nameFieldGlass.alpha = 0;
    _nameField.alpha = 0;
    _scrollView.alpha = 0;
    _dotsView.alpha = 0;
    [self buildZoomViewsFromIconFrame:iconFrame];
    [self layoutIfNeeded];
    [UIView animateWithDuration:0.42 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_isOut = YES;
        self->_glass.frame = self->_panel;
        self->_glass.cornerRadius = self->_panelCorner;
        self->_backdrop.alpha = 1;
        self->_dimView.alpha = 1;
        self->_titleLabel.alpha = 1;
        self->_nameFieldGlass.alpha = 1;
        self->_nameField.alpha = 1;
        self->_dotsView.alpha = 1;
        [self moveZoomViewsOut:YES];
    } completion:^(BOOL finished) {
        // 面板图标接管（与 zoom 副本同位），副本撤下
        self->_scrollView.alpha = 1;
        [self clearZoomViews];
        [self layoutPanelIconsAnimated:NO];
        if (completion) completion();
    }];
}

- (void)closeToIconFrame:(CGRect)iconFrame animated:(BOOL)animated completion:(void (^)(void))completion {
    if (!animated) {
        _isOut = NO;
        [self clearZoomViews];
        if (completion) completion();
        return;
    }
    // zoom 副本接管当前页图标，面板图标隐藏
    [self buildZoomViewsFromIconFrame:iconFrame];
    [self moveZoomViewsOut:YES]; // 先放到面板位（无动画）
    _scrollView.alpha = 0;
    [UIView animateWithDuration:0.42 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_isOut = NO;
        self->_glass.frame = iconFrame;
        self->_glass.cornerRadius = self->_iconSize * LCDIconCornerFraction;
        self->_backdrop.alpha = 0;
        self->_dimView.alpha = 0;
        self->_titleLabel.alpha = 0;
        self->_nameFieldGlass.alpha = 0;
        self->_nameField.alpha = 0;
        self->_dotsView.alpha = 0;
        [self moveZoomViewsOut:NO];
    } completion:^(BOOL finished) {
        [self clearZoomViews];
        if (completion) completion();
    }];
}

// zoom 副本：当前页至多 9 个图标，mini 位 ↔ 面板位（照 ZC HomeFolderZoom）
- (void)buildZoomViewsFromIconFrame:(CGRect)iconFrame {
    [self clearZoomViews];
    NSArray<LCDAppItem *> *items = _folder.items;
    NSInteger start = _page * 9;
    NSInteger count = MIN(9, (NSInteger)items.count - start);
    if (count <= 0) return;
    CGFloat mini = 0, gap = 0;
    LCDFolderMiniMetrics(iconFrame.size.width, &mini, &gap);
    CGFloat miniScale = mini / _iconSize;
    CGFloat gridSide = mini * 3 + gap * 2;
    CGFloat inset = (iconFrame.size.width - gridSide) / 2;
    for (NSInteger i = 0; i < count; i++) {
        LCDAppItem *app = items[start + i];
        LCDIconView *v = [[LCDIconView alloc] init];
        v.entry = [LCDEntry entryWithApp:app];
        [v setIconSize:_iconSize];
        v.showsLabel = YES;
        v.userInteractionEnabled = NO;
        CGPoint miniCenter = CGPointMake(iconFrame.origin.x + inset + mini / 2 + (i % 3) * (mini + gap),
                                         iconFrame.origin.y + inset + mini / 2 + (i / 3) * (mini + gap));
        v.frame = CGRectMake(miniCenter.x - _cellWidth / 2, miniCenter.y - _iconSize / 2, _cellWidth, _cellHeight);
        v.transform = CGAffineTransformMakeScale(miniScale, miniScale);
        v.alpha = app == _previewDragItem ? 0 : 1;
        [_zoomViews addObject:v];
        [self addSubview:v];
    }
    // 存 mini 位供收回动画
    objc_setAssociatedObject(self, "lcdZoomIconFrame", [NSValue valueWithCGRect:iconFrame], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (void)moveZoomViewsOut:(BOOL)out {
    NSValue *fv = objc_getAssociatedObject(self, "lcdZoomIconFrame");
    CGRect iconFrame = fv ? fv.CGRectValue : _panel;
    CGFloat mini = 0, gap = 0;
    LCDFolderMiniMetrics(iconFrame.size.width, &mini, &gap);
    CGFloat miniScale = mini / _iconSize;
    CGFloat gridSide = mini * 3 + gap * 2;
    CGFloat inset = (iconFrame.size.width - gridSide) / 2;
    for (NSInteger i = 0; i < (NSInteger)_zoomViews.count; i++) {
        LCDIconView *v = _zoomViews[i];
        if (out) {
            CGPoint c = [self localIconCenterAtIndex:i];
            c.x += _panel.origin.x;
            c.y += _panel.origin.y;
            v.center = CGPointMake(c.x, c.y - _iconSize / 2 + _cellHeight / 2);
            v.transform = CGAffineTransformIdentity;
        } else {
            CGPoint miniCenter = CGPointMake(iconFrame.origin.x + inset + mini / 2 + (i % 3) * (mini + gap),
                                             iconFrame.origin.y + inset + mini / 2 + (i / 3) * (mini + gap));
            v.center = CGPointMake(miniCenter.x, miniCenter.y - _iconSize / 2 + _cellHeight / 2);
            v.transform = CGAffineTransformMakeScale(miniScale, miniScale);
        }
    }
}

- (void)clearZoomViews {
    for (LCDIconView *v in _zoomViews) [v removeFromSuperview];
    [_zoomViews removeAllObjects];
}

// MARK: 手势

- (void)handleTap:(UITapGestureRecognizer *)tap {
    if (!_isOut || _scrollView.alpha < 1) return; // zoom 中不承接点按
    CGPoint p = [tap locationInView:self];
    if (CGRectContainsPoint(_panel, p)) {
        if (_editing) return;
        LCDAppItem *app = [self appAtPoint:p];
        if (app && self.onLaunchApp) self.onLaunchApp(app);
        return;
    }
    if (self.onBackdropTap) self.onBackdropTap();
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)lp {
    if (self.onLongPress) self.onLongPress(lp);
}

- (LCDAppItem *)appAtPoint:(CGPoint)p {
    CGPoint sp = [self convertPoint:p toView:_iconsLayer];
    for (LCDAppItem *app in [self displayItems]) {
        LCDIconView *v = _iconViews[app.relativeBundlePath];
        if (v && !v.hidden && CGRectContainsPoint(v.frame, sp)) return app;
    }
    return nil;
}

- (CGRect)iconFrameForApp:(LCDAppItem *)app {
    LCDIconView *v = _iconViews[app.relativeBundlePath];
    if (!v) return CGRectZero;
    CGRect f = [_iconsLayer convertRect:v.frame toView:self];
    return CGRectMake(f.origin.x + (f.size.width - _iconSize) / 2, f.origin.y, _iconSize, _iconSize);
}

// MARK: 拖动预览

- (void)beginDragPreviewWithItem:(LCDAppItem *)item atIndex:(NSInteger)index {
    _previewItems = [_folder.items mutableCopy];
    if (![_previewItems containsObject:item]) {
        [_previewItems insertObject:item atIndex:MAX(0, MIN(index, (NSInteger)_previewItems.count))];
        // 覆盖层可能还没有该 app 的视图（悬停打开承接）：补建
        if (!_iconViews[item.relativeBundlePath]) {
            LCDIconView *v = [[LCDIconView alloc] init];
            __weak typeof(self) weak = self;
            v.onBadgeTap = ^(LCDIconView *iv) { if (weak.onBadgeApp) weak.onBadgeApp(iv.item); };
            v.entry = [LCDEntry entryWithApp:item];
            [v setIconSize:_iconSize];
            v.showsLabel = YES;
            v.editing = _editing;
            _iconViews[item.relativeBundlePath] = v;
            [_iconsLayer addSubview:v];
        }
    }
    _previewDragItem = item;
    _previewIndex = [_previewItems indexOfObject:item];
    _pendingPreviewIndex = _previewIndex;
    _scrollView.scrollEnabled = NO;
    [self layoutPanelIconsAnimated:YES];
}

- (void)updateDragPreviewAtCenter:(CGPoint)center {
    if (!_previewItems) return;
    CGPoint p = CGPointMake(center.x - _panel.origin.x + _scrollView.contentOffset.x, center.y - _panel.origin.y);
    NSInteger page = MAX(0, MIN((NSInteger)(p.x / MAX(1, _panel.size.width)), _folder.pageCount - 1));
    CGPoint local = CGPointMake(p.x - page * _panel.size.width, p.y);
    NSInteger idx = page * 9 + [self indexNearestPanelPoint:local];
    idx = MAX(0, MIN(idx, (NSInteger)_previewItems.count - 1));
    if (idx == _pendingPreviewIndex) return;
    _pendingPreviewIndex = idx;
    [_previewReflowTimer invalidate];
    if (idx == _previewIndex) return;
    __weak typeof(self) weak = self;
    _previewReflowTimer = [NSTimer scheduledTimerWithTimeInterval:0.11 repeats:NO block:^(NSTimer *t) {
        typeof(self) self = weak;
        if (!self || !self->_previewItems || self->_pendingPreviewIndex != idx) return;
        [self->_previewItems removeObject:self->_previewDragItem];
        [self->_previewItems insertObject:self->_previewDragItem atIndex:MAX(0, MIN(idx, (NSInteger)self->_previewItems.count))];
        self->_previewIndex = [self->_previewItems indexOfObject:self->_previewDragItem];
        [self layoutPanelIconsAnimated:YES];
    }];
}

- (NSArray<LCDAppItem *> *)endDragPreview {
    [_previewReflowTimer invalidate];
    _previewReflowTimer = nil;
    NSArray<LCDAppItem *> *result = _previewItems ? [_previewItems copy] : nil;
    _previewItems = nil;
    _previewDragItem = nil;
    _previewIndex = -1;
    _pendingPreviewIndex = -1;
    _scrollView.scrollEnabled = YES;
    return result;
}

// MARK: 改名

- (void)nameFieldChanged {
    _clearButton.hidden = !_nameField.text.length;
    _titleLabel.text = _nameField.text;
    if (self.onRename) self.onRename(_nameField.text ?: @"");
}

- (void)clearName {
    _nameField.text = @"";
    [self nameFieldChanged];
    [_nameField becomeFirstResponder];
}

- (void)finishRenaming {
    if (!_folder) return;
    NSString *name = [_nameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!name.length) {
        name = @"文件夹";
        _nameField.text = name;
        _titleLabel.text = name;
        if (self.onRename) self.onRename(name);
    }
    [_nameField resignFirstResponder];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self finishRenaming];
    return YES;
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)sv {
    _page = MAX(0, MIN((NSInteger)llround(sv.contentOffset.x / MAX(1, _panel.size.width)), _folder.pageCount - 1));
    [self layoutDots];
}
@end

@implementation LCDDesktopViewController {
    UIImageView *_wallpaperView;
    UIView *_dimView;
    AVQueuePlayer *_player;
    AVPlayerLayer *_playerLayer;
    AVPlayerLooper *_looper;
    NSString *_currentVideoPath; // 当前播放器装载的视频路径，换视频壁纸时据此重建播放器
    NSString *_wallpaperMediaStamp;   // 已装载壁纸的媒体戳记（mtime+大小）；与 LC 文件现戳记相同则不做任何解码
    NSString *_wallpaperLoadingStamp; // 正在后台装载的戳记（同戳记的重复转场不重复解码）
    NSInteger _wallpaperLoadGeneration; // 装载代次：迟到的旧装载不许覆盖新壁纸
    // 待就绪的视频播放器：首帧就绪前隐藏（poster 顶着），就绪后换上、旧播放器退役
    AVQueuePlayer *_pendingPlayer;
    AVPlayerLayer *_pendingPlayerLayer;
    AVPlayerLooper *_pendingLooper;
    AVPlayerItem *_pendingItem;
    NSInteger _pendingGeneration;
    UIScrollView *_scrollView;
    UIView *_dockView;
    LCDGlassView *_dockGlass;
    UIPageControl *_pageControl;
    UIButton *_homePill;
    UILabel *_emptyLabel;
    // 条目模型（照 ZC HomeLayout）：_entries 为桌面顺序，前 _dockCount 个在 Dock
    // （_dockCount 为 Dock 实际条目数，可为 0；容量为 _dockCapacity）；
    // _appsByRel 为全部客体索引（文件夹内容也从这里取）。
    NSMutableArray<LCDEntry *> *_entries;
    NSMutableDictionary<NSString *, LCDAppItem *> *_appsByRel;
    NSMutableDictionary<NSString *, LCDIconView *> *_iconViews; // 键 = 条目 id
    BOOL _editing;
    // 文件夹打开状态
    LCDFolderOverlayView *_folderOverlay;
    LCDFolder *_openFolder;
    BOOL _folderSettled;   // 文件夹已 zoom 到位（面板图标可交互）
    BOOL _folderLetOut;    // 拖出文件夹后文件夹已收回图标、拖动继续在桌面
    // 拖动状态（照 ZC HomeScreenModel+Editing 的时序）
    LCDIconView *_dragView;
    LCDEntry *_dragEntry;               // 被拖条目（文件夹内拖动时为临时 app 条目）
    CGPoint _dragOffset;
    NSMutableArray<LCDEntry *> *_dragOrder; // 预览顺序（桌面拖动）
    NSInteger _dragTargetIndex;         // 预览中的落点下标
    NSInteger _pendingTargetIndex;      // 待 reflow 的落点（110ms 悬停后生效）
    NSTimer *_reflowTimer;
    LCDEntry *_mergeCandidate;          // 当前合并候选（悬停中）
    LCDEntry *_mergeTarget;             // 已就绪的合并目标（350ms 后）
    LCDEntry *_blockedMerge;            // 刚从其拖出的文件夹，暂不重新合并
    NSTimer *_mergeTimer;
    NSTimer *_folderHoverTimer;         // 悬停文件夹再 650ms 打开文件夹承接拖动
    NSTimer *_folderLeaveTimer;         // 拖出文件夹外 500ms 后放行到桌面
    NSTimer *_pageSwitchTimer;
    NSInteger _pageSwitchDir;
    NSTimer *_editTimer;
    LCDIconView *_pressView;
    BOOL _dragging;
    BOOL _dragCenterInDock;             // 被拖图标中心当前是否在 Dock 区域内（决定落点进 Dock 还是网格）
    BOOL _dragFromFolder;               // 本次拖动源自打开的文件夹
    BOOL _suppressNextTap;
    BOOL _isDroppingIntoFolder;
    // 布局缓存（ZC HomeMetrics：iPhone 竖屏走 HomePhoneLayout 实测表）
    NSInteger _cols, _rows, _dockCount, _dockCapacity;
    CGFloat _iconSize, _cellW, _cellH, _dockTopY;
    CGFloat _pitchX, _pitchY, _firstIconCenterX, _firstIconCenterY;
    BOOL _zcDockLayout;
    CGFloat _dockInset, _dockHeight, _dockPitch, _dockCornerRadius, _pillAboveDock;
    NSInteger _pageCount;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    _entries = [NSMutableArray array];
    _appsByRel = [NSMutableDictionary dictionary];
    _iconViews = [NSMutableDictionary dictionary];
    _dragTargetIndex = -1;
    _pendingTargetIndex = -1;

    _wallpaperView = [[UIImageView alloc] init];
    _wallpaperView.contentMode = UIViewContentModeScaleAspectFill;
    _wallpaperView.clipsToBounds = YES;
    [self.view addSubview:_wallpaperView];
    _dimView = [[UIView alloc] init];
    _dimView.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.22];
    _dimView.hidden = YES;
    [self.view addSubview:_dimView];

    _scrollView = [[UIScrollView alloc] init];
    _scrollView.pagingEnabled = YES;
    _scrollView.showsHorizontalScrollIndicator = NO;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.delegate = (id<UIScrollViewDelegate>)self;
    _scrollView.backgroundColor = [UIColor clearColor];
    [self.view addSubview:_scrollView];

    _dockView = [[UIView alloc] init];
    _dockGlass = [[LCDGlassView alloc] initWithKind:LCDGlassDock cornerRadius:30];
    [_dockView addSubview:_dockGlass];
    [self.view addSubview:_dockView];

    _pageControl = [[UIPageControl alloc] init];
    _pageControl.hidesForSinglePage = YES;
    _pageControl.pageIndicatorTintColor = [[UIColor whiteColor] colorWithAlphaComponent:0.35];
    _pageControl.currentPageIndicatorTintColor = [UIColor whiteColor];
    [self.view addSubview:_pageControl];

    // 退出热区：屏幕底部整宽不可见热区（1.0.4 起移除小白条视觉，只留点按热区；
    // 主力退出是全屏上滑，见 handleSwipeUp）。
    _homePill = [UIButton buttonWithType:UIButtonTypeCustom];
    _homePill.backgroundColor = [UIColor clearColor];
    _homePill.accessibilityLabel = @"退出桌面";
    [_homePill addTarget:self action:@selector(homePillTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_homePill];

    // 空桌面提示（无客体时也保证用户知道怎么出去）
    _emptyLabel = [[UILabel alloc] init];
    _emptyLabel.text = @"没有可显示的应用\n上滑或点按屏幕底部退出桌面";
    _emptyLabel.numberOfLines = 0;
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    _emptyLabel.textColor = [[UIColor whiteColor] colorWithAlphaComponent:0.85];
    _emptyLabel.layer.shadowColor = [UIColor blackColor].CGColor;
    _emptyLabel.layer.shadowOpacity = 0.4;
    _emptyLabel.layer.shadowRadius = 3;
    _emptyLabel.layer.shadowOffset = CGSizeMake(0, 1);
    _emptyLabel.hidden = YES;
    [self.view addSubview:_emptyLabel];

    // 文件夹覆盖层（打开文件夹时盖在桌面之上；内部手势回调用本控制器）
    _folderOverlay = [[LCDFolderOverlayView alloc] init];
    _folderOverlay.hidden = YES;
    __weak typeof(self) weakSelf = self;
    _folderOverlay.onBackdropTap = ^{ [weakSelf closeFolderAnimated:YES]; };
    _folderOverlay.onLaunchApp = ^(LCDAppItem *app) { [weakSelf launchAppFromFolder:app]; };
    _folderOverlay.onBadgeApp = ^(LCDAppItem *app) { [weakSelf uninstallItem:app]; };
    _folderOverlay.onRename = ^(NSString *name) { [weakSelf renameOpenFolder:name]; };
    _folderOverlay.onLongPress = ^(UILongPressGestureRecognizer *lp) { [weakSelf handleFolderLongPress:lp]; };
    [self.view addSubview:_folderOverlay];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [self.view addGestureRecognizer:tap];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    lp.minimumPressDuration = 0.35;
    [self.view addGestureRecognizer:lp];
    UIScreenEdgePanGestureRecognizer *edge = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleEdgePan:)];
    edge.edges = UIRectEdgeBottom;
    [self.view addGestureRecognizer:edge];
    // 全屏上滑退出（边缘手势会被系统 Home 手势抢走，这条是兜底主力）
    UISwipeGestureRecognizer *swipeUp = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(handleSwipeUp:)];
    swipeUp.direction = UISwipeGestureRecognizerDirectionUp;
    [self.view addGestureRecognizer:swipeUp];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appDidBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appWillForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
}

- (void)appDidBackground {
    LCDRunOnMain(@"desktop appDidBackground", ^{ [self->_player pause]; });
}
- (void)appWillForeground {
    LCDRunOnMain(@"desktop appWillForeground", ^{ if (!self.view.hidden) [self->_player play]; });
}
// 统一出口：编辑模式下第一次先退编辑，第二次退桌面；任何状态下都必须能出去。
- (void)requestExit {
    if (_openFolder) {
        [self closeFolderAnimated:YES];
        LCDLog(@"desktop: requestExit -> close folder");
        return;
    }
    if (_editing) {
        [self setEditing:NO];
        LCDLog(@"desktop: requestExit -> exit edit mode");
        return;
    }
    LCDLog(@"desktop: requestExit -> exit desktop");
    [self.manager exitDesktop];
}
- (void)homePillTapped { [self requestExit]; }
- (void)handleSwipeUp:(UISwipeGestureRecognizer *)swipe {
    // 全屏上滑返回开关（默认关）：关时上滑不动作；底部点按区与底边上滑退出始终保留，绝不困人
    if (![LCDSettings shared].swipeUpExit) return;
    [self requestExit];
}

- (void)desktopDidShow {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"desktop desktopDidShow", ^{ [self desktopDidShow]; }); return; }
    @try {
        [self reloadData];
    } @catch (NSException *e) {
        LCDLog(@"desktop: reload exception %@ %@, exiting to LC UI", e.name, e.reason);
        [self.manager exitDesktop];
        return;
    }
    [_player play];
    [_pendingPlayer play]; // 待就绪视频继续预滚首帧
    LCDPostDesktopDarwin(YES); // 通知 LC 本体暂停被桌面盖住的视频壁纸
}
- (void)desktopDidHide {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"desktop desktopDidHide", ^{ [self desktopDidHide]; }); return; }
    [_player pause];
    [_pendingPlayer pause];
    [self closeFolderAnimated:NO];
    [self setEditing:NO];
    LCDPostDesktopDarwin(NO); // 通知 LC 本体重读壁纸文件（桌面期间改的壁纸在此同步到本体）
}

// 调暗层显隐：随深浅色外观与 LC 的调暗开关走，纯显隐切换、零解码。
- (void)applyWallpaperDim {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    _dimView.hidden = !(_wallpaperView.image && dark && LCDWallpaperDimsInDark());
}

static void *LCDPendingItemContext = &LCDPendingItemContext;

// 待就绪播放器退役（被更新的壁纸取代/装载失败/换成图片壁纸时）：摘 KVO、停播、撤层。
- (void)teardownPendingPlayer {
    if (_pendingItem) {
        @try { [_pendingItem removeObserver:self forKeyPath:@"status" context:LCDPendingItemContext]; } @catch (NSException *e) {}
    }
    [_pendingPlayer pause];
    [_pendingPlayerLayer removeFromSuperlayer];
    _pendingPlayer = nil; _pendingPlayerLayer = nil; _pendingLooper = nil; _pendingItem = nil;
    _pendingGeneration = 0;
}

// 待就绪播放器首帧就绪：换上新层、退役旧播放器。失败则撤掉待就绪层，poster 继续顶着。
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (context != LCDPendingItemContext) {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
        return;
    }
    AVPlayerItem *item = object;
    LCDRunOnMain(@"desktop pending player status", ^{
        if (item != self->_pendingItem || self->_pendingGeneration != self->_wallpaperLoadGeneration) return;
        if (item.status == AVPlayerItemStatusReadyToPlay) {
            [self->_player pause];
            [self->_playerLayer removeFromSuperlayer];
            self->_player = self->_pendingPlayer;
            self->_playerLayer = self->_pendingPlayerLayer;
            self->_looper = self->_pendingLooper;
            self->_currentVideoPath = [self->_pendingPlayer.currentItem.asset isKindOfClass:[AVURLAsset class]]
                ? ((AVURLAsset *)self->_pendingPlayer.currentItem.asset).URL.path : self->_currentVideoPath;
            self->_pendingPlayerLayer.hidden = NO;
            self->_pendingPlayerLayer.frame = self.view.bounds;
            @try { [item removeObserver:self forKeyPath:@"status" context:LCDPendingItemContext]; } @catch (NSException *e) {}
            self->_pendingPlayer = nil; self->_pendingPlayerLayer = nil; self->_pendingLooper = nil; self->_pendingItem = nil;
            self->_pendingGeneration = 0;
            LCDLog(@"wallpaper: video swapped in (first frame ready)");
            if (!self.view.hidden) [self->_player play];
        } else if (item.status == AVPlayerItemStatusFailed) {
            LCDLog(@"wallpaper: pending video failed (%@), poster stays", item.error.localizedDescription);
            [self teardownPendingPlayer];
        }
    });
}

// 转场时刻回读 LC 壁纸（进桌面/设置打开/本模块写完壁纸时调用；无轮询）：
// 先 stat 比对媒体戳记——没变只刷调暗与播放状态（零解码）；变了才后台解码，
// 当前壁纸继续显示，新壁纸就绪后一次性换上，不阻塞转场动画。
- (void)reloadWallpaper:(NSString *)reason {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"desktop reloadWallpaper", ^{ [self reloadWallpaper:reason]; }); return; }
    NSString *stamp = LCDWallpaperMediaStamp();
    [self applyWallpaperDim];
    if ([stamp isEqualToString:_wallpaperMediaStamp] || [stamp isEqualToString:_wallpaperLoadingStamp]) {
        // 戳记没变（或同一戳记正在装载）：不解码、不重建，只保证播放层尺寸与播放状态
        if (_playerLayer) _playerLayer.frame = self.view.bounds;
        if (_pendingPlayerLayer) _pendingPlayerLayer.frame = self.view.bounds;
        if (!self.view.hidden) [_player play];
        return;
    }
    LCDLog(@"wallpaper: stamp changed (%@) old=%@ new=%@, loading off-main", reason ?: @"?", _wallpaperMediaStamp ?: @"-", stamp);
    NSInteger generation = ++_wallpaperLoadGeneration;
    _wallpaperLoadingStamp = stamp;
    [self teardownPendingPlayer];
    NSString *imgPath = LCDWallpaperImagePath();
    NSString *videoPath = LCDWallpaperIsVideo() ? LCDWallpaperVideoPath() : nil;
    CGSize screen = [UIScreen mainScreen].bounds.size;
    CGFloat maxPixel = MAX(screen.width, screen.height) * [UIScreen mainScreen].scale;
    __weak typeof(self) weak = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        UIImage *img = LCDDecodeWallpaperImage(imgPath, maxPixel);
        BOOL videoOK = NO;
        if (videoPath) {
            AVURLAsset *asset = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:videoPath] options:nil];
            videoOK = [asset tracksWithMediaType:AVMediaTypeVideo].count > 0 && CMTimeGetSeconds(asset.duration) > 0;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) self = weak;
            if (!self) return;
            if (generation != self->_wallpaperLoadGeneration) return; // 已被更新的转场取代
            if (![stamp isEqualToString:LCDWallpaperMediaStamp()]) {
                // 装载期间 LC 文件又变了：按最新戳记重新走一遍
                self->_wallpaperLoadingStamp = nil;
                [self reloadWallpaper:reason];
                return;
            }
            self->_wallpaperLoadingStamp = nil;
            // 一次性换图：新图（或视频 poster）就绪前旧壁纸一直在显示
            self->_wallpaperView.image = img;
            self->_wallpaperView.backgroundColor = img ? [UIColor blackColor] : [UIColor systemBackgroundColor];
            self->_wallpaperMediaStamp = stamp;
            [self applyWallpaperDim];
            LCDLog(@"wallpaper: swapped (%@) custom=%d video=%d stamp=%@", reason ?: @"?", LCDWallpaperHasCustom(), videoOK, stamp);
            if (videoPath && videoOK) {
                // 视频：新播放器先隐藏装载（poster 顶着），首帧就绪再换层
                [self teardownPendingPlayer];
                AVPlayerItem *pi = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:videoPath]];
                self->_pendingPlayer = [AVQueuePlayer queuePlayerWithItems:@[pi]];
                self->_pendingPlayer.muted = YES;
                self->_pendingLooper = [AVPlayerLooper playerLooperWithPlayer:self->_pendingPlayer templateItem:pi];
                self->_pendingItem = pi;
                self->_pendingGeneration = generation;
                self->_pendingPlayerLayer = [AVPlayerLayer playerLayerWithPlayer:self->_pendingPlayer];
                self->_pendingPlayerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
                self->_pendingPlayerLayer.frame = self.view.bounds;
                self->_pendingPlayerLayer.hidden = YES;
                [self.view.layer insertSublayer:self->_pendingPlayerLayer above:self->_wallpaperView.layer];
                [self.view insertSubview:self->_dimView aboveSubview:self->_wallpaperView];
                [pi addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial context:LCDPendingItemContext];
                [self->_pendingPlayer play]; // 预滚首帧（层隐藏中，就绪后才露面）
                if (self.view.hidden) [self->_pendingPlayer pause];
            } else {
                // 图片壁纸（或视频不可用回退 poster）：撤掉旧播放器
                [self->_player pause];
                [self->_playerLayer removeFromSuperlayer];
                self->_player = nil; self->_looper = nil; self->_playerLayer = nil; self->_currentVideoPath = nil;
            }
        });
    });
}
- (void)traitCollectionDidChange:(UITraitCollection *)prev {
    [super traitCollectionDidChange:prev];
    // 深浅色切换只刷调暗显隐，不回读文件、不解码
    if (prev.userInterfaceStyle != self.traitCollection.userInterfaceStyle) [self applyWallpaperDim];
}

// Dock 容量：与 computeMetrics 的列数一致（iPhone 竖屏 4，横屏/iPad 6）。
- (NSInteger)currentDockCapacity {
    CGSize size = self.view.bounds.size;
    return (size.width > 700 || size.width > size.height) ? 6 : 4;
}
- (NSInteger)dockCapacityValue {
    return _dockCapacity > 0 ? _dockCapacity : [self currentDockCapacity];
}

- (void)reloadData {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"desktop reloadData", ^{ [self reloadData]; }); return; }
    [self reloadWallpaper:@"enter-desktop"];
    BOOL hadLayoutFile = [[NSFileManager defaultManager] fileExistsAtPath:LCDLayoutPath()];
    NSArray<LCDAppItem *> *scanned = LCDScanApps();
    if (!hadLayoutFile) {
        // 首次运行：默认布局按名称排序、Dock 为空（与重置布局一致）
        scanned = [scanned sortedArrayUsingComparator:^NSComparisonResult(LCDAppItem *a, LCDAppItem *b) {
            return LCDCompareAppNames(a, b);
        }];
    }
    NSMutableDictionary<NSString *, LCDAppItem *> *byRel = [NSMutableDictionary dictionary];
    for (LCDAppItem *it in scanned) byRel[it.relativeBundlePath] = it;
    _appsByRel = byRel;

    // 条目对齐（照 ZC HomeLayout.reconcile）：已删/隐藏客体离开原位或文件夹；
    // 重复条目保留首个位置；空文件夹移除；只剩一个 app 的文件夹解散为该 app
    //（iOS 行为）；未放置的新客体按扫描序接在末尾。
    NSDictionary *saved = LCDLoadLayoutDict();
    NSDictionary *savedFolders = saved[@"folders"];
    NSMutableDictionary<NSString *, LCDFolder *> *folders = [NSMutableDictionary dictionary];
    for (NSString *fid in savedFolders) {
        NSDictionary *f = savedFolders[fid];
        LCDFolder *folder = [[LCDFolder alloc] init];
        folder.folderID = fid;
        folder.name = f[@"name"];
        folder.items = [NSMutableArray array];
        for (NSString *eid in f[@"items"]) {
            LCDAppItem *app = byRel[[eid substringFromIndex:4]];
            if (app && ![folder.items containsObject:app]) [folder.items addObject:app];
        }
        if (folder.items.count) folders[fid] = folder;
    }
    NSMutableArray<LCDEntry *> *entries = [NSMutableArray array];
    NSMutableSet<NSString *> *placed = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSString *> *dissolvedFolderMap = [NSMutableDictionary dictionary];
    for (NSString *eid in saved[@"order"]) {
        if ([placed containsObject:eid]) continue;
        if ([eid hasPrefix:@"folder:"]) {
            LCDFolder *folder = folders[[eid substringFromIndex:7]];
            if (!folder) continue;
            [placed addObject:eid];
            // 文件夹内 app 标记已放置，避免在桌面重复出现
            NSMutableArray<LCDAppItem *> *kept = [NSMutableArray array];
            for (LCDAppItem *app in folder.items) {
                NSString *aid = [@"app:" stringByAppendingString:app.relativeBundlePath];
                if (![placed containsObject:aid]) { [placed addObject:aid]; [kept addObject:app]; }
            }
            folder.items = kept;
            if (kept.count == 1) {
                dissolvedFolderMap[eid] = [@"app:" stringByAppendingString:kept[0].relativeBundlePath];
                [entries addObject:[LCDEntry entryWithApp:kept[0]]]; // 单 app 文件夹解散
            } else if (kept.count > 1) {
                [entries addObject:[LCDEntry entryWithFolder:folder]];
            }
        } else if ([eid hasPrefix:@"app:"]) {
            LCDAppItem *app = byRel[[eid substringFromIndex:4]];
            if (!app) continue;
            [placed addObject:eid];
            [entries addObject:[LCDEntry entryWithApp:app]];
        }
    }
    for (LCDAppItem *app in scanned) {
        NSString *aid = [@"app:" stringByAppendingString:app.relativeBundlePath];
        if (![placed containsObject:aid]) {
            [placed addObject:aid];
            [entries addObject:[LCDEntry entryWithApp:app]];
        }
    }
    _entries = entries;
    // Dock 实际条目数：首次运行为 0；新版布局按 dockCount 前缀的存活条目数
    // （Dock 里的客体被删时 Dock 缩小，不从网格补位）；旧版布局按旧语义迁移。
    _dockCapacity = [self currentDockCapacity];
    NSInteger savedDock = [saved[@"dockCount"] integerValue];
    if (!hadLayoutFile) {
        _dockCount = 0;
    } else if (savedDock >= 0) {
        NSMutableSet<NSString *> *finalIDs = [NSMutableSet set];
        for (LCDEntry *e in entries) [finalIDs addObject:e.entryID];
        NSInteger survivors = 0;
        NSInteger limit = MIN(savedDock, (NSInteger)[saved[@"order"] count]);
        for (NSInteger i = 0; i < limit; i++) {
            NSString *eid = saved[@"order"][i];
            NSString *mapped = dissolvedFolderMap[eid] ?: eid;
            if ([finalIDs containsObject:mapped]) survivors++;
        }
        _dockCount = MIN(survivors, MIN(_dockCapacity, (NSInteger)entries.count));
    } else {
        _dockCount = MIN(_dockCapacity, (NSInteger)entries.count);
    }
    [self saveLayout];

    // 同步图标视图（键 = 条目 id）
    NSMutableSet<NSString *> *alive = [NSMutableSet set];
    for (LCDEntry *entry in _entries) {
        NSString *eid = entry.entryID;
        [alive addObject:eid];
        LCDIconView *v = _iconViews[eid];
        if (!v) {
            v = [[LCDIconView alloc] init];
            __weak typeof(self) weak = self;
            v.onBadgeTap = ^(LCDIconView *iv) { [weak uninstallItem:iv.item]; };
            _iconViews[eid] = v;
        }
        v.entry = entry;
        v.editing = _editing;
    }
    for (NSString *eid in _iconViews.allKeys.copy) {
        if (![alive containsObject:eid]) {
            [_iconViews[eid] removeFromSuperview];
            [_iconViews removeObjectForKey:eid];
        }
    }
    [self layoutDesktopAnimated:NO];
    // 打开的文件夹若已不存在（卸载/解散），关闭覆盖层
    if (_openFolder && ![alive containsObject:[@"folder:" stringByAppendingString:_openFolder.folderID]]) {
        [self closeFolderAnimated:NO];
    } else if (_openFolder) {
        for (LCDEntry *e in _entries) if ([e.folder.folderID isEqualToString:_openFolder.folderID]) _openFolder = e.folder;
        [_folderOverlay refreshWithFolder:_openFolder appsByRel:_appsByRel iconSize:_iconSize pitch:CGSizeMake(_pitchX, _pitchY) cellHeight:_cellH editing:_editing];
    }
    LCDLog(@"desktop: reloaded %lu entries (%lu apps, dock %ld)", (unsigned long)_entries.count, (unsigned long)scanned.count, (long)_dockCount);
}

// 持久化当前条目顺序、文件夹与 Dock 条目数（layout.json v2 + dockCount）。
- (void)saveLayout {
    NSMutableArray *order = [NSMutableArray array];
    NSMutableDictionary *folders = [NSMutableDictionary dictionary];
    for (LCDEntry *e in _entries) {
        [order addObject:e.entryID];
        if (e.folder) {
            NSMutableArray *items = [NSMutableArray array];
            for (LCDAppItem *app in e.folder.items) [items addObject:[@"app:" stringByAppendingString:app.relativeBundlePath]];
            folders[e.folder.folderID] = @{@"name": e.folder.name ?: @"文件夹", @"items": items};
        }
    }
    NSInteger dockCount = MAX(0, MIN(_dockCount, (NSInteger)_entries.count));
    LCDSaveLayoutDict(@{@"order": order, @"folders": folders, @"dockCount": @(dockCount)});
}

// 重置主屏幕布局：客体按名称排序回桌面、文件夹解散、Dock 清空、
// 自定义位置清除。只动布局文件，不碰应用与数据。
- (void)resetHomeLayout {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"desktop resetHomeLayout", ^{ [self resetHomeLayout]; }); return; }
    [self closeFolderAnimated:NO];
    [self setEditing:NO];
    NSArray<LCDAppItem *> *scanned = [LCDScanApps() sortedArrayUsingComparator:^NSComparisonResult(LCDAppItem *a, LCDAppItem *b) {
        return LCDCompareAppNames(a, b);
    }];
    NSMutableArray<LCDEntry *> *entries = [NSMutableArray array];
    for (LCDAppItem *app in scanned) [entries addObject:[LCDEntry entryWithApp:app]];
    _entries = entries;
    _dockCapacity = [self currentDockCapacity];
    _dockCount = 0;
    [self saveLayout];
    [_scrollView setContentOffset:CGPointZero animated:NO];
    _pageControl.currentPage = 0;
    [self reloadData];
    LCDLog(@"desktop: home layout reset (%lu entries, dock empty, name sorted)", (unsigned long)_entries.count);
}

// MARK: 布局（ZC 原版 HomeMetrics/HomePhoneLayout 移植）
//
// iPhone 竖屏走 HomePhoneLayout 实测表：iconSize/sideInset/firstRowTop/rowPitch/
// dockInset/dockHeight/dockPitch/pillAboveDock/圆角修正/屏圆角，表外尺寸取最近档缩放
// （与 ZC portrait() 一致）。网格 4×6，列距 =(屏宽-2*sideInset-iconSize)/3，
// 首图标中心 =(sideInset+icon/2, firstRowTop+icon/2)，cellHeight = icon+5+14.3。
// 横屏走 ZC 横屏公式（6×4、scale=min(高/428,1.2)）；Dock 保持底部（ZC 横屏 Dock
// 竖置于侧边，LCD 桌面窗口语境下保持底部 Dock，为已知适配差异）。
// iPad 沿用 LCD 既有网格（ZC 的 HomePadLayout 全表未搬，Jonny 主力 iPhone）。

typedef struct {
    CGFloat width, height, iconSize, sideInset, firstRowTop, rowPitch;
    CGFloat dockInset, dockHeight, dockPitch, pillAboveDock, cornerAdj, displayCorner;
} LCDZCPhoneLayout;

static LCDZCPhoneLayout LCDZCLayoutForSize(CGSize size) {
    static const LCDZCPhoneLayout table[] = {
        {375, 667, 60, 28,    30, 86,    0,  92,    86,    14,    0,  0},     // SE（Home 键）
        {375, 812, 64, 24.67, 67, 95,    10, 93.33, 87,    27.5,  0,  39},    // 11 Pro / 12 mini / 13 mini
        {390, 844, 64, 28,    67, 98,    12, 96,    90,    32.83, 0,  47.33}, // 12/13/14/16e/17e
        {393, 852, 64, 28.17, 80, 98.67, 12, 109.33, 86.33, 33,    -2, 55},    // 14 Pro/15/15 Pro/16
        {402, 874, 64, 30.17, 90, 100.33, 17, 103.33, 88,   35,    -6, 62},    // 16 Pro/17/17 Pro
        {414, 896, 64, 33,    70, 102.5, 12, 106,   94.5,  33.75, 0,  41.5},   // 11/11 Pro Max
        {420, 912, 68, 30.67, 96, 104.67, 17, 108.67, 92.33, 35,   -6, 62},    // Air
        {428, 926, 68, 32.17, 72, 106.33, 14, 104.67, 98.33, 40.17, 0,  53.33}, // 12 Pro Max/13 Pro Max/14 Plus
        {430, 932, 68, 33,    84, 106.67, 14, 106,   98.67, 40.17, 0,  55},    // 14 Pro Max/15 Plus/15 Pro Max/16 Plus
        {440, 956, 68, 35,    94, 108.67, 17, 117.33, 96,    43,   -6, 62},    // 16 Pro Max/17 Pro Max
    };
    CGFloat w = MIN(size.width, size.height), h = MAX(size.width, size.height);
    const LCDZCPhoneLayout *best = &table[0];
    CGFloat bestDiff = CGFLOAT_MAX;
    for (NSUInteger i = 0; i < sizeof(table) / sizeof(table[0]); i++) {
        if (fabs(table[i].width - w) < 0.5 && fabs(table[i].height - h) < 0.5) return table[i];
        CGFloat d = fabs(table[i].width - w);
        if (d < bestDiff) { bestDiff = d; best = &table[i]; }
    }
    LCDZCPhoneLayout out = *best;
    CGFloat across = w / best->width, down = h / best->height;
    out.iconSize = best->iconSize * MIN(across, down);
    out.sideInset = best->sideInset * across;
    out.firstRowTop = best->firstRowTop * down;
    out.rowPitch = best->rowPitch * down;
    out.dockInset = best->dockInset * across;
    out.dockHeight = best->dockHeight * MIN(across, down);
    out.dockPitch = best->dockPitch * across;
    out.pillAboveDock = best->pillAboveDock * down;
    return out;
}

// ZC 的 Dock 圆角公式：与图标同心（icon*0.26 + sideInset - dockInset）或与屏幕圆角同心
// （displayCorner - dockInset）取大者 + 修正量，按像素取整；dockInset=0（贴边）为 0。
static CGFloat LCDZCDockCornerRadius(LCDZCPhoneLayout layout, CGFloat scale) {
    if (layout.dockInset <= 0) return 0;
    CGFloat displayCorner = layout.displayCorner;
    UIScreen *screen = [UIScreen mainScreen];
    SEL sel = NSSelectorFromString(@"_displayCornerRadius");
    if ([screen respondsToSelector:sel]) {
        CGFloat v = ((CGFloat (*)(id, SEL))objc_msgSend)(screen, sel);
        if (isfinite(v) && v >= 0 && v <= 200) displayCorner = v;
    }
    CGFloat aroundIcons = layout.iconSize * 0.26 + layout.sideInset - layout.dockInset;
    CGFloat aroundScreen = displayCorner - layout.dockInset;
    CGFloat radius = MAX(aroundIcons, aroundScreen) + layout.cornerAdj;
    return scale > 0 ? round(radius * scale) / scale : radius;
}

- (void)computeMetrics {
    CGSize size = self.view.bounds.size;
    UIEdgeInsets safe = self.view.safeAreaInsets;
    BOOL pad = size.width > 700;
    BOOL landscape = size.width > size.height;
    _zcDockLayout = !pad && !landscape;
    const CGFloat labelBlock = 5 + 14.3; // ZC labelSpacing + labelLineHeight
    if (_zcDockLayout) {
        LCDZCPhoneLayout layout = LCDZCLayoutForSize(size);
        _cols = 4;
        _rows = 6;
        _iconSize = layout.iconSize;
        _pitchX = (size.width - layout.sideInset * 2 - layout.iconSize) / 3;
        _pitchY = layout.rowPitch;
        _firstIconCenterX = layout.sideInset + _iconSize / 2;
        _firstIconCenterY = layout.firstRowTop + _iconSize / 2;
        _dockInset = layout.dockInset;
        _dockHeight = layout.dockHeight;
        _dockPitch = layout.dockPitch;
        _pillAboveDock = layout.pillAboveDock;
        _dockCornerRadius = LCDZCDockCornerRadius(layout, [UIScreen mainScreen].scale);
        _dockTopY = size.height - _dockInset - _dockHeight;
    } else if (!pad && landscape) {
        // ZC 横屏公式：6×4，scale = min(高/428, 1.2)
        CGFloat scale = MIN(size.height / 428.0, 1.2);
        _cols = 6;
        _rows = 4;
        _dockInset = 14.4;
        _dockHeight = 105 * scale;
        _dockPitch = 0;
        _pillAboveDock = 40.2 * scale;
        _dockCornerRadius = 30;
        _dockTopY = size.height - MAX(safe.bottom, 8) - 6 - _dockHeight;
        CGFloat left = MAX(safe.left, 16 * scale) + 8 * scale;
        CGFloat right = size.width - MAX(safe.right, 16 * scale) - 8 * scale;
        CGFloat top = MAX(safe.top, 8 * scale) + 6 * scale;
        CGFloat bottom = _dockTopY - _pillAboveDock - 15;
        _pitchX = (right - left) / 6;
        _pitchY = (bottom - top) / 4;
        _iconSize = MAX(MIN(MIN(68 * scale, _pitchY - labelBlock - 2), _pitchX - 12), 20);
        _firstIconCenterX = left + _pitchX / 2;
        _firstIconCenterY = top + (_pitchY - _iconSize - labelBlock) / 2 + _iconSize / 2;
    } else {
        // iPad：沿用 LCD 既有网格
        _cols = 6;
        _dockInset = 14.4;
        _iconSize = MIN(68, (size.width - 40) / 6 * 0.8);
        _dockHeight = _iconSize + 28;
        _dockPitch = 0;
        _pillAboveDock = 40.2;
        _dockCornerRadius = 30;
        _dockTopY = size.height - MAX(safe.bottom, 8) - 6 - _dockHeight;
        _pitchX = (size.width - 40) / _cols;
        _pitchY = _iconSize + labelBlock + 20;
        _firstIconCenterX = 20 + _pitchX / 2;
        _firstIconCenterY = safe.top + 24 + _iconSize / 2;
        CGFloat availH = (_dockTopY - 34) - (safe.top + 24);
        _rows = MAX(1, (NSInteger)floor(availH / _pitchY));
    }
    _dockCapacity = _cols;
    NSInteger orderCount = (NSInteger)(_dragOrder ?: _entries).count;
    _dockCount = MAX(0, MIN(_dockCount, MIN(_dockCapacity, orderCount)));
    _cellH = _iconSize + labelBlock;
    _cellW = MAX(_pitchX - 6, _iconSize); // ZC cellWidth
    NSInteger gridCount = MAX(0, orderCount - _dockCount);
    NSInteger perPage = _cols * _rows;
    _pageCount = MAX(1, (gridCount + perPage - 1) / perPage);
}

- (CGRect)dockFrame {
    CGSize size = self.view.bounds.size;
    return CGRectMake(_dockInset, _dockTopY, size.width - _dockInset * 2, _dockHeight);
}

// 条目在当前顺序中的图标中心（self.view 坐标；网格条目含页偏移，调用方按容器换算）。
- (CGPoint)iconCenterForEntryAtIndex:(NSInteger)index {
    CGSize size = self.view.bounds.size;
    if (index < _dockCount) {
        CGRect dock = [self dockFrame];
        CGFloat centerX;
        if (_zcDockLayout && _dockPitch > 0) {
            centerX = CGRectGetMidX(dock) + (index - (_dockCount - 1) / 2.0) * _dockPitch;
        } else {
            NSInteger capacity = MAX([self dockCapacityValue], _dockCount);
            CGFloat slotW = dock.size.width / capacity;
            CGFloat startSlot = (capacity - _dockCount) / 2.0;
            centerX = dock.origin.x + slotW * (startSlot + index) + slotW / 2;
        }
        return CGPointMake(centerX, CGRectGetMidY(dock));
    }
    NSInteger g = index - _dockCount;
    NSInteger perPage = _cols * _rows;
    NSInteger page = g / perPage;
    NSInteger inPage = g % perPage;
    return CGPointMake(page * size.width + _firstIconCenterX + (inPage % _cols) * _pitchX,
                       _firstIconCenterY + (inPage / _cols) * _pitchY);
}

// 条目视图 frame（容器坐标：Dock 条目相对 _dockView，网格条目相对 _scrollView）。
- (CGRect)frameForEntryAtIndex:(NSInteger)index {
    CGPoint center = [self iconCenterForEntryAtIndex:index];
    if (index < _dockCount) {
        CGRect dock = [self dockFrame];
        return CGRectMake(center.x - dock.origin.x - _cellW / 2,
                          center.y - dock.origin.y - _iconSize / 2, _cellW, _iconSize);
    }
    return CGRectMake(center.x - _cellW / 2, center.y - _iconSize / 2, _cellW, _cellH);
}

- (void)layoutDesktopAnimated:(BOOL)animated {
    [self computeMetrics];
    CGSize size = self.view.bounds.size;
    _wallpaperView.frame = self.view.bounds;
    _dimView.frame = self.view.bounds;
    _playerLayer.frame = self.view.bounds;
    _pendingPlayerLayer.frame = self.view.bounds;
    _scrollView.frame = self.view.bounds;
    _scrollView.contentSize = CGSizeMake(size.width * _pageCount, size.height);
    CGRect dock = [self dockFrame];
    _dockView.frame = dock;
    _dockGlass.frame = _dockView.bounds;
    _dockGlass.cornerRadius = _dockCornerRadius;
    // 页点中心在 Dock 上方 pillAboveDock 处（ZC pillCenter）
    _pageControl.frame = CGRectMake(0, _dockTopY - _pillAboveDock - 10, size.width, 20);
    _pageControl.numberOfPages = _pageCount;
    // 退出热区：屏幕底部整宽，高度 = 安全区 + 40（至少 52），不可见
    CGFloat exitH = MAX(self.view.safeAreaInsets.bottom, 12) + 40;
    _homePill.frame = CGRectMake(0, size.height - exitH, size.width, exitH);
    _emptyLabel.frame = CGRectMake(24, size.height / 2 - 40, size.width - 48, 80);
    _emptyLabel.hidden = _entries.count > 0;
    // 文件夹覆盖层全屏（打开时在退出热区之上？不：退出热区在文件夹打开时先关文件夹，故覆盖层在热区之上）
    _folderOverlay.frame = self.view.bounds;
    // 退出热区永远在最上层（空桌面/图标异常时也点得到）；文件夹打开时覆盖层在热区之上承接手势
    [self.view bringSubviewToFront:_homePill];
    if (_openFolder) [self.view bringSubviewToFront:_folderOverlay];

    NSArray<LCDEntry *> *order = _dragOrder ?: _entries;
    void (^place)(void) = ^{
        for (NSInteger i = 0; i < (NSInteger)order.count; i++) {
            LCDEntry *entry = order[i];
            LCDIconView *v = self->_iconViews[entry.entryID];
            if (!v) continue;
            BOOL inDock = i < self->_dockCount;
            v.showsLabel = !inDock;
            [v setIconSize:self->_iconSize];
            if (v == self->_dragView) continue;
            CGRect f = [self frameForEntryAtIndex:i];
            if (inDock) {
                if (v.superview != self->_dockView) [self->_dockView addSubview:v];
            } else {
                if (v.superview != self->_scrollView) [self->_scrollView addSubview:v];
            }
            v.frame = f;
        }
    };
    if (animated) {
        // ZC reflow：spring 0.35 bounce 0.12
        [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:place completion:nil];
    } else {
        place();
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (!_dragging) [self layoutDesktopAnimated:NO];
}

// MARK: 手势与拖动（照 ZC HomeScreenModel+Editing 的时序与判定）
//
// 时序参数（ZC HomeDesign）：reflow 悬停 110ms、合并悬停 350ms、
// 文件夹悬停打开再 650ms、拖出文件夹外 500ms 放行、边缘翻页 28pt/550ms、
// 合并区 = 目标图标中心 ±0.4*iconSize、拾起放大 1.12、落下 spring 0.4。

- (LCDIconView *)iconViewAtPoint:(CGPoint)p {
    // 先查 Dock，再查网格（坐标换算到各自容器）
    CGPoint dp = [self.view convertPoint:p toView:_dockView];
    for (LCDEntry *entry in _entries) {
        LCDIconView *v = _iconViews[entry.entryID];
        if (v.superview == _dockView && CGRectContainsPoint(v.frame, dp)) return v;
    }
    CGPoint sp = [self.view convertPoint:p toView:_scrollView];
    for (LCDEntry *entry in _entries) {
        LCDIconView *v = _iconViews[entry.entryID];
        if (v.superview == _scrollView && CGRectContainsPoint(v.frame, sp)) return v;
    }
    return nil;
}

// 某条目图标的中心（self.view 坐标）。网格条目需减去当前页偏移。
- (CGPoint)iconCenterInViewForEntryAtIndex:(NSInteger)index {
    CGPoint c = [self iconCenterForEntryAtIndex:index];
    if (index >= _dockCount) c.x -= _scrollView.contentOffset.x;
    return c;
}

- (void)handleTap:(UITapGestureRecognizer *)tap {
    if (_suppressNextTap) { _suppressNextTap = NO; return; }
    if (_openFolder) return; // 文件夹覆盖层承接全部点按
    CGPoint p = [tap locationInView:self.view];
    LCDIconView *v = [self iconViewAtPoint:p];
    if (_editing) {
        if (v && v.entry.folder) {
            [self openFolder:v.entry.folder]; // 编辑模式点文件夹照常打开（ZC）
        } else if (!v) {
            [self setEditing:NO];
        }
        return;
    }
    if (!v) return;
    if (v.entry.folder) {
        [self openFolder:v.entry.folder];
        return;
    }
    [v setPressed:YES];
    __weak typeof(self) weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [v setPressed:NO];
        [weak.manager launchApp:v.item];
    });
}

- (void)setEditing:(BOOL)editing {
    _editing = editing;
    for (LCDIconView *v in _iconViews.allValues) v.editing = editing;
    if (_openFolder) {
        [_folderOverlay setEditing:editing];
        if (!editing) [_folderOverlay finishRenaming];
    }
    LCDLog(@"desktop: editing=%d", editing);
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)lp {
    if (_openFolder && !_folderLetOut) { [self handleFolderLongPress:lp]; return; }
    CGPoint p = [lp locationInView:self.view];
    switch (lp.state) {
        case UIGestureRecognizerStateBegan: {
            LCDIconView *v = [self iconViewAtPoint:p];
            if (!v) {
                if (!_editing) [self setEditing:YES];
                return;
            }
            _pressView = v;
            _dragging = NO;
            _dragFromFolder = NO;
            _dragEntry = v.entry;
            _dragOrder = [_entries mutableCopy];
            _dragTargetIndex = [_dragOrder indexOfObject:_dragEntry];
            _pendingTargetIndex = _dragTargetIndex;
            _dragCenterInDock = _dragTargetIndex < _dockCount;
            CGPoint centerInView = [v.superview convertPoint:v.center toView:self.view];
            _dragOffset = CGPointMake(centerInView.x - p.x, centerInView.y - p.y);
            __weak typeof(self) weak = self;
            _editTimer = [NSTimer scheduledTimerWithTimeInterval:0.3 repeats:NO block:^(NSTimer *t) {
                typeof(self) strong = weak;
                if (strong && !strong->_dragging && !strong->_editing) [strong setEditing:YES];
            }];
            break;
        }
        case UIGestureRecognizerStateChanged: {
            if (!_pressView) break;
            if (!_dragging) {
                CGPoint centerInView = [_pressView.superview convertPoint:_pressView.center toView:self.view];
                CGFloat dist = hypot(p.x + _dragOffset.x - centerInView.x, p.y + _dragOffset.y - centerInView.y);
                if (dist > 10) [self beginDragWithView:_pressView];
                else break;
            }
            [self updateDragAtPoint:p];
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled: {
            [_editTimer invalidate]; _editTimer = nil;
            if (_dragging) { _suppressNextTap = YES; [self endDrag]; }
            else if (_pressView) {
                _suppressNextTap = YES;
                // 文件夹按住未移动松手 = 打开（ZC iconReleased）
                if (_pressView.entry.folder) [self openFolder:_pressView.entry.folder];
            }
            _pressView = nil;
            break;
        }
        default: break;
    }
}

- (void)beginDragWithView:(LCDIconView *)view {
    _dragging = YES;
    _scrollView.panGestureRecognizer.enabled = NO;
    [_editTimer invalidate]; _editTimer = nil;
    _dragView = view;
    [_dragView stopJiggle];
    CGRect f = [_dragView.superview convertRect:_dragView.frame toView:self.view];
    [_dragView removeFromSuperview];
    [self.view addSubview:_dragView];
    _dragView.frame = f;
    _dragView.showsLabel = YES;
    _dragView.layer.shadowColor = [UIColor blackColor].CGColor;
    _dragView.layer.shadowOpacity = 0.4;  // ZC liftedShadow
    _dragView.layer.shadowRadius = 12;
    _dragView.layer.shadowOffset = CGSizeMake(0, 6);
    [UIView animateWithDuration:0.25 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        self->_dragView.transform = CGAffineTransformMakeScale(1.12, 1.12); // ZC liftedScale
    } completion:nil];
    [self.view bringSubviewToFront:_dragView];
    if (_openFolder) [self.view bringSubviewToFront:_folderOverlay];
    [self.view bringSubviewToFront:_dragView];
}

// 当前页下标
- (NSInteger)currentPage {
    CGFloat w = MAX(1, self.view.bounds.size.width);
    return MAX(0, MIN((NSInteger)round(_scrollView.contentOffset.x / w), _pageCount - 1));
}

// 拖动图标中心（self.view 坐标）
- (CGPoint)dragCenter {
    return _dragView ? _dragView.center : CGPointZero;
}

// 合并候选：被拖 app 中心落在某条目图标中心 ±0.4*iconSize 内（ZC mergeZone）。
// 被拖的是文件夹时无候选（文件夹不进任何东西）。
- (LCDEntry *)mergeCandidateAtCenter:(CGPoint)center {
    if (!_dragEntry || _dragEntry.folder) return nil;
    NSArray<LCDEntry *> *order = _dragOrder ?: _entries;
    for (NSInteger i = 0; i < (NSInteger)order.count; i++) {
        LCDEntry *e = order[i];
        if (e == _dragEntry) continue;
        CGPoint c = [self iconCenterInViewForEntryAtIndex:i];
        CGFloat reach = _iconSize * 0.4;
        if (fabs(center.x - c.x) <= reach && fabs(center.y - c.y) <= reach) return e;
    }
    return nil;
}

// 落点下标：最近图标的左/右半决定插在其前/后（ZC slot(beside:)）。
- (NSInteger)insertionIndexAtCenter:(CGPoint)center {
    NSArray<LCDEntry *> *order = _dragOrder ?: _entries;
    NSInteger count = order.count;
    if (!count) return 0;
    // 先找最近条目（不含被拖条目本身）
    NSInteger nearest = -1;
    CGFloat best = CGFLOAT_MAX;
    for (NSInteger i = 0; i < count; i++) {
        if (order[i] == _dragEntry) continue;
        CGPoint c = [self iconCenterInViewForEntryAtIndex:i];
        CGFloat d = hypot(center.x - c.x, center.y - c.y);
        if (d < best) { best = d; nearest = i; }
    }
    if (nearest < 0) return _dragTargetIndex;
    CGPoint c = [self iconCenterInViewForEntryAtIndex:nearest];
    NSInteger idx = center.x < c.x ? nearest : nearest + 1;
    // 换算到「移除被拖条目后」的下标系
    NSInteger cur = [order indexOfObject:_dragEntry];
    if (cur != NSNotFound && idx > cur) idx -= 1;
    // 按落点区域钳制：中心在 Dock 内则落点进 Dock（空 Dock 也可落入；
    // Dock 满时插到末位之前、末位被顶回网格），中心在网格则不进 Dock。
    NSInteger capacity = [self dockCapacityValue];
    NSInteger interimDock = _dockCount - (cur != NSNotFound && cur < _dockCount ? 1 : 0);
    interimDock = MAX(0, MIN(interimDock, capacity));
    if (_dragCenterInDock) {
        NSInteger maxDockInsert = interimDock >= capacity ? MAX(capacity - 1, 0) : interimDock;
        idx = MIN(idx, maxDockInsert);
    } else {
        idx = MAX(idx, interimDock);
    }
    return MAX(0, MIN(idx, count - 1));
}

- (void)cancelMerge {
    [_mergeTimer invalidate]; _mergeTimer = nil;
    [_folderHoverTimer invalidate]; _folderHoverTimer = nil;
    _mergeCandidate = nil;
    if (_mergeTarget) {
        LCDIconView *v = _iconViews[_mergeTarget.entryID];
        [v setMergeHighlight:NO];
        _mergeTarget = nil;
    }
}

- (void)scheduleMergeInto:(LCDEntry *)candidate {
    if (candidate == _mergeCandidate) return;
    [self cancelMerge];
    _mergeCandidate = candidate;
    [_reflowTimer invalidate]; _reflowTimer = nil;
    _pendingTargetIndex = -1;
    __weak typeof(self) weak = self;
    _mergeTimer = [NSTimer scheduledTimerWithTimeInterval:0.35 repeats:NO block:^(NSTimer *t) {
        typeof(self) self = weak;
        if (!self || !self->_dragging || self->_mergeCandidate != candidate) return;
        self->_mergeTarget = candidate;
        [self->_iconViews[candidate.entryID] setMergeHighlight:YES];
        if (candidate.folder) {
            self->_folderHoverTimer = [NSTimer scheduledTimerWithTimeInterval:0.65 repeats:NO block:^(NSTimer *t2) {
                typeof(self) strong = weak;
                if (strong && strong->_dragging && strong->_mergeTarget == candidate) {
                    [strong openFolderWithDrag:candidate.folder];
                }
            }];
        }
    }];
}

- (void)scheduleReflowToIndex:(NSInteger)index {
    if (index == _pendingTargetIndex) return;
    _pendingTargetIndex = index;
    [_reflowTimer invalidate];
    if (index == _dragTargetIndex) return;
    __weak typeof(self) weak = self;
    _reflowTimer = [NSTimer scheduledTimerWithTimeInterval:0.11 repeats:NO block:^(NSTimer *t) {
        typeof(self) self = weak;
        if (!self || !self->_dragging || self->_pendingTargetIndex != index) return;
        [self moveDragToIndex:index];
    }];
}

- (void)moveDragToIndex:(NSInteger)index {
    NSInteger cur = [_dragOrder indexOfObject:_dragEntry];
    if (cur == NSNotFound) return;
    NSInteger capacity = [self dockCapacityValue];
    NSInteger interimDock = _dockCount - (cur < _dockCount ? 1 : 0);
    interimDock = MAX(0, MIN(interimDock, capacity));
    [_dragOrder removeObjectAtIndex:cur];
    [_dragOrder insertObject:_dragEntry atIndex:MAX(0, MIN(index, (NSInteger)_dragOrder.count))];
    // Dock 实际条目数随落点区域更新：落入 Dock 则 +1（满时保持容量、末位顶出），
    // 落回网格则按移除后的 Dock 数（从 Dock 拖出即 -1）。
    _dockCount = _dragCenterInDock ? (interimDock >= capacity ? capacity : interimDock + 1) : interimDock;
    _dockCount = MAX(0, MIN(_dockCount, MIN(capacity, (NSInteger)_dragOrder.count)));
    _dragTargetIndex = [_dragOrder indexOfObject:_dragEntry];
    [self layoutDesktopAnimated:YES];
    [self.view bringSubviewToFront:_dragView];
    if (_openFolder) [self.view bringSubviewToFront:_folderOverlay];
    [self.view bringSubviewToFront:_dragView];
}

- (void)updateDragAtPoint:(CGPoint)p {
    _dragView.center = CGPointMake(p.x + _dragOffset.x, p.y + _dragOffset.y);
    CGPoint center = _dragView.center;
    _dragCenterInDock = CGRectContainsPoint([self dockFrame], center);
    if (_openFolder && !_folderLetOut) {
        [self followInFolderAtCenter:center];
        return;
    }
    LCDEntry *candidate = [self mergeCandidateAtCenter:center];
    if (candidate != _blockedMerge) _blockedMerge = nil;
    if (candidate && candidate != _blockedMerge) {
        [self scheduleMergeInto:candidate];
    } else {
        [self cancelMerge];
        [self scheduleReflowToIndex:[self insertionIndexAtCenter:center]];
    }
    // 边缘翻页（28pt / 550ms）
    CGSize size = self.view.bounds.size;
    NSInteger dir = 0;
    if (p.x < 28) dir = -1;
    else if (p.x > size.width - 28) dir = 1;
    if (dir != 0 && dir != _pageSwitchDir) {
        _pageSwitchDir = dir;
        [_pageSwitchTimer invalidate];
        __weak typeof(self) weak = self;
        _pageSwitchTimer = [NSTimer scheduledTimerWithTimeInterval:0.55 repeats:YES block:^(NSTimer *t) {
            typeof(self) self = weak;
            if (!self || !self->_dragging) return;
            NSInteger page = [self currentPage];
            NSInteger target = MAX(0, MIN(page + dir, self->_pageCount - 1));
            if (target != page) {
                [self->_scrollView setContentOffset:CGPointMake(target * size.width, 0) animated:YES];
                self->_pageControl.currentPage = target;
                [self scheduleReflowToIndex:[self insertionIndexAtCenter:self->_dragView.center]];
            }
        }];
    } else if (dir == 0) {
        _pageSwitchDir = 0;
        [_pageSwitchTimer invalidate];
    }
}

- (void)endDrag {
    [_pageSwitchTimer invalidate];
    _pageSwitchDir = 0;
    [_reflowTimer invalidate]; _reflowTimer = nil;
    [_folderLeaveTimer invalidate]; _folderLeaveTimer = nil;
    _pendingTargetIndex = -1;
    _blockedMerge = nil;
    if (!_dragging) return;
    if (_openFolder && !_folderLetOut) {
        [self endDragInFolder];
        return;
    }
    _dragging = NO;
    _scrollView.panGestureRecognizer.enabled = YES;
    LCDEntry *mergeTarget = _mergeTarget;
    [self cancelMerge];
    if (mergeTarget) {
        // 缩进目标图标后提交合并（ZC intoFolderScale 0.3）
        _isDroppingIntoFolder = YES;
        NSInteger ti = [_dragOrder indexOfObject:mergeTarget];
        CGPoint dest = [self iconCenterInViewForEntryAtIndex:ti];
        __weak typeof(self) weak = self;
        [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
            self->_dragView.center = dest;
            self->_dragView.transform = CGAffineTransformMakeScale(0.3, 0.3);
            self->_dragView.alpha = 0.6;
        } completion:^(BOOL finished) {
            [weak commitMergeInto:mergeTarget];
        }];
        return;
    }
    // 普通落下：先把落点对齐到手指当前位置再提交
    _dragCenterInDock = CGRectContainsPoint([self dockFrame], _dragView.center);
    NSInteger target = [self insertionIndexAtCenter:_dragView.center];
    // 无条件 move：下标相同但落点区域（Dock/网格）变化时也要更新 Dock 条目数
    [self moveDragToIndex:target];
    _entries = [_dragOrder mutableCopy];
    _dragOrder = nil;
    // 文件夹拖出的 app：其视图是临时视图，注册为该条目的正式视图
    if (!_iconViews[_dragEntry.entryID]) _iconViews[_dragEntry.entryID] = _dragView;
    [self dissolveDegenerateFolders];
    [self saveLayout];
    [self finishDropAnimation];
}

- (void)commitMergeInto:(LCDEntry *)target {
    _isDroppingIntoFolder = NO;
    LCDFolder *folder = target.folder;
    BOOL created = NO;
    if (!folder) {
        folder = [[LCDFolder alloc] init];
        folder.folderID = [NSUUID UUID].UUIDString;
        folder.name = @"文件夹";
        folder.items = [NSMutableArray arrayWithObject:target.app];
        created = YES;
    }
    [folder.items addObject:_dragEntry.app];
    // 顺序：目标位置换成文件夹（新建）或保持文件夹（已有），被拖条目移除
    NSInteger dragIndex = [_dragOrder indexOfObject:_dragEntry];
    BOOL dragInDock = dragIndex != NSNotFound && dragIndex < _dockCount;
    NSMutableArray<LCDEntry *> *order = [_dragOrder mutableCopy];
    [order removeObject:_dragEntry];
    if (created) {
        NSInteger ti = [order indexOfObject:target];
        if (ti != NSNotFound) order[ti] = [LCDEntry entryWithFolder:folder];
        // 目标图标视图改为文件夹视图
        LCDIconView *tv = _iconViews[target.entryID];
        [_iconViews removeObjectForKey:target.entryID];
        tv.entry = order[ti];
        _iconViews[order[ti].entryID] = tv;
    }
    _entries = order;
    // 被拖条目原在 Dock 时，合并后 Dock 少一条（两条变一条文件夹或拖入网格文件夹）
    if (dragInDock) _dockCount = MAX(0, _dockCount - 1);
    _dockCount = MAX(0, MIN(_dockCount, MIN([self dockCapacityValue], (NSInteger)_entries.count)));
    _dragOrder = nil;
    if (!created) [_iconViews[target.entryID] refreshIcon];
    // 被拖视图退役（其条目已进文件夹）
    LCDIconView *dv = _dragView;
    _dragView = nil;
    [_iconViews removeObjectForKey:_dragEntry.entryID];
    [dv removeFromSuperview];
    _dragEntry = nil;
    [self saveLayout];
    [self layoutDesktopAnimated:YES];
    LCDLog(@"desktop: merged into folder %@ created=%d", folder.folderID, created);
    if (created) [self openFolder:folder]; // 新建文件夹随即打开（ZC）
}

// 空文件夹移除、单 app 文件夹解散（落下/卸载后调用）。
- (void)dissolveDegenerateFolders {
    NSMutableArray<LCDEntry *> *out = [NSMutableArray array];
    NSInteger originalDockCount = _dockCount;
    NSInteger dockCount = _dockCount;
    for (NSInteger i = 0; i < (NSInteger)_entries.count; i++) {
        LCDEntry *e = _entries[i];
        if (!e.folder) { [out addObject:e]; continue; }
        if (e.folder.items.count == 0) {
            if (i < originalDockCount) dockCount--; // Dock 里的空文件夹移除后 Dock 缩小
            LCDIconView *v = _iconViews[e.entryID];
            [v removeFromSuperview];
            [_iconViews removeObjectForKey:e.entryID];
            continue;
        }
        if (e.folder.items.count == 1) {
            LCDAppItem *app = e.folder.items[0];
            LCDEntry *appEntry = [LCDEntry entryWithApp:app];
            LCDIconView *v = _iconViews[e.entryID];
            [_iconViews removeObjectForKey:e.entryID];
            v.entry = appEntry;
            _iconViews[appEntry.entryID] = v;
            [out addObject:appEntry];
            continue;
        }
        [out addObject:e];
    }
    _entries = out;
    _dockCount = MAX(0, MIN(dockCount, (NSInteger)_entries.count));
}

- (void)finishDropAnimation {
    LCDIconView *dv = _dragView;
    _dragView = nil;
    NSInteger idx = [_entries indexOfObject:_dragEntry];
    CGPoint dest = idx == NSNotFound ? dv.center : [self iconCenterInViewForEntryAtIndex:idx];
    __weak typeof(self) weak = self;
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:^{
        dv.center = dest;
        dv.transform = CGAffineTransformIdentity;
        dv.alpha = 1;
    } completion:^(BOOL finished) {
        dv.layer.shadowOpacity = 0;
        [dv removeFromSuperview];
        typeof(self) strong = weak;
        if (!strong) return;
        [strong layoutDesktopAnimated:NO];
        if (strong->_editing) [dv startJiggle];
    }];
    _dragEntry = nil;
    LCDLog(@"desktop: layout saved (%lu entries)", (unsigned long)_entries.count);
}

- (void)handleEdgePan:(UIScreenEdgePanGestureRecognizer *)edge {
    // 滑动中途就触发，不等 Ended（系统手势可能先抢走收尾）
    if (edge.state == UIGestureRecognizerStateChanged || edge.state == UIGestureRecognizerStateEnded) {
        CGPoint t = [edge translationInView:self.view];
        if (t.y < -30) {
            edge.enabled = NO;
            edge.enabled = YES;
            [self requestExit];
        }
    }
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)sv {
    CGFloat w = MAX(1, sv.bounds.size.width);
    _pageControl.currentPage = (NSInteger)round(sv.contentOffset.x / w);
}

// MARK: 文件夹打开/关闭与文件夹内拖动

- (CGRect)folderIconFrameInView:(LCDFolder *)folder {
    for (NSInteger i = 0; i < (NSInteger)_entries.count; i++) {
        if (_entries[i].folder == folder) {
            CGPoint c = [self iconCenterInViewForEntryAtIndex:i];
            return CGRectMake(c.x - _iconSize / 2, c.y - _iconSize / 2, _iconSize, _iconSize);
        }
    }
    CGRect b = self.view.bounds;
    return CGRectMake(b.size.width / 2 - _iconSize / 2, b.size.height / 2 - _iconSize / 2, _iconSize, _iconSize);
}

- (void)openFolder:(LCDFolder *)folder {
    if (!folder || _openFolder == folder) return;
    [self computeMetrics];
    _openFolder = folder;
    _folderSettled = NO;
    _folderLetOut = NO;
    _folderOverlay.hidden = NO;
    [self.view bringSubviewToFront:_folderOverlay];
    CGRect iconFrame = [self folderIconFrameInView:folder];
    __weak typeof(self) weak = self;
    [_folderOverlay openWithFolder:folder iconFrame:iconFrame iconSize:_iconSize pitch:CGSizeMake(_pitchX, _pitchY) cellHeight:_cellH editing:_editing completion:^{
        typeof(self) strong = weak;
        if (strong) strong->_folderSettled = YES;
    }];
    LCDLog(@"folder: open %@ (%lu items)", folder.folderID, (unsigned long)folder.items.count);
}

- (void)closeFolderAnimated:(BOOL)animated {
    if (!_openFolder) return;
    [_folderOverlay finishRenaming];
    LCDFolder *folder = _openFolder;
    _openFolder = nil;
    _folderSettled = NO;
    _folderLetOut = NO;
    CGRect iconFrame = [self folderIconFrameInView:folder];
    [_folderOverlay closeToIconFrame:iconFrame animated:animated completion:^{
        self->_folderOverlay.hidden = YES;
    }];
    // 文件夹图标刷新（mini 顺序/名称可能变了）
    LCDIconView *v = _iconViews[[@"folder:" stringByAppendingString:folder.folderID]];
    v.entry = v.entry;
    [v refreshIcon];
    [v setNeedsLayout];
    LCDLog(@"folder: close %@", folder.folderID);
}

- (void)renameOpenFolder:(NSString *)name {
    if (!_openFolder) return;
    _openFolder.name = name;
    [self saveLayout];
    LCDIconView *v = _iconViews[[@"folder:" stringByAppendingString:_openFolder.folderID]];
    v.entry = v.entry;
}

// 悬停打开文件夹承接拖动：被拖 app 先置于文件夹末尾，面板打开后可在内 reflow。
- (void)openFolderWithDrag:(LCDFolder *)folder {
    [self cancelMerge];
    [_reflowTimer invalidate]; _reflowTimer = nil;
    _pendingTargetIndex = -1;
    _dragFromFolder = NO;
    _folderLetOut = NO;
    // 预览：被拖条目从桌面顺序移除（文件夹内容预览由覆盖层按 _folderDragItems 呈现）
    [_dragOrder removeObject:_dragEntry];
    [self openFolder:folder];
    [self.view bringSubviewToFront:_dragView];
    [_folderOverlay beginDragPreviewWithItem:_dragEntry.app atIndex:(NSInteger)folder.items.count];
    LCDLog(@"folder: hover-open with drag %@", folder.folderID);
}

// 文件夹内跟随：面板内 reflow；出面板+24pt 持续 500ms 后放行到桌面。
- (void)followInFolderAtCenter:(CGPoint)center {
    CGRect panel = _folderOverlay.panelFrame;
    CGRect holds = CGRectInset(panel, -24, -24); // ZC folderDragMargin
    if (CGRectContainsPoint(holds, center)) {
        [_folderLeaveTimer invalidate]; _folderLeaveTimer = nil;
        [_folderOverlay updateDragPreviewAtCenter:center];
    } else if (!_folderLeaveTimer && _folderSettled) {
        [_reflowTimer invalidate]; _reflowTimer = nil;
        __weak typeof(self) weak = self;
        _folderLeaveTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:NO block:^(NSTimer *t) {
            typeof(self) self = weak;
            if (!self || !self->_dragging) return;
            [self letOutOfFolder];
        }];
    }
}

// 文件夹收回图标，被拖 app 回到桌面继续拖动（ZC letOutOfFolder）。
- (void)letOutOfFolder {
    [_folderLeaveTimer invalidate]; _folderLeaveTimer = nil;
    if (!_openFolder) return;
    LCDFolder *folder = _openFolder;
    [_folderOverlay endDragPreview];
    // 被拖 app 离开文件夹（悬停承接时本就不在文件夹内，移除为空操作）
    [folder.items removeObject:_dragEntry.app];
    LCDIconView *fv = _iconViews[[@"folder:" stringByAppendingString:folder.folderID]];
    [fv refreshIcon];
    _folderLetOut = YES;
    _blockedMerge = nil;
    for (LCDEntry *e in _entries) if (e.folder == folder) _blockedMerge = e;
    // 桌面预览顺序：被拖条目插到文件夹图标旁
    _dragOrder = [_entries mutableCopy];
    NSInteger fi = NSNotFound;
    for (NSInteger i = 0; i < (NSInteger)_dragOrder.count; i++) if (_dragOrder[i].folder == folder) fi = i;
    if (fi != NSNotFound && ![_dragOrder containsObject:_dragEntry]) {
        // 文件夹在 Dock 时，被拖 app 先落在网格首位（不擅自占 Dock），后续按手指位置 reflow
        NSInteger insertIndex = fi < _dockCount ? _dockCount : MIN(fi + 1, (NSInteger)_dragOrder.count);
        [_dragOrder insertObject:_dragEntry atIndex:MIN(insertIndex, (NSInteger)_dragOrder.count)];
    }
    _dragTargetIndex = [_dragOrder indexOfObject:_dragEntry];
    [self closeFolderAnimated:YES];
    _folderLetOut = YES; // closeFolderAnimated 会清，恢复标记供拖动路由判断
    [self layoutDesktopAnimated:YES];
    [self.view bringSubviewToFront:_dragView];
    [self updateDragAtPoint:CGPointMake(_dragView.center.x - _dragOffset.x, _dragView.center.y - _dragOffset.y)];
    LCDLog(@"folder: let out %@ with drag", folder.folderID);
}

// 文件夹内落下：提交面板预览顺序到文件夹内容；文件夹变单/空则解散。
- (void)endDragInFolder {
    _dragging = NO;
    _scrollView.panGestureRecognizer.enabled = YES;
    NSArray<LCDAppItem *> *preview = [_folderOverlay endDragPreview];
    LCDFolder *folder = _openFolder;
    if (folder && preview) {
        folder.items = [preview mutableCopy];
    }
    LCDIconView *dv = _dragView;
    _dragView = nil;
    [dv removeFromSuperview];
    // 悬停承接的拖动：app 原是桌面条目，现已进文件夹，桌面条目与视图退役
    NSInteger dragIndex = [_entries indexOfObject:_dragEntry];
    if (dragIndex != NSNotFound) {
        if (dragIndex < _dockCount) _dockCount = MAX(0, _dockCount - 1);
        [_entries removeObject:_dragEntry];
        [_iconViews removeObjectForKey:_dragEntry.entryID];
    }
    _dragEntry = nil;
    _dragOrder = nil;
    _dragFromFolder = NO;
    [self dissolveDegenerateFolders];
    [self saveLayout];
    // 文件夹可能已解散：关闭覆盖层；否则刷新面板
    BOOL folderAlive = NO;
    for (LCDEntry *e in _entries) if (e.folder == folder) folderAlive = YES;
    if (!folderAlive) {
        [self closeFolderAnimated:YES];
    } else {
        [_folderOverlay refreshWithFolder:folder appsByRel:_appsByRel iconSize:_iconSize pitch:CGSizeMake(_pitchX, _pitchY) cellHeight:_cellH editing:_editing];
        LCDIconView *v = _iconViews[[@"folder:" stringByAppendingString:folder.folderID]];
        [v refreshIcon];
    }
    [self layoutDesktopAnimated:YES];
    LCDLog(@"folder: drop committed in %@", folder.folderID);
}

// 文件夹覆盖层长按：文件夹内拖动入口（编辑模式内外均可，长按进入编辑+拖动）。
- (void)handleFolderLongPress:(UILongPressGestureRecognizer *)lp {
    if (!_openFolder) return;
    CGPoint p = [lp locationInView:self.view];
    switch (lp.state) {
        case UIGestureRecognizerStateBegan: {
            LCDAppItem *app = [_folderOverlay appAtPoint:[lp locationInView:_folderOverlay]];
            if (!app) {
                if (!_editing) [self setEditing:YES];
                return;
            }
            _dragEntry = [LCDEntry entryWithApp:app];
            _dragFromFolder = YES;
            _dragCenterInDock = NO;
            _dragging = NO;
            _dragOrder = [_entries mutableCopy];
            _dragTargetIndex = -1;
            _pendingTargetIndex = -1;
            CGRect f = [_folderOverlay iconFrameForApp:app];
            _pressView = [[LCDIconView alloc] initWithFrame:f];
            _pressView.entry = _dragEntry;
            [_pressView setIconSize:_iconSize];
            _pressView.showsLabel = YES;
            _dragOffset = CGPointMake(CGRectGetMidX(f) - p.x, CGRectGetMidY(f) - p.y);
            if (!_editing) [self setEditing:YES];
            [_folderOverlay beginDragPreviewWithItem:app atIndex:(NSInteger)[_openFolder.items indexOfObject:app]];
            break;
        }
        case UIGestureRecognizerStateChanged: {
            if (!_dragEntry) break;
            if (!_dragging) {
                CGPoint c = CGPointMake(p.x + _dragOffset.x, p.y + _dragOffset.y);
                CGRect f = [_folderOverlay iconFrameForApp:_dragEntry.app];
                if (hypot(c.x - CGRectGetMidX(f), c.y - CGRectGetMidY(f)) > 10) {
                    [self.view addSubview:_pressView];
                    [self beginDragWithView:_pressView];
                } else break;
            }
            [self updateDragAtPoint:p];
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled: {
            if (_dragging) { _suppressNextTap = YES; [self endDrag]; }
            else if (_dragEntry) {
                [_folderOverlay endDragPreview];
                [_pressView removeFromSuperview];
                _pressView = nil;
                _dragEntry = nil;
                _dragFromFolder = NO;
            }
            break;
        }
        default: break;
    }
}

- (void)launchAppFromFolder:(LCDAppItem *)app {
    [self closeFolderAnimated:NO];
    [self.manager launchApp:app];
}

// MARK: 卸载（照 LC 的 uninstall 步骤）

- (void)uninstallItem:(LCDAppItem *)item {
    NSString *name = item.displayName;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"卸载「%@」？", name]
                                                                     message:@"将从 LiveContainer 中删除这个应用。"
                                                              preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weak = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"卸载" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [weak confirmDeleteDataForItem:item];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirmDeleteDataForItem:(LCDAppItem *)item {
    if (!item.containerFolderNames.count) {
        [self performUninstall:item deleteData:NO];
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"删除「%@」的数据？", item.displayName]
                                                                     message:@"应用数据将一并删除，无法恢复。"
                                                              preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weak = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"保留数据" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
        [weak performUninstall:item deleteData:NO];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [weak performUninstall:item deleteData:YES];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)performUninstall:(LCDAppItem *)item deleteData:(BOOL)deleteData {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSFileManager *fm = [NSFileManager defaultManager];
        NSError *err = nil;
        BOOL ok = [fm removeItemAtPath:item.bundlePath error:&err];
        LCDLog(@"uninstall: %@ bundle removed=%d err=%@", item.relativeBundlePath, ok, err.localizedDescription);
        if (ok && deleteData) {
            NSString *dataRoot = [LCDDocumentsPath() stringByAppendingPathComponent:@"Data/Application"];
            for (NSString *folder in item.containerFolderNames) {
                [fm removeItemAtPath:[dataRoot stringByAppendingPathComponent:folder] error:nil];
                // LCUtils.removeAppKeychain：删 alis=<folder> 的钥匙串条目
                NSArray *classes = @[(id)kSecClassGenericPassword, (id)kSecClassInternetPassword, (id)kSecClassCertificate, (id)kSecClassKey, (id)kSecClassIdentity];
                for (id cls in classes) {
                    NSDictionary *q = @{(__bridge id)kSecClass: cls, @"alis": folder};
                    SecItemDelete((__bridge CFDictionaryRef)q);
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [self reloadData];
        });
    });
}
@end

// MARK: - 软件设置（纯色系统背景）

@interface LCDSettingsViewController : UITableViewController <PHPickerViewControllerDelegate>
@property (nonatomic, weak) LCDManager *manager;
@property (nonatomic, weak) LCDDesktopViewController *desktop;
@end

@implementation LCDSettingsViewController {
    UILabel *_updateVersionLabel; // 检查面板：当前版本行
    UILabel *_updateLatestLabel;  // 检查面板：最新版本行
    UILabel *_updateStatusLabel;  // 检查面板：状态行（已是最新/发现新版/上次检查…）
    UIProgressView *_progressView;
    UISwitch *_autoCheckSwitch;
    BOOL _didAutoCheckThisOpen;   // 本次打开设置只自动检查一次（弹窗也只弹一次）
    UISwitch *_defaultSwitch;
    UISwitch *_swipeUpSwitch;
    UIImageView *_wallpaperThumb;
    UIView *_wallpaperThumbDim;       // 预览调暗层（深色+调暗开时压黑 0.22，与 LC 本体预览一致）
    UIView *_wallpaperBadge;          // 视频壁纸的播放徽标（与 LC 本体预览一致，可点按播放/暂停）
    UIView *_wallpaperFPSBadge;       // 预览右上角：源帧率徽标（如 120fps，取原文件不取转码产物）
    UIView *_wallpaperResBadge;       // 预览左上角：源分辨率徽标（如 1080×1920，普通视频取原文件）
    UIView *_wallpaperSelResBadge;    // 预览左下角：所选分辨率徽标（如 720P，仅普通视频）
    UIView *_wallpaperSelFPSBadge;    // 预览右下角：所选帧率徽标（如 60fps，仅普通视频）
    AVPlayer *_previewPlayer;         // 预览播放器（静音循环，离开设置页暂停）
    AVPlayerLayer *_previewLayer;
    AVPlayerLooper *_previewLooper;
    BOOL _previewPlaying;
    UISwitch *_wallpaperDimSwitch;    // 深色外观下调暗壁纸（写 LC 同键 LCWallpaperDimmed）
    UIImage *_wallpaperThumbImage;    // 预览图缓存（按 LC 文件指纹失效，避免列表刷新反复解码）
    NSString *_wallpaperThumbFingerprint;
    NSString *_wallpaperSeenFingerprint; // 设置打开时见到的 LC 文件指纹（LC 本体改了壁纸则回读刷新）
    UIProgressView *_wallpaperProgress; // 转码进度（处理中才显示）
    UILabel *_wallpaperProgressLabel;
    BOOL _wallpaperPreparing;         // 壁纸处理中（禁用选择行）
    double _wallpaperProgressValue;   // 0..1；-1 不定（图片处理）
    NSInteger _wallpaperGeneration;   // 后选的壁纸/默认优先，迟到的旧处理作废（与 LCWallpaperStore 一致）
    BOOL _wallpaperRetranscodeFailed; // 上次重转码失败（脚注提示，与 LC 本体一致）
}

- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"软件设置";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(done)];
    __weak typeof(self) weak = self;
    [LCDUpdater shared].onStateChange = ^{ [weak refreshUpdatePanel]; };
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateInstalled:) name:@"LCDUpdateInstalled" object:nil];
}

- (void)done { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // 单一数据源：设置每次打开都从 LC 本体文件回读。LC 本体在底下改了壁纸/调暗开关时，
    // 指纹变化 → 刷新壁纸区结构（有/无壁纸、调暗开关）并让桌面回读。
    NSString *fingerprint = LCDWallpaperFingerprint();
    if (![fingerprint isEqualToString:_wallpaperSeenFingerprint]) {
        _wallpaperSeenFingerprint = fingerprint;
        LCDLog(@"wallpaper: settings read back from LC files (custom=%d)", LCDWallpaperHasCustom());
        [self.desktop reloadWallpaper:@"settings-open"];
        [self.tableView reloadData];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    // 打开设置自动检查一次（与 LCHome 一致）：发现新版本直接弹更新窗，
    // 已是最新/失败只更新面板状态行。开关关时管理器直接跳过。
    if (!_didAutoCheckThisOpen && [LCDSettings shared].autoCheckUpdate) {
        _didAutoCheckThisOpen = YES;
        [self.manager autoCheckForUpdateOnSettingsOpen];
    }
}

- (NSString *)lastCheckText {
    NSDate *d = [LCDUpdater shared].lastCheckDate;
    if (!d) return @"尚未检查";
    static NSDateFormatter *fmt;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        fmt = [[NSDateFormatter alloc] init];
        fmt.locale = [NSLocale localeWithLocaleIdentifier:@"zh_CN"];
        fmt.dateFormat = @"M月d日 HH:mm";
    });
    return [NSString stringWithFormat:@"上次 %@", [fmt stringFromDate:d]];
}

- (void)updateInstalled:(NSNotification *)note {
    // 重启弹窗统一由 LCDManager 从呈现链顶层弹出（唯一 presenter，防双弹/防设置页已关时无人弹）；
    // 设置页这里只刷新面板。通知按发帖线程投递，必须切回主队列。
    LCDRunOnMain(@"settings updateInstalled", ^{ [self refreshUpdatePanel]; });
}

- (void)refreshUpdatePanel {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"settings refreshUpdatePanel", ^{ [self refreshUpdatePanel]; }); return; }
    // 检查面板三行（当前/最新/状态）与进度条都由 cell 按更新器现状态重算，整表刷新即可
    [self.tableView reloadData];
}

// 壁纸区结构与 LC 本体主屏幕壁纸页一致：没壁纸时只有预览+「选择新壁纸」；
// 有壁纸时多出「深色外观下调暗壁纸」开关，另起一节「使用默认壁纸」；
// 普通视频壁纸（非实况照片）再多一节视频分辨率/帧率选择。
- (BOOL)showsVideoOptions {
    return LCDWallpaperHasCustom() && LCDWallpaperIsVideo() && !LCDWallpaperSourceIsLivePhoto();
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv {
    if (!LCDWallpaperHasCustom()) return 3;
    return [self showsVideoOptions] ? 5 : 4;
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    switch (s) {
        case 0: return 4; // 检查面板（LCHome 样式）：版本状态 + 检查按钮 + 自动检查开关 + 回退
        case 1: return 3; // 默认进入桌面模式 / 全屏上滑返回 / 重置主屏幕布局
        case 2: return LCDWallpaperHasCustom() ? 3 : 2; // 壁纸：预览/选择新壁纸[/调暗开关]
        case 3: return [self showsVideoOptions] ? 2 : 1; // 视频选项（分辨率/帧率）或使用默认壁纸
        case 4: return 1; // 使用默认壁纸（有视频选项节时）
        default: return 0;
    }
}
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    if (s == 0) return [NSString stringWithFormat:@"在线更新 · 当前 %@", LCDVersion];
    return @[@"", @"通用", @"桌面壁纸", @"", @""][s];
}
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == 0) {
        return @"打开软件设置或回到 LC 主界面时自动检查更新，发现新版本会直接弹出更新提示（同一版本本次运行只提示一次）。";
    }
    if (s == 1) {
        return @"重置后桌面按名称排序恢复默认排列：文件夹解散、Dock 清空、自定义位置移除。只影响桌面布局，不动应用与数据。";
    }
    if (s == 2) {
        // 与 LC 本体一致：有壁纸时脚注讲调暗，没壁纸时脚注讲可选媒体
        return LCDWallpaperHasCustom()
            ? @"在深色模式下，壁纸会略微变暗，以便 App 名称保持易读。"
            : @"照片、实况照片和视频都可以设为壁纸。";
    }
    if (s == 3 && [self showsVideoOptions]) {
        if (_wallpaperRetranscodeFailed) return @"重新转码失败，当前视频保持不变。新设置将在下次选择视频时生效。";
        NSInteger sourceFPS = LCDWallpaperVideoSourceFPS();
        if (sourceFPS == 0 && LCDWallpaperOriginalPath()) sourceFPS = LCDWallpaperSourceFrameRate(LCDWallpaperOriginalPath());
        NSInteger effective = sourceFPS > 0 ? MIN(sourceFPS, LCDWallpaperVideoFPS()) : 0;
        if (effective > 0 && effective != LCDWallpaperVideoFPS()) {
            return [NSString stringWithFormat:@"源视频 %ldfps，按 %ldfps 播放。", (long)sourceFPS, (long)effective];
        }
        return LCDWallpaperOriginalPath()
            ? @"更改后会按新设置重新转码当前视频。"
            : @"当前视频未保留原文件，更改将在下次选择视频时生效。";
    }
    return nil;
}

// 壁纸预览四角规格徽标（与 LC 本体预览一致的胶囊样式：半粗白字、黑 0.45 胶囊底）。
// LCD 预览框紧凑（高 190、宽约 88），左右徽标按文本实测宽等比分配：
// 文本区先扣掉两边内边距再等比缩放，字号自动缩到刚好放下（不截断、不重叠）。
// 徽标为胶囊容器 + 内标签（内边距横 4），缩放只作用于文本区。
- (CGFloat)wallpaperSpecBadgeTextWidth:(NSString *)text {
    if (!text.length) return 0;
    UIFont *f = [UIFont systemFontOfSize:9.5 weight:UIFontWeightSemibold];
    return ceil([text sizeWithAttributes:@{NSFontAttributeName: f}].width);
}
- (UIView *)wallpaperSpecBadgeWithText:(NSString *)text textWidth:(CGFloat)textWidth {
    UIView *capsule = [[UIView alloc] init];
    capsule.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.45];
    capsule.layer.cornerRadius = 17.0 / 2;
    capsule.layer.masksToBounds = YES;
    capsule.translatesAutoresizingMaskIntoConstraints = NO;
    capsule.hidden = text.length == 0;
    UILabel *b = [[UILabel alloc] init];
    b.font = [UIFont systemFontOfSize:9.5 weight:UIFontWeightSemibold];
    b.adjustsFontSizeToFitWidth = YES;
    b.minimumScaleFactor = 0.6;
    b.textColor = [UIColor whiteColor];
    b.textAlignment = NSTextAlignmentCenter;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    b.text = text;
    [capsule addSubview:b];
    [NSLayoutConstraint activateConstraints:@[
        [b.leadingAnchor constraintEqualToAnchor:capsule.leadingAnchor constant:4],
        [b.trailingAnchor constraintEqualToAnchor:capsule.trailingAnchor constant:-4],
        [b.topAnchor constraintEqualToAnchor:capsule.topAnchor],
        [b.bottomAnchor constraintEqualToAnchor:capsule.bottomAnchor],
        [capsule.widthAnchor constraintEqualToConstant:MAX(20, textWidth + 8)],
        [capsule.heightAnchor constraintEqualToConstant:17],
    ]];
    return capsule;
}
// 一排左右徽标的文本宽分配：可用文本宽 = 行可用宽 − 两徽标内边距（各 8）；
// 两文本总宽超限时等比缩放（字号随之缩），单徽标时不放大、只封顶。
- (void)wallpaperSpecBadgeWidthsForLeft:(NSString *)left right:(NSString *)right
                               rowAvail:(CGFloat)rowAvail
                              leftWidth:(CGFloat *)leftWidth rightWidth:(CGFloat *)rightWidth {
    CGFloat lw = [self wallpaperSpecBadgeTextWidth:left];
    CGFloat rw = [self wallpaperSpecBadgeTextWidth:right];
    CGFloat availText = MAX(0, rowAvail - 16);
    CGFloat total = lw + rw;
    CGFloat scale = total > 0 ? MIN(1.0, availText / total) : 1.0;
    *leftWidth = lw * scale;
    *rightWidth = rw * scale;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    LCDUpdater *u = [LCDUpdater shared];
    if (ip.section == 0) {
        if (ip.row == 0) {
            // 版本状态（LCHome 面板样式）：当前版本 / 最新版本 / 状态三行一目了然，下载时带进度条
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            UILabel *name = [[UILabel alloc] init];
            name.text = @"LCDesktop";
            name.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
            name.translatesAutoresizingMaskIntoConstraints = NO;
            [c.contentView addSubview:name];
            _updateVersionLabel = [[UILabel alloc] init];
            _updateVersionLabel.font = [UIFont systemFontOfSize:14];
            _updateVersionLabel.textColor = [UIColor secondaryLabelColor];
            _updateVersionLabel.text = [NSString stringWithFormat:@"当前版本 %@", LCDVersion];
            _updateVersionLabel.translatesAutoresizingMaskIntoConstraints = NO;
            [c.contentView addSubview:_updateVersionLabel];
            _updateLatestLabel = [[UILabel alloc] init];
            _updateLatestLabel.font = [UIFont systemFontOfSize:14];
            _updateLatestLabel.textColor = [UIColor secondaryLabelColor];
            NSString *latest = u.lastCheckDate
                ? (LCDCompareVersions(u.remoteVersion, LCDVersion) == NSOrderedDescending ? u.remoteVersion : LCDVersion)
                : nil;
            _updateLatestLabel.text = latest
                ? [NSString stringWithFormat:@"最新版本 %@", latest]
                : @"最新版本 —";
            _updateLatestLabel.translatesAutoresizingMaskIntoConstraints = NO;
            [c.contentView addSubview:_updateLatestLabel];
            _updateStatusLabel = [[UILabel alloc] init];
            _updateStatusLabel.font = [UIFont systemFontOfSize:13];
            _updateStatusLabel.numberOfLines = 2;
            BOOL hasNewer = LCDCompareVersions(u.remoteVersion, LCDVersion) == NSOrderedDescending;
            if (u.state == LCDUpdateChecking) {
                _updateStatusLabel.text = @"正在检查更新…";
                _updateStatusLabel.textColor = [UIColor secondaryLabelColor];
            } else if (u.state == LCDUpdateDownloading) {
                _updateStatusLabel.text = u.downloadProgress >= 0
                    ? [NSString stringWithFormat:@"%@ %d%%", u.statusText, (int)lround(u.downloadProgress * 100)]
                    : u.statusText;
                _updateStatusLabel.textColor = [UIColor secondaryLabelColor];
            } else if (u.state == LCDUpdateReadyToInstall || hasNewer) {
                _updateStatusLabel.text = [NSString stringWithFormat:@"发现新版本 %@ · %@", u.remoteVersion, [self lastCheckText]];
                _updateStatusLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
                _updateStatusLabel.textColor = [UIColor systemOrangeColor];
            } else if (u.state == LCDUpdateFailed) {
                _updateStatusLabel.text = u.statusText;
                _updateStatusLabel.textColor = [UIColor systemRedColor];
            } else if (u.lastCheckDate) {
                _updateStatusLabel.text = [NSString stringWithFormat:@"已是最新版本 · %@", [self lastCheckText]];
                _updateStatusLabel.textColor = [UIColor systemGreenColor];
            } else {
                _updateStatusLabel.text = [self lastCheckText];
                _updateStatusLabel.textColor = [UIColor secondaryLabelColor];
            }
            _updateStatusLabel.translatesAutoresizingMaskIntoConstraints = NO;
            [c.contentView addSubview:_updateStatusLabel];
            _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
            _progressView.hidden = u.state != LCDUpdateDownloading;
            _progressView.progress = u.downloadProgress >= 0 ? (float)u.downloadProgress : 0;
            _progressView.translatesAutoresizingMaskIntoConstraints = NO;
            [c.contentView addSubview:_progressView];
            [NSLayoutConstraint activateConstraints:@[
                [name.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
                [name.topAnchor constraintEqualToAnchor:c.contentView.topAnchor constant:10],
                [_updateVersionLabel.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
                [_updateVersionLabel.topAnchor constraintEqualToAnchor:name.bottomAnchor constant:3],
                [_updateLatestLabel.leadingAnchor constraintEqualToAnchor:_updateVersionLabel.trailingAnchor constant:14],
                [_updateLatestLabel.firstBaselineAnchor constraintEqualToAnchor:_updateVersionLabel.firstBaselineAnchor],
                [_updateStatusLabel.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
                [_updateStatusLabel.trailingAnchor constraintLessThanOrEqualToAnchor:c.contentView.trailingAnchor constant:-16],
                [_updateStatusLabel.topAnchor constraintEqualToAnchor:_updateVersionLabel.bottomAnchor constant:3],
                [_progressView.leadingAnchor constraintEqualToAnchor:name.leadingAnchor],
                [_progressView.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-16],
                [_progressView.topAnchor constraintEqualToAnchor:_updateStatusLabel.bottomAnchor constant:6],
                [_progressView.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-10],
            ]];
            return c;
        }
        if (ip.row == 1) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.textLabel.textAlignment = NSTextAlignmentCenter;
            if (u.state == LCDUpdateReadyToInstall) {
                c.textLabel.text = [NSString stringWithFormat:@"更新到 %@", u.remoteVersion];
                c.textLabel.textColor = [UIColor systemBlueColor];
            } else if (u.state == LCDUpdateChecking) {
                c.textLabel.text = @"正在检查…";
                c.textLabel.textColor = [UIColor tertiaryLabelColor];
                c.selectionStyle = UITableViewCellSelectionStyleNone;
            } else if (u.state == LCDUpdateDownloading) {
                c.textLabel.text = @"正在下载…";
                c.textLabel.textColor = [UIColor tertiaryLabelColor];
                c.selectionStyle = UITableViewCellSelectionStyleNone;
            } else {
                c.textLabel.text = @"检查更新";
                c.textLabel.textColor = [UIColor systemBlueColor];
            }
            return c;
        }
        if (ip.row == 2) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            c.textLabel.text = @"自动检查更新";
            _autoCheckSwitch = [[UISwitch alloc] init];
            _autoCheckSwitch.on = [LCDSettings shared].autoCheckUpdate;
            [_autoCheckSwitch addTarget:self action:@selector(autoCheckSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            c.accessoryView = _autoCheckSwitch;
            return c;
        }
        // 回退到上一版本（LCHome 样式：左对齐标题 + 说明副标题）：有备份才可点
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        if ([u hasBackup]) {
            NSString *bv = [u backupVersion];
            c.textLabel.text = bv ? [NSString stringWithFormat:@"回退到上一版本（%@）", bv] : @"回退到上一版本";
            c.textLabel.textColor = [UIColor systemBlueColor];
            c.detailTextLabel.text = @"更新时会自动备份上一版，可在此一键恢复";
            c.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        } else {
            c.textLabel.text = @"回退到上一版本";
            c.textLabel.textColor = [UIColor tertiaryLabelColor];
            c.detailTextLabel.text = @"无可用备份";
            c.detailTextLabel.textColor = [UIColor tertiaryLabelColor];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
        }
        return c;
    }
    if (ip.section == 1) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        if (ip.row == 0) {
            c.textLabel.text = @"默认进入桌面模式";
            _defaultSwitch = [[UISwitch alloc] init];
            _defaultSwitch.on = [LCDSettings shared].defaultDesktop;
            [_defaultSwitch addTarget:self action:@selector(defaultSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            c.accessoryView = _defaultSwitch;
        } else if (ip.row == 1) {
            c.textLabel.text = @"桌面模式全屏上滑返回";
            _swipeUpSwitch = [[UISwitch alloc] init];
            _swipeUpSwitch.on = [LCDSettings shared].swipeUpExit;
            [_swipeUpSwitch addTarget:self action:@selector(swipeUpSwitchChanged:) forControlEvents:UIControlEventValueChanged];
            c.accessoryView = _swipeUpSwitch;
        } else {
            // 重置主屏幕布局（红色破坏性样式，与 iOS 一致）
            c.selectionStyle = UITableViewCellSelectionStyleDefault;
            c.textLabel.text = @"重置主屏幕布局";
            c.textLabel.textColor = [UIColor systemRedColor];
            c.textLabel.textAlignment = NSTextAlignmentCenter;
        }
        return c;
    }
    // 视频选项（仅普通视频壁纸）：分辨率/帧率分段选择，写 LC 同键
    if (ip.section == 3 && [self showsVideoOptions]) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        BOOL isRes = ip.row == 0;
        UILabel *lab = [[UILabel alloc] init];
        lab.text = isRes ? @"视频分辨率选择" : @"视频帧率选择";
        lab.font = [UIFont systemFontOfSize:15];
        lab.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:lab];
        UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:
            isRes ? @[@"480P", @"720P", @"1080P"] : @[@"30Hz", @"60Hz", @"120Hz"]];
        NSInteger cur = isRes ? LCDWallpaperVideoResolution() : LCDWallpaperVideoFPS();
        NSArray<NSNumber *> *vals = isRes ? @[@480, @720, @1080] : @[@30, @60, @120];
        seg.selectedSegmentIndex = MAX(0, (NSInteger)[vals indexOfObject:@(cur)]);
        seg.enabled = !_wallpaperPreparing;
        if (!isRes) {
            // 高于源帧率的档位选了也没意义（转码不补帧），置灰禁用（与 LC 本体一致）。
            NSInteger maxFPS = LCDWallpaperMaxSelectableFPS();
            for (NSUInteger i = 0; i < vals.count; i++) {
                [seg setEnabled:vals[i].integerValue <= maxFPS forSegmentAtIndex:i];
            }
        }
        seg.translatesAutoresizingMaskIntoConstraints = NO;
        [seg addTarget:self action:isRes ? @selector(videoResolutionChanged:) : @selector(videoFPSChanged:)
            forControlEvents:UIControlEventValueChanged];
        [c.contentView addSubview:seg];
        [NSLayoutConstraint activateConstraints:@[
            [lab.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
            [lab.topAnchor constraintEqualToAnchor:c.contentView.topAnchor constant:10],
            [seg.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
            [seg.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-16],
            [seg.topAnchor constraintEqualToAnchor:lab.bottomAnchor constant:8],
            [seg.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-10],
        ]];
        return c;
    }
    // 使用默认壁纸（独立一节，与 LC 本体一致；仅有壁纸时存在）
    if (ip.section == 3 || ip.section == 4) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.textLabel.textAlignment = NSTextAlignmentCenter;
        c.textLabel.textColor = [UIColor systemBlueColor];
        c.textLabel.text = @"使用默认壁纸";
        return c;
    }
    // 壁纸预览：紧凑手机比例小框（高 190，按屏幕比例定宽，居中），四角规格徽标——
    // 左上源分辨率、右上源帧率、左下所选分辨率、右下所选帧率（与 LC 本体一致，
    // 一眼分清原始与更改）；图片/实况照片只有左上分辨率。
    if (ip.row == 0) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        CGSize screen = [UIScreen mainScreen].bounds.size;
        CGFloat ratio = screen.height > 0 ? screen.width / screen.height : 0.5;
        CGFloat previewH = 190;
        CGFloat previewW = previewH * ratio;
        CGFloat corner = previewH * ([UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad ? 0.025 : 0.058);
        _wallpaperThumb = [[UIImageView alloc] init];
        _wallpaperThumb.contentMode = UIViewContentModeScaleAspectFill;
        _wallpaperThumb.clipsToBounds = YES;
        _wallpaperThumb.layer.cornerRadius = corner;
        _wallpaperThumb.layer.cornerCurve = kCACornerCurveContinuous;
        _wallpaperThumb.layer.borderWidth = 1;
        _wallpaperThumb.layer.borderColor = [UIColor separatorColor].CGColor;
        _wallpaperThumb.backgroundColor = [UIColor secondarySystemBackgroundColor];
        // 预览从 LC 本体文件回读；指纹没变就复用已解码图（列表刷新不反复解码大图）
        NSString *fingerprint = LCDWallpaperFingerprint();
        if (![fingerprint isEqualToString:_wallpaperThumbFingerprint]) {
            _wallpaperThumbImage = LCDDecodeWallpaperImage(LCDWallpaperImagePath(), 1024);
            _wallpaperThumbFingerprint = fingerprint;
        }
        UIImage *img = _wallpaperThumbImage;
        _wallpaperThumb.image = img;
        _wallpaperThumb.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:_wallpaperThumb];
        // 无壁纸占位（与 LC 本体预览一致：photo 图标居中）
        UIImageView *placeholder = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"photo"]];
        placeholder.tintColor = [UIColor secondaryLabelColor];
        placeholder.hidden = img != nil;
        placeholder.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:placeholder];
        // 预览播放层迁到新预览框（cell 重建时不丢播放画面；frame 在 viewDidLayoutSubviews 里对齐）
        if (_previewPlaying && _previewLayer) {
            _previewLayer.cornerRadius = corner;
            [_wallpaperThumb.layer addSublayer:_previewLayer];
        }
        // 预览调暗（与 LC 本体预览一致：深色+调暗开时压黑 0.22）
        _wallpaperThumbDim = [[UIView alloc] init];
        _wallpaperThumbDim.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.22];
        _wallpaperThumbDim.layer.cornerRadius = corner;
        _wallpaperThumbDim.layer.cornerCurve = kCACornerCurveContinuous;
        _wallpaperThumbDim.clipsToBounds = YES;
        _wallpaperThumbDim.hidden = !(img && self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark && LCDWallpaperDimsInDark());
        _wallpaperThumbDim.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:_wallpaperThumbDim];
        // 四角徽标文本：上排原始（源分辨率/源帧率），下排所选（分辨率档位/帧率上限）；
        // 所选两项仅普通视频有（与视频选项节同条件），实况照片下排为空
        BOOL plainVideo = img && LCDWallpaperIsVideo() && !LCDWallpaperSourceIsLivePhoto();
        CGSize sourceRes = img ? LCDWallpaperSourceResolution() : CGSizeZero;
        NSString *resText = sourceRes.width > 0 ? [NSString stringWithFormat:@"%ld×%ld", (long)sourceRes.width, (long)sourceRes.height] : nil;
        NSInteger sourceFPS = plainVideo ? LCDWallpaperSourceFPSForBadge() : 0;
        NSString *fpsText = sourceFPS > 0 ? [NSString stringWithFormat:@"%ldfps", (long)sourceFPS] : nil;
        NSString *selResText = plainVideo ? [NSString stringWithFormat:@"%ldP", (long)LCDWallpaperVideoResolution()] : nil;
        NSString *selFPSText = plainVideo ? [NSString stringWithFormat:@"%ldfps", (long)LCDWallpaperVideoFPS()] : nil;
        // 左右徽标按预览宽等比分配文本宽（左右边距各 5 + 中间至少留 4），永不重叠不截断
        CGFloat rowAvail = previewW - 10 - 4;
        CGFloat resTW = 0, fpsTW = 0, selResTW = 0, selFPSTW = 0;
        [self wallpaperSpecBadgeWidthsForLeft:resText right:fpsText rowAvail:rowAvail leftWidth:&resTW rightWidth:&fpsTW];
        [self wallpaperSpecBadgeWidthsForLeft:selResText right:selFPSText rowAvail:rowAvail leftWidth:&selResTW rightWidth:&selFPSTW];
        _wallpaperResBadge = [self wallpaperSpecBadgeWithText:resText textWidth:resTW];
        _wallpaperFPSBadge = [self wallpaperSpecBadgeWithText:fpsText textWidth:fpsTW];
        _wallpaperSelResBadge = [self wallpaperSpecBadgeWithText:selResText textWidth:selResTW];
        _wallpaperSelFPSBadge = [self wallpaperSpecBadgeWithText:selFPSText textWidth:selFPSTW];
        [c.contentView addSubview:_wallpaperResBadge];
        [c.contentView addSubview:_wallpaperFPSBadge];
        [c.contentView addSubview:_wallpaperSelResBadge];
        [c.contentView addSubview:_wallpaperSelFPSBadge];
        // 播放徽标：视频/实况照片壁纸可点按在预览框内静音循环播放，再点暂停（图标随状态切换）。
        // 右下角已有所选帧率徽标时播放徽标叠在其上方，不抢角落。
        _wallpaperBadge = [[UIView alloc] init];
        _wallpaperBadge.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.45];
        _wallpaperBadge.layer.cornerRadius = 13;
        _wallpaperBadge.translatesAutoresizingMaskIntoConstraints = NO;
        UIButton *playBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        [playBtn setImage:[UIImage systemImageNamed:_previewPlaying ? @"pause.fill" : @"play.fill"
            withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIFontWeightSemibold]]
                 forState:UIControlStateNormal];
        playBtn.tintColor = [UIColor whiteColor];
        playBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [playBtn addTarget:self action:@selector(previewPlayTapped) forControlEvents:UIControlEventTouchUpInside];
        [_wallpaperBadge addSubview:playBtn];
        [NSLayoutConstraint activateConstraints:@[
            [playBtn.leadingAnchor constraintEqualToAnchor:_wallpaperBadge.leadingAnchor],
            [playBtn.trailingAnchor constraintEqualToAnchor:_wallpaperBadge.trailingAnchor],
            [playBtn.topAnchor constraintEqualToAnchor:_wallpaperBadge.topAnchor],
            [playBtn.bottomAnchor constraintEqualToAnchor:_wallpaperBadge.bottomAnchor],
        ]];
        _wallpaperBadge.hidden = !(img && LCDWallpaperIsVideo());
        [c.contentView addSubview:_wallpaperBadge];
        UILabel *lab = [[UILabel alloc] init];
        lab.text = img ? (LCDWallpaperIsVideo() ? @"当前壁纸（视频）" : @"当前壁纸") : @"默认壁纸";
        lab.font = [UIFont systemFontOfSize:15];
        lab.textAlignment = NSTextAlignmentCenter;
        lab.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:lab];
        // 处理进度（转码时显示线性进度 + 百分比；图片处理为不定进度文案）
        _wallpaperProgressLabel = [[UILabel alloc] init];
        _wallpaperProgressLabel.font = [UIFont systemFontOfSize:12];
        _wallpaperProgressLabel.textColor = [UIColor secondaryLabelColor];
        _wallpaperProgressLabel.textAlignment = NSTextAlignmentCenter;
        _wallpaperProgressLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _wallpaperProgress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _wallpaperProgress.translatesAutoresizingMaskIntoConstraints = NO;
        BOOL preparing = _wallpaperPreparing;
        _wallpaperProgressLabel.hidden = !preparing;
        _wallpaperProgress.hidden = !preparing || _wallpaperProgressValue < 0;
        _wallpaperProgress.progress = preparing && _wallpaperProgressValue >= 0 ? (float)_wallpaperProgressValue : 0;
        _wallpaperProgressLabel.text = preparing
            ? (_wallpaperProgressValue >= 0
                ? [NSString stringWithFormat:@"正在处理壁纸… %d%%", (int)lround(_wallpaperProgressValue * 100)]
                : @"正在处理壁纸…")
            : nil;
        [c.contentView addSubview:_wallpaperProgressLabel];
        [c.contentView addSubview:_wallpaperProgress];
        NSLayoutConstraint *thumbW = [_wallpaperThumb.widthAnchor constraintEqualToConstant:previewW];
        thumbW.priority = 999;
        [NSLayoutConstraint activateConstraints:@[
            [_wallpaperThumb.centerXAnchor constraintEqualToAnchor:c.contentView.centerXAnchor],
            [_wallpaperThumb.topAnchor constraintEqualToAnchor:c.contentView.topAnchor constant:10],
            thumbW,
            [_wallpaperThumb.widthAnchor constraintLessThanOrEqualToAnchor:c.contentView.widthAnchor constant:-32],
            [_wallpaperThumb.heightAnchor constraintEqualToConstant:previewH],
            [placeholder.centerXAnchor constraintEqualToAnchor:_wallpaperThumb.centerXAnchor],
            [placeholder.centerYAnchor constraintEqualToAnchor:_wallpaperThumb.centerYAnchor],
            [_wallpaperThumbDim.leadingAnchor constraintEqualToAnchor:_wallpaperThumb.leadingAnchor],
            [_wallpaperThumbDim.trailingAnchor constraintEqualToAnchor:_wallpaperThumb.trailingAnchor],
            [_wallpaperThumbDim.topAnchor constraintEqualToAnchor:_wallpaperThumb.topAnchor],
            [_wallpaperThumbDim.bottomAnchor constraintEqualToAnchor:_wallpaperThumb.bottomAnchor],
            [_wallpaperResBadge.leadingAnchor constraintEqualToAnchor:_wallpaperThumb.leadingAnchor constant:5],
            [_wallpaperResBadge.topAnchor constraintEqualToAnchor:_wallpaperThumb.topAnchor constant:5],
            [_wallpaperFPSBadge.trailingAnchor constraintEqualToAnchor:_wallpaperThumb.trailingAnchor constant:-5],
            [_wallpaperFPSBadge.topAnchor constraintEqualToAnchor:_wallpaperThumb.topAnchor constant:5],
            [_wallpaperSelResBadge.leadingAnchor constraintEqualToAnchor:_wallpaperThumb.leadingAnchor constant:5],
            [_wallpaperSelResBadge.bottomAnchor constraintEqualToAnchor:_wallpaperThumb.bottomAnchor constant:-5],
            [_wallpaperSelFPSBadge.trailingAnchor constraintEqualToAnchor:_wallpaperThumb.trailingAnchor constant:-5],
            [_wallpaperSelFPSBadge.bottomAnchor constraintEqualToAnchor:_wallpaperThumb.bottomAnchor constant:-5],
            [_wallpaperBadge.trailingAnchor constraintEqualToAnchor:_wallpaperThumb.trailingAnchor constant:-5],
            selFPSText
                ? [_wallpaperBadge.bottomAnchor constraintEqualToAnchor:_wallpaperSelFPSBadge.topAnchor constant:-5]
                : [_wallpaperBadge.bottomAnchor constraintEqualToAnchor:_wallpaperThumb.bottomAnchor constant:-5],
            [_wallpaperBadge.widthAnchor constraintEqualToConstant:26],
            [_wallpaperBadge.heightAnchor constraintEqualToConstant:26],
            [lab.centerXAnchor constraintEqualToAnchor:c.contentView.centerXAnchor],
            [lab.topAnchor constraintEqualToAnchor:_wallpaperThumb.bottomAnchor constant:8],
            [_wallpaperProgressLabel.centerXAnchor constraintEqualToAnchor:c.contentView.centerXAnchor],
            [_wallpaperProgressLabel.topAnchor constraintEqualToAnchor:lab.bottomAnchor constant:preparing ? 4 : 0],
            [_wallpaperProgressLabel.heightAnchor constraintEqualToConstant:preparing ? 16 : 0],
            [_wallpaperProgress.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
            [_wallpaperProgress.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-16],
            [_wallpaperProgress.topAnchor constraintEqualToAnchor:_wallpaperProgressLabel.bottomAnchor constant:preparing && _wallpaperProgressValue >= 0 ? 4 : 0],
            [_wallpaperProgress.heightAnchor constraintEqualToConstant:preparing && _wallpaperProgressValue >= 0 ? 4 : 0],
            [_wallpaperProgress.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-12],
        ]];
        return c;
    }
    if (ip.row == 2) {
        // 深色外观下调暗壁纸（仅有壁纸时存在；写 LC 同键，两边控制同一设置）
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        c.textLabel.text = @"深色外观下调暗壁纸";
        _wallpaperDimSwitch = [[UISwitch alloc] init];
        _wallpaperDimSwitch.on = LCDWallpaperDimsInDark();
        [_wallpaperDimSwitch addTarget:self action:@selector(wallpaperDimSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        c.accessoryView = _wallpaperDimSwitch;
        return c;
    }
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.textLabel.textAlignment = NSTextAlignmentCenter;
    // 处理中禁用选择（与 LC 本体一致：isPreparing 时 choose 不可用）
    BOOL disabled = _wallpaperPreparing;
    c.textLabel.textColor = disabled ? [UIColor tertiaryLabelColor] : [UIColor systemBlueColor];
    c.selectionStyle = disabled ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
    c.textLabel.text = @"选择新壁纸";
    return c;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 0 && ip.row == 1) {
        // 统一走管理器的手动检查流程：结果出来直接弹窗（发现新版本弹更新窗），
        // 不再直查后只在面板写一行字、等用户再点一次。
        [self.manager presentUpdateFlow];
        return;
    }
    if (ip.section == 0 && ip.row == 3) {
        LCDUpdater *u = [LCDUpdater shared];
        if (![u hasBackup]) return;
        NSString *bv = [u backupVersion];
        NSString *msg = bv
            ? [NSString stringWithFormat:@"将从 %@ 回退到 %@。回退后当前版本会保留为备份，可再次回退回来。", LCDVersion, bv]
            : [NSString stringWithFormat:@"将从 %@ 回退到上一版本。回退后当前版本会保留为备份，可再次回退回来。", LCDVersion];
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"回退到上一版本" message:msg preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        [a addAction:[UIAlertAction actionWithTitle:@"回退" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *act) {
            [[LCDUpdater shared] rollbackToBackup];
        }]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    if (ip.section == 1 && ip.row == 2) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"重置主屏幕布局"
                                                                     message:@"桌面将按名称排序恢复默认排列：所有文件夹解散、Dock 清空、自定义位置移除。应用与数据不受影响。"
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        __weak typeof(self) weak = self;
        [a addAction:[UIAlertAction actionWithTitle:@"重置" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *act) {
            [weak.desktop resetHomeLayout];
        }]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    if (ip.section == 2 && ip.row == 1) {
        if (!_wallpaperPreparing) [self pickWallpaper];
        return;
    }
    if (ip.section == 3 && [self showsVideoOptions]) return; // 视频选项行无点按动作
    if (ip.section == 3 || ip.section == 4) {
        // 使用默认壁纸：清 LC 本体壁纸文件，再回读刷新桌面与本页结构
        _wallpaperGeneration++; // 默认优先：正在处理的壁纸迟到作废
        _wallpaperPreparing = NO;
        _wallpaperProgressValue = -1;
        LCDClearWallpaper();
        _wallpaperSeenFingerprint = LCDWallpaperFingerprint();
        [self.desktop reloadWallpaper:@"lcd-clear"];
        [self.tableView reloadData];
    }
}

- (void)autoCheckSwitchChanged:(UISwitch *)sw {
    [[LCDSettings shared] applyAutoCheckUpdate:sw.on];
    LCDLog(@"settings: autoCheckUpdate=%d", sw.on);
    // 刚打开开关且本次打开还没自动查过：立即补查一次（发现新版本直接弹窗）
    if (sw.on && !_didAutoCheckThisOpen) {
        _didAutoCheckThisOpen = YES;
        [self.manager autoCheckForUpdateOnSettingsOpen];
    }
}
- (void)defaultSwitchChanged:(UISwitch *)sw {
    [[LCDSettings shared] applyDefaultDesktop:sw.on];
    LCDLog(@"settings: defaultDesktop=%d (explicit)", sw.on);
}
- (void)swipeUpSwitchChanged:(UISwitch *)sw {
    [[LCDSettings shared] applySwipeUpExit:sw.on];
    LCDLog(@"settings: swipeUpExit=%d", sw.on);
}
- (void)wallpaperDimSwitchChanged:(UISwitch *)sw {
    // 写 LC 本体同键（LCWallpaperDimmed），桌面与预览立即按新值回读
    LCDWallpaperSetDimsInDark(sw.on);
    _wallpaperSeenFingerprint = LCDWallpaperFingerprint();
    _wallpaperThumbDim.hidden = !(_wallpaperThumbImage && self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark && sw.on);
    [self.desktop reloadWallpaper:@"dim-toggle"]; // 媒体戳记不含调暗开关：只刷调暗层，不解码
}
- (void)videoResolutionChanged:(UISegmentedControl *)seg {
    NSInteger v = ((NSNumber *)@[@480, @720, @1080][MAX(0, seg.selectedSegmentIndex)]).integerValue;
    if (v == LCDWallpaperVideoResolution()) return;
    [[NSUserDefaults standardUserDefaults] setInteger:v forKey:@"LCWallpaperVideoResolution"];
    LCDLog(@"wallpaper: videoResolution=%ld", (long)v);
    [self retranscodeVideoIfPossible];
}
- (void)videoFPSChanged:(UISegmentedControl *)seg {
    NSInteger v = ((NSNumber *)@[@30, @60, @120][MAX(0, seg.selectedSegmentIndex)]).integerValue;
    if (v > LCDWallpaperMaxSelectableFPS()) { // 禁用段兜底：钳到最高可用档
        v = LCDWallpaperMaxSelectableFPS();
        seg.selectedSegmentIndex = (NSInteger)[@[@30, @60, @120] indexOfObject:@(v)];
    }
    if (v == LCDWallpaperVideoFPS()) return;
    NSInteger sourceFPS = LCDWallpaperVideoSourceFPS();
    NSInteger oldEffective = sourceFPS > 0 ? MIN(sourceFPS, LCDWallpaperVideoFPS()) : 0;
    [[NSUserDefaults standardUserDefaults] setInteger:v forKey:@"LCWallpaperVideoFPS"];
    LCDLog(@"wallpaper: videoFPS=%ld", (long)v);
    // 源帧率慢于新旧两个上限：有效帧率没变，重转码只是重写同样的帧（与 LC 本体一致）
    if (oldEffective > 0 && oldEffective == MIN(sourceFPS, v)) {
        [self.tableView reloadData];
        return;
    }
    [self retranscodeVideoIfPossible];
}
// 改分辨率/帧率后从保留的原文件重转码（与 LC 本体一致：无原文件只存选择，下次选视频生效；
// 失败当前视频不动并脚注提示；处理中改的选择在完成后按最新值再跑一次由 generation 守卫兜底）
- (void)retranscodeVideoIfPossible {
    if (_wallpaperPreparing) return;
    NSString *original = LCDWallpaperOriginalPath();
    if (!original || !LCDWallpaperIsVideo()) {
        [self.tableView reloadData]; // 脚注切到「下次选择视频时生效」
        return;
    }
    [self wallpaperBeginPreparing:YES];
    NSInteger generation = _wallpaperGeneration;
    NSInteger usedRes = LCDWallpaperVideoResolution();
    NSInteger usedFPS = LCDWallpaperVideoFPS();
    __weak typeof(self) weak = self;
    LCDRetranscodeWallpaperVideo(original, ^(double p) {
        LCDRunOnMain(@"settings retranscode progress", ^{
            typeof(self) self = weak;
            if (!self || generation != self->_wallpaperGeneration) return;
            self->_wallpaperProgressValue = p;
            self->_wallpaperProgress.progress = (float)p;
            self->_wallpaperProgress.hidden = NO;
            self->_wallpaperProgressLabel.text = [NSString stringWithFormat:@"正在处理壁纸… %d%%", (int)lround(p * 100)];
        });
    }, ^(NSString *prepared, NSString *errMsg) {
        LCDRunOnMain(@"settings retranscode done", ^{
            typeof(self) self = weak;
            if (!self) {
                if (prepared) [[NSFileManager defaultManager] removeItemAtPath:prepared error:nil];
                return;
            }
            BOOL current = generation == self->_wallpaperGeneration;
            BOOL ok = NO;
            if (current && prepared && !errMsg) {
                ok = LCDReplaceWallpaperVideo(prepared);
            }
            if (prepared) [[NSFileManager defaultManager] removeItemAtPath:prepared error:nil];
            if (!current) return;
            self->_wallpaperRetranscodeFailed = !ok;
            [self wallpaperEndPreparing:generation];
            if (ok) {
                self->_wallpaperSeenFingerprint = LCDWallpaperFingerprint();
                [self.desktop reloadWallpaper:@"lcd-retranscode"];
            }
            [self.tableView reloadData];
            // 处理期间选择又变了：按最新值再跑一次（与 LC 本体一致）
            if (LCDWallpaperVideoResolution() != usedRes || LCDWallpaperVideoFPS() != usedFPS) {
                [self retranscodeVideoIfPossible];
            }
        });
    });
}
- (void)previewPlayTapped {
    _previewPlaying = !_previewPlaying;
    if (_previewPlaying) {
        NSString *videoPath = LCDWallpaperVideoPath();
        if (!videoPath) { _previewPlaying = NO; return; }
        if (!_previewPlayer) {
            AVPlayerItem *item = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:videoPath]];
            item.preferredMaximumResolution = [UIScreen mainScreen].nativeBounds.size;
            _previewPlayer = [AVQueuePlayer queuePlayerWithItems:@[item]];
            _previewPlayer.muted = YES;
            _previewPlayer.actionAtItemEnd = AVPlayerActionAtItemEndNone;
            _previewPlayer.automaticallyWaitsToMinimizeStalling = NO;
            _previewLooper = [AVPlayerLooper playerLooperWithPlayer:(AVQueuePlayer *)_previewPlayer templateItem:item];
            _previewLayer = [AVPlayerLayer playerLayerWithPlayer:_previewPlayer];
            _previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
            _previewLayer.cornerRadius = _wallpaperThumb.layer.cornerRadius;
            _previewLayer.cornerCurve = kCACornerCurveContinuous;
            _previewLayer.masksToBounds = YES;
            [_wallpaperThumb.layer addSublayer:_previewLayer];
        }
        if (_previewLayer.superlayer != _wallpaperThumb.layer) {
            _previewLayer.cornerRadius = _wallpaperThumb.layer.cornerRadius;
            [_wallpaperThumb.layer addSublayer:_previewLayer];
        }
        _previewLayer.frame = _wallpaperThumb.bounds;
        _previewLayer.hidden = NO;
        [_previewPlayer play];
    } else {
        [_previewPlayer pause];
        _previewLayer.hidden = YES;
    }
    [self.tableView reloadData];
}
- (void)stopPreviewPlayback {
    if (!_previewPlaying && !_previewPlayer) return;
    _previewPlaying = NO;
    [_previewPlayer pause];
    _previewLayer.hidden = YES;
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // 预览播放层始终贴合当前预览框（cell 重建/旋转后重新对齐）
    if (_previewLayer && _wallpaperThumb && _previewLayer.superlayer == _wallpaperThumb.layer) {
        _previewLayer.frame = _wallpaperThumb.bounds;
    }
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self stopPreviewPlayback]; // 离开设置页暂停预览播放
}
- (void)pickWallpaper {
    // 与 LC 本体一致：图片/实况照片/视频都可选，取原始媒体（转码由本模块按 LC 参数做）
    PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
    cfg.selectionLimit = 1;
    cfg.filter = [PHPickerFilter anyFilterMatchingSubfilters:@[
        [PHPickerFilter imagesFilter], [PHPickerFilter livePhotosFilter], [PHPickerFilter videosFilter]]];
    cfg.preferredAssetRepresentationMode = PHPickerConfigurationAssetRepresentationModeCurrent;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

// MARK: 壁纸设置流程（与 LCWallpaperStore/LCWallpaperPickLoader 同序：实况照片→视频→图片）

- (void)wallpaperFailed:(NSString *)message {
    LCDRunOnMain(@"settings wallpaperFailed", ^{
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"无法设置壁纸"
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    });
}

- (void)wallpaperBeginPreparing:(BOOL)withProgress {
    _wallpaperGeneration++;
    _wallpaperPreparing = YES;
    _wallpaperProgressValue = withProgress ? 0 : -1;
    [self.tableView reloadData];
}

- (void)wallpaperEndPreparing:(NSInteger)generation {
    if (generation != _wallpaperGeneration) return;
    _wallpaperPreparing = NO;
    _wallpaperProgressValue = -1;
    [self.tableView reloadData];
}

// 图片壁纸（原路径不变：≤3000px JPEG 0.9 写 LC 文件）
- (void)setWallpaperImage:(UIImage *)image {
    [self wallpaperBeginPreparing:NO];
    NSInteger generation = _wallpaperGeneration;
    __weak typeof(self) weak = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL ok = LCDWriteWallpaperImage(image);
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) self = weak;
            if (!self) return;
            if (generation != self->_wallpaperGeneration) return; // 后选的赢
            [self wallpaperEndPreparing:generation];
            if (ok) {
                // 已先写 LC 本体壁纸文件，此处从 LC 文件回读刷新桌面与本页
                self->_wallpaperSeenFingerprint = LCDWallpaperFingerprint();
                LCDLog(@"wallpaper: read back from LC files after image set");
                [self.desktop reloadWallpaper:@"lcd-write-image"];
                [self.tableView reloadData];
            } else {
                [self wallpaperFailed:@"这张照片无法用作壁纸。"];
            }
        });
    });
}

// 视频/实况照片壁纸：转码（带进度）→ 主线程落盘 → 桌面立即播放；source 临时副本用后删除
- (void)setWallpaperVideo:(NSString *)source stillData:(NSData *)stillData isLivePhoto:(BOOL)isLivePhoto {
    [self wallpaperBeginPreparing:YES];
    NSInteger generation = _wallpaperGeneration;
    __weak typeof(self) weak = self;
    LCDPrepareWallpaperVideo(source, stillData, ^(double p) {
        LCDRunOnMain(@"settings wallpaper progress", ^{
            typeof(self) self = weak;
            if (!self || generation != self->_wallpaperGeneration) return;
            self->_wallpaperProgressValue = p;
            self->_wallpaperProgress.progress = (float)p;
            self->_wallpaperProgress.hidden = NO;
            self->_wallpaperProgressLabel.text = [NSString stringWithFormat:@"正在处理壁纸… %d%%", (int)lround(p * 100)];
        });
    }, ^(NSString *prepared, NSData *poster, NSString *errMsg) {
        LCDRunOnMain(@"settings wallpaper video prepared", ^{
            typeof(self) self = weak;
            if (!self) {
                if (prepared) [[NSFileManager defaultManager] removeItemAtPath:prepared error:nil];
                [[NSFileManager defaultManager] removeItemAtPath:source error:nil];
                return;
            }
            BOOL current = generation == self->_wallpaperGeneration;
            BOOL ok = NO;
            NSString *failMsg = errMsg;
            NSString *stagedOriginal = nil;
            if (current && prepared && !failMsg) {
                stagedOriginal = LCDStageWallpaperOriginal(source); // source 删除前暂存（与 LC 本体一致）
                ok = LCDSaveWallpaperVideo(prepared, poster, stagedOriginal, isLivePhoto);
                if (!ok) failMsg = LCDWallpaperErrUnreadableMedia;
            }
            if (prepared) [[NSFileManager defaultManager] removeItemAtPath:prepared error:nil];
            if (stagedOriginal) [[NSFileManager defaultManager] removeItemAtPath:stagedOriginal error:nil];
            [[NSFileManager defaultManager] removeItemAtPath:source error:nil];
            if (!current) return; // 被后选的壁纸/默认取代，静默丢弃
            [self wallpaperEndPreparing:generation];
            if (ok) {
                // 已先写 LC 本体壁纸文件，此处从 LC 文件回读刷新桌面与本页
                self->_wallpaperSeenFingerprint = LCDWallpaperFingerprint();
                LCDLog(@"wallpaper: read back from LC files after video set");
                [self.desktop reloadWallpaper:@"lcd-write-video"];
                [self.tableView reloadData];
            } else {
                [self wallpaperFailed:failMsg ?: LCDWallpaperErrUnreadableMedia];
            }
        });
    });
}

// 实况照片 → 配对视频文件 + 静图数据（与 LCWallpaperPickLoader.extract 一致；
// 配对视频读不出时回退按普通视频/图片加载，不直接报错）
- (void)loadLivePhoto:(PHLivePhoto *)livePhoto provider:(NSItemProvider *)provider {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForLivePhoto:livePhoto];
    PHAssetResource *paired = nil, *photo = nil;
    for (PHAssetResource *res in resources) {
        if (res.type == PHAssetResourceTypePairedVideo) paired = res;
        if (res.type == PHAssetResourceTypePhoto) photo = res;
    }
    if (!paired) {
        [self loadMovieOrImage:provider];
        return;
    }
    NSString *ext = paired.originalFilename.pathExtension.lowercaseString;
    NSString *dest = LCDWallpaperTempPath(ext);
    __weak typeof(self) weak = self;
    [[PHAssetResourceManager defaultManager] writeDataForAssetResource:paired toFile:[NSURL fileURLWithPath:dest] options:nil completionHandler:^(NSError *err) {
        if (err) {
            [[NSFileManager defaultManager] removeItemAtPath:dest error:nil];
            LCDLog(@"wallpaper: paired video write failed %@, falling back", err.localizedDescription);
            [weak loadMovieOrImage:provider];
            return;
        }
        if (!photo) {
            LCDRunOnMain(@"settings livephoto no still", ^{ [weak setWallpaperVideo:dest stillData:nil isLivePhoto:YES]; });
            return;
        }
        NSMutableData *data = [NSMutableData data];
        [[PHAssetResourceManager defaultManager] requestDataForAssetResource:photo options:nil
            dataReceivedHandler:^(NSData *chunk) { [data appendData:chunk]; }
            completionHandler:^(NSError *err2) {
                NSData *still = (!err2 && data.length) ? data.copy : nil;
                LCDRunOnMain(@"settings livephoto still", ^{ [weak setWallpaperVideo:dest stillData:still isLivePhoto:YES]; });
            }];
    }];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *r = results.firstObject;
    if (!r) return;
    NSItemProvider *provider = r.itemProvider;
    __weak typeof(self) weak = self;
    // 1) 实况照片优先（配对视频读不出时再按普通视频/图片试，与 LC 本体一致）
    if ([provider hasItemConformingToTypeIdentifier:UTTypeLivePhoto.identifier]) {
        [provider loadObjectOfClass:[PHLivePhoto class] completionHandler:^(PHLivePhoto *livePhoto, NSError *err) {
            if (livePhoto) {
                LCDRunOnMain(@"settings livephoto loaded", ^{ [weak loadLivePhoto:livePhoto provider:provider]; });
                return;
            }
            LCDLog(@"wallpaper: livephoto load failed %@, falling back", err.localizedDescription);
            [weak loadMovieOrImage:provider];
        }];
        return;
    }
    [self loadMovieOrImage:provider];
}

- (void)loadMovieOrImage:(NSItemProvider *)provider {
    __weak typeof(self) weak = self;
    // 2) 视频：文件表示复制出 picker 临时位置（回调返回后 picker 会删原文件）
    NSString *movieType = nil;
    for (NSString *tid in provider.registeredTypeIdentifiers) {
        UTType *t = [UTType typeWithIdentifier:tid];
        if (t && [t conformsToType:UTTypeMovie]) { movieType = tid; break; }
    }
    if (movieType) {
        [provider loadFileRepresentationForTypeIdentifier:movieType completionHandler:^(NSURL *url, NSError *err) {
            if (!url) {
                LCDRunOnMain(@"settings movie load failed", ^{ [weak wallpaperFailed:LCDWallpaperErrUnreadableMedia]; });
                return;
            }
            NSString *ext = url.pathExtension.lowercaseString;
            NSString *copy = LCDWallpaperTempPath(ext);
            if (![[NSFileManager defaultManager] copyItemAtPath:url.path toPath:copy error:nil]) {
                LCDRunOnMain(@"settings movie copy failed", ^{ [weak wallpaperFailed:LCDWallpaperErrUnreadableMedia]; });
                return;
            }
            LCDRunOnMain(@"settings movie loaded", ^{ [weak setWallpaperVideo:copy stillData:nil isLivePhoto:NO]; });
        }];
        return;
    }
    // 3) 图片（原路径）
    NSString *imageType = UTTypeImage.identifier;
    for (NSString *tid in provider.registeredTypeIdentifiers) {
        UTType *t = [UTType typeWithIdentifier:tid];
        if (t && [t conformsToType:UTTypeImage]) { imageType = tid; break; }
    }
    [provider loadDataRepresentationForTypeIdentifier:imageType completionHandler:^(NSData *data, NSError *err) {
        UIImage *image = data ? [UIImage imageWithData:data] : nil;
        if (!image) {
            LCDLog(@"wallpaper: picker image load failed %@", err.localizedDescription);
            LCDRunOnMain(@"settings image load failed", ^{ [weak wallpaperFailed:@"这张照片无法用作壁纸。"]; });
            return;
        }
        LCDRunOnMain(@"settings image loaded", ^{ [weak setWallpaperImage:image]; });
    }];
}
@end

// MARK: - 启动钮（圆形，玻璃层在 layoutSubviews 里钉满 bounds，杜绝 autoresizing 撑形）

static const CGFloat LCDLauncherSize = 48;

@interface LCDLauncherButton : UIButton
@property (nonatomic, strong, readonly) LCDGlassView *glass;
@property (nonatomic, readonly) CGPoint lastTouchLocation; // 最近一次触摸结束位置（按钮坐标系），点按进桌面时校验用
@property (nonatomic, readonly) BOOL hasLastTouchLocation;
@end

@implementation LCDLauncherButton {
    LCDGlassView *_glass;
    CGPoint _lastTouchLocation;
    BOOL _hasLastTouchLocation;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _glass = [[LCDGlassView alloc] initWithKind:LCDGlassLauncher cornerRadius:LCDLauncherSize / 2];
        [self addSubview:_glass];
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.26;
        self.layer.shadowRadius = 9;
        self.layer.shadowOffset = CGSizeMake(0, 3);
        self.alpha = 1;
        self.hidden = NO;
    }
    return self;
}
- (LCDGlassView *)glass { return _glass; }
- (void)layoutSubviews {
    [super layoutSubviews];
    _glass.frame = self.bounds;
    _glass.cornerRadius = self.bounds.size.height / 2;
}
// 命中区比视觉大一圈，点边缘也算点中（仅此 6pt 扩展，之外一律不算）
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    return CGRectContainsPoint(CGRectInset(self.bounds, -6, -6), point);
}
- (CGPoint)lastTouchLocation { return _lastTouchLocation; }
- (BOOL)hasLastTouchLocation { return _hasLastTouchLocation; }
// 在 super 派发 TouchUpInside 之前记下触摸结束位置，launcherTapped 据此校验：
// 只有落点在按钮命中区内的点按才进桌面，杜绝任何误触路径。
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *touch = touches.anyObject;
    if (touch) {
        _lastTouchLocation = [touch locationInView:self];
        _hasLastTouchLocation = YES;
    }
    [super touchesEnded:touches withEvent:event];
}
@end

// MARK: - 根控制器（启动钮 + 桌面）

@interface LCDRootViewController : UIViewController
@property (nonatomic, weak) LCDManager *manager;
@property (nonatomic, strong, readonly) LCDDesktopViewController *desktop;
@property (nonatomic, readonly) BOOL desktopVisible;
@property (nonatomic, readonly) BOOL desktopFullyHidden; // 桌面视图已完全隐藏（退出动画结束）
@property (nonatomic, readonly) UIView *launcherView;
- (void)setDesktopVisible:(BOOL)visible animated:(BOOL)animated;
- (void)setLauncherVisible:(BOOL)visible; // 启动钮显隐唯一入口（管理器按可见性规则调用）
- (void)repositionLauncherAboveTabBar:(CGRect)tabBarFrame;
// 启动遮罩：桌面点图标后盖住整个窗口（图标+名称+进度），
// 直到客体窗口真正到前台才撤，LC 本体界面全程不露面。
- (void)showLaunchCoverForItem:(LCDAppItem *)item;
- (void)hideLaunchCover;
@property (nonatomic, readonly) BOOL launchCoverVisible;
@end

@implementation LCDRootViewController {
    UIButton *_launcher;
    LCDGlassView *_launcherGlass;
    LCDDesktopViewController *_desktop;
    BOOL _desktopVisible;
    UIView *_launchCover;
    UIImageView *_launchCoverIcon;
    UILabel *_launchCoverName;
    UIActivityIndicatorView *_launchCoverSpinner;
    UILabel *_launchCoverStatus;
    CGRect _tabBarFrame;
    CGSize _lastBoundsSize;
    CGRect _lastLauncherFrame;
    // 启动钮拖动状态：移动满 10pt 才算拖动（与 LC 悬浮按钮的 tapSlop 一致），
    // 拖动前点按/长按菜单不受影响；位置以根视图比例存盘，旋转后仍成立。
    BOOL _launcherDragging;
    CGPoint _dragStartCenter;
    BOOL _hasCustomPosition;
    double _launcherFX;
    double _launcherFY;
}
- (LCDDesktopViewController *)desktop { return _desktop; }
- (BOOL)desktopVisible { return _desktopVisible; }
- (BOOL)desktopFullyHidden { return _desktop.view.hidden; }

// 启动钮显隐唯一入口：管理器按「App 页在前 && 非桌面模式 && 无客体覆盖」规则调用。
// 根控制器自身不再决定启动钮显隐（进桌面时立即隐藏是唯一例外，防动画帧间隙露出）。
- (void)setLauncherVisible:(BOOL)visible {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"root setLauncherVisible", ^{ [self setLauncherVisible:visible]; }); return; }
    _launcher.hidden = !visible;
    _launcher.alpha = visible ? 1 : 0;
}

- (BOOL)launchCoverVisible { return _launchCover && !_launchCover.hidden; }

// 启动遮罩：桌面点图标后立即盖满窗口——毛玻璃底（桌面在
// 后面若隐若现，不切到 LC 本体）、居中图标+名称；超过
// 0.5s 还没进客体（多半在签名）再亮转圈与「正在打开」。
// 客体窗口到前台后由管理器撤罩，桌面随之隐藏，客体
// 直接露面，全程没有 LC 本体闪现。上滑可取消（回桌面）。
- (void)showLaunchCoverForItem:(LCDAppItem *)item {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"root showLaunchCover", ^{ [self showLaunchCoverForItem:item]; }); return; }
    if (!_launchCover) {
        _launchCover = [[UIView alloc] initWithFrame:self.view.bounds];
        _launchCover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        UIVisualEffectView *blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
        blur.frame = _launchCover.bounds;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_launchCover addSubview:blur];
        _launchCoverIcon = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 88, 88)];
        _launchCoverIcon.contentMode = UIViewContentModeScaleAspectFill;
        _launchCoverIcon.layer.cornerRadius = 88 * 0.2237;
        _launchCoverIcon.layer.cornerCurve = kCACornerCurveContinuous;
        _launchCoverIcon.layer.masksToBounds = YES;
        [_launchCover addSubview:_launchCoverIcon];
        _launchCoverName = [[UILabel alloc] init];
        _launchCoverName.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        _launchCoverName.textColor = [UIColor labelColor];
        _launchCoverName.textAlignment = NSTextAlignmentCenter;
        [_launchCover addSubview:_launchCoverName];
        _launchCoverSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        _launchCoverSpinner.hidesWhenStopped = YES;
        [_launchCover addSubview:_launchCoverSpinner];
        _launchCoverStatus = [[UILabel alloc] init];
        _launchCoverStatus.font = [UIFont systemFontOfSize:13];
        _launchCoverStatus.textColor = [UIColor secondaryLabelColor];
        _launchCoverStatus.textAlignment = NSTextAlignmentCenter;
        _launchCoverStatus.text = @"正在打开…";
        _launchCoverStatus.hidden = YES;
        [_launchCover addSubview:_launchCoverStatus];
        UISwipeGestureRecognizer *cancel = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(launchCoverSwipedUp:)];
        cancel.direction = UISwipeGestureRecognizerDirectionUp;
        [_launchCover addGestureRecognizer:cancel];
        [self.view addSubview:_launchCover];
    }
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    _launchCoverIcon.image = (dark && item.iconDark) ? item.iconDark : item.iconLight;
    _launchCoverName.text = item.displayName ?: @"";
    [_launchCoverSpinner stopAnimating];
    _launchCoverStatus.hidden = YES;
    _launchCover.hidden = NO;
    _launchCover.alpha = 0;
    [self layoutLaunchCover];
    [UIView animateWithDuration:0.22 animations:^{ self->_launchCover.alpha = 1; }];
    // 0.5s 后客体还没到前台（签名中）：亮转圈与状态文案
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self->_launchCover && !self->_launchCover.hidden) {
            [self->_launchCoverSpinner startAnimating];
            self->_launchCoverStatus.hidden = NO;
            [self layoutLaunchCover];
        }
    });
    LCDLog(@"launch: cover shown for %@", item.displayName ?: item.relativeBundlePath ?: @"?");
}

- (void)layoutLaunchCover {
    if (!_launchCover) return;
    CGRect b = _launchCover.bounds;
    CGFloat cy = b.size.height * 0.42;
    _launchCoverIcon.frame = CGRectMake((b.size.width - 88) / 2, cy - 44, 88, 88);
    _launchCoverName.frame = CGRectMake(24, cy + 56, b.size.width - 48, 24);
    _launchCoverSpinner.frame = CGRectMake((b.size.width - 20) / 2, cy + 92, 20, 20);
    _launchCoverStatus.frame = CGRectMake(24, cy + 118, b.size.width - 48, 20);
}

- (void)hideLaunchCover {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"root hideLaunchCover", ^{ [self hideLaunchCover]; }); return; }
    if (!_launchCover || _launchCover.hidden) return;
    [_launchCoverSpinner stopAnimating];
    [UIView animateWithDuration:0.18 animations:^{ self->_launchCover.alpha = 0; } completion:^(BOOL f) {
        self->_launchCover.hidden = YES;
    }];
}

- (void)launchCoverSwipedUp:(UISwipeGestureRecognizer *)gesture {
    LCDLog(@"launch: cover cancelled by swipe up");
    [self.manager cancelLaunchCover];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    _desktop = [[LCDDesktopViewController alloc] init];
    _desktop.manager = self.manager;
    [self addChildViewController:_desktop];
    _desktop.view.frame = self.view.bounds;
    _desktop.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _desktop.view.hidden = YES;
    [self.view addSubview:_desktop.view];
    [_desktop didMoveToParentViewController:self];

    _launcher = [[LCDLauncherButton alloc] initWithFrame:CGRectMake(0, 0, LCDLauncherSize, LCDLauncherSize)];
    _launcherGlass = ((LCDLauncherButton *)_launcher).glass;
    // 纯液态玻璃圆钮，不放任何图案（1.0.6 起）
    _launcher.accessibilityLabel = @"桌面模式";
    [_launcher addTarget:self action:@selector(launcherTapped) forControlEvents:UIControlEventTouchUpInside];
    // 拖动移位：cancelsTouchesInView=NO，移动满 10pt 前点按与长按菜单照常；
    // 跨过阈值后取消按钮 tracking，松手不误触发点按。
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(launcherPan:)];
    pan.maximumNumberOfTouches = 1;
    pan.cancelsTouchesInView = NO;
    [_launcher addGestureRecognizer:pan];
    LCDSettings *lcdSettings = [LCDSettings shared];
    _hasCustomPosition = lcdSettings.launcherCustomPosition;
    _launcherFX = lcdSettings.launcherCenterFX;
    _launcherFY = lcdSettings.launcherCenterFY;
    if (_hasCustomPosition) LCDLog(@"launcher: restored custom position fx=%.3f fy=%.3f", _launcherFX, _launcherFY);
    __weak typeof(self) weak = self;
    UIAction *settings = [UIAction actionWithTitle:@"软件设置" image:[UIImage systemImageNamed:@"gearshape"] identifier:nil handler:^(__kindof UIAction *a) {
        [weak.manager presentSettings];
    }];
    UIAction *update = [UIAction actionWithTitle:@"检查更新" image:[UIImage systemImageNamed:@"arrow.down.circle"] identifier:nil handler:^(__kindof UIAction *a) {
        [weak.manager presentUpdateFlow];
    }];
    _launcher.menu = [UIMenu menuWithTitle:@"" children:@[settings, update]];
    _launcher.showsMenuAsPrimaryAction = NO;
    // 初始隐藏：首帧可见性由管理器按规则判定后再显示（不确定即隐藏）
    _launcher.hidden = YES;
    _launcher.alpha = 0;
    [self.view addSubview:_launcher];
    _tabBarFrame = CGRectNull;
}

- (void)launcherTapped {
    // 进桌面唯一入口（点按）：落点必须在按钮命中区（48pt + 6pt 扩展）内，
    // 否则一律忽略并记日志——任何误触路径都进不了桌面。
    LCDLauncherButton *btn = (LCDLauncherButton *)_launcher;
    CGRect hitRect = CGRectInset(btn.bounds, -6, -6);
    CGPoint loc = btn.lastTouchLocation;
    if (!btn.hasLastTouchLocation || !CGRectContainsPoint(hitRect, loc)) {
        LCDLog(@"launcher: tap ignored (loc %@ frame %@ hasLoc=%d)", NSStringFromCGPoint(loc), NSStringFromCGRect(btn.frame), btn.hasLastTouchLocation);
        return;
    }
    LCDLog(@"desktop: enter via launcher tap at %@ frame %@", NSStringFromCGPoint(loc), NSStringFromCGRect(btn.frame));
    [self.manager showDesktop:@"launcher tap"];
}

// 启动钮中心钳制：完整留在安全区内；与标签栏重叠时上移贴到标签栏上方，不遮挡标签栏控件。
- (CGPoint)clampedLauncherCenter:(CGPoint)center {
    CGSize size = self.view.bounds.size;
    UIEdgeInsets safe = self.view.safeAreaInsets;
    CGFloat half = LCDLauncherSize / 2;
    CGFloat minX = safe.left + half, maxX = size.width - safe.right - half;
    CGFloat minY = safe.top + half, maxY = size.height - safe.bottom - half;
    center.x = MAX(minX, MIN(center.x, MAX(minX, maxX)));
    center.y = MAX(minY, MIN(center.y, MAX(minY, maxY)));
    if (!CGRectIsNull(_tabBarFrame) && _tabBarFrame.size.height > 0) {
        CGRect f = CGRectMake(center.x - half, center.y - half, LCDLauncherSize, LCDLauncherSize);
        if (CGRectIntersectsRect(f, _tabBarFrame)) {
            center.y = MAX(minY, _tabBarFrame.origin.y - half - 4);
        }
    }
    return center;
}

- (void)launcherPan:(UIPanGestureRecognizer *)pan {
    CGPoint t = [pan translationInView:self.view];
    switch (pan.state) {
        case UIGestureRecognizerStateBegan:
            _dragStartCenter = _launcher.center;
            _launcherDragging = NO;
            break;
        case UIGestureRecognizerStateChanged: {
            if (!_launcherDragging) {
                if (hypot(t.x, t.y) < 10) break; // 未满阈值：仍是点按/长按
                _launcherDragging = YES;
                [_launcher cancelTrackingWithEvent:nil];
                _launcher.highlighted = NO;
                LCDLog(@"launcher: drag began");
            }
            CGPoint center = [self clampedLauncherCenter:CGPointMake(_dragStartCenter.x + t.x, _dragStartCenter.y + t.y)];
            _launcher.center = center;
            CGSize size = self.view.bounds.size;
            if (size.width > 0 && size.height > 0) {
                _hasCustomPosition = YES;
                _launcherFX = center.x / size.width;
                _launcherFY = center.y / size.height;
            }
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed:
            if (_launcherDragging) {
                [[LCDSettings shared] saveLauncherCenterFractionX:_launcherFX y:_launcherFY];
                LCDLog(@"launcher: drag ended, position saved fx=%.3f fy=%.3f center %@", _launcherFX, _launcherFY, NSStringFromCGPoint(_launcher.center));
            }
            _launcherDragging = NO;
            break;
        default: break;
    }
}

- (void)repositionLauncherAboveTabBar:(CGRect)tabBarFrame {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"root repositionLauncherAboveTabBar", ^{ [self repositionLauncherAboveTabBar:tabBarFrame]; }); return; }
    _tabBarFrame = tabBarFrame;
    [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize size = self.view.bounds.size;
    CGFloat tabTop;
    BOOL tabBarKnown = !CGRectIsNull(_tabBarFrame) && _tabBarFrame.size.height > 0;
    if (tabBarKnown) {
        tabTop = _tabBarFrame.origin.y;
    } else {
        tabTop = size.height - self.view.safeAreaInsets.bottom - 49;
    }
    CGRect f;
    if (_hasCustomPosition) {
        // 自定义位置：按存盘比例还原（旋转/分屏后仍在同一相对位置），钳制后落位
        CGPoint center = [self clampedLauncherCenter:CGPointMake(_launcherFX * size.width, _launcherFY * size.height)];
        f = CGRectMake(center.x - LCDLauncherSize / 2, center.y - LCDLauncherSize / 2, LCDLauncherSize, LCDLauncherSize);
    } else {
        f = CGRectMake((size.width - LCDLauncherSize) / 2, tabTop - LCDLauncherSize - 10, LCDLauncherSize, LCDLauncherSize);
    }
    _launcher.frame = f;
    _desktop.view.frame = self.view.bounds;
    if (!CGRectEqualToRect(f, _lastLauncherFrame)) {
        _lastLauncherFrame = f;
        LCDLog(@"launcher: frame %@ (tabBarKnown=%d tabTop=%.1f bounds %@ custom=%d)", NSStringFromCGRect(f), tabBarKnown, tabTop, NSStringFromCGSize(size), _hasCustomPosition);
    }
    // 尺寸变化（旋转/分屏）时让管理器重测标签栏
    if (!CGSizeEqualToSize(size, _lastBoundsSize)) {
        _lastBoundsSize = size;
        [self.manager repositionLauncherSoon];
    }
}

- (void)setDesktopVisible:(BOOL)visible animated:(BOOL)animated {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"root setDesktopVisible", ^{ [self setDesktopVisible:visible animated:animated]; }); return; }
    if (_desktopVisible == visible) return;
    _desktopVisible = visible;
    if (visible) {
        // 桌面模式内启动钮必须隐藏：进桌面当帧立即隐藏，不依赖动画完成回调
        _launcher.hidden = YES;
        _launcher.alpha = 0;
        // 防卡死：桌面装配抛异常时立即回落到 LC 界面，绝不困住用户
        @try {
            [_desktop reloadData];
        } @catch (NSException *e) {
            LCDLog(@"root: desktop reload exception %@ %@, falling back to LC UI", e.name, e.reason);
            _desktopVisible = NO;
            _desktop.view.hidden = YES;
            // 启动钮是否回来由管理器按可见性规则决定（异常回落不无条件显示）
            [self.manager refreshVisibility];
            return;
        }
        _desktop.view.hidden = NO;
        _desktop.view.alpha = 0;
        _desktop.view.transform = CGAffineTransformMakeScale(0.96, 0.96);
        [UIView animateWithDuration:animated ? 0.28 : 0 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:0 animations:^{
            self->_desktop.view.alpha = 1;
            self->_desktop.view.transform = CGAffineTransformIdentity;
        } completion:^(BOOL f) {
            [self->_desktop desktopDidShow];
        }];
    } else {
        [_desktop desktopDidHide];
        // 退出动画期间启动钮保持隐藏；桌面完全隐藏后由管理器按规则决定是否显示
        _launcher.hidden = YES;
        _launcher.alpha = 0;
        [UIView animateWithDuration:animated ? 0.22 : 0 animations:^{
            self->_desktop.view.alpha = 0;
            self->_desktop.view.transform = CGAffineTransformMakeScale(0.96, 0.96);
        } completion:^(BOOL f) {
            self->_desktop.view.hidden = YES;
            self->_desktop.view.transform = CGAffineTransformIdentity;
            // 第二拍：桌面完全隐藏后再发一次 hidden，LC 的重读与
            // 重绘在 App 页真正露出来之后再落一次，不跟退出动画抢帧。
            LCDPostDesktopDarwin(NO);
            [self.manager refreshVisibility];
        }];
    }
    LCDLog(@"root: desktopVisible=%d", visible);
}

- (UIView *)launcherView { return _launcher; }
@end

// MARK: - 窗口（永不成为 key window；启动钮模式触摸穿透）

@interface LCDWindow : UIWindow
@end
@implementation LCDWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    LCDRootViewController *root = (LCDRootViewController *)self.rootViewController;
    if ([root isKindOfClass:[LCDRootViewController class]] && !root.desktopVisible && !root.presentedViewController) {
        // 启动钮模式：只有按钮区域吃触摸，其余穿透到 LC 界面
        UIView *launcher = root.launcherView;
        if (launcher && !launcher.hidden && launcher.alpha > 0.05) {
            // 显式矩形判定：按钮在窗口坐标系的 frame（convertRect toView:nil = 窗口坐标）
            // 外扩 6pt，点在其中才吃触摸；其余一律穿透，不依赖 pointInside 的隐式行为。
            CGRect hitRect = CGRectInset([launcher convertRect:launcher.bounds toView:nil], -6, -6);
            if (CGRectContainsPoint(hitRect, point)) return launcher;
        }
        return nil;
    }
    return [super hitTest:point withEvent:event];
}
@end

// MARK: - 管理器

// _viewDelegate（UIView 私有方法）：LC 自己的 frontmostVisibleWindow 靠它把
// hosting 子视图映射回 Decorated 窗口。nextResponder 走法会在首个 VC 处停下，
// 撞上 SwiftUI hosting VC 就漏检（1.0.10 最大化客体下按钮露出的根源之一），
// 故照 LC 用 _viewDelegate，取不到再退回全链走查（任一 responder 命中即算）。
static UIViewController *LCDViewDelegate(UIView *view) {
    if ([view respondsToSelector:@selector(_viewDelegate)]) {
        id vc = ((id (*)(id, SEL))objc_msgSend)(view, @selector(_viewDelegate));
        if ([vc isKindOfClass:[UIViewController class]]) return vc;
    }
    return nil;
}

// VC 树里是否存在真在前台的 AppSceneViewController（视图在窗口内且祖先链全可见）。
// 覆盖：主场景经典全屏呈现、原生窗口场景的客体场景 VC。
static BOOL LCDVCTreeHasVisibleAppSceneVC(UIViewController *vc, Class appSceneClass, int depth) {
    if (!vc || depth > 12) return NO;
    if ([vc isKindOfClass:appSceneClass]) {
        UIView *v = vc.view;
        if (v && v.window && !v.hidden && v.alpha > 0.05) {
            BOOL chainVisible = YES;
            for (UIView *a = v; a; a = a.superview) {
                if (a.hidden || a.alpha <= 0.05) { chainVisible = NO; break; }
            }
            if (chainVisible) return YES;
        }
    }
    for (UIViewController *child in vc.childViewControllers) {
        if (LCDVCTreeHasVisibleAppSceneVC(child, appSceneClass, depth + 1)) return YES;
    }
    if (vc.presentedViewController) {
        if (LCDVCTreeHasVisibleAppSceneVC(vc.presentedViewController, appSceneClass, depth + 1)) return YES;
    }
    return NO;
}

// MARK: - 更新后自动重启（重开 LC）
//
// 照 LC 本体 +[LCSharedUtils launchToGuestAppWithClassicMode:]
// （lc-restart-src/LiveContainer/LCSharedUtils.m:129-172，LC 每次切客体都走
// 这条，真机日常验证能拉起新进程）与旧 LCDesktop 0.10.x 的同名实现移植：
// ① 先写 selected=@"ui"（LCBootstrap 见 ui 即清掉并进 LC 界面，不进客体），
//    并写重启标记 LCDRelaunchPendingAt（新进程 start 时读到即证明已重开）；
// ② LSApplicationWorkspace 按 BID 打开自己（同一 _LSOpenConfiguration 发
//    两次，LC tries=2），完成回调里零延迟 PT_DENY_ATTACH+SIGKILL——旧版
//    教训：成功回调里先写日志再杀，真机只关不重开，成功路径不许有任何
//    延迟动作，诊断靠发请求前的分步日志+重启标记；
// ③ 主路报失败 → livecontainer:// 链接路（回调里同样自杀）；链接路也失败
//    → 发本地通知（点通知进 LC）再自杀；3 秒无回调 → 通知兜底后自杀。
static void LCDRelaunchKillSelf(void) {
    __asm__ __volatile__ (
                          "mov x0, #31\n"
                          "mov x16, #26\n"
                          "svc #0x80"
                          );
    raise(SIGKILL);
    _exit(0);
}

static void LCDRelaunchLC(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setObject:@"ui" forKey:@"selected"];
    [defaults removeObjectForKey:@"selectedContainer"];
    [defaults setObject:[NSDate date] forKey:@"LCDRelaunchPendingAt"];
    [defaults synchronize];

    NSString *mainBid = NSBundle.mainBundle.bundleIdentifier;
    NSString *lcBid = nil;
    if (class_getClassMethod(NSUserDefaults.class, @selector(lcMainBundle))) {
        NSBundle *b = ((NSBundle *(*)(id, SEL))objc_msgSend)(NSUserDefaults.class, @selector(lcMainBundle));
        lcBid = b.bundleIdentifier;
    }
    NSString *bid = lcBid.length ? lcBid : mainBid;
    LCDLog(@"update: relaunch step=begin bid=%@ lcBid=%@ mainBid=%@",
           bid ?: @"-", lcBid ?: @"-", mainBid ?: @"-");

    __block BOOL killed = NO;
    __block BOOL fallbackTried = NO;
    void (^killNow)(NSString *) = ^(NSString *why) {
        if (killed) return;
        killed = YES;
        LCDLog(@"update: relaunch step=kill why=%@", why);
        LCDRelaunchKillSelf();
    };
    void (^notifyThenKill)(NSString *) = ^(NSString *why) {
        if (killed) return;
        LCDLog(@"update: relaunch step=notify why=%@", why);
        UNMutableNotificationContent *content = [UNMutableNotificationContent new];
        content.title = @"LCDesktop 已更新";
        content.body = @"点此打开 LiveContainer";
        UNNotificationRequest *req = [UNNotificationRequest requestWithIdentifier:@"LCDRelaunch"
                                                                          content:content
                                                                          trigger:nil];
        [[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:req
                                                               withCompletionHandler:^(NSError *error) {
            LCDLog(@"update: relaunch step=notify-scheduled error=%@", error.localizedDescription ?: @"-");
            dispatch_async(dispatch_get_main_queue(), ^{ killNow(@"notify"); });
        }];
    };
    void (^urlRoute)(void) = ^{
        if (fallbackTried) return;
        fallbackTried = YES;
        NSString *scheme = nil;
        if (class_getClassMethod(NSUserDefaults.class, @selector(lcAppUrlScheme))) {
            scheme = ((NSString *(*)(id, SEL))objc_msgSend)(NSUserDefaults.class, @selector(lcAppUrlScheme));
        }
        if (!scheme.length) scheme = @"livecontainer";
        NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"%@://", scheme]];
        LCDLog(@"update: relaunch step=url-route url=%@", url.absoluteString ?: @"-");
        [UIApplication.sharedApplication openURL:url options:@{}
            completionHandler:^(BOOL success) {
                LCDLog(@"update: relaunch step=url-completion success=%d", success);
                if (success) killNow(@"url-completion");
                else notifyThenKill(@"url-failed");
            }];
    };

    Class wsClass = (Class)objc_lookUpClass("LSApplicationWorkspace");
    id workspace = (wsClass && [wsClass respondsToSelector:@selector(defaultWorkspace)])
        ? [wsClass performSelector:@selector(defaultWorkspace)] : nil;
    Class cfgClass = (Class)objc_lookUpClass("_LSOpenConfiguration");
    id configuration = cfgClass ? [[cfgClass alloc] init] : nil;
    SEL openSel = @selector(openApplicationWithBundleIdentifier:configuration:completionHandler:);
    LCDLog(@"update: relaunch step=workspace ws=%d cfg=%d responds=%d",
           workspace != nil, configuration != nil,
           (workspace && [workspace respondsToSelector:openSel]) ? 1 : 0);
    if (workspace && configuration && bid.length && [workspace respondsToSelector:openSel]) {
        // LC 本体 tries=2：同一 configuration 发两次打开请求。
        for (int i = 0; i < 2; i++) {
            ((void (*)(id, SEL, NSString *, id, id))objc_msgSend)(
                workspace, openSel, bid, configuration,
                ^(BOOL success, NSError *error) {
                    if (success) {
                        // 与 LC 本体一致：成功回调里立刻 PT_DENY_ATTACH+SIGKILL，不写日志。
                        if (!killed) { killed = YES; LCDRelaunchKillSelf(); }
                    } else {
                        LCDLog(@"update: relaunch step=completion-failed error=%@",
                               error.localizedDescription ?: @"-");
                        urlRoute();
                    }
                });
        }
        LCDLog(@"update: relaunch step=opens-issued count=2");
    } else {
        LCDLog(@"update: relaunch step=primary-unavailable");
        urlRoute();
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (!killed) {
            LCDLog(@"update: relaunch step=timeout");
            notifyThenKill(@"timeout");
        }
    });
}

@implementation LCDManager {
    LCDWindow *_window;
    LCDRootViewController *_root;
    __weak UIWindow *_lcMainWindow;
    BOOL _attached;
    BOOL _guestActive;        // 非 LC 主窗口成为 key（原生窗口客体信号）
    BOOL _lastCovering;       // 上次判定的客体覆盖状态（变化时记日志）
    NSString *_lastCoveringSignal; // 上次覆盖判定的决定信号（变化时记日志）
    CFAbsoluteTime _lastTickAt; // 上次 tick 时刻（间隔异常时记日志）
    NSString *_lastVisibilityVerdict; // 上次启动钮显隐结论（变化时记日志）
    __weak UITabBar *_tabBar; // 缓存的 LC 标签栏（判 App 标签页选中用）
    BOOL _lastAppTab;         // 上次判定的 App 标签页状态（变化时记日志）
    BOOL _tabCheckLogged;     // 标签页判定失败只记一次日志
    BOOL _hostingCheckLogged; // 宿主接口缺失只记一次日志
    BOOL _visibilityExceptionLogged; // 可见性判定异常只记一次日志，避免轮询刷屏
    NSTimer *_visibilityTimer;
    BOOL _restoreDesktop;
    __weak UIWindow *_floatWindowWatched; // 已挂点按监听的 LC 悬浮窗（场景重建后换窗需重挂）
    LCDTapWatchRecognizer *_floatTapWatcher;
    NSInteger _lastVisibleGuestCount; // 上次 tick 的可见客体窗口数（最小化全部的兜底判定用；-1 未知）
    BOOL _didDefaultDesktop;
    BOOL _updateDialogPending;      // 手动检查：结果出来必弹窗（新版/已是最新/失败）
    BOOL _autoUpdateDialogPending;  // 自动检查：只有发现新版本才弹窗
    BOOL _bodyFrontmost;            // LC 本体主界面当前是否在前台（启动钮可见条件 + 无 LCD 模态；自动检查的边沿触发用）
    BOOL _bodyAutoCheckScheduled;   // 主界面自动检查已排期（合并 attach/前台/回 App 页的重复触发）
    NSString *_autoPromptedVersion; // 本次运行已自动提示过的版本（同版本只自动弹一次；手动检查不受此限）
    BOOL _updateDialogPresented;    // 更新弹窗已弹出（防手动+自动双弹）
    BOOL _restartDialogPresented; // 重启弹窗已弹出（防重复通知双弹）
    NSInteger _attachRetries;
    BOOL _launchCoverActive;        // 启动遮罩在场：桌面点图标到客体到前台之间盖住窗口，LC 本体不露面
    CFAbsoluteTime _launchCoverSince; // 遮罩亮起时刻（超时撤罩用）
    CFAbsoluteTime _launchCoverModalSince; // 遮罩期间 LC 模态持续出现的起始时刻（签名报错等需露面时撤罩）
}

+ (instancetype)shared {
    static LCDManager *m;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ m = [[LCDManager alloc] init]; });
    return m;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lastAppTab = NO; // 不确定即隐藏：首帧判定前不预设显示
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(sceneActivated:) name:UISceneDidActivateNotification object:nil];
        [nc addObserver:self selector:@selector(windowBecameKey:) name:UIWindowDidBecomeKeyNotification object:nil];
        [nc addObserver:self selector:@selector(orientationChanged) name:UIDeviceOrientationDidChangeNotification object:nil];
        [nc addObserver:self selector:@selector(updateStateChanged) name:@"LCDUpdateStateChanged" object:nil];
        [nc addObserver:self selector:@selector(updateInstalled:) name:@"LCDUpdateInstalled" object:nil];
    }
    return self;
}

- (void)start {
    LCDLog(@"LCDDesktop %@ loaded, own dylib: %@", LCDVersion, LCDOwnDylibPath() ?: @"?");
    NSDate *relaunchAt = [NSUserDefaults.standardUserDefaults objectForKey:@"LCDRelaunchPendingAt"];
    if ([relaunchAt isKindOfClass:[NSDate class]]) {
        LCDLog(@"update: relaunch confirmed (new process), marker age %.1fs", -relaunchAt.timeIntervalSinceNow);
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"LCDRelaunchPendingAt"];
        [NSUserDefaults.standardUserDefaults synchronize];
    }
    @try {
        LCDMigrateLegacyBackupIfNeeded(); // 旧备份搬出模块文件夹（只跑一次，见备份存放一节）
    } @catch (NSException *e) {
        LCDLog(@"start: backup migration exception %@ %@, continuing attach", e.name, e.reason);
    }
    [self tryAttach];
}

- (UIWindowScene *)mainScene {
    LCDAssertMain(@"manager mainScene");
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
            return (UIWindowScene *)scene;
        }
    }
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) return (UIWindowScene *)scene;
    }
    return nil;
}

- (UIWindow *)findLCMainWindowInScene:(UIWindowScene *)scene {
    // LC 主窗口：场景里 level 为 normal、非 LCD、带根控制器的窗口；优先 key 的那个
    UIWindow *fallback = nil;
    for (UIWindow *w in scene.windows) {
        if ([w isKindOfClass:[LCDWindow class]]) continue;
        if (w.windowLevel != UIWindowLevelNormal) continue;
        if (!w.rootViewController) continue;
        if (w.isKeyWindow) return w;
        if (!fallback) fallback = w;
    }
    return fallback;
}

- (void)tryAttach {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager tryAttach", ^{ [self tryAttach]; }); return; }
    if (_attached) { [self refreshVisibility]; return; }
    UIWindowScene *scene = [self mainScene];
    UIWindow *lcMain = scene ? [self findLCMainWindowInScene:scene] : nil;
    if (!scene || !lcMain) {
        if (_attachRetries < 40) {
            _attachRetries++;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self tryAttach];
            });
        } else {
            LCDLog(@"attach: gave up after retries (scene=%@ lcMain=%@)", scene, lcMain);
        }
        return;
    }
    _lcMainWindow = lcMain;
    @try {
        _window = [[LCDWindow alloc] initWithWindowScene:scene];
        _window.windowLevel = UIWindowLevelNormal + 1;
        _window.backgroundColor = [UIColor clearColor];
        _root = [[LCDRootViewController alloc] init];
        _root.manager = self;
        _window.rootViewController = _root;
        _window.hidden = NO;
        _attached = YES;
        LCDLog(@"attach: LCD window up (lcMain=%p)", lcMain);
        // 多任务窗口在 LC 主窗口内开关/最小化，不触发 key 窗口通知：轻量轮询兜底，
        // 判定只看窗口层级事实（子视图数个位数），开销可忽略。
        // 定时器挂 common 模式：只挂默认模式时，LC 滚动追踪期间
        // tick 会被饿死（1.0.23 真机日志：退出后 2.7 秒无 tick，
        // 启动钮判定与壁纸重读一起被拖住）。
        if (!_visibilityTimer) {
            _visibilityTimer = [[NSTimer alloc] initWithFireDate:[NSDate dateWithTimeIntervalSinceNow:0.25]
                                                        interval:0.25 target:self
                                                        selector:@selector(visibilityTick)
                                                        userInfo:nil repeats:YES];
            _visibilityTimer.tolerance = 0.1;
            [[NSRunLoop mainRunLoop] addTimer:_visibilityTimer forMode:NSRunLoopCommonModes];
        }
        [self repositionLauncher];
        // SwiftUI 标签栏可能在 attach 后才建好，补两次延迟重测
        for (NSNumber *delay in @[@0.5, @1.5, @3.0]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self repositionLauncher];
            });
        }
        [self refreshVisibility];
        // attach 后主界面自动检查一次（延迟到标签/窗口稳定；若默认进桌面，届时不在本体前台会跳过，
        // 退出桌面回本体时由前台边沿再触发）。
        [self scheduleBodyAutoCheck:@"attach" delay:0.8];
        if ([LCDSettings shared].defaultDesktop && !_didDefaultDesktop) {
            _didDefaultDesktop = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self showDesktop:@"default desktop setting"];
            });
        }
    } @catch (NSException *e) {
        LCDLog(@"attach: exception %@ %@, LCD stays detached", e.name, e.reason);
        [_visibilityTimer invalidate];
        _visibilityTimer = nil;
        _window.hidden = YES;
        _window.rootViewController = nil;
        _window = nil;
        _root = nil;
        _attached = NO;
    }
}

// 收集全部 UITabBar，只认「祖先链全可见、在屏内、有高度」的，取最宽的一个（避开隐藏/离屏的假标签栏）。
- (void)collectTabBarsInView:(UIView *)view into:(NSMutableArray<UIView *> *)out {
    if ([view isKindOfClass:[UITabBar class]]) [out addObject:view];
    for (UIView *sub in view.subviews) [self collectTabBarsInView:sub into:out];
}

- (BOOL)viewChainVisible:(UIView *)view {
    for (UIView *v = view; v; v = v.superview) {
        if (v.hidden || v.alpha < 0.05) return NO;
    }
    return YES;
}

- (UIView *)findTabBar {
    LCDAssertMain(@"manager findTabBar");
    if (!_lcMainWindow) return nil;
    NSMutableArray<UIView *> *candidates = [NSMutableArray array];
    [self collectTabBarsInView:_lcMainWindow into:candidates];
    UIView *best = nil;
    CGFloat bestWidth = 0;
    CGRect screen = _lcMainWindow.bounds;
    for (UIView *tb in candidates) {
        if (![self viewChainVisible:tb]) continue;
        CGRect f = [tb convertRect:tb.bounds toView:nil];
        if (f.size.height < 20 || f.size.width < 100) continue;
        if (!CGRectIntersectsRect(f, screen)) continue;
        if (f.size.width > bestWidth) { bestWidth = f.size.width; best = tb; }
    }
    return best; // 不在此记日志：tick 路径会频繁调用，位置日志由 repositionLauncher 记
}

- (void)repositionLauncher {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager repositionLauncher", ^{ [self repositionLauncher]; }); return; }
    if (!_attached || !_lcMainWindow) return;
    UIView *tabBar = [self findTabBar];
    if (tabBar) {
        // toView:nil = 其窗口坐标；LCD 窗口与 LC 主窗口同场景全屏，坐标系一致
        CGRect f = [tabBar convertRect:tabBar.bounds toView:nil];
        [_root repositionLauncherAboveTabBar:f];
        LCDLog(@"launcher: tabBar frame %@ (lcWin %@ lcdWin %@)", NSStringFromCGRect(f),
               NSStringFromCGRect(_lcMainWindow.frame), NSStringFromCGRect(_window.frame));
    } else {
        [_root repositionLauncherAboveTabBar:CGRectNull];
        LCDLog(@"launcher: tabBar not found, using fallback");
    }
}

- (void)repositionLauncherSoon {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self repositionLauncher];
    });
}

- (void)orientationChanged {
    LCDRunOnMain(@"manager orientationChanged", ^{
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self repositionLauncher];
        });
    });
}

- (void)sceneActivated:(NSNotification *)note {
    LCDRunOnMain(@"manager sceneActivated", ^{
        [self tryAttach];
        [self repositionLauncher];
        [self refreshVisibility];
        // LC 回到前台：本体主界面在前台时自动检查一次（客体场景激活时前台判定不成立，会跳过）。
        [self scheduleBodyAutoCheck:@"foreground" delay:0.5];
    });
}

// LC 悬浮按钮窗：LC 本体自己的窗口，不是客体。它被系统提升为
// key 时（1.0.23 真机：退出桌面点悬浮钮的瞬间）不能按「客体接管」
// 处理，否则启动钮被误判隐藏、LCD 窗口整窗收起。
static BOOL LCDIsLCFloatWindow(UIWindow *w) {
    return w && [NSStringFromClass([w class]) containsString:@"FloatingHomeButtonWindow"];
}

- (void)windowBecameKey:(NSNotification *)note {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager windowBecameKey", ^{ [self windowBecameKey:note]; }); return; }
    UIWindow *w = note.object;
    if (![w isKindOfClass:[UIWindow class]] || [w isKindOfClass:[LCDWindow class]]) return;
    if (LCDIsLCFloatWindow(w)) {
        // LC 悬浮窗成为 key 不是客体接管：清掉可能的客体标记后
        // 按主窗口在场处理（主窗口可见即视为在场）。
        _guestActive = NO;
        [self refreshVisibility];
        return;
    }
    if (w == _lcMainWindow) {
        // 只有真客体窗口接管过 key（_guestActive 为真）才允许恢复桌面：
        // 弹窗/表单关闭引起的 key 回落不算客体返回，残留的恢复标记不能借此把桌面弹出来
        // （1.0.8「在本体随便点也进桌面」的根源：多任务客体不换 key，标记残留后被弹窗 key 变化触发）。
        BOOL wasGuestActive = _guestActive;
        _guestActive = NO;
        [self refreshVisibility];
        if (_restoreDesktop && wasGuestActive) {
            _restoreDesktop = NO;
            [self showDesktop:@"guest window returned key"];
        } else if (_restoreDesktop) {
            LCDLog(@"visibility: main window key without guest takeover, restore flag kept for covering transition");
        }
    } else if (w.windowLevel < UIWindowLevelAlert) {
        // 非 LC 主窗口成为 key：客体窗口接管（多任务或单任务），LCD 让开
        _guestActive = YES;
        [self refreshVisibility];
        LCDLog(@"visibility: guest window key (%@), LCD hidden", NSStringFromClass(w.class));
    }
}

// LC 主窗口引用失效时在 LCD 自己场景内重找（场景重连/窗口重建后弱引用会悬空）。
- (void)refreshLCMainWindowIfNeeded {
    UIWindowScene *scene = _window.windowScene;
    if (!scene) return;
    if (_lcMainWindow && _lcMainWindow.windowScene == scene) return;
    UIWindow *found = [self findLCMainWindowInScene:scene];
    if (found && found != _lcMainWindow) {
        _lcMainWindow = found;
        _tabBar = nil;
        LCDLog(@"visibility: LC main window refreshed %p", found);
    }
}

// 缓存标签栏的祖先链是否可见（无缓存时不凭此隐藏，其余信号兜底）。
- (BOOL)tabBarChainVisible {
    UITabBar *tb = _tabBar;
    if (!tb || tb.window != _lcMainWindow) return YES;
    return [self viewChainVisible:tb];
}

// LC 主窗口是否有模态在前（sheet/alert 在场时 App 页不是最前 UI，启动钮隐藏）。
- (BOOL)lcModalPresented {
    LCDAssertMain(@"manager lcModalPresented");
    UIViewController *vc = _lcMainWindow.rootViewController;
    while (vc.presentedViewController) {
        UIViewController *p = vc.presentedViewController;
        if (p.view.window == _lcMainWindow && !p.isBeingDismissed) return YES;
        vc = p;
    }
    return NO;
}

// LC 呈现链是否正忙（转场中/正在呈现或消失）：自动更新弹窗此时弹出会与 LC 自己的弹窗打架，
// 先延时重试一次，仍忙则等下一次本体前台触发。
- (BOOL)lcPresentationBusy {
    LCDAssertMain(@"manager lcPresentationBusy");
    UIViewController *vc = _lcMainWindow.rootViewController;
    while (vc) {
        if (vc.isBeingPresented || vc.isBeingDismissed || vc.transitionCoordinator) return YES;
        vc = vc.presentedViewController;
    }
    return NO;
}

// 客体是否正覆盖 LC 界面（多信号并行，任一命中即覆盖；不确定时偏向覆盖=隐藏）：
// 1. key 窗口：非 LC 主窗口成为 key（通知标记 + 每 tick 现场复核，防通知漏发）；
// 2. LC 地面真值 frontmostVisibleWindow（虚拟窗口浮动/最大化）；
// 3. hosting 子视图扫描（照 LC 语义：!hidden 即在场，_viewDelegate 映射；
//    不以 hosting.window 为门——LC 自己的判定也不设此门）；
// 4. 主场景 VC 树里的可见 AppSceneViewController（经典全屏呈现）；
// 5. 原生窗口独立场景（场景 key / nativeWindowViewController / AppSceneVC）；
// 6. MultitaskManager.isMultitasking 为真但前台判定不确定
//    （主窗口非 key / 前台接口不可用 / 标签 UI 不可见）→ 按覆盖处理。
// 最小化客体：frontmost=nil、主窗口 key、标签可见 → 不覆盖，按钮回来。
- (BOOL)guestWindowCoveringSignal:(NSString **)signalOut {
    LCDAssertMain(@"manager guestWindowCovering");
    NSString *signal = nil;
    BOOL covering = NO;

    // 1) key 窗口信号
    if (_guestActive) { covering = YES; signal = @"keyWindow"; }
    if (!covering && _lcMainWindow.windowScene) {
        for (UIWindow *w in _lcMainWindow.windowScene.windows) {
            if (w == _lcMainWindow || [w isKindOfClass:[LCDWindow class]]) continue;
            if (LCDIsLCFloatWindow(w)) continue; // LC 本体悬浮窗不是客体
            if (w.isKeyWindow && w.windowLevel < UIWindowLevelAlert) {
                covering = YES; signal = @"keyWindowScan"; break;
            }
        }
    }

    // 2) LC 地面真值：frontmostVisibleWindow
    Class decoratedClass = NSClassFromString(@"DecoratedAppSceneViewController");
    BOOL frontmostKnown = NO;
    if (!covering && decoratedClass && [decoratedClass respondsToSelector:@selector(frontmostVisibleWindow)]) {
        frontmostKnown = YES;
        id frontmost = ((id (*)(id, SEL))objc_msgSend)(decoratedClass, @selector(frontmostVisibleWindow));
        if (frontmost) { covering = YES; signal = @"frontmostVisibleWindow"; }
    }

    // 3) hosting 子视图扫描（LC 语义：只看 hidden，不看 alpha/hosting.window）
    BOOL hostingKnown = NO;
    if (!covering) {
        Class dockClass = NSClassFromString(@"MultitaskDockManager");
        id dock = (dockClass && [dockClass respondsToSelector:@selector(shared)])
            ? ((id (*)(id, SEL))objc_msgSend)(dockClass, @selector(shared)) : nil;
        UIView *hosting = (dock && [dock respondsToSelector:@selector(windowHostingView)])
            ? ((id (*)(id, SEL))objc_msgSend)(dock, @selector(windowHostingView)) : nil;
        if ([hosting isKindOfClass:[UIView class]]) {
            hostingKnown = YES;
            if (!hosting.hidden) {
                for (UIView *view in hosting.subviews.reverseObjectEnumerator) {
                    if (view.hidden) continue;
                    UIViewController *vc = LCDViewDelegate(view);
                    if (!vc && decoratedClass) {
                        UIResponder *r = view.nextResponder;
                        while (r) {
                            if ([r isKindOfClass:decoratedClass]) { vc = (UIViewController *)r; break; }
                            r = r.nextResponder;
                        }
                    }
                    if (!decoratedClass || [vc isKindOfClass:decoratedClass]) {
                        covering = YES; signal = @"hostingScan"; break;
                    }
                }
            }
        } else if (!_hostingCheckLogged) {
            _hostingCheckLogged = YES;
            LCDLog(@"visibility: MultitaskDockManager/windowHostingView not reachable");
        }
    }

    // 4) 主场景 VC 树里的可见 AppSceneViewController（经典全屏/单任务呈现）
    Class appSceneClass = NSClassFromString(@"AppSceneViewController");
    if (!covering && appSceneClass && _lcMainWindow.rootViewController &&
        LCDVCTreeHasVisibleAppSceneVC(_lcMainWindow.rootViewController, appSceneClass, 0)) {
        covering = YES; signal = @"mainSceneAppSceneVC";
    }

    // 5) 原生窗口：客体在独立场景
    if (!covering) {
        UIWindowScene *mainScene = _window.windowScene ?: _lcMainWindow.windowScene;
        for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
            if (![s isKindOfClass:[UIWindowScene class]] || s == mainScene) continue;
            UIWindowScene *ws = (UIWindowScene *)s;
            if (ws.activationState != UISceneActivationStateForegroundActive &&
                ws.activationState != UISceneActivationStateForegroundInactive) continue;
            id sbm = ws.statusBarManager;
            if (sbm && [sbm respondsToSelector:@selector(nativeWindowViewController)] &&
                ((id (*)(id, SEL))objc_msgSend)(sbm, @selector(nativeWindowViewController))) {
                covering = YES; signal = @"nativeWindowVC"; break;
            }
            for (UIWindow *w in ws.windows) {
                if ([w isKindOfClass:[LCDWindow class]] || w.windowLevel >= UIWindowLevelAlert) continue;
                if (w.isKeyWindow) { covering = YES; signal = @"nativeSceneKey"; break; }
                if (appSceneClass && w.rootViewController &&
                    LCDVCTreeHasVisibleAppSceneVC(w.rootViewController, appSceneClass, 0)) {
                    covering = YES; signal = @"nativeSceneAppSceneVC"; break;
                }
            }
            if (covering) break;
        }
    }

    // 6) 有客体在跑但前台不确定 → 偏向隐藏（最小化的确定情形除外）
    if (!covering) {
        Class mmClass = NSClassFromString(@"MultitaskManager");
        BOOL multitasking = NO;
        if (mmClass && [mmClass respondsToSelector:@selector(isMultitasking)]) {
            multitasking = ((BOOL (*)(id, SEL))objc_msgSend)(mmClass, @selector(isMultitasking));
        }
        if (multitasking) {
            if (!_lcMainWindow.isKeyWindow) {
                covering = YES; signal = @"multitaskingMainNotKey";
            } else if (!frontmostKnown && !hostingKnown) {
                covering = YES; signal = @"multitaskingUndetermined";
            } else if (![self tabBarChainVisible]) {
                covering = YES; signal = @"multitaskingTabHidden";
            }
        }
    }

    if (signalOut) *signalOut = signal;
    return covering;
}

- (BOOL)guestWindowCovering {
    return [self guestWindowCoveringSignal:nil];
}

// LC 悬浮按钮点按成立：桌面让路回 LC 本体（LC 的 goHome 同时最小化全部客体并回 App 页）。
// 桌面正显示时直接退出；客体覆盖中（桌面已隐藏、恢复标记待消费）时清标记防覆盖结束后弹回桌面。
- (void)lcFloatHomeTapped {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager lcFloatHomeTapped", ^{ [self lcFloatHomeTapped]; }); return; }
    if (!_root.desktopVisible && !_restoreDesktop) return; // 不在桌面流程里，LC 自己回本体即可
    LCDLog(@"desktop: exit via LC floating home button (desktopVisible=%d restore=%d)", _root.desktopVisible, _restoreDesktop);
    [self exitDesktop];
}

// 给 LC 悬浮窗挂点按监听（只观察不拦截）。LC 悬浮窗层级 1000 高于本模块窗口（Normal+1），
// 点按本就能到达 LC 按钮；本监听只负责在点按成立时让桌面退出。场景重建换窗时重挂。
- (void)ensureFloatButtonWatcher {
    UIWindowScene *scene = _window.windowScene ?: _lcMainWindow.windowScene;
    if (!scene) return;
    UIWindow *floatWindow = nil;
    for (UIWindow *w in scene.windows) {
        if ([w isKindOfClass:[LCDWindow class]]) continue;
        if ([NSStringFromClass([w class]) containsString:@"FloatingHomeButtonWindow"]) { floatWindow = w; break; }
    }
    if (!floatWindow || floatWindow == _floatWindowWatched) return;
    if (_floatTapWatcher) {
        [_floatWindowWatched removeGestureRecognizer:_floatTapWatcher];
        _floatTapWatcher = nil;
    }
    _floatWindowWatched = floatWindow;
    _floatTapWatcher = [[LCDTapWatchRecognizer alloc] initWithTarget:nil action:nil];
    _floatTapWatcher.delegate = self;
    __weak typeof(self) weak = self;
    _floatTapWatcher.onTap = ^{ [weak lcFloatHomeTapped]; };
    [floatWindow addGestureRecognizer:_floatTapWatcher];
    LCDLog(@"floatwatch: watcher installed on LC floating window (level %.0f, LCD window level %.0f)",
           floatWindow.windowLevel, _window.windowLevel);
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES; // 与 LC 按钮自己的手势同时识别，绝不挡 LC 的点按/拖动/长按
}

// 可见客体窗口数（hosting 扫描口径，与覆盖判定同源；接口不可达返回 -1）。
// 用途：覆盖结束时区分「最小化全部」（goHome 的签名：多个窗口同一 tick 全隐藏）
// 与单个窗口关闭/黄灯最小化（应回桌面）。
- (NSInteger)visibleGuestWindowCount {
    Class dockClass = NSClassFromString(@"MultitaskDockManager");
    id dock = (dockClass && [dockClass respondsToSelector:@selector(shared)])
        ? ((id (*)(id, SEL))objc_msgSend)(dockClass, @selector(shared)) : nil;
    UIView *hosting = (dock && [dock respondsToSelector:@selector(windowHostingView)])
        ? ((id (*)(id, SEL))objc_msgSend)(dock, @selector(windowHostingView)) : nil;
    if (![hosting isKindOfClass:[UIView class]] || hosting.hidden) return hosting ? 0 : -1;
    Class decoratedClass = NSClassFromString(@"DecoratedAppSceneViewController");
    NSInteger count = 0;
    for (UIView *view in hosting.subviews) {
        if (view.hidden) continue;
        UIViewController *vc = LCDViewDelegate(view);
        if (!vc && decoratedClass) {
            UIResponder *r = view.nextResponder;
            while (r) {
                if ([r isKindOfClass:decoratedClass]) { vc = (UIViewController *)r; break; }
                r = r.nextResponder;
            }
        }
        if (!decoratedClass || [vc isKindOfClass:decoratedClass]) count++;
    }
    return count;
}

- (void)visibilityTick {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager visibilityTick", ^{ [self visibilityTick]; }); return; }
    if (!_attached) return;
    // tick 计时：间隔或耗时异常时记一行，退出桌面后的主线程
    // 拥堵能直接从日志里读出来（正常 tick 间隔 ≤0.3s）。
    CFAbsoluteTime tickStart = CFAbsoluteTimeGetCurrent();
    if (_lastTickAt > 0 && tickStart - _lastTickAt > 0.6) {
        LCDLog(@"tick: gap %.2fs (main thread starved)", tickStart - _lastTickAt);
    }
    _lastTickAt = tickStart;
    @try {
    [self refreshLCMainWindowIfNeeded];
    [self ensureFloatButtonWatcher];
    NSString *signal = nil;
    BOOL covering = [self guestWindowCoveringSignal:&signal];
    BOOL wasCovering = _lastCovering;
    NSInteger guestCountBefore = _lastVisibleGuestCount;
    _lastVisibleGuestCount = covering ? [self visibleGuestWindowCount] : 0;
    NSString *signalName = signal ?: @"none";
    if (covering != wasCovering || ![signalName isEqualToString:_lastCoveringSignal ?: @"none"]) {
        _lastCovering = covering;
        _lastCoveringSignal = signalName;
        LCDLog(@"visibility: guest covering=%d signal=%@ keySignal=%d guests=%ld", covering, signalName, _guestActive, (long)_lastVisibleGuestCount);
    }
    // 多任务客体不换 key 窗口：覆盖结束（关闭/最小化）即客体返回，
    // 在此消费恢复标记回桌面，标记不残留到后续无关的 key 变化。
    // 例外：多个客体窗口同一 tick 全部消失 = LC 悬浮按钮 goHome 的最小化全部签名
    // （点按监听是主判定，此为兜底，如辅助功能触发 goHome）→ 让路回 LC 本体，不回桌面。
    if (wasCovering && !covering && _restoreDesktop && !_root.desktopVisible) {
        if (guestCountBefore >= 2) {
            _restoreDesktop = NO;
            LCDLog(@"desktop: exit via minimize-all signature (guests %ld -> 0), LC home wins", (long)guestCountBefore);
            [self refreshVisibilityWithCovering:covering signal:signal];
        } else {
            _restoreDesktop = NO;
            [self showDesktop:@"guest covering ended"];
        }
    }
    [self refreshVisibilityWithCovering:covering signal:signal];
    } @catch (NSException *e) {
        if (!_visibilityExceptionLogged) {
            _visibilityExceptionLogged = YES;
            LCDLog(@"visibility: tick exception %@ %@, hiding LCD window", e.name, e.reason);
        }
        _window.hidden = YES;
        [_root setLauncherVisible:NO];
    }
    CFAbsoluteTime tickDur = CFAbsoluteTimeGetCurrent() - tickStart;
    if (tickDur > 0.05) {
        LCDLog(@"tick: slow %.1fms", tickDur * 1000);
    }
}

// 当前是否停在 LC 的 App 标签页。LC 是 SwiftUI TabView（LCTabView：源/App/模块/设置，
// multiLCStatus==2 时只剩 App/设置），选中状态不读 Swift @Published（纪律），
// 改看底层 UITabBar.selectedItem 的下标：4 项时 App=1，2 项时 App=0。
// 判不出（找不到标签栏/项数异常/无选中项）时按「不在 App 页」处理（不确定即隐藏），记一次日志。
- (BOOL)isAppTabSelected {
    LCDAssertMain(@"manager isAppTabSelected");
    UITabBar *tb = _tabBar;
    if (!tb || tb.window != _lcMainWindow) {
        tb = (UITabBar *)[self findTabBar];
        _tabBar = tb;
    }
    NSArray<UITabBarItem *> *items = tb.items;
    NSUInteger idx = tb.selectedItem ? [items indexOfObject:tb.selectedItem] : NSNotFound;
    BOOL known = tb && (items.count == 4 || items.count == 2) && idx != NSNotFound;
    if (!known) {
        if (!_tabCheckLogged) {
            _tabCheckLogged = YES;
            LCDLog(@"visibility: tab state undetermined (tabBar=%@ items=%lu selected=%lu), falling back to hide", tb ? @"found" : @"nil", (unsigned long)items.count, (unsigned long)idx);
        }
        return NO;
    }
    _tabCheckLogged = NO;
    NSUInteger appsIndex = items.count == 4 ? 1 : 0;
    return idx == appsIndex;
}

// 启动钮可见性规则（Jonny 规格，唯一权威）：
//   启动钮可见 ⇔ LC App 页是最前 UI && 不在桌面模式 && 无客体在前台覆盖。
// LCD 窗口可见 ⇔ 桌面模式（桌面 UI 在窗口里）|| 启动钮可见条件成立。
// 不确定（标签判不出/主窗口非 key/客体前台不确定）一律隐藏。
- (void)refreshVisibility {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager refreshVisibility", ^{ [self refreshVisibility]; }); return; }
    if (!_attached) return;
    NSString *signal = nil;
    BOOL covering = [self guestWindowCoveringSignal:&signal];
    [self refreshVisibilityWithCovering:covering signal:signal];
}

// 覆盖判定由调用方算好传入：tick 每轮只扫一次客体覆盖，
// 不再 tick 与 refreshVisibility 各扫一遍。
- (void)refreshVisibilityWithCovering:(BOOL)covering signal:(NSString *)signal {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager refreshVisibilityWithCovering", ^{ [self refreshVisibilityWithCovering:covering signal:signal]; }); return; }
    if (!_attached) return;
    @try {
    [self refreshLCMainWindowIfNeeded];
    BOOL desktop = _root.desktopVisible;
    BOOL desktopGone = _root.desktopFullyHidden;
    BOOL appTab = [self isAppTabSelected];
    if (appTab != _lastAppTab) {
        _lastAppTab = appTab;
        LCDLog(@"visibility: appTab=%d", appTab);
    }
    BOOL modal = [self lcModalPresented];
    // LC 悬浮窗成为 key 时主窗口仍在场：悬浮窗是 LC 本体的窗，
    // 它拿 key 不等于客体接管，主窗口可见即按在场处理。
    BOOL floatKey = NO;
    if (_lcMainWindow && !_lcMainWindow.isKeyWindow) {
        for (UIWindow *w in _lcMainWindow.windowScene.windows) {
            if (LCDIsLCFloatWindow(w) && w.isKeyWindow) { floatKey = YES; break; }
        }
    }
    BOOL mainKey = _lcMainWindow && !_lcMainWindow.hidden && (_lcMainWindow.isKeyWindow || floatKey);
    // 启动遮罩收尾判定：客体覆盖成立即撤罩露客体；
    // LC 模态持续在场（签名报错等需用户看见）或超时
    // 则撤罩回本体。遮罩期间桌面状态保持可见，窗口
    // 由 desktop 分支保持在场，LC 本体不露面。
    if (_launchCoverActive) {
        if (covering) {
            [self finishLaunchCoverGuestArrived:YES reason:signal ?: @"guestCovering"];
            return;
        }
        CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
        if (modal) {
            if (_launchCoverModalSince == 0) _launchCoverModalSince = now;
            if (now - _launchCoverModalSince > 1.5) {
                [self finishLaunchCoverGuestArrived:NO reason:@"lc modal during launch"];
                return;
            }
        } else {
            _launchCoverModalSince = 0;
        }
        if (now - _launchCoverSince > 25) {
            [self finishLaunchCoverGuestArrived:NO reason:@"launch timeout"];
            return;
        }
    }
    // 客体已到前台而桌面还亮着（遮罩被取消后客体才
    // 启动完，或桌面期间客体被唤回）：桌面让位隐藏，
    // 窗口随覆盖判定收起，客体露面；关闭后按恢复
    // 标记回桌面。
    if (covering && desktop) {
        LCDLog(@"launch: guest covering while desktop visible, desktop yields");
        [_root setDesktopVisible:NO animated:NO];
        desktop = NO;
        desktopGone = _root.desktopFullyHidden;
    }
    BOOL launcherShow = !desktop && desktopGone && appTab && !covering && !modal && mainKey;
    BOOL windowShow = desktop || launcherShow;
    NSString *verdict = launcherShow ? @"show"
        : desktop ? @"desktopMode"
        : covering ? (signal ?: @"guestCovering")
        : modal ? @"lcModal"
        : !appTab ? @"notAppTab"
        : !mainKey ? @"mainNotKey"
        : @"hidden";
    if (![verdict isEqualToString:_lastVisibilityVerdict ?: @""]) {
        _lastVisibilityVerdict = verdict;
        LCDLog(@"visibility: launcher=%d window=%d verdict=%@ covering=%d signal=%@ appTab=%d modal=%d desktop=%d mainKey=%d",
               launcherShow, windowShow, verdict, covering, signal ?: @"none", appTab, modal, desktop, mainKey);
    }
    BOOL wasHidden = _window.hidden;
    _window.hidden = !windowShow;
    [_root setLauncherVisible:launcherShow];
    // LC 本体主界面在前台 = 启动钮可见条件成立且 LCD 自己没有模态在场。
    // 由假转真（回 App 页/退出桌面/客体返回/弹窗关闭）时排一次自动检查；
    // 检查本身还会复核前台状态，弹窗另有同版本只弹一次的守卫。
    BOOL bodyFrontmost = launcherShow && !_root.presentedViewController && !_updateDialogPresented && !_restartDialogPresented;
    BOOL wasBodyFrontmost = _bodyFrontmost;
    _bodyFrontmost = bodyFrontmost;
    if (bodyFrontmost && !wasBodyFrontmost) {
        LCDLog(@"update: LC body frontmost, scheduling auto-check");
        [self scheduleBodyAutoCheck:@"bodyFrontmost" delay:0.35];
    }
    // 只在窗口由隐转显时重测标签栏（轮询每 0.25s 调用本方法，避免重复遍历与日志刷屏）
    if (windowShow && wasHidden) [self repositionLauncher];
    } @catch (NSException *e) {
        if (!_visibilityExceptionLogged) {
            _visibilityExceptionLogged = YES;
            LCDLog(@"visibility: exception %@ %@, hiding LCD window", e.name, e.reason);
        }
        _window.hidden = YES;
        [_root setLauncherVisible:NO];
    }
}

- (void)showDesktop:(NSString *)reason {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager showDesktop", ^{ [self showDesktop:reason]; }); return; }
    if (!_attached) return;
    LCDLog(@"desktop: showDesktop reason=%@", reason ?: @"?");
    @try {
        [_root setDesktopVisible:YES animated:YES];
    } @catch (NSException *e) {
        LCDLog(@"manager: showDesktop exception %@ %@, staying on LC UI", e.name, e.reason);
        [self refreshVisibility];
        return;
    }
    [self refreshVisibility]; // 桌面模式：窗口在场、启动钮隐藏（规则统一判定）
    // 看门狗：进桌面后桌面视图若不在窗口层级里正常显示，自动退回 LC 界面
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (self->_root.desktopVisible) {
            UIView *dv = self->_root.desktop.view;
            BOOL ok = dv.window != nil && !dv.hidden && dv.alpha > 0.5 && dv.bounds.size.width > 10;
            if (!ok) {
                LCDLog(@"manager: watchdog desktop not rendering (window=%p hidden=%d alpha=%.2f), falling back", dv.window, dv.hidden, dv.alpha);
                [self exitDesktop];
            }
        }
    });
}
- (void)exitDesktop {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager exitDesktop", ^{ [self exitDesktop]; }); return; }
    _restoreDesktop = NO; // 用户手动回 LC 界面：清掉恢复标记，之后不再自动弹桌面
    if (_launchCoverActive) {
        _launchCoverActive = NO;
        _launchCoverModalSince = 0;
        [_root hideLaunchCover];
        LCDLog(@"launch: cover dropped by exitDesktop");
    }
    [_root setDesktopVisible:NO animated:YES];
    [self refreshVisibility]; // 退出动画期间启动钮保持隐藏，桌面完全隐藏后完成回调再刷新
}

- (UIViewController *)topPresenter {
    LCDAssertMain(@"manager topPresenter");
    // 走到呈现链顶层（设置页 nav、照片选择器等模态都在链上），从顶层弹才不会被吞；
    // 无模态时桌面可见则从桌面弹（与旧行为一致），否则从根弹。
    UIViewController *top = _root;
    while (top.presentedViewController) top = top.presentedViewController;
    if (top == _root && _root.desktopVisible) return _root.desktop;
    return top;
}

- (void)presentSettings {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager presentSettings", ^{ [self presentSettings]; }); return; }
    LCDSettingsViewController *settings = [[LCDSettingsViewController alloc] init];
    settings.manager = self;
    settings.desktop = _root.desktop;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [[self topPresenter] presentViewController:nav animated:YES completion:nil];
}

- (void)presentUpdateFlow {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager presentUpdateFlow", ^{ [self presentUpdateFlow]; }); return; }
    LCDUpdater *u = [LCDUpdater shared];
    if (u.state == LCDUpdateDownloading) {
        [self showAlertTitle:@"正在下载更新" message:u.statusText];
        return;
    }
    if (u.state == LCDUpdateReadyToInstall) {
        [self showUpdateDialog];
        return;
    }
    // 手动检查：挂起弹窗标记，结果一出来直接弹（新版弹更新窗，已是最新/失败弹结果窗），
    // 不再只在面板写一行字等用户再点一次。正在检查时只挂标记，等本次结果。
    _updateDialogPending = YES;
    if (u.state != LCDUpdateChecking) [u checkForUpdate];
}

- (void)autoCheckForUpdateOnSettingsOpen {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager autoCheck", ^{ [self autoCheckForUpdateOnSettingsOpen]; }); return; }
    if (![LCDSettings shared].autoCheckUpdate) return;
    LCDUpdater *u = [LCDUpdater shared];
    if (u.state == LCDUpdateDownloading) return;
    if (u.state == LCDUpdateReadyToInstall) {
        [self presentAutoUpdateDialogAttempt:0];
        return;
    }
    // 自动检查：只在发现新版本时弹窗（同版本本次运行只自动弹一次）；
    // 已是最新或检查失败只更新面板状态，不打扰。
    _autoUpdateDialogPending = YES;
    if (u.state != LCDUpdateChecking) [u checkForUpdate];
}

// 主界面自动检查排期：attach/前台/回 App 页多个触发在短时间内合并成一次。
- (void)scheduleBodyAutoCheck:(NSString *)reason delay:(NSTimeInterval)delay {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager scheduleBodyAutoCheck", ^{ [self scheduleBodyAutoCheck:reason delay:delay]; }); return; }
    if (_bodyAutoCheckScheduled) return;
    _bodyAutoCheckScheduled = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self->_bodyAutoCheckScheduled = NO;
        [self maybeAutoCheckForUpdateOnBodyFrontmost:reason];
    });
}

- (void)maybeAutoCheckForUpdateOnBodyFrontmost:(NSString *)reason {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager bodyAutoCheck", ^{ [self maybeAutoCheckForUpdateOnBodyFrontmost:reason]; }); return; }
    if (![LCDSettings shared].autoCheckUpdate) {
        LCDLog(@"update: body auto-check skipped (autoCheckUpdate=off) reason=%@", reason ?: @"?");
        return;
    }
    if (!_attached) return;
    // 只在 LC 本体主界面真在前台时查：桌面模式/客体覆盖/非 App 页/LC 模态/LCD 设置在场都不查，
    // 等下一次前台边沿再触发。
    if (!_bodyFrontmost || _window.hidden || _root.presentedViewController) {
        LCDLog(@"update: body auto-check skipped notFrontmost reason=%@ body=%d hidden=%d presented=%@",
               reason ?: @"?", _bodyFrontmost, _window.hidden,
               _root.presentedViewController ? NSStringFromClass([_root.presentedViewController class]) : @"none");
        return;
    }
    LCDUpdater *u = [LCDUpdater shared];
    if (u.state == LCDUpdateDownloading) return;
    if (u.state == LCDUpdateReadyToInstall) {
        [self presentAutoUpdateDialogAttempt:0];
        return;
    }
    _autoUpdateDialogPending = YES;
    LCDLog(@"update: body auto-check started reason=%@", reason ?: @"?");
    if (u.state != LCDUpdateChecking) [u checkForUpdate];
}

// 自动弹窗：同版本本次运行只弹一次（手动检查不走此守卫）。
// LC 正在呈现自己的弹窗/转场，或 LCD 呈现者正忙时，先延时重试一次；
// 重试仍不行就不标记已提示，等下一次本体前台/打开设置再弹。
- (void)presentAutoUpdateDialogAttempt:(NSInteger)attempt {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager presentAutoUpdateDialog", ^{ [self presentAutoUpdateDialogAttempt:attempt]; }); return; }
    if (![LCDSettings shared].autoCheckUpdate) return;
    LCDUpdater *u = [LCDUpdater shared];
    NSString *version = u.remoteVersion;
    if (!version.length || LCDCompareVersions(version, LCDVersion) != NSOrderedDescending) return;
    if ([_autoPromptedVersion isEqualToString:version]) {
        LCDLog(@"update: auto prompt skipped for %@ (already prompted this session)", version);
        return;
    }
    if (_updateDialogPresented || _restartDialogPresented) {
        LCDLog(@"update: auto prompt skipped for %@ (dialog already presented)", version);
        return;
    }
    UIViewController *presenter = [self topPresenter];
    BOOL presenterBusy = !presenter || presenter.isBeingPresented || presenter.isBeingDismissed ||
                         presenter.transitionCoordinator != nil || !presenter.view.window;
    BOOL lcdModalChain = _root.presentedViewController != nil;
    BOOL canPresent = NO;
    if (lcdModalChain) {
        // LCD 设置等模态在场：从呈现链顶层弹（与设置打开自动检查的既有行为一致），
        // 但顶层本身是弹窗或正忙时不硬弹。
        canPresent = !presenterBusy && ![presenter isKindOfClass:[UIAlertController class]];
    } else {
        // 本体主界面：要求本体真在前台且 LC 没有自己的弹窗/转场在打架。
        canPresent = _bodyFrontmost && !_window.hidden && !presenterBusy &&
                     ![self lcModalPresented] && ![self lcPresentationBusy];
    }
    if (!canPresent) {
        if (attempt == 0) {
            LCDLog(@"update: auto prompt deferred for %@ (body=%d hidden=%d lcdModal=%d presenterBusy=%d lcBusy=%d), retrying",
                   version, _bodyFrontmost, _window.hidden, lcdModalChain, presenterBusy,
                   [self lcModalPresented] || [self lcPresentationBusy]);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self presentAutoUpdateDialogAttempt:1];
            });
        } else {
            LCDLog(@"update: auto prompt deferred for %@ after retry, waiting for next frontmost trigger", version);
        }
        return;
    }
    [self showUpdateDialog];
}

- (void)updateStateChanged {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager updateStateChanged", ^{ [self updateStateChanged]; }); return; }
    if (!_updateDialogPending && !_autoUpdateDialogPending) return;
    LCDUpdater *u = [LCDUpdater shared];
    if (u.state == LCDUpdateReadyToInstall) {
        BOOL manual = _updateDialogPending;
        _updateDialogPending = NO;
        _autoUpdateDialogPending = NO;
        // 手动检查照常直接弹窗；纯自动检查走同版本只弹一次 + 防打架延时重试。
        if (manual) [self showUpdateDialog];
        else [self presentAutoUpdateDialogAttempt:0];
    } else if (u.state == LCDUpdateIdle) {
        BOOL manual = _updateDialogPending;
        _updateDialogPending = NO;
        _autoUpdateDialogPending = NO;
        if (manual) {
            [self showAlertTitle:@"已是最新版本"
                         message:[NSString stringWithFormat:@"LCDesktop %@ 已是最新。", LCDVersion]];
        }
    } else if (u.state == LCDUpdateFailed) {
        BOOL manual = _updateDialogPending;
        _updateDialogPending = NO;
        _autoUpdateDialogPending = NO;
        if (manual) {
            [self showAlertTitle:@"检查更新失败" message:@"暂时连不上更新服务器，请检查网络后重试。"];
        }
    }
}

- (void)showUpdateDialog {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager showUpdateDialog", ^{ [self showUpdateDialog]; }); return; }
    if (_updateDialogPresented) {
        LCDLog(@"update: update dialog already presented, skip duplicate");
        return;
    }
    LCDUpdater *u = [LCDUpdater shared];
    if (!u.remoteVersion.length) return;
    // 与 LCHome 一致的弹窗：标题「发现新版本」，正文先报可用版本与当前版本，再带更新说明
    NSString *msg = [NSString stringWithFormat:@"LCDesktop %@ 可用（当前 %@）。", u.remoteVersion, LCDVersion];
    if (u.remoteNotes.length) msg = [msg stringByAppendingFormat:@"\n\n%@", u.remoteNotes];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"发现新版本"
                                                                 message:msg
                                                          preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"稍后" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
        self->_updateDialogPresented = NO;
        LCDLog(@"update: update dialog deferred by user");
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即更新" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        self->_updateDialogPresented = NO;
        [[LCDUpdater shared] downloadAndInstall];
    }]];
    _updateDialogPresented = YES;
    // 本次运行已提示过此版本：自动检查不再重复弹（手动检查仍可再次打开）。
    _autoPromptedVersion = [u.remoteVersion copy];
    [[self topPresenter] presentViewController:a animated:YES completion:^{
        LCDLog(@"update: update dialog presented for %@", u.remoteVersion);
    }];
}

- (void)updateInstalled:(NSNotification *)note {
    // 唯一 presenter：无论设置页开没开，都从呈现链顶层弹（旧逻辑在设置页打开时直接 return，
    // 签名期间设置页被关/正在消失时就没人弹了）。
    BOOL didSign = [note.userInfo[@"signed"] boolValue];
    NSString *version = note.userInfo[@"version"] ?: [LCDUpdater shared].remoteVersion;
    NSString *verb = note.userInfo[@"verb"] ?: @"更新";
    LCDRunOnMain(@"manager updateInstalled", ^{ [self presentRestartDialogSigned:didSign version:version verb:verb attempt:0]; });
}

- (void)presentRestartDialogSigned:(BOOL)didSign version:(NSString *)version verb:(NSString *)verb attempt:(NSInteger)attempt {
    // 1.0.6 闪退点：后台 present 被 UIKit 抛 "Call must be made on main thread"。入口守卫兜底。
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager presentRestartDialog", ^{ [self presentRestartDialogSigned:didSign version:version verb:verb attempt:attempt]; }); return; }
    if (_restartDialogPresented) {
        LCDLog(@"update: restart dialog already presented, skip duplicate");
        return;
    }
    UIViewController *presenter = [self topPresenter];
    BOOL busy = presenter.isBeingDismissed || presenter.transitionCoordinator != nil || !presenter.view.window;
    if (busy && attempt == 0) {
        // 顶层正在消失/转场中（如签名期间刚关设置页）时直接弹会被 UIKit 吞掉，延时重试一次
        LCDLog(@"update: restart dialog present deferred (presenter %@ busy), retrying", NSStringFromClass([presenter class]));
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self presentRestartDialogSigned:didSign version:version verb:verb attempt:1];
        });
        return;
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"%@完成", verb]
                                                                 message:[NSString stringWithFormat:@"已%@到 %@%@。重启 LiveContainer 后生效。",
                                                                          verb, version,
                                                                          didSign ? @"并完成签名" : @"（重启时自动签名）"]
                                                          preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"稍后重启" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act) {
        self->_restartDialogPresented = NO;
        LCDLog(@"update: restart later");
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即重启" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        self->_restartDialogPresented = NO;
        LCDLog(@"update: restart now (relaunch)");
        LCDRelaunchLC();
    }]];
    _restartDialogPresented = YES;
    NSString *via = NSStringFromClass([presenter class]);
    [presenter presentViewController:a animated:YES completion:^{
        LCDLog(@"update: restart dialog presented via %@ (attempt %ld)", via, (long)attempt);
    }];
    LCDLog(@"update: restart dialog presenting via %@ (attempt %ld)", via, (long)attempt);
}

- (void)showAlertTitle:(NSString *)title message:(NSString *)message {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager showAlert", ^{ [self showAlertTitle:title message:message]; }); return; }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [[self topPresenter] presentViewController:a animated:YES completion:nil];
}

- (void)launchApp:(LCDAppItem *)item {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager launchApp", ^{ [self launchApp:item]; }); return; }
    if (!item.relativeBundlePath.length) return;
    _restoreDesktop = _root.desktopVisible;
    // 启动遮罩：桌面不先退场，遮罩盖满窗口直到客体窗口
    // 真正到前台——签名/启动期间 LC 本体界面不露面，
    // 消除「点图标→闪一下本体→进客体」的断层。桌面状态
    // 保持可见，窗口因此保持在场；客体覆盖一成立就撤罩
    // 并隐藏桌面，客体直接露面。
    _launchCoverActive = YES;
    _launchCoverSince = CFAbsoluteTimeGetCurrent();
    _launchCoverModalSince = 0;
    [_root showLaunchCoverForItem:item];
    [self refreshVisibility];
    NSString *encoded = [item.relativeBundlePath stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSString *urlStr = [NSString stringWithFormat:@"livecontainer://livecontainer-launch?bundle-name=%@", encoded];
    LCDLog(@"launch: %@", urlStr);
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:urlStr] options:@{} completionHandler:^(BOOL ok) {
        LCDLog(@"launch: openURL ok=%d", ok);
        if (!ok) {
            LCDRunOnMain(@"manager launchCover openURL failed", ^{ [self finishLaunchCoverGuestArrived:NO reason:@"openURL failed"]; });
        }
    }];
    // 客体窗口稍后才出现，补几次即时判定（轮询之外再压一层）
    for (NSNumber *delay in @[@0.3, @0.8, @1.5]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self visibilityTick];
        });
    }
}

// 撤罩收尾。客体到了：撤罩+隐藏桌面，窗口随覆盖判定
// 收起，客体直接露面，恢复标记留给客体关闭时回桌面。
// 客体没到（超时/报错弹窗/打开失败）：撤罩并退回 LC
// 本体让用户看到结果，恢复标记清掉，不再自动弹桌面。
- (void)finishLaunchCoverGuestArrived:(BOOL)arrived reason:(NSString *)reason {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager finishLaunchCover", ^{ [self finishLaunchCoverGuestArrived:arrived reason:reason]; }); return; }
    if (!_launchCoverActive) return;
    _launchCoverActive = NO;
    _launchCoverModalSince = 0;
    LCDLog(@"launch: cover finished arrived=%d reason=%@ after %.2fs", arrived, reason ?: @"?", CFAbsoluteTimeGetCurrent() - _launchCoverSince);
    [_root hideLaunchCover];
    if (arrived) {
        [_root setDesktopVisible:NO animated:NO];
    } else {
        _restoreDesktop = NO;
        [_root setDesktopVisible:NO animated:YES];
    }
    [self refreshVisibility];
}

- (void)cancelLaunchCover {
    if (![NSThread isMainThread]) { LCDRunOnMain(@"manager cancelLaunchCover", ^{ [self cancelLaunchCover]; }); return; }
    if (!_launchCoverActive) return;
    _launchCoverActive = NO;
    _launchCoverModalSince = 0;
    LCDLog(@"launch: cover cancelled, back to desktop");
    [_root hideLaunchCover];
    // 桌面保持可见（遮罩期间从未退场）；客体若已在后台
    // 启动，覆盖判定成立时窗口照常收起，关闭后按恢复
    // 标记回桌面。
    [self refreshVisibility];
}
@end

// MARK: - 入口

__attribute__((constructor))
static void LCDDesktopInit(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[LCDManager shared] start];
    });
}

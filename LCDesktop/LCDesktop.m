// LCDesktop 1.0.1 — LiveContainer 桌面模式模块（2026-12-17 从零重建）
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
//   - 签名校验：LC 主程序导出的 checkCodeSignature（dlsym 取，取不到则只靠 SHA-256）。
// 纪律：不 KVC 读 Swift @Published；客体运行状态只看窗口 key 状态（系统事实）；
// 宿主状态不明时不动作（fail closed）；窗口永不成为 key window。

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#import <AVFoundation/AVFoundation.h>
#import <PhotosUI/PhotosUI.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <objc/message.h>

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

static NSString *const LCDVersion = @"1.0.1";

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

// MARK: - 设置（自有 plist，与 LC 本体设置隔离）

@interface LCDSettings : NSObject
@property (nonatomic) BOOL defaultDesktop;   // 默认进入桌面模式
@property (nonatomic) NSInteger dockMaterial; // 0 磨砂玻璃（默认） 1 液态玻璃
+ (instancetype)shared;
- (void)save;
@end

@implementation LCDSettings
+ (instancetype)shared {
    static LCDSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        s = [[LCDSettings alloc] init];
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[LCDHomePath() stringByAppendingPathComponent:@"settings.plist"]];
        s.defaultDesktop = [d[@"defaultDesktop"] boolValue];
        s.dockMaterial = [d[@"dockMaterial"] integerValue];
    });
    return s;
}
- (void)save {
    NSDictionary *d = @{@"defaultDesktop": @(self.defaultDesktop), @"dockMaterial": @(self.dockMaterial)};
    [d writeToFile:[LCDHomePath() stringByAppendingPathComponent:@"settings.plist"] atomically:YES];
}
@end

// MARK: - 布局持久化（顺序数组，Dock = 前 N 个）

static NSString *LCDLayoutPath(void) { return [LCDHomePath() stringByAppendingPathComponent:@"layout.json"]; }

static NSArray<NSString *> *LCDLoadLayout(void) {
    NSData *data = [NSData dataWithContentsOfFile:LCDLayoutPath()];
    if (!data) return @[];
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSArray class]]) {
        NSMutableArray *out = [NSMutableArray array];
        for (id v in obj) if ([v isKindOfClass:[NSString class]]) [out addObject:v];
        return out;
    }
    return @[];
}

static void LCDSaveLayout(NSArray<NSString *> *order) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:order options:0 error:nil];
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
    if (!infoClass) {
        LCDLog(@"scan: LCAppInfo class not found, desktop stays empty");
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
            NSString *rel = [info relativeBundlePath];
            if (!rel.length) rel = name;
            if ([seen containsObject:rel]) continue;
            [seen addObject:rel];
            if ([info isHidden]) continue; // 尊重 LC 的隐藏客体，不上桌面
            LCDAppItem *item = [[LCDAppItem alloc] init];
            item.relativeBundlePath = rel;
            item.bundlePath = [info bundlePath] ?: path;
            item.displayName = [info displayName] ?: name.stringByDeletingPathExtension;
            item.bundleIdentifier = [info bundleIdentifier] ?: @"";
            item.installationDate = [info installationDate];
            item.iconLight = [info iconIsDarkIcon:NO];
            item.iconDark = [info iconIsDarkIcon:YES];
            NSMutableArray<NSString *> *containers = [NSMutableArray array];
            for (NSDictionary *c in [info containerInfo] ?: @[]) {
                NSString *folder = c[@"folderName"];
                if (folder.length) [containers addObject:folder];
            }
            item.containerFolderNames = containers;
            item.dataUUID = [info dataUUID] ?: containers.firstObject;
            [items addObject:item];
        }
    }
    // 按持久化顺序排，新客体按安装时间接在后面
    NSArray<NSString *> *saved = LCDLoadLayout();
    NSMutableDictionary<NSString *, LCDAppItem *> *byRel = [NSMutableDictionary dictionary];
    for (LCDAppItem *it in items) byRel[it.relativeBundlePath] = it;
    NSMutableArray<LCDAppItem *> *ordered = [NSMutableArray array];
    for (NSString *rel in saved) {
        LCDAppItem *it = byRel[rel];
        if (it) { [ordered addObject:it]; [byRel removeObjectForKey:rel]; }
    }
    NSArray<LCDAppItem *> *rest = [byRel.allValues sortedArrayUsingComparator:^NSComparisonResult(LCDAppItem *a, LCDAppItem *b) {
        NSDate *da = a.installationDate ?: [NSDate distantPast];
        NSDate *db = b.installationDate ?: [NSDate distantPast];
        NSComparisonResult r = [da compare:db];
        return r != NSOrderedSame ? r : [a.displayName localizedStandardCompare:b.displayName];
    }];
    [ordered addObjectsFromArray:rest];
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
static BOOL LCDWallpaperDimsInDark(void) {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:@"LCWallpaperDimmed"];
    return v ? [v boolValue] : YES;
}

// LCD 选图 → 写 LC 的壁纸文件（≤3000px JPEG 0.9、删视频、mediaType=image，与 LCWallpaperFile.make/save 一致）。
// LC 本体界面在下次 LC 启动时读到新壁纸（LCWallpaperStore 只在 init 时 load），桌面立即生效。
static BOOL LCDWriteWallpaperImage(UIImage *image) {
    if (!image) return NO;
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
    NSData *jpeg = UIImageJPEGRepresentation(out, 0.9);
    if (!jpeg) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:LCDWallpaperDir() withIntermediateDirectories:YES attributes:nil error:nil];
    if (![jpeg writeToFile:LCDWallpaperImagePath() options:NSDataWritingAtomic error:nil]) return NO;
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        [fm removeItemAtPath:[LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]] error:nil];
    }
    [[NSUserDefaults standardUserDefaults] setObject:@"image" forKey:@"LCWallpaperMediaType"];
    LCDLog(@"wallpaper: wrote image (%lu bytes)", (unsigned long)jpeg.length);
    return YES;
}

static void LCDClearWallpaper(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:LCDWallpaperImagePath() error:nil];
    for (NSString *ext in @[@"mp4", @"mov", @"m4v"]) {
        [fm removeItemAtPath:[LCDWallpaperDir() stringByAppendingPathComponent:[NSString stringWithFormat:@"Wallpaper.%@", ext]] error:nil];
    }
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"LCWallpaperMediaType"];
    LCDLog(@"wallpaper: cleared to default");
}

// MARK: - 仿液态玻璃（iOS 27 配方：强扩散 + 深色内描边 + 顶部亮高光）

typedef NS_ENUM(NSInteger, LCDGlassKind) {
    LCDGlassUltraClear = 0, // 启动钮：超清
    LCDGlassFrost = 1,      // 磨砂玻璃（Dock 默认）
    LCDGlassLiquid = 2,     // 液态玻璃（Dock 可选，更清、镜面高光更强）
};

@interface LCDGlassView : UIView
@property (nonatomic) LCDGlassKind kind;
@property (nonatomic) CGFloat cornerRadius;
- (instancetype)initWithKind:(LCDGlassKind)kind cornerRadius:(CGFloat)radius;
@end

@implementation LCDGlassView {
    UIVisualEffectView *_blur;
    UIView *_tint;
    CAGradientLayer *_highlight;
    CAShapeLayer *_innerEdge;
    CAShapeLayer *_outerLine;
}
- (instancetype)initWithKind:(LCDGlassKind)kind cornerRadius:(CGFloat)radius {
    if ((self = [super initWithFrame:CGRectZero])) {
        _kind = kind;
        _cornerRadius = radius;
        self.userInteractionEnabled = NO;
        _blur = [[UIVisualEffectView alloc] initWithEffect:nil];
        _tint = [[UIView alloc] init];
        _highlight = [CAGradientLayer layer];
        _innerEdge = [CAShapeLayer layer];
        _innerEdge.fillColor = nil;
        _outerLine = [CAShapeLayer layer];
        _outerLine.fillColor = nil;
        [self addSubview:_blur];
        [self addSubview:_tint];
        [self.layer addSublayer:_highlight];
        [self.layer addSublayer:_innerEdge];
        [self.layer addSublayer:_outerLine];
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.masksToBounds = YES;
        [self applyStyle];
    }
    return self;
}
- (void)applyStyle {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    UIBlurEffectStyle style;
    CGFloat tintAlpha, edgeAlpha, hiAlpha, lineAlpha;
    switch (_kind) {
        case LCDGlassUltraClear:
            style = UIBlurEffectStyleSystemUltraThinMaterial;
            tintAlpha = dark ? 0.06 : 0.10; edgeAlpha = 0.20; hiAlpha = 0.38; lineAlpha = 0.30; break;
        case LCDGlassLiquid:
            style = UIBlurEffectStyleSystemUltraThinMaterial;
            tintAlpha = dark ? 0.08 : 0.14; edgeAlpha = 0.26; hiAlpha = 0.50; lineAlpha = 0.36; break;
        case LCDGlassFrost:
        default:
            style = UIBlurEffectStyleSystemThinMaterial;
            tintAlpha = dark ? 0.14 : 0.28; edgeAlpha = 0.16; hiAlpha = 0.30; lineAlpha = 0.24; break;
    }
    _blur.effect = [UIBlurEffect effectWithStyle:style];
    _tint.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:tintAlpha];
    _highlight.colors = @[(id)[[UIColor whiteColor] colorWithAlphaComponent:hiAlpha].CGColor,
                          (id)[[UIColor whiteColor] colorWithAlphaComponent:0].CGColor];
    _highlight.locations = @[@0.0, @0.45];
    _innerEdge.strokeColor = [[UIColor blackColor] colorWithAlphaComponent:edgeAlpha].CGColor;
    _innerEdge.lineWidth = 1.2;
    _outerLine.strokeColor = [[UIColor whiteColor] colorWithAlphaComponent:lineAlpha].CGColor;
    _outerLine.lineWidth = 0.6;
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
    _blur.frame = self.bounds;
    _tint.frame = self.bounds;
    _highlight.frame = self.bounds;
    CGFloat r = _cornerRadius;
    CGRect inner = CGRectInset(self.bounds, 0.8, 0.8);
    _innerEdge.path = [UIBezierPath bezierPathWithRoundedRect:inner cornerRadius:MAX(0, r - 0.8)].CGPath;
    CGRect outer = CGRectInset(self.bounds, 0.3, 0.3);
    _outerLine.path = [UIBezierPath bezierPathWithRoundedRect:outer cornerRadius:MAX(0, r - 0.3)].CGPath;
}
@end

// MARK: - 图标视图（ZC 管线参数：圆角 0.26 连续、rim 白 0.035 两描边、标签 12pt medium、按压变暗、无阴影）

static const CGFloat LCDIconCornerFraction = 0.26;

@interface LCDIconView : UIView
@property (nonatomic, strong) LCDAppItem *item;
@property (nonatomic) BOOL showsLabel;
@property (nonatomic) BOOL editing;
@property (nonatomic, copy) void (^onBadgeTap)(LCDIconView *);
- (void)setIconSize:(CGFloat)size;
- (void)refreshIcon;
- (void)setPressed:(BOOL)pressed;
- (void)startJiggle;
- (void)stopJiggle;
@end

@implementation LCDIconView {
    UIImageView *_imageView;
    UIView *_pressOverlay;
    CAShapeLayer *_rim1;
    CAShapeLayer *_rim2;
    UILabel *_label;
    UIButton *_badge;
    CGFloat _iconSize;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _iconSize = 68;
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
- (void)setItem:(LCDAppItem *)item {
    _item = item;
    _label.text = item.displayName;
    [self refreshIcon];
    [self setNeedsLayout];
}
- (void)setShowsLabel:(BOOL)v { _showsLabel = v; _label.hidden = !v; [self setNeedsLayout]; }
- (void)setIconSize:(CGFloat)size { _iconSize = size; [self setNeedsLayout]; }
- (void)refreshIcon {
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    UIImage *img = dark ? (_item.iconDark ?: _item.iconLight) : (_item.iconLight ?: _item.iconDark);
    if (!img) img = [self placeholderIcon];
    _imageView.image = img;
}
- (UIImage *)placeholderIcon {
    CGFloat s = 180;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), YES, 1);
    [[UIColor systemGray3Color] setFill];
    UIRectFill(CGRectMake(0, 0, s, s));
    NSString *letter = _item.displayName.length ? [_item.displayName substringToIndex:1] : @"?";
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
    _badge.hidden = !editing;
    if (editing) [self startJiggle]; else [self stopJiggle];
}
- (void)startJiggle {
    if ([self.layer animationForKey:@"jiggle"]) return;
    CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    a.fromValue = @(-0.021);
    a.toValue = @(0.021);
    a.duration = 0.12;
    a.autoreverses = YES;
    a.repeatCount = HUGE_VALF;
    a.beginTime = CACurrentMediaTime() + (arc4random_uniform(100) / 100.0) * 0.12;
    [self.layer addAnimation:a forKey:@"jiggle"];
}
- (void)stopJiggle { [self.layer removeAnimationForKey:@"jiggle"]; }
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
    _imageView.frame = CGRectMake(iconX, 0, _iconSize, _iconSize);
    _imageView.layer.cornerRadius = _iconSize * LCDIconCornerFraction;
    _pressOverlay.frame = _imageView.frame;
    _pressOverlay.layer.cornerRadius = _iconSize * LCDIconCornerFraction;
    CGRect rimRect = CGRectInset(_imageView.frame, 0.5, 0.5);
    _rim1.path = [UIBezierPath bezierPathWithRoundedRect:rimRect cornerRadius:_iconSize * LCDIconCornerFraction - 0.5].CGPath;
    CGRect rimRect2 = CGRectInset(_imageView.frame, 0.25, 0.25);
    _rim2.path = [UIBezierPath bezierPathWithRoundedRect:rimRect2 cornerRadius:_iconSize * LCDIconCornerFraction - 0.25].CGPath;
    _label.frame = CGRectMake(-6, _iconSize + 5, w + 12, 15);
    [_badge setImage:[self badgeImage] forState:UIControlStateNormal];
    _badge.frame = CGRectMake(iconX - 7, -7, 22, 22);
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
@property (nonatomic) double downloadProgress; // -1 不定
@property (nonatomic, copy) void (^onStateChange)(void);
+ (instancetype)shared;
- (void)checkForUpdate;      // 手动触发；已在检查/下载时直接回调当前状态，不重复发起
- (void)downloadAndInstall;  // 用户在对话框确认后调用：下载→校验→覆盖→提示重启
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
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 30;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:[NSOperationQueue mainQueue]];
    }
    return self;
}
- (void)setState:(LCDUpdateState)state status:(NSString *)status {
    _state = state;
    _statusText = status;
    LCDLog(@"update: state=%ld %@", (long)state, status);
    if (self.onStateChange) self.onStateChange();
    [[NSNotificationCenter defaultCenter] postNotificationName:@"LCDUpdateStateChanged" object:nil];
}
- (NSArray<NSString *> *)bases {
    // 主源 raw，兜底 jsDelivr；都带时间戳防缓存
    return @[@"https://raw.githubusercontent.com/Jonny-Zhou/LCTweaks/main/LCDesktop/",
             @"https://cdn.jsdelivr.net/gh/Jonny-Zhou/LCTweaks@main/LCDesktop/"];
}
- (void)checkForUpdate {
    if (_state == LCDUpdateChecking || _state == LCDUpdateDownloading) {
        if (self.onStateChange) self.onStateChange();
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
        if (LCDCompareVersions(self->_remoteVersion, LCDVersion) == NSOrderedDescending) {
            [self setState:LCDUpdateReadyToInstall status:[NSString stringWithFormat:@"发现新版本 %@", self->_remoteVersion]];
        } else {
            [self setState:LCDUpdateIdle status:[NSString stringWithFormat:@"已是最新版本 %@", LCDVersion]];
        }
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
    if (self.onStateChange) self.onStateChange();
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
    // 落盘到同目录临时文件，校验签名（记录用），再原子覆盖
    NSString *ownPath = LCDOwnDylibPath();
    if (!ownPath.length) {
        [self setState:LCDUpdateFailed status:@"更新失败：找不到模块文件位置"];
        return;
    }
    NSString *tmpPath = [ownPath stringByAppendingString:@".new"];
    if (![data writeToFile:tmpPath options:NSDataWritingAtomic error:nil]) {
        [self setState:LCDUpdateFailed status:@"更新失败：写入失败"];
        return;
    }
    BOOL sigOK = LCDCheckCodeSignature(tmpPath);
    LCDLog(@"update: downloaded %@ sha ok, checkCodeSignature=%d (unsigned packages rely on SHA-256; LC signs tweaks on load)", _remoteVersion, sigOK);
    NSString *bakPath = [ownPath stringByAppendingString:@".bak"];
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:bakPath error:nil];
    [fm copyItemAtPath:ownPath toPath:bakPath error:nil];
    NSError *err = nil;
    [fm removeItemAtPath:ownPath error:nil];
    if (![fm moveItemAtPath:tmpPath toPath:ownPath error:&err]) {
        // 回滚
        [fm removeItemAtPath:ownPath error:nil];
        [fm copyItemAtPath:bakPath toPath:ownPath error:nil];
        [self setState:LCDUpdateFailed status:@"更新失败：替换文件失败，已回滚"];
        return;
    }
    [self setState:LCDUpdateIdle status:[NSString stringWithFormat:@"已更新到 %@，重启 LC 后生效", _remoteVersion]];
    // 通知 UI 弹完成对话框
    [[NSNotificationCenter defaultCenter] postNotificationName:@"LCDUpdateInstalled" object:nil];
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
- (void)reloadWallpaper;
- (void)applyDockMaterial;
- (void)desktopDidShow;
- (void)desktopDidHide;
@end

@interface LCDManager : NSObject
+ (instancetype)shared;
- (void)showDesktop;
- (void)exitDesktop;
- (void)presentSettings;
- (void)presentUpdateFlow;
- (void)launchApp:(LCDAppItem *)item;
@end

@implementation LCDDesktopViewController {
    UIImageView *_wallpaperView;
    UIView *_dimView;
    AVQueuePlayer *_player;
    AVPlayerLayer *_playerLayer;
    AVPlayerLooper *_looper;
    UIScrollView *_scrollView;
    UIView *_dockView;
    LCDGlassView *_dockGlass;
    UIPageControl *_pageControl;
    UIButton *_homePill;
    NSMutableArray<LCDAppItem *> *_items;
    NSMutableDictionary<NSString *, LCDIconView *> *_iconViews;
    BOOL _editing;
    // 拖动状态
    LCDIconView *_dragView;
    CGPoint _dragOffset;
    NSMutableArray<LCDAppItem *> *_dragOrder;
    NSTimer *_pageSwitchTimer;
    NSInteger _pageSwitchDir;
    NSTimer *_editTimer;
    LCDIconView *_pressView;
    BOOL _dragging;
    BOOL _suppressNextTap;
    // 布局缓存
    NSInteger _cols, _rows, _dockCount;
    CGFloat _iconSize, _cellW, _cellH, _marginX, _topY, _dockTopY;
    NSInteger _pageCount;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    _items = [NSMutableArray array];
    _iconViews = [NSMutableDictionary dictionary];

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
    _dockGlass = [[LCDGlassView alloc] initWithKind:LCDGlassFrost cornerRadius:30];
    [_dockView addSubview:_dockGlass];
    [self.view addSubview:_dockView];

    _pageControl = [[UIPageControl alloc] init];
    _pageControl.hidesForSinglePage = YES;
    _pageControl.pageIndicatorTintColor = [[UIColor whiteColor] colorWithAlphaComponent:0.35];
    _pageControl.currentPageIndicatorTintColor = [UIColor whiteColor];
    [self.view addSubview:_pageControl];

    _homePill = [UIButton buttonWithType:UIButtonTypeCustom];
    _homePill.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.55];
    _homePill.layer.cornerRadius = 2.5;
    [_homePill addTarget:self action:@selector(homePillTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_homePill];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [self.view addGestureRecognizer:tap];
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    lp.minimumPressDuration = 0.35;
    [self.view addGestureRecognizer:lp];
    UIScreenEdgePanGestureRecognizer *edge = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleEdgePan:)];
    edge.edges = UIRectEdgeBottom;
    [self.view addGestureRecognizer:edge];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appDidBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appWillForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
}

- (void)appDidBackground { [_player pause]; }
- (void)appWillForeground { if (!self.view.hidden) [_player play]; }
- (void)homePillTapped { [self.manager exitDesktop]; }

- (void)desktopDidShow {
    [self reloadData];
    [_player play];
}
- (void)desktopDidHide {
    [_player pause];
    [self setEditing:NO];
}

- (void)reloadWallpaper {
    NSString *imgPath = LCDWallpaperImagePath();
    UIImage *img = [UIImage imageWithContentsOfFile:imgPath];
    _wallpaperView.image = img;
    _wallpaperView.backgroundColor = img ? [UIColor blackColor] : [UIColor systemBackgroundColor];
    BOOL dark = self.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    _dimView.hidden = !(img && dark && LCDWallpaperDimsInDark());
    // 视频壁纸（LC 本体设置的视频/实况照片，桌面同步播放）
    NSString *videoPath = LCDWallpaperIsVideo() ? LCDWallpaperVideoPath() : nil;
    if (videoPath) {
        if (!_player) {
            AVPlayerItem *pi = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:videoPath]];
            _player = [AVQueuePlayer queuePlayerWithItems:@[pi]];
            _player.muted = YES;
            _looper = [AVPlayerLooper playerLooperWithPlayer:_player templateItem:pi];
            _playerLayer = [AVPlayerLayer playerLayerWithPlayer:_player];
            _playerLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
            [self.view.layer insertSublayer:_playerLayer above:_wallpaperView.layer];
            [self.view insertSubview:_dimView aboveSubview:_wallpaperView];
        }
        _playerLayer.frame = self.view.bounds;
        if (!self.view.hidden) [_player play];
    } else if (_player) {
        [_player pause];
        [_playerLayer removeFromSuperlayer];
        _player = nil; _looper = nil; _playerLayer = nil;
    }
}

- (void)applyDockMaterial {
    _dockGlass.kind = [LCDSettings shared].dockMaterial == 1 ? LCDGlassLiquid : LCDGlassFrost;
}

- (void)reloadData {
    [self reloadWallpaper];
    [self applyDockMaterial];
    NSArray<LCDAppItem *> *scanned = LCDScanApps();
    _items = [scanned mutableCopy];
    // 同步图标视图
    NSMutableSet<NSString *> *alive = [NSMutableSet set];
    for (LCDAppItem *item in _items) {
        [alive addObject:item.relativeBundlePath];
        LCDIconView *v = _iconViews[item.relativeBundlePath];
        if (!v) {
            v = [[LCDIconView alloc] init];
            __weak typeof(self) weak = self;
            v.onBadgeTap = ^(LCDIconView *iv) { [weak uninstallItem:iv.item]; };
            _iconViews[item.relativeBundlePath] = v;
        }
        v.item = item;
    }
    for (NSString *rel in _iconViews.allKeys.copy) {
        if (![alive containsObject:rel]) {
            [_iconViews[rel] removeFromSuperview];
            [_iconViews removeObjectForKey:rel];
        }
    }
    [self layoutDesktopAnimated:NO];
    LCDLog(@"desktop: reloaded %lu apps", (unsigned long)_items.count);
}

// MARK: 布局

- (void)computeMetrics {
    CGSize size = self.view.bounds.size;
    UIEdgeInsets safe = self.view.safeAreaInsets;
    BOOL pad = size.width > 700;
    _cols = pad ? 6 : (size.width > size.height ? 6 : 4);
    _dockCount = _cols;
    _marginX = 20;
    _cellW = (size.width - _marginX * 2) / _cols;
    _iconSize = MIN(68, _cellW * 0.8);
    _cellH = _iconSize + 5 + 15 + 20;
    CGFloat dockH = _iconSize + 28;
    CGFloat dockBottom = size.height - MAX(safe.bottom, 8) - 6;
    _dockTopY = dockBottom - dockH;
    _topY = safe.top + 24;
    CGFloat availH = (_dockTopY - 34) - _topY;
    _rows = MAX(1, (NSInteger)floor(availH / _cellH));
    NSInteger gridCount = MAX(0, (NSInteger)_items.count - _dockCount);
    NSInteger perPage = _cols * _rows;
    _pageCount = MAX(1, (gridCount + perPage - 1) / perPage);
}

- (CGRect)dockFrame {
    CGSize size = self.view.bounds.size;
    CGFloat dockH = _iconSize + 28;
    return CGRectMake(14.4, _dockTopY, size.width - 28.8, dockH);
}

- (CGRect)frameForItemAtIndex:(NSInteger)index inOrder:(NSArray<LCDAppItem *> *)order {
    CGSize size = self.view.bounds.size;
    if (index < _dockCount) {
        CGRect dock = [self dockFrame];
        CGFloat slotW = dock.size.width / _dockCount;
        CGFloat x = dock.origin.x + slotW * index + (slotW - _cellW) / 2;
        return CGRectMake(x, dock.origin.y + 14, _cellW, _iconSize);
    }
    NSInteger g = index - _dockCount;
    NSInteger perPage = _cols * _rows;
    NSInteger page = g / perPage;
    NSInteger inPage = g % perPage;
    NSInteger col = inPage % _cols;
    NSInteger row = inPage / _cols;
    CGFloat x = page * size.width + _marginX + col * _cellW;
    CGFloat y = _topY + row * _cellH;
    return CGRectMake(x, y, _cellW, _iconSize + 20);
}

- (void)layoutDesktopAnimated:(BOOL)animated {
    [self computeMetrics];
    CGSize size = self.view.bounds.size;
    _wallpaperView.frame = self.view.bounds;
    _dimView.frame = self.view.bounds;
    _playerLayer.frame = self.view.bounds;
    _scrollView.frame = self.view.bounds;
    _scrollView.contentSize = CGSizeMake(size.width * _pageCount, size.height);
    CGRect dock = [self dockFrame];
    _dockView.frame = dock;
    _dockGlass.frame = _dockView.bounds;
    _dockGlass.cornerRadius = 30;
    _pageControl.frame = CGRectMake(0, _dockTopY - 30, size.width, 20);
    _pageControl.numberOfPages = _pageCount;
    CGFloat pillW = 134;
    _homePill.frame = CGRectMake((size.width - pillW) / 2, size.height - MAX(self.view.safeAreaInsets.bottom, 12) / 2 - 2.5, pillW, 5);

    NSArray<LCDAppItem *> *order = _dragOrder ?: _items;
    void (^place)(void) = ^{
        for (NSInteger i = 0; i < (NSInteger)order.count; i++) {
            LCDAppItem *item = order[i];
            LCDIconView *v = self->_iconViews[item.relativeBundlePath];
            if (!v) continue;
            BOOL inDock = i < self->_dockCount;
            v.showsLabel = !inDock;
            [v setIconSize:self->_iconSize];
            if (v == self->_dragView) continue;
            CGRect f = [self frameForItemAtIndex:i inOrder:order];
            if (inDock) {
                if (v.superview != self->_dockView) [self->_dockView addSubview:v];
                v.frame = CGRectOffset(f, -dock.origin.x, -dock.origin.y);
            } else {
                if (v.superview != self->_scrollView) [self->_scrollView addSubview:v];
                v.frame = f;
            }
        }
    };
    if (animated) {
        [UIView animateWithDuration:0.25 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction animations:place completion:nil];
    } else {
        place();
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (!_dragging) [self layoutDesktopAnimated:NO];
}

// MARK: 手势

- (LCDIconView *)iconViewAtPoint:(CGPoint)p {
    // 先查 Dock，再查网格（坐标换算到各自容器）
    CGPoint dp = [self.view convertPoint:p toView:_dockView];
    for (LCDAppItem *item in _items) {
        LCDIconView *v = _iconViews[item.relativeBundlePath];
        if (v.superview == _dockView && CGRectContainsPoint(v.frame, dp)) return v;
    }
    CGPoint sp = [self.view convertPoint:p toView:_scrollView];
    for (LCDAppItem *item in _items) {
        LCDIconView *v = _iconViews[item.relativeBundlePath];
        if (v.superview == _scrollView && CGRectContainsPoint(v.frame, sp)) return v;
    }
    return nil;
}

- (void)handleTap:(UITapGestureRecognizer *)tap {
    if (_suppressNextTap) { _suppressNextTap = NO; return; }
    CGPoint p = [tap locationInView:self.view];
    LCDIconView *v = [self iconViewAtPoint:p];
    if (_editing) {
        if (!v) [self setEditing:NO];
        return;
    }
    if (v) {
        [v setPressed:YES];
        __weak typeof(self) weak = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [v setPressed:NO];
            [weak.manager launchApp:v.item];
        });
    }
}

- (void)setEditing:(BOOL)editing {
    _editing = editing;
    for (LCDIconView *v in _iconViews.allValues) v.editing = editing;
    LCDLog(@"desktop: editing=%d", editing);
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)lp {
    CGPoint p = [lp locationInView:self.view];
    switch (lp.state) {
        case UIGestureRecognizerStateBegan: {
            LCDIconView *v = [self iconViewAtPoint:p];
            if (!v) {
                // 长按空白：进入编辑模式（与 iOS 一致）
                if (!_editing) [self setEditing:YES];
                return;
            }
            _pressView = v;
            _dragging = NO;
            _dragOrder = [_items mutableCopy];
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
                if (dist > 10) [self beginDrag];
                else break;
            }
            [self updateDragAtPoint:p];
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled: {
            [_editTimer invalidate]; _editTimer = nil;
            if (_dragging) { _suppressNextTap = YES; [self endDrag]; }
            else if (_pressView) { _suppressNextTap = YES; }
            _pressView = nil;
            break;
        }
        default: break;
    }
}

- (void)beginDrag {
    _dragging = YES;
    _scrollView.panGestureRecognizer.enabled = NO;
    [_editTimer invalidate]; _editTimer = nil;
    _dragView = _pressView;
    [_dragView stopJiggle];
    // 提升到桌面顶层，坐标转到 self.view
    CGRect f = [_dragView.superview convertRect:_dragView.frame toView:self.view];
    [_dragView removeFromSuperview];
    [self.view addSubview:_dragView];
    _dragView.frame = f;
    _dragView.showsLabel = YES;
    _dragView.layer.shadowColor = [UIColor blackColor].CGColor;
    _dragView.layer.shadowOpacity = 0.3;
    _dragView.layer.shadowRadius = 10;
    _dragView.layer.shadowOffset = CGSizeMake(0, 6);
    [UIView animateWithDuration:0.15 animations:^{
        self->_dragView.transform = CGAffineTransformMakeScale(1.08, 1.08);
    }];
    [self.view bringSubviewToFront:_dragView];
}

- (NSInteger)hoverIndexAtPoint:(CGPoint)p {
    CGSize size = self.view.bounds.size;
    CGRect dock = [self dockFrame];
    if (p.y > dock.origin.y - 10) {
        CGFloat slotW = dock.size.width / _dockCount;
        NSInteger idx = (NSInteger)floor((p.x - dock.origin.x) / slotW);
        return MAX(0, MIN(idx, _dockCount - 1));
    }
    NSInteger page = (NSInteger)round(_scrollView.contentOffset.x / MAX(1, size.width));
    NSInteger col = (NSInteger)floor((p.x - _marginX) / _cellW);
    NSInteger row = (NSInteger)floor((p.y - _topY) / _cellH);
    col = MAX(0, MIN(col, _cols - 1));
    row = MAX(0, MIN(row, _rows - 1));
    NSInteger g = page * _cols * _rows + row * _cols + col;
    NSInteger idx = _dockCount + g;
    return MAX(0, MIN(idx, (NSInteger)_dragOrder.count - 1));
}

- (void)updateDragAtPoint:(CGPoint)p {
    _dragView.center = CGPointMake(p.x + _dragOffset.x, p.y + _dragOffset.y);
    NSInteger hover = [self hoverIndexAtPoint:p];
    NSInteger cur = [_dragOrder indexOfObject:_dragView.item];
    if (hover != cur && cur != NSNotFound) {
        [_dragOrder removeObjectAtIndex:cur];
        [_dragOrder insertObject:_dragView.item atIndex:hover];
        [self layoutDesktopAnimated:YES];
        [self.view bringSubviewToFront:_dragView];
    }
    // 边缘翻页
    CGSize size = self.view.bounds.size;
    NSInteger dir = 0;
    if (p.x < 28) dir = -1;
    else if (p.x > size.width - 28) dir = 1;
    if (dir != 0 && dir != _pageSwitchDir) {
        _pageSwitchDir = dir;
        [_pageSwitchTimer invalidate];
        __weak typeof(self) weak = self;
        _pageSwitchTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:NO block:^(NSTimer *t) {
            typeof(self) self = weak;
            if (!self || !self->_dragging) return;
            NSInteger page = (NSInteger)round(self->_scrollView.contentOffset.x / MAX(1, size.width));
            NSInteger target = MAX(0, MIN(page + dir, self->_pageCount - 1));
            if (target != page) {
                [self->_scrollView setContentOffset:CGPointMake(target * size.width, 0) animated:YES];
                self->_pageControl.currentPage = target;
                [self updateDragAtPoint:[self->_dragView.superview convertPoint:self->_dragView.center toView:self.view]];
            }
        }];
    } else if (dir == 0) {
        _pageSwitchDir = 0;
        [_pageSwitchTimer invalidate];
    }
}

- (void)endDrag {
    _dragging = NO;
    _scrollView.panGestureRecognizer.enabled = YES;
    [_pageSwitchTimer invalidate];
    _pageSwitchDir = 0;
    _items = [_dragOrder mutableCopy];
    _dragOrder = nil;
    NSMutableArray<NSString *> *order = [NSMutableArray array];
    for (LCDAppItem *it in _items) [order addObject:it.relativeBundlePath];
    LCDSaveLayout(order);
    _dragView.transform = CGAffineTransformIdentity;
    _dragView.layer.shadowOpacity = 0;
    LCDIconView *dv = _dragView;
    _dragView = nil;
    [dv removeFromSuperview];
    [self layoutDesktopAnimated:YES];
    if (_editing) [dv startJiggle];
    LCDLog(@"desktop: layout saved (%lu)", (unsigned long)order.count);
}

- (void)handleEdgePan:(UIScreenEdgePanGestureRecognizer *)edge {
    if (edge.state == UIGestureRecognizerStateEnded) {
        CGPoint t = [edge translationInView:self.view];
        if (t.y < -40) [self.manager exitDesktop];
    }
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)sv {
    CGFloat w = MAX(1, sv.bounds.size.width);
    _pageControl.currentPage = (NSInteger)round(sv.contentOffset.x / w);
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
    UILabel *_updateStatusLabel;
    UIProgressView *_progressView;
    UISwitch *_defaultSwitch;
    UISegmentedControl *_materialSeg;
    UIImageView *_wallpaperThumb;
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
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateInstalled) name:@"LCDUpdateInstalled" object:nil];
}

- (void)done { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)updateInstalled {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"更新完成"
                                                                 message:[NSString stringWithFormat:@"已更新到 %@。请完全关闭 LiveContainer 后重新打开，新版本即生效。", [LCDUpdater shared].remoteVersion]
                                                          preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
    [self refreshUpdatePanel];
}

- (void)refreshUpdatePanel {
    LCDUpdater *u = [LCDUpdater shared];
    _updateStatusLabel.text = u.statusText;
    if (u.state == LCDUpdateDownloading) {
        _progressView.hidden = NO;
        _progressView.progress = u.downloadProgress >= 0 ? (float)u.downloadProgress : 0;
    } else {
        _progressView.hidden = YES;
    }
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return 4; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    switch (s) {
        case 0: return 2; // 检查面板：状态 + 按钮
        case 1: return 1; // 默认进入桌面模式
        case 2: return 1; // Dock 材质
        case 3: return 3; // 壁纸：预览/选择/默认
        default: return 0;
    }
}
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s {
    return @[@"检查更新", @"通用", @"Dock 材质", @"桌面壁纸"][s];
}
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    if (s == 3) return @"与 LC 本体的主屏幕壁纸同步：在这里换的壁纸，LC 本体下次启动时同步显示；LC 本体设置的视频/实况照片壁纸，桌面会同步播放。";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    LCDUpdater *u = [LCDUpdater shared];
    if (ip.section == 0) {
        if (ip.row == 0) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
            c.textLabel.text = @"LCDesktop";
            c.detailTextLabel.text = u.statusText;
            c.detailTextLabel.textColor = [UIColor secondaryLabelColor];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            _updateStatusLabel = c.detailTextLabel;
            _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
            _progressView.hidden = u.state != LCDUpdateDownloading;
            _progressView.progress = u.downloadProgress >= 0 ? (float)u.downloadProgress : 0;
            _progressView.translatesAutoresizingMaskIntoConstraints = NO;
            [c.contentView addSubview:_progressView];
            [NSLayoutConstraint activateConstraints:@[
                [_progressView.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
                [_progressView.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-16],
                [_progressView.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-6],
            ]];
            return c;
        }
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.textLabel.textAlignment = NSTextAlignmentCenter;
        c.textLabel.textColor = [UIColor systemBlueColor];
        if (u.state == LCDUpdateReadyToInstall) c.textLabel.text = [NSString stringWithFormat:@"更新到 %@", u.remoteVersion];
        else if (u.state == LCDUpdateChecking) c.textLabel.text = @"正在检查…";
        else if (u.state == LCDUpdateDownloading) c.textLabel.text = @"正在下载…";
        else c.textLabel.text = @"检查更新";
        return c;
    }
    if (ip.section == 1) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.textLabel.text = @"默认进入桌面模式";
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        _defaultSwitch = [[UISwitch alloc] init];
        _defaultSwitch.on = [LCDSettings shared].defaultDesktop;
        [_defaultSwitch addTarget:self action:@selector(defaultSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        c.accessoryView = _defaultSwitch;
        return c;
    }
    if (ip.section == 2) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        _materialSeg = [[UISegmentedControl alloc] initWithItems:@[@"磨砂玻璃", @"液态玻璃"]];
        _materialSeg.selectedSegmentIndex = [LCDSettings shared].dockMaterial;
        [_materialSeg addTarget:self action:@selector(materialChanged:) forControlEvents:UIControlEventValueChanged];
        _materialSeg.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:_materialSeg];
        [NSLayoutConstraint activateConstraints:@[
            [_materialSeg.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
            [_materialSeg.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-16],
            [_materialSeg.centerYAnchor constraintEqualToAnchor:c.contentView.centerYAnchor],
        ]];
        return c;
    }
    // 壁纸
    if (ip.row == 0) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        _wallpaperThumb = [[UIImageView alloc] init];
        _wallpaperThumb.contentMode = UIViewContentModeScaleAspectFill;
        _wallpaperThumb.clipsToBounds = YES;
        _wallpaperThumb.layer.cornerRadius = 10;
        _wallpaperThumb.layer.cornerCurve = kCACornerCurveContinuous;
        _wallpaperThumb.backgroundColor = [UIColor secondarySystemBackgroundColor];
        UIImage *img = [UIImage imageWithContentsOfFile:LCDWallpaperImagePath()];
        _wallpaperThumb.image = img;
        _wallpaperThumb.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:_wallpaperThumb];
        UILabel *lab = [[UILabel alloc] init];
        lab.text = img ? (LCDWallpaperIsVideo() ? @"当前壁纸（视频）" : @"当前壁纸") : @"默认壁纸";
        lab.font = [UIFont systemFontOfSize:15];
        lab.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:lab];
        [NSLayoutConstraint activateConstraints:@[
            [_wallpaperThumb.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:16],
            [_wallpaperThumb.centerYAnchor constraintEqualToAnchor:c.contentView.centerYAnchor],
            [_wallpaperThumb.widthAnchor constraintEqualToConstant:44],
            [_wallpaperThumb.heightAnchor constraintEqualToConstant:64],
            [lab.leadingAnchor constraintEqualToAnchor:_wallpaperThumb.trailingAnchor constant:12],
            [lab.centerYAnchor constraintEqualToAnchor:c.contentView.centerYAnchor],
            [c.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:80],
        ]];
        return c;
    }
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.textLabel.textAlignment = NSTextAlignmentCenter;
    c.textLabel.textColor = [UIColor systemBlueColor];
    c.textLabel.text = ip.row == 1 ? @"选择壁纸" : @"使用默认壁纸";
    return c;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 0 && ip.row == 1) {
        LCDUpdater *u = [LCDUpdater shared];
        if (u.state == LCDUpdateReadyToInstall) {
            [self.manager presentUpdateFlow];
        } else if (u.state == LCDUpdateIdle || u.state == LCDUpdateFailed) {
            [u checkForUpdate];
        }
        return;
    }
    if (ip.section == 3) {
        if (ip.row == 1) [self pickWallpaper];
        else if (ip.row == 2) {
            LCDClearWallpaper();
            [self.desktop reloadWallpaper];
            [self.tableView reloadData];
        }
    }
}

- (void)defaultSwitchChanged:(UISwitch *)sw {
    [LCDSettings shared].defaultDesktop = sw.on;
    [[LCDSettings shared] save];
    LCDLog(@"settings: defaultDesktop=%d", sw.on);
}
- (void)materialChanged:(UISegmentedControl *)seg {
    [LCDSettings shared].dockMaterial = seg.selectedSegmentIndex;
    [[LCDSettings shared] save];
    [self.desktop applyDockMaterial];
    LCDLog(@"settings: dockMaterial=%ld", (long)seg.selectedSegmentIndex);
}

- (void)pickWallpaper {
    PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
    cfg.selectionLimit = 1;
    cfg.filter = [PHPickerFilter imagesFilter];
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *r = results.firstObject;
    if (!r) return;
    __weak typeof(self) weak = self;
    [r.itemProvider loadObjectOfClass:[UIImage class] completionHandler:^(UIImage *image, NSError *err) {
        if (!image) { LCDLog(@"wallpaper: picker load failed %@", err.localizedDescription); return; }
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BOOL ok = LCDWriteWallpaperImage(image);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (ok) {
                    [weak.desktop reloadWallpaper];
                    [weak.tableView reloadData];
                }
            });
        });
    }];
}
@end

// MARK: - 根控制器（启动钮 + 桌面）

@interface LCDRootViewController : UIViewController
@property (nonatomic, weak) LCDManager *manager;
@property (nonatomic, strong, readonly) LCDDesktopViewController *desktop;
@property (nonatomic, readonly) BOOL desktopVisible;
@property (nonatomic, readonly) UIView *launcherView;
- (void)setDesktopVisible:(BOOL)visible animated:(BOOL)animated;
- (void)repositionLauncherAboveTabBar:(CGRect)tabBarFrame;
@end

@implementation LCDRootViewController {
    UIButton *_launcher;
    LCDGlassView *_launcherGlass;
    LCDDesktopViewController *_desktop;
    BOOL _desktopVisible;
    CGRect _tabBarFrame;
}
- (LCDDesktopViewController *)desktop { return _desktop; }
- (BOOL)desktopVisible { return _desktopVisible; }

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

    _launcherGlass = [[LCDGlassView alloc] initWithKind:LCDGlassUltraClear cornerRadius:28];
    _launcher = [UIButton buttonWithType:UIButtonTypeCustom];
    [_launcher addSubview:_launcherGlass];
    _launcherGlass.frame = CGRectMake(0, 0, 56, 56);
    _launcherGlass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    UIImage *glyph = [UIImage systemImageNamed:@"square.grid.2x2.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightSemibold]];
    [_launcher setImage:glyph forState:UIControlStateNormal];
    _launcher.tintColor = [UIColor labelColor];
    _launcher.layer.shadowColor = [UIColor blackColor].CGColor;
    _launcher.layer.shadowOpacity = 0.18;
    _launcher.layer.shadowRadius = 8;
    _launcher.layer.shadowOffset = CGSizeMake(0, 3);
    [_launcher addTarget:self action:@selector(launcherTapped) forControlEvents:UIControlEventTouchUpInside];
    __weak typeof(self) weak = self;
    UIAction *settings = [UIAction actionWithTitle:@"软件设置" image:[UIImage systemImageNamed:@"gearshape"] identifier:nil handler:^(__kindof UIAction *a) {
        [weak.manager presentSettings];
    }];
    UIAction *update = [UIAction actionWithTitle:@"检查更新" image:[UIImage systemImageNamed:@"arrow.down.circle"] identifier:nil handler:^(__kindof UIAction *a) {
        [weak.manager presentUpdateFlow];
    }];
    _launcher.menu = [UIMenu menuWithTitle:@"" children:@[settings, update]];
    _launcher.showsMenuAsPrimaryAction = NO;
    [self.view addSubview:_launcher];
    _tabBarFrame = CGRectNull;
}

- (void)launcherTapped { [self.manager showDesktop]; }

- (void)repositionLauncherAboveTabBar:(CGRect)tabBarFrame {
    _tabBarFrame = tabBarFrame;
    [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize size = self.view.bounds.size;
    CGFloat tabTop;
    if (!CGRectIsNull(_tabBarFrame) && _tabBarFrame.size.height > 0) {
        tabTop = _tabBarFrame.origin.y;
    } else {
        tabTop = size.height - self.view.safeAreaInsets.bottom - 49;
    }
    _launcher.frame = CGRectMake((size.width - 56) / 2, tabTop - 56 - 12, 56, 56);
    _desktop.view.frame = self.view.bounds;
}

- (void)setDesktopVisible:(BOOL)visible animated:(BOOL)animated {
    if (_desktopVisible == visible) return;
    _desktopVisible = visible;
    if (visible) {
        [_desktop reloadData];
        _desktop.view.hidden = NO;
        _desktop.view.alpha = 0;
        _desktop.view.transform = CGAffineTransformMakeScale(0.96, 0.96);
        [UIView animateWithDuration:animated ? 0.28 : 0 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0 options:0 animations:^{
            self->_desktop.view.alpha = 1;
            self->_desktop.view.transform = CGAffineTransformIdentity;
            self->_launcher.alpha = 0;
        } completion:^(BOOL f) {
            self->_launcher.hidden = YES;
            [self->_desktop desktopDidShow];
        }];
    } else {
        [_desktop desktopDidHide];
        _launcher.hidden = NO;
        [UIView animateWithDuration:animated ? 0.22 : 0 animations:^{
            self->_desktop.view.alpha = 0;
            self->_desktop.view.transform = CGAffineTransformMakeScale(0.96, 0.96);
            self->_launcher.alpha = 1;
        } completion:^(BOOL f) {
            self->_desktop.view.hidden = YES;
            self->_desktop.view.transform = CGAffineTransformIdentity;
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
        if (launcher && !launcher.hidden) {
            CGPoint lp = [self convertPoint:point toView:launcher];
            if ([launcher pointInside:lp withEvent:event]) return launcher;
        }
        return nil;
    }
    return [super hitTest:point withEvent:event];
}
@end

// MARK: - 管理器

@implementation LCDManager {
    LCDWindow *_window;
    LCDRootViewController *_root;
    __weak UIWindow *_lcMainWindow;
    BOOL _attached;
    BOOL _guestActive;
    BOOL _restoreDesktop;
    BOOL _didDefaultDesktop;
    BOOL _updateDialogPending;
    NSInteger _attachRetries;
}

+ (instancetype)shared {
    static LCDManager *m;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ m = [[LCDManager alloc] init]; });
    return m;
}

- (instancetype)init {
    if ((self = [super init])) {
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(sceneActivated:) name:UISceneDidActivateNotification object:nil];
        [nc addObserver:self selector:@selector(windowBecameKey:) name:UIWindowDidBecomeKeyNotification object:nil];
        [nc addObserver:self selector:@selector(orientationChanged) name:UIDeviceOrientationDidChangeNotification object:nil];
        [nc addObserver:self selector:@selector(updateStateChanged) name:@"LCDUpdateStateChanged" object:nil];
        [nc addObserver:self selector:@selector(updateInstalled) name:@"LCDUpdateInstalled" object:nil];
    }
    return self;
}

- (void)start {
    LCDLog(@"LCDDesktop %@ loaded, own dylib: %@", LCDVersion, LCDOwnDylibPath() ?: @"?");
    [self tryAttach];
}

- (UIWindowScene *)mainScene {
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
    _window = [[LCDWindow alloc] initWithWindowScene:scene];
    _window.windowLevel = UIWindowLevelNormal + 1;
    _window.backgroundColor = [UIColor clearColor];
    _root = [[LCDRootViewController alloc] init];
    _root.manager = self;
    _window.rootViewController = _root;
    _window.hidden = NO;
    _attached = YES;
    LCDLog(@"attach: LCD window up (lcMain=%p)", lcMain);
    [self repositionLauncher];
    [self refreshVisibility];
    if ([LCDSettings shared].defaultDesktop && !_didDefaultDesktop) {
        _didDefaultDesktop = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self showDesktop];
        });
    }
}

- (UIView *)findTabBarInView:(UIView *)view {
    if ([view isKindOfClass:[UITabBar class]]) return view;
    for (UIView *sub in view.subviews) {
        UIView *found = [self findTabBarInView:sub];
        if (found) return found;
    }
    return nil;
}

- (void)repositionLauncher {
    if (!_attached || !_lcMainWindow) return;
    UIView *tabBar = [self findTabBarInView:_lcMainWindow];
    if (tabBar) {
        CGRect f = [tabBar convertRect:tabBar.bounds toView:_lcMainWindow];
        [_root repositionLauncherAboveTabBar:f];
        LCDLog(@"launcher: tabBar frame %@", NSStringFromCGRect(f));
    } else {
        [_root repositionLauncherAboveTabBar:CGRectNull];
        LCDLog(@"launcher: tabBar not found, using fallback");
    }
}

- (void)orientationChanged {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self repositionLauncher];
    });
}

- (void)sceneActivated:(NSNotification *)note {
    [self tryAttach];
    [self repositionLauncher];
    [self refreshVisibility];
}

- (void)windowBecameKey:(NSNotification *)note {
    UIWindow *w = note.object;
    if (![w isKindOfClass:[UIWindow class]] || [w isKindOfClass:[LCDWindow class]]) return;
    if (w == _lcMainWindow) {
        _guestActive = NO;
        [self refreshVisibility];
        if (_restoreDesktop) {
            _restoreDesktop = NO;
            [self showDesktop];
        }
    } else if (w.windowLevel < UIWindowLevelAlert) {
        // 非 LC 主窗口成为 key：客体窗口接管（多任务或单任务），LCD 让开
        _guestActive = YES;
        [self refreshVisibility];
        LCDLog(@"visibility: guest window key (%@), LCD hidden", NSStringFromClass(w.class));
    }
}

- (void)refreshVisibility {
    if (!_attached) return;
    BOOL lcVisible = _lcMainWindow && !_lcMainWindow.hidden;
    BOOL show = lcVisible && !_guestActive;
    _window.hidden = !show;
    if (show) [self repositionLauncher];
}

- (void)showDesktop {
    if (!_attached) return;
    [_root setDesktopVisible:YES animated:YES];
}
- (void)exitDesktop {
    [_root setDesktopVisible:NO animated:YES];
}

- (UIViewController *)topPresenter {
    if (_root.presentedViewController) return _root.presentedViewController;
    if (_root.desktopVisible) return _root.desktop;
    return _root;
}

- (void)presentSettings {
    LCDSettingsViewController *settings = [[LCDSettingsViewController alloc] init];
    settings.manager = self;
    settings.desktop = _root.desktop;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [[self topPresenter] presentViewController:nav animated:YES completion:nil];
}

- (void)presentUpdateFlow {
    LCDUpdater *u = [LCDUpdater shared];
    if (u.state == LCDUpdateDownloading) {
        [self showAlertTitle:@"正在下载更新" message:u.statusText];
        return;
    }
    if (u.state == LCDUpdateReadyToInstall) {
        [self showUpdateDialog];
        return;
    }
    _updateDialogPending = YES;
    [u checkForUpdate];
}

- (void)updateStateChanged {
    if (!_updateDialogPending) return;
    LCDUpdater *u = [LCDUpdater shared];
    if (u.state == LCDUpdateReadyToInstall) {
        _updateDialogPending = NO;
        [self showUpdateDialog];
    } else if (u.state == LCDUpdateIdle) {
        _updateDialogPending = NO;
        [self showAlertTitle:@"检查更新" message:u.statusText];
    } else if (u.state == LCDUpdateFailed) {
        _updateDialogPending = NO;
        [self showAlertTitle:@"检查更新" message:u.statusText];
    }
}

- (void)showUpdateDialog {
    LCDUpdater *u = [LCDUpdater shared];
    NSString *msg = u.remoteNotes.length ? u.remoteNotes : @"有新版本可用。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"发现新版本 %@", u.remoteVersion]
                                                                 message:msg
                                                          preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"更新" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act) {
        [[LCDUpdater shared] downloadAndInstall];
    }]];
    [[self topPresenter] presentViewController:a animated:YES completion:nil];
}

- (void)updateInstalled {
    // 设置页打开时由设置页弹；否则这里弹
    if (_root.presentedViewController) return;
    [self showAlertTitle:@"更新完成"
                 message:[NSString stringWithFormat:@"已更新到 %@。请完全关闭 LiveContainer 后重新打开，新版本即生效。", [LCDUpdater shared].remoteVersion]];
}

- (void)showAlertTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"知道了" style:UIAlertActionStyleDefault handler:nil]];
    [[self topPresenter] presentViewController:a animated:YES completion:nil];
}

- (void)launchApp:(LCDAppItem *)item {
    if (!item.relativeBundlePath.length) return;
    _restoreDesktop = _root.desktopVisible;
    [_root setDesktopVisible:NO animated:NO];
    NSString *encoded = [item.relativeBundlePath stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSString *urlStr = [NSString stringWithFormat:@"livecontainer://livecontainer-launch?bundle-name=%@", encoded];
    LCDLog(@"launch: %@", urlStr);
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:urlStr] options:@{} completionHandler:^(BOOL ok) {
        LCDLog(@"launch: openURL ok=%d", ok);
    }];
}
@end

// MARK: - 入口

__attribute__((constructor))
static void LCDDesktopInit(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[LCDManager shared] start];
    });
}

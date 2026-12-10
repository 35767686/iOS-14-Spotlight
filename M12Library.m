// M12Library - iOS 14 tarzi Uygulama Kitapligi
// Uygulamalar LSApplicationWorkspace'ten okunur, kategorilere ayrilir; her kategori 2x2 ikonlu bir kart.
// Son ana ekran sayfasindayken sag kenardan sola kaydirinca acilir; ana tus / "Ana Ekran" dugmesi / saga kaydirma kapatir.
#import "M12Library.h"
#import <objc/runtime.h>
#import <objc/message.h>

static __weak M12Library *gLib;
static UIScrollView *M12FindIconScroll(UIView *root, int depth);
static NSArray<UIView *> *gHome;     // kitaplik aciKken gizlenen ana ekran gorunumleri (ikonlar, dock, sayfa noktalari)
static NSInteger gHomePages = 2;
static BOOL gInteractive;
static const void *kAppKey = &kAppKey;
static const void *kGroupKey = &kGroupKey;

#pragma mark - Ana ekrani gizle / goster

static void M12CollectHome(UIView *v, int depth, NSMutableArray *out) {
    if (depth > 8) return;
    for (UIView *sub in v.subviews) {
        if ([sub isKindOfClass:[M12Library class]]) continue;
        NSString *n = NSStringFromClass([sub class]);
        if ([n containsString:@"IconScrollView"] || [n containsString:@"DockView"] || [n containsString:@"PageControl"]) {
            [out addObject:sub];
            continue;
        }
        M12CollectHome(sub, depth + 1, out);
    }
}

static void M12SetHomeAlpha(CGFloat a) {
    for (UIView *v in gHome) v.alpha = a;
}

static void M12RestoreHome(BOOL animated) {
    NSArray *home = gHome;
    gHome = nil;
    if (!home.count) return;
    void (^restore)(void) = ^{ for (UIView *v in home) v.alpha = 1.0; };
    if (animated) [UIView animateWithDuration:0.25 animations:restore];
    else restore();
}

#pragma mark - Veri

@interface M12LibApp : NSObject
@property (nonatomic, copy) NSString *bid;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *cat;
@property (nonatomic, strong) UIImage *icon;
@property (nonatomic, strong) NSDate *date;
@end
@implementation M12LibApp
@end

@interface M12LibGroup : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) NSMutableArray<M12LibApp *> *apps;
@end
@implementation M12LibGroup
@end

static id M12PV(id obj, NSString *key) {
    if (!obj) return nil;
    @try { return [obj valueForKey:key]; } @catch (NSException *e) { return nil; }
}

static NSString *M12CatFromKey(NSString *k) {
    NSString *s = k.lowercaseString;
#define HAS(x) ([s rangeOfString:x].location != NSNotFound)
    if (HAS(@"social")) return @"Sosyal";
    if (HAS(@"games")) return @"Oyunlar";
    if (HAS(@"utilit") || HAS(@"developer")) return @"Yardımcı Programlar";
    if (HAS(@"productiv") || HAS(@"business") || HAS(@"finance")) return @"Üretkenlik ve Finans";
    if (HAS(@"photo") || HAS(@"graphics")) return @"Yaratıcılık";
    if (HAS(@"entertain") || HAS(@"music") || HAS(@"video")) return @"Eğlence";
    if (HAS(@"travel") || HAS(@"navigation") || HAS(@"weather")) return @"Seyahat";
    if (HAS(@"shopping") || HAS(@"food") || HAS(@"lifestyle")) return @"Alışveriş ve Yemek";
    if (HAS(@"health") || HAS(@"medical") || HAS(@"sports")) return @"Sağlık ve Fitness";
    if (HAS(@"education") || HAS(@"reference") || HAS(@"book") || HAS(@"news") || HAS(@"magazine")) return @"Bilgi ve Okuma";
#undef HAS
    return nil;
}

static NSString *M12CatFromBundle(NSString *bid) {
    static NSDictionary *t;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        t = @{
            @"com.apple.MobileSMS": @"Sosyal", @"com.apple.facetime": @"Sosyal", @"com.apple.mobilephone": @"Sosyal",
            @"com.apple.mobilesafari": @"Yardımcı Programlar", @"com.apple.calculator": @"Yardımcı Programlar",
            @"com.apple.compass": @"Yardımcı Programlar", @"com.apple.Measure": @"Yardımcı Programlar",
            @"com.apple.mobiletimer": @"Yardımcı Programlar", @"com.apple.Preferences": @"Yardımcı Programlar",
            @"com.apple.VoiceMemos": @"Yardımcı Programlar", @"com.saurik.Cydia": @"Yardımcı Programlar",
            @"org.coolstar.SileoStore": @"Yardımcı Programlar", @"xyz.willy.Zebra": @"Yardımcı Programlar",
            @"com.tigisoftware.Filza": @"Yardımcı Programlar",
            @"com.apple.mobilemail": @"Üretkenlik ve Finans", @"com.apple.mobilecal": @"Üretkenlik ve Finans",
            @"com.apple.reminders": @"Üretkenlik ve Finans", @"com.apple.mobilenotes": @"Üretkenlik ve Finans",
            @"com.apple.stocks": @"Üretkenlik ve Finans", @"com.apple.Passbook": @"Üretkenlik ve Finans",
            @"com.apple.DocumentsApp": @"Üretkenlik ve Finans",
            @"com.apple.camera": @"Yaratıcılık", @"com.apple.mobileslideshow": @"Yaratıcılık", @"com.apple.Music": @"Eğlence",
            @"com.apple.videos": @"Eğlence", @"com.apple.podcasts": @"Eğlence", @"com.apple.tv": @"Eğlence",
            @"com.apple.MobileStore": @"Eğlence", @"com.apple.AppStore": @"Eğlence",
            @"com.apple.Maps": @"Seyahat", @"com.apple.weather": @"Seyahat",
            @"com.apple.Health": @"Sağlık ve Fitness",
            @"com.apple.iBooks": @"Bilgi ve Okuma", @"com.apple.News": @"Bilgi ve Okuma",
        };
    });
    return t[bid];
}

static NSArray<M12LibApp *> *M12LoadApps(void) {
    Class wsC = NSClassFromString(@"LSApplicationWorkspace");
    SEL dw = NSSelectorFromString(@"defaultWorkspace");
    id ws = (wsC && [wsC respondsToSelector:dw]) ? ((id (*)(id, SEL))objc_msgSend)(wsC, dw) : nil;
    SEL sa = NSSelectorFromString(@"allInstalledApplications");
    NSArray *all = (ws && [ws respondsToSelector:sa]) ? ((id (*)(id, SEL))objc_msgSend)(ws, sa) : nil;

    Class icC = NSClassFromString(@"SBIconController");
    id ic = (icC && [icC respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)(icC, @selector(sharedInstance)) : nil;
    SEL modelSel = NSSelectorFromString(@"model");
    id model = (ic && [ic respondsToSelector:modelSel]) ? ((id (*)(id, SEL))objc_msgSend)(ic, modelSel) : nil;
    SEL leafSel = NSSelectorFromString(@"leafIconForIdentifier:");
    SEL visSel = NSSelectorFromString(@"isIconVisible:");
    SEL genSel = NSSelectorFromString(@"generateIconImage:");
    SEL appIconSel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    SEL infoSel = NSSelectorFromString(@"objectForInfoDictionaryKey:ofClass:");
    CGFloat scale = [UIScreen mainScreen].scale;

    NSMutableArray<M12LibApp *> *out = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (id proxy in all) {
        NSString *bid = M12PV(proxy, @"applicationIdentifier");
        if (![bid isKindOfClass:[NSString class]] || !bid.length || [seen containsObject:bid]) continue;
        id leaf = (model && [model respondsToSelector:leafSel]) ? ((id (*)(id, SEL, id))objc_msgSend)(model, leafSel, bid) : nil;
        if (model && [model respondsToSelector:leafSel] && !leaf) continue;   // ana ekranda gorunmeyen / gizli uygulama
        if (leaf && [model respondsToSelector:visSel] && !((BOOL (*)(id, SEL, id))objc_msgSend)(model, visSel, leaf)) continue;

        UIImage *img = nil;
        if (leaf && [leaf respondsToSelector:genSel]) img = ((id (*)(id, SEL, int))objc_msgSend)(leaf, genSel, 2);
        if (![img isKindOfClass:[UIImage class]] && [UIImage respondsToSelector:appIconSel]) {
            img = ((id (*)(id, SEL, id, int, CGFloat))objc_msgSend)([UIImage class], appIconSel, bid, 2, scale);
        }
        if (![img isKindOfClass:[UIImage class]]) continue;

        NSString *name = M12PV(proxy, @"localizedName");
        if (![name isKindOfClass:[NSString class]] || !name.length) name = bid;

        NSString *cat = M12CatFromBundle(bid);
        if (!cat && [proxy respondsToSelector:infoSel]) {
            id key = ((id (*)(id, SEL, id, Class))objc_msgSend)(proxy, infoSel, @"LSApplicationCategoryType", [NSString class]);
            if ([key isKindOfClass:[NSString class]]) cat = M12CatFromKey(key);
        }
        if (!cat) cat = @"Diğer";

        NSDate *date = nil;
        for (NSString *dk in @[@"registrationDate", @"installDate", @"dateInstalled"]) {
            id dv = M12PV(proxy, dk);
            if ([dv isKindOfClass:[NSDate class]]) { date = dv; break; }
        }
        BOOL userApp = [[M12PV(proxy, @"applicationType") description] isEqualToString:@"User"];

        M12LibApp *a = [[M12LibApp alloc] init];
        a.bid = bid; a.name = name; a.cat = cat; a.icon = img;
        a.date = date ?: (userApp ? [NSDate dateWithTimeIntervalSince1970:1] : [NSDate dateWithTimeIntervalSince1970:0]);
        [out addObject:a];
        [seen addObject:bid];
    }
    return out;
}

// iOS 14'teki iki ust kart: "Oneriler" ve "Son Eklenenler"
static NSArray<M12LibGroup *> *M12TopGroups(NSArray<M12LibApp *> *apps) {
    NSMutableArray *out = [NSMutableArray array];

    NSArray *fav = @[@"com.apple.MobileSMS", @"com.apple.mobilesafari", @"com.apple.camera", @"com.apple.mobileslideshow",
                     @"com.apple.mobilephone", @"com.apple.Music", @"com.apple.mobilemail", @"com.apple.Preferences"];
    NSMutableArray<M12LibApp *> *sug = [NSMutableArray array];
    for (NSString *b in fav) {
        for (M12LibApp *a in apps) if ([a.bid isEqualToString:b]) { [sug addObject:a]; break; }
        if (sug.count == 4) break;
    }
    for (M12LibApp *a in apps) { if (sug.count >= 4) break; if (![sug containsObject:a]) [sug addObject:a]; }
    if (sug.count) {
        M12LibGroup *g = [[M12LibGroup alloc] init];
        g.title = @"Öneriler"; g.apps = sug;
        [out addObject:g];
    }

    NSArray *byDate = [apps sortedArrayUsingComparator:^NSComparisonResult(M12LibApp *x, M12LibApp *y) {
        return [y.date compare:x.date];
    }];
    NSMutableArray<M12LibApp *> *rec = [NSMutableArray array];
    for (M12LibApp *a in byDate) { if (rec.count >= 4) break; [rec addObject:a]; }
    if (rec.count) {
        M12LibGroup *g = [[M12LibGroup alloc] init];
        g.title = @"Son Eklenenler"; g.apps = rec;
        [out addObject:g];
    }
    return out;
}

static NSArray<M12LibGroup *> *M12MakeGroups(NSArray<M12LibApp *> *apps) {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (M12LibApp *a in apps) {
        M12LibGroup *g = d[a.cat];
        if (!g) { g = [[M12LibGroup alloc] init]; g.title = a.cat; g.apps = [NSMutableArray array]; d[a.cat] = g; }
        [g.apps addObject:a];
    }
    NSMutableArray *out = [NSMutableArray array];
    NSArray *order = @[@"Sosyal", @"Yardımcı Programlar", @"Üretkenlik ve Finans", @"Eğlence", @"Yaratıcılık", @"Seyahat",
                       @"Alışveriş ve Yemek", @"Sağlık ve Fitness", @"Bilgi ve Okuma", @"Oyunlar", @"Diğer"];
    for (NSString *t in order) {
        M12LibGroup *g = d[t];
        if (!g) continue;
        [g.apps sortUsingComparator:^NSComparisonResult(M12LibApp *x, M12LibApp *y) {
            return [x.name localizedStandardCompare:y.name];
        }];
        [out addObject:g];
    }
    return out;
}

// Ana ekran duvar kagidi (varsa): kitapligin arka plani gercek duvar kagidinin bulaniklastirilmis hali olur
static UIImage *M12FindImage(UIView *v, int depth) {
    if (depth > 4 || !v) return nil;
    for (UIView *s in v.subviews) {
        if ([s isKindOfClass:[UIImageView class]]) {
            UIImage *im = ((UIImageView *)s).image;
            if (im && im.size.width > 200 && im.size.height > 300) return im;
        }
        UIImage *r = M12FindImage(s, depth + 1);
        if (r) return r;
    }
    return nil;
}

static UIImage *M12WallpaperImage(void) {
    Class wc = NSClassFromString(@"SBWallpaperController");
    id c = (wc && [wc respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)(wc, @selector(sharedInstance)) : nil;
    if (!c) return nil;
    for (NSString *vk in @[@"homescreenWallpaperView", @"_homescreenWallpaperView", @"sharedWallpaperView", @"_sharedWallpaperView"]) {
        id wv = M12PV(c, vk);
        if (![wv isKindOfClass:[UIView class]]) continue;
        for (NSString *ik in @[@"wallpaperImage", @"image", @"_wallpaperImage", @"displayedImage"]) {
            id im = M12PV(wv, ik);
            if ([im isKindOfClass:[UIImage class]]) return im;
        }
        UIImage *im2 = M12FindImage((UIView *)wv, 0);
        if (im2) return im2;
    }
    return nil;
}

static UIImage *M12MagnifierImage(CGFloat sz, UIColor *c) {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(sz, sz), NO, 0);
    CGContextRef x = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(x, c.CGColor);
    CGContextSetLineWidth(x, sz * 0.11);
    CGContextSetLineCap(x, kCGLineCapRound);
    CGFloat r = sz * 0.30, cx = sz * 0.10 + r, cy = sz * 0.10 + r;
    CGContextStrokeEllipseInRect(x, CGRectMake(cx - r, cy - r, r * 2, r * 2));
    CGContextMoveToPoint(x, cx + r * 0.72, cy + r * 0.72);
    CGContextAddLineToPoint(x, sz * 0.90, sz * 0.90);
    CGContextStrokePath(x);
    UIImage *im = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return im;
}

static void M12Launch(NSString *bid) {
    UIApplication *app = [UIApplication sharedApplication];
    SEL s = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
    if ([app respondsToSelector:s]) ((void (*)(id, SEL, id, BOOL))objc_msgSend)(app, s, bid, NO);
}

// iOS 14'teki gibi renk kaymasiz (siyah/beyaz tint'siz) bulaniklik. Ozel sinif yoksa Regular'a duser.
static UIVisualEffect *M12CustomBlur(CGFloat radius, UIColor *tint, CGFloat tintAlpha, CGFloat sat, UIBlurEffectStyle fallback) {
    Class c = NSClassFromString(@"_UICustomBlurEffect");
    if (c) {
        @try {
            id e = [[c alloc] init];
            [e setValue:@(radius) forKey:@"blurRadius"];
            [e setValue:@(1.0) forKey:@"scale"];
            [e setValue:@(sat) forKey:@"saturationDeltaFactor"];
            if (tint) {
                [e setValue:tint forKey:@"colorTint"];
                [e setValue:@(tintAlpha) forKey:@"colorTintAlpha"];
            }
            if ([e isKindOfClass:[UIVisualEffect class]]) return e;
        } @catch (NSException *x) {}
    }
    return [UIBlurEffect effectWithStyle:fallback];
}

static BOOL M12IsCustomBlur(UIVisualEffect *e) {
    Class c = NSClassFromString(@"_UICustomBlurEffect");
    return c && [e isKindOfClass:c];
}

// Kart/ikon konumundan acilan gorunumun baslangic donusumu (zoom-from-source)
static CGAffineTransform M12FromRect(CGRect s, UIView *target) {
    CGSize ts = target.bounds.size;
    CGPoint tc = target.center;
    CGFloat sx = MAX(s.size.width, 1) / MAX(ts.width, 1), sy = MAX(s.size.height, 1) / MAX(ts.height, 1);
    return CGAffineTransformConcat(CGAffineTransformMakeScale(sx, sy),
                                   CGAffineTransformMakeTranslation(CGRectGetMidX(s) - tc.x, CGRectGetMidY(s) - tc.y));
}

#pragma mark - Arama listesi hucresi

@interface M12LibCell : UITableViewCell
@property (nonatomic, strong) UIImageView *iconView;
@end
@implementation M12LibCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.backgroundColor = [UIColor clearColor];
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _iconView = [[UIImageView alloc] init];
        _iconView.layer.cornerRadius = 10;
        _iconView.layer.masksToBounds = YES;
        [self.contentView addSubview:_iconView];
        self.textLabel.textColor = [UIColor whiteColor];
        self.textLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
    }
    return self;
}
- (void)setHighlighted:(BOOL)h animated:(BOOL)a {
    [super setHighlighted:h animated:a];
    [UIView animateWithDuration:0.12 animations:^{ self.contentView.alpha = h ? 0.55 : 1.0; }];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat h = self.contentView.bounds.size.height;
    _iconView.frame = CGRectMake(20, (h - 44) / 2, 44, 44);
    self.textLabel.frame = CGRectMake(76, 0, self.contentView.bounds.size.width - 92, h);
}
@end

#pragma mark - Kitaplik

@interface M12Library () <UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate, UIGestureRecognizerDelegate>
@end

@implementation M12Library {
    UIVisualEffectView *_blur;
    UIScrollView *_scroll;
    UITextField *_search;
    UIButton *_cancel;
    UITableView *_table;
    UIView *_dots;
    UIView *_hint;
    UIView *_popupCard;
    CGRect _popupSrc;
    UIView *_popup;
    NSArray<M12LibApp *> *_apps;
    NSArray<M12LibGroup *> *_groups;
    NSArray<M12LibApp *> *_filtered;
    NSArray<NSString *> *_letters;
    NSArray<NSArray<M12LibApp *> *> *_sections;
    CGFloat _builtWidth;
    BOOL _searching;
}

+ (BOOL)isOpen { return gLib != nil; }

+ (void)beginInteractiveInWindow:(UIWindow *)window {
    if (!window || gLib) return;
    CGRect wb = window.bounds;
    UIScrollView *sv = M12FindIconScroll(window, 0);
    gHomePages = (sv && sv.bounds.size.width > 1) ? MAX(1, lround(sv.contentSize.width / sv.bounds.size.width)) : 2;
    NSMutableArray *home = [NSMutableArray array];
    M12CollectHome(window, 0, home);
    gHome = home;
    M12Library *l = [[M12Library alloc] initWithFrame:CGRectOffset(wb, wb.size.width, 0)];
    gLib = l;
    gInteractive = YES;
    [window addSubview:l];
    [l reload];
}

// p: 0 (kapali) .. 1 (acik); parmagi izler, ana ekran ikonlari solar
+ (void)updateInteractive:(CGFloat)p {
    M12Library *l = gLib;
    if (!l || !gInteractive) return;
    p = MIN(MAX(p, 0), 1);
    CGFloat W = l.superview.bounds.size.width;
    l.frame = CGRectMake(W * (1 - p), 0, W, l.superview.bounds.size.height);
    M12SetHomeAlpha(1 - p);
}

+ (void)endInteractive:(BOOL)complete {
    M12Library *l = gLib;
    if (!l || !gInteractive) return;
    gInteractive = NO;
    CGRect full = l.superview.bounds;
    if (complete) {
        [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.92 initialSpringVelocity:0.3 options:UIViewAnimationOptionAllowUserInteraction animations:^{
            l.frame = full;
            M12SetHomeAlpha(0);
        } completion:nil];
        UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [g impactOccurred];
    } else {
        gLib = nil;
        M12RestoreHome(YES);
        [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            l.frame = CGRectOffset(full, full.size.width, 0);
        } completion:^(BOOL f) { [l removeFromSuperview]; }];
    }
}

+ (void)presentInWindow:(UIWindow *)window {
    [self beginInteractiveInWindow:window];
    [self endInteractive:YES];
}

+ (void)closeIfOpen {
    M12Library *l = gLib;
    if (!l) return;
    gLib = nil;
    gInteractive = NO;
    [l endEditing:YES];
    M12RestoreHome(YES);
    [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        l.frame = CGRectOffset(l.frame, l.bounds.size.width, 0);
    } completion:^(BOOL f) { [l removeFromSuperview]; }];
}

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        // iOS 14 gorunumu: ana ekran ikonlari gizlenir, arkada yalnizca duvar kagidi canli olarak bulaniklasir
        self.backgroundColor = [UIColor clearColor];
        _blur = [[UIVisualEffectView alloc] initWithEffect:M12CustomBlur(30, nil, 0, 1.6, UIBlurEffectStyleRegular)];
        _blur.frame = self.bounds;
        _blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_blur];

        _scroll = [[UIScrollView alloc] init];
        _scroll.alwaysBounceVertical = YES;
        _scroll.showsVerticalScrollIndicator = NO;
        _scroll.delegate = self;
        [self addSubview:_scroll];

        _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
        _table.backgroundColor = [UIColor clearColor];
        _table.separatorColor = [UIColor colorWithWhite:1 alpha:0.12];
        _table.dataSource = self;
        _table.delegate = self;
        _table.rowHeight = 60;
        _table.hidden = YES;
        _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
        _table.contentInset = UIEdgeInsetsMake(0, 0, 300, 0);
        [self addSubview:_table];

        _search = [[UITextField alloc] init];
        _search.backgroundColor = [UIColor colorWithWhite:1 alpha:0.22];
        _search.layer.cornerRadius = 11;
        _search.textColor = [UIColor whiteColor];
        _search.tintColor = [UIColor whiteColor];
        _search.font = [UIFont systemFontOfSize:17];
        _search.autocorrectionType = UITextAutocorrectionTypeNo;
        _search.autocapitalizationType = UITextAutocapitalizationTypeNone;
        _search.returnKeyType = UIReturnKeySearch;
        _search.clearButtonMode = UITextFieldViewModeWhileEditing;
        _search.keyboardAppearance = UIKeyboardAppearanceDark;
        _search.delegate = self;
        [self updatePlaceholder];
        _search.textAlignment = NSTextAlignmentCenter;
        [_search addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged];
        [self addSubview:_search];

        _cancel = [UIButton buttonWithType:UIButtonTypeSystem];
        [_cancel setTitle:@"İptal" forState:UIControlStateNormal];
        [_cancel setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        _cancel.hidden = YES;
        [_cancel addTarget:self action:@selector(cancelSearch) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_cancel];

        _dots = [[UIView alloc] init];
        _dots.userInteractionEnabled = NO;
        [self addSubview:_dots];

        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panClose:)];
        pan.delegate = self;
        [self addGestureRecognizer:pan];
    }
    return self;
}

// iOS 14: durgunken ortada buyutec + "Uygulama Kitapligi"; dokununca solda buyutec + ayni yazi
- (void)updatePlaceholder {
    UIColor *dim = [UIColor colorWithWhite:1 alpha:0.62];
    UIImageView *mag = [[UIImageView alloc] initWithImage:M12MagnifierImage(16, dim)];
    mag.contentMode = UIViewContentModeCenter;
    mag.frame = CGRectMake(0, 0, 30, 16);
    _search.leftView = mag;
    _search.leftViewMode = UITextFieldViewModeWhileEditing;
    _search.attributedPlaceholder = _searching ?
        [[NSAttributedString alloc] initWithString:@"Uygulama Kitaplığı"
                                        attributes:@{NSForegroundColorAttributeName: dim, NSFontAttributeName: [UIFont systemFontOfSize:17]}] :
        [[NSAttributedString alloc] initWithString:@""];

    if (!_hint) {
        _hint = [[UIView alloc] init];
        _hint.userInteractionEnabled = NO;
        UIImageView *ic = [[UIImageView alloc] initWithImage:M12MagnifierImage(16, dim)];
        ic.frame = CGRectMake(0, 3, 16, 16);
        UILabel *l = [[UILabel alloc] init];
        l.text = @"Uygulama Kitaplığı";
        l.textColor = dim;
        l.font = [UIFont systemFontOfSize:17];
        [l sizeToFit];
        l.frame = CGRectMake(22, 0, l.bounds.size.width, 22);
        _hint.bounds = CGRectMake(0, 0, 22 + l.bounds.size.width, 22);
        [_hint addSubview:ic];
        [_hint addSubview:l];
        [self addSubview:_hint];
    }
}

- (void)reload {
    _apps = M12LoadApps();
    _groups = [M12TopGroups(_apps) arrayByAddingObjectsFromArray:M12MakeGroups(_apps)];
    _filtered = [_apps sortedArrayUsingComparator:^NSComparisonResult(M12LibApp *x, M12LibApp *y) { return [x.name localizedStandardCompare:y.name]; }];
    [self rebuildSections];
    _builtWidth = 0;
    [self setNeedsLayout];
    [_table reloadData];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat top = MAX(self.safeAreaInsets.top, 20);
    CGFloat cancelW = _searching ? 64 : 0;
    _search.frame = CGRectMake(16, top + 8, W - 32 - cancelW, 38);
    _cancel.frame = CGRectMake(W - 16 - 60, top + 8, 60, 38);
    _scroll.frame = CGRectMake(0, top + 58, W, H - top - 58);
    _table.frame = _scroll.frame;
    [self layoutDots];
    _hint.center = CGPointMake(CGRectGetMidX(_search.frame), CGRectGetMidY(_search.frame));
    [self bringSubviewToFront:_hint];
    if (fabs(_builtWidth - W) > 0.5 && !_searching) [self buildCards];
}

// iOS 14'teki gibi: ana ekran sayfalari noktalar, son (vurgulu) nokta Uygulama Kitapligi
- (void)layoutDots {
    for (UIView *v in [_dots.subviews copy]) [v removeFromSuperview];
    NSInteger n = MAX(gHomePages, 1) + 1;
    CGFloat d = 7, gap = 9;
    CGFloat total = n * d + (n - 1) * gap;
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat bottom = 0;
    if ([self respondsToSelector:@selector(safeAreaInsets)]) bottom = self.safeAreaInsets.bottom;
    _dots.frame = CGRectMake((W - total) / 2, H - bottom - 34, total, d);
    _dots.hidden = _searching;
    for (NSInteger i = 0; i < n; i++) {
        UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(i * (d + gap), 0, d, d)];
        dot.layer.cornerRadius = d / 2;
        dot.backgroundColor = [UIColor colorWithWhite:1 alpha:(i == n - 1 ? 0.95 : 0.35)];
        [_dots addSubview:dot];
    }
}

#pragma mark Kartlar

- (UIButton *)iconButton:(M12LibApp *)a frame:(CGRect)f {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = f;
    [b setImage:a.icon forState:UIControlStateNormal];
    b.imageView.contentMode = UIViewContentModeScaleAspectFit;
    b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentFill;
    b.contentVerticalAlignment = UIControlContentVerticalAlignmentFill;
    b.layer.cornerRadius = f.size.width * 0.225;
    b.layer.masksToBounds = YES;
    objc_setAssociatedObject(b, kAppKey, a, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [b addTarget:self action:@selector(appTapped:) forControlEvents:UIControlEventTouchUpInside];
    [b addTarget:self action:@selector(iconDown:) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [b addTarget:self action:@selector(iconUp:) forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    return b;
}

- (void)buildCards {
    for (UIView *v in [_scroll.subviews copy]) [v removeFromSuperview];
    CGFloat W = self.bounds.size.width;
    _builtWidth = W;
    CGFloat m = 20, gap = 16;
    CGFloat cw = floor((W - 2 * m - gap) / 2.0);
    CGFloat pad = 12;
    CGFloat cell = floor((cw - 3 * pad) / 2.0);
    CGFloat rowH = cw + 30 + gap;

    if (!_groups.count) {
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(m, 40, W - 2 * m, 60)];
        l.text = @"Uygulama bulunamadı";
        l.textColor = [UIColor colorWithWhite:1 alpha:0.7];
        l.textAlignment = NSTextAlignmentCenter;
        [_scroll addSubview:l];
        return;
    }

    for (NSUInteger i = 0; i < _groups.count; i++) {
        M12LibGroup *g = _groups[i];
        CGFloat x = m + (i % 2) * (cw + gap);
        CGFloat y = (i / 2) * rowH + 8;

        // yari saydam buzlu plaka (iOS 14 kartlari): plaka soluk, ikonlar tam opak
        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(x, y, cw, cw)];
        card.layer.cornerRadius = 22;
        card.layer.masksToBounds = YES;
        [_scroll addSubview:card];
        UIVisualEffect *pe = M12CustomBlur(22, [UIColor whiteColor], 0.20, 1.4, UIBlurEffectStyleExtraLight);
        UIVisualEffectView *plate = [[UIVisualEffectView alloc] initWithEffect:pe];
        plate.frame = card.bounds;
        plate.alpha = M12IsCustomBlur(pe) ? 1.0 : 0.42;
        [card addSubview:plate];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(cardTapped:)];
        [card addGestureRecognizer:tap];
        objc_setAssociatedObject(card, kGroupKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        NSUInteger big = g.apps.count <= 4 ? g.apps.count : 3;
        for (NSUInteger j = 0; j < big; j++) {
            CGRect f = CGRectMake(pad + (j % 2) * (cell + pad), pad + (j / 2) * (cell + pad), cell, cell);
            [card addSubview:[self iconButton:g.apps[j] frame:f]];
        }
        if (g.apps.count > 4 && ![g.title isEqualToString:@"Öneriler"] && ![g.title isEqualToString:@"Son Eklenenler"]) {   // kalanlar: 2x2 mini ikon kumesi
            CGRect cf = CGRectMake(pad + (cell + pad), pad + (cell + pad), cell, cell);
            CGFloat mini = floor((cell - 6) / 2.0);
            for (NSUInteger k = 0; k < 4 && 3 + k < g.apps.count; k++) {
                CGRect f = CGRectMake(cf.origin.x + (k % 2) * (mini + 6), cf.origin.y + (k / 2) * (mini + 6), mini, mini);
                UIImageView *iv = [[UIImageView alloc] initWithImage:g.apps[3 + k].icon];
                iv.frame = f;
                iv.layer.cornerRadius = mini * 0.225;
                iv.layer.masksToBounds = YES;
                [card addSubview:iv];
            }
            UIView *hit = [[UIView alloc] initWithFrame:cf];   // kumeye dokununca kategori acilir
            UITapGestureRecognizer *t2 = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(clusterTapped:)];
            [hit addGestureRecognizer:t2];
            objc_setAssociatedObject(hit, kGroupKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [card addSubview:hit];
        }

        UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(x + 6, y + cw + 5, cw - 6, 16)];
        t.text = g.title;
        t.textColor = [UIColor colorWithWhite:1 alpha:0.85];
        t.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        t.textAlignment = NSTextAlignmentLeft;
        t.lineBreakMode = NSLineBreakByTruncatingTail;
        [_scroll addSubview:t];
    }
    NSUInteger rows = (_groups.count + 1) / 2;
    _scroll.contentSize = CGSizeMake(W, rows * rowH + 80);
}

#pragma mark Dokunma + uygulama acma animasyonlari

- (void)iconDown:(UIButton *)b {
    [UIView animateWithDuration:0.12 delay:0 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{
        b.transform = CGAffineTransformMakeScale(0.9, 0.9);
        b.alpha = 0.75;
    } completion:nil];
}

- (void)iconUp:(UIButton *)b {
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.55 initialSpringVelocity:0.6 options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState animations:^{
        b.transform = CGAffineTransformIdentity;
        b.alpha = 1.0;
    } completion:nil];
}

- (void)appTapped:(UIButton *)b {
    M12LibApp *a = objc_getAssociatedObject(b, kAppKey);
    if (!a) return;
    [self launchApp:a fromView:b];
}

// iOS 14'teki gibi: ikon tikladigin yerden buyuyerek ekrani kaplar, kitaplik solar, uygulama acilir
- (void)launchApp:(M12LibApp *)a fromView:(UIView *)src {
    if (gLib != self) return;   // zaten kapaniyor
    M12Launch(a.bid);
    gLib = nil;
    gInteractive = NO;
    [self endEditing:YES];

    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGRect r = (src && src.superview) ? [src.superview convertRect:src.frame toView:self]
                                      : CGRectMake(W / 2 - 30, H / 2 - 30, 60, 60);
    UIImageView *z = [[UIImageView alloc] initWithImage:a.icon];
    z.frame = r;
    z.layer.cornerRadius = r.size.width * 0.225;
    z.layer.masksToBounds = YES;
    [self addSubview:z];

    CGFloat sc = MAX(W, H) / MAX(r.size.width, 1) * 1.3;
    [UIView animateWithDuration:0.5 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        z.transform = CGAffineTransformMakeScale(sc, sc);
        z.center = CGPointMake(W / 2, H / 2);
        self->_scroll.transform = CGAffineTransformMakeScale(0.94, 0.94);
        self->_dots.alpha = 0;
    } completion:nil];
    [UIView animateWithDuration:0.28 delay:0.24 options:UIViewAnimationOptionCurveEaseOut animations:^{
        self.alpha = 0;
    } completion:^(BOOL f) {
        [self removeFromSuperview];
        M12RestoreHome(NO);
    }];
}

- (void)cardTapped:(UITapGestureRecognizer *)g {
    M12LibGroup *grp = objc_getAssociatedObject(g.view, kGroupKey);
    if (grp) [self showPopup:grp fromView:g.view];
}

- (void)clusterTapped:(UITapGestureRecognizer *)g {
    M12LibGroup *grp = objc_getAssociatedObject(g.view, kGroupKey);
    if (grp) [self showPopup:grp fromView:g.view];
}

#pragma mark Kategori popup'i (kartin icinden buyuyerek acilir)

- (void)showPopup:(M12LibGroup *)g fromView:(UIView *)src {
    [_popup removeFromSuperview];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    UIView *shade = [[UIView alloc] initWithFrame:self.bounds];
    shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.0];
    shade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [shade addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissPopup)]];
    [self addSubview:shade];
    _popup = shade;

    CGFloat cw = W - 40;
    NSInteger cols = 4;
    CGFloat gap = 14, icon = floor((cw - (cols + 1) * gap) / cols);
    CGFloat itemH = icon + 22;
    NSInteger rows = (g.apps.count + cols - 1) / cols;
    CGFloat contentH = 56 + rows * (itemH + gap) + gap;
    CGFloat ch = MIN(contentH, H - 140);
    UIVisualEffectView *card = [[UIVisualEffectView alloc] initWithEffect:M12CustomBlur(30, [UIColor whiteColor], 0.16, 1.5, UIBlurEffectStyleDark)];
    card.frame = CGRectMake(20, (H - ch) / 2, cw, ch);
    card.layer.cornerRadius = 32;
    card.layer.masksToBounds = YES;
    [shade addSubview:card];
    _popupCard = card;

    UILabel *t = [[UILabel alloc] initWithFrame:CGRectMake(20, 14, cw - 40, 28)];
    t.text = g.title;
    t.textColor = [UIColor whiteColor];
    t.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
    [card.contentView addSubview:t];

    UIScrollView *sv = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 52, cw, ch - 52)];
    sv.contentSize = CGSizeMake(cw, rows * (itemH + gap) + gap);
    [card.contentView addSubview:sv];
    NSMutableArray<UIView *> *items = [NSMutableArray array];
    for (NSUInteger i = 0; i < g.apps.count; i++) {
        M12LibApp *a = g.apps[i];
        CGFloat x = gap + (i % cols) * (icon + gap), y = gap + (i / cols) * (itemH + gap);
        UIButton *ib = [self iconButton:a frame:CGRectMake(x, y, icon, icon)];
        [sv addSubview:ib];
        UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(x - 6, y + icon + 3, icon + 12, 16)];
        l.text = a.name;
        l.textColor = [UIColor colorWithWhite:1 alpha:0.92];
        l.font = [UIFont systemFontOfSize:11];
        l.textAlignment = NSTextAlignmentCenter;
        l.adjustsFontSizeToFitWidth = YES;
        l.minimumScaleFactor = 0.7;
        [sv addSubview:l];
        ib.alpha = 0; l.alpha = 0;
        ib.transform = CGAffineTransformMakeScale(0.5, 0.5);
        [items addObject:ib]; [items addObject:l];
    }

    CGRect sr = (src && src.superview) ? [src.superview convertRect:src.frame toView:self] : CGRectMake(W / 2 - 40, H / 2 - 40, 80, 80);
    _popupSrc = sr;
    card.transform = M12FromRect(sr, card);
    card.alpha = 0.2;
    [UIView animateWithDuration:0.45 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0.3 options:0 animations:^{
        card.transform = CGAffineTransformIdentity;
        card.alpha = 1;
        shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.10];
    } completion:nil];
    for (NSUInteger i = 0; i < items.count; i += 2) {
        UIView *ib = items[i], *lab = items[i + 1];
        NSTimeInterval d = 0.06 + 0.018 * (i / 2);
        [UIView animateWithDuration:0.4 delay:d usingSpringWithDamping:0.7 initialSpringVelocity:0.5 options:UIViewAnimationOptionAllowUserInteraction animations:^{
            ib.alpha = 1; ib.transform = CGAffineTransformIdentity; lab.alpha = 1;
        } completion:nil];
    }
}

- (void)dismissPopup {
    UIView *p = _popup;
    UIView *card = _popupCard;
    _popup = nil;
    _popupCard = nil;
    if (!p) return;
    CGAffineTransform back = card ? M12FromRect(_popupSrc, card) : CGAffineTransformIdentity;
    [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseIn animations:^{
        card.transform = back;
        card.alpha = 0;
        p.backgroundColor = [UIColor colorWithWhite:0 alpha:0];
    } completion:^(BOOL f) { [p removeFromSuperview]; }];
}

#pragma mark Arama

// iOS 14: kitapligi asagi cekince alfabetik liste acilir
- (void)scrollViewDidEndDragging:(UIScrollView *)sv willDecelerate:(BOOL)decel {
    if (sv == _scroll && sv.contentOffset.y < -70 && !_searching) [_search becomeFirstResponder];
}

- (void)textFieldDidBeginEditing:(UITextField *)tf {
    if (_searching) return;
    _searching = YES;
    _search.textAlignment = NSTextAlignmentLeft;
    _cancel.hidden = NO;
    _cancel.alpha = 0;
    _table.hidden = NO;
    _table.alpha = 0;
    [self updatePlaceholder];
    [self searchChanged];
    [self setNeedsLayout];
    [UIView animateWithDuration:0.26 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
        [self layoutIfNeeded];
        self->_scroll.alpha = 0;
        self->_table.alpha = 1;
        self->_cancel.alpha = 1;
        self->_hint.alpha = 0;
        self->_dots.alpha = 0;
    } completion:^(BOOL f) { if (self->_searching) self->_scroll.hidden = YES; }];
}

- (void)cancelSearch {
    _search.text = @"";
    [_search resignFirstResponder];
    _searching = NO;
    _search.textAlignment = NSTextAlignmentCenter;
    _scroll.hidden = NO;
    [self updatePlaceholder];
    [self setNeedsLayout];
    [UIView animateWithDuration:0.26 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
        [self layoutIfNeeded];
        self->_scroll.alpha = 1;
        self->_table.alpha = 0;
        self->_cancel.alpha = 0;
        self->_hint.alpha = 1;
        self->_dots.alpha = 1;
    } completion:^(BOOL f) {
        if (!self->_searching) { self->_table.hidden = YES; self->_cancel.hidden = YES; }
    }];
}

- (BOOL)textFieldShouldReturn:(UITextField *)tf {
    [tf resignFirstResponder];
    return YES;
}

- (void)searchChanged {
    NSString *q = [_search.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSArray *base = [_apps sortedArrayUsingComparator:^NSComparisonResult(M12LibApp *x, M12LibApp *y) {
        return [x.name localizedStandardCompare:y.name];
    }];
    if (!q.length) { _filtered = base; }
    else {
        NSPredicate *p = [NSPredicate predicateWithBlock:^BOOL(M12LibApp *a, NSDictionary *b) {
            return [a.name rangeOfString:q options:(NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch)].location != NSNotFound;
        }];
        _filtered = [base filteredArrayUsingPredicate:p];
    }
    [self rebuildSections];
    [_table reloadData];
}

static NSString *M12Letter(NSString *name) {
    if (!name.length) return @"#";
    NSString *f = [[name substringToIndex:1] stringByFoldingWithOptions:(NSDiacriticInsensitiveSearch | NSCaseInsensitiveSearch) locale:nil].uppercaseString;
    unichar c = f.length ? [f characterAtIndex:0] : '#';
    return (c >= 'A' && c <= 'Z') ? f : @"#";
}

- (void)rebuildSections {
    NSMutableDictionary<NSString *, NSMutableArray *> *d = [NSMutableDictionary dictionary];
    for (M12LibApp *a in _filtered) {
        NSString *l = M12Letter(a.name);
        if (!d[l]) d[l] = [NSMutableArray array];
        [d[l] addObject:a];
    }
    NSArray *keys = [d.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString *x, NSString *y) {
        if ([x isEqualToString:@"#"]) return NSOrderedDescending;
        if ([y isEqualToString:@"#"]) return NSOrderedAscending;
        return [x compare:y];
    }];
    NSMutableArray *secs = [NSMutableArray array];
    for (NSString *k in keys) [secs addObject:d[k]];
    _letters = keys;
    _sections = secs;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return _sections.count; }

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return _sections[s].count; }

- (NSArray<NSString *> *)sectionIndexTitlesForTableView:(UITableView *)tv { return _letters; }

- (NSInteger)tableView:(UITableView *)tv sectionForSectionIndexTitle:(NSString *)t atIndex:(NSInteger)i { return i; }

- (UIView *)tableView:(UITableView *)tv viewForHeaderInSection:(NSInteger)s {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, tv.bounds.size.width, 28)];
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(20, 0, 100, 28)];
    l.text = _letters[s];
    l.textColor = [UIColor colorWithWhite:1 alpha:0.7];
    l.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [v addSubview:l];
    return v;
}

- (CGFloat)tableView:(UITableView *)tv heightForHeaderInSection:(NSInteger)s { return 28; }

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    M12LibCell *c = [tv dequeueReusableCellWithIdentifier:@"c"];
    if (!c) c = [[M12LibCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
    M12LibApp *a = _sections[ip.section][ip.row];
    c.iconView.image = a.icon;
    c.textLabel.text = a.name;
    return c;
}

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    M12LibApp *a = _sections[ip.section][ip.row];
    M12LibCell *c = (M12LibCell *)[tv cellForRowAtIndexPath:ip];
    [self launchApp:a fromView:c.iconView];
}

#pragma mark Saga kaydirinca kapat

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if (![g isKindOfClass:[UIPanGestureRecognizer class]]) return YES;
    CGPoint v = [(UIPanGestureRecognizer *)g velocityInView:self];
    return v.x > 0 && fabs(v.x) > fabs(v.y) * 1.5 && !_searching;
}

- (void)panClose:(UIPanGestureRecognizer *)g {
    CGFloat dx = MAX([g translationInView:self].x, 0);
    if (g.state == UIGestureRecognizerStateChanged) {
        self.transform = CGAffineTransformMakeTranslation(dx, 0);
        M12SetHomeAlpha(MIN(dx / MAX(self.bounds.size.width, 1), 1));
    } else if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
        CGFloat vx = [g velocityInView:self].x;
        if (dx > 90 || vx > 800) {
            self.transform = CGAffineTransformIdentity;
            [M12Library closeIfOpen];
        } else {
            [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0.2 options:0 animations:^{
                self.transform = CGAffineTransformIdentity;
                M12SetHomeAlpha(0);
            } completion:nil];
        }
    }
}
@end

#pragma mark - Acma hareketi (sag kenardan sola)

static const void *kEdgeKey = &kEdgeKey;

static BOOL M12DeviceLocked(void) {
    Class mc = NSClassFromString(@"SBLockScreenManager");
    if (!mc || ![mc respondsToSelector:@selector(sharedInstance)]) return NO;
    id mgr = ((id (*)(id, SEL))objc_msgSend)(mc, @selector(sharedInstance));
    SEL s = NSSelectorFromString(@"isUILocked");
    if (!mgr || ![mgr respondsToSelector:s]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, s);
}

static UIScrollView *M12FindIconScroll(UIView *root, int depth) {
    if (depth > 8) return nil;
    for (UIView *s in root.subviews) {
        if ([s isKindOfClass:[UIScrollView class]] &&
            [NSStringFromClass([s class]) rangeOfString:@"IconScrollView"].location != NSNotFound) return (UIScrollView *)s;
        UIScrollView *r = M12FindIconScroll(s, depth + 1);
        if (r) return r;
    }
    return nil;
}

@interface M12LibGate : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)edge:(UIPanGestureRecognizer *)g;
@end

@implementation M12LibGate
+ (instancetype)shared {
    static M12LibGate *g;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ g = [[M12LibGate alloc] init]; });
    return g;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {
    UIWindow *w = (UIWindow *)gr.view;
    if (![w isKindOfClass:[UIWindow class]] || [M12Library isOpen] || M12DeviceLocked()) return NO;
    SEL fm = NSSelectorFromString(@"_accessibilityFrontMostApplication");   // uygulama aciksa ana ekranda degiliz
    UIApplication *app = [UIApplication sharedApplication];
    if ([app respondsToSelector:fm] && ((id (*)(id, SEL))objc_msgSend)(app, fm)) return NO;
    if ([gr isKindOfClass:[UIPanGestureRecognizer class]]) {   // yatay, sola dogru bir kaydirma olmali
        CGPoint v = [(UIPanGestureRecognizer *)gr velocityInView:w];
        if (v.x >= 0 || fabs(v.x) < fabs(v.y) * 1.2) return NO;
    }
    Class icC = NSClassFromString(@"SBIconController");
    id ic = (icC && [icC respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)(icC, @selector(sharedInstance)) : nil;
    for (NSString *sn in @[@"isEditing", @"hasOpenFolder"]) {   // ikon duzenleme / acik klasor varken karisma
        SEL sel = NSSelectorFromString(sn);
        if (ic && [ic respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(ic, sel)) return NO;
    }
    UIScrollView *sv = M12FindIconScroll(w, 0);   // yalnizca son ana ekran sayfasindayken
    if (sv && sv.contentOffset.x < sv.contentSize.width - sv.bounds.size.width - 8) return NO;
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    return YES;
}

- (void)edge:(UIPanGestureRecognizer *)g {
    UIWindow *w = (UIWindow *)g.view;
    if (![w isKindOfClass:[UIWindow class]]) return;
    CGFloat W = MAX(w.bounds.size.width, 1);
    CGFloat dx = [g translationInView:w].x;      // sola kaydirinca negatif
    switch (g.state) {
        case UIGestureRecognizerStateBegan:
            [M12Library beginInteractiveInWindow:w];
            break;
        case UIGestureRecognizerStateChanged:
            [M12Library updateInteractive:(-dx / W)];
            break;
        case UIGestureRecognizerStateEnded: {
            CGFloat vx = [g velocityInView:w].x;
            [M12Library endInteractive:(-dx > W * 0.3 || vx < -600)];
            break;
        }
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed:
            [M12Library endInteractive:NO];
            break;
        default: break;
    }
}
@end

static void M12LibTryInstall(int tries) {
    // SBIconController henuz olusmadiysa sharedInstance onu erken yaratip SpringBoard'u cokertebilir:
    // acilistan sonra (M12LibraryStart 15 sn bekler) ve yalnizca zaten varsa kullan
    Class icC = NSClassFromString(@"SBIconController");
    id ic = (icC && [icC respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)(icC, @selector(sharedInstance)) : nil;
    BOOL loaded = ic && [ic respondsToSelector:@selector(isViewLoaded)] && ((BOOL (*)(id, SEL))objc_msgSend)(ic, @selector(isViewLoaded));
    UIView *v = loaded ? ((id (*)(id, SEL))objc_msgSend)(ic, @selector(view)) : nil;   // view'i ERKEN yuklemeyi tetikleme
    UIWindow *w = v.window;
    if (!w) {
        if (tries < 60) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ M12LibTryInstall(tries + 1); });
        else NSLog(@"[Modern1216] Uygulama Kitapligi: ana ekran penceresi bulunamadi");
        return;
    }
    if (objc_getAssociatedObject(w, kEdgeKey)) return;
    UIPanGestureRecognizer *g = [[UIPanGestureRecognizer alloc] initWithTarget:[M12LibGate shared] action:@selector(edge:)];
    g.maximumNumberOfTouches = 1;
    g.cancelsTouchesInView = NO;
    g.delegate = [M12LibGate shared];
    [w addGestureRecognizer:g];
    objc_setAssociatedObject(w, kEdgeKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSLog(@"[Modern1216] Uygulama Kitapligi hareketi kuruldu: %@", NSStringFromClass([w class]));
}

void M12LibraryStart(void) {
    CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("appLibrary"), CFSTR("com.4nn0y3dd.modern1216"));
    BOOL on = YES;
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) on = CFBooleanGetValue(v);
        CFRelease(v);
    }
    if (!on) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(15.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ M12LibTryInstall(0); });
}

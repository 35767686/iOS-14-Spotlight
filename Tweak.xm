// Modern1216 - yapimci: 4nn0y3dd
// 1) Spotlight bounce efekti (kaydirirken + birakinca)
// 2) iOS 16 tarzi kilit ekrani: saat ozellestirmesi, tarih ustte, satir ici widget,
//    saat altinda widget sirasi, kilit ekraninda uzun basarak duzenleme

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <CoreText/CoreText.h>
#import <substrate.h>
#import "M12Widgets.h"

static NSString *const kPrefsDomain = @"com.4nn0y3dd.modern1216";
static CFStringRef const kPrefsNotif = CFSTR("com.4nn0y3dd.modern1216/prefschanged");

#pragma mark - Ayar degiskenleri

static BOOL    gEnabled  = YES;
static CGFloat gDamping  = 0.45;
static CGFloat gScale    = 0.92;
static CGFloat gDuration = 0.75;

static BOOL     gClockEnabled   = YES;
static NSString *gClockFont     = @"sf";
static NSString *gClockWeight   = @"bold";
static NSString *gClockColor    = @"default";
static NSString *gClockHex      = @"FFFFFF";
static CGFloat  gClockScale     = 1.0;
static BOOL     gClockDateColor = YES;
static BOOL     gClockDateAbove = YES;

static BOOL     gWidgetsOn  = YES;
static BOOL     gListShift  = YES;
static BOOL     gLockEdit   = YES;
static CGFloat  gWidgetY    = 0;
static NSString *gInlineType = @"none";
static BOOL     gBounceRelease = NO;   // birakinca yaylanma (varsayilan KAPALI)
static BOOL     gListBottom    = NO;   // bildirimleri alta yasla (deneysel)

static CFTimeInterval gLastBounce  = 0;
static CFTimeInterval gLastGesture = 0;

static __weak UIViewController *gSearchVC = nil;
static __weak UIView *gDateView = nil;

@interface SBSearchViewController : UIViewController
@end

@interface SBFLockScreenDateView : UIView
@end

#pragma mark - Ayarlari oku

static CFPropertyListRef PrefCopy(CFStringRef key) {
    return CFPreferencesCopyAppValue(key, (__bridge CFStringRef)kPrefsDomain);
}

static double PrefDouble(CFStringRef key, double def) {
    double r = def;
    CFPropertyListRef v = PrefCopy(key);
    if (v) {
        if (CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &r);
        CFRelease(v);
    }
    return r;
}

static BOOL PrefBool(CFStringRef key, BOOL def) {
    BOOL r = def;
    CFPropertyListRef v = PrefCopy(key);
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) r = CFBooleanGetValue((CFBooleanRef)v);
        else if (CFGetTypeID(v) == CFNumberGetTypeID()) { int n = 0; CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n); r = (n != 0); }
        CFRelease(v);
    }
    return r;
}

static NSString *PrefString(CFStringRef key, NSString *def) {
    NSString *r = def;
    CFPropertyListRef v = PrefCopy(key);
    if (v) {
        if (CFGetTypeID(v) == CFStringGetTypeID()) r = [(__bridge NSString *)v copy];
        CFRelease(v);
    }
    return r;
}

static void LoadPrefs(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kPrefsDomain);
    gEnabled  = PrefBool(CFSTR("enabled"), YES);
    gDamping  = MIN(MAX(PrefDouble(CFSTR("damping"), 0.45), 0.1), 1.0);
    gScale    = MIN(MAX(PrefDouble(CFSTR("startScale"), 0.92), 0.5), 1.0);
    gDuration = MIN(MAX(PrefDouble(CFSTR("duration"), 0.75), 0.1), 2.0);

    gClockEnabled   = PrefBool(CFSTR("clockEnabled"), YES);
    gClockFont      = PrefString(CFSTR("clockFont"), @"sf");
    gClockWeight    = PrefString(CFSTR("clockWeight"), @"bold");
    gClockColor     = PrefString(CFSTR("clockColor"), @"default");
    gClockHex       = PrefString(CFSTR("clockHex"), @"FFFFFF");
    gClockScale     = MIN(MAX(PrefDouble(CFSTR("clockScale"), 1.0), 0.8), 1.5);
    gClockDateColor = PrefBool(CFSTR("clockDateColor"), YES);
    gClockDateAbove = PrefBool(CFSTR("clockDateAbove"), YES);

    gWidgetsOn  = PrefBool(CFSTR("widgetsEnabled"), YES);
    gListShift  = PrefBool(CFSTR("widgetListShift"), YES);
    gLockEdit   = PrefBool(CFSTR("lockEdit"), YES);
    gWidgetY    = MIN(MAX(PrefDouble(CFSTR("widgetY"), 0), -40), 80);
    gInlineType = PrefString(CFSTR("inlineWidget"), @"none");
    gBounceRelease = PrefBool(CFSTR("bounceRelease"), NO);
    gListBottom    = PrefBool(CFSTR("listBottom"), NO);
}

static void PrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    LoadPrefs();
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
        [gDateView setNeedsLayout];   // saat / widget ayarlari aninda uygulansin
    });
}

#pragma mark - Spotlight animasyonlari
//
// Onceki surumlerde butun Spotlight view'i kuculuyordu. Bulanik arka plan da onunla
// birlikte kuculdugu icin kenarlarda "kesilmis" gibi bosluklar kaliyordu.
// Simdi arka plan (blur / backdrop) yerinde kalir, sadece icerik (arama cubugu,
// sonuclar, Vazgec dugmesi) ekranin ortasina dogru kuculur ve boyutu asla 1.0'i gecmez.

static NSString *const kBounceKey = @"m12bounce";

static NSArray<UIView *> *SpotlightTargets(void) {
    UIView *root = gSearchVC.view;
    if (!root) return nil;
    NSMutableArray *out = [NSMutableArray array];
    for (UIView *s in root.subviews) {
        NSString *n = NSStringFromClass([s class]);
        BOOL bg = [s isKindOfClass:[UIVisualEffectView class]] ||
                  [n rangeOfString:@"Backdrop"   options:NSCaseInsensitiveSearch].location != NSNotFound ||
                  [n rangeOfString:@"Blur"       options:NSCaseInsensitiveSearch].location != NSNotFound ||
                  [n rangeOfString:@"Background" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                  [n rangeOfString:@"Dimming"    options:NSCaseInsensitiveSearch].location != NSNotFound;
        if (bg) continue;
        [out addObject:s];
    }
    return out.count ? out : @[root];
}

// "s" boyutunu, ust view'in merkezine gore uygulayan transform
static CATransform3D ScaleAbout(UIView *v, CGFloat s) {
    UIView *parent = v.superview;
    CATransform3D t = CATransform3DIdentity;
    if (!parent || v == gSearchVC.view) {          // yedek: tum view kendi merkezinden
        t.m11 = s; t.m22 = s;
        return t;
    }
    CGPoint c = CGPointMake(CGRectGetMidX(parent.bounds), CGRectGetMidY(parent.bounds));
    CGPoint q = v.center;
    t.m11 = s; t.m22 = s;
    t.m41 = (s - 1.0) * (q.x - c.x);
    t.m42 = (s - 1.0) * (q.y - c.y);
    return t;
}

static void SetScale(CGFloat s) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *v in SpotlightTargets()) {
        [v.layer removeAnimationForKey:kBounceKey];
        v.layer.transform = ScaleAbout(v, s);
    }
    [CATransaction commit];
}

static void CancelSpring(void) {
    for (UIView *v in SpotlightTargets()) [v.layer removeAnimationForKey:kBounceKey];
}

// Bounce: boyut ASLA 1.0'in uzerine cikmaz.
// Normal boyuta ulasir, biraz kuculur, tekrar ulasir... (top ziplamasi gibi)
static void SpringToIdentity(void) {
    gLastBounce = CACurrentMediaTime();
    NSArray<UIView *> *targets = SpotlightTargets();
    if (!targets.count) return;

    CGFloat cur = targets.firstObject.layer.transform.m11;
    if (cur < 0.5 || cur > 1.0) cur = MIN(MAX(cur, 0.5), 1.0);

    CGFloat a1 = MIN(MAX((1.0 - gScale) * (1.0 - gDamping) * 1.4, 0.015), 0.08);
    CGFloat a2 = a1 * 0.4;
    CGFloat scales[6] = { cur, 1.0, 1.0 - a1, 1.0, 1.0 - a2, 1.0 };
    NSArray *keyTimes = @[@0.0, @0.28, @0.50, @0.70, @0.85, @1.0];
    CAMediaTimingFunction *easeIn  = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
    CAMediaTimingFunction *easeOut = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *v in targets) {
        NSMutableArray *vals = [NSMutableArray array];
        for (int i = 0; i < 6; i++) [vals addObject:[NSValue valueWithCATransform3D:ScaleAbout(v, scales[i])]];
        v.layer.transform = CATransform3DIdentity;     // model: normal boyut
        CAKeyframeAnimation *anim = [CAKeyframeAnimation animationWithKeyPath:@"transform"];
        anim.values = vals;
        anim.keyTimes = keyTimes;
        anim.timingFunctions = @[easeIn, easeOut, easeIn, easeOut, easeIn];
        anim.duration = gDuration;
        [v.layer addAnimation:anim forKey:kBounceKey];
    }
    [CATransaction commit];
}

// Yedek: kucuk baslayip yaylanarak buyu
static void BounceFromSmall(void) {
    if (!gEnabled || !gSearchVC.view) return;
    if (CACurrentMediaTime() - gLastBounce < 0.6) return;
    CancelSpring();
    SetScale(gScale);
    SpringToIdentity();
}

// Kaydirma sirasinda (percent 0..1)
static void SpotlightPull(double percent) {
    if (!gEnabled || !gSearchVC.view) return;
    gLastGesture = CACurrentMediaTime();
    CGFloat p = MIN(MAX(percent, 0.0), 1.0);
    // Kaydirirken yarim yola kadar buyur, kalani birakinca yaylanir
    SetScale(gScale + (1.0 - gScale) * 0.5 * p);
}

static void SpotlightComplete(BOOL showing) {
    if (!gEnabled || !gSearchVC.view) return;
    gLastGesture = CACurrentMediaTime();
    if (showing && gBounceRelease) {
        SpringToIdentity();
    } else {   // yaylanma yok: sadece yumusakca normal boyuta don
        NSArray<UIView *> *targets = SpotlightTargets();
        CGFloat cur = targets.firstObject.layer.transform.m11;
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        for (UIView *v in targets) {
            [v.layer removeAnimationForKey:kBounceKey];
            v.layer.transform = CATransform3DIdentity;
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform"];
            a.fromValue = [NSValue valueWithCATransform3D:ScaleAbout(v, MIN(MAX(cur, 0.5), 1.0))];
            a.toValue = [NSValue valueWithCATransform3D:CATransform3DIdentity];
            a.duration = 0.2;
            [v.layer addAnimation:a forKey:kBounceKey];
        }
        [CATransaction commit];
    }
}

#pragma mark - Gesture metotlarini calisma aninda bul ve hook'la

static NSMutableDictionary *gOrigChanged;
static NSMutableDictionary *gOrigCompleted;

static IMP FindOrig(NSMutableDictionary *d, id obj) {
    for (Class c = object_getClass(obj); c; c = class_getSuperclass(c)) {
        NSValue *v = d[NSStringFromClass(c)];
        if (v) return (IMP)[v pointerValue];
    }
    return NULL;
}

static void Hook_changed(id self, SEL _cmd, id gesture, double percent) {
    IMP o = FindOrig(gOrigChanged, self);
    if (o) ((void (*)(id, SEL, id, double))o)(self, _cmd, gesture, percent);
    SpotlightPull(percent);
}

static void Hook_completed(id self, SEL _cmd, id gesture, BOOL showing) {
    IMP o = FindOrig(gOrigCompleted, self);
    if (o) ((void (*)(id, SEL, id, BOOL))o)(self, _cmd, gesture, showing);
    SpotlightComplete(showing);
}

static BOOL gGestureHooked = NO;

static void HookGestureMethods(void) {
    gOrigChanged   = [NSMutableDictionary dictionary];
    gOrigCompleted = [NSMutableDictionary dictionary];

    SEL selC = sel_registerName("searchGesture:changedPercentComplete:");
    SEL selD = sel_registerName("searchGesture:completedShowing:");

    unsigned int count = 0;
    Class *classes = objc_copyClassList(&count);
    for (unsigned int i = 0; i < count; i++) {
        Class cls = classes[i];
        unsigned int mc = 0;
        Method *ms = class_copyMethodList(cls, &mc);
        for (unsigned int j = 0; j < mc; j++) {
            SEL s = method_getName(ms[j]);
            const char *enc = method_getTypeEncoding(ms[j]);
            if (!enc) continue;
            if (s == selC && strchr(enc, 'd')) {
                IMP orig = NULL;
                MSHookMessageEx(cls, s, (IMP)Hook_changed, &orig);
                if (orig) {
                    gOrigChanged[NSStringFromClass(cls)] = [NSValue valueWithPointer:(void *)orig];
                    gGestureHooked = YES;
                    NSLog(@"[Modern1216] changedPercentComplete hook: %s", class_getName(cls));
                }
            } else if (s == selD && strchr(enc, 'B')) {
                IMP orig = NULL;
                MSHookMessageEx(cls, s, (IMP)Hook_completed, &orig);
                if (orig) {
                    gOrigCompleted[NSStringFromClass(cls)] = [NSValue valueWithPointer:(void *)orig];
                    NSLog(@"[Modern1216] completedShowing hook: %s", class_getName(cls));
                }
            }
        }
        if (ms) free(ms);
    }
    if (classes) free(classes);
    if (!gGestureHooked) NSLog(@"[Modern1216] UYARI: changedPercentComplete metodu bulunamadi");
}

#pragma mark - Spotlight hook'lari

static BOOL IsSpotlightVC(UIViewController *vc) {
    NSString *n = NSStringFromClass([vc class]);
    return [n isEqualToString:@"SBSearchViewController"] ||
           [n isEqualToString:@"SBHomeScreenSpotlightViewController"] ||
           [n isEqualToString:@"SPUISearchViewController"];
}

%hook UIViewController
- (void)viewDidLoad {
    %orig;
    if ([NSStringFromClass([self class]) isEqualToString:@"SBSearchViewController"] ||
        [NSStringFromClass([self class]) isEqualToString:@"SBHomeScreenSpotlightViewController"]) {
        gSearchVC = self;
    }
}
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if ([NSStringFromClass([self class]) isEqualToString:@"SBSearchViewController"] ||
        [NSStringFromClass([self class]) isEqualToString:@"SBHomeScreenSpotlightViewController"]) {
        gSearchVC = self;
    }
}
// Yedek: kaydirma hook'u calismazsa Spotlight acilinca bounce yap
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (IsSpotlightVC(self)) {
        if (!gBounceRelease) return;   // yaylanma kapali
        if (CACurrentMediaTime() - gLastGesture < 2.0) return;
        NSLog(@"[Modern1216] fallback viewDidAppear: %@", NSStringFromClass([self class]));
        BounceFromSmall();
    }
}
%end

#pragma mark - Kilit ekrani renk / font

static UIColor *ColorFromHex(NSString *s) {
    s = [[s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if ([s hasPrefix:@"#"]) s = [s substringFromIndex:1];
    if (s.length != 6) return nil;
    unsigned int v = 0;
    if (![[NSScanner scannerWithString:s] scanHexInt:&v]) return nil;
    return [UIColor colorWithRed:((v >> 16) & 0xFF) / 255.0
                           green:((v >> 8) & 0xFF) / 255.0
                            blue:(v & 0xFF) / 255.0 alpha:1.0];
}

static UIColor *ClockColor(void) {
    NSString *c = gClockColor;
    if ([c isEqualToString:@"default"]) return nil;
    if ([c isEqualToString:@"custom"])  return ColorFromHex(gClockHex);
    NSDictionary *map = @{
        @"white":  @"FFFFFF", @"red":    @"FF453A", @"orange": @"FF9F0A",
        @"yellow": @"FFD60A", @"green":  @"32D74B", @"mint":   @"66D4CF",
        @"blue":   @"0A84FF", @"purple": @"BF5AF2", @"pink":   @"FF375F"
    };
    return ColorFromHex(map[c]);
}

static id SafeValue(id obj, NSString *key);

// "Otomatik" renk: iOS'un duvar kagidina gore sectigi saat rengi (beyaz / siyah / renkli)
static UIColor *AutoClockColor(UIView *dv) {
    UIColor *c = nil;
    if (dv) {
        id ls = SafeValue(dv, @"legibilitySettings");
        id p = ls ? SafeValue(ls, @"primaryColor") : nil;
        if ([p isKindOfClass:[UIColor class]]) c = p;
        if (!c) {
            id tl = SafeValue(dv, @"_timeLabel");
            if (tl && [tl respondsToSelector:@selector(textColor)]) {
                id v = ((id (*)(id, SEL))objc_msgSend)(tl, @selector(textColor));
                if ([v isKindOfClass:[UIColor class]]) c = v;
            }
        }
    }
    if (!c) return [UIColor whiteColor];
    CGFloat r, g, b, a, w;
    if ([c getRed:&r green:&g blue:&b alpha:&a]) return [UIColor colorWithRed:r green:g blue:b alpha:1.0];
    if ([c getWhite:&w alpha:&a]) return [UIColor colorWithWhite:w alpha:1.0];
    return [UIColor whiteColor];
}

static UIColor *ClockTint(void) {
    return ClockColor() ?: AutoClockColor(gDateView);
}

#pragma mark - Ozel fontlar (SF Pro Rounded, New York vb.)

static NSMutableArray<NSString *> *gCustomFontNames;
static NSString *const kFontDir = @"/Library/Modern1216/Fonts";

// Klasordeki .otf/.ttf/.ttc dosyalarini SpringBoard icin kaydet
static void RegisterCustomFonts(void) {
    gCustomFontNames = [NSMutableArray array];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:kFontDir error:nil];
    for (NSString *file in files) {
        NSString *ext = file.pathExtension.lowercaseString;
        if (![ext isEqualToString:@"otf"] && ![ext isEqualToString:@"ttf"] && ![ext isEqualToString:@"ttc"]) continue;
        NSURL *url = [NSURL fileURLWithPath:[kFontDir stringByAppendingPathComponent:file]];
        CFErrorRef err = NULL;
        CTFontManagerRegisterFontsForURL((__bridge CFURLRef)url, kCTFontManagerScopeProcess, &err);
        if (err) CFRelease(err);
        CFArrayRef descs = CTFontManagerCreateFontDescriptorsFromURL((__bridge CFURLRef)url);
        if (descs) {
            for (CFIndex i = 0; i < CFArrayGetCount(descs); i++) {
                CTFontDescriptorRef d = (CTFontDescriptorRef)CFArrayGetValueAtIndex(descs, i);
                CFStringRef n = (CFStringRef)CTFontDescriptorCopyAttribute(d, kCTFontNameAttribute);
                if (n) { [gCustomFontNames addObject:(__bridge NSString *)n]; CFRelease(n); }
            }
            CFRelease(descs);
        }
    }
    NSLog(@"[Modern1216] ozel fontlar: %@", gCustomFontNames);
}

static CGFloat WeightScoreFromName(NSString *name) {
    NSString *n = name.lowercaseString;
    if ([n containsString:@"ultralight"] || [n containsString:@"ultrathin"]) return UIFontWeightUltraLight;
    if ([n containsString:@"thin"])      return UIFontWeightThin;
    if ([n containsString:@"light"])     return UIFontWeightLight;
    if ([n containsString:@"semibold"] || [n containsString:@"demi"]) return UIFontWeightSemibold;
    if ([n containsString:@"medium"])    return UIFontWeightMedium;
    if ([n containsString:@"heavy"])     return UIFontWeightHeavy;
    if ([n containsString:@"black"])     return UIFontWeightBlack;
    if ([n containsString:@"bold"])      return UIFontWeightBold;
    return UIFontWeightRegular;
}

// Ozel fontlar arasindan anahtar kelimeye uyan ve istenen kalinliga en yakin olani sec
static UIFont *CustomFont(NSString *key, UIFontWeight w, CGFloat size) {
    NSString *best = nil;
    CGFloat bestDiff = 99;
    for (NSString *n in gCustomFontNames) {
        if ([n rangeOfString:key options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
        if ([n rangeOfString:@"italic" options:NSCaseInsensitiveSearch].location != NSNotFound) continue;
        CGFloat d = fabs(WeightScoreFromName(n) - w);
        if (d < bestDiff) { bestDiff = d; best = n; }
    }
    return best ? [UIFont fontWithName:best size:size] : nil;
}

static UIFontWeight WeightFor(NSString *w) {
    NSDictionary *m = @{
        @"ultralight": @(UIFontWeightUltraLight), @"thin":     @(UIFontWeightThin),
        @"light":      @(UIFontWeightLight),      @"regular":  @(UIFontWeightRegular),
        @"medium":     @(UIFontWeightMedium),     @"semibold": @(UIFontWeightSemibold),
        @"bold":       @(UIFontWeightBold),       @"heavy":    @(UIFontWeightHeavy),
        @"black":      @(UIFontWeightBlack)
    };
    NSNumber *n = m[w];
    return n ? (UIFontWeight)[n doubleValue] : UIFontWeightBold;
}

// iOS 16 yazi tipleri: once gercek fontlar (klasorde varsa), yoksa en yakin iOS 12 fontu
static UIFont *FontFor(NSString *f, UIFontWeight w, CGFloat size) {
    UIFont *font = nil;

    if ([f isEqualToString:@"rounded"]) {
        font = CustomFont(@"SFProRounded", w, size);
        if (!font) font = [UIFont fontWithName:@"ArialRoundedMTBold" size:size];
    } else if ([f isEqualToString:@"serif"]) {
        font = CustomFont(@"NewYorkExtraLarge", w, size);
        if (!font) font = [UIFont fontWithName:(w >= UIFontWeightSemibold ? @"Georgia-Bold" : @"Georgia") size:size];
    } else if ([f isEqualToString:@"condensed"]) {
        font = CustomFont(@"SFCompactDisplay", w, size);
        if (!font) {
            NSString *name;
            if (w <= UIFontWeightThin)          name = @"AvenirNextCondensed-UltraLight";
            else if (w <= UIFontWeightRegular)  name = @"AvenirNextCondensed-Regular";
            else if (w <= UIFontWeightMedium)   name = @"AvenirNextCondensed-Medium";
            else if (w <= UIFontWeightSemibold) name = @"AvenirNextCondensed-DemiBold";
            else if (w <= UIFontWeightBold)     name = @"AvenirNextCondensed-Bold";
            else                                name = @"AvenirNextCondensed-Heavy";
            font = [UIFont fontWithName:name size:size];
        }
    } else if ([f isEqualToString:@"mono"]) {
        font = CustomFont(@"SFMono", w, size);
        if (!font) font = [UIFont fontWithName:(w >= UIFontWeightSemibold ? @"Menlo-Bold" : @"Menlo-Regular") size:size];
    } else {
        // "sf": gercek SF Pro dosyasi klasordeyse onu kullan, yoksa sistem fontu
        font = CustomFont(@"SFPro-", w, size);
        if (!font) font = CustomFont(@"SFProDisplay", w, size);
    }
    return font ?: [UIFont systemFontOfSize:size weight:w];
}

static UIFont *ClockFont(CGFloat size, UIFont *current) {
    return FontFor(gClockFont, WeightFor(gClockWeight), size);
}

static id SafeValue(id obj, NSString *key) {
    @try { return [obj valueForKey:key]; } @catch (__unused NSException *e) { return nil; }
}

static const void *kBaseSizeKey = &kBaseSizeKey;

static void ApplyColor(id label, UIColor *color) {
    if (!label || !color) return;
    if ([label respondsToSelector:@selector(setTextColor:)]) {
        UIColor *cur = nil;
        if ([label respondsToSelector:@selector(textColor)]) {
            cur = ((UIColor *(*)(id, SEL))objc_msgSend)(label, @selector(textColor));
        }
        if (![cur isKindOfClass:[UIColor class]] || !CGColorEqualToColor(cur.CGColor, color.CGColor)) {
            ((void (*)(id, SEL, UIColor *))objc_msgSend)(label, @selector(setTextColor:), color);
        }
    }
}

#pragma mark - Kilit ekrani saati (iOS 16 tarzi)

static void ApplyClockStyle(UIView *dateView) {
    if (!gClockEnabled || !dateView) return;

    id timeLabel = SafeValue(dateView, @"_timeLabel");
    if (!timeLabel || ![timeLabel respondsToSelector:@selector(font)] ||
        ![timeLabel respondsToSelector:@selector(setFont:)]) return;

    UIFont *cur = ((UIFont *(*)(id, SEL))objc_msgSend)(timeLabel, @selector(font));
    if (![cur isKindOfClass:[UIFont class]]) return;

    NSNumber *base = objc_getAssociatedObject(timeLabel, kBaseSizeKey);
    if (!base) {
        base = @(cur.pointSize);
        objc_setAssociatedObject(timeLabel, kBaseSizeKey, base, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    UIFont *target = ClockFont([base doubleValue] * gClockScale, cur);
    BOOL changed = NO;
    if (target && (![cur.fontName isEqualToString:target.fontName] ||
                   fabs(cur.pointSize - target.pointSize) > 0.1)) {
        UIView *tv = (UIView *)timeLabel;
        CGPoint c = tv.center;
        ((void (*)(id, SEL, UIFont *))objc_msgSend)(timeLabel, @selector(setFont:), target);
        if ([tv respondsToSelector:@selector(sizeToFit)]) [tv sizeToFit];
        tv.center = CGPointMake(CGRectGetMidX(dateView.bounds), c.y);
        changed = YES;
    }

    // iOS 16 gibi: tarih saatin ustunde
    if (gClockDateAbove) {
        UIView *tv = (UIView *)timeLabel;
        id sub = SafeValue(dateView, @"_dateSubtitleView");
        if ([sub isKindOfClass:[UIView class]]) {
            UIView *dv = (UIView *)sub;
            if (dv.superview == dateView && tv.superview == dateView) {
                CGRect tf = tv.frame, df = dv.frame;
                if (CGRectGetMinY(df) > CGRectGetMinY(tf)) {   // tarih altta ise uste al
                    CGFloat top = tf.origin.y;
                    df.origin.y = top;
                    tf.origin.y = top + df.size.height - 10.0;
                    dv.frame = df;
                    tv.frame = tf;
                }
            }
        }
    }

    UIColor *color = ClockColor();
    if (color) {
        ApplyColor(timeLabel, color);
        if (gClockDateColor) {
            id sub = SafeValue(dateView, @"_dateSubtitleView");
            id lbl = sub ? SafeValue(sub, @"_label") : nil;
            ApplyColor(lbl ?: sub, color);
        }
    }
    if (changed) NSLog(@"[Modern1216] saat stili uygulandi: %@ %.0f", target.fontName, target.pointSize);
}

#pragma mark - Tarih satiri + satir ici widget

static const void *kLineKey = &kLineKey;
static const void *kBarKey  = &kBarKey;
static const void *kGestKey = &kGestKey;

static void ApplyDateLine(UIView *dateView, UIView *sub) {
    UILabel *line = objc_getAssociatedObject(dateView, kLineKey);
    NSString *inl = [gInlineType isEqualToString:@"none"] ? nil : M12InlineText();

    if (!inl.length) {                                  // satir ici widget yok: sistem tarihine don
        if (line) {
            [line removeFromSuperview];
            objc_setAssociatedObject(dateView, kLineKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            sub.hidden = NO;
        }
        return;
    }

    if (!line) {
        line = [[UILabel alloc] init];
        line.textAlignment = NSTextAlignmentCenter;
        line.adjustsFontSizeToFitWidth = YES;
        line.minimumScaleFactor = 0.7;
        line.userInteractionEnabled = NO;
        line.backgroundColor = [UIColor clearColor];
        objc_setAssociatedObject(dateView, kLineKey, line, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (line.superview != dateView) [dateView addSubview:line];

    line.font = FontFor(gClockFont, UIFontWeightSemibold, 20.0);
    line.textColor = ClockTint();
    line.text = [NSString stringWithFormat:@"%@  %@", M12DateString(), inl];

    CGRect f = sub ? sub.frame : CGRectMake(0, 40, dateView.bounds.size.width, 26);
    f.origin.x = 0;
    f.size.width = dateView.bounds.size.width;
    f.size.height = MAX(f.size.height, 26);
    line.frame = f;
    sub.hidden = YES;
}

#pragma mark - Widget sirasi + bildirim listesi kaydirma

static __weak UIView *gListView = nil;
static CFTimeInterval gListSearchAt = 0;

static UIView *FindListView(UIView *root, UIView *dateView, int depth) {
    if (depth > 9) return nil;
    for (UIView *s in root.subviews) {
        if (s == dateView) continue;
        NSString *n = NSStringFromClass([s class]);
        BOOL match = ([n rangeOfString:@"NotificationList"].location != NSNotFound ||
                      [n rangeOfString:@"CombinedList"].location != NSNotFound) &&
                     [n rangeOfString:@"Controller"].location == NSNotFound;
        if (match && ![dateView isDescendantOfView:s]) return s;
        UIView *r = FindListView(s, dateView, depth + 1);
        if (r) return r;
    }
    return nil;
}

// "Daha eski bildirim yok" yazisi (ve benzeri ipucu view'lari)
static NSHashTable *gHints;
static CFTimeInterval gHintSearchAt = 0;

static void CollectHints(UIView *root, NSMutableArray *out, int depth, UIView *skip) {
    if (depth > 12) return;
    for (UIView *s in root.subviews) {
        if (s == skip) continue;
        NSString *n = NSStringFromClass([s class]);
        BOOL hit = [n rangeOfString:@"RevealHint" options:NSCaseInsensitiveSearch].location != NSNotFound;
        if (!hit && [s isKindOfClass:[UILabel class]]) {
            NSString *t = ((UILabel *)s).text.lowercaseString;
            hit = t.length && ([t containsString:@"older notification"] ||
                               [t containsString:@"eski bildirim"] ||
                               [t containsString:@"no older"]);
        }
        if (hit) { [out addObject:s]; continue; }
        CollectHints(s, out, depth + 1, skip);
    }
}

static void ApplyHints(UIView *dateView, CGFloat total) {
    UIWindow *w = dateView.window;
    if (!w) return;
    if (!gHints) gHints = [NSHashTable weakObjectsHashTable];
    BOOL stale = NO;
    for (UIView *h in gHints) if (h.window != w) stale = YES;
    CFTimeInterval now = CACurrentMediaTime();
    if ((gHints.count == 0 || stale) && now - gHintSearchAt > 1.5) {
        gHintSearchAt = now;
        [gHints removeAllObjects];
        NSMutableArray *found = [NSMutableArray array];
        CollectHints(w, found, 0, dateView);
        for (UIView *h in found) {
            if (gListView && [h isDescendantOfView:gListView]) continue;   // liste ile zaten kayiyor
            [gHints addObject:h];
        }
        if (found.count) NSLog(@"[Modern1216] ipucu view'lari: %lu", (unsigned long)found.count);
    }
    CGAffineTransform want = CGAffineTransformMakeTranslation(0, total);
    for (UIView *h in gHints) {
        if (!CGAffineTransformEqualToTransform(h.transform, want)) h.transform = want;
    }
}

// Bildirimler alta yaslandiginda, yeni bildirim gelince yeniden hesapla
static NSTimer *gListTimer;
static CGFloat gLastContentH = -1;

static void EnsureListTimer(void) {
    if (!gListBottom) {
        [gListTimer invalidate];
        gListTimer = nil;
        return;
    }
    if (gListTimer) return;
    gListTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        UIView *lv = gListView;
        if (!gListBottom || !gDateView.window || !lv) return;
        if ([lv isKindOfClass:[UIScrollView class]]) {
            CGFloat h = ((UIScrollView *)lv).contentSize.height;
            if (fabs(h - gLastContentH) > 0.5) { gLastContentH = h; [gDateView setNeedsLayout]; }
        }
    }];
}

// Widget sirasi icin yer acmak uzere bildirim listesini asagi kaydir
// (istenirse bildirimler iOS 16 gibi ekranin altina yaslanir)
static void ShiftList(UIView *dateView, CGFloat shift) {
    EnsureListTimer();
    UIView *lv = gListView;
    if (!lv || !lv.window) {
        gListView = nil;
        if ((shift == 0 && !gListBottom) || !dateView.window) { ApplyHints(dateView, 0); return; }
        CFTimeInterval now = CACurrentMediaTime();
        if (now - gListSearchAt < 1.0) return;
        gListSearchAt = now;
        lv = FindListView(dateView.window, dateView, 0);
        if (!lv) { NSLog(@"[Modern1216] bildirim listesi bulunamadi"); return; }
        NSLog(@"[Modern1216] bildirim listesi: %@", NSStringFromClass([lv class]));
        gListView = lv;
    }
    CGFloat total = shift;
    if (gListBottom && [lv isKindOfClass:[UIScrollView class]]) {
        UIScrollView *sv = (UIScrollView *)lv;
        CGFloat contentH = sv.contentSize.height + sv.contentInset.top + sv.contentInset.bottom;
        CGFloat room = sv.bounds.size.height - contentH - 90.0;   // altta kamera / kilit ipucu payi
        if (room > total) total = MIN(floor(room), sv.bounds.size.height * 0.75);
    }
    CGAffineTransform want = CGAffineTransformMakeTranslation(0, total);
    if (!CGAffineTransformEqualToTransform(lv.transform, want)) lv.transform = want;
    ApplyHints(dateView, total);
}

static void ApplyWidgets(UIView *dateView, UIView *tv, UIView *sub) {
    M12WidgetBar *bar = objc_getAssociatedObject(dateView, kBarKey);

    if (!gWidgetsOn) {
        if (bar) {
            [bar removeFromSuperview];
            objc_setAssociatedObject(dateView, kBarKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        ShiftList(dateView, 0);
        return;
    }

    if (!bar) {
        bar = [[M12WidgetBar alloc] init];
        objc_setAssociatedObject(dateView, kBarKey, bar, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (bar.superview != dateView) [dateView addSubview:bar];
    bar.tint = ClockTint();

    CGSize sz = [M12WidgetBar barSize];
    CGFloat bottom = tv ? CGRectGetMaxY(tv.frame) : 120.0;
    if (sub && !gClockDateAbove && CGRectGetMaxY(sub.frame) > bottom) bottom = CGRectGetMaxY(sub.frame);
    CGFloat y = bottom + (gClockDateAbove ? -4.0 : 6.0) + gWidgetY;
    bar.frame = CGRectMake((dateView.bounds.size.width - sz.width) / 2.0, y, sz.width, sz.height);
    bar.hidden = bar.isEmpty;

    ShiftList(dateView, (bar.isEmpty || !gListShift) ? 0 : sz.height + 10.0 + MAX(gWidgetY, 0));
}

#pragma mark - Kilit ekraninda uzun basinca duzenleme

@interface M12Gate : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
@end

@implementation M12Gate
+ (instancetype)shared {
    static M12Gate *g; static dispatch_once_t t;
    dispatch_once(&t, ^{ g = [[M12Gate alloc] init]; });
    return g;
}

- (void)longPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIView *dv = gDateView;
    if (!dv.window || !gLockEdit) return;
    [M12Editor presentInWindow:dv.window tint:ClockTint()];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    UIView *dv = gDateView;
    UIWindow *w = dv.window;
    if (!gLockEdit || !w || [M12Editor isShownInWindow:w]) return NO;

    CGRect area = CGRectNull;
    id tl = SafeValue(dv, @"_timeLabel");
    NSMutableArray *views = [NSMutableArray array];
    if ([tl isKindOfClass:[UIView class]]) [views addObject:tl];
    UIView *line = objc_getAssociatedObject(dv, kLineKey);
    if (line) [views addObject:line];
    id sub = SafeValue(dv, @"_dateSubtitleView");
    if ([sub isKindOfClass:[UIView class]]) [views addObject:sub];
    UIView *bar = objc_getAssociatedObject(dv, kBarKey);
    if (bar && !bar.hidden) [views addObject:bar];
    for (UIView *v in views) {
        if (!v.superview) continue;
        area = CGRectUnion(area, [v.superview convertRect:v.frame toView:w]);
    }
    if (CGRectIsNull(area)) return NO;
    area = CGRectInset(area, -16, -16);
    return CGRectContainsPoint(area, [touch locationInView:w]);
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    return YES;
}
@end

static void InstallEditGesture(UIView *dateView) {
    UIWindow *w = dateView.window;
    if (!w || objc_getAssociatedObject(w, kGestKey)) return;
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:[M12Gate shared]
                                                                                     action:@selector(longPress:)];
    lp.minimumPressDuration = 0.6;
    lp.cancelsTouchesInView = NO;
    lp.delaysTouchesBegan = NO;
    lp.delaysTouchesEnded = NO;
    lp.delegate = [M12Gate shared];
    [w addGestureRecognizer:lp];
    objc_setAssociatedObject(w, kGestKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

#pragma mark - Hepsini uygula

static void ApplyLockScreen(UIView *dateView) {
    if (!dateView) return;
    ApplyClockStyle(dateView);

    id tl = SafeValue(dateView, @"_timeLabel");
    id sd = SafeValue(dateView, @"_dateSubtitleView");
    UIView *tv = [tl isKindOfClass:[UIView class]] ? (UIView *)tl : nil;
    UIView *sv = [sd isKindOfClass:[UIView class]] ? (UIView *)sd : nil;

    ApplyDateLine(dateView, sv);
    ApplyWidgets(dateView, tv, sv);
    InstallEditGesture(dateView);
}

%group ClockHooks
%hook SBFLockScreenDateView
- (void)layoutSubviews {
    %orig;
    gDateView = self;
    ApplyLockScreen(self);
}
%end
%end

#pragma mark - Baslangic

%ctor {
    LoadPrefs();
    RegisterCustomFonts();
    M12FontProvider = ^UIFont *(CGFloat size, UIFontWeight weight) {
        return FontFor(gClockFont, weight, size);
    };
    M12ClockFontProvider = ^UIFont *(CGFloat size) {
        return FontFor(gClockFont, WeightFor(gClockWeight), size);
    };
    M12TintProvider = ^UIColor *(void) { return ClockTint(); };
    M12WidgetsStartServices();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL, PrefsChanged, kPrefsNotif, NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    [[NSNotificationCenter defaultCenter] addObserverForName:M12ReloadNotification object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) {
        LoadPrefs();
        [gDateView setNeedsLayout];
    }];
    %init;
    HookGestureMethods();
    if (objc_getClass("SBFLockScreenDateView")) {
        %init(ClockHooks);
    } else {
        NSLog(@"[Modern1216] SBFLockScreenDateView bulunamadi");
    }
}

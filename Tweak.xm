// Modern1216 - yapimci: 4nn0y3dd
// 1) Spotlight bounce efekti (kaydirirken + birakinca)
// 2) iOS 16 tarzi kilit ekrani saat ozellestirmesi

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <substrate.h>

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
}

static void PrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    LoadPrefs();
    dispatch_async(dispatch_get_main_queue(), ^{
        [gDateView setNeedsLayout];   // saat ayarlari aninda uygulansin
    });
}

#pragma mark - Spotlight animasyonlari

static void CancelSpring(UIView *view) {
    [view.layer removeAnimationForKey:@"transform"];
}

// Mevcut boyuttan normal boyuta yaylanarak don (overshoot = bounce)
static void SpringToIdentity(UIView *view) {
    gLastBounce = CACurrentMediaTime();
    [UIView animateWithDuration:gDuration
                          delay:0
         usingSpringWithDamping:gDamping
          initialSpringVelocity:0.9
                        options:UIViewAnimationOptionAllowUserInteraction |
                                UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ view.transform = CGAffineTransformIdentity; }
                     completion:nil];
}

// Yedek: kucuk baslayip yaylanarak buyu
static void BounceFromSmall(UIView *view) {
    if (!gEnabled || !view) return;
    if (CACurrentMediaTime() - gLastBounce < 0.6) return;
    CancelSpring(view);
    view.transform = CGAffineTransformMakeScale(gScale, gScale);
    SpringToIdentity(view);
}

// Kaydirma sirasinda (percent 0..1)
static void SpotlightPull(double percent) {
    if (!gEnabled) return;
    UIView *v = gSearchVC.view;
    if (!v) return;
    gLastGesture = CACurrentMediaTime();
    CancelSpring(v);
    CGFloat p = MIN(MAX(percent, 0.0), 1.0);
    // Kaydirirken yarim yola kadar buyur, kalani birakinca yaylanir
    CGFloat s = gScale + (1.0 - gScale) * 0.5 * p;
    v.transform = CGAffineTransformMakeScale(s, s);
}

static void SpotlightComplete(BOOL showing) {
    if (!gEnabled) return;
    UIView *v = gSearchVC.view;
    if (!v) return;
    gLastGesture = CACurrentMediaTime();
    if (showing) {
        SpringToIdentity(v);
    } else {
        CancelSpring(v);
        [UIView animateWithDuration:0.2 animations:^{ v.transform = CGAffineTransformIdentity; }];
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
        if (CACurrentMediaTime() - gLastGesture < 2.0) return;
        NSLog(@"[Modern1216] fallback viewDidAppear: %@", NSStringFromClass([self class]));
        BounceFromSmall(self.view);
    }
}
%end

#pragma mark - Kilit ekrani saati (iOS 16 tarzi)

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

// iOS 16 saat yazi tiplerine en yakin iOS 12 fontlari
static UIFont *ClockFont(CGFloat size, UIFont *current) {
    UIFontWeight w = WeightFor(gClockWeight);
    NSString *f = gClockFont;
    NSString *name = nil;

    if ([f isEqualToString:@"rounded"]) {
        name = @"ArialRoundedMTBold";                       // SF Rounded benzeri
    } else if ([f isEqualToString:@"serif"]) {
        name = (w >= UIFontWeightSemibold) ? @"Georgia-Bold" : @"Georgia";   // New York benzeri
    } else if ([f isEqualToString:@"condensed"]) {
        if (w <= UIFontWeightThin)          name = @"AvenirNextCondensed-UltraLight";
        else if (w <= UIFontWeightRegular)  name = @"AvenirNextCondensed-Regular";
        else if (w <= UIFontWeightMedium)   name = @"AvenirNextCondensed-Medium";
        else if (w <= UIFontWeightSemibold) name = @"AvenirNextCondensed-DemiBold";
        else if (w <= UIFontWeightBold)     name = @"AvenirNextCondensed-Bold";
        else                                name = @"AvenirNextCondensed-Heavy";
    } else if ([f isEqualToString:@"mono"]) {
        name = (w >= UIFontWeightSemibold) ? @"Menlo-Bold" : @"Menlo-Regular";  // SF Mono benzeri
    }

    UIFont *font = name ? [UIFont fontWithName:name size:size] : nil;
    return font ?: [UIFont systemFontOfSize:size weight:w];  // SF Pro (agirlik secilebilir)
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

%group ClockHooks
%hook SBFLockScreenDateView
- (void)layoutSubviews {
    %orig;
    gDateView = self;
    ApplyClockStyle(self);
}
%end
%end

#pragma mark - Baslangic

%ctor {
    LoadPrefs();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL, PrefsChanged, kPrefsNotif, NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    %init;
    HookGestureMethods();
    if (objc_getClass("SBFLockScreenDateView")) {
        %init(ClockHooks);
    } else {
        NSLog(@"[Modern1216] SBFLockScreenDateView bulunamadi");
    }
}

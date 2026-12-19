// Modern1218 - yapimci: 4nn0y3dd
// 1) Spotlight bounce efekti (kaydirirken + birakinca)
// 2) iOS 16 tarzi kilit ekrani: saat ozellestirmesi, tarih ustte, satir ici widget,
//    saat altinda widget sirasi, kilit ekraninda uzun basarak duzenleme

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <CoreText/CoreText.h>
#import <substrate.h>
#import <notify.h>
#import <dlfcn.h>
#import <string.h>
#import <float.h>
#import <strings.h>
#import "M12Widgets.h"
#import "M12Library.h"
#import "M12Lang.h"

static NSString *const kPrefsDomain = @"com.4nn0y3dd.modern1218";
static CFStringRef const kPrefsNotif = CFSTR("com.4nn0y3dd.modern1218/prefschanged");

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
static BOOL     gBounceRelease = YES;  // birakinca yumusak yaylanma
static BOOL     gClockTapPulse = YES;  // saate dokununca kalinlik nefesi
static BOOL     gListBottom    = YES;  // bildirimleri alta yasla (iOS 16 gibi)
static BOOL     gHideUnlock    = NO;   // "Ana ekrana basin" yazisini gizle
static BOOL     gBatteryInside = YES;  // iOS 16 batarya: yuzde ikonun icinde
static BOOL     gAODEnabled    = NO;   // sahte AOD (deneysel)
static double   gAODBrightness = 0.08;
static double   gAODMinutes    = 5;    // AOD bu kadar dakika sonra ekrani tamamen kapatir (0 = hic)
static BOOL     gClockWeightAnim = YES;
static BOOL     gDockStyle     = NO;   // iOS 16 gibi yuvarlak, yuzen dock
static BOOL     gCCRound       = YES;  // Kontrol Merkezi kutulari daha yuvarlak
static BOOL     gSpotRound     = YES;  // Spotlight arama cubugu hap seklinde
static BOOL     gCC18          = YES;  // iOS 18 tarzi Kontrol Merkezi (yuvarlak kutular + kapatma oku)
static BOOL     gKeyHaptic     = YES;  // klavye titresimi
static double   gAnimWeight    = -99;  // saat kalinlik animasyonu sirasinda gecerli kalinlik
static BOOL     gWeightAnimating = NO;
static BOOL     gAODClockStyle = YES;   // AOD / ekran kilitliyken saat ince + beyaz (baska AOD tweakleriyle de)
static BOOL     gAODClockState = NO;    // su an "ekran kapali / AOD" durumunda

static CFTimeInterval gLastBounce  = 0;
static CFTimeInterval gLastGesture = 0;

static __weak UIViewController *gSearchVC = nil;
static __weak UIView *gDateView = nil;
static __weak UIView *gDockView = nil;

@interface SBSearchViewController : UIViewController
@end

@interface SBFLockScreenDateView : UIView
@end

@interface SBUICallToActionLabel : UIView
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

// Teshis: Console yerine dosyaya da yazar (Filza ile /var/mobile/Library/Modern1218-log.txt)
static void M12Dbg(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void M12Dbg(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    NSLog(@"[Modern1218] %@", s);
    NSString *p = @"/var/mobile/Library/Modern1218-log.txt";
    NSDictionary *at = [[NSFileManager defaultManager] attributesOfItemAtPath:p error:nil];
    if ([at fileSize] > 300000) [[NSFileManager defaultManager] removeItemAtPath:p error:nil];
    if (![[NSFileManager defaultManager] fileExistsAtPath:p]) [@"" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:p];
    [h seekToEndOfFile];
    [h writeData:[[NSString stringWithFormat:@"%@ %@\n", [NSDate date], s] dataUsingEncoding:NSUTF8StringEncoding]];
    [h closeFile];
}
static void M12DumpTree(UIView *v, int d, int maxd, NSMutableString *out) {
    if (out.length > 9000) return;
    [out appendFormat:@"\n%*s%@ %@ a=%.2f h=%d", d * 2, "", NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.alpha, v.hidden];
    if (d < maxd) for (UIView *s in v.subviews) M12DumpTree(s, d + 1, maxd, out);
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
    gBounceRelease = PrefBool(CFSTR("bounceRelease"), YES);
    gClockTapPulse = PrefBool(CFSTR("clockTapPulse"), YES);
    gListBottom    = PrefBool(CFSTR("listBottom"), YES);
    gHideUnlock    = PrefBool(CFSTR("hideUnlockText"), NO);
    gBatteryInside = PrefBool(CFSTR("batteryInside"), YES);
    gAODEnabled    = NO;   // kendi sahte AOD'umuz kaldirildi; baska AOD tweaklariyla saat stili uyumu var (aodClockStyle)
    gAODBrightness = PrefDouble(CFSTR("aodBrightness"), 0.08);
    gAODMinutes    = PrefDouble(CFSTR("aodMinutes"), 5);
    gAODClockStyle = PrefBool(CFSTR("aodClockStyle"), YES);
    gClockWeightAnim = PrefBool(CFSTR("clockWeightAnim"), YES);
    gDockStyle     = PrefBool(CFSTR("dockStyle"), NO);
    gCCRound       = PrefBool(CFSTR("ccRound"), YES);
    gCC18          = PrefBool(CFSTR("cc18"), YES);
    gSpotRound     = PrefBool(CFSTR("spotlightRound"), YES);
    gKeyHaptic     = PrefBool(CFSTR("keyboardHaptic"), YES);
}

static void RefreshBatteryViews(void);

static void PrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    LoadPrefs();
    dispatch_async(dispatch_get_main_queue(), ^{
        M12LangReload();
        [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
        [gDateView setNeedsLayout];   // saat / widget ayarlari aninda uygulansin
        RefreshBatteryViews();
        [gDockView setNeedsLayout];
    });
}

#pragma mark - Spotlight animasyonlari
//
// Onceki surumlerde butun Spotlight view'i kuculuyordu. Bulanik arka plan da onunla
// birlikte kuculdugu icin kenarlarda "kesilmis" gibi bosluklar kaliyordu.
// Simdi arka plan (blur / backdrop) yerinde kalir, sadece icerik (arama cubugu,
// sonuclar, Vazgec dugmesi) ekranin ortasina dogru kuculur ve boyutu asla 1.0'i gecmez.

static NSString *const kBounceKey = @"m12bounce";
static CGFloat gCurScale = 1.0;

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

static NSValue *ScaleVal(CGFloat s) { return [NSValue valueWithCATransform3D:CATransform3DMakeScale(s, s, 1)]; }

// ONEMLI: Spotlight'in kendi transform'unu (layer.transform) ASLA degistirmiyoruz. Onceki surumler onu sifirlayinca
// Spotlight'in kendi konumu bozuluyor ve her acilista biraz daha asagi iniyordu. Efekt, modelden bagimsiz
// "toplamali" (additive) animasyonlarla uygulanir; animasyon silinince geriye hicbir iz kalmaz.
static void SetScale(CGFloat s) {
    gCurScale = s;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *v in SpotlightTargets()) {
        [v.layer removeAnimationForKey:kBounceKey];
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform"];
        a.fromValue = ScaleVal(s);
        a.toValue = ScaleVal(s);
        a.additive = YES;
        a.duration = 1000;
        a.removedOnCompletion = NO;
        a.fillMode = kCAFillModeBoth;
        [v.layer addAnimation:a forKey:kBounceKey];
    }
    [CATransaction commit];
}

static void CancelSpring(void) {
    for (UIView *v in SpotlightTargets()) [v.layer removeAnimationForKey:kBounceKey];
    gCurScale = 1.0;
}

// Gercek yay fizigi: tek, kucuk tasma ve yumusak yerlesme (top gibi seken yok). Boyut 1.0'i gecmez.
static void SpringToIdentity(void) {
    gLastBounce = CACurrentMediaTime();
    NSArray<UIView *> *targets = SpotlightTargets();
    if (!targets.count) return;
    CGFloat cur = MIN(MAX(gCurScale, 0.5), 1.0);
    double zeta = 0.52 + 0.3 * MIN(MAX(gDamping, 0.1), 1.0);
    double stiffness = 280.0;
    double damping = 2.0 * zeta * sqrt(stiffness);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *v in targets) {
        CASpringAnimation *anim = [CASpringAnimation animationWithKeyPath:@"transform"];
        anim.mass = 1.0;
        anim.stiffness = stiffness;
        anim.damping = damping;
        anim.initialVelocity = 0.0;
        anim.fromValue = ScaleVal(cur);
        anim.toValue = ScaleVal(1.0);
        anim.additive = YES;
        anim.duration = anim.settlingDuration;
        [v.layer removeAnimationForKey:kBounceKey];
        [v.layer addAnimation:anim forKey:kBounceKey];
    }
    [CATransaction commit];
    gCurScale = 1.0;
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
    SetScale(gScale + (1.0 - gScale) * 0.5 * p);
}

static void SpotlightComplete(BOOL showing) {
    if (!gEnabled || !gSearchVC.view) return;
    gLastGesture = CACurrentMediaTime();
    if (showing && gBounceRelease) {
        SpringToIdentity();
    } else {   // yaylanma yok: sadece yumusakca normal boyuta don
        CGFloat cur = MIN(MAX(gCurScale, 0.5), 1.0);
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        for (UIView *v in SpotlightTargets()) {
            [v.layer removeAnimationForKey:kBounceKey];
            CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"transform"];
            a.fromValue = ScaleVal(cur);
            a.toValue = ScaleVal(1.0);
            a.additive = YES;
            a.duration = 0.2;
            [v.layer addAnimation:a forKey:kBounceKey];
        }
        [CATransaction commit];
        gCurScale = 1.0;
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
                    NSLog(@"[Modern1218] changedPercentComplete hook: %s", class_getName(cls));
                }
            } else if (s == selD && strchr(enc, 'B')) {
                IMP orig = NULL;
                MSHookMessageEx(cls, s, (IMP)Hook_completed, &orig);
                if (orig) {
                    gOrigCompleted[NSStringFromClass(cls)] = [NSValue valueWithPointer:(void *)orig];
                    NSLog(@"[Modern1218] completedShowing hook: %s", class_getName(cls));
                }
            }
        }
        if (ms) free(ms);
    }
    if (classes) free(classes);
    if (!gGestureHooked) NSLog(@"[Modern1218] UYARI: changedPercentComplete metodu bulunamadi");
}

#pragma mark - Spotlight hook'lari

static BOOL IsSpotlightVC(UIViewController *vc) {
    NSString *n = NSStringFromClass([vc class]);
    return [n isEqualToString:@"SBSearchViewController"] ||
           [n isEqualToString:@"SBHomeScreenSpotlightViewController"] ||
           [n isEqualToString:@"SPUISearchViewController"];
}

// Sadece KENDI animasyonlarimizi sil (Spotlight'in kendi transform'una dokunma)
static void ResetSpotlightTransforms(void) {
    UIView *root = gSearchVC.view;
    gCurScale = 1.0;
    if (!root) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [root.layer removeAnimationForKey:kBounceKey];
    for (UIView *v in root.subviews) [v.layer removeAnimationForKey:kBounceKey];
    [CATransaction commit];
}

static void LeaveAODClock(void);
static void StartWeightAnimAfter(double delay);
static void RunWeightAnim(double from, double to, double delay, double dur, BOOL pulse);

static UITextField *FindTextField(UIView *v, int d) {
    if (d > 8) return nil;
    for (UIView *s in v.subviews) {
        if ([s isKindOfClass:[UITextField class]]) return (UITextField *)s;
        UITextField *r = FindTextField(s, d + 1);
        if (r) return r;
    }
    return nil;
}

// iOS 16 gibi: arama cubugu hap (tam yuvarlak)
static void RoundSpotlightField(UIViewController *vc) {
    UITextField *tf = FindTextField(vc.view, 0);
    if (!tf || tf.bounds.size.height < 10) return;
    tf.layer.cornerRadius = tf.bounds.size.height / 2.0;
    tf.layer.masksToBounds = YES;
}

%group SBHooks
%hook UIViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if (gSpotRound && IsSpotlightVC(self)) RoundSpotlightField(self);
}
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
        ResetSpotlightTransforms();
    }
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    if (IsSpotlightVC(self)) ResetSpotlightTransforms();   // her kapanista temiz basla: birikme yok
}
// Yedek: kaydirma hook'u calismazsa Spotlight acilinca bounce yap
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (IsSpotlightVC(self)) {
        if (!gBounceRelease) return;   // yaylanma kapali
        if (gGestureHooked) return;    // kaydirma hook'u calisiyor: yedek bounce gereksiz (Spotlight'in asagi kaymasina yol aciyordu)
        if (CACurrentMediaTime() - gLastGesture < 2.0) return;
        NSLog(@"[Modern1218] fallback viewDidAppear: %@", NSStringFromClass([self class]));
        BounceFromSmall();
    }
}
%end

%hook UIApplication
- (void)sendEvent:(UIEvent *)e {
    if (gAODClockState && e.type == UIEventTypeTouches) {
        for (UITouch *t in e.allTouches) {
            if (t.phase == UITouchPhaseBegan) {   // AOD'dayken ekrana dokunma = uyanma
                dispatch_async(dispatch_get_main_queue(), ^{ LeaveAODClock(); StartWeightAnimAfter(0.0); });
                break;
            }
        }
    }
    %orig;
}
%end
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
    if (gAODClockState) return [UIColor whiteColor];   // AOD: saat her zaman beyaz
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
static NSString *const kFontDir = @"/Library/Modern1218/Fonts";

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
    NSLog(@"[Modern1218] ozel fontlar: %@", gCustomFontNames);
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

// Font olusturmak (ozellikle klasordeki fontlari taramak) pahali: sonuclari onbellekte tut
static NSMutableDictionary *gClockFontCache;
static NSString *gClockFontCacheSig;

static UIFont *ClockFont(CGFloat size, UIFont *current) {
    NSString *sig = [NSString stringWithFormat:@"%@|%.2f", gClockFont, size];
    if (![sig isEqualToString:gClockFontCacheSig]) {
        gClockFontCache = [NSMutableDictionary dictionary];
        gClockFontCacheSig = sig;
    }
    NSString *key;
    UIFontWeight w;
    if (gAnimWeight > -50) {   // animasyon: agirligi 41 basamaga yuvarla
        const double lo = UIFontWeightUltraLight, hi = UIFontWeightBlack;
        int q = (int)lround((gAnimWeight - lo) / (hi - lo) * 40.0);
        q = MAX(0, MIN(40, q));
        w = (UIFontWeight)(lo + q / 40.0 * (hi - lo));
        key = [NSString stringWithFormat:@"a%d", q];
    } else if (gAODClockState) {   // AOD: ince
        w = UIFontWeightThin;
        key = @"aod";
    } else {
        w = WeightFor(gClockWeight);
        key = [@"s" stringByAppendingString:gClockWeight ?: @""];
    }
    UIFont *f = gClockFontCache[key];
    if (!f) {
        f = FontFor(gClockFont, w, size);
        if (f) gClockFontCache[key] = f;
    }
    return f;
}

static id SafeValue(id obj, NSString *key) {
    @try { return [obj valueForKey:key]; } @catch (__unused NSException *e) { return nil; }
}

static const void *kBaseSizeKey = &kBaseSizeKey;

static void TintDeep(UIView *v, UIColor *c, int depth) {
    if (depth > 3) return;
    v.tintColor = c;
    if ([v isKindOfClass:[UILabel class]]) ((UILabel *)v).textColor = c;
    for (UIView *s in v.subviews) TintDeep(s, c, depth + 1);
}

static void ApplyColor(id label, UIColor *color) {
    if (!label || !color) return;
    BOOL did = NO;
    if ([label respondsToSelector:@selector(setTextColor:)]) {
        UIColor *cur = nil;
        if ([label respondsToSelector:@selector(textColor)]) {
            cur = ((UIColor *(*)(id, SEL))objc_msgSend)(label, @selector(textColor));
        }
        if (![cur isKindOfClass:[UIColor class]] || !CGColorEqualToColor(cur.CGColor, color.CGColor)) {
            ((void (*)(id, SEL, UIColor *))objc_msgSend)(label, @selector(setTextColor:), color);
        }
        did = YES;
    } else {
        static BOOL logged;
        if (!logged) { logged = YES; NSLog(@"[Modern1218] %@ setTextColor: desteklemiyor; tintColor ile deneniyor", NSStringFromClass([label class])); }
    }
    // Legibility etiketleri metni sablon gorsel olarak cizebilir: tintColor da ayni renge cekilir
    if ([label isKindOfClass:[UIView class]]) {
        UIView *v = (UIView *)label;
        BOOL needs = !did || ![v.tintColor isEqual:color];
        if (needs) TintDeep(v, color, 0);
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
    static const void *kOrigColorKey = &kOrigColorKey;
    static const void *kNormalColorKey = &kNormalColorKey;   // AOD disindaki son gercek renk
    id dsub = SafeValue(dateView, @"_dateSubtitleView");
    id dlbl = dsub ? SafeValue(dsub, @"_label") : nil;
    id dateTarget = dlbl ?: dsub;
    if (color) {
        if (gAODClockState) {   // AOD: AOD oncesindeki gercek rengi sakla (cikista geri verilecek)
            for (id lab in @[timeLabel, dateTarget ?: [NSNull null]]) {
                if (lab == (id)[NSNull null] || objc_getAssociatedObject(lab, kOrigColorKey)) continue;
                UIColor *normal = objc_getAssociatedObject(lab, kNormalColorKey);
                if (!normal && [lab respondsToSelector:@selector(textColor)]) {
                    UIColor *cur = ((UIColor *(*)(id, SEL))objc_msgSend)(lab, @selector(textColor));
                    if ([cur isKindOfClass:[UIColor class]]) normal = cur;
                }
                if (normal) objc_setAssociatedObject(lab, kOrigColorKey, normal, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
        ApplyColor(timeLabel, color);
        if (gClockDateColor || gAODClockState) ApplyColor(dateTarget, color);
    } else {
        // AOD'dan cikis: saklanan orijinal renkleri geri ver; normalde ise son gercek rengi hatirla
        for (id lab in @[timeLabel, dateTarget ?: [NSNull null]]) {
            if (lab == (id)[NSNull null]) continue;
            UIColor *orig = objc_getAssociatedObject(lab, kOrigColorKey);
            if (orig) { ApplyColor(lab, orig); objc_setAssociatedObject(lab, kOrigColorKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
            else if (!gAODClockState && [lab respondsToSelector:@selector(textColor)]) {
                UIColor *cur2 = ((UIColor *(*)(id, SEL))objc_msgSend)(lab, @selector(textColor));
                if ([cur2 isKindOfClass:[UIColor class]]) objc_setAssociatedObject(lab, kNormalColorKey, cur2, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }
    if (changed) NSLog(@"[Modern1218] saat stili uygulandi: %@ %.0f", target.fontName, target.pointSize);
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
                      [n rangeOfString:@"CombinedList"].location != NSNotFound ||
                      [n rangeOfString:@"DashBoardNotification"].location != NSNotFound) &&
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
        if (found.count) NSLog(@"[Modern1218] ipucu view'lari: %lu", (unsigned long)found.count);
    }
    CGAffineTransform want = CGAffineTransformMakeTranslation(0, total);
    for (UIView *h in gHints) {
        if (!CGAffineTransformEqualToTransform(h.transform, want)) h.transform = want;
    }
}

// Liste view'inin kendisi scroll view degilse icindeki ilk scroll / collection view'i bul
static UIScrollView *FirstScroll(UIView *root, int depth) {
    if (depth > 4) return nil;
    for (UIView *s in root.subviews) {
        if ([s isKindOfClass:[UIScrollView class]]) return (UIScrollView *)s;
        UIScrollView *r = FirstScroll(s, depth + 1);
        if (r) return r;
    }
    return nil;
}

// Hata ayiklama: view agacini Console'a yaz (en fazla `budget` satir)
static void DumpTree(UIView *v, int depth, int maxDepth, int *budget) {
    if (depth > maxDepth || *budget <= 0) return;
    (*budget)--;
    NSMutableString *ind = [NSMutableString string];
    for (int i = 0; i < depth; i++) [ind appendString:@"  "];
    NSLog(@"[Modern1218] agac %@%@ %@%@", ind, NSStringFromClass([v class]), NSStringFromCGRect(v.frame), v.hidden ? @" (gizli)" : @"");
    for (UIView *s in v.subviews) DumpTree(s, depth + 1, maxDepth, budget);
}

// Listedeki GORUNEN yazilarin (bildirim basligi / metni) en alt siniri, pencere koordinatinda
static void CollectLabelBounds(UIView *root, UIView *window, CGFloat *maxY, int *count, int depth) {
    if (depth > 14) return;
    for (UIView *s in root.subviews) {
        if (s.hidden || s.alpha < 0.05) continue;
        if ([s isKindOfClass:[UILabel class]]) {
            NSString *t = ((UILabel *)s).text.lowercaseString;
            if (t.length == 0) continue;
            if ([t containsString:@"older notification"] || [t containsString:@"eski bildirim"]) continue;
            CGRect r = [s.superview convertRect:s.frame toView:window];
            if (r.size.height < 1) continue;
            if (CGRectGetMaxY(r) > *maxY) *maxY = CGRectGetMaxY(r);
            (*count)++;
        } else {
            CollectLabelBounds(s, window, maxY, count, depth + 1);
        }
    }
}

static BOOL ViewShown(UIView *v) {
    for (UIView *p = v; p; p = p.superview) {
        if (p.hidden || p.alpha < 0.05) return NO;
    }
    return v.window != nil;
}

static CGFloat gWidgetShift = 0;
static CGFloat gLastTotal = 0;
static CGFloat gLastLogTotal = -1;
static BOOL gShiftApplied = NO;
static NSTimer *gListTimer;

static void ShiftList(UIView *dateView, CGFloat shift);

// Bildirimler alta yaslaniyorsa: yeni bildirim gelince / liste degisince yeniden hesapla
static void EnsureListTimer(void) {
    if (!gListBottom) {
        [gListTimer invalidate];
        gListTimer = nil;
        return;
    }
    if (gListTimer) return;
    gListTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        UIView *dv = gDateView;
        if (!gListBottom || !dv || !ViewShown(dv)) return;
        ShiftList(dv, gWidgetShift);
    }];
}

// Widget sirasi icin yer acmak uzere bildirim listesini asagi kaydir.
// "Alta yasla" aciksa bildirimler iOS 16 gibi ekranin altina iner: listede gorunen yazilarin
// alt siniri olculur, ekranin altindaki bosluga gore liste kaydirilir.
static void ShiftList(UIView *dateView, CGFloat shift) {
    gWidgetShift = shift;
    EnsureListTimer();
    UIView *lv = gListView;
    if (!lv || !lv.window) {
        gListView = nil;
        gShiftApplied = NO;
        if ((shift == 0 && !gListBottom) || !dateView.window) { ApplyHints(dateView, 0); return; }
        CFTimeInterval now = CACurrentMediaTime();
        if (now - gListSearchAt < 1.0) return;
        gListSearchAt = now;
        lv = FindListView(dateView.window, dateView, 0);
        if (!lv) {
            NSLog(@"[Modern1218] bildirim listesi bulunamadi");
            static BOOL dumped;
            if (!dumped) { dumped = YES; int budget = 160; DumpTree(dateView.window, 0, 7, &budget); }
            return;
        }
        NSLog(@"[Modern1218] bildirim listesi: %@ %@", NSStringFromClass([lv class]), NSStringFromCGRect(lv.frame));
        gListView = lv;
    }

    CGFloat total = shift;
    if (gListBottom) {
        UIWindow *w = lv.window;
        UIScrollView *sv = [lv isKindOfClass:[UIScrollView class]] ? (UIScrollView *)lv : FirstScroll(lv, 0);
        BOOL busy = sv && (sv.isTracking || sv.isDragging || sv.isDecelerating);
        BOOL animating = gShiftApplied && lv.layer.animationKeys.count > 0;   // kendi animasyonumuz / sistem animasyonu
        if (busy || animating) {
            total = gLastTotal;                      // kullanici kaydirirken yerinde birak
        } else {
            CGFloat maxY = -1; int n = 0;
            CollectLabelBounds(lv, w, &maxY, &n, 0);
            if (n > 0) {
                CGFloat H = w.bounds.size.height;
                CGFloat reserve = 96.0 + w.safeAreaInsets.bottom;       // altta kamera / kilit ipucu payi
                CGFloat base = maxY - lv.transform.ty + 14.0;           // kaydirma olmadan alt sinir + kart boslugu
                CGFloat want = (H - reserve) - base;
                if (want > total) total = MIN(floor(want), H * 0.8);
                if (fabs(total - gLastLogTotal) > 1) {
                    gLastLogTotal = total;
                    NSLog(@"[Modern1218] alta yasla: yazi=%d altSinir=%.0f ekran=%.0f kaydirma=%.0f", n, base, H, total);
                }
            } else {
                static BOOL dumped2;
                if (!dumped2) {
                    dumped2 = YES;
                    NSLog(@"[Modern1218] alta yasla: listede gorunen yazi yok (bildirim yok ya da yazilar UILabel degil)");
                    int budget = 80; DumpTree(lv, 0, 6, &budget);
                }
            }
        }
    }

    CGAffineTransform want = CGAffineTransformMakeTranslation(0, total);
    if (!CGAffineTransformEqualToTransform(lv.transform, want)) {
        if (gShiftApplied && fabs(lv.transform.ty - total) > 1.0) {
            [UIView animateWithDuration:0.25 delay:0 options:(UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction) animations:^{ lv.transform = want; } completion:nil];
        } else {
            lv.transform = want;
        }
    }
    gShiftApplied = YES;
    gLastTotal = total;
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
- (void)clockTap:(UITapGestureRecognizer *)g;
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

// iOS 16: saate dokununca kalinlik "nefes alir"
- (void)clockTap:(UITapGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded || !gClockTapPulse || !gClockWeightAnim || gAODClockState || gWeightAnimating) return;
    double w = WeightFor(gClockWeight);
    RunWeightAnim(w, w, 0.0, 0.45, YES);
    UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [h impactOccurred];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr shouldReceiveTouch:(UITouch *)touch {
    UIView *dv = gDateView;
    UIWindow *w = dv.window;
    if ([gr isKindOfClass:[UITapGestureRecognizer class]]) {   // sadece saat yazisinin ustu
        id tl2 = SafeValue(dv, @"_timeLabel");
        if (!gClockTapPulse || !w || ![tl2 isKindOfClass:[UIView class]] || [M12Editor isShownInWindow:w]) return NO;
        UIView *t2 = (UIView *)tl2;
        CGRect r = [t2.superview convertRect:t2.frame toView:w];
        return CGRectContainsPoint(CGRectInset(r, -10, -10), [touch locationInView:w]);
    }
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
    UITapGestureRecognizer *tp = [[UITapGestureRecognizer alloc] initWithTarget:[M12Gate shared] action:@selector(clockTap:)];
    tp.cancelsTouchesInView = NO;
    tp.delaysTouchesBegan = NO;
    tp.delaysTouchesEnded = NO;
    tp.delegate = [M12Gate shared];
    [w addGestureRecognizer:tp];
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

static void StartWeightAnim(void);

%group ClockHooks
%hook SBFLockScreenDateView
- (void)didMoveToWindow {
    %orig;
    if (self.window) { gDateView = self; StartWeightAnim(); }   // kilit ekrani gorununce kalinlik animasyonu
}
- (void)layoutSubviews {
    %orig;
    gDateView = self;
    ApplyLockScreen(self);
}
%end
%end

%group UnlockHooks
%hook SBUICallToActionLabel
- (void)layoutSubviews {
    %orig;
    if (gHideUnlock) self.hidden = YES;
}
%end
%end

#pragma mark - Saat kalinlik animasyonu (iOS 16 uyanis)

static NSTimer *gWeightTimer;
static BOOL gWasAODClock = NO;

static void WeightFinish(void) {
    [gWeightTimer invalidate];
    gWeightTimer = nil;
    gAnimWeight = -99;
    gWeightAnimating = NO;
    UIView *d = gDateView;
    if (d) { ApplyClockStyle(d); [d setNeedsLayout]; }
}

// Genel kalinlik animasyonu: from -> to (pulse ise from -> Regular -> from). 60 Hz.
static void RunWeightAnim(double from, double to, double delay, double dur, BOOL pulse) {
    UIView *d = gDateView;
    if (!d) return;
    [gWeightTimer invalidate];
    CFTimeInterval t0 = CACurrentMediaTime() + delay;
    gWeightAnimating = YES;
    gAnimWeight = from;
    ApplyClockStyle(d);
    gWeightTimer = [NSTimer timerWithTimeInterval:1.0 / 60.0 repeats:YES block:^(NSTimer *t) {
        UIView *dv = gDateView;
        double p = (CACurrentMediaTime() - t0) / dur;
        if (!dv || p >= 1.0) { WeightFinish(); return; }
        if (p < 0.0) p = 0.0;
        double w;
        if (pulse) w = from + (0.0 - from) * sin(M_PI * p);
        else w = from + (to - from) * (1.0 - pow(1.0 - p, 2.5));   // hizli baslar, yumusak biter
        if (fabs(w - gAnimWeight) < 0.0005) return;
        gAnimWeight = w;
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        ApplyClockStyle(dv);
        [CATransaction commit];
    }];
    [[NSRunLoop mainRunLoop] addTimer:gWeightTimer forMode:NSRunLoopCommonModes];
    // emniyet: ne olursa olsun animasyon durumu takili kalmasin
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((delay + dur + 0.5) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (gWeightAnimating && CACurrentMediaTime() - t0 > dur) WeightFinish();
    });
}

// Uyanis / kilit ekrani gorunumu: ince -> ayardaki kalinlik. Ekran daha yeni aydinlandigi icin
// `delay` sn gecikmeyle baslar; bekleme sirasinda saat ince halde durur.
// Hedef kalinlik inceyse saat "nefes alir" (hedeften Regular'a cikip geri doner).
static void StartWeightAnimAfter(double delay) {
    if (!gClockWeightAnim || !gClockEnabled || !gDateView || gAODClockState) return;   // AOD sirasinda kalinlasma yok
    static CFTimeInterval lastStart = 0;
    CFTimeInterval nowT = CACurrentMediaTime();
    if (nowT - lastStart < 0.8) return;   // ayni uyanis icin birden fazla tetikleyici olabilir
    lastStart = nowT;
    {   // widget'lar da saatle birlikte belirginlesir
        UIView *wb = objc_getAssociatedObject(gDateView, kBarKey);
        if (wb) {
            wb.alpha = 0.3;
            [UIView animateWithDuration:0.5 delay:delay options:UIViewAnimationOptionCurveEaseOut animations:^{ wb.alpha = 1.0; } completion:nil];
        }
    }
    double to = WeightFor(gClockWeight);
    BOOL pulse = (to <= -0.45);
    double from = pulse ? to : (gWasAODClock ? (double)UIFontWeightThin : (double)UIFontWeightUltraLight);
    gWasAODClock = NO;
    NSLog(@"[Modern1218] kalinlik animasyonu: %.2f -> %.2f (%@, gecikme %.2f)", from, to, pulse ? @"nefes" : @"kalinlasma", delay);
    RunWeightAnim(from, to, delay, 0.5, pulse);
}

static void StartWeightAnim(void) { StartWeightAnimAfter(0.0); }

// Ekran kilitlenince / AOD'a girince: saat inceler ve beyaz olur (kilit ekrani gorunur kaldigi surece,
// ornegin baska bir AOD tweaki kullaniliyorsa). Cikista StartWeightAnimAfter ince halden kalinlastirir.
static NSTimer *gAODColorTimer;

// Ekran kararirken sistem saat rengini (legibility) kendi basina sifirlayabiliyor; AOD suresince
// stili sik aralikla yeniden uygula (renk zaten ayniysa hicbir sey yapmaz).
static void StartAODColorTimer(void) {
    if (gAODColorTimer) return;
    gAODColorTimer = [NSTimer timerWithTimeInterval:0.2 repeats:YES block:^(NSTimer *t) {
        UIView *d = gDateView;
        if (!gAODClockState || !d) {
            [t invalidate];
            if (gAODColorTimer == t) gAODColorTimer = nil;
            return;
        }
        if (gWeightAnimating) return;   // animasyon zaten her karede uyguluyor
        ApplyClockStyle(d);
        [d setNeedsLayout];             // widget / tarih satiri rengi de guncellensin
    }];
    [[NSRunLoop mainRunLoop] addTimer:gAODColorTimer forMode:NSRunLoopCommonModes];
}

static void EnterAODClock(void) {
    if (!gAODClockStyle || !gClockEnabled || gAODClockState) return;
    gAODClockState = YES;
    gWasAODClock = YES;
    StartAODColorTimer();
    UIView *d = gDateView;
    if (!d) return;
    double from = WeightFor(gClockWeight), to = UIFontWeightThin;
    NSLog(@"[Modern1218] AOD saat stili: ince + beyaz (%.2f -> %.2f)", from, to);
    if (!gClockWeightAnim || from <= to + 0.02) { ApplyClockStyle(d); [d setNeedsLayout]; return; }
    RunWeightAnim(from, to, 0.0, 0.45, NO);
}

static void LeaveAODClock(void) {
    if (!gAODClockState) return;
    gAODClockState = NO;   // gWasAODClock acik kalir: uyanis animasyonu ince halden baslar
    UIView *d = gDateView;
    if (d) { ApplyClockStyle(d); [d setNeedsLayout]; }
}

#pragma mark - Sahte AOD (deneysel)

@interface SBBacklightController : NSObject
@end

static UIWindow *gAODWindow;
static UILabel *gAODTime, *gAODDate;
static NSTimer *gAODTimer;
static BOOL gAODShown = NO;
static BOOL gAODBypass = NO;     // kendi cagrimiz: hook'u atla
static BOOL gAODExpired = NO;    // sure doldu, ekran gercekten kapali: tekrar AOD acma
static BOOL gSawBlank = NO;      // hasBlankedScreen bildirimi 1 degerini en az bir kez gonderdi
static int gBlankTok = 0;
static CFTimeInterval gAODStart = 0;
static CFTimeInterval gPostAODUntil = 0;   // AOD sonrasi bu ana kadar ana tus = dogrudan sifre ekrani

static float AODFactor(void) { return (float)MAX(0.02, MIN(gAODBrightness, 0.4)); }

static BOOL ScreenBlanked(void) {
    uint64_t st = 0;
    if (gBlankTok) notify_get_state(gBlankTok, &st);
    return st != 0;
}

static void AODUpdate(void) {
    NSDate *now = [NSDate date];
    NSDateFormatter *f = [[NSDateFormatter alloc] init];
    f.locale = [NSLocale currentLocale];
    f.dateFormat = [NSDateFormatter dateFormatFromTemplate:@"jmm" options:0 locale:f.locale];
    NSString *t = [f stringFromDate:now];
    // 12 saatlik formatta AM/PM ekini at: yalnizca saat:dakika
    NSRange sp = [t rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]];
    if (sp.location != NSNotFound) t = [t substringToIndex:sp.location];
    if (![gAODTime.text isEqualToString:t]) gAODTime.text = t;
    f.dateFormat = @"EEEE d MMMM";
    NSString *d = [f stringFromDate:now];
    if (![gAODDate.text isEqualToString:d]) gAODDate.text = d;
}

static void AODHide(void) {
    if (!gAODShown) return;
    gAODShown = NO;
    [gAODTimer invalidate];
    gAODTimer = nil;
    UIWindow *w = gAODWindow;
    [UIView animateWithDuration:0.15 animations:^{ w.alpha = 0.0; } completion:^(BOOL fin) {
        if (!gAODShown) w.hidden = YES;   // arada tekrar acildiysa dokunma
    }];
}

// Sure dolunca: AOD'u kapat ve ekrani gercekten karart
static void AODExpire(void) {
    if (!gAODShown) return;
    NSLog(@"[Modern1218] AOD suresi doldu");
    gAODExpired = YES;
    AODHide();
    Class bcc = objc_getClass("SBBacklightController");
    id bc = ([bcc respondsToSelector:@selector(sharedInstance)]) ? ((id (*)(id, SEL))objc_msgSend)(bcc, @selector(sharedInstance)) : nil;
    if (bc && [bc respondsToSelector:@selector(setBacklightFactor:source:)]) {
        gAODBypass = YES;
        ((void (*)(id, SEL, float, long long))objc_msgSend)(bc, @selector(setBacklightFactor:source:), 0.0f, 0LL);
        gAODBypass = NO;
    }
}

static void AODTick(void) {
    AODUpdate();
    if (gSawBlank && !ScreenBlanked()) { AODHide(); return; }   // ekran uyanmis ama hook kacirmis
    if (gAODMinutes > 0 && CACurrentMediaTime() - gAODStart > gAODMinutes * 60.0) AODExpire();
}

static void AODShow(void) {
    if (!gAODEnabled || gAODShown || gAODExpired) return;
    gAODShown = YES;
    gPostAODUntil = DBL_MAX;
    gAODStart = CACurrentMediaTime();
    CGRect b = [UIScreen mainScreen].bounds;
    if (!gAODWindow) {
        gAODWindow = [[UIWindow alloc] initWithFrame:b];
        gAODWindow.windowLevel = UIWindowLevelAlert + 5000;
        gAODWindow.backgroundColor = [UIColor blackColor];
        gAODWindow.userInteractionEnabled = NO;
        UIViewController *vc = [[UIViewController alloc] init];
        vc.view.backgroundColor = [UIColor blackColor];
        gAODWindow.rootViewController = vc;
        gAODDate = [[UILabel alloc] init];
        gAODDate.textAlignment = NSTextAlignmentCenter;
        gAODDate.textColor = [UIColor colorWithWhite:1 alpha:0.9];
        gAODTime = [[UILabel alloc] init];
        gAODTime.textAlignment = NSTextAlignmentCenter;
        gAODTime.textColor = [UIColor whiteColor];
        gAODTime.adjustsFontSizeToFitWidth = YES;
        gAODTime.minimumScaleFactor = 0.5;
        [vc.view addSubview:gAODDate];
        [vc.view addSubview:gAODTime];
    }
    gAODWindow.frame = b;
    gAODWindow.rootViewController.view.frame = b;
    gAODDate.font = FontFor(gClockFont, UIFontWeightSemibold, 20.0);
    gAODTime.font = FontFor(gClockFont, UIFontWeightLight, 104.0);
    CGFloat y = b.size.height * 0.34;
    gAODDate.frame = CGRectMake(20, y, b.size.width - 40, 26);
    gAODTime.frame = CGRectMake(20, y + 26, b.size.width - 40, 120);
    AODUpdate();
    gAODWindow.alpha = 1.0;
    gAODWindow.hidden = NO;
    [gAODTimer invalidate];
    gAODTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t) { AODTick(); }];
    NSLog(@"[Modern1218] AOD acildi");
}

static void AODWake(void) {   // ekran gercekten acildi
    gAODExpired = NO;
    if (gAODShown) gPostAODUntil = CACurrentMediaTime() + 15.0;
    AODHide();
}

// AOD'dan uyanirken ana tusa basilinca dogrudan sifre / Touch ID ekranini ac
static void AODUnlockAttempt(void) {
    static CFTimeInterval last = 0;
    CFTimeInterval n = CACurrentMediaTime();
    if (n - last < 1.0) return;
    last = n;
    Class mc = objc_getClass("SBLockScreenManager");
    if (!mc || ![mc respondsToSelector:@selector(sharedInstance)]) return;
    id mgr = ((id (*)(id, SEL))objc_msgSend)(mc, @selector(sharedInstance));
    if (!mgr) return;
    if ([mgr respondsToSelector:@selector(isUILocked)]) {
        BOOL locked = ((BOOL (*)(id, SEL))objc_msgSend)(mgr, @selector(isUILocked));
        if (!locked) return;
    }
    SEL u = @selector(unlockUIFromSource:withOptions:);
    if ([mgr respondsToSelector:u]) {
        NSLog(@"[Modern1218] AOD: ana tus -> unlockUIFromSource");
        ((void (*)(id, SEL, int, id))objc_msgSend)(mgr, u, 6, nil);
    } else {
        NSLog(@"[Modern1218] AOD: unlockUIFromSource:withOptions: bulunamadi");
    }
}

static NSMutableDictionary *gHomeOrigs;

static void HomeDownHook(id self, SEL _cmd, intptr_t a, intptr_t b, intptr_t c) {
    BOOL wasAODClock = gAODClockState;   // orijinalden ONCE bak
    NSValue *v = nil;
    for (Class k = object_getClass(self); k && !v; k = class_getSuperclass(k)) {
        v = gHomeOrigs[[NSString stringWithFormat:@"%s|%s", class_getName(k), sel_getName(_cmd)]];
    }
    if (v) ((void (*)(id, SEL, intptr_t, intptr_t, intptr_t))[v pointerValue])(self, _cmd, a, b, c);
    if (wasAODClock) {
        dispatch_async(dispatch_get_main_queue(), ^{ LeaveAODClock(); StartWeightAnimAfter(0.1); });
    }
    if ([M12Library isOpen]) dispatch_async(dispatch_get_main_queue(), ^{ [M12Library closeIfOpen]; });   // ana tus kitapligi kapatir
}

static void InitHomeHook(void) {
    gHomeOrigs = [NSMutableDictionary dictionary];
    Class cls = objc_getClass("SBHomeHardwareButton");
    if (!cls) { NSLog(@"[Modern1218] SBHomeHardwareButton bulunamadi (AOD'dan ana tusla sifre ekrani calismaz)"); return; }
    unsigned int mc = 0;
    Method *ms = class_copyMethodList(cls, &mc);
    int hooked = 0;
    for (unsigned int i = 0; i < mc; i++) {
        SEL s = method_getName(ms[i]);
        const char *nm = sel_getName(s);
        if (!strstr(nm, "initialButtonDown") && !strstr(nm, "buttonDown:")) continue;
        const char *enc = method_getTypeEncoding(ms[i]);
        if (!enc || enc[0] != 'v' || method_getNumberOfArguments(ms[i]) != 3) continue;
        IMP orig = NULL;
        MSHookMessageEx(cls, s, (IMP)HomeDownHook, &orig);
        if (orig) {
            gHomeOrigs[[NSString stringWithFormat:@"%s|%s", class_getName(cls), nm]] = [NSValue valueWithPointer:(void *)orig];
            hooked++;
            NSLog(@"[Modern1218] ana tus hook: %s", nm);
        }
    }
    if (ms) free(ms);
    if (!hooked) NSLog(@"[Modern1218] ana tus metodu bulunamadi");
}

// Ekran sonerken tamamen kapatmak yerine cok dusuk parlakliga cek ve sadece saati goster
static void BacklightObserved(float f);

%group AODHooks
%hook SBBacklightController
- (void)setBacklightFactor:(float)f source:(long long)src {
    %orig;
    BacklightObserved(f);
}
%end
%end

%group AODHooks2
%hook SBBacklightController
- (void)_animateBacklightToFactor:(float)f duration:(double)d source:(long long)src silently:(BOOL)b completion:(id)c {
    %orig;
    BacklightObserved(f);
}
%end
%end

static BOOL DeviceLocked(void) {
    Class mc = objc_getClass("SBLockScreenManager");
    if (!mc || ![mc respondsToSelector:@selector(sharedInstance)]) return NO;
    id mgr = ((id (*)(id, SEL))objc_msgSend)(mc, @selector(sharedInstance));
    if (!mgr || ![mgr respondsToSelector:@selector(isUILocked)]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, @selector(isUILocked));
}

// Parlaklik degisimi (kilitliyken dusukse = ekran kapaniyor / AOD): saat stili durumunu guncelle.
// Baska bir AOD tweaki ekrani kisik tutsa bile bu metodlardan gecer.
static void BacklightObserved(float f) {
    if (!gAODClockStyle) return;
    if (f <= 0.3f) {
        if (!gAODClockState && DeviceLocked()) EnterAODClock();
    } else if (gAODClockState) {
        LeaveAODClock();
        StartWeightAnimAfter(0.1);
    }
}

static BOOL FirstArgIsFloat(Class c, SEL s, unsigned int argc) {
    Method m = class_getInstanceMethod(c, s);
    if (!m || method_getNumberOfArguments(m) != argc) return NO;
    char buf[16] = {0};
    method_getArgumentType(m, 2, buf, sizeof(buf));
    return buf[0] == 'f';
}

static void InitAOD(void) {
    // ekran durumu: 1 = kapali (blanked), 0 = acik
    notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &gBlankTok, dispatch_get_main_queue(), ^(int t) {
        uint64_t st = 0;
        notify_get_state(t, &st);
        NSLog(@"[Modern1218] hasBlankedScreen=%llu", st);
        if (st != 0) { gSawBlank = YES; EnterAODClock(); }
        else { LeaveAODClock(); AODWake(); StartWeightAnimAfter(0.12); }
    });
    // kilit durumu: 1 = kilitlendi -> saat ince + beyaz (ekran kapanirken / AOD'da); 0 = kilit acildi
    static int lockTok = 0;
    static uint64_t prevLock = 0;
    notify_register_dispatch("com.apple.springboard.lockstate", &lockTok, dispatch_get_main_queue(), ^(int t) {
        uint64_t st = 0;
        notify_get_state(t, &st);
        NSLog(@"[Modern1218] lockstate=%llu", st);
        if (st != 0 && prevLock == 0) EnterAODClock();
        else if (st == 0) LeaveAODClock();
        prevLock = st;
    });
    InitHomeHook();
    Class c = objc_getClass("SBBacklightController");
    BOOL ok = NO;
    if (c) {
        if (FirstArgIsFloat(c, @selector(setBacklightFactor:source:), 4)) { %init(AODHooks); ok = YES; NSLog(@"[Modern1218] AOD: setBacklightFactor:source: baglandi"); }
        if (FirstArgIsFloat(c, @selector(_animateBacklightToFactor:duration:source:silently:completion:), 7)) { %init(AODHooks2); ok = YES; NSLog(@"[Modern1218] AOD: _animateBacklightToFactor baglandi"); }
    }
    if (!ok) NSLog(@"[Modern1218] AOD: uygun SBBacklightController metodu bulunamadi (AOD calismaz)");
}

#pragma mark - Dock (iOS 16) / Kontrol Merkezi

@interface SBDockView : UIView
@end
@interface CCUIContentModuleContainerView : UIView
@end

%group DockHooks
%hook SBDockView
- (void)layoutSubviews {
    %orig;
    gDockView = self;
    static const void *kDockTouched = &kDockTouched;
    id bg = SafeValue(self, @"backgroundView");
    if (![bg isKindOfClass:[UIView class]]) return;
    UIView *v = (UIView *)bg;
    if (gDockStyle) {
        CGRect b = self.bounds;
        v.frame = CGRectMake(12, 6, b.size.width - 24, MAX(b.size.height - 16, 40));   // yuzen hap
        v.layer.cornerRadius = 30.0;
        v.layer.masksToBounds = YES;
        objc_setAssociatedObject(self, kDockTouched, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if ([objc_getAssociatedObject(self, kDockTouched) boolValue]) {
        v.layer.cornerRadius = 0;
        v.layer.masksToBounds = NO;
        objc_setAssociatedObject(self, kDockTouched, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
%end
%end

// iOS 18 Kontrol Merkezi: kapatma oku
static UIImpactFeedbackGenerator *gCCGen;
static void M12ConnRefresh(UIView *p);
@interface M12CCCloser : NSObject
+ (void)close:(id)sender;
+ (void)shortcut:(UIButton *)b;
+ (void)vtap:(UITapGestureRecognizer *)g;
+ (void)page:(UIButton *)b;
+ (void)connTap:(UIButton *)b;
@end
@implementation M12CCCloser
static void M12LogDismissSels(id obj) {
    static NSMutableSet *done; if (!done) done = [NSMutableSet set];
    if (!obj) return;
    NSString *cn = NSStringFromClass([obj class]);
    if ([done containsObject:cn]) return;
    [done addObject:cn];
    NSMutableArray *names = [NSMutableArray array];
    for (Class k = [obj class]; k && k != [NSObject class]; k = class_getSuperclass(k)) {
        unsigned int n = 0; Method *ms = class_copyMethodList(k, &n);
        for (unsigned int q = 0; q < n; q++) {
            NSString *s = NSStringFromSelector(method_getName(ms[q]));
            if ([s rangeOfString:@"ismiss" options:NSCaseInsensitiveSearch].location != NSNotFound || [s rangeOfString:@"ismiss"].location != NSNotFound) [names addObject:[NSString stringWithFormat:@"%s.%@", class_getName(k), s]];
        }
        free(ms);
    }
    M12Dbg(@"dismiss metodlari %@: %@", cn, [names componentsJoinedByString:@" "]);
}
static BOOL M12TryDismiss(id o) {
    if (!o) return NO;
    M12LogDismissSels(o);
    for (NSString *nm in @[@"dismissAnimated:", @"_dismissAnimated:", @"dismissWithAnimation:", @"_dismissWithAnimation:", @"dismissAnimated:completion:", @"_dismissAnimated:completion:"]) {
        SEL s = NSSelectorFromString(nm);
        if (![o respondsToSelector:s]) continue;
        if ([nm hasSuffix:@"completion:"]) ((void (*)(id, SEL, BOOL, id))objc_msgSend)(o, s, YES, nil);
        else ((void (*)(id, SEL, BOOL))objc_msgSend)(o, s, YES);
        M12Dbg(@"kapatma: %@ -> %@", NSStringFromClass([o class]), nm);
        return YES;
    }
    return NO;
}
+ (void)close:(id)sender {
    static CFTimeInterval last; CFTimeInterval nw = CACurrentMediaTime(); if (nw - last < 0.6) return; last = nw;
    M12Dbg(@"kapat dugmesine basildi (%@)", sender ? NSStringFromClass([sender class]) : @"kod");
    Class k = objc_getClass("SBControlCenterController");
    id c = nil;
    SEL si = NSSelectorFromString(@"sharedInstance");
    if (k && [k respondsToSelector:si]) c = ((id (*)(id, SEL))objc_msgSend)(k, si);
    if (M12TryDismiss(c)) return;
    // denetleyici bulunamazsa gorunum zincirindeki CCUI denetleyicilerini dene
    UIResponder *r = [sender isKindOfClass:[UIView class]] ? (UIResponder *)sender : nil;
    while (r) { if ([r isKindOfClass:[UIViewController class]] && M12TryDismiss(r)) return; r = [r nextResponder]; }
    M12Dbg(@"Kontrol Merkezi kapatma metodu bulunamadi (kontrolcu=%@)", c);
}
static void M12OpenURLString(NSString *s) {
    NSURL *u = [NSURL URLWithString:s];
    Class ws = NSClassFromString(@"LSApplicationWorkspace");
    id w = (ws && [ws respondsToSelector:NSSelectorFromString(@"defaultWorkspace")]) ? ((id (*)(id, SEL))objc_msgSend)(ws, NSSelectorFromString(@"defaultWorkspace")) : nil;
    SEL sel = NSSelectorFromString(@"openSensitiveURL:withOptions:");
    if (w && [w respondsToSelector:sel]) {
        // log: bu cagri ana kanalda 10+ sn takiliyordu -> arka plan kuyrugunda calistir
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            ((BOOL (*)(id, SEL, id, id))objc_msgSend)(w, sel, u, nil);
            M12Dbg(@"URL acildi: %@", s);
        });
        return;
    }
    [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil];
}
static void M12LaunchApp(NSString *bid) {
    UIApplication *a = [UIApplication sharedApplication];
    SEL s = NSSelectorFromString(@"launchApplicationWithIdentifier:suspended:");
    if ([a respondsToSelector:s]) { ((BOOL (*)(id, SEL, id, BOOL))objc_msgSend)(a, s, bid, NO); M12Dbg(@"uygulama acildi: %@", bid); }
    else M12OpenURLString([bid isEqualToString:@"com.apple.Music"] ? @"music://" : @"x-hm://");
}
// Dugmelerin dokunusu baska bir gorunum/jest tarafindan yutulursa diye: ana gorunumde bir dokunma jesti konumdan dugmeyi bulur
+ (void)vtap:(UITapGestureRecognizer *)g {
    UIView *v = g.view;
    NSArray *ex = objc_getAssociatedObject(v, "m12ccex");
    CGPoint p = [g locationInView:v];
    for (UIButton *b in ex) {
        if (CGRectContainsPoint(CGRectInset(b.frame, -6, -6), p)) {
            M12Dbg(@"jest ile dugme bulundu tag=%ld", (long)b.tag);
            if (b.tag == 0) [self close:b]; else if (b.tag == 1) [self shortcut:b]; else [self page:b];
            return;
        }
    }
}
+ (void)page:(UIButton *)b {
    static CFTimeInterval lastP; CFTimeInterval nw = CACurrentMediaTime(); if (nw - lastP < 0.3) return; lastP = nw;
    NSInteger p = (b.tag == 5) ? 0 : (b.tag == 2 ? 1 : 2);
    M12Dbg(@"sayfa degisti: %ld", (long)p);
    if (!gCCGen) gCCGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gCCGen impactOccurred];
    extern void M12CCSetPageExt(UIView *, NSInteger, BOOL);
    M12CCSetPageExt(b.superview, p, YES);
}
static id M12Sing(NSString *cls) {
    Class k = NSClassFromString(cls); SEL s = NSSelectorFromString(@"sharedInstance");
    return (k && [k respondsToSelector:s]) ? ((id (*)(id, SEL))objc_msgSend)(k, s) : nil;
}
static BOOL M12GetB(id o, NSString *g) { SEL s = NSSelectorFromString(g); return (o && [o respondsToSelector:s]) ? ((BOOL (*)(id, SEL))objc_msgSend)(o, s) : NO; }
static void M12SetB(id o, NSString *st, BOOL v) { SEL s = NSSelectorFromString(st); if (o && [o respondsToSelector:s]) ((void (*)(id, SEL, BOOL))objc_msgSend)(o, s, v); }
+ (void)connTap:(UIButton *)b {
    M12Dbg(@"baglanti dugmesi tag=%ld", (long)b.tag);
    if (!gCCGen) gCCGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gCCGen impactOccurred];
    UIView *panel = b.superview.superview;
    if (b.tag == 11) { id o = M12Sing(@"SBWiFiManager"); M12SetB(o, @"setWiFiEnabled:", !M12GetB(o, @"wiFiEnabled")); }
    else if (b.tag == 12) {
        dlopen("/System/Library/PrivateFrameworks/BluetoothManager.framework/BluetoothManager", RTLD_LAZY);
        id o = M12Sing(@"BluetoothManager"); M12SetB(o, @"setEnabled:", !M12GetB(o, @"enabled"));
    } else if (b.tag == 14) { id o = M12Sing(@"SBAirplaneModeController"); M12SetB(o, @"setInAirplaneMode:", !M12GetB(o, @"inAirplaneMode")); }
    else if (b.tag == 13) { [self close:b]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ M12OpenURLString(@"prefs:root=MOBILE_DATA_SETTINGS_ID"); }); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ M12ConnRefresh(panel); });
}
// tag: 1 = modul ekle, 2 = Muzik, 3 = Ev, 4 = Wi-Fi ayarlari, 5 = favoriler (ana sayfa)
+ (void)shortcut:(UIButton *)b {
    static CFTimeInterval lastS; CFTimeInterval nwS = CACurrentMediaTime(); if (nwS - lastS < 0.6) return; lastS = nwS;
    M12Dbg(@"kisayol dugmesi tag=%ld", (long)b.tag);
    if (!gCCGen) gCCGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gCCGen impactOccurred];
    if (b.tag == 5) return;
    [self close:b];
    NSInteger t = b.tag;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (t == 1) M12OpenURLString(@"prefs:root=ControlCenter&path=CUSTOMIZE_CONTROLS");
        else if (t == 2) M12LaunchApp(@"com.apple.Music");
        else if (t == 3) M12LaunchApp(@"com.apple.Home");
        else if (t == 4) M12OpenURLString(@"prefs:root=WIFI");
    });
}
@end

// iOS 18 tarzi ince cizgi simgeler (arka plansiz)
static UIButton *M12CCIcon(NSString *kind, NSInteger tag, SEL sel, BOOL selected) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.tag = tag;
    b.frame = CGRectMake(0, 0, 44, 44);
    CAShapeLayer *sl = [CAShapeLayer layer];
    sl.frame = CGRectMake(10, 10, 24, 24);
    UIBezierPath *p = [UIBezierPath bezierPath];
    BOOL fill = NO;
    if ([kind isEqualToString:@"plus"]) {
        [p moveToPoint:CGPointMake(12, 4)]; [p addLineToPoint:CGPointMake(12, 20)];
        [p moveToPoint:CGPointMake(4, 12)]; [p addLineToPoint:CGPointMake(20, 12)];
    } else if ([kind isEqualToString:@"power"]) {
        [p addArcWithCenter:CGPointMake(12, 13) radius:7.5 startAngle:-M_PI_2 + 0.75 endAngle:-M_PI_2 - 0.75 + 2 * M_PI clockwise:YES];
        [p moveToPoint:CGPointMake(12, 3)]; [p addLineToPoint:CGPointMake(12, 12)];
    } else if ([kind isEqualToString:@"heart"]) {
        fill = selected;
        [p moveToPoint:CGPointMake(12, 20)];
        [p addCurveToPoint:CGPointMake(3.5, 10) controlPoint1:CGPointMake(7, 17.5) controlPoint2:CGPointMake(3.5, 14)];
        [p addCurveToPoint:CGPointMake(8, 5) controlPoint1:CGPointMake(3.5, 7) controlPoint2:CGPointMake(5.5, 5)];
        [p addCurveToPoint:CGPointMake(12, 7.5) controlPoint1:CGPointMake(10, 5) controlPoint2:CGPointMake(11.5, 6.3)];
        [p addCurveToPoint:CGPointMake(16, 5) controlPoint1:CGPointMake(12.5, 6.3) controlPoint2:CGPointMake(14, 5)];
        [p addCurveToPoint:CGPointMake(20.5, 10) controlPoint1:CGPointMake(18.5, 5) controlPoint2:CGPointMake(20.5, 7)];
        [p addCurveToPoint:CGPointMake(12, 20) controlPoint1:CGPointMake(20.5, 14) controlPoint2:CGPointMake(17, 17.5)];
        [p closePath];
    } else if ([kind isEqualToString:@"note"]) {
        [p appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(5, 14, 6, 5)]];
        [p moveToPoint:CGPointMake(11, 16.5)]; [p addLineToPoint:CGPointMake(11, 5)];
        [p addLineToPoint:CGPointMake(18, 7)]; [p addLineToPoint:CGPointMake(18, 10)];
        [p addLineToPoint:CGPointMake(11, 8)];
    } else if ([kind isEqualToString:@"home"]) {
        [p moveToPoint:CGPointMake(4, 11)]; [p addLineToPoint:CGPointMake(12, 4)]; [p addLineToPoint:CGPointMake(20, 11)];
        [p addLineToPoint:CGPointMake(20, 20)]; [p addLineToPoint:CGPointMake(4, 20)]; [p closePath];
        [p moveToPoint:CGPointMake(10, 20)]; [p addLineToPoint:CGPointMake(10, 14)]; [p addLineToPoint:CGPointMake(14, 14)]; [p addLineToPoint:CGPointMake(14, 20)];
    } else if ([kind isEqualToString:@"plane"]) {
        fill = YES;
        CGPoint pts[] = {{12,2},{14,9},{22,13},{22,15},{14,13},{13,19},{16,21},{16,22},{12,21},{8,22},{8,21},{11,19},{10,13},{2,15},{2,13},{10,9}};
        [p moveToPoint:pts[0]]; for (int q = 1; q < 16; q++) [p addLineToPoint:pts[q]]; [p closePath];
    } else if ([kind isEqualToString:@"btn"]) {
        [p moveToPoint:CGPointMake(6, 8)]; [p addLineToPoint:CGPointMake(17, 16)]; [p addLineToPoint:CGPointMake(12, 20)]; [p addLineToPoint:CGPointMake(12, 4)]; [p addLineToPoint:CGPointMake(17, 8)]; [p addLineToPoint:CGPointMake(6, 16)];
    } else if ([kind isEqualToString:@"cell"]) {
        for (int q = 0; q < 4; q++) { [p moveToPoint:CGPointMake(5 + q * 5, 20)]; [p addLineToPoint:CGPointMake(5 + q * 5, 17 - q * 4)]; }
    } else {   // baglanti
        [p appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(10.6, 11.6, 2.8, 2.8)]];
        for (CGFloat r = 5; r <= 9; r += 4) {
            [p moveToPoint:CGPointMake(12 + r * cos(-0.7), 12 + r * sin(-0.7))];
            [p addArcWithCenter:CGPointMake(12, 12) radius:r startAngle:-0.7 endAngle:0.7 clockwise:YES];
            [p moveToPoint:CGPointMake(12 + r * cos(M_PI - 0.7), 12 + r * sin(M_PI - 0.7))];
            [p addArcWithCenter:CGPointMake(12, 12) radius:r startAngle:M_PI - 0.7 endAngle:M_PI + 0.7 clockwise:YES];
        }
    }
    sl.path = p.CGPath;
    sl.strokeColor = [UIColor colorWithWhite:1 alpha:selected ? 1.0 : 0.7].CGColor;
    sl.fillColor = fill ? [UIColor colorWithWhite:1 alpha:1].CGColor : nil;
    if ([kind isEqualToString:@"note"]) sl.fillColor = [UIColor colorWithWhite:1 alpha:0.7].CGColor;
    sl.lineWidth = 2.0; sl.lineCap = kCALineCapRound; sl.lineJoin = kCALineJoinRound;
    [b.layer addSublayer:sl];
    objc_setAssociatedObject(b, "m12sl", sl, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (tag >= 2) { sl.frame = CGRectMake(3, 6, 24, 24); sl.transform = CATransform3DMakeScale(0.85, 0.85, 1); }
    [b addTarget:[M12CCCloser class] action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}


#pragma mark - iOS 18 CC sayfalari (medya / baglanti)
typedef void (*MRGetInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*MRGetPlayFn)(dispatch_queue_t, void (^)(Boolean));
typedef Boolean (*MRSendFn)(uint32_t, id);
static void *M12MR(const char *n) {
    static void *h;
    if (!h) h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    return h ? dlsym(h, n) : NULL;
}
static char kSLKey, kCollKey, kPagesKey, kPageNoKey;

static UIButton *M12Glyph(NSString *kind, SEL sel, id target, CGFloat sz) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, sz + 20, sz + 20);
    CAShapeLayer *l = [CAShapeLayer layer];
    l.frame = CGRectMake(10, 10, sz, sz);
    UIBezierPath *p = [UIBezierPath bezierPath];
    CGFloat s = sz;
    if ([kind isEqualToString:@"play"]) {
        [p moveToPoint:CGPointMake(s * .2, s * .1)]; [p addLineToPoint:CGPointMake(s * .9, s * .5)]; [p addLineToPoint:CGPointMake(s * .2, s * .9)]; [p closePath];
    } else if ([kind isEqualToString:@"pause"]) {
        [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * .15, s * .1, s * .25, s * .8) cornerRadius:2]];
        [p appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * .6, s * .1, s * .25, s * .8) cornerRadius:2]];
    } else if ([kind isEqualToString:@"next"]) {
        [p moveToPoint:CGPointMake(0, s * .15)]; [p addLineToPoint:CGPointMake(s * .5, s * .5)]; [p addLineToPoint:CGPointMake(0, s * .85)]; [p closePath];
        [p moveToPoint:CGPointMake(s * .5, s * .15)]; [p addLineToPoint:CGPointMake(s, s * .5)]; [p addLineToPoint:CGPointMake(s * .5, s * .85)]; [p closePath];
    } else {   // prev
        [p moveToPoint:CGPointMake(s, s * .15)]; [p addLineToPoint:CGPointMake(s * .5, s * .5)]; [p addLineToPoint:CGPointMake(s, s * .85)]; [p closePath];
        [p moveToPoint:CGPointMake(s * .5, s * .15)]; [p addLineToPoint:CGPointMake(0, s * .5)]; [p addLineToPoint:CGPointMake(s * .5, s * .85)]; [p closePath];
    }
    l.path = p.CGPath;
    l.fillColor = [UIColor whiteColor].CGColor;
    l.strokeColor = [UIColor whiteColor].CGColor;
    l.lineWidth = 2; l.lineJoin = kCALineJoinRound;
    [b.layer addSublayer:l];
    objc_setAssociatedObject(b, &kSLKey, l, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [b addTarget:target action:sel forControlEvents:UIControlEventTouchUpInside];
    return b;
}

@interface M12MediaPanel : UIVisualEffectView
- (void)start;
- (void)stop;
@end
@implementation M12MediaPanel {
    UIImageView *_art; UILabel *_t, *_a, *_none; UIView *_bar, *_fill;
    UIButton *_prev, *_play, *_next; NSTimer *_tm; BOOL _playing;
}
- (instancetype)init {
    if ((self = [super initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]])) {
        self.layer.cornerRadius = 34; self.layer.masksToBounds = YES;
        UIView *c = self.contentView;
        UIView *tintv = [[UIView alloc] init]; tintv.backgroundColor = [UIColor colorWithWhite:0 alpha:0.30];
        tintv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight; tintv.tag = 77; [c addSubview:tintv];
        _art = [[UIImageView alloc] init];
        _art.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
        _art.layer.cornerRadius = 18; _art.layer.masksToBounds = YES; _art.contentMode = UIViewContentModeScaleAspectFill;
        [c addSubview:_art];
        _t = [[UILabel alloc] init]; _t.textColor = [UIColor whiteColor]; _t.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
        _a = [[UILabel alloc] init]; _a.textColor = [UIColor colorWithWhite:1 alpha:0.6]; _a.font = [UIFont systemFontOfSize:16];
        _none = [[UILabel alloc] init]; _none.textColor = [UIColor colorWithWhite:1 alpha:0.7]; _none.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        _none.textAlignment = NSTextAlignmentCenter; _none.text = M12L(@"Not Playing");
        [c addSubview:_t]; [c addSubview:_a]; [c addSubview:_none];
        _bar = [[UIView alloc] init]; _bar.backgroundColor = [UIColor colorWithWhite:1 alpha:0.25]; _bar.layer.cornerRadius = 2;
        _fill = [[UIView alloc] init]; _fill.backgroundColor = [UIColor whiteColor]; _fill.layer.cornerRadius = 2;
        [_bar addSubview:_fill]; [c addSubview:_bar];
        _prev = M12Glyph(@"prev", @selector(cmdPrev), self, 24);
        _play = M12Glyph(@"play", @selector(cmdPlay), self, 30);
        _next = M12Glyph(@"next", @selector(cmdNext), self, 24);
        [c addSubview:_prev]; [c addSubview:_play]; [c addSubview:_next];
        dlopen("/System/Library/Frameworks/MediaPlayer.framework/MediaPlayer", RTLD_LAZY);
        Class mvc = NSClassFromString(@"MPVolumeView");
        if (mvc) {
            UIView *vol = [[mvc alloc] initWithFrame:CGRectMake(0, 0, 200, 30)];
            @try { [vol setValue:@NO forKey:@"showsRouteButton"]; } @catch (__unused NSException *e) {}
            vol.tag = 78; [c addSubview:vol];
        }
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    CGFloat a = MIN(w - 56, h * 0.5);
    _art.frame = CGRectMake((w - a) / 2, 26, a, a);
    CGFloat y = 26 + a + 16;
    _t.frame = CGRectMake(28, y, w - 56, 24);
    _a.frame = CGRectMake(28, y + 26, w - 56, 22);
    _none.frame = CGRectMake(28, y + 6, w - 56, 24);
    _bar.frame = CGRectMake(28, y + 62, w - 56, 4);
    CGFloat by = y + 84;
    UIView *vl = [self.contentView viewWithTag:78]; if (vl) vl.frame = CGRectMake(28, by + 62, w - 56, 30);
    [self.contentView viewWithTag:77].frame = self.bounds;
    _prev.center = CGPointMake(w * 0.25, by + 22); _play.center = CGPointMake(w * 0.5, by + 22); _next.center = CGPointMake(w * 0.75, by + 22);
}
- (void)start { [self refresh]; if (!_tm) _tm = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(refresh) userInfo:nil repeats:YES]; }
- (void)stop { [_tm invalidate]; _tm = nil; }
- (void)cmd:(uint32_t)c {
    MRSendFn f = (MRSendFn)M12MR("MRMediaRemoteSendCommand");
    if (f) f(c, nil);
    M12Dbg(@"medya komutu %u (%@)", c, f ? @"gonderildi" : @"MediaRemote yok");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self refresh]; });
}
- (void)cmdPrev { [self cmd:5]; }
- (void)cmdNext { [self cmd:4]; }
- (void)cmdPlay { [self cmd:2]; }
- (void)refresh {
    MRGetInfoFn f = (MRGetInfoFn)M12MR("MRMediaRemoteGetNowPlayingInfo");
    if (!f) return;
    __weak M12MediaPanel *ws = self;
    f(dispatch_get_main_queue(), ^(CFDictionaryRef d) {
        M12MediaPanel *s = ws; if (!s) return;
        NSDictionary *i = (__bridge NSDictionary *)d;
        NSString *t = i[@"kMRMediaRemoteNowPlayingInfoTitle"], *a = i[@"kMRMediaRemoteNowPlayingInfoArtist"];
        NSData *ad = i[@"kMRMediaRemoteNowPlayingInfoArtworkData"];
        double el = [i[@"kMRMediaRemoteNowPlayingInfoElapsedTime"] doubleValue], du = [i[@"kMRMediaRemoteNowPlayingInfoDuration"] doubleValue];
        BOOL has = t.length > 0;
        s->_none.hidden = has; s->_t.hidden = !has; s->_a.hidden = !has;
        s->_t.text = t; s->_a.text = a;
        s->_art.image = ad ? [UIImage imageWithData:ad] : nil;
        CGFloat fw = (du > 1) ? s->_bar.bounds.size.width * MIN(MAX(el / du, 0), 1) : 0;
        s->_fill.frame = CGRectMake(0, 0, fw, 4);
    });
    MRGetPlayFn g = (MRGetPlayFn)M12MR("MRMediaRemoteGetNowPlayingApplicationIsPlaying");
    if (g) g(dispatch_get_main_queue(), ^(Boolean p) {
        M12MediaPanel *s = ws; if (!s) return;
        s->_playing = p;
        CAShapeLayer *l = objc_getAssociatedObject(s->_play, &kSLKey);
        CGFloat z = 30;
        UIBezierPath *bp = [UIBezierPath bezierPath];
        if (p) {
            [bp appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(z * .15, z * .1, z * .25, z * .8) cornerRadius:2]];
            [bp appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(z * .6, z * .1, z * .25, z * .8) cornerRadius:2]];
        } else {
            [bp moveToPoint:CGPointMake(z * .2, z * .1)]; [bp addLineToPoint:CGPointMake(z * .9, z * .5)]; [bp addLineToPoint:CGPointMake(z * .2, z * .9)]; [bp closePath];
        }
        l.path = bp.CGPath;
    });
}
@end

static UIView *M12ConnPanel(void) {
    UIVisualEffectView *p = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    p.layer.cornerRadius = 34; p.layer.masksToBounds = YES;
    NSArray *names = @[M12L(@"Wi-Fi"), M12L(@"Bluetooth"), M12L(@"Cellular"), M12L(@"Airplane Mode")];
    NSArray *kinds = @[@"conn", @"btn", @"cell", @"plane"];
    for (int i = 0; i < 4; i++) {
        UIButton *b = M12CCIcon(kinds[i], 11 + i, @selector(connTap:), NO);
        b.tag = 11 + i;
        b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.14];
        b.layer.cornerRadius = 30;
        b.frame = CGRectMake(0, 0, 60, 60);
        for (CALayer *l in b.layer.sublayers) if ([l isKindOfClass:[CAShapeLayer class]]) { l.frame = CGRectMake(18, 18, 24, 24); ((CAShapeLayer *)l).strokeColor = [UIColor whiteColor].CGColor; }
        UILabel *t = [[UILabel alloc] init]; t.text = names[i]; t.textColor = [UIColor colorWithWhite:1 alpha:0.85];
        t.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium]; t.textAlignment = NSTextAlignmentCenter; t.numberOfLines = 2; t.tag = 100 + i;
        [p.contentView addSubview:b]; [p.contentView addSubview:t];
    }
    return p;
}
static void M12ConnRefresh(UIView *p) {
    UIView *cv = ((UIVisualEffectView *)p).contentView;
    BOOL wifi = M12GetB(M12Sing(@"SBWiFiManager"), @"wiFiEnabled");
    dlopen("/System/Library/PrivateFrameworks/BluetoothManager.framework/BluetoothManager", RTLD_LAZY);
    BOOL bt = M12GetB(M12Sing(@"BluetoothManager"), @"enabled");
    BOOL air = M12GetB(M12Sing(@"SBAirplaneModeController"), @"inAirplaneMode");
    BOOL st[4] = {wifi, bt, NO, air};
    for (int i = 0; i < 4; i++) {
        UIView *b = [cv viewWithTag:11 + i];
        b.backgroundColor = st[i] ? (i == 3 ? [UIColor colorWithRed:1.0 green:0.62 blue:0.04 alpha:1] : [UIColor colorWithRed:0.04 green:0.52 blue:1.0 alpha:1]) : [UIColor colorWithWhite:1 alpha:0.18];
    }
}
static void M12ConnLayout(UIView *p) {
    CGFloat w = p.bounds.size.width, h = p.bounds.size.height;
    UIView *cv = ((UIVisualEffectView *)p).contentView;
    for (int i = 0; i < 4; i++) {
        UIView *b = [cv viewWithTag:11 + i], *t = [cv viewWithTag:100 + i];
        CGFloat cx = (i % 2 == 0) ? w * 0.28 : w * 0.72, cy = h * 0.28 + (i / 2) * h * 0.30;
        b.center = CGPointMake(cx, cy);
        t.frame = CGRectMake(cx - 55, cy + 36, 110, 34);
    }
}


#pragma mark - iOS 18 tarzi duzenleme modu (uzun bas + surukle, ayni boyuttaki moduller yer degistirir)
static char kLPKey, kEditKey;
static NSArray *gCCDefaultOrder;
static NSString *M12CCOrderPath(void) { return @"/var/mobile/Library/Modern1218-ccorder.plist"; }

static NSString *M12CCModID(UIView *c) {
    id m = SafeValue(c, @"moduleIdentifier");
    if ([m isKindOfClass:[NSString class]]) return m;
    return [NSString stringWithFormat:@"%@#%p", NSStringFromClass([c class]), c];
}
static void M12CCCollect(UIView *root, int d, NSMutableArray *out) {
    for (UIView *s in root.subviews) {
        if ([NSStringFromClass([s class]) isEqualToString:@"CCUIContentModuleContainerView"]) { if (s.bounds.size.width > 20 && s.bounds.size.height > 20) [out addObject:s]; }
        else if (d < 3) M12CCCollect(s, d + 1, out);
    }
}
static NSString *M12CCSizeKey(UIView *c) { return [NSString stringWithFormat:@"%d,%d", (int)round(c.bounds.size.width), (int)round(c.bounds.size.height)]; }
static NSComparisonResult M12CCPosCmp(UIView *a, UIView *b) {
    if (fabs(a.frame.origin.y - b.frame.origin.y) > 4) return a.frame.origin.y < b.frame.origin.y ? NSOrderedAscending : NSOrderedDescending;
    return a.frame.origin.x < b.frame.origin.x ? NSOrderedAscending : (a.frame.origin.x > b.frame.origin.x ? NSOrderedDescending : NSOrderedSame);
}
// kayitli siraya gore ayni boyuttaki modullerin yuvalarini yeniden dagit
static void M12CCApplyOrder(UIView *coll, UIView *skip, BOOL animate) {
    NSMutableArray *cs = [NSMutableArray array];
    M12CCCollect(coll, 0, cs);
    if (cs.count < 2) return;
    if (!gCCDefaultOrder) {
        NSArray *sorted = [cs sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return M12CCPosCmp(a, b); }];
        NSMutableArray *ids = [NSMutableArray array];
        for (UIView *c in sorted) [ids addObject:M12CCModID(c)];
        gCCDefaultOrder = ids;
        M12Dbg(@"CC varsayilan sira: %@", ids);
    }
    NSArray *ord = [NSArray arrayWithContentsOfFile:M12CCOrderPath()];
    if (![ord isKindOfClass:[NSArray class]] || !ord.count) return;
    NSMutableDictionary *groups = [NSMutableDictionary dictionary];
    for (UIView *c in cs) { NSMutableArray *g = groups[M12CCSizeKey(c)]; if (!g) groups[M12CCSizeKey(c)] = g = [NSMutableArray array]; [g addObject:c]; }
    for (NSString *k in groups) {
        NSArray *g = groups[k];
        if (g.count < 2) continue;
        NSMutableArray *slots = [NSMutableArray array];
        for (UIView *c in [g sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return M12CCPosCmp(a, b); }]) [slots addObject:[NSValue valueWithCGRect:c.frame]];
        BOOL all = YES;
        for (UIView *c in g) if ([ord indexOfObject:M12CCModID(c)] == NSNotFound) { all = NO; break; }
        if (!all) continue;
        NSArray *byOrd = [g sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
            NSUInteger ia = [ord indexOfObject:M12CCModID(a)], ib = [ord indexOfObject:M12CCModID(b)];
            return ia < ib ? NSOrderedAscending : (ia > ib ? NSOrderedDescending : NSOrderedSame);
        }];
        void (^place)(void) = ^{ for (NSUInteger i = 0; i < byOrd.count; i++) { UIView *m = byOrd[i]; if (m == skip) continue; m.frame = [slots[i] CGRectValue]; } };
        if (animate) [UIView animateWithDuration:0.28 delay:0 usingSpringWithDamping:0.85 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState animations:place completion:nil];
        else place();
    }
}
static NSMutableArray *M12CCCurrentOrder(UIView *coll) {
    NSMutableArray *cs = [NSMutableArray array];
    M12CCCollect(coll, 0, cs);
    NSArray *sorted = [cs sortedArrayUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return M12CCPosCmp(a, b); }];
    NSMutableArray *ids = [NSMutableArray array];
    for (UIView *c in sorted) [ids addObject:M12CCModID(c)];
    return ids;
}

@interface M12CCEdit : NSObject
+ (void)lp:(UILongPressGestureRecognizer *)g;
+ (void)done;
+ (void)reset;
@end
static __weak UIView *gEditColl;
static __weak UIView *gEditRoot;
static UIView *gDragging;
static CGPoint gDragOff;

static void M12CCWiggle(UIView *coll, BOOL on) {
    NSMutableArray *cs = [NSMutableArray array];
    M12CCCollect(coll, 0, cs);
    for (UIView *c in cs) {
        [c.layer removeAnimationForKey:@"m12wig"];
        if (!on) continue;
        CAKeyframeAnimation *a = [CAKeyframeAnimation animationWithKeyPath:@"transform.rotation.z"];
        a.values = @[@(-0.012), @(0.012), @(-0.012)];
        a.duration = 0.26 + 0.02 * (arc4random() % 5);
        a.repeatCount = HUGE_VALF;
        [c.layer addAnimation:a forKey:@"m12wig"];
    }
}
static void M12CCShowPill(BOOL show) {
    UIView *root = gEditRoot;
    UIView *pill = objc_getAssociatedObject(root, &kEditKey);
    if (!pill) return;
    pill.hidden = NO;
    [UIView animateWithDuration:0.2 animations:^{ pill.alpha = show ? 1 : 0; } completion:^(BOOL f) { if (!show) pill.hidden = YES; }];
    for (UIView *b in objc_getAssociatedObject(root, "m12ccex")) { if (b.tag == 1 || b.tag == 0) b.alpha = show ? 0.0 : 1.0; }
}

@implementation M12CCEdit
+ (void)lp:(UILongPressGestureRecognizer *)g {
    UIView *c = g.view;
    UIView *P = c.superview;
    UIView *coll = P;
    while (coll && ![NSStringFromClass([coll class]) hasSuffix:@"ModuleCollectionView"]) coll = coll.superview;
    if (!coll) coll = P;
    CGPoint loc = [g locationInView:P];
    if (g.state == UIGestureRecognizerStateBegan) {
        UIView *root = coll; while (root.superview && ![NSStringFromClass([root class]) isEqualToString:@"UIView"]) root = root.superview;
        gEditColl = coll;
        // kok gorunum: ek dugmelerin bagli oldugu gorunum
        UIView *r = coll; while (r && !objc_getAssociatedObject(r, "m12ccex")) r = r.superview;
        gEditRoot = r;
        objc_setAssociatedObject(r, &kEditKey, objc_getAssociatedObject(r, &kEditKey), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (![NSArray arrayWithContentsOfFile:M12CCOrderPath()]) [M12CCCurrentOrder(coll) writeToFile:M12CCOrderPath() atomically:YES];
        M12CCWiggle(coll, YES);
        M12CCShowPill(YES);
        gDragging = c; gDragOff = CGPointMake(c.center.x - loc.x, c.center.y - loc.y);
        [P bringSubviewToFront:c];
        [c.layer removeAnimationForKey:@"m12wig"];
        UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium]; [h impactOccurred];
        [UIView animateWithDuration:0.2 animations:^{ c.transform = CGAffineTransformMakeScale(1.1, 1.1); c.alpha = 0.92; }];
        M12Dbg(@"duzenleme modu basladi: %@", M12CCModID(c));
    } else if (g.state == UIGestureRecognizerStateChanged && gDragging == c) {
        c.center = CGPointMake(loc.x + gDragOff.x, loc.y + gDragOff.y);
        NSMutableArray *cs = [NSMutableArray array]; M12CCCollect(coll, 0, cs);
        for (UIView *t in cs) {
            if (t == c || ![M12CCSizeKey(t) isEqualToString:M12CCSizeKey(c)]) continue;
            CGRect core = CGRectInset(t.frame, t.frame.size.width * 0.25, t.frame.size.height * 0.25);
            if (!CGRectContainsPoint(core, loc)) continue;
            NSMutableArray *ord = M12CCCurrentOrder(coll);
            NSUInteger ia = [ord indexOfObject:M12CCModID(c)], ib = [ord indexOfObject:M12CCModID(t)];
            if (ia == NSNotFound || ib == NSNotFound) break;
            [ord exchangeObjectAtIndex:ia withObjectAtIndex:ib];
            [ord writeToFile:M12CCOrderPath() atomically:YES];
            // c'nin yuvasi artik t'nin yeri; frame'ini surukleme disinda tut, digerlerini yerlestir
            CGRect old = c.frame; (void)old;
            M12CCApplyOrder(coll, c, YES);
            UIImpactFeedbackGenerator *h = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight]; [h impactOccurred];
            break;
        }
    } else if ((g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) && gDragging == c) {
        gDragging = nil;
        // birakilan modulu kendi yuvasina oturt (sira dosyasina gore)
        M12CCApplyOrder(coll, nil, YES);
        [UIView animateWithDuration:0.25 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0 options:0 animations:^{ c.transform = CGAffineTransformIdentity; c.alpha = 1; } completion:nil];
        M12CCWiggle(coll, YES);
    }
}
+ (void)done {
    UIView *coll = gEditColl;
    if (coll) { M12CCWiggle(coll, NO); M12CCApplyOrder(coll, nil, YES); }
    M12CCShowPill(NO);
    gEditColl = nil;
}
+ (void)reset {
    UIView *coll = gEditColl;
    [[NSFileManager defaultManager] removeItemAtPath:M12CCOrderPath() error:nil];
    if (coll && gCCDefaultOrder) {
        [gCCDefaultOrder writeToFile:M12CCOrderPath() atomically:YES];
        M12CCApplyOrder(coll, nil, YES);
        [[NSFileManager defaultManager] removeItemAtPath:M12CCOrderPath() error:nil];
    }
    M12Dbg(@"CC sira sifirlandi");
}
@end

// Ust kose "+" ve guc/kapat, sag kenarda dikey sayfa seridi (iOS 18)
static void M12CCPaintStrip(NSArray *ex, NSInteger sel) {
    for (NSInteger i = 2; i < 5; i++) {
        UIButton *b = ex[i];
        CAShapeLayer *sl = objc_getAssociatedObject(b, "m12sl");
        BOOL on = (i - 2 == sel);
        sl.strokeColor = [UIColor colorWithWhite:1 alpha:on ? 1.0 : 0.55].CGColor;
        if (i == 2) sl.fillColor = on ? [UIColor whiteColor].CGColor : nil;
        else if (i == 3) sl.fillColor = [UIColor colorWithWhite:1 alpha:on ? 1.0 : 0.55].CGColor;
    }
}
static void M12CCSetPage(UIView *v, NSInteger p, BOOL anim) {
    NSArray *ex = objc_getAssociatedObject(v, "m12ccex");
    NSArray *pn = objc_getAssociatedObject(v, &kPagesKey);
    UIView *coll = objc_getAssociatedObject(v, &kCollKey);
    if (!ex || !pn) return;
    objc_setAssociatedObject(v, &kPageNoKey, @(p), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    M12CCPaintStrip(ex, p);
    for (NSInteger i = 0; i < 2; i++) { UIView *pv = pn[i]; if (p == i + 1) pv.hidden = NO; if (p != i + 1 && [pv respondsToSelector:@selector(stop)]) [(id)pv stop]; }
    if (p == 1) [(M12MediaPanel *)pn[0] start];
    if (p == 2) M12ConnRefresh(pn[1]);
    void (^ap)(void) = ^{
        coll.alpha = (p == 0) ? 1 : 0;
        for (NSInteger i = 0; i < 2; i++) { UIView *pv = pn[i]; pv.alpha = (p == i + 1) ? 1 : 0; pv.transform = (p == i + 1) ? CGAffineTransformIdentity : CGAffineTransformMakeScale(0.94, 0.94); }
    };
    void (^done)(BOOL) = ^(BOOL f) { for (NSInteger i = 0; i < 2; i++) { UIView *pv = pn[i]; pv.hidden = (p != i + 1); } };
    if (anim) [UIView animateWithDuration:0.32 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:ap completion:done];
    else { ap(); done(YES); }
}
void M12CCSetPageExt(UIView *v, NSInteger p, BOOL a) { M12CCSetPage(v, p, a); }
static void M12CCExtras(UIView *v, CGFloat top) {
    NSMutableArray *ex = objc_getAssociatedObject(v, "m12ccex");
    if (!ex) {
        ex = [NSMutableArray array];
        [ex addObject:M12CCIcon(@"plus", 1, @selector(shortcut:), NO)];
        [ex addObject:M12CCIcon(@"power", 0, @selector(close:), NO)];
        [ex addObject:M12CCIcon(@"heart", 5, @selector(page:), YES)];
        [ex addObject:M12CCIcon(@"note", 2, @selector(page:), NO)];
        [ex addObject:M12CCIcon(@"conn", 4, @selector(page:), NO)];
        M12MediaPanel *mp = [[M12MediaPanel alloc] init];
        UIView *cp = M12ConnPanel();
        mp.alpha = 0; cp.alpha = 0; mp.hidden = YES; cp.hidden = YES;
        [v addSubview:mp]; [v addSubview:cp];
        objc_setAssociatedObject(v, &kPagesKey, @[mp, cp], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        for (UIView *b in ex) [v addSubview:b];
        objc_setAssociatedObject(v, "m12ccex", ex, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UITapGestureRecognizer *tp = [[UITapGestureRecognizer alloc] initWithTarget:[M12CCCloser class] action:@selector(vtap:)];
        tp.cancelsTouchesInView = NO;
        [v addGestureRecognizer:tp];
        M12CCPaintStrip(ex, 0);
        UIView *pill = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 230, 34)];
        pill.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.7]; pill.layer.cornerRadius = 17; pill.alpha = 0; pill.hidden = YES;
        UIButton *rb = [UIButton buttonWithType:UIButtonTypeCustom]; rb.frame = CGRectMake(0, 0, 140, 34);
        [rb setTitle:M12L(@"Reset Layout") forState:UIControlStateNormal]; rb.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        [rb addTarget:[M12CCEdit class] action:@selector(reset) forControlEvents:UIControlEventTouchUpInside];
        UIButton *db = [UIButton buttonWithType:UIButtonTypeCustom]; db.frame = CGRectMake(140, 0, 90, 34);
        [db setTitle:M12L(@"Done") forState:UIControlStateNormal]; db.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
        [db addTarget:[M12CCEdit class] action:@selector(done) forControlEvents:UIControlEventTouchUpInside];
        [pill addSubview:rb]; [pill addSubview:db];
        [v addSubview:pill];
        objc_setAssociatedObject(v, &kEditKey, pill, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    { UIView *pill = objc_getAssociatedObject(v, &kEditKey); pill.center = CGPointMake(v.bounds.size.width / 2.0, top + 26); [v bringSubviewToFront:pill]; }
    CGFloat W = v.bounds.size.width, H = v.bounds.size.height;
    CGFloat by = top + 8;
    ((UIView *)ex[0]).frame = CGRectMake(18, by, 44, 44);
    ((UIView *)ex[1]).frame = CGRectMake(W - 62, by, 44, 44);
    CGFloat sy = H * 0.5 - 60;
    for (int i = 2; i < 5; i++) ((UIView *)ex[i]).frame = CGRectMake(W - 33, sy + (i - 2) * 40, 30, 36);
    NSArray *pn = objc_getAssociatedObject(v, &kPagesKey);
    CGRect pf = CGRectMake(20, top + 66, W - 62, MIN(H - top - 130, 470));
    for (UIView *pv in pn) { CGAffineTransform t = pv.transform; pv.transform = CGAffineTransformIdentity; pv.frame = pf; pv.transform = t; }
    M12ConnLayout(pn[1]);
    for (UIView *pv in pn) [v bringSubviewToFront:pv];
    for (UIView *b in ex) [v bringSubviewToFront:b];
}

static const void *kCCChevKey = &kCCChevKey;

// iOS 12'de materyal gorunumunun anahtar adi bilinmedigi icin sinif adina gore bulunur
static UIView *M12FindMaterial(UIView *root, int depth) {
    if (depth > 3) return nil;
    for (UIView *s in root.subviews) {
        const char *n = class_getName(object_getClass(s));
        if ((strstr(n, "Material") || strstr(n, "VisualEffect")) && s.bounds.size.width >= root.bounds.size.width - 1.0) return s;
        UIView *r = M12FindMaterial(s, depth + 1);
        if (r) return r;
    }
    return nil;
}

%group CCHooks
%hook CCUIModuleCollectionView
- (void)layoutSubviews {
    %orig;
    if (!gCC18 || gDragging) return;
    M12CCApplyOrder((UIView *)self, nil, NO);
}
%end
%hook CCUIContentModuleContainerView
- (void)layoutSubviews {
    %orig;
    if (!gCCRound && !gCC18) return;
    UIView *mv = nil;
    for (NSString *k in @[@"moduleMaterialView", @"_moduleMaterialView", @"materialView", @"_materialView"]) {
        id m = SafeValue(self, k);
        if ([m isKindOfClass:[UIView class]]) { mv = (UIView *)m; break; }
    }
    if (!mv) mv = M12FindMaterial((UIView *)self, 0);
    UIView *me = (UIView *)self;
    if (me.bounds.size.width < 20) return;   // henuz yerlesmemis
    if (gCC18 && !objc_getAssociatedObject(me, &kLPKey)) {
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:[M12CCEdit class] action:@selector(lp:)];
        lp.minimumPressDuration = 0.45;
        [me addGestureRecognizer:lp];
        objc_setAssociatedObject(me, &kLPKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    static BOOL logged;
    if (!logged) {
        logged = YES;
        NSMutableString *o = [NSMutableString string]; M12DumpTree(me, 0, 5, o);
        M12Dbg(@"CC kutusu: %@ %@ materyal=%@ agac:%@", NSStringFromClass([self class]), NSStringFromCGRect(me.frame), mv ? NSStringFromClass([mv class]) : @"YOK", o);
    }
    // materyal bulunamazsa kutunun kendisini yuvarla (log: iOS 12'de ic gorunumler duz UIView)
    UIView *tgt = mv ?: me;
    CGFloat mn = MIN(tgt.bounds.size.width, tgt.bounds.size.height);
    if (mn <= 0) return;
    if (gCC18 && mn <= 90.0) tgt.layer.cornerRadius = mn / 2.0;   // kucuk kutular daire / hap
    else tgt.layer.cornerRadius = gCC18 ? 32.0 : 24.0;
    tgt.layer.masksToBounds = YES;
    if (!mv) {
        for (UIView *s in me.subviews) { s.layer.cornerRadius = tgt.layer.cornerRadius; s.layer.masksToBounds = YES; }
    }
}
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    %orig;
    if (!gCC18) return;
    if (!gCCGen) gCCGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gCCGen impactOccurred];
}
%end
%end

static BOOL gCCChevronByClass = NO;

%group CC18Hooks
%hook CCUIModularControlCenterOverlayViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    UIView *vv = [(UIViewController *)self view];
    M12CCSetPageExt(vv, 0, NO);
    [vv setNeedsLayout];
    // sunum animasyonu bitince bir kez daha yerlestir (donusum son konuma gore hesaplansin)
    for (NSNumber *dl in @[@0.25, @0.6]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)([dl doubleValue] * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [vv setNeedsLayout]; [vv layoutIfNeeded]; });
    }
}
- (void)viewDidLayoutSubviews {
    %orig;
    if (!gCC18) return;
    UIView *v = [(UIViewController *)self view];
    static BOOL logged;
    if (!logged) {
        logged = YES;
        NSMutableString *o = [NSMutableString string]; M12DumpTree(v, 0, 4, o);
        M12Dbg(@"CC ekrani: %@ %@ agac:%@", NSStringFromClass([v class]), NSStringFromCGRect(v.bounds), o);
    }
    gCCChevronByClass = YES;
    UIButton *b = objc_getAssociatedObject(self, kCCChevKey);
    if (!b) {
        b = [UIButton buttonWithType:UIButtonTypeCustom];
        CAShapeLayer *sl = [CAShapeLayer layer];
        UIBezierPath *p = [UIBezierPath bezierPath];
        [p moveToPoint:CGPointMake(10, 10)];
        [p addLineToPoint:CGPointMake(30, 20)];
        [p addLineToPoint:CGPointMake(50, 10)];
        sl.path = p.CGPath;
        sl.strokeColor = [UIColor colorWithWhite:1 alpha:0.55].CGColor;
        sl.fillColor = nil;
        sl.lineWidth = 5;
        sl.lineCap = kCALineCapRound;
        sl.lineJoin = kCALineJoinRound;
        [b.layer addSublayer:sl];
        [b addTarget:[M12CCCloser class] action:@selector(close:) forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(self, kCCChevKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [v addSubview:b];
    }
    CGFloat top = 24;
    if (@available(iOS 11.0, *)) top = MAX(24, v.safeAreaInsets.top + 6);
    b.frame = CGRectMake((v.bounds.size.width - 60) / 2.0, top, 60, 30);
    b.hidden = NO;
    [v bringSubviewToFront:b];
    M12CCExtras(v, top);
    // iOS 18 gibi: modul kolleksiyonu biraz kucuk, ustte ve solda (sag kenarda serit icin yer kalir).
    // Sistemin sunum animasyonu CCUIScrollView'u oynattigi icin onunla oynamiyoruz; sadece kolleksiyona donusum veriyoruz.
    UIView *sc = nil;
    for (UIView *s in v.subviews) if ([NSStringFromClass([s class]) isEqualToString:@"CCUIScrollView"]) { sc = s; break; }
    if (sc) {
        UIView *coll = nil;
        for (UIView *s in sc.subviews) { for (UIView *t in s.subviews) if ([NSStringFromClass([t class]) rangeOfString:@"ModuleCollection"].location != NSNotFound) { coll = t; break; } if (coll) break; }
        if (coll && coll.superview && coll.bounds.size.height > 50) {
            objc_setAssociatedObject(v, &kCollKey, coll, OBJC_ASSOCIATION_ASSIGN);
            coll.transform = CGAffineTransformIdentity;
            // gercek modul sinirlari (kolleksiyon donusumsuzken) -> ekrana sigdir
            NSMutableArray *cs = [NSMutableArray array]; M12CCCollect(coll, 0, cs);
            CGRect U = CGRectNull;
            for (UIView *c in cs) { CGRect r = [c.superview convertRect:c.frame toView:v]; if (r.size.width > 20) U = CGRectUnion(U, r); }
            CGFloat W = v.bounds.size.width;
            CGFloat tl = 20, tr = W - 40, s = 1.0, tx = 0, ty = 0;
            CGPoint cc = [coll.superview convertPoint:coll.center toView:v];
            if (!CGRectIsNull(U) && U.size.width > 50) {
                s = MIN(MAX((tr - tl) / U.size.width, 0.7), 1.08);
                tx = tl - cc.x - s * (U.origin.x - cc.x);
                ty = (top + 74) - cc.y - s * (U.origin.y - cc.y);
            }
            coll.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(s, s), CGAffineTransformMakeTranslation(tx, ty));
            CGPoint o = U.origin;
            static BOOL lg2;
            if (!lg2) { lg2 = YES; M12Dbg(@"CC kolleksiyon: U=%@ s=%.2f tx=%.1f ty=%.1f", NSStringFromCGRect(U), s, tx, ty); }
        }
    }
    static BOOL lg3;
    if (!lg3) { lg3 = YES; M12Dbg(@"CC ok: frame=%@ superview=%@ hidden=%d", NSStringFromCGRect(b.frame), NSStringFromClass([b.superview class]), b.hidden); }
}
%end
%end

// Sinif adina bagimli olmayan yedek: Kontrol Merkezi penceresinde (SBControlCenterWindow / CCUI*) bir ekran cizilince ok ekle.
static UIButton *M12MakeChevron(void) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    CAShapeLayer *sl = [CAShapeLayer layer];
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(10, 10)];
    [p addLineToPoint:CGPointMake(30, 20)];
    [p addLineToPoint:CGPointMake(50, 10)];
    sl.path = p.CGPath;
    sl.strokeColor = [UIColor colorWithWhite:1 alpha:0.55].CGColor;
    sl.fillColor = nil; sl.lineWidth = 5; sl.lineCap = kCALineCapRound; sl.lineJoin = kCALineJoinRound;
    [b.layer addSublayer:sl];
    [b addTarget:[M12CCCloser class] action:@selector(close:) forControlEvents:UIControlEventTouchUpInside];
    return b;
}

%group CCGeneric
%hook UIViewController
- (void)viewDidLayoutSubviews {
    %orig;
    if (!gCC18 || gCCChevronByClass) return;
    UIView *v = [(UIViewController *)self view];
    UIWindow *w = v.window;
    if (!w) return;
    NSString *wn = NSStringFromClass([w class]), *vn = NSStringFromClass([self class]);
    BOOL cc = ([wn rangeOfString:@"ControlCenter"].location != NSNotFound) || ([wn hasPrefix:@"CCUI"]) ||
              ([vn hasPrefix:@"CCUI"] && [vn rangeOfString:@"Overlay"].location != NSNotFound);
    if (!cc) return;
    static NSMutableSet *seen;
    if (!seen) seen = [NSMutableSet set];
    NSString *k = [wn stringByAppendingFormat:@"/%@", vn];
    if (![seen containsObject:k]) {
        [seen addObject:k];
        NSMutableString *o = [NSMutableString string]; M12DumpTree(w, 0, 3, o);
        M12Dbg(@"CC (yedek) pencere=%@ vc=%@ agac:%@", wn, vn, o);
    }
    UIButton *b = objc_getAssociatedObject(w, kCCChevKey);
    if (!b) { b = M12MakeChevron(); objc_setAssociatedObject(w, kCCChevKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC); [w addSubview:b]; }
    CGFloat top = 24;
    if (@available(iOS 11.0, *)) top = MAX(24, w.safeAreaInsets.top + 6);
    b.frame = CGRectMake((w.bounds.size.width - 60) / 2.0, top, 60, 30);
    [w bringSubviewToFront:b];
}
%end
%end

#pragma mark - Klavye titresimi (iOS 16)

static UIImpactFeedbackGenerator *gKeyGen;
static CFTimeInterval gKeyLast = 0;
static NSMutableDictionary *gKeyOrigs;

static void KeyHaptic(void) {
    if (!gKeyHaptic) return;
    CFTimeInterval n = CACurrentMediaTime();
    if (n - gKeyLast < 0.03) return;
    gKeyLast = n;
    if (!gKeyGen) gKeyGen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gKeyGen impactOccurred];
    [gKeyGen prepare];
}

// Tus tiklama sesi metodlarinin hepsi ayni sekilde: orijinali cagir, sonra titret.
// Parametre sayisini bilmedigimiz icin 3 tamsayi arguman aynen gecirilir.
static void KeyHook(id self, SEL _cmd, intptr_t a, intptr_t b, intptr_t c) {
    NSValue *v = nil;
    for (Class k = object_getClass(self); k && !v; k = class_getSuperclass(k)) {
        v = gKeyOrigs[[NSString stringWithFormat:@"%s|%s", class_getName(k), sel_getName(_cmd)]];
    }
    if (v) ((void (*)(id, SEL, intptr_t, intptr_t, intptr_t))[v pointerValue])(self, _cmd, a, b, c);
    KeyHaptic();
}

static void InitKeyboardHaptic(void) {
    gKeyOrigs = [NSMutableDictionary dictionary];
    int hooked = 0;
    for (NSString *cn in @[@"UIKeyboardLayoutStar", @"UIKeyboardImpl"]) {
        Class cls = objc_getClass(cn.UTF8String);
        if (!cls) continue;
        unsigned int mc = 0;
        Method *ms = class_copyMethodList(cls, &mc);
        for (unsigned int i = 0; i < mc; i++) {
            SEL s = method_getName(ms[i]);
            const char *nm = sel_getName(s);
            if (!strstr(nm, "playKeyClickSound")) continue;
            const char *enc = method_getTypeEncoding(ms[i]);
            if (!enc || enc[0] != 'v') continue;   // sadece donus degeri olmayan metodlar
            IMP orig = NULL;
            MSHookMessageEx(cls, s, (IMP)KeyHook, &orig);
            if (orig) {
                gKeyOrigs[[NSString stringWithFormat:@"%s|%s", class_getName(cls), nm]] = [NSValue valueWithPointer:(void *)orig];
                hooked++;
            }
        }
        if (ms) free(ms);
    }
    if (!hooked) NSLog(@"[Modern1218] klavye tik metodu bulunamadi (titresim calismaz)");
}

#pragma mark - iOS 16 batarya (yuzde ikonun icinde)

@interface _UIBatteryView : UIView
@end

static NSHashTable *gBatteryViews;
static const void *kBattLabelKey = &kBattLabelKey;

static double BatteryPercent(UIView *bv) {
    id v = SafeValue(bv, @"chargePercent");
    if ([v isKindOfClass:[NSNumber class]]) {
        double d = [v doubleValue];
        if (d >= 0) return d <= 1.0 ? d * 100.0 : d;
    }
    UIDevice *dev = [UIDevice currentDevice];
    dev.batteryMonitoringEnabled = YES;
    return dev.batteryLevel >= 0 ? dev.batteryLevel * 100.0 : -1.0;
}

static CGFloat Luma(UIColor *c) {
    CGFloat r = 1, g = 1, b = 1, a = 1, w = 1;
    if ([c getRed:&r green:&g blue:&b alpha:&a]) return 0.299 * r + 0.587 * g + 0.114 * b;
    if ([c getWhite:&w alpha:&a]) return w;
    return 1.0;
}

static void UpdateBatteryLabel(UIView *bv) {
    UILabel *lab = objc_getAssociatedObject(bv, kBattLabelKey);
    if (!gBatteryInside) { lab.hidden = YES; return; }
    double pct = BatteryPercent(bv);
    if (pct < 0) { lab.hidden = YES; return; }
    if (!lab) {
        lab = [[UILabel alloc] init];
        lab.textAlignment = NSTextAlignmentCenter;
        lab.adjustsFontSizeToFitWidth = YES;
        lab.minimumScaleFactor = 0.6;
        lab.userInteractionEnabled = NO;
        lab.backgroundColor = [UIColor clearColor];
        objc_setAssociatedObject(bv, kBattLabelKey, lab, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [bv addSubview:lab];
    }
    if (lab.superview != bv) [bv addSubview:lab];
    lab.hidden = NO;
    CGRect b = bv.bounds;
    lab.frame = CGRectMake(0, 0, MAX(b.size.width - 2.5, 4), b.size.height);   // sag taraftaki kutup ucu payi
    lab.font = [UIFont systemFontOfSize:MIN(b.size.height * 0.82, 12.0) weight:UIFontWeightBold];
    lab.text = [NSString stringWithFormat:@"%d", (int)lround(pct)];

    id fc = SafeValue(bv, @"fillColor");
    id bc = SafeValue(bv, @"bodyColor");
    UIColor *fill = [fc isKindOfClass:[UIColor class]] ? fc : [UIColor whiteColor];
    UIColor *body = [bc isKindOfClass:[UIColor class]] ? bc : [UIColor whiteColor];
    // dolgu yazinin arkasini kapliyorsa dolguya zit renk, bossa cerceve (status bar) rengi
    if (pct >= 45) lab.textColor = (Luma(fill) < 0.5) ? [UIColor whiteColor] : [UIColor blackColor];
    else lab.textColor = body;
    [bv bringSubviewToFront:lab];
}

static void RefreshBatteryViews(void) {
    for (UIView *v in gBatteryViews.allObjects) UpdateBatteryLabel(v);
}

%group BatteryHooks
%hook _UIBatteryView
- (void)layoutSubviews {
    %orig;
    if (!gBatteryViews) gBatteryViews = [NSHashTable weakObjectsHashTable];
    [gBatteryViews addObject:self];
    UpdateBatteryLabel(self);
}
%end
%end

#pragma mark - iOS 16 batarya (eski durum cubugu: UIStatusBarBatteryItemView)

// Ana tuslu cihazlarda (iPhone 8 ve oncesi) durum cubugu eski tur: ikon bir RESIM olarak cizilir,
// icine view eklemek ise yaramaz. Bu yuzden batarya resmini kendimiz cizip sistemin resmi yerine veriyoruz.
static NSCache *gBattImgCache;

static UIColor *M12ImageTint(UIImage *img) {
    CGImageRef cg = img.CGImage;
    if (!cg) return [UIColor whiteColor];
    unsigned char px[4] = {0, 0, 0, 0};
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(px, 1, 1, 8, 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!c) return [UIColor whiteColor];
    CGContextSetInterpolationQuality(c, kCGInterpolationMedium);
    CGContextDrawImage(c, CGRectMake(0, 0, 1, 1), cg);
    CGContextRelease(c);
    CGFloat a = px[3] / 255.0;
    if (a < 0.02) return [UIColor whiteColor];
    return [UIColor colorWithRed:MIN(px[0] / 255.0 / a, 1) green:MIN(px[1] / 255.0 / a, 1) blue:MIN(px[2] / 255.0 / a, 1) alpha:1];
}

static UIImage *M12BatteryImage(CGSize sz, CGFloat scale, BOOL dark) {
    UIDevice *dev = [UIDevice currentDevice];
    dev.batteryMonitoringEnabled = YES;
    if (dev.batteryLevel < 0) return nil;
    int pct = (int)lround(dev.batteryLevel * 100.0);
    BOOL charging = dev.batteryState == UIDeviceBatteryStateCharging || dev.batteryState == UIDeviceBatteryStateFull;
    BOOL lpm = [[NSProcessInfo processInfo] isLowPowerModeEnabled];

    NSString *key = [NSString stringWithFormat:@"%d-%d-%d-%d-%.0fx%.0f@%.0f", pct, charging, lpm, dark, sz.width, sz.height, scale];
    if (!gBattImgCache) gBattImgCache = [[NSCache alloc] init];
    UIImage *hit = [gBattImgCache objectForKey:key];
    if (hit) return hit;

    UIColor *base = dark ? [UIColor blackColor] : [UIColor whiteColor];
    UIColor *fillC = base;
    if (charging)            fillC = [UIColor colorWithRed:0.30 green:0.85 blue:0.39 alpha:1];
    else if (lpm)            fillC = [UIColor colorWithRed:1.00 green:0.80 blue:0.00 alpha:1];
    else if (pct <= 20)      fillC = [UIColor colorWithRed:1.00 green:0.23 blue:0.19 alpha:1];

    CGFloat W = sz.width, H = sz.height, nub = 1.6;
    CGRect body = CGRectMake(0, 0, W - nub - 0.5, H);
    UIGraphicsBeginImageContextWithOptions(sz, NO, scale);
    CGContextRef x = UIGraphicsGetCurrentContext();

    UIBezierPath *bp = [UIBezierPath bezierPathWithRoundedRect:body cornerRadius:H * 0.32];
    [[base colorWithAlphaComponent:0.35] setFill];     // bos kisim: yari saydam plaka
    [bp fill];

    CGContextSaveGState(x);
    [bp addClip];
    CGFloat fw = MAX(body.size.width * (pct / 100.0), 2.0);
    [fillC setFill];
    UIRectFill(CGRectMake(0, 0, fw, H));                // dolu kisim
    CGContextRestoreGState(x);

    UIBezierPath *np = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(W - nub, H * 0.5 - H * 0.17, nub, H * 0.34) cornerRadius:nub * 0.5];
    [[base colorWithAlphaComponent:0.45] setFill];
    [np fill];

    // iOS 16 gibi: rakam ikonun ortasinda; dolu kisimda dolguya zit renk, bos kisimda cerceve rengi
    NSString *txt = [NSString stringWithFormat:@"%d", pct];
    UIFont *font = [UIFont systemFontOfSize:H * 0.74 weight:UIFontWeightBold];
    UIColor *onFill = (Luma(fillC) < 0.5) ? [UIColor whiteColor] : [UIColor blackColor];
    NSMutableDictionary *at = [@{NSFontAttributeName: font} mutableCopy];
    CGSize ts = [txt sizeWithAttributes:at];
    CGPoint tp = CGPointMake((body.size.width - ts.width) / 2.0, (H - ts.height) / 2.0);
    CGContextSaveGState(x);
    CGContextClipToRect(x, CGRectMake(0, 0, fw, H));
    at[NSForegroundColorAttributeName] = onFill;
    [txt drawAtPoint:tp withAttributes:at];
    CGContextRestoreGState(x);
    CGContextSaveGState(x);
    CGContextClipToRect(x, CGRectMake(fw, 0, W, H));
    at[NSForegroundColorAttributeName] = base;
    [txt drawAtPoint:tp withAttributes:at];
    CGContextRestoreGState(x);

    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (!out) return nil;
    [gBattImgCache setObject:out forKey:key];
    return out;
}

// Ana tuslu cihazlarda (Neptune / iPhone X cubugu olmadan) durum cubugu ogesi ikonu RESIM olarak cizer.
// Nasil cizdigine bagli kalmamak icin: sistemin ogesini gizleyip (alpha 0) yerine, ayni konumda kendi ikonumuzu koyuyoruz.
@interface UIStatusBarBatteryItemView : UIView
@end

static NSHashTable *gLegacyItems;
static const void *kBattOverlayKey = &kBattOverlayKey;

static id M12KVC(id o, NSString *k) {
    @try { return [o valueForKey:k]; } @catch (__unused NSException *e) { return nil; }
}

static BOOL M12ItemIsDark(UIView *item) {
    id fs = M12KVC(item, @"foregroundStyle");
    for (NSString *k in @[@"imageTintColor", @"tintColor", @"textColor"]) {
        id c = fs ? M12KVC(fs, k) : nil;
        if ([c isKindOfClass:[UIColor class]]) return Luma((UIColor *)c) < 0.5;
    }
    return NO;
}

// Gorunur mu? (Neptune / X cubugu eski ogeyi gizleyip ayri cubuk gosterirse ikinci bir batarya cizmeyelim)
static BOOL M12ChainVisible(UIView *v) {
    if (!v.window) return NO;
    for (UIView *p = v; p; p = p.superview) {
        if (p.hidden || p.alpha < 0.01) return NO;
    }
    return YES;
}

static void M12UpdateLegacyBattery(UIView *item) {
    UIView *parent = item.superview;
    if (!parent) return;
    UIImageView *ov = objc_getAssociatedObject(item, kBattOverlayKey);
    if (!gBatteryInside) {
        if (ov && !ov.hidden) { ov.hidden = YES; item.alpha = 1.0; }
        return;
    }
    if (!item.window || item.hidden || !M12ChainVisible(parent)) { ov.hidden = YES; return; }
    if (!ov) {
        ov = [[UIImageView alloc] init];
        ov.userInteractionEnabled = NO;
        ov.contentMode = UIViewContentModeCenter;
        objc_setAssociatedObject(item, kBattOverlayKey, ov, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (ov.superview != parent) [parent addSubview:ov];
    ov.hidden = NO;
    if (item.alpha > 0.001) item.alpha = 0;   // sistemin kendi ikonu zaten cizilmisse gizle (setAlpha tek basina yetmiyordu)
    CGSize isz = CGSizeMake(25, 12);
    ov.frame = CGRectMake(CGRectGetMidX(item.frame) - isz.width / 2.0, CGRectGetMidY(item.frame) - isz.height / 2.0, isz.width, isz.height);
    ov.image = M12BatteryImage(isz, [UIScreen mainScreen].scale, M12ItemIsDark(item));
}

static void M12RefreshLegacyBattery(void) {
    for (UIView *v in gLegacyItems.allObjects) M12UpdateLegacyBattery(v);
}

%group LegacyBatteryHooks
%hook UIStatusBarBatteryItemView
- (void)setAlpha:(CGFloat)a {
    %orig(gBatteryInside ? 0.0 : a);
}
- (void)layoutSubviews {
    %orig;
    if (!gLegacyItems) gLegacyItems = [NSHashTable weakObjectsHashTable];
    [gLegacyItems addObject:self];
    M12UpdateLegacyBattery(self);
}
- (void)setFrame:(CGRect)f {
    %orig;
    M12UpdateLegacyBattery(self);
}
- (BOOL)updateForNewData:(id)d actions:(int)a {
    BOOL r = %orig;
    M12UpdateLegacyBattery(self);
    return r;
}
%end
%end

// Yuzde ikonun icinde gorundugunden sistemin yanindaki "%87" yazisini gizle
%group LegacyPercentHooks
%hook UIStatusBarBatteryPercentItemView
- (void)setAlpha:(CGFloat)a {
    %orig(gBatteryInside ? 0.0 : a);
}
- (void)layoutSubviews {
    %orig;
    UIView *sv = (UIView *)self;
    if (gBatteryInside && sv.alpha > 0.001) sv.alpha = 0;
}
%end
%end

static void InitBattery(BOOL isSB) {
    [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    if (!isSB) {   // uygulamalarda ayar degisince haber almak icin
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                        NULL, PrefsChanged, kPrefsNotif, NULL,
                                        CFNotificationSuspensionBehaviorCoalesce);
    }
    [[NSNotificationCenter defaultCenter] addObserverForName:UIDeviceBatteryLevelDidChangeNotification
                                                      object:nil queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) { RefreshBatteryViews(); }];
    [[NSNotificationCenter defaultCenter] addObserverForName:UIDeviceBatteryStateDidChangeNotification
                                                      object:nil queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) { RefreshBatteryViews(); }];
    if (objc_getClass("UIStatusBarBatteryItemView")) {
        UIDevice *dv = [UIDevice currentDevice];
        dv.batteryMonitoringEnabled = YES;
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        for (NSNotificationName nn in @[UIDeviceBatteryLevelDidChangeNotification, UIDeviceBatteryStateDidChangeNotification, NSProcessInfoPowerStateDidChangeNotification]) {
            [nc addObserverForName:nn object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) { M12RefreshLegacyBattery(); }];
        }
        %init(LegacyBatteryHooks);
        if (isSB) NSLog(@"[Modern1218] eski durum cubugu batarya hook'u kuruldu");
    }
    if (objc_getClass("UIStatusBarBatteryPercentItemView")) {
        %init(LegacyPercentHooks);
    }
    if (objc_getClass("_UIBatteryView")) {
        %init(BatteryHooks);
    } else if (isSB) {
        NSLog(@"[Modern1218] _UIBatteryView bulunamadi (batarya ikonu degistirilemedi)");
    }
}

static void InitCCGroups(void) {
    static BOOL a, b;
    if (!a && objc_getClass("CCUIContentModuleContainerView")) { a = YES; %init(CCHooks); M12Dbg(@"Kontrol Merkezi kutu hook'u kuruldu"); }
    if (!b && objc_getClass("CCUIModularControlCenterOverlayViewController")) { b = YES; %init(CC18Hooks); M12Dbg(@"Kontrol Merkezi ok hook'u kuruldu"); }
    static BOOL logged;
    if (!logged && !(a && b)) {
        logged = YES;
        int n = objc_getClassList(NULL, 0);
        Class *cl = (Class *)malloc(sizeof(Class) * n);
        n = objc_getClassList(cl, n);
        NSMutableArray *names = [NSMutableArray array];
        for (int i = 0; i < n; i++) { const char *c = class_getName(cl[i]); if (!strncmp(c, "CCUI", 4)) [names addObject:@(c)]; }
        free(cl);
        M12Dbg(@"CC siniflari (%lu): %@", (unsigned long)names.count, [names componentsJoinedByString:@" "]);
        for (NSString *cn in @[@"SBControlCenterController", @"SBControlCenterViewController", @"CCUIModularControlCenterOverlayViewController", @"CCUIControlCenterViewController", @"CCUIContentModuleContainerView", @"CCUIRoundButton", @"CCUIControlCenterPageContainerViewController", @"SBControlCenterWindow"])
            M12Dbg(@"  sinif %@ : %@", cn, objc_getClass(cn.UTF8String) ? @"VAR" : @"YOK");
    }
}

#pragma mark - Baslangic

// Cokme kesici: SpringBoard acilisinda (45 sn icinde) cokerse bir sonraki acilista riskli ozellikleri kapat
static void BootGuard(void) {
    NSString *path = @"/var/mobile/Library/Preferences/com.4nn0y3dd.modern1218.boot.plist";
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:path];
    int n = [d[@"n"] intValue] + 1;
    [@{@"n": @(n)} writeToFile:path atomically:YES];
    if (n >= 2) {
        NSLog(@"[Modern1218] onceki acilis tamamlanmadi (cokme?): riskli ozellikler kapatiliyor");
        CFStringRef dom = CFSTR("com.4nn0y3dd.modern1218");
        for (NSString *k in @[@"appLibrary", @"ccRound", @"dockStyle", @"spotlightRound", @"keyboardHaptic", @"cc18",
                              @"hideUnlockText", @"aodClockStyle", @"clockTapPulse", @"batteryInside"]) {
            CFPreferencesSetAppValue((__bridge CFStringRef)k, kCFBooleanFalse, dom);
        }
        CFPreferencesAppSynchronize(dom);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(45.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [@{@"n": @0} writeToFile:path atomically:YES];
    });
}

%ctor {
    BOOL isSB = [[[NSBundle mainBundle] bundleIdentifier] isEqualToString:@"com.apple.springboard"];
    if (isSB) BootGuard();
    if (isSB) dlopen("/System/Library/PrivateFrameworks/ControlCenterUIKit.framework/ControlCenterUIKit", RTLD_LAZY);
    if (isSB) dlopen("/System/Library/PrivateFrameworks/ControlCenterUI.framework/ControlCenterUI", RTLD_LAZY);
    LoadPrefs();
    InitBattery(isSB);
    InitKeyboardHaptic();   // klavye uygulamanin icinde calisir
    if (!isSB) return;   // uygulamalarda yalnizca batarya ikonu + klavye
    RegisterCustomFonts();
    M12FontProvider = ^UIFont *(CGFloat size, UIFontWeight weight) {
        return FontFor(gClockFont, weight, size);
    };
    M12ClockFontProvider = ^UIFont *(CGFloat size) {
        return FontFor(gClockFont, WeightFor(gClockWeight), size);
    };
    M12TintProvider = ^UIColor *(void) { return ClockTint(); };
    M12WidgetsStartServices();
    M12LibraryStart();   // iOS 14 Uygulama Kitapligi
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL, PrefsChanged, kPrefsNotif, NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    [[NSNotificationCenter defaultCenter] addObserverForName:M12ReloadNotification object:nil
                                                       queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) {
        LoadPrefs();
        [gDateView setNeedsLayout];
    }];
    %init(SBHooks);
    HookGestureMethods();
    InitAOD();
    if (objc_getClass("SBDockView")) { %init(DockHooks); }
    M12Dbg(@"Modern1218 yuklendi, islem=%@ cc18=%d", [[NSProcessInfo processInfo] processName], gCC18);
    if (isSB) { %init(CCGeneric); }
    InitCCGroups();   // Kontrol Merkezi sinifi gec yuklenebilir: simdi + her yeni bundle yuklendiginde dene
    [[NSNotificationCenter defaultCenter] addObserverForName:NSBundleDidLoadNotification object:nil queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *n) { InitCCGroups(); }];
    if (objc_getClass("SBUICallToActionLabel")) {
        %init(UnlockHooks);
    }
    if (objc_getClass("SBFLockScreenDateView")) {
        %init(ClockHooks);
    } else {
        NSLog(@"[Modern1218] SBFLockScreenDateView bulunamadi");
    }
}

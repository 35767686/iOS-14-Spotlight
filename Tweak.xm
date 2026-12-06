#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static NSString *const kPrefsDomain = @"com.example.spotlightbounce";
static CFStringRef const kPrefsNotif = CFSTR("com.example.spotlightbounce/prefschanged");

static BOOL    gEnabled  = YES;
static CGFloat gDamping  = 0.45;   // dusuk = daha cok ziplar
static CGFloat gScale    = 0.92;   // baslangic boyutu
static CGFloat gDuration = 0.75;   // saniye
static CFTimeInterval gLastBounce  = 0;
static CFTimeInterval gLastGesture = 0;

@interface SBSearchViewController : UIViewController
@end

#pragma mark - Ayarlar

static double PrefDouble(CFStringRef key, double def) {
    double result = def;
    CFPropertyListRef v = CFPreferencesCopyAppValue(key, (__bridge CFStringRef)kPrefsDomain);
    if (v) {
        if (CFGetTypeID(v) == CFNumberGetTypeID()) {
            CFNumberGetValue((CFNumberRef)v, kCFNumberDoubleType, &result);
        }
        CFRelease(v);
    }
    return result;
}

static BOOL PrefBool(CFStringRef key, BOOL def) {
    BOOL result = def;
    CFPropertyListRef v = CFPreferencesCopyAppValue(key, (__bridge CFStringRef)kPrefsDomain);
    if (v) {
        if (CFGetTypeID(v) == CFBooleanGetTypeID()) {
            result = CFBooleanGetValue((CFBooleanRef)v);
        } else if (CFGetTypeID(v) == CFNumberGetTypeID()) {
            int n = 0;
            CFNumberGetValue((CFNumberRef)v, kCFNumberIntType, &n);
            result = (n != 0);
        }
        CFRelease(v);
    }
    return result;
}

static void LoadPrefs(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kPrefsDomain);
    gEnabled  = PrefBool(CFSTR("enabled"), YES);
    gDamping  = MIN(MAX(PrefDouble(CFSTR("damping"),  0.45), 0.1), 1.0);
    gScale    = MIN(MAX(PrefDouble(CFSTR("startScale"), 0.92), 0.5), 1.0);
    gDuration = MIN(MAX(PrefDouble(CFSTR("duration"), 0.75), 0.1), 2.0);
}

static void PrefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef u) {
    LoadPrefs();
}

#pragma mark - Animasyonlar

// Bir onceki spring animasyonunu iptal et (kaydirma tekrar baslarsa)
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
                     animations:^{
        view.transform = CGAffineTransformIdentity;
    } completion:nil];
}

// Yedek yontem: kucuk baslayip yaylanarak buyu
static void BounceFromSmall(UIView *view) {
    if (!gEnabled || !view) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gLastBounce < 0.6) return;
    CancelSpring(view);
    view.transform = CGAffineTransformMakeScale(gScale, gScale);
    SpringToIdentity(view);
}

static BOOL IsSpotlightVC(UIViewController *vc) {
    NSString *n = NSStringFromClass([vc class]);
    return [n isEqualToString:@"SBSearchViewController"] ||
           [n isEqualToString:@"SBHomeScreenSpotlightViewController"] ||
           [n isEqualToString:@"SPUISearchViewController"];
}

#pragma mark - Hooks

// Yedek: gesture hook'u calismazsa Spotlight acilinca bounce yap
%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (IsSpotlightVC(self)) {
        // Kaydirma sirasinda zaten efekt uygulandiysa tekrar yapma
        if (CACurrentMediaTime() - gLastGesture < 2.0) return;
        NSLog(@"[SpotlightBounce] fallback viewDidAppear: %@", NSStringFromClass([self class]));
        BounceFromSmall(self.view);
    }
}
%end

// Ana yontem: parmak kaydirirken efekt, birakinca bounce
%group SearchGesture
%hook SBSearchViewController

// Kaydirma boyunca surekli cagrilir (percent: 0.0 - 1.0)
- (void)searchGesture:(id)gesture changedPercentComplete:(double)percent {
    %orig;
    if (!gEnabled) return;
    gLastGesture = CACurrentMediaTime();

    UIView *v = self.view;
    CancelSpring(v);

    CGFloat p = MIN(MAX(percent, 0.0), 1.0);
    // Kaydirirken sadece yarim yola kadar buyur; kalan kismi birakinca
    // yaylanarak (overshoot ile) tamamlanir -> gercek bounce hissi
    CGFloat s = gScale + (1.0 - gScale) * 0.5 * p;
    v.transform = CGAffineTransformMakeScale(s, s);
}

- (void)searchGesture:(id)gesture completedShowing:(BOOL)showing {
    %orig;
    if (!gEnabled) return;
    gLastGesture = CACurrentMediaTime();
    NSLog(@"[SpotlightBounce] completedShowing:%d", showing);

    UIView *v = self.view;
    if (showing) {
        SpringToIdentity(v);                 // bounce
    } else {
        CancelSpring(v);
        [UIView animateWithDuration:0.2 animations:^{
            v.transform = CGAffineTransformIdentity;
        }];
    }
}

%end
%end

%ctor {
    LoadPrefs();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL, PrefsChanged, kPrefsNotif, NULL,
                                    CFNotificationSuspensionBehaviorCoalesce);
    %init;
    if (objc_getClass("SBSearchViewController")) {
        %init(SearchGesture);
    }
}

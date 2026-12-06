#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static NSString *const kPrefsDomain = @"com.example.spotlightbounce";
static CFStringRef const kPrefsNotif = CFSTR("com.example.spotlightbounce/prefschanged");

static BOOL    gEnabled  = YES;
static CGFloat gDamping  = 0.45;   // dusuk = daha cok ziplar
static CGFloat gScale    = 0.92;   // baslangic boyutu
static CGFloat gDuration = 0.75;   // saniye
static CFTimeInterval gLastBounce = 0;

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

#pragma mark - Bounce

static void SBBounceView(UIView *view) {
    if (!gEnabled || !view) return;

    // Birden fazla hook ayni anda tetiklenirse tek bounce yap
    CFTimeInterval now = CACurrentMediaTime();
    if (now - gLastBounce < 0.6) return;
    gLastBounce = now;

    [view.layer removeAllAnimations];
    view.transform = CGAffineTransformMakeScale(gScale, gScale);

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

static BOOL IsSpotlightVC(UIViewController *vc) {
    NSString *n = NSStringFromClass([vc class]);
    return [n isEqualToString:@"SBSearchViewController"] ||
           [n isEqualToString:@"SBHomeScreenSpotlightViewController"] ||
           [n isEqualToString:@"SPUISearchViewController"];
}

#pragma mark - Hooks

// Genel yontem: Spotlight view controller'i ekranda belirince bounce yap
%hook UIViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    if (IsSpotlightVC(self)) {
        NSLog(@"[SpotlightBounce] viewDidAppear: %@", NSStringFromClass([self class]));
        SBBounceView(self.view);
    }
}
%end

// Ek yontem: asagi cekme hareketi tamamlaninca
%group SearchGesture
%hook SBSearchViewController
- (void)searchGesture:(id)gesture completedShowing:(BOOL)showing {
    %orig;
    if (showing) {
        NSLog(@"[SpotlightBounce] searchGesture:completedShowing:");
        SBBounceView(self.view);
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

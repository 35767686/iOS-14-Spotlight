#import <UIKit/UIKit.h>

@interface SBSearchViewController : UIViewController
@end

// Spotlight'in bounce efekti
static void SBBounceView(UIView *view) {
    if (!view) return;

    [view.layer removeAllAnimations];
    view.transform = CGAffineTransformMakeScale(0.92, 0.92);

    [UIView animateWithDuration:0.75
                          delay:0
         usingSpringWithDamping:0.45   // kucuk deger = daha cok zipliyor
          initialSpringVelocity:0.9
                        options:UIViewAnimationOptionAllowUserInteraction |
                                UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        view.transform = CGAffineTransformIdentity;
    } completion:nil];
}

%hook SBSearchViewController

// Asagi cekme hareketi tamamlandiginda cagrilir
- (void)searchGesture:(id)gesture completedShowing:(BOOL)showing {
    %orig;
    if (showing) {
        SBBounceView(self.view);
    }
}

%end

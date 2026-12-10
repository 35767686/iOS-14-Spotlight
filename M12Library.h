// M12Library - iOS 14 tarzi Uygulama Kitapligi (App Library)
#import <UIKit/UIKit.h>

@interface M12Library : UIView
+ (BOOL)isOpen;
+ (void)presentInWindow:(UIWindow *)window;
+ (void)closeIfOpen;
+ (void)beginInteractiveInWindow:(UIWindow *)window;
+ (void)updateInteractive:(CGFloat)p;
+ (void)endInteractive:(BOOL)complete;
@end

// Ana ekranda sag kenardan sola kaydirinca (son sayfadayken) kitapligi acan hareketi kurar
FOUNDATION_EXPORT void M12LibraryStart(void);

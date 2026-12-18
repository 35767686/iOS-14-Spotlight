// Modern1218 - yapimci: 4nn0y3dd
// iOS 16 tarzi kilit ekrani widget'lari (saat altinda sira + tarih satirinda satir ici widget)

#import <UIKit/UIKit.h>

FOUNDATION_EXPORT NSString *const M12ReloadNotification;

// Tweak.xm burayi doldurur: saat yazi tipiyle ayni aileden font verir
FOUNDATION_EXPORT UIFont *(^M12FontProvider)(CGFloat size, UIFontWeight weight);
// Saat onizlemesi icin: ayarlardaki saat fontu / kalinligi ve su anki (otomatik dahil) renk
FOUNDATION_EXPORT UIFont *(^M12ClockFontProvider)(CGFloat size);
FOUNDATION_EXPORT UIColor *(^M12TintProvider)(void);

#pragma mark - Ayar yardimcilari
FOUNDATION_EXPORT NSString *M12PrefString(NSString *key, NSString *def);
FOUNDATION_EXPORT double    M12PrefDouble(NSString *key, double def);
FOUNDATION_EXPORT BOOL      M12PrefBool(NSString *key, BOOL def);
// Ayari yazar, Ayarlar uygulamasi ve tweak'e haber verir
FOUNDATION_EXPORT void      M12PrefSet(NSString *key, id value);

#pragma mark - Widget katalogu
// Her eleman: @{@"id", @"title", @"inline"(BOOL)}
FOUNDATION_EXPORT NSArray<NSDictionary *> *M12WidgetCatalog(void);
FOUNDATION_EXPORT NSString *M12WidgetTitle(NSString *type);

// Servisleri baslat (pil izleme, calan muzik, periyodik yenileme)
FOUNDATION_EXPORT void M12WidgetsStartServices(void);

// Tarih satiri: "Pzt 6 Ara"
FOUNDATION_EXPORT NSString *M12DateString(void);
// Satir ici widget metni (ayar "none" ise nil)
FOUNDATION_EXPORT NSString *M12InlineText(void);

#pragma mark - Tek widget
@interface M12WidgetView : UIView
@property (nonatomic, assign) BOOL editing;   // bos yuvada "+" goster
- (instancetype)initWithType:(NSString *)type rect:(BOOL)rect unit:(CGFloat)unit tint:(UIColor *)tint;
- (void)refresh;
@end

#pragma mark - Widget sirasi
@interface M12WidgetBar : UIView
@property (nonatomic, strong) UIColor *tint;
@property (nonatomic, assign) BOOL editing;
@property (nonatomic, readonly) BOOL isEmpty;
+ (CGSize)barSize;
- (void)rebuild;   // yerlesim / yuva degisince
- (void)refresh;   // sadece icerik
@end

#pragma mark - Kilit ekraninda duzenleme
@interface M12Editor : UIView
+ (BOOL)isShownInWindow:(UIWindow *)window;
+ (void)presentInWindow:(UIWindow *)window tint:(UIColor *)tint;
+ (void)presentSheetInWindow:(UIWindow *)window tint:(UIColor *)tint;
@end

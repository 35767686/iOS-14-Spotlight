#import <Preferences/PSListController.h>
#import <objc/message.h>
#import <spawn.h>
#import "../M12Lang.h"

@interface M12PRootListController : PSListController
@end

@implementation M12PRootListController

// Root.plist Ingilizce yazilidir; secili dile gore basliklar, alt yazilar ve secenek adlari cevrilir.
- (NSArray *)specifiers {
    if (!_specifiers) {
        M12LangReload();
        NSArray *list = [self loadSpecifiersFromPlistName:@"Root" target:self];
        SEL getProp = NSSelectorFromString(@"propertyForKey:");
        SEL setProp = NSSelectorFromString(@"setProperty:forKey:");
        for (id sp in list) {
            @try {
                NSString *nm = [sp valueForKey:@"name"];
                if ([nm isKindOfClass:[NSString class]] && nm.length) [sp setValue:M12L(nm) forKey:@"name"];
                id foot = ((id (*)(id, SEL, id))objc_msgSend)(sp, getProp, @"footerText");
                if ([foot isKindOfClass:[NSString class]] && [foot length]) {
                    ((void (*)(id, SEL, id, id))objc_msgSend)(sp, setProp, M12L(foot), @"footerText");
                }
                NSDictionary *td = [sp valueForKey:@"titleDictionary"];
                if ([td isKindOfClass:[NSDictionary class]] && td.count) {
                    NSMutableDictionary *nd = [NSMutableDictionary dictionary];
                    for (id k in td) nd[k] = M12L(td[k]);
                    [sp setValue:nd forKey:@"titleDictionary"];
                }
            } @catch (NSException *e) {}
        }
        _specifiers = [list mutableCopy];
    }
    return _specifiers;
}

// Dil secim ekranindan donunce sayfa yeni dille yeniden kurulur
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    M12LangReload();
    _specifiers = nil;
    [self reloadSpecifiers];
}

- (void)respring {
    pid_t pid;
    const char *args[] = { "killall", "-9", "SpringBoard", NULL };
    posix_spawn(&pid, "/usr/bin/killall", NULL, NULL, (char *const *)args, NULL);
}

@end

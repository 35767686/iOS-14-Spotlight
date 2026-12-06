#import <Preferences/PSListController.h>

@interface M12PRootListController : PSListController
@end

@implementation M12PRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

@end

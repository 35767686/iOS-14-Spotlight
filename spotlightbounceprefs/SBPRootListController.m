#import <Preferences/PSListController.h>

@interface SBPRootListController : PSListController
@end

@implementation SBPRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

@end

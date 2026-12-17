#import "M12Lang.h"

static NSString *const kDomain = @"com.4nn0y3dd.modern1218";
static NSString *const kLangDir = @"/Library/Modern1218/Lang";
static NSString *gCode;
static NSDictionary *gTable;

void M12LangReload(void) {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kDomain);
    CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("language"), (__bridge CFStringRef)kDomain);
    NSString *c = @"en";
    if (v) {
        if (CFGetTypeID(v) == CFStringGetTypeID()) c = [(__bridge NSString *)v copy];
        CFRelease(v);
    }
    if (![c length]) c = @"en";
    gCode = c;
    gTable = nil;
    if (![c isEqualToString:@"en"]) {
        NSString *path = [NSString stringWithFormat:@"%@/%@.strings", kLangDir, c];
        gTable = [NSDictionary dictionaryWithContentsOfFile:path];
    }
}

NSString *M12LangCode(void) {
    if (!gCode) M12LangReload();
    return gCode;
}

NSString *M12L(NSString *key) {
    if (!key.length) return key;
    if (!gCode) M12LangReload();
    NSString *v = gTable[key];
    return v.length ? v : key;
}

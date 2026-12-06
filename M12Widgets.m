// Modern1216 - yapimci: 4nn0y3dd
// iOS 16 tarzi kilit ekrani widget'lari

#import "M12Widgets.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <QuartzCore/QuartzCore.h>

#pragma clang diagnostic ignored "-Warc-performSelector-leaks"

NSString *const M12ReloadNotification = @"M12WidgetsReload";
UIFont *(^M12FontProvider)(CGFloat size, UIFontWeight weight) = nil;

static NSString *const kDomain = @"com.4nn0y3dd.modern1216";
static CFStringRef const kNotifyName = CFSTR("com.4nn0y3dd.modern1216/prefschanged");

#pragma mark - Ayar yardimcilari

static id PrefCopy(NSString *key) {
    CFPropertyListRef v = CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kDomain);
    return CFBridgingRelease(v);
}

NSString *M12PrefString(NSString *key, NSString *def) {
    id v = PrefCopy(key);
    return [v isKindOfClass:[NSString class]] ? v : def;
}

double M12PrefDouble(NSString *key, double def) {
    id v = PrefCopy(key);
    return [v isKindOfClass:[NSNumber class]] ? [v doubleValue] : def;
}

BOOL M12PrefBool(NSString *key, BOOL def) {
    id v = PrefCopy(key);
    return [v isKindOfClass:[NSNumber class]] ? [v boolValue] : def;
}

void M12PrefSet(NSString *key, id value) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, (__bridge CFStringRef)kDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kDomain);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), kNotifyName, NULL, NULL, YES);
    [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
}

static UIFont *M12Font(CGFloat size, UIFontWeight w) {
    UIFont *f = M12FontProvider ? M12FontProvider(size, w) : nil;
    return f ?: [UIFont systemFontOfSize:size weight:w];
}

#pragma mark - Katalog

NSArray<NSDictionary *> *M12WidgetCatalog(void) {
    static NSArray *c;
    static dispatch_once_t t;
    dispatch_once(&t, ^{
        c = @[
            @{@"id": @"battery",      @"title": @"Pil",            @"inline": @YES},
            @{@"id": @"date",         @"title": @"Tarih",          @"inline": @NO},
            @{@"id": @"weather",      @"title": @"Hava Durumu",    @"inline": @YES},
            @{@"id": @"alarm",        @"title": @"Sonraki Alarm",  @"inline": @YES},
            @{@"id": @"music",        @"title": @"Müzik",          @"inline": @YES},
            @{@"id": @"storage",      @"title": @"Depolama",       @"inline": @YES},
            @{@"id": @"worldclock",   @"title": @"Dünya Saati",    @"inline": @YES},
            @{@"id": @"yearprogress", @"title": @"Yıl İlerlemesi", @"inline": @YES},
            @{@"id": @"custom",       @"title": @"Özel Metin",     @"inline": @YES},
        ];
    });
    return c;
}

NSString *M12WidgetTitle(NSString *type) {
    for (NSDictionary *d in M12WidgetCatalog()) if ([d[@"id"] isEqualToString:type]) return d[@"title"];
    return @"Boş";
}

#pragma mark - Tarih yardimcilari

static NSString *Fmt(NSString *tmpl, NSDate *d, NSTimeZone *tz) {
    static NSDateFormatter *f;
    if (!f) f = [[NSDateFormatter alloc] init];
    f.locale = [NSLocale autoupdatingCurrentLocale];
    f.timeZone = tz ?: [NSTimeZone localTimeZone];
    f.dateFormat = [NSDateFormatter dateFormatFromTemplate:tmpl options:0 locale:f.locale];
    return [f stringFromDate:d] ?: @"";
}

NSString *M12DateString(void) {
    return Fmt(@"EEEdMMM", [NSDate date], nil);
}

static NSString *Trim(NSString *s) {
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

#pragma mark - Hava durumu (Open-Meteo, anahtarsiz)

static NSDictionary *gWeather;          // temp, code, isDay, city
static NSDate *gWeatherDate;
static NSString *gWeatherKey;
static BOOL gWeatherBusy;
static NSMutableDictionary *gGeo;       // sehir -> @[lat, lon, ad]

static void PostReloadMain(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
    });
}

static void WeatherFinish(BOOL ok) {
    if (!ok) gWeatherDate = [NSDate dateWithTimeIntervalSinceNow:-1500];   // 5 dk sonra tekrar dene
    gWeatherBusy = NO;
    PostReloadMain();
}

static void WeatherFetchForecast(NSString *city, double lat, double lon, NSString *name, BOOL fahrenheit) {
    NSString *u = [NSString stringWithFormat:
        @"https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&current_weather=true&temperature_unit=%@",
        lat, lon, fahrenheit ? @"fahrenheit" : @"celsius"];
    NSURLSessionDataTask *t = [[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:u]
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSDictionary *j = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSDictionary *cw = [j isKindOfClass:[NSDictionary class]] ? j[@"current_weather"] : nil;
            if ([cw isKindOfClass:[NSDictionary class]] && cw[@"temperature"]) {
                gWeather = @{@"temp": cw[@"temperature"],
                             @"code": cw[@"weathercode"] ?: @0,
                             @"isDay": cw[@"is_day"] ?: @1,
                             @"city": name ?: city};
                gWeatherDate = [NSDate date];
                WeatherFinish(YES);
            } else {
                WeatherFinish(NO);
            }
        });
    }];
    [t resume];
}

static void WeatherRefreshIfNeeded(void) {
    NSString *city = Trim(M12PrefString(@"widgetCity", @"Istanbul"));
    BOOL f = M12PrefBool(@"widgetFahrenheit", NO);
    if (!city.length || gWeatherBusy) return;
    NSString *key = [NSString stringWithFormat:@"%@|%d", city, f];
    if ([key isEqualToString:gWeatherKey] && gWeatherDate && -[gWeatherDate timeIntervalSinceNow] < 1800) return;
    gWeatherBusy = YES;
    gWeatherKey = key;
    if (!gGeo) gGeo = [NSMutableDictionary dictionary];
    NSArray *g = gGeo[city.lowercaseString];
    if (g) { WeatherFetchForecast(city, [g[0] doubleValue], [g[1] doubleValue], g[2], f); return; }

    NSMutableCharacterSet *cs = [[NSCharacterSet URLQueryAllowedCharacterSet] mutableCopy];
    [cs removeCharactersInString:@"&=+#"];
    NSString *enc = [city stringByAddingPercentEncodingWithAllowedCharacters:cs];
    NSString *u = [NSString stringWithFormat:
        @"https://geocoding-api.open-meteo.com/v1/search?name=%@&count=1&language=tr&format=json", enc];
    NSURLSessionDataTask *t = [[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:u]
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSDictionary *j = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSArray *res = [j isKindOfClass:[NSDictionary class]] ? j[@"results"] : nil;
            NSDictionary *r0 = ([res isKindOfClass:[NSArray class]] && res.count) ? res[0] : nil;
            if ([r0 isKindOfClass:[NSDictionary class]] && r0[@"latitude"] && r0[@"longitude"]) {
                NSString *nm = r0[@"name"] ?: city;
                gGeo[city.lowercaseString] = @[r0[@"latitude"], r0[@"longitude"], nm];
                WeatherFetchForecast(city, [r0[@"latitude"] doubleValue], [r0[@"longitude"] doubleValue], nm, f);
            } else {
                WeatherFinish(NO);
            }
        });
    }];
    [t resume];
}

// WMO kodu -> simge + kisa aciklama
static void WeatherDescribe(NSInteger code, BOOL day, NSString **glyph, NSString **text) {
    NSString *g = @"☁︎", *t = @"Bulutlu";
    if (code == 0)                        { g = day ? @"☀︎" : @"☾"; t = @"Açık"; }
    else if (code <= 2)                   { g = day ? @"☀︎" : @"☾"; t = @"Az bulutlu"; }
    else if (code == 3)                   { g = @"☁︎"; t = @"Kapalı"; }
    else if (code == 45 || code == 48)    { g = @"≋"; t = @"Sisli"; }
    else if (code >= 51 && code <= 57)    { g = @"☂︎"; t = @"Çisenti"; }
    else if (code >= 61 && code <= 67)    { g = @"☂︎"; t = @"Yağmurlu"; }
    else if (code >= 71 && code <= 77)    { g = @"❄︎"; t = @"Karlı"; }
    else if (code >= 80 && code <= 82)    { g = @"☂︎"; t = @"Sağanak"; }
    else if (code == 85 || code == 86)    { g = @"❄︎"; t = @"Kar sağanağı"; }
    else if (code >= 95)                  { g = @"⚡︎"; t = @"Fırtına"; }
    if (glyph) *glyph = g;
    if (text) *text = t;
}

#pragma mark - Calan muzik (MediaRemote)

typedef void (*MRGetInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
typedef void (*MRRegisterFn)(dispatch_queue_t);
static MRGetInfoFn gMRGet;
static NSString *gNPTitle, *gNPArtist;

static void RefreshNowPlaying(void) {
    if (!gMRGet) return;
    gMRGet(dispatch_get_main_queue(), ^(CFDictionaryRef info) {
        NSDictionary *d = (__bridge NSDictionary *)info;
        NSString *t = [d isKindOfClass:[NSDictionary class]] ? d[@"kMRMediaRemoteNowPlayingInfoTitle"] : nil;
        NSString *a = [d isKindOfClass:[NSDictionary class]] ? d[@"kMRMediaRemoteNowPlayingInfoArtist"] : nil;
        gNPTitle  = [t isKindOfClass:[NSString class]] ? t : nil;
        gNPArtist = [a isKindOfClass:[NSString class]] ? a : nil;
        [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
    });
}

#pragma mark - Alarm (MobileTimer, elden gelen en iyi cabasi)

static NSDate *gAlarmDate;
static NSDate *gAlarmChecked;

static NSDate *NextAlarmDate(void) {
    if (gAlarmChecked && -[gAlarmChecked timeIntervalSinceNow] < 30) return gAlarmDate;
    gAlarmChecked = [NSDate date];
    gAlarmDate = nil;
    @try {
        Class c = NSClassFromString(@"MTAlarmManager");
        if (!c) {
            dlopen("/System/Library/PrivateFrameworks/MobileTimer.framework/MobileTimer", RTLD_LAZY);
            c = NSClassFromString(@"MTAlarmManager");
        }
        if (!c) return nil;
        id mgr = [[c alloc] init];
        NSDate *best = nil;
        if ([mgr respondsToSelector:@selector(alarmsSync)]) {
            NSArray *alarms = [mgr performSelector:@selector(alarmsSync)];
            for (id a in alarms) {
                if ([a respondsToSelector:@selector(isEnabled)] &&
                    !((BOOL (*)(id, SEL))objc_msgSend)(a, @selector(isEnabled))) continue;
                if (![a respondsToSelector:@selector(nextFireDate)]) continue;
                NSDate *d = [a performSelector:@selector(nextFireDate)];
                if ([d isKindOfClass:[NSDate class]] && (!best || [d compare:best] == NSOrderedAscending)) best = d;
            }
        } else if ([mgr respondsToSelector:@selector(nextAlarmSync)]) {
            id a = [mgr performSelector:@selector(nextAlarmSync)];
            if ([a respondsToSelector:@selector(nextFireDate)]) {
                NSDate *d = [a performSelector:@selector(nextFireDate)];
                if ([d isKindOfClass:[NSDate class]]) best = d;
            }
        }
        gAlarmDate = best;
    } @catch (__unused NSException *e) {}
    return gAlarmDate;
}

#pragma mark - Servisler

static NSTimer *gTimer;

void M12WidgetsStartServices(void) {
    static BOOL started;
    if (started) return;
    started = YES;

    UIDevice *dev = [UIDevice currentDevice];
    dev.batteryMonitoringEnabled = YES;
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    void (^reload)(NSNotification *) = ^(NSNotification *n) {
        [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
    };
    [nc addObserverForName:UIDeviceBatteryLevelDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:reload];
    [nc addObserverForName:UIDeviceBatteryStateDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:reload];
    [nc addObserverForName:NSProcessInfoPowerStateDidChangeNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:reload];

    void *h = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
    if (h) {
        gMRGet = (MRGetInfoFn)dlsym(h, "MRMediaRemoteGetNowPlayingInfo");
        MRRegisterFn reg = (MRRegisterFn)dlsym(h, "MRMediaRemoteRegisterForNowPlayingNotifications");
        if (reg) reg(dispatch_get_main_queue());
        for (NSString *n in @[@"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                              @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification"]) {
            [nc addObserverForName:n object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *x) { RefreshNowPlaying(); }];
        }
        RefreshNowPlaying();
    }

    // Saat / tarih / dunya saati vb. icin periyodik yenileme
    gTimer = [NSTimer scheduledTimerWithTimeInterval:30 repeats:YES block:^(NSTimer *t) {
        [[NSNotificationCenter defaultCenter] postNotificationName:M12ReloadNotification object:nil];
    }];
}

#pragma mark - Icerik

// Donen sozluk anahtarlari:
//  glyph, value, label  : dairesel gorunum
//  progress (NSNumber)  : halka
//  title, line1, line2  : dikdortgen gorunum
//  inline               : satir ici metin
static NSDictionary *Content(NSString *type) {
    NSDate *now = [NSDate date];

    if ([type isEqualToString:@"battery"]) {
        float lv = [UIDevice currentDevice].batteryLevel;
        if (lv < 0) lv = 0;
        int pct = (int)lroundf(lv * 100.0f);
        UIDeviceBatteryState st = [UIDevice currentDevice].batteryState;
        BOOL charging = (st == UIDeviceBatteryStateCharging || st == UIDeviceBatteryStateFull);
        BOOL low = [NSProcessInfo processInfo].lowPowerModeEnabled;
        return @{@"glyph": charging ? @"⚡︎" : @"",
                 @"value": [NSString stringWithFormat:@"%d", pct], @"label": @"%",
                 @"progress": @(lv),
                 @"title": @"Pil",
                 @"line1": [NSString stringWithFormat:@"%d%%", pct],
                 @"line2": charging ? @"Şarj oluyor" : (low ? @"Düşük Güç Modu" : @"Şarjda değil"),
                 @"inline": [NSString stringWithFormat:@"%@%d%%", charging ? @"⚡︎ " : @"", pct]};
    }

    if ([type isEqualToString:@"date"]) {
        NSString *wd = [Fmt(@"EEE", now, nil) uppercaseStringWithLocale:[NSLocale autoupdatingCurrentLocale]];
        return @{@"value": Fmt(@"d", now, nil), @"label": wd,
                 @"title": [Fmt(@"MMMM", now, nil) uppercaseStringWithLocale:[NSLocale autoupdatingCurrentLocale]],
                 @"line1": Fmt(@"EEEE", now, nil),
                 @"line2": Fmt(@"dMMMM", now, nil)};
    }

    if ([type isEqualToString:@"weather"]) {
        WeatherRefreshIfNeeded();
        if (!gWeather) {
            return @{@"glyph": @"☁︎", @"value": @"--°", @"title": @"Hava Durumu",
                     @"line1": @"--°", @"line2": gWeatherBusy ? @"Yükleniyor…" : @"Veri yok",
                     @"inline": @"☁︎ --°"};
        }
        NSString *g = nil, *t = nil;
        WeatherDescribe([gWeather[@"code"] integerValue], [gWeather[@"isDay"] integerValue] != 0, &g, &t);
        NSString *temp = [NSString stringWithFormat:@"%d°", (int)lround([gWeather[@"temp"] doubleValue])];
        return @{@"glyph": g, @"value": temp,
                 @"title": [gWeather[@"city"] uppercaseStringWithLocale:[NSLocale autoupdatingCurrentLocale]],
                 @"line1": temp, @"line2": t,
                 @"inline": [NSString stringWithFormat:@"%@ %@", g, temp]};
    }

    if ([type isEqualToString:@"alarm"]) {
        NSDate *d = NextAlarmDate();
        if (!d) {
            return @{@"glyph": @"⏰︎", @"value": @"--", @"title": @"Alarm", @"line1": @"Alarm yok", @"line2": @"",
                     @"inline": @"⏰︎ --"};
        }
        NSString *tm = Fmt(@"jmm", d, nil);
        NSString *day = [Fmt(@"EEEE", d, nil) capitalizedString];
        return @{@"glyph": @"⏰︎", @"value": tm, @"title": @"Alarm", @"line1": tm, @"line2": day,
                 @"inline": [NSString stringWithFormat:@"⏰︎ %@", tm]};
    }

    if ([type isEqualToString:@"music"]) {
        NSString *t = gNPTitle, *a = gNPArtist;
        NSString *in = t.length ? [NSString stringWithFormat:@"♪ %@", t] : @"♪";
        return @{@"glyph": @"♪", @"value": @"", @"title": @"Müzik",
                 @"line1": t.length ? t : @"Çalan müzik yok", @"line2": a ?: @"",
                 @"inline": in};
    }

    if ([type isEqualToString:@"storage"]) {
        static NSDictionary *cached; static NSDate *cachedAt;
        if (!cached || -[cachedAt timeIntervalSinceNow] > 60) {
            NSDictionary *at = [[NSFileManager defaultManager] attributesOfFileSystemForPath:@"/private/var" error:nil];
            double free = [at[NSFileSystemFreeSize] doubleValue] / 1e9;
            double total = [at[NSFileSystemSize] doubleValue] / 1e9;
            double used = total > 0 ? (total - free) / total : 0;
            cached = @{@"glyph": @"", @"value": [NSString stringWithFormat:@"%d", (int)lround(free)], @"label": @"GB",
                       @"progress": @(used),
                       @"title": @"Depolama",
                       @"line1": [NSString stringWithFormat:@"%d GB boş", (int)lround(free)],
                       @"line2": [NSString stringWithFormat:@"Toplam %d GB", (int)lround(total)],
                       @"inline": [NSString stringWithFormat:@"%d GB boş", (int)lround(free)]};
            cachedAt = [NSDate date];
        }
        return cached;
    }

    if ([type isEqualToString:@"worldclock"]) {
        NSString *tzName = Trim(M12PrefString(@"widgetTZ", @"Europe/London"));
        NSTimeZone *tz = [NSTimeZone timeZoneWithName:tzName] ?: [NSTimeZone timeZoneWithName:@"Europe/London"];
        NSString *city = [[[tz.name componentsSeparatedByString:@"/"] lastObject] stringByReplacingOccurrencesOfString:@"_" withString:@" "];
        NSString *tm = Fmt(@"jmm", now, tz);
        NSInteger diff = ([tz secondsFromGMTForDate:now] - [[NSTimeZone localTimeZone] secondsFromGMTForDate:now]) / 3600;
        NSString *df = diff == 0 ? @"Aynı saat" : [NSString stringWithFormat:@"%+ld sa", (long)diff];
        NSString *abbr = city.length >= 3 ? [[city substringToIndex:3] uppercaseString] : city.uppercaseString;
        return @{@"value": tm, @"label": abbr, @"title": city, @"line1": tm, @"line2": df,
                 @"inline": [NSString stringWithFormat:@"%@ %@", abbr, tm]};
    }

    if ([type isEqualToString:@"yearprogress"]) {
        NSCalendar *cal = [NSCalendar currentCalendar];
        NSInteger doy = [cal ordinalityOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitYear forDate:now];
        NSInteger len = [cal rangeOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitYear forDate:now].length;
        double p = len ? (double)doy / (double)len : 0;
        int pct = (int)lround(p * 100.0);
        return @{@"value": [NSString stringWithFormat:@"%d", pct], @"label": @"%",
                 @"progress": @(p),
                 @"title": @"Yıl",
                 @"line1": [NSString stringWithFormat:@"%%%d", pct],
                 @"line2": [NSString stringWithFormat:@"%ld gün kaldı", (long)(len - doy)],
                 @"inline": [NSString stringWithFormat:@"Yıl %%%d", pct]};
    }

    if ([type isEqualToString:@"custom"]) {
        NSString *t = Trim(M12PrefString(@"widgetCustom", @"Merhaba"));
        return @{@"value": t, @"title": @"", @"line1": t, @"line2": @"", @"inline": t};
    }
    return nil;
}

NSString *M12InlineText(void) {
    NSString *type = M12PrefString(@"inlineWidget", @"none");
    if ([type isEqualToString:@"none"] || !type.length) return nil;
    NSString *s = Content(type)[@"inline"];
    return s.length ? s : nil;
}

#pragma mark - Tek widget gorunumu

@implementation M12WidgetView {
    NSString *_type;
    BOOL _rect;
    CGFloat _u;
    UIColor *_tint;
    BOOL _hasRing;
    CAShapeLayer *_track, *_ring;
    UILabel *_glyph, *_value, *_small, *_title, *_l1, *_l2, *_plus;
}

- (instancetype)initWithType:(NSString *)type rect:(BOOL)rect unit:(CGFloat)unit tint:(UIColor *)tint {
    CGFloat w = rect ? unit * 2 + 8 : unit;
    if ((self = [super initWithFrame:CGRectMake(0, 0, w, unit)])) {
        _type = [type copy];
        _rect = rect;
        _u = unit;
        _tint = tint ?: [UIColor whiteColor];
        self.userInteractionEnabled = NO;
        self.layer.masksToBounds = YES;
        self.layer.cornerRadius = rect ? 20.0 * (unit / 72.0) : unit / 2.0;

        BOOL bg = M12PrefBool(@"widgetBg", YES);
        double a = MIN(MAX(M12PrefDouble(@"widgetAlpha", 0.18), 0.0), 0.6);
        self.backgroundColor = bg ? [UIColor colorWithWhite:1.0 alpha:a] : [UIColor clearColor];

        _track = [CAShapeLayer layer];
        _ring = [CAShapeLayer layer];
        for (CAShapeLayer *l in @[_track, _ring]) {
            l.fillColor = [UIColor clearColor].CGColor;
            l.lineCap = kCALineCapRound;
            l.lineWidth = 4.0 * (unit / 72.0);
            [self.layer addSublayer:l];
        }
        _track.strokeColor = [_tint colorWithAlphaComponent:0.28].CGColor;
        _ring.strokeColor = _tint.CGColor;
        _ring.strokeEnd = 0;
        _track.hidden = _ring.hidden = YES;

        _glyph = [self makeLabel];
        _value = [self makeLabel];
        _small = [self makeLabel];
        _title = [self makeLabel];
        _l1 = [self makeLabel];
        _l2 = [self makeLabel];
        _plus = [self makeLabel];
        _plus.text = @"+";
        _plus.hidden = YES;
        _plus.textAlignment = NSTextAlignmentCenter;
        _plus.font = [UIFont systemFontOfSize:30 weight:UIFontWeightLight];

        for (UILabel *l in @[_glyph, _value, _small]) l.textAlignment = NSTextAlignmentCenter;
        _value.adjustsFontSizeToFitWidth = YES;
        _value.minimumScaleFactor = 0.5;
        _l1.adjustsFontSizeToFitWidth = YES;
        _l1.minimumScaleFactor = 0.6;

        [self refresh];
    }
    return self;
}

- (UILabel *)makeLabel {
    UILabel *l = [[UILabel alloc] init];
    l.textColor = _tint;
    l.backgroundColor = [UIColor clearColor];
    l.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:l];
    return l;
}

- (void)setEditing:(BOOL)editing {
    _editing = editing;
    [self refresh];
}

- (void)refresh {
    CGFloat k = _u / 72.0;
    BOOL isNone = (!_type.length || [_type isEqualToString:@"none"]);
    NSDictionary *c = isNone ? nil : Content(_type);

    _plus.hidden = !(isNone && _editing);
    if (isNone) {
        for (UILabel *l in @[_glyph, _value, _small, _title, _l1, _l2]) l.text = nil;
        _hasRing = NO;
        _track.hidden = _ring.hidden = YES;
        if (_editing) {
            self.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.10];
        } else {
            self.backgroundColor = [UIColor clearColor];
        }
        [self setNeedsLayout];
        return;
    }

    _glyph.text = c[@"glyph"];
    _value.text = c[@"value"];
    _small.text = c[@"label"];
    _title.text = c[@"title"];
    _l1.text = c[@"line1"];
    _l2.text = c[@"line2"];

    NSNumber *p = c[@"progress"];
    _hasRing = (!_rect && p != nil);
    _track.hidden = _ring.hidden = !_hasRing;
    if (_hasRing) {
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        _ring.strokeEnd = MIN(MAX(p.doubleValue, 0.02), 1.0);
        [CATransaction commit];
    }

    BOOL hasGlyph = ((NSString *)c[@"glyph"]).length > 0;
    BOOL hasSmall = ((NSString *)c[@"label"]).length > 0;
    BOOL longValue = ((NSString *)c[@"value"]).length > 4;
    _glyph.font = M12Font(15 * k, UIFontWeightSemibold);
    _value.font = M12Font((hasGlyph || hasSmall ? 21 : 26) * k * (longValue ? 0.8 : 1.0), UIFontWeightBold);
    _small.font = M12Font(10 * k, UIFontWeightSemibold);
    _title.font = M12Font(11 * k, UIFontWeightSemibold);
    _l1.font = M12Font(19 * k, UIFontWeightBold);
    _l2.font = M12Font(12 * k, UIFontWeightMedium);
    _title.alpha = 0.75;
    _l2.alpha = 0.85;
    _small.alpha = 0.85;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height, k = _u / 72.0;

    if (_hasRing) {
        CGFloat r = MIN(w, h) / 2.0 - 6.0 * k;
        UIBezierPath *path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(w / 2, h / 2) radius:r
                                                        startAngle:-M_PI_2 endAngle:M_PI * 1.5 clockwise:YES];
        _track.path = path.CGPath;
        _ring.path = path.CGPath;
    }
    _plus.frame = self.bounds;

    if (_rect) {
        CGFloat pad = 12.0 * k;
        _glyph.hidden = _value.hidden = _small.hidden = YES;
        _title.hidden = _l1.hidden = _l2.hidden = NO;
        _title.textAlignment = _l1.textAlignment = _l2.textAlignment = NSTextAlignmentLeft;
        _title.frame = CGRectMake(pad, 8 * k, w - 2 * pad, 14 * k);
        _l1.frame    = CGRectMake(pad, 22 * k, w - 2 * pad, 26 * k);
        _l2.frame    = CGRectMake(pad, 48 * k, w - 2 * pad, 16 * k);
    } else {
        _title.hidden = _l1.hidden = _l2.hidden = YES;
        _glyph.hidden = _value.hidden = _small.hidden = NO;
        CGFloat gh = _glyph.text.length ? 16 * k : 0;
        CGFloat sh = _small.text.length ? 11 * k : 0;
        CGFloat vh = 24 * k;
        CGFloat total = gh + vh + sh;
        CGFloat y = (h - total) / 2.0;
        CGFloat ix = 8 * k;
        _glyph.frame = CGRectMake(ix, y, w - 2 * ix, gh);   y += gh;
        _value.frame = CGRectMake(ix, y, w - 2 * ix, vh);   y += vh;
        _small.frame = CGRectMake(ix, y, w - 2 * ix, sh);
    }
}

@end

#pragma mark - Widget sirasi

static const void *kTypeKey = &kTypeKey;
static const void *kRectKey = &kRectKey;
static const void *kLookKey = &kLookKey;

@implementation M12WidgetBar {
    NSMutableArray<M12WidgetView *> *_views;
    BOOL _dirty;
}

+ (CGFloat)unit {
    CGFloat W = [UIScreen mainScreen].bounds.size.width;
    return MIN(MAX(floor((W - 48.0 - 24.0) / 4.0), 56.0), 74.0);
}

+ (CGFloat)gap { return 8.0; }

+ (CGSize)barSize {
    CGFloat u = [self unit], g = [self gap];
    return CGSizeMake(4 * u + 3 * g, u);
}

// 1 = genis (dikdortgen), 0 = kucuk (daire)
+ (NSArray<NSNumber *> *)pieces {
    NSString *l = M12PrefString(@"widgetLayout", @"r2s");
    if ([l isEqualToString:@"4s"])  return @[@0, @0, @0, @0];
    if ([l isEqualToString:@"2r"])  return @[@1, @1];
    if ([l isEqualToString:@"2sr"]) return @[@0, @0, @1];
    return @[@1, @0, @0];   // r2s
}

+ (NSString *)typeForSlot:(NSInteger)i {   // i: 1...4
    NSArray *defs = @[@"weather", @"battery", @"date", @"none"];
    return M12PrefString([NSString stringWithFormat:@"widgetSlot%ld", (long)i], defs[i - 1]);
}

- (instancetype)init {
    if ((self = [super initWithFrame:CGRectZero])) {
        _views = [NSMutableArray array];
        self.tint = [UIColor whiteColor];
        self.userInteractionEnabled = NO;
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onReload:)
                                                     name:M12ReloadNotification object:nil];
        [self rebuild];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onReload:(NSNotification *)n {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kDomain);
    if (self.window) [self rebuildIfNeeded]; else _dirty = YES;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window && _dirty) { _dirty = NO; [self rebuildIfNeeded]; }
}

- (void)setTint:(UIColor *)tint {
    if (_tint && [_tint isEqual:tint]) return;
    _tint = tint ?: [UIColor whiteColor];
    [self rebuild];
}

- (void)setEditing:(BOOL)editing {
    _editing = editing;
    [self rebuild];
}

- (BOOL)isEmpty {
    if (self.editing) return NO;
    for (M12WidgetView *v in _views) if (v.tag == 1) return NO;
    return YES;
}

// Ayar degistiyse (yerlesim, yuvalar, gorunum) yeniden kur, yoksa sadece yenile
- (void)rebuildIfNeeded {
    NSArray *pieces = [M12WidgetBar pieces];
    BOOL same = (pieces.count == _views.count);
    for (NSUInteger i = 0; same && i < pieces.count; i++) {
        NSString *t = [M12WidgetBar typeForSlot:i + 1];
        M12WidgetView *v = _views[i];
        NSString *cur = objc_getAssociatedObject(v, kTypeKey);
        NSNumber *curR = objc_getAssociatedObject(v, kRectKey);
        if (![cur isEqualToString:t] || [curR boolValue] != [pieces[i] boolValue]) same = NO;
    }
    // gorunum ayarlari (arka plan/saydamlik) degistiyse de yeniden kur
    NSString *look = [NSString stringWithFormat:@"%d|%.2f", M12PrefBool(@"widgetBg", YES), M12PrefDouble(@"widgetAlpha", 0.18)];
    NSString *prev = objc_getAssociatedObject(self, kLookKey);
    if (!prev || ![prev isEqualToString:look]) same = NO;
    if (same) [self refresh]; else [self rebuild];
}

- (void)rebuild {
    for (UIView *v in _views) [v removeFromSuperview];
    [_views removeAllObjects];

    CGFloat u = [M12WidgetBar unit];
    NSArray *pieces = [M12WidgetBar pieces];
    for (NSUInteger i = 0; i < pieces.count; i++) {
        NSString *t = [M12WidgetBar typeForSlot:i + 1];
        BOOL rect = [pieces[i] boolValue];
        M12WidgetView *v = [[M12WidgetView alloc] initWithType:t rect:rect unit:u tint:_tint];
        v.editing = self.editing;
        v.tag = ([t isEqualToString:@"none"] || !t.length) ? 0 : 1;
        objc_setAssociatedObject(v, kTypeKey, t, OBJC_ASSOCIATION_COPY_NONATOMIC);
        objc_setAssociatedObject(v, kRectKey, @(rect), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self addSubview:v];
        [_views addObject:v];
    }
    NSString *look = [NSString stringWithFormat:@"%d|%.2f", M12PrefBool(@"widgetBg", YES), M12PrefDouble(@"widgetAlpha", 0.18)];
    objc_setAssociatedObject(self, kLookKey, look, OBJC_ASSOCIATION_COPY_NONATOMIC);
    self.frame = (CGRect){self.frame.origin, [M12WidgetBar barSize]};
    [self setNeedsLayout];
}

- (void)refresh {
    for (M12WidgetView *v in _views) [v refresh];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat g = [M12WidgetBar gap], x = 0;
    for (M12WidgetView *v in _views) {
        CGRect f = v.frame;
        f.origin = CGPointMake(x, 0);
        v.frame = f;
        x += f.size.width + g;
    }
}

@end

#pragma mark - Kilit ekraninda duzenleme

@implementation M12Editor {
    UIVisualEffectView *_blur;
    UILabel *_head, *_hint;
    UIButton *_done, *_inlineBtn;
    UISegmentedControl *_seg;
    M12WidgetBar *_bar;
    NSMutableArray<UIButton *> *_hits;
    UIScrollView *_list;
    NSArray<NSString *> *_listIDs;
    NSInteger _sel;        // 0 = satir ici, 1...4 = yuva
    UIColor *_tint;
}

+ (BOOL)isShownInWindow:(UIWindow *)window {
    for (UIView *v in window.subviews) if ([v isKindOfClass:self]) return YES;
    return NO;
}

+ (void)presentInWindow:(UIWindow *)window tint:(UIColor *)tint {
    if (!window || [self isShownInWindow:window]) return;
    M12Editor *e = [[M12Editor alloc] initWithFrame:window.bounds tint:tint];
    e.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    e.alpha = 0;
    [window addSubview:e];
    [UIView animateWithDuration:0.25 animations:^{ e.alpha = 1; }];
    UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [g impactOccurred];
}

- (instancetype)initWithFrame:(CGRect)frame tint:(UIColor *)tint {
    if ((self = [super initWithFrame:frame])) {
        _tint = tint ?: [UIColor whiteColor];
        _sel = 1;
        _hits = [NSMutableArray array];

        _blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
        _blur.frame = self.bounds;
        _blur.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_blur];

        _head = [[UILabel alloc] init];
        _head.text = @"Kilit Ekranını Özelleştir";
        _head.textColor = [UIColor whiteColor];
        _head.textAlignment = NSTextAlignmentCenter;
        _head.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        [self addSubview:_head];

        _done = [UIButton buttonWithType:UIButtonTypeSystem];
        [_done setTitle:@"Bitti" forState:UIControlStateNormal];
        _done.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        [_done setTitleColor:[UIColor colorWithRed:1.0 green:0.84 blue:0.04 alpha:1] forState:UIControlStateNormal];
        [_done addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_done];

        _hint = [[UILabel alloc] init];
        _hint.text = @"Düzenlemek için bir yuvaya dokun, sonra aşağıdan widget seç.";
        _hint.textColor = [UIColor colorWithWhite:1 alpha:0.6];
        _hint.textAlignment = NSTextAlignmentCenter;
        _hint.font = [UIFont systemFontOfSize:13];
        _hint.numberOfLines = 2;
        [self addSubview:_hint];

        _inlineBtn = [UIButton buttonWithType:UIButtonTypeCustom];
        _inlineBtn.titleLabel.font = M12Font(20, UIFontWeightSemibold);
        _inlineBtn.layer.cornerRadius = 12;
        _inlineBtn.layer.borderColor = [UIColor whiteColor].CGColor;
        [_inlineBtn addTarget:self action:@selector(selectInline) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_inlineBtn];

        _bar = [[M12WidgetBar alloc] init];
        _bar.tint = _tint;
        _bar.editing = YES;
        [self addSubview:_bar];

        _seg = [[UISegmentedControl alloc] initWithItems:@[@"4 Küçük", @"2 Geniş", @"Geniş+2", @"2+Geniş"]];
        [_seg addTarget:self action:@selector(layoutChanged:) forControlEvents:UIControlEventValueChanged];
        [self addSubview:_seg];

        _list = [[UIScrollView alloc] init];
        _list.alwaysBounceVertical = YES;
        [self addSubview:_list];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(externalReload:)
                                                     name:M12ReloadNotification object:nil];
        [self syncUI];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)externalReload:(NSNotification *)n { [self refreshInlineTitle]; }

- (NSArray<NSString *> *)layoutValues { return @[@"4s", @"2r", @"r2s", @"2sr"]; }

- (void)syncUI {
    NSInteger idx = [[self layoutValues] indexOfObject:M12PrefString(@"widgetLayout", @"r2s")];
    _seg.selectedSegmentIndex = (idx == NSNotFound) ? 2 : idx;
    if (_sel > (NSInteger)[M12WidgetBar pieces].count) _sel = 1;
    [self refreshInlineTitle];
    [self rebuildHits];
    [self rebuildList];
    [self setNeedsLayout];
}

- (void)refreshInlineTitle {
    NSString *inl = M12InlineText();
    NSString *t = inl.length ? [NSString stringWithFormat:@"%@  %@", M12DateString(), inl] : M12DateString();
    [_inlineBtn setTitle:t forState:UIControlStateNormal];
    [_inlineBtn setTitleColor:_tint forState:UIControlStateNormal];
    _inlineBtn.layer.borderWidth = (_sel == 0) ? 2 : 0;
    _inlineBtn.backgroundColor = (_sel == 0) ? [UIColor colorWithWhite:1 alpha:0.10] : [UIColor clearColor];
}

- (void)rebuildHits {
    for (UIButton *b in _hits) [b removeFromSuperview];
    [_hits removeAllObjects];
    NSInteger n = [M12WidgetBar pieces].count;
    for (NSInteger i = 1; i <= n; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.tag = i;
        b.layer.cornerRadius = 20;
        b.layer.borderColor = [UIColor whiteColor].CGColor;
        [b addTarget:self action:@selector(slotTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:b];
        [_hits addObject:b];
    }
    [self updateHitBorders];
}

- (void)updateHitBorders {
    for (UIButton *b in _hits) b.layer.borderWidth = (b.tag == _sel) ? 2 : 0;
    [self refreshInlineTitle];
}

- (void)rebuildList {
    for (UIView *v in _list.subviews) [v removeFromSuperview];
    NSMutableArray *ids = [NSMutableArray array];
    NSMutableArray *titles = [NSMutableArray array];
    [ids addObject:@"none"]; [titles addObject:(_sel == 0 ? @"Yok" : @"Boş")];
    for (NSDictionary *d in M12WidgetCatalog()) {
        if (_sel == 0 && ![d[@"inline"] boolValue]) continue;
        [ids addObject:d[@"id"]]; [titles addObject:d[@"title"]];
    }
    _listIDs = ids;
    NSString *cur = (_sel == 0) ? M12PrefString(@"inlineWidget", @"none") : [M12WidgetBar typeForSlot:_sel];
    CGFloat w = self.bounds.size.width - 40, y = 0, rowH = 46;
    for (NSUInteger i = 0; i < ids.count; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        b.frame = CGRectMake(0, y, w, rowH - 6);
        b.tag = i;
        b.layer.cornerRadius = 12;
        b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.10];
        b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        b.contentEdgeInsets = UIEdgeInsetsMake(0, 16, 0, 16);
        b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
        BOOL on = [ids[i] isEqualToString:cur];
        [b setTitle:[NSString stringWithFormat:@"%@%@", titles[i], on ? @"   ✓" : @""] forState:UIControlStateNormal];
        [b setTitleColor:(on ? [UIColor colorWithRed:1.0 green:0.84 blue:0.04 alpha:1] : [UIColor whiteColor]) forState:UIControlStateNormal];
        [b addTarget:self action:@selector(rowTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_list addSubview:b];
        y += rowH;
    }
    _list.contentSize = CGSizeMake(w, y);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat top = MAX(self.safeAreaInsets.top, 20) + 8;
    _head.frame = CGRectMake(60, top, W - 120, 28);
    _done.frame = CGRectMake(W - 80, top - 2, 70, 32);
    _hint.frame = CGRectMake(24, top + 32, W - 48, 36);
    _inlineBtn.frame = CGRectMake(20, top + 80, W - 40, 44);

    CGSize bs = [M12WidgetBar barSize];
    CGFloat by = top + 140;
    _bar.frame = CGRectMake((W - bs.width) / 2, by, bs.width, bs.height);
    [_bar layoutIfNeeded];
    NSUInteger k = 0;
    for (UIView *sv in _bar.subviews) {
        if (![sv isKindOfClass:[M12WidgetView class]]) continue;
        if (k < _hits.count) {
            CGRect f = sv.frame;
            f.origin.x += _bar.frame.origin.x;
            f.origin.y += _bar.frame.origin.y;
            _hits[k].frame = f;
            _hits[k].layer.cornerRadius = sv.layer.cornerRadius;
        }
        k++;
    }
    _seg.frame = CGRectMake(20, by + bs.height + 20, W - 40, 32);
    CGFloat ly = CGRectGetMaxY(_seg.frame) + 18;
    CGFloat bottomPad = MAX(self.safeAreaInsets.bottom, 12) + 8;
    _list.frame = CGRectMake(20, ly, W - 40, MAX(H - ly - bottomPad, 80));
}

#pragma mark Eylemler

- (void)tick {
    UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [g impactOccurred];
}

- (void)slotTapped:(UIButton *)b {
    [self tick];
    _sel = b.tag;
    [self updateHitBorders];
    [self rebuildList];
}

- (void)selectInline {
    [self tick];
    _sel = 0;
    [self updateHitBorders];
    [self rebuildList];
}

- (void)layoutChanged:(UISegmentedControl *)s {
    [self tick];
    M12PrefSet(@"widgetLayout", [self layoutValues][s.selectedSegmentIndex]);
    [_bar rebuild];
    if (_sel > (NSInteger)[M12WidgetBar pieces].count) _sel = 1;
    [self rebuildHits];
    [self rebuildList];
    [self setNeedsLayout];
}

- (void)rowTapped:(UIButton *)b {
    [self tick];
    NSString *type = _listIDs[b.tag];
    if (_sel == 0) M12PrefSet(@"inlineWidget", type);
    else M12PrefSet([NSString stringWithFormat:@"widgetSlot%ld", (long)_sel], type);
    [_bar rebuild];
    [self rebuildList];
    [self refreshInlineTitle];
    [self setNeedsLayout];
}

- (void)close {
    [UIView animateWithDuration:0.2 animations:^{ self.alpha = 0; } completion:^(BOOL f) {
        [self removeFromSuperview];
    }];
}

@end

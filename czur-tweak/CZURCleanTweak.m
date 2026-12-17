#import <Cocoa/Cocoa.h>
#import <objc/message.h>
#import <objc/runtime.h>

static char kAutoAdvancedKey;

static NSArray<NSString *> *UnwantedSelectors(void) {
    static NSArray<NSString *> *selectors;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        selectors = @[
            @"gotovideobooth:",
            @"showvideofile:",
            @"showfeedbackaction:",
            @"suggestaction:",
            @"showuserinfo:",
            @"showloginview",
            @"showloginhint",
            @"loginaction:",
            @"gotoshowvideo:",
            @"showvideolistviewcontroller",
            @"showvideoviewcontroller",
            @"showregisterview",
            @"showpersonview",
            @"showresetview",
            @"renewalaction:",
            @"upgradeaction:",
            @"showpurchasechannelsviewcontroller",
            @"showserialnumberviewcontroller"
        ];
    });
    return selectors;
}

static NSArray<NSString *> *UnwantedTextFragments(void) {
    static NSArray<NSString *> *fragments;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fragments = @[
            @"视频展台",
            @"visual presenter",
            @"video booth",
            @"videobooth",
            @"gotovideobooth",
            @"未登录",
            @"登录账号",
            @"登录/注册",
            @"登录",
            @"not logged in",
            @"login",
            @"log in",
            @"sign in",
            @"sign up",
            @"产品建议",
            @"suggestion & feedback",
            @"suggestions & feedback",
            @"suggestion",
            @"feedback",
            @"video",
            @"视频",
            @"购买",
            @"续费",
            @"免费",
            @"剩余次数",
            @"试用",
            @"到期",
            @"升级",
            @"商店",
            @"序列号",
            @"授权",
            @"领取",
            @"评价",
            @"评分",
            @"订阅",
            @"purchase",
            @"renew",
            @"buy",
            @"free trial",
            @"free to use",
            @"remaining times",
            @"expire",
            @"expired",
            @"upgrade",
            @"serial no",
            @"serial number",
            @"license",
            @"subscription",
            @"amazon",
            @"ebay",
            @"aliexpress",
            @"indiegogo",
            @"czur online store",
            @"offline orders",
            @"online orders",
            @"where you bought",
            @"review",
            @"rate us"
        ];
    });
    return fragments;
}

static BOOL StringIsUnwanted(NSString *string) {
    if (string.length == 0) return NO;
    NSString *lower = string.lowercaseString;
    for (NSString *fragment in UnwantedTextFragments()) {
        if ([lower containsString:fragment]) {
            return YES;
        }
    }
    return NO;
}

static BOOL SelectorIsUnwanted(SEL selector) {
    if (!selector) return NO;
    return [UnwantedSelectors() containsObject:NSStringFromSelector(selector).lowercaseString];
}

static BOOL ViewIsUnwanted(NSView *view) {
    if ([view isKindOfClass:[NSControl class]]) {
        if (SelectorIsUnwanted([(NSControl *)view action])) {
            return YES;
        }
    }

    NSMutableArray<NSString *> *candidates = [NSMutableArray array];
    if ([view respondsToSelector:@selector(toolTip)]) {
        NSString *tip = [(id)view toolTip];
        if (tip) [candidates addObject:tip];
    }
    if ([view isKindOfClass:[NSButton class]]) {
        NSButton *button = (NSButton *)view;
        if (button.title) [candidates addObject:button.title];
        if (button.attributedTitle.string) [candidates addObject:button.attributedTitle.string];
        NSString *alternate = button.alternateTitle;
        if (alternate) [candidates addObject:alternate];
    }
    if ([view isKindOfClass:[NSTextField class]]) {
        NSTextField *field = (NSTextField *)view;
        if (field.stringValue) [candidates addObject:field.stringValue];
    }
    if ([view respondsToSelector:@selector(identifier)]) {
        id identifier = [(id)view identifier];
        if ([identifier isKindOfClass:[NSString class]]) {
            [candidates addObject:identifier];
        }
    }
    if ([view isKindOfClass:[NSSegmentedControl class]]) {
        NSSegmentedControl *segmented = (NSSegmentedControl *)view;
        for (NSInteger index = 0; index < segmented.segmentCount; index++) {
            NSString *label = [segmented labelForSegment:index];
            if (label) [candidates addObject:label];
        }
    }

    for (NSString *candidate in candidates) {
        if (StringIsUnwanted(candidate)) {
            return YES;
        }
    }
    return NO;
}

static BOOL SubtreeIsUnwanted(NSView *view) {
    if (ViewIsUnwanted(view)) return YES;
    for (NSView *subview in view.subviews) {
        if (SubtreeIsUnwanted(subview)) return YES;
    }
    return NO;
}

static void CleanupView(NSView *view) {
    if (!view) return;
    for (NSView *subview in [view.subviews copy]) {
        NSString *className = NSStringFromClass([subview class]);
        BOOL isCellOrRow = [className containsString:@"TableCellView"] || [className containsString:@"TableRowView"] || [className containsString:@"SettingCell"];
        if (isCellOrRow && SubtreeIsUnwanted(subview)) {
            [subview setHidden:YES];
            continue;
        }
        if (ViewIsUnwanted(subview)) {
            [subview setHidden:YES];
            continue;
        }
        CleanupView(subview);
    }
}

static void CleanupMenu(NSMenu *menu) {
    if (!menu) return;
    for (NSMenuItem *item in [menu.itemArray copy]) {
        if (SelectorIsUnwanted(item.action) || StringIsUnwanted(item.title)) {
            [menu removeItem:item];
            continue;
        }
        if (item.submenu) {
            CleanupMenu(item.submenu);
        }
    }
}

static void HideKey(id object, NSString *key) {
    @try {
        id value = [object valueForKey:key];
        if ([value isKindOfClass:[NSView class]]) {
            [(NSView *)value setHidden:YES];
        }
    } @catch (NSException *exception) {
    }
}

static void HideKeys(id object, NSArray<NSString *> *keys) {
    for (NSString *key in keys) {
        HideKey(object, key);
    }
}

static void RunCleanup(void) {
    for (NSWindow *window in [NSApp windows]) {
        CleanupView(window.contentView);
    }
    if (NSApp.mainMenu) {
        CleanupMenu(NSApp.mainMenu);
    }
}

static void ScheduleCleanup(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        RunCleanup();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            RunCleanup();
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            RunCleanup();
        });
    });
}

static void HookAfter(NSString *className, SEL selector, void (^hook)(id)) {
    Class cls = NSClassFromString(className);
    if (!cls) return;
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) return;
    IMP original = method_getImplementation(method);
    const char *types = method_getTypeEncoding(method);
    IMP replacement = imp_implementationWithBlock(^(id self) {
        ((void (*)(id, SEL))original)(self, selector);
        if (hook) hook(self);
    });
    class_replaceMethod(cls, selector, replacement, types);
}

static void Noop0(id self, SEL _cmd) {}
static void Noop1(id self, SEL _cmd, id arg) {}

static void ReplaceWithNoop(NSString *className, NSString *selectorName) {
    Class cls = NSClassFromString(className);
    if (!cls) return;
    SEL selector = NSSelectorFromString(selectorName);
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) return;
    BOOL hasArgument = [selectorName containsString:@":"];
    class_replaceMethod(cls, selector, hasArgument ? (IMP)Noop1 : (IMP)Noop0, hasArgument ? "v@:@" : "v@:");
}

static void RedirectMethod(NSString *className, NSString *selectorName, NSString *targetSelectorName) {
    Class cls = NSClassFromString(className);
    if (!cls) return;
    SEL selector = NSSelectorFromString(selectorName);
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) return;
    SEL target = NSSelectorFromString(targetSelectorName);
    IMP replacement = imp_implementationWithBlock(^(id self) {
        if ([self respondsToSelector:target]) {
            ((void (*)(id, SEL))objc_msgSend)(self, target);
        }
    });
    class_replaceMethod(cls, selector, replacement, method_getTypeEncoding(method));
}

static void SwizzleSelector(Class cls, SEL original, SEL replacement) {
    Method originalMethod = class_getInstanceMethod(cls, original);
    Method replacementMethod = class_getInstanceMethod(cls, replacement);
    if (originalMethod && replacementMethod) {
        method_exchangeImplementations(originalMethod, replacementMethod);
    }
}

static void InstallWindowHooks(void) {
    Class windowClass = [NSWindow class];

    Method makeKeyMethod = class_getInstanceMethod(windowClass, @selector(makeKeyAndOrderFront:));
    if (makeKeyMethod) {
        IMP originalMakeKey = method_getImplementation(makeKeyMethod);
        SEL swizzled = NSSelectorFromString(@"cz_clean_makeKeyAndOrderFront:");
        class_addMethod(windowClass, swizzled, imp_implementationWithBlock(^(NSWindow *self, id sender) {
            ((void (*)(id, SEL, id))originalMakeKey)(self, @selector(makeKeyAndOrderFront:), sender);
            ScheduleCleanup();
        }), method_getTypeEncoding(makeKeyMethod));
        method_exchangeImplementations(makeKeyMethod, class_getInstanceMethod(windowClass, swizzled));
    }

    Method orderFrontMethod = class_getInstanceMethod(windowClass, @selector(orderFront:));
    if (orderFrontMethod) {
        IMP originalOrderFront = method_getImplementation(orderFrontMethod);
        SEL swizzled = NSSelectorFromString(@"cz_clean_orderFront:");
        class_addMethod(windowClass, swizzled, imp_implementationWithBlock(^(NSWindow *self, id sender) {
            ((void (*)(id, SEL, id))originalOrderFront)(self, @selector(orderFront:), sender);
            ScheduleCleanup();
        }), method_getTypeEncoding(orderFrontMethod));
        method_exchangeImplementations(orderFrontMethod, class_getInstanceMethod(windowClass, swizzled));
    }
}

static void InstallControllerHooks(void) {
    NSArray<NSString *> *fileListKeys = @[
        @"videoButton", @"videoStackView", @"videoFileButton", @"videoSlider", @"videoTime",
        @"feedbackBtn", @"userNameButton", @"userHeadButton", @"usertipsView",
        @"trialTextField", @"trialImageView"
    ];

    HookAfter(@"CZWelcomeViewController", @selector(viewDidLoad), ^(id self) {
        HideKey(self, @"videoButton");
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZWelcomeViewController", @selector(viewDidAppear), ^(id self) {
        HideKey(self, @"videoButton");
        CleanupView([(NSViewController *)self view]);
        NSWindow *window = [(NSViewController *)self view].window;
        window.alphaValue = 0.0;
        if (objc_getAssociatedObject(self, &kAutoAdvancedKey)) return;
        objc_setAssociatedObject(self, &kAutoAdvancedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        __weak id weakSelf = self;
        __weak NSWindow *weakWindow = window;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            id strongSelf = weakSelf;
            SEL goToScanner = NSSelectorFromString(@"goToScanner:");
            if (strongSelf && [strongSelf respondsToSelector:goToScanner]) {
                ((void (*)(id, SEL, id))objc_msgSend)(strongSelf, goToScanner, nil);
            }
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                weakWindow.alphaValue = 1.0;
            });
        });
    });

    HookAfter(@"CZFileListViewController", @selector(viewDidLoad), ^(id self) {
        HideKeys(self, fileListKeys);
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZFileListViewController", @selector(viewWillAppear), ^(id self) {
        HideKeys(self, fileListKeys);
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZFileListViewController", @selector(viewDidAppear), ^(id self) {
        HideKeys(self, fileListKeys);
        CleanupView([(NSViewController *)self view]);
    });

    HookAfter(@"CZImageEditorPanel", @selector(viewDidLoad), ^(id self) {
        HideKeys(self, @[@"loginRegisterView", @"loginBtn"]);
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZImageEditorPanel", @selector(viewDidAppear), ^(id self) {
        HideKeys(self, @[@"loginRegisterView", @"loginBtn"]);
        CleanupView([(NSViewController *)self view]);
    });

    HookAfter(@"CZVideoListViewController", @selector(viewDidLoad), ^(id self) {
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZVideoListViewController", @selector(viewDidAppear), ^(id self) {
        CleanupView([(NSViewController *)self view]);
    });

    HookAfter(@"CZSoftwareViewController", @selector(viewDidLoad), ^(id self) {
        HideKeys(self, @[@"partOne", @"partTwo", @"partThree", @"partFour", @"partFive", @"changeButton", @"updateButton", @"buildButton", @"license"]);
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZSoftwareViewController", @selector(viewDidAppear), ^(id self) {
        HideKeys(self, @[@"partOne", @"partTwo", @"partThree", @"partFour", @"partFive", @"changeButton", @"updateButton", @"buildButton", @"license"]);
        CleanupView([(NSViewController *)self view]);
    });

    HookAfter(@"CZSettingViewController", @selector(viewDidLoad), ^(id self) {
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZSettingViewController", @selector(viewDidAppear), ^(id self) {
        CleanupView([(NSViewController *)self view]);
    });
    HookAfter(@"CZSettingViewController", @selector(viewWillAppear), ^(id self) {
        CleanupView([(NSViewController *)self view]);
    });

    HookAfter(@"CZFormulaRecognitionView", @selector(viewDidMoveToWindow), ^(id self) {
        HideKey(self, @"renewal");
        CleanupView((NSView *)self);
    });

    // Disable the removed actions even if triggered from a menu or keyboard shortcut.
    ReplaceWithNoop(@"CZWelcomeViewController", @"goToVideoBooth:");
    ReplaceWithNoop(@"CZBaseViewController", @"goToVideoBooth:");
    ReplaceWithNoop(@"CZFileListViewController", @"showFeedbackAction:");
    ReplaceWithNoop(@"CZFileListViewController", @"suggestAction:");
    ReplaceWithNoop(@"CZFileListViewController", @"showUserInfo:");
    ReplaceWithNoop(@"CZFileListViewController", @"showLoginView");
    ReplaceWithNoop(@"CZFileListViewController", @"showLoginHint");
    ReplaceWithNoop(@"CZFileListViewController", @"showRegisterView");
    ReplaceWithNoop(@"CZFileListViewController", @"showPersonView");
    ReplaceWithNoop(@"CZFileListViewController", @"showResetView");
    ReplaceWithNoop(@"CZVideoListViewController", @"suggestAction:");
    ReplaceWithNoop(@"CZVideoListViewController", @"gotoShowVideo:");
    ReplaceWithNoop(@"CZVideoListViewController", @"showVideoFile:");
    ReplaceWithNoop(@"CZLoginHintController", @"loginAction:");
    ReplaceWithNoop(@"CZLoginRegisterView", @"loginAction:");
    ReplaceWithNoop(@"CZMainWindowController", @"showVideoListViewController");
    ReplaceWithNoop(@"CZLauncherViewController", @"showVideoListViewController");
    ReplaceWithNoop(@"CZFormulaRecognitionView", @"renewalAction:");
    ReplaceWithNoop(@"CZVersionAlertController", @"upgradeAction:");
    ReplaceWithNoop(@"CZSoftwareViewController", @"changeAction:");
    ReplaceWithNoop(@"CZSoftwareViewController", @"updateAction:");
    ReplaceWithNoop(@"CZSoftwareViewController", @"resetUserDefaults");
    ReplaceWithNoop(@"CZSerialNumberViewController", @"next:");

    RedirectMethod(@"CZMainWindowController", @"showPurchaseChannelsViewController", @"showWelcomeViewController");
    RedirectMethod(@"CZMainWindowController", @"showSerialNumberViewController", @"showWelcomeViewController");
    RedirectMethod(@"CZMainWindowController", @"showWelcomeViewController", @"showFileListViewController");
}

__attribute__((constructor))
static void CZURCleanTweakInit(void) {
    InstallWindowHooks();
    InstallControllerHooks();
    [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowDidBecomeKeyNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
        ScheduleCleanup();
    }];
    [[NSNotificationCenter defaultCenter] addObserverForName:NSApplicationDidFinishLaunchingNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *note) {
        ScheduleCleanup();
    }];
    dispatch_async(dispatch_get_main_queue(), ^{
        RunCleanup();
    });
}

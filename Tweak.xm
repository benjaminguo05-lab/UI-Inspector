#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <math.h>

static const void *kUIIStartPointKey = &kUIIStartPointKey;
static const void *kUIIStartTimeKey = &kUIIStartTimeKey;
static const void *kUIIMultiTouchKey = &kUIIMultiTouchKey;
static const void *kUIIOverlayControllerKey = &kUIIOverlayControllerKey;

static BOOL gUIIInspectionEnabled = YES;
static CFTimeInterval gUIISuppressInspectionUntil = 0;

static CGFloat UIIClamp(CGFloat value, CGFloat minimum, CGFloat maximum) {
    if (maximum < minimum) {
        return minimum;
    }
    return MIN(MAX(value, minimum), maximum);
}

static NSString *UIICompactString(NSString *value, NSUInteger maximumLength) {
    if (![value isKindOfClass:[NSString class]] || value.length == 0) {
        return nil;
    }

    NSString *compact = [value stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    compact = [compact stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    while ([compact containsString:@"  "]) {
        compact = [compact stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    }
    compact = [compact stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if (compact.length > maximumLength) {
        compact = [[compact substringToIndex:maximumLength] stringByAppendingString:@"…"];
    }
    return compact.length > 0 ? compact : nil;
}

static NSString *UIIExplicitTextForView(UIView *view) {
    NSString *text = nil;

    if ([view isKindOfClass:[UIButton class]]) {
        text = ((UIButton *)view).currentTitle;
    } else if ([view isKindOfClass:[UILabel class]]) {
        text = ((UILabel *)view).text;
    } else if ([view isKindOfClass:[UITextField class]]) {
        UITextField *field = (UITextField *)view;
        text = field.isSecureTextEntry ? @"〈安全文本已隐藏〉" : field.text;
    } else if ([view isKindOfClass:[UITextView class]]) {
        text = ((UITextView *)view).text;
    } else if ([view isKindOfClass:[UISearchBar class]]) {
        text = ((UISearchBar *)view).text;
    } else if ([view isKindOfClass:[UISegmentedControl class]]) {
        UISegmentedControl *control = (UISegmentedControl *)view;
        NSInteger index = control.selectedSegmentIndex;
        if (index != UISegmentedControlNoSegment && index < (NSInteger)control.numberOfSegments) {
            text = [control titleForSegmentAtIndex:index];
        }
    }

    return UIICompactString(text, 90);
}

static BOOL UIIViewHasUsefulMetadata(UIView *view) {
    if (view.isAccessibilityElement || view.accessibilityIdentifier.length > 0 || view.accessibilityLabel.length > 0) {
        return YES;
    }
    if (UIIExplicitTextForView(view).length > 0) {
        return YES;
    }
    return [view isKindOfClass:[UIControl class]] ||
           [view isKindOfClass:[UITableViewCell class]] ||
           [view isKindOfClass:[UICollectionViewCell class]];
}

static UIView *UIISemanticViewForHitView(UIView *hitView) {
    UIView *candidate = hitView;
    for (NSUInteger depth = 0; candidate != nil && depth < 12; depth++, candidate = candidate.superview) {
        if (UIIViewHasUsefulMetadata(candidate)) {
            return candidate;
        }
    }
    return hitView;
}

static NSString *UIIPublicTypeForView(UIView *view) {
    if ([view isKindOfClass:[UIWindow class]]) return @"UIWindow";
    if ([view isKindOfClass:[UISwitch class]]) return @"UISwitch";
    if ([view isKindOfClass:[UISlider class]]) return @"UISlider";
    if ([view isKindOfClass:[UIStepper class]]) return @"UIStepper";
    if ([view isKindOfClass:[UISegmentedControl class]]) return @"UISegmentedControl";
    if ([view isKindOfClass:[UIButton class]]) return @"UIButton";
    if ([view isKindOfClass:[UITextField class]]) return @"UITextField";
    if ([view isKindOfClass:[UITextView class]]) return @"UITextView";
    if ([view isKindOfClass:[UISearchBar class]]) return @"UISearchBar";
    if ([view isKindOfClass:[UILabel class]]) return @"UILabel";
    if ([view isKindOfClass:[UIImageView class]]) return @"UIImageView";
    if ([view isKindOfClass:[UITableViewCell class]]) return @"UITableViewCell";
    if ([view isKindOfClass:[UICollectionViewCell class]]) return @"UICollectionViewCell";
    if ([view isKindOfClass:[UITableView class]]) return @"UITableView";
    if ([view isKindOfClass:[UICollectionView class]]) return @"UICollectionView";
    if ([view isKindOfClass:[UIStackView class]]) return @"UIStackView";
    if ([view isKindOfClass:[UIVisualEffectView class]]) return @"UIVisualEffectView";
    if ([view isKindOfClass:[UIScrollView class]]) return @"UIScrollView";
    if ([view isKindOfClass:[UIControl class]]) return @"UIControl";
    return @"UIView";
}

static UIViewController *UIViewControllerForView(UIView *view) {
    UIResponder *responder = view;
    for (NSUInteger depth = 0; responder != nil && depth < 40; depth++) {
        if ([responder isKindOfClass:[UIViewController class]]) {
            return (UIViewController *)responder;
        }
        responder = responder.nextResponder;
    }
    return nil;
}

static NSString *UIIHierarchyForView(UIView *view) {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    UIView *current = view;
    for (NSUInteger depth = 0; current != nil && depth < 6; depth++, current = current.superview) {
        NSString *name = UIICompactString(NSStringFromClass(current.class), 46);
        if (name.length > 0) {
            [parts addObject:name];
        }
    }
    return [parts componentsJoinedByString:@" ← "];
}

static NSString *UIIDetailsForView(UIView *hitView, UIWindow *window) {
    UIView *semanticView = UIISemanticViewForHitView(hitView);
    NSString *runtimeName = UIICompactString(NSStringFromClass(hitView.class), 110) ?: @"UIView";
    NSString *publicType = UIIPublicTypeForView(hitView);
    NSMutableArray<NSString *> *lines = [NSMutableArray arrayWithObject:
                                         [NSString stringWithFormat:@"UI 名称：%@", runtimeName]];

    if (![runtimeName isEqualToString:publicType]) {
        [lines addObject:[NSString stringWithFormat:@"公开类型：%@", publicType]];
    }

    if (semanticView != hitView) {
        NSString *semanticName = UIICompactString(NSStringFromClass(semanticView.class), 80) ?: @"UIView";
        [lines addObject:[NSString stringWithFormat:@"语义元素：%@", semanticName]];
    }

    NSString *identifier = UIICompactString(semanticView.accessibilityIdentifier, 90);
    if (identifier.length > 0) {
        [lines addObject:[NSString stringWithFormat:@"标识：%@", identifier]];
    }

    NSString *label = UIICompactString(semanticView.accessibilityLabel, 90);
    if (label.length > 0) {
        [lines addObject:[NSString stringWithFormat:@"名称：%@", label]];
    }

    NSString *text = UIIExplicitTextForView(semanticView);
    if (text.length > 0 && ![text isEqualToString:label]) {
        [lines addObject:[NSString stringWithFormat:@"文本：%@", text]];
    }

    UIViewController *controller = UIViewControllerForView(semanticView);
    if (controller != nil) {
        NSString *controllerName = UIICompactString(NSStringFromClass(controller.class), 80);
        [lines addObject:[NSString stringWithFormat:@"控制器：%@", controllerName]];
    }

    CGRect rect = [hitView convertRect:hitView.bounds toView:window];
    [lines addObject:[NSString stringWithFormat:@"位置：x %.0f  y %.0f  w %.0f  h %.0f",
                      CGRectGetMinX(rect), CGRectGetMinY(rect), CGRectGetWidth(rect), CGRectGetHeight(rect)]];

    NSString *hierarchy = UIIHierarchyForView(hitView);
    if (hierarchy.length > 0) {
        [lines addObject:[NSString stringWithFormat:@"层级：%@", hierarchy]];
    }

    return [lines componentsJoinedByString:@"\n"];
}

@interface UIIOverlayController : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIWindow *window;
@property (nonatomic, strong) UIView *highlightView;
@property (nonatomic, strong) UIView *infoPanel;
@property (nonatomic, strong) UILabel *infoLabel;
@property (nonatomic, strong) UITapGestureRecognizer *toggleGesture;
@property (nonatomic, assign) NSUInteger displayGeneration;
- (instancetype)initWithWindow:(UIWindow *)window;
- (void)showView:(UIView *)view atPoint:(CGPoint)point;
- (void)showStatus:(NSString *)status atPoint:(CGPoint)point;
@end

@implementation UIIOverlayController

- (instancetype)initWithWindow:(UIWindow *)window {
    self = [super init];
    if (self) {
        _window = window;

        _highlightView = [[UIView alloc] initWithFrame:CGRectZero];
        _highlightView.userInteractionEnabled = NO;
        _highlightView.hidden = YES;
        _highlightView.backgroundColor = [UIColor colorWithRed:0.10 green:0.83 blue:1.00 alpha:0.12];
        _highlightView.layer.borderColor = [UIColor colorWithRed:0.10 green:0.83 blue:1.00 alpha:1.00].CGColor;
        _highlightView.layer.borderWidth = 2.0;
        _highlightView.layer.cornerRadius = 5.0;
        _highlightView.layer.shadowColor = UIColor.blackColor.CGColor;
        _highlightView.layer.shadowOpacity = 0.35;
        _highlightView.layer.shadowRadius = 3.0;
        _highlightView.layer.shadowOffset = CGSizeZero;
        _highlightView.layer.zPosition = CGFLOAT_MAX - 2.0;

        _infoPanel = [[UIView alloc] initWithFrame:CGRectZero];
        _infoPanel.userInteractionEnabled = NO;
        _infoPanel.hidden = YES;
        _infoPanel.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.94];
        _infoPanel.layer.cornerRadius = 11.0;
        _infoPanel.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
        _infoPanel.layer.borderWidth = 0.5;
        _infoPanel.layer.shadowColor = UIColor.blackColor.CGColor;
        _infoPanel.layer.shadowOpacity = 0.35;
        _infoPanel.layer.shadowRadius = 8.0;
        _infoPanel.layer.shadowOffset = CGSizeMake(0, 3);
        _infoPanel.layer.zPosition = CGFLOAT_MAX - 1.0;

        _infoLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _infoLabel.userInteractionEnabled = NO;
        _infoLabel.numberOfLines = 0;
        _infoLabel.textColor = UIColor.whiteColor;
        _infoLabel.font = [UIFont monospacedSystemFontOfSize:11.5 weight:UIFontWeightRegular];
        _infoLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [_infoPanel addSubview:_infoLabel];

        [window addSubview:_highlightView];
        [window addSubview:_infoPanel];

        _toggleGesture = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleToggleGesture:)];
        _toggleGesture.numberOfTouchesRequired = 3;
        _toggleGesture.numberOfTapsRequired = 1;
        _toggleGesture.cancelsTouchesInView = NO;
        _toggleGesture.delaysTouchesBegan = NO;
        _toggleGesture.delaysTouchesEnded = NO;
        _toggleGesture.delegate = self;
        [window addGestureRecognizer:_toggleGesture];
    }
    return self;
}

- (void)ensureOverlayIsAttached {
    UIWindow *window = self.window;
    if (window == nil) {
        return;
    }
    if (self.highlightView.superview != window) {
        [window addSubview:self.highlightView];
    }
    if (self.infoPanel.superview != window) {
        [window addSubview:self.infoPanel];
    }
    [window bringSubviewToFront:self.highlightView];
    [window bringSubviewToFront:self.infoPanel];
}

- (CGRect)allowedPanelRect {
    UIWindow *window = self.window;
    if (window == nil) {
        return CGRectZero;
    }
    UIEdgeInsets safe = window.safeAreaInsets;
    safe.top = MAX(safe.top, 8.0);
    safe.left = MAX(safe.left, 8.0);
    safe.bottom = MAX(safe.bottom, 8.0);
    safe.right = MAX(safe.right, 8.0);
    return UIEdgeInsetsInsetRect(window.bounds, safe);
}

- (void)presentText:(NSString *)text
      highlightRect:(CGRect)highlightRect
     showsHighlight:(BOOL)showsHighlight
            atPoint:(CGPoint)point {
    UIWindow *window = self.window;
    if (window == nil || text.length == 0) {
        return;
    }

    [self ensureOverlayIsAttached];
    CGRect allowed = [self allowedPanelRect];
    if (CGRectIsEmpty(allowed)) {
        allowed = CGRectInset(window.bounds, 8.0, 8.0);
    }

    self.infoLabel.text = text;
    CGFloat maximumWidth = MIN(380.0, MAX(120.0, CGRectGetWidth(allowed)));
    CGSize fitted = [self.infoLabel sizeThatFits:CGSizeMake(maximumWidth - 20.0, 300.0)];
    CGFloat preferredMinimumWidth = MIN(220.0, maximumWidth);
    CGFloat panelWidth = MIN(maximumWidth, MAX(preferredMinimumWidth, ceil(fitted.width) + 20.0));
    CGFloat maximumHeight = MAX(60.0, MIN(270.0, CGRectGetHeight(allowed)));
    CGFloat panelHeight = MIN(maximumHeight, MAX(44.0, ceil(fitted.height) + 16.0));

    CGRect anchor = highlightRect;
    if (CGRectIsEmpty(anchor) || CGRectIsNull(anchor) || CGRectIsInfinite(anchor)) {
        anchor = CGRectMake(point.x - 1.0, point.y - 1.0, 2.0, 2.0);
    }

    CGFloat panelX = UIIClamp(CGRectGetMidX(anchor) - panelWidth / 2.0,
                              CGRectGetMinX(allowed), CGRectGetMaxX(allowed) - panelWidth);
    CGFloat panelY = CGRectGetMinY(anchor) - panelHeight - 8.0;
    if (panelY < CGRectGetMinY(allowed)) {
        panelY = CGRectGetMaxY(anchor) + 8.0;
    }
    if (panelY + panelHeight > CGRectGetMaxY(allowed)) {
        panelY = UIIClamp(point.y - panelHeight / 2.0,
                          CGRectGetMinY(allowed), CGRectGetMaxY(allowed) - panelHeight);
    }

    self.infoPanel.frame = CGRectMake(panelX, panelY, panelWidth, panelHeight);
    self.infoLabel.frame = CGRectInset(self.infoPanel.bounds, 10.0, 8.0);
    self.infoPanel.hidden = NO;

    if (showsHighlight) {
        CGRect visibleRect = CGRectIntersection(highlightRect, window.bounds);
        if (CGRectIsEmpty(visibleRect) || CGRectIsNull(visibleRect)) {
            visibleRect = CGRectMake(point.x - 6.0, point.y - 6.0, 12.0, 12.0);
        }
        self.highlightView.frame = CGRectInset(visibleRect, -1.0, -1.0);
        self.highlightView.hidden = NO;
    } else {
        self.highlightView.hidden = YES;
    }

    self.infoPanel.alpha = 0.0;
    self.highlightView.alpha = 0.0;
    [UIView animateWithDuration:0.12 animations:^{
        self.infoPanel.alpha = 1.0;
        self.highlightView.alpha = 1.0;
    }];

    NSUInteger generation = ++self.displayGeneration;
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (strongSelf == nil || strongSelf.displayGeneration != generation) {
            return;
        }
        [UIView animateWithDuration:0.20 animations:^{
            strongSelf.infoPanel.alpha = 0.0;
            strongSelf.highlightView.alpha = 0.0;
        } completion:^(__unused BOOL finished) {
            if (strongSelf.displayGeneration == generation) {
                strongSelf.infoPanel.hidden = YES;
                strongSelf.highlightView.hidden = YES;
            }
        }];
    });
}

- (void)showView:(UIView *)view atPoint:(CGPoint)point {
    UIWindow *window = self.window;
    if (view == nil || window == nil) {
        return;
    }
    CGRect rect = [view convertRect:view.bounds toView:window];
    NSString *details = UIIDetailsForView(view, window);
    [self presentText:details highlightRect:rect showsHighlight:YES atPoint:point];
}

- (void)showStatus:(NSString *)status atPoint:(CGPoint)point {
    [self presentText:status
        highlightRect:CGRectMake(point.x - 1.0, point.y - 1.0, 2.0, 2.0)
       showsHighlight:NO
              atPoint:point];
}

- (void)handleToggleGesture:(UITapGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateRecognized) {
        return;
    }

    gUIIInspectionEnabled = !gUIIInspectionEnabled;
    gUIISuppressInspectionUntil = CACurrentMediaTime() + 0.30;
    CGPoint point = [gesture locationInView:self.window];
    NSString *status = gUIIInspectionEnabled
        ? @"UI Inspector 已开启\n轻触任意 UI 查看名称"
        : @"UI Inspector 已暂停\n三指轻点可重新开启";
    [self showStatus:status atPoint:point];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
        shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

@end

static UIIOverlayController *UIIOverlayControllerForWindow(UIWindow *window) {
    if (window == nil) {
        return nil;
    }

    UIIOverlayController *controller = objc_getAssociatedObject(window, kUIIOverlayControllerKey);
    if (controller == nil) {
        controller = [[UIIOverlayController alloc] initWithWindow:window];
        objc_setAssociatedObject(window, kUIIOverlayControllerKey, controller, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return controller;
}

static void UIIRecordTouchBeginning(UITouch *touch) {
    UIWindow *window = touch.window ?: touch.view.window;
    if (window == nil) {
        return;
    }

    CGPoint point = [touch locationInView:window];
    objc_setAssociatedObject(touch, kUIIStartPointKey, [NSValue valueWithCGPoint:point], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(touch, kUIIStartTimeKey, @(touch.timestamp), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIIOverlayControllerForWindow(window);
}

static void UIIInspectFinishedTouch(UITouch *touch, UIEvent *event) {
    NSValue *startValue = objc_getAssociatedObject(touch, kUIIStartPointKey);
    NSNumber *startTime = objc_getAssociatedObject(touch, kUIIStartTimeKey);
    objc_setAssociatedObject(touch, kUIIStartPointKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(touch, kUIIStartTimeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    if (!gUIIInspectionEnabled || CACurrentMediaTime() < gUIISuppressInspectionUntil ||
        startValue == nil || startTime == nil) {
        return;
    }

    UIWindow *window = touch.window ?: touch.view.window;
    if (window == nil) {
        return;
    }

    CGPoint startPoint = startValue.CGPointValue;
    CGPoint endPoint = [touch locationInView:window];
    CGFloat distance = hypot(endPoint.x - startPoint.x, endPoint.y - startPoint.y);
    NSTimeInterval duration = touch.timestamp - startTime.doubleValue;
    if (distance > 14.0 || duration < 0 || duration > 0.55) {
        return;
    }

    UIView *hitView = [window hitTest:endPoint withEvent:event];
    if (hitView == nil) {
        hitView = touch.view;
    }
    if (hitView == nil) {
        return;
    }

    UIIOverlayController *controller = UIIOverlayControllerForWindow(window);
    [controller showView:hitView atPoint:endPoint];
}

%hook UIApplication

- (void)sendEvent:(UIEvent *)event {
    if (event.type != UIEventTypeTouches) {
        %orig;
        return;
    }

    NSSet<UITouch *> *touches = event.allTouches;
    for (UITouch *touch in touches) {
        if (touch.phase == UITouchPhaseBegan) {
            UIIRecordTouchBeginning(touch);
        }
    }

    if (touches.count > 1) {
        for (UITouch *touch in touches) {
            objc_setAssociatedObject(touch, kUIIMultiTouchKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }

    if (touches.count == 1) {
        UITouch *touch = touches.anyObject;
        BOOL wasMultiTouch = [objc_getAssociatedObject(touch, kUIIMultiTouchKey) boolValue];
        if (touch.phase == UITouchPhaseEnded && !wasMultiTouch) {
            // Inspect before UIKit dispatches the tap action so a button that immediately
            // dismisses or replaces its screen is still reported as the tapped element.
            UIIInspectFinishedTouch(touch, event);
        } else if (touch.phase == UITouchPhaseCancelled || touch.phase == UITouchPhaseEnded) {
            objc_setAssociatedObject(touch, kUIIStartPointKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(touch, kUIIStartTimeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(touch, kUIIMultiTouchKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }

    %orig;
}

%end

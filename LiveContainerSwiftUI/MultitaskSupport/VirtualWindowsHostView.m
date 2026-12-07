#import "DecoratedAppSceneViewController.h"
#import "VirtualWindowsHostView.h"
#import "LiveContainerSwiftUI-Swift.h"
#import "utils.h"
#import "../../LiveContainer/Localization.h"

@interface VirtualWindowsHostView ()
@property(nonatomic) CGFloat fraction, secondaryFraction;
@property(nonatomic) NSArray<UIView *> *dividers;
@property(nonatomic) BOOL applyingLayout;
@property(nonatomic) NSMutableArray<NSString *> *windowOrder;
@end
@implementation VirtualWindowsHostView
- (instancetype)init {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.shouldForwardTapAction = YES;
    NSUserDefaults *defaults = NSUserDefaults.lcSharedDefaults;
    _workspaceMode = [defaults objectForKey:@"LifeWorkspaceLayout"] ? [defaults integerForKey:@"LifeWorkspaceLayout"] : (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad ? 1 : 0);
    _fraction = [defaults objectForKey:@"LifeWorkspaceFraction"] ? [defaults doubleForKey:@"LifeWorkspaceFraction"] : 0.5;
    _secondaryFraction = [defaults objectForKey:@"LifeWorkspaceSecondary"] ? [defaults doubleForKey:@"LifeWorkspaceSecondary"] : 0.5;
    self.windowOrder = [NSMutableArray array];
    NSMutableArray *dividers = [NSMutableArray array];
    for (NSInteger index = 0; index < 2; index++) {
        UIView *divider = [UIView new]; divider.tag = index; divider.hidden = YES;
        divider.accessibilityLabel = @"life.workspace.divider".loc;
        UIView *handle = [UIView new]; handle.tag = 10; handle.backgroundColor = UIColor.tertiaryLabelColor;
        handle.layer.cornerRadius = 2; handle.userInteractionEnabled = NO; [divider addSubview:handle];
        [divider addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(resizeSplit:)]];
        UITapGestureRecognizer *reset = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(resetSplit:)]; reset.numberOfTapsRequired = 2;
        [divider addGestureRecognizer:reset]; [self addSubview:divider]; [dividers addObject:divider];
    }
    self.dividers = dividers;
    return self;
}
- (NSArray<DecoratedAppSceneViewController *> *)windows {
    NSMutableArray *windows = [NSMutableArray array];
    for (UIView *view in self.subviews) {
        if ([view._viewDelegate isKindOfClass:DecoratedAppSceneViewController.class] && !view.hidden) {
            DecoratedAppSceneViewController *vc = (id)view._viewDelegate;
            NSString *identifier = vc.appSceneVC.dataUUID;
            if (!identifier) continue;
            if (![self.windowOrder containsObject:identifier]) [self.windowOrder addObject:identifier];
            [windows addObject:vc];
        }
    }
    [windows sortUsingComparator:^NSComparisonResult(DecoratedAppSceneViewController *a, DecoratedAppSceneViewController *b) {
        NSUInteger left = [self.windowOrder indexOfObject:a.appSceneVC.dataUUID], right = [self.windowOrder indexOfObject:b.appSceneVC.dataUUID];
        return left < right ? NSOrderedAscending : (left == right ? NSOrderedSame : NSOrderedDescending);
    }];
    return windows;
}
- (void)activateWorkspaceWindow:(UIView *)view {
    if ([view._viewDelegate isKindOfClass:DecoratedAppSceneViewController.class]) {
        NSString *identifier = ((DecoratedAppSceneViewController *)view._viewDelegate).appSceneVC.dataUUID;
        if (identifier) { [self.windowOrder removeObject:identifier]; [self.windowOrder addObject:identifier]; }
    }
    [self setNeedsLayout];
}
- (void)arrangeWorkspace:(NSInteger)mode {
    _workspaceMode = MAX(0, MIN(3, mode));
    [NSUserDefaults.lcSharedDefaults setInteger:_workspaceMode forKey:@"LifeWorkspaceLayout"];
    [self layoutIfNeeded];
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.32 delay:0 usingSpringWithDamping:0.9 initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:^{
        [self setNeedsLayout]; [self layoutIfNeeded];
    } completion:nil];
}
- (void)workspaceWindowsChanged { [self setNeedsLayout]; }
- (void)didAddSubview:(UIView *)view { [super didAddSubview:view]; [self setNeedsLayout]; }
- (void)willRemoveSubview:(UIView *)view { [super willRemoveSubview:view]; [self setNeedsLayout]; }
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.applyingLayout) return;
    self.applyingLayout = YES;
    NSArray *windows = [self windows];
    for (UIView *divider in self.dividers) divider.hidden = YES;
    if (_workspaceMode == 0) {
        for (DecoratedAppSceneViewController *vc in windows) [vc leaveWorkspace];
        self.applyingLayout = NO; return;
    }
    NSInteger maximum = _workspaceMode == 1 ? 2 : 3;
    // Extra processes remain alive in the app switcher; only up to three are on stage.
    if (windows.count > maximum) {
        for (NSInteger i = 0; i < windows.count - maximum; i++) ((DecoratedAppSceneViewController *)windows[i]).view.hidden = YES;
        windows = [windows subarrayWithRange:NSMakeRange(windows.count - maximum, maximum)];
    }
    CGRect area = UIEdgeInsetsInsetRect(self.bounds, self.safeAreaInsets);
    area = CGRectInset(area, 10, 10);
    if (CGRectIsEmpty(area)) { self.applyingLayout = NO; return; }
    NSArray<NSValue *> *frames = [LifeWorkspaceBridge framesWithMode:_workspaceMode count:windows.count bounds:area fraction:_fraction secondary:_secondaryFraction];
    for (NSInteger i = 0; i < frames.count; i++) [windows[i] setWorkspaceFrame:frames[i].CGRectValue];
    for (NSInteger i = 0; i < MIN(2, (NSInteger)frames.count - 1); i++) {
        CGRect left = frames[i == 0 ? 0 : 1].CGRectValue, right = frames[i == 0 ? 1 : 2].CGRectValue;
        BOOL horizontal = fabs(CGRectGetMinY(right) - CGRectGetMinY(left)) > 1 && fabs(CGRectGetMinX(right) - CGRectGetMinX(left)) < 1;
        UIView *divider = self.dividers[i]; divider.hidden = NO;
        divider.frame = horizontal ? CGRectMake(right.origin.x, right.origin.y - 17, right.size.width, 24) : CGRectMake(right.origin.x - 17, area.origin.y, 24, area.size.height);
        UIView *handle = [divider viewWithTag:10];
        handle.frame = horizontal ? CGRectMake((divider.bounds.size.width - 36) / 2, 10, 36, 4) : CGRectMake(10, (divider.bounds.size.height - 36) / 2, 4, 36);
        [self bringSubviewToFront:divider];
    }
    self.applyingLayout = NO;
}
- (void)resizeSplit:(UIPanGestureRecognizer *)gesture {
    CGPoint delta = [gesture translationInView:self]; [gesture setTranslation:CGPointZero inView:self];
    // Use the rendered divider axis, including safe areas and compact windows.
    BOOL horizontal = gesture.view.bounds.size.width > gesture.view.bounds.size.height;
    CGRect area = CGRectInset(UIEdgeInsetsInsetRect(self.bounds, self.safeAreaInsets), 10, 10);
    CGFloat change = horizontal ? delta.y / MAX(1, area.size.height) : delta.x / MAX(1, area.size.width);
    if (gesture.view.tag == 0) _fraction = MAX(0.28, MIN(0.72, _fraction + change));
    else _secondaryFraction = MAX(0.28, MIN(0.72, _secondaryFraction + change));
    [self setNeedsLayout];
    if (gesture.state == UIGestureRecognizerStateEnded || gesture.state == UIGestureRecognizerStateCancelled) {
        [NSUserDefaults.lcSharedDefaults setDouble:_fraction forKey:@"LifeWorkspaceFraction"];
        [NSUserDefaults.lcSharedDefaults setDouble:_secondaryFraction forKey:@"LifeWorkspaceSecondary"];
    }
}
- (void)resetSplit:(UITapGestureRecognizer *)gesture {
    _fraction = _secondaryFraction = 0.5;
    [NSUserDefaults.lcSharedDefaults setDouble:_fraction forKey:@"LifeWorkspaceFraction"];
    [NSUserDefaults.lcSharedDefaults setDouble:_secondaryFraction forKey:@"LifeWorkspaceSecondary"];
    [self arrangeWorkspace:_workspaceMode];
}
- (BOOL)handleStatusBarTapAction:(UIAction *)action {
    if (!self.shouldForwardTapAction) return NO;
    DecoratedAppSceneViewController *front = [self windows].lastObject;
    if (!front) return NO;
    [front.appSceneVC handleStatusBarTapAction:action]; return YES;
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    self.shouldForwardTapAction = hit && hit != self && ![self.dividers containsObject:hit];
    return hit == self ? nil : hit;
}
@end

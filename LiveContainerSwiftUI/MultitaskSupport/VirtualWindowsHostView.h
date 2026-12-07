//
//  VirtualWindowsHostView.h
//  LiveContainer
//
//  Created by Duy Tran on 22/2/26.
//
@import UIKit;

API_AVAILABLE(ios(16.0))
@interface VirtualWindowsHostView: UIView
@property(nonatomic) BOOL shouldForwardTapAction;
@property(nonatomic) NSInteger workspaceMode;
- (void)arrangeWorkspace:(NSInteger)mode;
- (void)workspaceWindowsChanged;
- (void)workspaceGuestDidClose:(nullable NSString *)container;
- (void)activateWorkspaceWindow:(UIView *)view;
- (NSDictionary *)workspaceSnapshot;
- (void)beginSavedWorkspaceWithMode:(NSInteger)mode fraction:(CGFloat)fraction secondary:(CGFloat)secondary panes:(NSArray<NSDictionary *> *)panes NS_SWIFT_NAME(beginSavedWorkspace(mode:fraction:secondary:panes:));
- (void)finishSavedWorkspace;
- (void)revealSavedWorkspace;
- (void)prepareWorkspaceGuestView:(UIView *)view;
- (void)showWorkspaceDesktop;
- (void)updateSavedWorkspaceContainer:(NSString *)container atIndex:(NSInteger)index NS_SWIFT_NAME(updateSavedWorkspaceContainer(_:at:));
- (BOOL)containsWorkspaceWindowForBundle:(NSString *)bundle container:(nullable NSString *)container NS_SWIFT_NAME(containsWorkspaceWindow(bundle:container:));
- (void)rememberWorkspace;
- (BOOL)handleStatusBarTapAction:(UIAction *)action;
@end

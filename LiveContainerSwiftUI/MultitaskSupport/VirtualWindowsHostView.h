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
- (void)activateWorkspaceWindow:(UIView *)view;
- (BOOL)handleStatusBarTapAction:(UIAction *)action;
@end

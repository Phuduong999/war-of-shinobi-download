// War Of Shinobi for iOS: full-screen WKWebView running https://warofshinobi.store/play/ (the game's web build).
// The game, its updates and its file cache (service worker) all come from that page; this app only provides the shell.
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>

static NSString *const kHost = @"warofshinobi.store";
static NSString *const kHome = @"https://warofshinobi.store/play/";

@interface GameVC : UIViewController <WKNavigationDelegate, WKUIDelegate, UIScrollViewDelegate>
@property(nonatomic, strong) WKWebView *web;
@property(nonatomic, strong) UIView *offline;
@end

@implementation GameVC
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

- (void)viewDidLoad {
  [super viewDidLoad];
  self.view.backgroundColor = UIColor.blackColor;
  WKWebViewConfiguration *c = [WKWebViewConfiguration new];
  c.allowsInlineMediaPlayback = YES;
  c.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
  c.limitsNavigationsToAppBoundDomains = YES;  // + WKAppBoundDomains: service worker (file cache) works in the app
  // Same markers as the Home Screen app: no "install" screen, installed-app behaviour.
  NSString *js = @"try{Object.defineProperty(navigator,'standalone',{get:function(){return true},configurable:true})}catch(e){}window.NR_IOS_APP=1;";
  [c.userContentController addUserScript:[[WKUserScript alloc] initWithSource:js injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES]];
  NSString *v = [UIDevice.currentDevice.systemVersion componentsSeparatedByString:@"."].firstObject;
  c.applicationNameForUserAgent = [NSString stringWithFormat:@"Version/%@.0 Mobile/15E148 Safari/604.1", v];

  WKWebView *w = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:c];
  w.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  w.opaque = NO;
  w.backgroundColor = UIColor.blackColor;
  w.scrollView.backgroundColor = UIColor.blackColor;
  w.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
  w.scrollView.scrollEnabled = NO;
  w.scrollView.bounces = NO;
  w.scrollView.delegate = self;
  w.allowsLinkPreview = NO;
  w.navigationDelegate = self;
  w.UIDelegate = self;
  [self.view addSubview:w];
  self.web = w;
  [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboardGone) name:UIKeyboardDidHideNotification object:nil];
  [self loadHome];
}

- (void)loadHome {
  [self.offline removeFromSuperview];
  self.offline = nil;
  [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:kHome]]];
}

// iOS leaves the page scrolled up after the keyboard closes: put it back.
- (void)keyboardGone { [self.web.scrollView setContentOffset:CGPointZero animated:NO]; }
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)s { return nil; }

- (void)showOffline {
  if (self.offline) return;
  UIView *o = [[UIView alloc] initWithFrame:self.view.bounds];
  o.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
  o.backgroundColor = UIColor.blackColor;
  UILabel *l = [UILabel new];
  l.text = @"Không kết nối được máy chủ.\nKiểm tra mạng rồi thử lại.";
  l.numberOfLines = 0;
  l.textAlignment = NSTextAlignmentCenter;
  l.textColor = UIColor.whiteColor;
  l.font = [UIFont systemFontOfSize:17];
  UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
  [b setTitle:@"Thử lại" forState:UIControlStateNormal];
  [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
  b.titleLabel.font = [UIFont boldSystemFontOfSize:18];
  b.backgroundColor = [UIColor colorWithRed:0.93 green:0.45 blue:0.10 alpha:1];
  b.layer.cornerRadius = 10;
  [b addTarget:self action:@selector(loadHome) forControlEvents:UIControlEventTouchUpInside];
  UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:@[ l, b ]];
  s.axis = UILayoutConstraintAxisVertical;
  s.spacing = 20;
  s.translatesAutoresizingMaskIntoConstraints = NO;
  [o addSubview:s];
  [NSLayoutConstraint activateConstraints:@[
    [s.centerXAnchor constraintEqualToAnchor:o.centerXAnchor], [s.centerYAnchor constraintEqualToAnchor:o.centerYAnchor],
    [b.heightAnchor constraintEqualToConstant:46], [s.widthAnchor constraintEqualToConstant:300]
  ]];
  [self.view addSubview:o];
  self.offline = o;
}

- (void)failed:(NSError *)e {
  if ([e.domain isEqualToString:NSURLErrorDomain] && e.code == NSURLErrorCancelled) return;
  if ([e.domain isEqualToString:@"WebKitErrorDomain"]) return;  // 102 = navigation handed to Safari below
  [self showOffline];
}
- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(WKNavigation *)n withError:(NSError *)e { [self failed:e]; }
- (void)webView:(WKWebView *)w didFailNavigation:(WKNavigation *)n withError:(NSError *)e { [self failed:e]; }
// iOS killed the page (memory): start it again instead of a black screen.
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { [self loadHome]; }

- (BOOL)isGame:(NSURL *)u { return [u.scheme isEqualToString:@"https"] && [u.host isEqualToString:kHost] && [u.path hasPrefix:@"/play"]; }
- (void)openOutside:(NSURL *)u {
  if (u && ([u.scheme hasPrefix:@"http"] || [@[ @"zalo", @"fb", @"tel", @"mailto" ] containsObject:u.scheme ?: @""])) [UIApplication.sharedApplication openURL:u options:@{} completionHandler:nil];
}
// Only the game itself runs in the app; the top-up page, wiki, Zalo... open in Safari / their own app.
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))done {
  NSURL *u = a.request.URL;
  BOOL main = a.targetFrame == nil || a.targetFrame.isMainFrame;
  if (!main || [self isGame:u] || [u.scheme isEqualToString:@"about"] || [u.scheme isEqualToString:@"blob"]) { done(WKNavigationActionPolicyAllow); return; }
  done(WKNavigationActionPolicyCancel);
  [self openOutside:u];
}
- (WKWebView *)webView:(WKWebView *)w createWebViewWithConfiguration:(WKWebViewConfiguration *)c forNavigationAction:(WKNavigationAction *)a windowFeatures:(WKWindowFeatures *)f {
  [self openOutside:a.request.URL];
  return nil;
}

- (void)webView:(WKWebView *)w runJavaScriptAlertPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(void))done {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:m preferredStyle:UIAlertControllerStyleAlert];
  [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { done(); }]];
  [self presentViewController:a animated:YES completion:nil];
}
- (void)webView:(WKWebView *)w runJavaScriptConfirmPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(BOOL))done {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:m preferredStyle:UIAlertControllerStyleAlert];
  [a addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { done(NO); }]];
  [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { done(YES); }]];
  [self presentViewController:a animated:YES completion:nil];
}
- (void)webView:(WKWebView *)w runJavaScriptTextInputPanelWithPrompt:(NSString *)p defaultText:(NSString *)t initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(NSString *))done {
  UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:p preferredStyle:UIAlertControllerStyleAlert];
  [a addTextFieldWithConfigurationHandler:^(UITextField *x) { x.text = t; }];
  [a addAction:[UIAlertAction actionWithTitle:@"Hủy" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { done(nil); }]];
  [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { done(a.textFields.firstObject.text); }]];
  [self presentViewController:a animated:YES completion:nil];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
  // game sound even with the silent switch on
  [AVAudioSession.sharedInstance setCategory:AVAudioSessionCategoryPlayback withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil];
  app.idleTimerDisabled = YES;
  self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  self.window.backgroundColor = UIColor.blackColor;
  self.window.rootViewController = [GameVC new];
  [self.window makeKeyAndVisible];
  return YES;
}
@end

int main(int argc, char *argv[]) {
  @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class)); }
}

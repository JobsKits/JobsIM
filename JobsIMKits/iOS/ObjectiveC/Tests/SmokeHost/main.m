//
//  main.m
//  JobsIMKitsObjC SmokeHost
//
//  Created by Jobs on 2026年12月4日，星期五.
//

#import <UIKit/UIKit.h>
#import <JobsIMKitsObjC/JobsIMKitsObjC.h>

@interface TestTransport : NSObject <JobsIMObjCMediaTransport>
@property(nonatomic) NSMutableArray<NSString *> *ids;
@property(nonatomic) NSMutableArray<NSString *> *imageIDs;
@property(nonatomic, copy) JobsIMObjCChatSendResult late;
@property(nonatomic) NSData *picture;
@property(nonatomic) BOOL confirmOriginal;
@end
@implementation TestTransport
- (instancetype)init {
    self = [super init];
    if (self) {
        _ids = NSMutableArray.array;
        _imageIDs = NSMutableArray.array;
        _picture = [[NSData alloc] initWithBase64EncodedString:@"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+kq0cAAAAASUVORK5CYII=" options:0];
    }
    return self;
}
- (JobsIMObjCMessage *)message:(NSString *)identifier conversationID:(NSString *)conversationID
                clientMessageID:(NSString *)clientMessageID text:(NSString *)text image:(NSData *)image {
    return [[JobsIMObjCMessage alloc] initWithIdentifier:identifier conversationID:conversationID
                                       clientMessageID:clientMessageID senderID:clientMessageID ? @"self" : @"peer" senderName:@"Member fixture" text:text imageData:image];
}
- (void)loadMessagesForConversation:(NSString *)identifier completion:(JobsIMObjCChatHistoryResult)completion {
    JobsIMObjCMessage *initial = [self message:@"first" conversationID:identifier clientMessageID:nil text:@"Authorized history" image:nil];
    JobsIMObjCMessage *foreign = [self message:@"hidden" conversationID:@"other" clientMessageID:nil text:@"Wrong conversation" image:nil];
    NSArray *rows = @[initial, initial, foreign];
    if ([identifier isEqualToString:@"group"] && self.ids.count == 3) {
        JobsIMObjCMessage *recovered = [[JobsIMObjCMessage alloc] initWithIdentifier:@"recover" conversationID:identifier
            clientMessageID:self.ids.lastObject senderID:self.confirmOriginal ? @"self" : @"peer" senderName:@"Visible sender" text:@"Old conversation" imageData:nil];
        rows = @[initial, recovered, foreign];
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ completion(rows, nil); });
}
- (void)sendText:(NSString *)text conversationID:(NSString *)identifier
 clientMessageID:(NSString *)clientID completion:(JobsIMObjCChatSendResult)completion {
    [self.ids addObject:clientID];
    if (self.ids.count == 1) {
        completion(nil, [NSError errorWithDomain:@"Fixture" code:1 userInfo:nil]);
    } else if (self.ids.count >= 3) {
        self.late = completion;
    } else {
        completion([self message:@"accepted" conversationID:identifier clientMessageID:clientID text:text image:nil], nil);
    }
}
- (void)pickImageFromPresenter:(UIViewController *)presenter completion:(JobsIMObjCChatImageResult)completion {
    completion(self.picture, nil);
}
- (void)sendImage:(NSData *)data conversationID:(NSString *)identifier
  clientMessageID:(NSString *)clientID completion:(JobsIMObjCChatSendResult)completion {
    if (![data isEqualToData:self.picture]) {
        completion(nil, [NSError errorWithDomain:@"Fixture" code:2 userInfo:nil]);
        return;
    }
    [self.imageIDs addObject:clientID];
    completion([self message:@"image" conversationID:identifier clientMessageID:clientID text:@"" image:data], nil);
}
@end

static UIView *find(UIView *parent, NSString *identifier) {
    if ([parent.accessibilityIdentifier isEqualToString:identifier]) return parent;
    for (UIView *view in parent.subviews) {
        UIView *match = find(view, identifier);
        if (match) return match;
    }
    return nil;
}

static void step(void (^block)(void)) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 5), dispatch_get_main_queue(), block);
}

@interface TestScene : UIResponder <UIWindowSceneDelegate>
@property(nonatomic) UIWindow *window;
@end

@interface TestApp : UIResponder <UIApplicationDelegate>
@end
@implementation TestApp
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session
                             options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *configuration = [[UISceneConfiguration alloc] initWithName:@"Smoke" sessionRole:session.role];
    configuration.delegateClass = TestScene.class;
    return configuration;
}
@end

@implementation TestScene
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    if (![scene isKindOfClass:UIWindowScene.class]) {
        return;
    }
    JobsIMObjCConversation *group = [[JobsIMObjCConversation alloc] initWithIdentifier:@"group" title:@"Group fixture" kind:JobsIMObjCConversationKindGroup currentUserID:@"self"];
    JobsIMObjCConversation *direct = [[JobsIMObjCConversation alloc] initWithIdentifier:@"direct" title:@"Direct fixture" kind:JobsIMObjCConversationKindDirect currentUserID:@"self"];
    TestTransport *transport = TestTransport.new;
    JobsIMObjCChatPanel *panel = [JobsIMObjCChatPanel chatRoomWithConversation:group transport:transport text:^NSString *(JobsIMObjCChatLabel label) {
        return label == JobsIMObjCChatLabelSendFailed ? @"Original state unknown" : nil;
    }];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = panel;
    [self.window makeKeyAndVisible];
    NSMutableDictionary *result = NSMutableDictionary.dictionary;
    result[@"groupEntryRejectsWrongKind"] = @(![JobsIMObjCChatPanel directChatWithConversation:group transport:transport text:nil]
        && ![JobsIMObjCChatPanel chatRoomWithConversation:direct transport:transport text:nil]);
    JobsIMObjCChatPanel *other = [JobsIMObjCChatPanel directChatWithConversation:direct transport:transport text:nil];
    [other loadViewIfNeeded];
    UITableView *table = (UITableView *)find(panel.view, @"JobsIMKits.messages");
    UILabel *status = (UILabel *)find(panel.view, @"JobsIMKits.status");
    step(^{
        UITableView *directTable = (UITableView *)find(other.view, @"JobsIMKits.messages");
        NSIndexPath *first = [NSIndexPath indexPathForRow:0 inSection:0];
        UIListContentConfiguration *directConfig = (UIListContentConfiguration *)[directTable.dataSource tableView:directTable cellForRowAtIndexPath:first].contentConfiguration;
        result[@"directEntry"] = @([directTable numberOfRowsInSection:0] == 1 && !directConfig.secondaryText);
        result[@"scopedDeduplicatedHistory"] = @([table numberOfRowsInSection:0] == 1);
        UIListContentConfiguration *groupConfig = (UIListContentConfiguration *)[table.dataSource tableView:table cellForRowAtIndexPath:first].contentConfiguration;
        result[@"groupSender"] = @([groupConfig.secondaryText isEqualToString:@"Member fixture"]);
        [panel sendText:@"Original content"];
        step(^{
            BOOL failed = [status.text isEqualToString:@"Original state unknown"] && [table numberOfRowsInSection:0] == 2;
            [panel retry];
            step(^{
                result[@"failureAndStableExplicitRetry"] = @(failed && status.hidden &&
                    transport.ids.count == 2 && [transport.ids.firstObject isEqualToString:transport.ids.lastObject] && [table numberOfRowsInSection:0] == 2);
                UIButton *image = (UIButton *)find(panel.view, @"JobsIMKits.addImage");
                [image sendActionsForControlEvents:UIControlEventTouchUpInside];
                step(^{
                    result[@"hostSelectedImageAndAcceptedMessage"] = @(transport.imageIDs.count == 1 && [table numberOfRowsInSection:0] == 3);
                    [panel sendText:@"Old conversation"];
                    BOOL held = transport.late != nil;
                    [panel refresh];
                    step(^{
                        UIListContentConfiguration *peer = (UIListContentConfiguration *)[table.dataSource
                            tableView:table cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:0]].contentConfiguration;
                        result[@"historyRejectsOtherSenderWithSameID"] = @(held && table.numberOfSections && [table numberOfRowsInSection:0] == 3 &&
                            [peer.text isEqualToString:@"Old conversation"] && !status.hidden);
                        transport.confirmOriginal = YES;
                        [panel refresh];
                        step(^{
                            BOOL acknowledged = [table numberOfRowsInSection:0] == 2 && status.hidden;
                            if (transport.late) {
                                transport.late(nil, [NSError errorWithDomain:@"Fixture" code:20 userInfo:nil]);
                                transport.late = nil;
                            }
                            step(^{
                                result[@"historyConfirmsOwnOriginalAndIgnoresLateFailure"] = @(acknowledged && [table numberOfRowsInSection:0] == 2 && status.hidden);
                                [panel sendText:@"Unmount original"];
                                BOOL unmountHeld = transport.late != nil;
                                [panel invalidate];
                                if (transport.late) {
                                    transport.late([transport message:@"late" conversationID:group.identifier
                                                       clientMessageID:transport.ids.lastObject text:@"Late" image:nil], nil);
                                    transport.late = nil;
                                }
                                step(^{
                                    result[@"invalidateFencesLateResult"] = @(unmountHeld && [table numberOfRowsInSection:0] == 0 && !panel.title && !status.hidden);
                                    NSData *json = [NSJSONSerialization dataWithJSONObject:result options:0 error:nil];
                                    [json writeToFile:[NSTemporaryDirectory() stringByAppendingPathComponent:@"jobsim-kits-smoke.json"] atomically:YES];
                                });
                            });
                        });
                    });
                });
            });
        });
    });
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(TestApp.class));
    }
}

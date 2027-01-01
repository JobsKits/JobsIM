//
//  JobsIMObjCChatPanel.h
//  JobsIMKitsObjC
//
//  Created by Jobs on 2026年12月4日，星期五.
//

#import <JobsIMKitsObjC/JobsIMObjCChatContract.h>

NS_ASSUME_NONNULL_BEGIN

/// Configure and invoke the panel on the main queue.
@interface JobsIMObjCChatPanel : UIViewController
+ (nullable instancetype)directChatWithConversation:(JobsIMObjCConversation *)conversation
                                         transport:(id<JobsIMObjCChatTransport>)transport
                                              text:(nullable JobsIMObjCChatText)text;
+ (nullable instancetype)chatRoomWithConversation:(JobsIMObjCConversation *)conversation
                                       transport:(id<JobsIMObjCChatTransport>)transport
                                            text:(nullable JobsIMObjCChatText)text;

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
- (instancetype)initWithNibName:(nullable NSString *)nibNameOrNil bundle:(nullable NSBundle *)nibBundleOrNil NS_UNAVAILABLE;
- (instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;

- (void)refresh;
- (void)sendText:(NSString *)text;
- (void)retry;
/// Call before removing an authorized panel or changing the host session.
- (void)invalidate;
@end

NS_ASSUME_NONNULL_END

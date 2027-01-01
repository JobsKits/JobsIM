//
//  JobsIMObjCChatContract.h
//  JobsIMKitsObjC
//
//  Created by Jobs on 2026年12月4日，星期五.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, JobsIMObjCConversationKind) {
    JobsIMObjCConversationKindDirect,
    JobsIMObjCConversationKindGroup
};

@interface JobsIMObjCConversation : NSObject
@property(nonatomic, readonly, copy) NSString *identifier;
@property(nonatomic, readonly, copy) NSString *title;
@property(nonatomic, readonly) JobsIMObjCConversationKind kind;
@property(nonatomic, readonly, copy) NSString *currentUserID;
- (instancetype)initWithIdentifier:(NSString *)identifier
                             title:(NSString *)title
                              kind:(JobsIMObjCConversationKind)kind
                      currentUserID:(NSString *)currentUserID NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@end

@interface JobsIMObjCMessage : NSObject
@property(nonatomic, readonly, copy) NSString *identifier;
@property(nonatomic, readonly, copy) NSString *conversationID;
@property(nonatomic, readonly, copy, nullable) NSString *clientMessageID;
@property(nonatomic, readonly, copy) NSString *senderID;
@property(nonatomic, readonly, copy) NSString *senderName;
@property(nonatomic, readonly, copy) NSString *text;
@property(nonatomic, readonly, copy, nullable) NSData *imageData;
- (instancetype)initWithIdentifier:(NSString *)identifier
                    conversationID:(NSString *)conversationID
                   clientMessageID:(nullable NSString *)clientMessageID
                        senderID:(NSString *)senderID
                        senderName:(NSString *)senderName
                              text:(NSString *)text
                         imageData:(nullable NSData *)imageData NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;
@end

typedef void (^JobsIMObjCChatHistoryResult)(NSArray<JobsIMObjCMessage *> * _Nullable messages, NSError * _Nullable error);
typedef void (^JobsIMObjCChatSendResult)(JobsIMObjCMessage * _Nullable message, NSError * _Nullable error);
typedef void (^JobsIMObjCChatImageResult)(NSData * _Nullable data, NSError * _Nullable error);

@protocol JobsIMObjCChatTransport <NSObject>
/// Calls begin on main. The host can deliver a result on any queue.
- (void)loadMessagesForConversation:(NSString *)conversationID completion:(JobsIMObjCChatHistoryResult)completion;
- (void)sendText:(NSString *)text conversationID:(NSString *)conversationID
 clientMessageID:(NSString *)clientMessageID completion:(JobsIMObjCChatSendResult)completion;
@end

@protocol JobsIMObjCMediaTransport <JobsIMObjCChatTransport>
- (void)pickImageFromPresenter:(UIViewController *)presenter completion:(JobsIMObjCChatImageResult)completion;
- (void)sendImage:(NSData *)data conversationID:(NSString *)conversationID
  clientMessageID:(NSString *)clientMessageID completion:(JobsIMObjCChatSendResult)completion;
@end

typedef NS_ENUM(NSInteger, JobsIMObjCChatLabel) {
    JobsIMObjCChatLabelRefresh,
    JobsIMObjCChatLabelSend,
    JobsIMObjCChatLabelWriteMessage,
    JobsIMObjCChatLabelAddImage,
    JobsIMObjCChatLabelImage,
    JobsIMObjCChatLabelLoading,
    JobsIMObjCChatLabelEmpty,
    JobsIMObjCChatLabelLoadFailed,
    JobsIMObjCChatLabelSending,
    JobsIMObjCChatLabelSendFailed,
    JobsIMObjCChatLabelRetry,
    JobsIMObjCChatLabelClosed,
    JobsIMObjCChatLabelImageFailed,
    JobsIMObjCChatLabelUnknownSender
};

typedef NSString * _Nullable (^JobsIMObjCChatText)(JobsIMObjCChatLabel label);

NS_ASSUME_NONNULL_END

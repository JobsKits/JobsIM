//
//  JobsIMObjCChatContract.m
//  JobsIMKitsObjC
//
//  Created by Jobs on 2026年12月4日，星期五.
//

#import "JobsIMObjCChatContract.h"

@implementation JobsIMObjCConversation

- (instancetype)initWithIdentifier:(NSString *)identifier
                             title:(NSString *)title
                              kind:(JobsIMObjCConversationKind)kind
                      currentUserID:(NSString *)currentUserID {
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _title = [title copy];
        _kind = kind;
        _currentUserID = [currentUserID copy];
    }
    return self;
}
@end

@implementation JobsIMObjCMessage

- (instancetype)initWithIdentifier:(NSString *)identifier
                    conversationID:(NSString *)conversationID
                   clientMessageID:(NSString *)clientMessageID
                        senderID:(NSString *)senderID
                        senderName:(NSString *)senderName
                              text:(NSString *)text
                         imageData:(NSData *)imageData {
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _conversationID = [conversationID copy];
        _clientMessageID = [clientMessageID copy];
        _senderID = [senderID copy];
        _senderName = [senderName copy];
        _text = [text copy];
        _imageData = [imageData copy];
    }
    return self;
}
@end

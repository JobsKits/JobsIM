//  JMDBConnection.h
//  JobsMobileDB
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
typedef void (^JMDBReply)(NSDictionary<NSString *, id> *response);

/// Deliver on main. Keep the connection with the account, capture the page weakly.
NS_SWIFT_UI_ACTOR
@interface JMDBConnection : NSObject
- (instancetype)init NS_UNAVAILABLE;
+ (void)openURL:(NSURL *)file
  configuration:(NSDictionary<NSString *, id> *)configuration
     completion:(void (^)(JMDBConnection * _Nullable connection, NSDictionary<NSString *, id> *response))completion;
- (void)submit:(NSDictionary<NSString *, id> *)request completion:(JMDBReply)completion;
- (void)closeWithCompletion:(dispatch_block_t)completion;
@end
NS_ASSUME_NONNULL_END

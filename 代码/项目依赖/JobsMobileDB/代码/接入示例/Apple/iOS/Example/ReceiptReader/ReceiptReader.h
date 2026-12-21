//
//  ReceiptReader.h
//  JobsMobileDBExample
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#import <Foundation/Foundation.h>
@import JobsMobileDBKit;

NS_ASSUME_NONNULL_BEGIN

NS_SWIFT_UI_ACTOR
@interface ReceiptReader : NSObject

+ (void)read:(NSURL *)file
configuration:(NSDictionary<NSString *, id> *)configuration
   completion:(JMDBReply)completion;

@end

NS_ASSUME_NONNULL_END

//
//  ReceiptReader.m
//  JobsMobileDBExample
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#import "ReceiptReader.h"

@implementation ReceiptReader

+ (void)read:(NSURL *)file
configuration:(NSDictionary<NSString *, id> *)configuration
   completion:(JMDBReply)completion {
    [JMDBConnection openURL:file configuration:configuration completion:^(JMDBConnection *db, NSDictionary *info) {
        if (!db) {
            completion(info);
            return;
        }
        NSDictionary *query = @{@"op": @"read", @"stmt": @"current", @"values": @[]};
        [db submit:query completion:^(NSDictionary *result) {
            [db closeWithCompletion:^{
                completion(result);
            }];
        }];
    }];
}

@end

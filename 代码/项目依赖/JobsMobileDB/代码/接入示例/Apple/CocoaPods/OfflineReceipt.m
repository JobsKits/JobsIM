//
//  OfflineReceipt.m
//  JobsMobileDBExample
//
//  Created by Jobs on 2026年12月21日，星期一.
//

#import "OfflineReceipt.h"
#import <JobsMobileDB/JobsMobileDB.h>

// 在串行工作队列调用。交给演示账号 A 的明文目录由宿主创建。
BOOL JobsVerifyOfflineReceipt(NSURL *directory) {
    if (!directory.isFileURL || directory.path.length == 0) {
        return NO;
    }
    NSDictionary *result = nil;
    for (NSString *action in @[@"seed", @"send", @"reopen", @"ack", @"reopen"]) {
        result = JMDBDemoExecute(@{
            @"dir": directory.path,
            @"account": @"A",
            @"action": action,
            @"page": @0
        });
        if (![result[@"ok"] boolValue] || ![result[@"verified"] boolValue]) {
            return NO;
        }
    };return [result[@"count"] isEqual:@1001]
        && [result[@"sent"] isEqual:@1]
        && [result[@"pending"] isEqual:@0];
}

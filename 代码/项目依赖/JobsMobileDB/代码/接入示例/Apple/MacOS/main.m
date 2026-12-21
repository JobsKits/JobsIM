//
//  main.m
//  JobsMobileDBMacExample
//
//  Created by Jobs on 2026年12月21日，星期一.
//

#import "JMDBConnection.h"

static void perform(NSURL *file, NSDictionary *request, JMDBReply completion) {
    NSDictionary *configuration = @{
        @"scope": @"example",
        @"migrations": @[@[@"CREATE TABLE note(body TEXT NOT NULL)"]],
        @"statements": @{
            @"save": @{@"sql": @"INSERT INTO note VALUES(?)", @"args": @"t", @"cols": @""},
            @"load": @{@"sql": @"SELECT body FROM note", @"args": @"", @"cols": @"t"}
        }
    };
    [JMDBConnection openURL:file configuration:configuration completion:^(JMDBConnection *db, NSDictionary *info) {
        if (!db) {
            completion(info);
            return;
        }
        [db submit:request completion:^(NSDictionary *reply) {
            [db closeWithCompletion:^{
                completion(reply);
            }];
        }];
    }];
}

int main(void) {
    @autoreleasepool {
        NSFileManager *files = NSFileManager.defaultManager;
        NSURL *directory = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSError *error;
        if (![files createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:nil error:&error]) {
            NSLog(@"%@", error);
            return EXIT_FAILURE;
        }
        NSURL *file = [directory URLByAppendingPathComponent:@"note.db"];
        NSDictionary *save = @{
            @"op": @"write",
            @"id": @"first-note",
            @"steps": @[@{@"stmt": @"save", @"values": @[@"离线笔记"], @"changes": @1}]
        };
        NSDictionary *load = @{@"op": @"read", @"stmt": @"load", @"values": @[]};
        void (^finish)(BOOL, NSDictionary *) = ^(BOOL success, NSDictionary *reply) {
            NSLog(@"%@", reply);
            NSError *cleanupError;
            if (![files removeItemAtURL:directory error:&cleanupError]) {
                NSLog(@"%@", cleanupError);
                exit(EXIT_FAILURE);
            }
            exit(success ? EXIT_SUCCESS : EXIT_FAILURE);
        };
        perform(file, save, ^(NSDictionary *written) {
            if (![written[@"ok"] boolValue]) {
                finish(NO, written);
                return;
            }
            perform(file, load, ^(NSDictionary *read) {
                finish([read[@"rows"] isEqual:@[@[@"离线笔记"]]], read);
            });
        });
    }
    dispatch_main();
}

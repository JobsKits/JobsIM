//  JMDBConnection.m
//  JobsMobileDB
//
//  Created by Jobs on 2026年12月15日，星期二.
//

#import "jmdb.h"
#import "JMDBConnection.h"

// Retain submission-time values, even when the caller reuses mutable containers.
static id snapshot(id value, NSUInteger depth) {
    if (depth > 32) {
        return nil;
    }
    if ([value isKindOfClass:NSString.class]) {
        return [value copy];
    }
    if (value == NSNull.null || [value isKindOfClass:NSNumber.class]) {
        return value;
    }
    if ([value isKindOfClass:NSArray.class]) {
        NSArray *items = value;
        NSMutableArray *changed = nil;
        NSUInteger index = 0;
        for (id item in items) {
            id frozen = snapshot(item, depth + 1);
            if (!frozen) {
                return nil;
            }
            if (item != frozen) {
                if (!changed) {
                    changed = items.mutableCopy;
                }
                changed[index] = frozen;
            }
            ++index;
        };return changed ?: items.copy;
    }
    if ([value isKindOfClass:NSDictionary.class]) {
        NSDictionary *items = value;
        NSMutableDictionary *changed = nil;
        for (id key in items) {
            if (![key isKindOfClass:NSString.class]) {
                return nil;
            }
            id item = items[key];
            id frozen = snapshot(item, depth + 1);
            if (!frozen) {
                return nil;
            }
            if (item != frozen) {
                if (!changed) {
                    changed = items.mutableCopy;
                }
                changed[key] = frozen;
            }
        };return changed ?: items.copy;
    };return nil;
}

static NSData *encode(NSDictionary *request) {
    if (!request || ![NSJSONSerialization isValidJSONObject:request]) {
        return nil;
    };return [NSJSONSerialization dataWithJSONObject:request options:0 error:NULL];
}

static NSDictionary *call(NSData *data) {
    if (!data || data.length > 1048576) {
        return @{@"ok": @NO, @"error": @"invalid"};
    }
    jmdb_result result = jmdb_call(JMDB_ABI, data.bytes, data.length);
    if (result.data) {
        NSData *bytes = [NSData dataWithBytes:result.data length:result.size];
        jmdb_free(result);
        NSDictionary *object = [NSJSONSerialization JSONObjectWithData:bytes options:0 error:NULL];
        if (object) {
            return object;
        }
    };return @{@"ok": @NO, @"error": @"unknown"};
}

static dispatch_queue_t worker(void) {
    return dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
}

@interface JMDBConnection ()

@property(nonatomic, copy) NSString *handle;
@property(atomic) BOOL closed;
@property(nonatomic) NSUInteger inflight;
@property(nonatomic, strong) dispatch_group_t released;

@end

@implementation JMDBConnection

- (instancetype)initWithHandle:(NSString *)handle {
    if (self = [super init]) {
        _handle = handle.copy;
        _released = dispatch_group_create();
        dispatch_group_enter(_released);
    };return self;
}

+ (void)openURL:(NSURL *)file
  configuration:(NSDictionary<NSString *, id> *)configuration
     completion:(void (^)(JMDBConnection * _Nullable, NSDictionary<NSString *, id> *))completion {
    NSMutableDictionary *request = configuration.mutableCopy;
    request[@"op"] = @"open";
    request[@"path"] = file.isFileURL ? file.path : @"";
    NSDictionary *command = snapshot(request, 0);
    dispatch_async(worker(), ^{
        NSDictionary *result = call(encode(command));
        JMDBConnection *connection = nil;
        if ([result[@"ok"] boolValue]) {
            connection = [[self alloc] initWithHandle:result[@"handle"]];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(connection, result);
        });
    });
}

- (void)submit:(NSDictionary<NSString *, id> *)request completion:(JMDBReply)completion {
    NSString *op = request[@"op"];
    BOOL control = [op isEqual:@"cancel"];
    @synchronized (self) {
        NSString *error = nil;
        if (self.closed) {
            error = @"stale";
        } else if ([op isEqual:@"open"] || [op isEqual:@"close"]) {
            error = @"invalid";
        } else if (!control && self.inflight >= 64) {
            error = @"queue_full";
        }
        if (error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(@{@"ok": @NO, @"error": error});
            });return;
        }
        self.inflight++;
    }
    NSMutableDictionary *command = request.mutableCopy;
    command[@"handle"] = self.handle;
    NSDictionary *frozen = snapshot(command, 0);
    dispatch_async(worker(), ^{
        NSDictionary *result = call(encode(frozen));
        @synchronized (self) {
            self.inflight--;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.closed) {
                completion(@{@"ok": @NO, @"error": @"stale"});
                return;
            }
            completion(result);
        });
    });
}

- (void)closeWithCompletion:(dispatch_block_t)completion {
    @synchronized (self) {
        if (!self.closed) {
            self.closed = YES;
            NSString *handle = self.handle;
            dispatch_group_t group = self.released;
            dispatch_async(worker(), ^{
                call(encode(@{@"op": @"close", @"handle": handle}));
                dispatch_group_leave(group);
            });
        }
    }
    dispatch_group_notify(self.released, dispatch_get_main_queue(), completion);
}

- (void)dealloc {
    if (!_closed) {
        NSString *handle = _handle;
        dispatch_async(worker(), ^{
            call(encode(@{@"op": @"close", @"handle": handle}));
        });
    }
}

@end

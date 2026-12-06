- (NSData *)baseIndexData {
    NSURL *cache = [_base URLByAppendingPathComponent:@"base-index.json"];
    NSData *data = [NSData dataWithContentsOfURL:cache];
    if ([digest(data) isEqual:_baseSHA]) return data;
    data = [self fetch:@"base.json" limit:1024 * 1024];
    if (![digest(data) isEqual:_baseSHA]) return nil;
    writeData(data, cache);
    return data;
}

- (NSData *)fetchBasePack:(NSDictionary *)pack range:(NSRange)range {
    NSURL *url = [_origin URLByAppendingPathComponent:[@"packs/" stringByAppendingString:pack[@"sha256"]]];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    NSUInteger last = NSMaxRange(range) - 1;
    [request setValue:[NSString stringWithFormat:@"bytes=%lu-%lu", (unsigned long)range.location, (unsigned long)last]
        forHTTPHeaderField:@"Range"];
    NSString *expected = [NSString stringWithFormat:@"bytes %lu-%lu/%@", (unsigned long)range.location,
        (unsigned long)last, pack[@"bytes"]];
    dispatch_semaphore_t signal = dispatch_semaphore_create(0);
    __block NSData *data;
    NSURLSessionDownloadTask *task = [_session downloadTaskWithRequest:request
        completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        if (!error && location && [response isKindOfClass:NSHTTPURLResponse.class] && [response.URL isEqual:url]) {
            NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
            NSNumber *bytes = [files() attributesOfItemAtPath:location.path error:nil][NSFileSize];
            if (http.statusCode == 206 && [[http valueForHTTPHeaderField:@"Content-Range"] isEqual:expected] &&
                [bytes isEqual:@(range.length)]) {
                data = [NSData dataWithContentsOfURL:location options:NSDataReadingUncached error:nil];
            }
        }
        dispatch_semaphore_signal(signal);
    }];
    [task resume];
    dispatch_semaphore_wait(signal, DISPATCH_TIME_FOREVER);
    return data;
}

- (NSArray *)missingBaseFilesForPack:(NSDictionary *)pack selectedRows:(NSIndexSet *)selectedRows {
    NSMutableArray *missing = [NSMutableArray array];
    NSArray *rows = _inventory[@"files"];
    NSUInteger first = [pack[@"first"] unsignedIntegerValue];
    NSUInteger end = first + [pack[@"count"] unsignedIntegerValue];
    NSUInteger offset = 0;
    for (NSUInteger i = first; i < end; ++i) @autoreleasepool {
        NSDictionary *row = rows[i];
        NSString *name = row[@"path"];
        NSURL *target = [_base URLByAppendingPathComponent:name];
        NSUInteger size = [row[@"bytes"] unsignedIntegerValue];
        NSUInteger start = offset;
        offset += size;
        if (selectedRows && ![selectedRows containsIndex:i]) continue;
        if (regular(target, row[@"bytes"]) &&
            [digest([NSData dataWithContentsOfURL:target options:NSDataReadingMappedIfSafe error:nil]) isEqual:row[@"sha256"]])
            continue;
        NSURL *bundle = [NSBundle.mainBundle.bundleURL URLByAppendingPathComponent:name];
        NSData *data = regular(bundle, row[@"bytes"]) ?
            [NSData dataWithContentsOfURL:bundle options:NSDataReadingMappedIfSafe error:nil] : nil;
        if ([digest(data) isEqual:row[@"sha256"]] && writeData(data, target)) continue;
        [missing addObject:@{@"row":row, @"offset":@(start)}];
    }
    return missing;
}

- (BOOL)installMissingBaseFiles:(NSArray *)missing pack:(NSDictionary *)pack completePack:(BOOL)completePack {
    for (NSUInteger start = 0; start < missing.count;) @autoreleasepool {
        NSUInteger offset = [missing[start][@"offset"] unsignedIntegerValue];
        NSUInteger size = [missing[start][@"row"][@"bytes"] unsignedIntegerValue];
        NSUInteger end = start + 1;
        for (; end < missing.count; ++end) {
            if ([missing[end][@"offset"] unsignedIntegerValue] != offset + size) break;
            size += [missing[end][@"row"][@"bytes"] unsignedIntegerValue];
        }
        NSData *body = size ? [self fetchBasePack:pack range:NSMakeRange(offset, size)] : NSData.data;
        if (!body || body.length != size) return NO;
        NSUInteger cursor = 0;
        for (NSUInteger i = start; i < end; ++i) @autoreleasepool {
            NSDictionary *row = missing[i][@"row"];
            NSUInteger length = [row[@"bytes"] unsignedIntegerValue];
            NSData *data = [body subdataWithRange:NSMakeRange(cursor, length)];
            if (![digest(data) isEqual:row[@"sha256"]] || !writeData(data, [_base URLByAppendingPathComponent:row[@"path"]]))
                return NO;
            cursor += length;
        }
        start = end;
    }
    if (!completePack) return YES;
    NSURL *mark = [_base URLByAppendingPathComponent:[@"packs/" stringByAppendingString:pack[@"sha256"]]];
    return writeData(NSData.data, mark);
}

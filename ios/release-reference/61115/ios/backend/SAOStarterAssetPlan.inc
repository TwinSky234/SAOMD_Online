static BOOL startupPath(NSString *path);

// A build must explicitly pin a measured, device-tested starter plan. An
// absent or invalid plan leaves the existing two-stage startup unchanged.
static NSIndexSet *verifiedStarterPlan(NSDictionary *inventory, NSString *manifestSHA, NSBundle *bundle) {
    NSString *expected = bundle.infoDictionary[@"SAOMDStarterAssetPlanSHA"];
    if (!hashName(expected)) return nil;
    NSURL *file = [bundle.bundleURL.URLByResolvingSymlinksInPath URLByAppendingPathComponent:@"SAOMDStarterAssetPlan.json"];
    NSNumber *size = [files() attributesOfItemAtPath:file.path error:nil][NSFileSize];
    if (!number(size, 4 * 1024 * 1024) || !regular(file, size)) return nil;
    NSData *data = [NSData dataWithContentsOfURL:file];
    if (![digest(data) isEqual:expected]) return nil;

    NSDictionary *plan = document(data);
    NSArray *paths = plan[@"paths"];
    NSArray *rows = inventory[@"files"];
    if (!number(plan[@"schema"], 1) || ![plan[@"schema"] isEqual:@1] ||
        ![plan[@"manifest_sha256"] isEqual:manifestSHA] ||
        ![rows isKindOfClass:NSArray.class] || ![paths isKindOfClass:NSArray.class] ||
        !paths.count || paths.count >= rows.count) return nil;

    NSMutableSet *requested = [NSMutableSet setWithCapacity:paths.count];
    for (id path in paths) {
        if (!assetPath(path) || [requested containsObject:path]) return nil;
        [requested addObject:path];
    }

    NSMutableIndexSet *indexes = [NSMutableIndexSet indexSet];
    NSArray *scoutRoots = @[@"en/ui/lottery/", @"en/ss/others/character_lottery_s/",
        @"en/ss/others/equipment_lottery_s/", @"en/ss/others/common/lottery_result_particle_s/"];
    NSMutableSet *scoutRootsPresent = [NSMutableSet set];
    for (NSUInteger index = 0; index < rows.count; ++index) @autoreleasepool {
        NSDictionary *row = rows[index];
        if (![row isKindOfClass:NSDictionary.class]) return nil;
        NSString *path = row[@"path"];
        if (!assetPath(path)) return nil;
        BOOL required = startupPath(path) || [path isEqual:@"en/sound/sao5_10_gacha_01.ogg"];
        for (NSString *root in scoutRoots) {
            if (![path hasPrefix:root]) continue;
            [scoutRootsPresent addObject:root];
            required = YES;
            break;
        }
        if ([requested containsObject:path]) {
            [requested removeObject:path];
            required = YES;
        }
        if (required) [indexes addIndex:index];
    }
    if (requested.count || scoutRootsPresent.count != scoutRoots.count || !indexes.count || indexes.count >= rows.count) return nil;
    return [indexes copy];
}

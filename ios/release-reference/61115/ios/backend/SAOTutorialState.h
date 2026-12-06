#import <Foundation/Foundation.h>
// Original fetchTutorialAll consumes MAP rows, not an array of cleared IDs.
// Returns nil if legacy ID-only state lacks the original version/step record.
FOUNDATION_EXPORT NSArray * _Nullable SAOOriginalTutorialRows(NSDictionary * _Nullable snapshot);

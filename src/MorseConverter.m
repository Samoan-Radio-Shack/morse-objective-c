#import "MorseConverter.h"

NSString *const MorseErrorDomain = @"MorseErrorDomain";

static NSDictionary *encodeTable = nil;
static NSDictionary *decodeTable = nil;

static NSError *failure(NSString *message) {
    NSDictionary *info = [NSDictionary dictionaryWithObject:message forKey:NSLocalizedDescriptionKey];
    return [NSError errorWithDomain:MorseErrorDomain code:1 userInfo:info];
}

@implementation MorseConverter

+ (void)initialize {
    if (self != [MorseConverter class]) {
        return;
    }
    NSString *pairs[] = {
        // Letters
        @"A", @".-",    @"B", @"-...",  @"C", @"-.-.",  @"D", @"-..",
        @"E", @".",     @"F", @"..-.",  @"G", @"--.",   @"H", @"....",
        @"I", @"..",    @"J", @".---",  @"K", @"-.-",   @"L", @".-..",
        @"M", @"--",    @"N", @"-.",    @"O", @"---",   @"P", @".--.",
        @"Q", @"--.-",  @"R", @".-.",   @"S", @"...",   @"T", @"-",
        @"U", @"..-",   @"V", @"...-",  @"W", @".--",   @"X", @"-..-",
        @"Y", @"-.--",  @"Z", @"--..",
        // Digits
        @"0", @"-----", @"1", @".----", @"2", @"..---", @"3", @"...--",
        @"4", @"....-", @"5", @".....", @"6", @"-....", @"7", @"--...",
        @"8", @"---..", @"9", @"----.",
        // Punctuation
        @".", @".-.-.-", @",", @"--..--", @"?", @"..--..",
        @"!", @"-.-.--", @"-", @"-....-", @"/", @"-..-.",
        @"@", @".--.-.", @"(", @"-.--.",  @")", @"-.--.-",
    };
    NSUInteger count = sizeof(pairs) / sizeof(pairs[0]);
    NSMutableDictionary *encode = [NSMutableDictionary dictionary];
    NSMutableDictionary *decode = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < count; i += 2) {
        [encode setObject:pairs[i + 1] forKey:pairs[i]];
        [decode setObject:pairs[i] forKey:pairs[i + 1]];
    }
    encodeTable = [encode copy];
    decodeTable = [decode copy];
}

+ (NSDictionary *)encodeMap {
    return [[encodeTable copy] autorelease];
}

+ (NSString *)trim:(NSString *)string {
    return [string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

// The non-empty parts of a string split at each run of whitespace.
+ (NSArray *)words:(NSString *)string {
    NSMutableArray *words = [NSMutableArray array];
    NSEnumerator *parts = [[string componentsSeparatedByCharactersInSet:
                            [NSCharacterSet whitespaceAndNewlineCharacterSet]] objectEnumerator];
    NSString *part;
    while ((part = [parts nextObject]) != nil) {
        if ([part length] > 0) {
            [words addObject:part];
        }
    }
    return words;
}

+ (NSString *)encode:(NSString *)text error:(NSError **)error {
    if (text == nil || [[self trim:text] length] == 0) {
        if (error) *error = failure(@"Input text must not be empty.");
        return nil;
    }
    NSArray *words = [self words:[[self trim:text] uppercaseString]];
    NSMutableArray *encoded = [NSMutableArray array];
    NSUInteger w;
    for (w = 0; w < [words count]; w++) {
        NSString *word = [words objectAtIndex:w];
        NSMutableArray *codes = [NSMutableArray array];
        NSUInteger position = 0;
        NSUInteger i = 0;
        while (i < [word length]) {
            // One character as a person sees it, so a letter and its accent stay together.
            NSRange range = [word rangeOfComposedCharacterSequenceAtIndex:i];
            NSString *ch = [word substringWithRange:range];
            position++;
            NSString *code = [encodeTable objectForKey:ch];
            if (code == nil) {
                if (error) {
                    *error = failure([NSString stringWithFormat:
                        @"Unsupported character: '%@' (position %lu in word \"%@\").",
                        ch, (unsigned long)position, word]);
                }
                return nil;
            }
            [codes addObject:code];
            i = NSMaxRange(range);
        }
        [encoded addObject:[codes componentsJoinedByString:@" "]];
    }
    return [encoded componentsJoinedByString:@" / "];
}

+ (NSString *)decode:(NSString *)morse error:(NSError **)error {
    if (morse == nil || [[self trim:morse] length] == 0) {
        if (error) *error = failure(@"Input Morse code must not be empty.");
        return nil;
    }
    NSMutableString *normalised = [NSMutableString stringWithString:[self trim:morse]];
    while ([normalised rangeOfString:@"  "].location != NSNotFound) {
        [normalised replaceOccurrencesOfString:@"  " withString:@" "
                                       options:0 range:NSMakeRange(0, [normalised length])];
    }
    NSMutableArray *decoded = [NSMutableArray array];
    NSEnumerator *words = [[normalised componentsSeparatedByString:@" / "] objectEnumerator];
    NSString *word;
    while ((word = [words nextObject]) != nil) {
        NSMutableString *text = [NSMutableString string];
        NSEnumerator *codes = [[[self trim:word] componentsSeparatedByString:@" "] objectEnumerator];
        NSString *code;
        while ((code = [codes nextObject]) != nil) {
            if ([code length] == 0) {
                continue;
            }
            NSString *ch = [decodeTable objectForKey:code];
            if (ch == nil) {
                if (error) {
                    *error = failure([NSString stringWithFormat:@"Unknown Morse sequence: '%@'.", code]);
                }
                return nil;
            }
            [text appendString:ch];
        }
        [decoded addObject:text];
    }
    return [decoded componentsJoinedByString:@" "];
}

@end

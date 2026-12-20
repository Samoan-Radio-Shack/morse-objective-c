// Converts text to Morse code and back. Letters are separated by one space,
// words by " / ". A port of org.tauasa.apps.morse.MorseConverter.
//
// Written without ARC, literals or blocks, so it builds with Apple's clang and
// with GNUstep's gcc or clang on Linux and Windows.

#import <Foundation/Foundation.h>

extern NSString *const MorseErrorDomain;

@interface MorseConverter : NSObject

// Encodes plain text, or returns nil and sets *error for empty text or a
// character with no code. The error's localizedDescription is the message.
+ (NSString *)encode:(NSString *)text error:(NSError **)error;

// Decodes Morse code, or returns nil and sets *error for empty input or a
// sequence with no character.
+ (NSString *)decode:(NSString *)morse error:(NSError **)error;

// The table, character to code.
+ (NSDictionary *)encodeMap;

// The string without whitespace at either end.
+ (NSString *)trim:(NSString *)string;

@end

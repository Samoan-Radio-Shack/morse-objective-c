// morse: converts text to Morse code and back, and can play it as tones.
// A command-line port of https://github.com/Samoan-Radio-Shack/morse.

#import <Foundation/Foundation.h>
#import "MorseCommand.h"

#ifdef _WIN32
#include <windows.h>
#endif

int main(int argc, const char *argv[]) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
#ifdef _WIN32
    SetConsoleOutputCP(CP_UTF8);
#endif
    NSMutableArray *args = [NSMutableArray array];
    int i;
    for (i = 1; i < argc; i++) {
        NSString *arg = [NSString stringWithUTF8String:argv[i]];
        // Not UTF-8: read it in the system's own encoding instead.
        if (arg == nil) arg = [NSString stringWithCString:argv[i] encoding:[NSString defaultCStringEncoding]];
        [args addObject:arg == nil ? @"" : arg];
    }
    int code = MorseRun(args, YES);
    [pool release];
    return code;
}

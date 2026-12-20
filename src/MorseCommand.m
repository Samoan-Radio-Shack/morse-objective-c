#import "MorseCommand.h"
#import "MorseConverter.h"
#import "MorsePlayer.h"

#include <stdio.h>

static const NSUInteger Width = 56;

static NSString *const Help =
    @"╔══════════════════════════════════════════════════╗\n"
    @"║           Morse Code Converter v1.0.0            ║\n"
    @"╚══════════════════════════════════════════════════╝\n"
    @"\n"
    @"USAGE:\n"
    @"  morse <command> [options] <input>\n"
    @"\n"
    @"COMMANDS:\n"
    @"  encode    Convert plain text to Morse code\n"
    @"  decode    Convert Morse code to plain text\n"
    @"\n"
    @"OPTIONS:\n"
    @"  --play    Play audio tones while printing output\n"
    @"  --help    Show this help message\n"
    @"\n"
    @"MORSE FORMAT:\n"
    @"  . = dot      - = dash\n"
    @"  (space)  = letter separator\n"
    @"  /        = word separator\n"
    @"\n"
    @"EXAMPLES:\n"
    @"  morse encode \"Hello World\"\n"
    @"  morse encode --play \"SOS\"\n"
    @"  morse decode \"... --- ...\"\n"
    @"  morse decode --play \".... . .-.. .-.. --- / .-- --- .-. .-.. -..\"\n"
    @"\n"
    @"SUPPORTED CHARACTERS:\n"
    @"  A-Z, 0-9, and punctuation: . , ? ! - / @ ( )\n";

static void out(NSString *text) {
    fputs([text UTF8String], stdout);
}

static void error(NSString *message) {
    fflush(stdout);
    fprintf(stderr, "ERROR: %s\n", [message UTF8String]);
}

// A line filled with rules to the Java version's width, 56 characters, or 57
// for the last line, which is "└" and 56 rules.
static void rule(NSString *heading) {
    NSMutableString *line = [NSMutableString stringWithString:heading];
    NSUInteger width = [heading hasPrefix:@"└"] ? Width + 1 : Width;
    while ([line length] < width) {
        [line appendString:@"─"];
    }
    out([line stringByAppendingString:@"\n"]);
}

int MorseRun(NSArray *args, BOOL play) {
    if ([args count] == 0) {
        error(@"No command specified.");
        out(@"Run with --help for usage information.\n");
        return 1;
    }
    NSString *first = [args objectAtIndex:0];
    if ([first isEqualToString:@"--help"] || [first isEqualToString:@"-h"]) {
        out(Help);
        return 0;
    }
    NSString *command = [first lowercaseString];
    if ([command isEqualToString:@"gui"]) {
        error(@"morse-objective-c has no GUI. Use 'encode' or 'decode'.");
        return 1;
    }
    BOOL encoding = [command isEqualToString:@"encode"];
    if (!encoding && ![command isEqualToString:@"decode"]) {
        error([NSString stringWithFormat:@"Unknown command: '%@'. Expected 'encode' or 'decode'.", first]);
        return 1;
    }

    BOOL wantsPlay = NO;
    NSMutableArray *words = [NSMutableArray array];
    NSUInteger i;
    for (i = 1; i < [args count]; i++) {
        NSString *arg = [args objectAtIndex:i];
        if ([arg isEqualToString:@"--play"]) {
            wantsPlay = YES;
        } else if ([arg isEqualToString:@"--help"]) {
            out(Help);
            return 0;
        } else {
            [words addObject:arg];
        }
    }
    NSString *input = [MorseConverter trim:[words componentsJoinedByString:@" "]];
    if ([input length] == 0) {
        error(@"No input provided.");
        return 1;
    }

    NSError *failure = nil;
    NSString *output = encoding ? [MorseConverter encode:input error:&failure]
                                : [MorseConverter decode:input error:&failure];
    if (output == nil) {
        error([failure localizedDescription]);
        return 1;
    }
    NSString *morse = encoding ? output : input;

    rule([NSString stringWithFormat:@"┌─ Input (%@) ", encoding ? @"Text" : @"Morse"]);
    out([NSString stringWithFormat:@"│  %@\n", input]);
    rule([NSString stringWithFormat:@"├─ Output (%@) ", encoding ? @"Morse" : @"Text"]);
    out([NSString stringWithFormat:@"│  %@\n", output]);
    rule(@"└─");

    if (wantsPlay) {
        out(@"\n♪ Playing Morse tones...\n");
        fflush(stdout);
        if (play) {
            [MorsePlayer play:morse];
        }
        out(@"♪ Done.\n");
    }
    fflush(stdout);
    return 0;
}

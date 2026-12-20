// The tests: the Java version's MorseConverterTest cases and more, the WAV's
// format and timing, which player each system gets, and the command line's
// output, errors and exit codes. None plays sound. Exits 1 if any fails.

#import <Foundation/Foundation.h>
#import "MorseCommand.h"
#import "MorseConverter.h"
#import "MorsePlayer.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int run = 0;
static int failed = 0;

static void check(BOOL ok, NSString *name) {
    run++;
    if (!ok) {
        failed++;
        fprintf(stderr, "not ok %d - %s\n", run, [name UTF8String]);
    }
}

static void same(NSString *got, NSString *expected, NSString *name) {
    BOOL ok = (got == nil && expected == nil) || [got isEqualToString:expected];
    check(ok, name);
    if (!ok) fprintf(stderr, "#   got: %s\n#   expected: %s\n", [[got description] UTF8String], [expected UTF8String]);
}

static NSString *encodeError(NSString *text) {
    NSError *error = nil;
    NSString *result = [MorseConverter encode:text error:&error];
    return result == nil ? [error localizedDescription] : nil;
}

static NSString *decodeError(NSString *morse) {
    NSError *error = nil;
    NSString *result = [MorseConverter decode:morse error:&error];
    return result == nil ? [error localizedDescription] : nil;
}

static NSString *encode(NSString *text) { return [MorseConverter encode:text error:NULL]; }
static NSString *decode(NSString *morse) { return [MorseConverter decode:morse error:NULL]; }

static void converterTests(void) {
    same(encode(@"A"), @".-", @"a single letter");
    same(encode(@"SOS"), @"... --- ...", @"a word");
    same(encode(@"HI THERE"), @".... .. / - .... . .-. .", @"words are split by \" / \"");
    same(encode(@"a"), @".-", @"lower case is the same as upper");
    same(encode(@"123"), @".---- ..--- ...--", @"digits");
    same(encode(@"."), @".-.-.-", @"punctuation");
    same(encodeError(@"Hello #World"), @"Unsupported character: '#' (position 1 in word \"#WORLD\").",
         @"an unsupported character is refused, naming where it is");
    same(encodeError(@"   "), @"Input text must not be empty.", @"blank text is refused");

    same(decode(@".-"), @"A", @"a single code");
    same(decode(@"... --- ..."), @"SOS", @"a word in Morse");
    same(decode(@".... .. / - .... . .-. ."), @"HI THERE", @"words in Morse");
    same(decode(@".---- ..--- ...--"), @"123", @"digits in Morse");
    same(decodeError(@"..---."), @"Unknown Morse sequence: '..---.'.", @"an unknown code is refused");
    same(decodeError(@""), @"Input Morse code must not be empty.", @"empty Morse is refused");

    same(decode(encode(@"HELLO WORLD")), @"HELLO WORLD", @"a round trip");
    same(decode(encode(@"MEETING AT 3PM")), @"MEETING AT 3PM", @"a round trip with digits");

    same(encode(@"  two\t\n words  "), @"- .-- --- / .-- --- .-. -.. ...", @"any whitespace between words is one break");
    same(decode(@"  ...   ---   ...  /  ..  "), @"SOS I", @"extra spaces in Morse are ignored");
    same(encodeError(@"ñ"), @"Unsupported character: 'Ñ' (position 1 in word \"Ñ\").", @"a letter outside the table is named");

    NSDictionary *map = [MorseConverter encodeMap];
    check([map count] == 45, @"all 45 characters have a code");
    check([[NSSet setWithArray:[map allValues]] count] == 45, @"no two characters share a code");
    NSEnumerator *keys = [map keyEnumerator];
    NSString *ch;
    while ((ch = [keys nextObject]) != nil) {
        same(decode([map objectForKey:ch]), ch, [NSString stringWithFormat:@"%@ round-trips", ch]);
    }
}

static uint32_t little(NSData *data, NSUInteger offset, NSUInteger size) {
    const uint8_t *bytes = [data bytes];
    uint32_t value = 0;
    NSUInteger i;
    for (i = 0; i < size; i++) value |= (uint32_t)bytes[offset + i] << (8 * i);
    return value;
}

// The length of the samples, after checking the header around them.
static NSUInteger dataLength(NSData *wav) {
    const char *bytes = [wav bytes];
    check(memcmp(bytes, "RIFF", 4) == 0 && memcmp(bytes + 8, "WAVEfmt ", 8) == 0, @"a RIFF WAVE file");
    check(little(wav, 16, 4) == 16 && little(wav, 20, 2) == 1 && little(wav, 22, 2) == 1
          && little(wav, 24, 4) == 44100 && little(wav, 28, 4) == 88200
          && little(wav, 32, 2) == 2 && little(wav, 34, 2) == 16, @"16-bit mono PCM at 44.1 kHz");
    check(memcmp(bytes + 36, "data", 4) == 0, @"then the samples");
    NSUInteger length = little(wav, 40, 4);
    check([wav length] == 44 + length, @"the data chunk says how long it is");
    check(little(wav, 4, 4) == 36 + length, @"and so does the RIFF header");
    return length;
}

static NSUInteger ms(NSUInteger milliseconds) { return (NSUInteger)(44100 * milliseconds / 1000.0) * 2; }

static BOOL none(NSString *program) { (void)program; return NO; }
static BOOL aplayAndFfplay(NSString *program) {
    return [program isEqualToString:@"aplay"] || [program isEqualToString:@"ffplay"];
}

static void playerTests(void) {
    check(dataLength([MorsePlayer wavData:@"."]) == ms(60), @"a dot is 60 ms");
    check(dataLength([MorsePlayer wavData:@"-"]) == ms(180), @"a dash is 180 ms");
    check(dataLength([MorsePlayer wavData:@".."]) == 3 * ms(60), @"symbols in a letter are 60 ms apart");
    check(dataLength([MorsePlayer wavData:@". ."]) == 2 * ms(60) + ms(180), @"letters are 180 ms apart");
    check(dataLength([MorsePlayer wavData:@". / ."]) == 2 * ms(60) + ms(420), @"words are 420 ms apart");

    NSData *dot = [MorsePlayer wavData:@"."];
    const int16_t *samples = (const int16_t *)((const char *)[dot bytes] + 44);
    NSUInteger count = ([dot length] - 44) / 2, i;
    int max = 0;
    for (i = 0; i < count; i++) if (abs(samples[i]) > max) max = abs(samples[i]);
    check(samples[0] == 0, @"a tone starts silent, so it does not click");
    check(max > 16000 && max <= 16384, @"and peaks at about half of full scale");

    NSData *gap = [MorsePlayer wavData:@". ."];
    const char *silence = (const char *)[gap bytes] + 44 + ms(60);
    BOOL quiet = YES;
    for (i = 0; i < ms(180); i++) if (silence[i] != 0) quiet = NO;
    check(quiet, @"a gap is silent");

    same([[MorsePlayer playerCommandForFile:@"x.wav" platform:@"darwin" exists:none] componentsJoinedByString:@" "],
         @"afplay x.wav", @"macOS plays with afplay");
    same([[MorsePlayer playerCommandForFile:@"x.wav" platform:@"linux" exists:aplayAndFfplay]
          componentsJoinedByString:@" "], @"aplay -q x.wav", @"Linux plays with the first player it finds");
    check([MorsePlayer playerCommandForFile:@"x.wav" platform:@"linux" exists:none] == nil,
          @"and with none, there is no command");
}

// Runs the command with these arguments, capturing what it prints.
static int runCommand(NSArray *args, NSString **outText, NSString **errText) {
    fflush(stdout);
    fflush(stderr);
    FILE *outFile = tmpfile(), *errFile = tmpfile();
    int savedOut = dup(fileno(stdout)), savedErr = dup(fileno(stderr));
    dup2(fileno(outFile), fileno(stdout));
    dup2(fileno(errFile), fileno(stderr));
    int code = MorseRun(args, NO);
    fflush(stdout);
    fflush(stderr);
    dup2(savedOut, fileno(stdout));
    dup2(savedErr, fileno(stderr));
    close(savedOut);
    close(savedErr);
    FILE *files[2] = { outFile, errFile };
    NSString **texts[2] = { outText, errText };
    int f;
    for (f = 0; f < 2; f++) {
        NSMutableData *data = [NSMutableData data];
        char buffer[4096];
        size_t n;
        rewind(files[f]);
        while ((n = fread(buffer, 1, sizeof buffer, files[f])) > 0) [data appendBytes:buffer length:n];
        fclose(files[f]);
        NSString *text = [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
        *texts[f] = [text stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"];
    }
    return code;
}

static NSArray *list(id first, ...) {
    NSMutableArray *items = [NSMutableArray array];
    va_list rest;
    va_start(rest, first);
    id item;
    for (item = first; item != nil; item = va_arg(rest, id)) [items addObject:item];
    va_end(rest);
    return items;
}

static void commandTests(void) {
    NSString *out = nil, *err = nil;
    int code = runCommand(list(@"encode", @"Hello", @"World", nil), &out, &err);
    check(code == 0, @"encode succeeds");
    same(out, @"┌─ Input (Text) ────────────────────────────────────────\n"
              @"│  Hello World\n"
              @"├─ Output (Morse) ──────────────────────────────────────\n"
              @"│  .... . .-.. .-.. --- / .-- --- .-. .-.. -..\n"
              @"└────────────────────────────────────────────────────────\n",
         @"and prints the Java version's frame, the words joined");
    same(err, @"", @"with nothing on stderr");

    code = runCommand(list(@"DECODE", @"-- --- .-. ... .", @"--play", nil), &out, &err);
    check(code == 0, @"the command is not case-sensitive");
    same(out, @"┌─ Input (Morse) ───────────────────────────────────────\n"
              @"│  -- --- .-. ... .\n"
              @"├─ Output (Text) ───────────────────────────────────────\n"
              @"│  MORSE\n"
              @"└────────────────────────────────────────────────────────\n"
              @"\n♪ Playing Morse tones...\n♪ Done.\n",
         @"decode prints the text, and --play says it plays");

    code = runCommand(list(@"decode", @"..---.", nil), &out, &err);
    check(code == 1, @"an unknown code fails");
    same(out, @"", @"printing nothing");
    same(err, @"ERROR: Unknown Morse sequence: '..---.'.\n", @"and naming the code");

    code = runCommand([NSArray array], &out, &err);
    check(code == 1, @"no command fails");
    same(err, @"ERROR: No command specified.\n", @"saying so");
    same(out, @"Run with --help for usage information.\n", @"and pointing at --help");

    code = runCommand(list(@"translate", @"x", nil), &out, &err);
    check(code == 1, @"an unknown command fails");
    same(err, @"ERROR: Unknown command: 'translate'. Expected 'encode' or 'decode'.\n", @"naming the two there are");

    code = runCommand(list(@"gui", nil), &out, &err);
    check(code == 1, @"gui fails");
    same(err, @"ERROR: morse-objective-c has no GUI. Use 'encode' or 'decode'.\n", @"saying there is no GUI");

    code = runCommand(list(@"encode", @"--play", nil), &out, &err);
    check(code == 1, @"no input fails");
    same(err, @"ERROR: No input provided.\n", @"saying so");

    NSArray *helps = list(list(@"--help", nil), list(@"-h", nil), list(@"encode", @"--help", @"x", nil), nil);
    NSUInteger i;
    for (i = 0; i < [helps count]; i++) {
        code = runCommand([helps objectAtIndex:i], &out, &err);
        check(code == 0, @"help succeeds");
        check([out rangeOfString:@"USAGE:\n  morse <command> [options] <input>\n"].location != NSNotFound,
              @"and prints the help");
    }
}

int main(void) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    converterTests();
    playerTests();
    commandTests();
    printf("%d tests, %d failed\n", run, failed);
    [pool release];
    return failed == 0 ? 0 : 1;
}

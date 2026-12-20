#import "MorsePlayer.h"
#import "MorseConverter.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>

#ifdef _WIN32
#include <windows.h>
#include <mmsystem.h>
#else
#include <spawn.h>
#include <sys/wait.h>
#include <unistd.h>
extern char **environ;
#endif

enum {
    SampleRate = 44100,
    Frequency = 700,
    DotMs = 60,
    DashMs = DotMs * 3,
    SymbolGapMs = DotMs,
    LetterGapMs = DotMs * 3,
    WordGapMs = DotMs * 7,
    RampMs = 10,
};
static const double Amplitude = 0.5;

static NSUInteger samples(NSUInteger ms) {
    return (NSUInteger)(SampleRate * ms / 1000.0);
}

static void appendSample(NSMutableData *data, int16_t value) {
    uint8_t bytes[2] = { (uint8_t)(value & 0xFF), (uint8_t)((value >> 8) & 0xFF) };
    [data appendBytes:bytes length:2];
}

static void appendTone(NSMutableData *data, NSUInteger ms) {
    NSUInteger total = samples(ms);
    NSUInteger ramp = samples(RampMs);
    NSUInteger i;
    for (i = 0; i < total; i++) {
        double envelope = 1.0;
        if (i < ramp) {
            envelope = (double)i / ramp;
        } else if (i > total - ramp) {
            envelope = (double)(total - i) / ramp;
        }
        double value = Amplitude * envelope * sin(2 * M_PI * Frequency * (double)i / SampleRate);
        appendSample(data, (int16_t)(value * 32767));
    }
}

static void appendSilence(NSMutableData *data, NSUInteger ms) {
    [data increaseLengthBy:samples(ms) * 2];
}

static void appendLittleEndian(NSMutableData *data, uint32_t value, int size) {
    int i;
    for (i = 0; i < size; i++) {
        uint8_t byte = (uint8_t)((value >> (8 * i)) & 0xFF);
        [data appendBytes:&byte length:1];
    }
}

#ifndef _WIN32
static BOOL onPath(NSString *program) {
    const char *path = getenv("PATH");
    if (path == NULL) {
        return NO;
    }
    NSEnumerator *dirs = [[[NSString stringWithUTF8String:path] componentsSeparatedByString:@":"] objectEnumerator];
    NSString *dir;
    while ((dir = [dirs nextObject]) != nil) {
        NSString *candidate = [dir stringByAppendingPathComponent:program];
        if ([dir length] > 0 && access([candidate fileSystemRepresentation], X_OK) == 0) {
            return YES;
        }
    }
    return NO;
}
#endif

@implementation MorsePlayer

+ (NSData *)wavData:(NSString *)morse {
    NSMutableData *pcm = [NSMutableData data];
    NSArray *words = [morse componentsSeparatedByString:@" / "];
    NSUInteger w, l, s;
    for (w = 0; w < [words count]; w++) {
        if (w > 0) appendSilence(pcm, WordGapMs);
        NSArray *letters = [[MorseConverter trim:[words objectAtIndex:w]] componentsSeparatedByString:@" "];
        for (l = 0; l < [letters count]; l++) {
            if (l > 0) appendSilence(pcm, LetterGapMs);
            NSString *code = [letters objectAtIndex:l];
            for (s = 0; s < [code length]; s++) {
                if (s > 0) appendSilence(pcm, SymbolGapMs);
                unichar symbol = [code characterAtIndex:s];
                if (symbol == '.') appendTone(pcm, DotMs);
                else if (symbol == '-') appendTone(pcm, DashMs);
            }
        }
    }

    NSMutableData *wav = [NSMutableData data];
    [wav appendBytes:"RIFF" length:4];
    appendLittleEndian(wav, (uint32_t)(36 + [pcm length]), 4);
    [wav appendBytes:"WAVEfmt " length:8];
    appendLittleEndian(wav, 16, 4);
    appendLittleEndian(wav, 1, 2);              // PCM
    appendLittleEndian(wav, 1, 2);              // mono
    appendLittleEndian(wav, SampleRate, 4);
    appendLittleEndian(wav, SampleRate * 2, 4); // bytes a second
    appendLittleEndian(wav, 2, 2);              // bytes a sample
    appendLittleEndian(wav, 16, 2);             // bits a sample
    [wav appendBytes:"data" length:4];
    appendLittleEndian(wav, (uint32_t)[pcm length], 4);
    [wav appendData:pcm];
    return wav;
}

+ (NSArray *)playerCommandForFile:(NSString *)path
                         platform:(NSString *)platform
                           exists:(BOOL (*)(NSString *program))exists {
    if ([platform isEqualToString:@"darwin"]) {
        return [NSArray arrayWithObjects:@"afplay", path, nil];
    }
    if (exists(@"paplay")) return [NSArray arrayWithObjects:@"paplay", path, nil];
    if (exists(@"pw-play")) return [NSArray arrayWithObjects:@"pw-play", path, nil];
    if (exists(@"aplay")) return [NSArray arrayWithObjects:@"aplay", @"-q", path, nil];
    if (exists(@"play")) return [NSArray arrayWithObjects:@"play", @"-q", path, nil];
    if (exists(@"ffplay")) {
        return [NSArray arrayWithObjects:@"ffplay", @"-nodisp", @"-autoexit", @"-loglevel", @"quiet", path, nil];
    }
    return nil;
}

+ (BOOL)play:(NSString *)morse {
    NSString *name = [NSString stringWithFormat:@"morse-%d-%lu.wav", (int)getpid(),
                      (unsigned long)[[NSDate date] timeIntervalSince1970]];
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:name];
    if (![[self wavData:morse] writeToFile:path atomically:NO]) {
        fprintf(stderr, "Warning: Audio unavailable (couldn't write %s). --play will be skipped.\n",
                [path fileSystemRepresentation]);
        return NO;
    }
    BOOL played = NO;
#ifdef _WIN32
    played = PlaySoundW((LPCWSTR)[path cStringUsingEncoding:NSUnicodeStringEncoding], NULL,
                        SND_FILENAME | SND_SYNC | SND_NODEFAULT);
    if (!played) {
        fprintf(stderr, "Warning: Audio unavailable (PlaySound failed). --play will be skipped.\n");
    }
#else
#ifdef __APPLE__
    NSString *platform = @"darwin";
#else
    NSString *platform = @"other";
#endif
    NSArray *command = [self playerCommandForFile:path platform:platform exists:onPath];
    if (command == nil) {
        fprintf(stderr, "Warning: No audio player found (tried paplay, pw-play, aplay, play and ffplay). "
                        "--play will be skipped.\n");
    } else {
        NSUInteger count = [command count];
        char **argv = calloc(count + 1, sizeof(char *));
        NSUInteger i;
        for (i = 0; i < count; i++) {
            argv[i] = (char *)[[command objectAtIndex:i] UTF8String];
        }
        pid_t pid;
        int status = 0;
        if (posix_spawnp(&pid, argv[0], NULL, NULL, argv, environ) == 0
            && waitpid(pid, &status, 0) == pid && WIFEXITED(status) && WEXITSTATUS(status) == 0) {
            played = YES;
        } else {
            fprintf(stderr, "Warning: Audio unavailable (%s didn't play the tones). --play will be skipped.\n",
                    argv[0]);
        }
        free(argv);
    }
#endif
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
    return played;
}

@end

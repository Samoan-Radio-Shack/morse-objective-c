// Plays Morse code as a 700 Hz tone at about 20 words a minute. It writes the
// tones to a temporary WAV file and plays it: with afplay on macOS, with the
// Windows PlaySound call on Windows, and with the first of paplay, pw-play,
// aplay, play or ffplay found on Linux and other systems.
// A port of org.tauasa.apps.morse.MorsePlayer.

#import <Foundation/Foundation.h>

@interface MorsePlayer : NSObject

// A whole WAV file, header and 16-bit mono samples at 44.1 kHz, for a Morse string.
+ (NSData *)wavData:(NSString *)morse;

// The program and arguments that play a WAV file on a system other than
// Windows, or nil when there's none. "darwin" means macOS; anything else
// looks for a player with the given test.
+ (NSArray *)playerCommandForFile:(NSString *)path
                         platform:(NSString *)platform
                           exists:(BOOL (*)(NSString *program))exists;

// Plays a Morse string and waits until it ends. Returns NO, with a warning on
// standard error, when there's no way to play it.
+ (BOOL)play:(NSString *)morse;

@end

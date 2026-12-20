// The command line: reads the arguments, prints the frame or an error, and
// returns the exit code. Kept apart from main so the tests can call it.

#import <Foundation/Foundation.h>

// Runs the command with these arguments, the program's name left out. With
// play NO, --play prints its lines but plays nothing, for the tests.
int MorseRun(NSArray *args, BOOL play);

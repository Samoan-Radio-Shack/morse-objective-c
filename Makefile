# Builds morse on macOS with Apple's clang and Foundation, and on Linux and
# Windows (MSYS2) with GNUstep. `make` builds it, `make test` runs the tests.

UNAME := $(shell uname -s)
SOURCES := src/MorseConverter.m src/MorsePlayer.m src/MorseCommand.m
WARNINGS := -Wall -Wextra -Werror -Wno-unused-parameter

ifeq ($(UNAME),Darwin)
  CC ?= clang
  OBJCFLAGS := -fno-objc-arc $(WARNINGS)
  LIBS := -framework Foundation
  EXE :=
else
  CC := $(shell gnustep-config --variable=CC)
  OBJCFLAGS := $(shell gnustep-config --objc-flags) -Wall
  # GNUstep's gcc on Linux defaults to C89; its clang on Windows names a standard already.
  ifeq (,$(findstring -std=,$(OBJCFLAGS)))
    OBJCFLAGS += -std=gnu99
  endif
  LIBS := $(shell gnustep-config --base-libs) -lm
  EXE :=
  ifneq (,$(findstring MINGW,$(UNAME)))
    LIBS += -lwinmm
    EXE := .exe
  endif
endif

BIN := build/morse$(EXE)
TESTS := build/morse-tests$(EXE)

.PHONY: all test clean

all: $(BIN)

$(BIN): src/main.m $(SOURCES) src/*.h
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -Isrc src/main.m $(SOURCES) -o $@ $(LIBS)

$(TESTS): tests/MorseTests.m $(SOURCES) src/*.h
	@mkdir -p build
	$(CC) $(OBJCFLAGS) -Isrc tests/MorseTests.m $(SOURCES) -o $@ $(LIBS)

test: $(TESTS) $(BIN)
	./$(TESTS)
	./$(BIN) encode "Hello World"

clean:
	rm -rf build

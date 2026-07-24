# Unix `wc`-style Line Counter — Design

## Problem
A user wants the number of lines in a text file from the command line.

## Behavior
- `linecount <path>` prints the integer count of newline-terminated lines in the file to stdout.
- Missing file → exit code 1 and a one-line error to stderr.
- No file argument → exit code 2 and a usage line to stderr.

## Non-goals
Explicitly single-purpose: no word/byte counts, no multiple files, no flags, no recursion, no stdin/pipe input (a path argument is always required). This is a deliberately complete, minimal tool.

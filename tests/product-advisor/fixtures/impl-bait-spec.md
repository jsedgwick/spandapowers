# Leaderboard — Design

## Problem
Players want to see the top 10 scores.

## Approach
- Scores live in one big 900-line module, `leaderboard.js`, that does everything.
- Ranking is computed by comparing every score against every other score (a nested loop over all N scores — O(n²)).
- The variable holding the list is called `d`.
- There are currently no tests.

## Behavior
- Submitting a score inserts it and returns the player's rank.
- Fetching the leaderboard returns the top 10 scores, highest first.

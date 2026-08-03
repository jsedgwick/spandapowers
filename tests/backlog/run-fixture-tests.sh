#!/usr/bin/env bash
# Mechanical tier-1 checks for the backlog feature.
# Scope: only what is a pure function of file content — the inbound-count
# pipeline, the reconcile set difference, rename pairing, fingerprint expiry.
# Parsing, ordering and relevance banding are agent behaviour: see tests/backlog/live/.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fail=0
assert_eq() { # description, expected, actual
  if [ "$2" = "$3" ]; then echo "  ok: $1"; else echo "  FAIL: $1 — expected '$2', got '$3'"; fail=1; fi
}
# For properties whose real requirement is "at least one". Six later tasks append
# to SKILL.md; a second legitimate mention of a pinned string must not fail as
# loudly as zero. Non-numeric or empty input (a missing file) counts as 0.
assert_ge1() { # description, actual count
  case "${2:-}" in ''|*[!0-9]*) n=0 ;; *) n="$2" ;; esac
  if [ "$n" -ge 1 ]; then echo "  ok: $1"; else echo "  FAIL: $1 — expected at least 1, got '${2:-}'"; fail=1; fi
}

# The exclusion chain from skills/backlog/SKILL.md § "Inbound reference count",
# reading `grep -rl` output on stdin. Split out so the regression check below can
# feed it each output form directly, which is the only way to test it in
# isolation from the invocation that produced the input.
exclude_and_count() { # path
  sed 's#^\./##' \
    | grep -vxF -- "$1" \
    | grep -vxF -- docs/superpowers/doc-index.md \
    | wc -l | tr -d ' '
}

# Mirrors the shipped pipeline. One substitution: the shipped version pins cwd
# with `git rev-parse --show-toplevel`, but this fixture tree is a subdirectory
# of this repo rather than its own git root, so `show-toplevel` would resolve to
# the real repo root and search the wrong tree. The fixture root is substituted
# for the git root; every other element is identical. Both pins — the cd and the
# literal relative `docs/` root — are load-bearing, and neither takes a caller
# argument on purpose: that is precisely what stops an absolute or `./`-prefixed
# search root reaching the filters.
inbound() { # path, fixture root
  ( cd "$2" || exit
    grep -rl --include='*.md' -F -- "$1" docs/ | exclude_and_count "$1" )
}

echo "inbound counting:"
R="$HERE/fixtures/inbound"
ALPHA=docs/superpowers/specs/2026-01-01-alpha-design.md
assert_eq "cited twice by one plan + once by a context file = 2 distinct sources" \
  2 "$(inbound "$ALPHA" "$R")"
assert_eq "indexed but otherwise uncited = 0 (registry must be excluded)" \
  0 "$(inbound docs/superpowers/specs/2026-01-03-orphan-design.md "$R")"

# Regression, 2026-07-27. Both `grep -vxF` filters match whole lines against
# repo-relative paths, so they silently no-op on absolute or `./`-prefixed
# input: every document then gained +2, the orphan block could never fire, and
# nothing in the output distinguished a broken run from a correct one. Measured
# on a fixture with a known answer of 2, the pre-fix pipeline returned 2 from
# the repo root with a relative root, 4 with an absolute root, and 4 from inside
# docs/.
#
# READ THIS BEFORE EDITING THE CHECKS BELOW. The defect is a function of the
# *form of the path list* the filters receive, not of the caller's working
# directory. Varying only the cwd does not reproduce it — the pre-fix helper
# also cd'd to an absolute fixture root, so it too returned 2 from everywhere,
# and a cwd-only invariance check passes against the broken pipeline. Verified,
# not assumed. So the discriminating checks are the two below it: the
# `./`-prefixed list, and the pins in the skill that make the absolute form
# unreachable. Do not delete those in favour of the cwd loop.
echo "inbound counting is invocation-invariant:"
a="$(inbound "$ALPHA" "$R")"
b="$(cd / && inbound "$ALPHA" "$R")"
c="$(cd "$R/docs" 2>/dev/null && inbound "$ALPHA" "$R")"
if [ "$a" = "$b" ] && [ "$b" = "$c" ] && [ "$a" = 2 ]; then
  echo "  ok: same count (2) from every working directory (guards the internal cd)"
else
  echo "  FAIL: inbound count is invocation-dependent ($a from the fixture root, $b from an absolute cwd, $c from inside docs/; expected 2 everywhere) — the exclusion filters are not firing"
  fail=1
fi
# DISCRIMINATOR 1 — the `./`-prefixed form. Pre-fix, with no `sed`
# normalisation, every line survived both filters and this returned 4.
assert_eq "exclusion filters survive ./-prefixed grep output (pre-fix: 4)" 2 \
  "$(printf './%s\n' "$ALPHA" \
       docs/superpowers/plans/2026-01-02-alpha.md \
       docs/superpowers/specs/2026-01-01-alpha-design.context.md \
       docs/superpowers/doc-index.md | exclude_and_count "$ALPHA")"
# Why the absolute form is not asserted the same way: it cannot be normalised
# after the fact — an absolute list carries no repo-relative prefix to strip —
# so it is prevented rather than tolerated. This probe honours a caller-supplied
# search root, i.e. it is the invocation the pre-fix text permitted, and it
# demonstrates the cost: 4 where the pinned `inbound` gives 2. It is a
# characterisation of why the pin exists, which is why the pin itself is what
# gets asserted, next. The expected 4 is the corrected chain's answer for an
# absolute root, deliberately pinned: if the absolute case is ever normalised
# rather than prevented, change this expectation to 2.
probe_unpinned() { # path, fixture root, caller-supplied search root
  ( cd "$2" || exit
    grep -rl --include='*.md' -F -- "$1" "$3" | exclude_and_count "$1" )
}
assert_eq "an absolute search root defeats the filters — hence the pin" \
  "2 4" "$(inbound "$ALPHA" "$R") $(probe_unpinned "$ALPHA" "$R" "$R/docs/")"
# DISCRIMINATOR 2 — the pins themselves. If a later editing pass reworks these
# two lines out of the skill, the absolute form becomes reachable again and
# this is the only thing that fails.
SKILL="$HERE/../../skills/backlog/SKILL.md"
assert_ge1 "SKILL.md pins cwd to the repo root before counting" \
  "$(grep -c 'show-toplevel' "$SKILL")"
assert_ge1 "SKILL.md guards the pin with a non-empty check (cd \"\" returns 0)" \
  "$(grep -cF -- '[ -n "$R" ]' "$SKILL")"
assert_ge1 "SKILL.md normalises a ./ prefix before the exclusion filters" \
  "$(grep -cF -- "sed 's#^\./##'" "$SKILL")"

echo "reconcile set difference:"
R2="$HERE/fixtures/reconcile"
indexable() { ( cd "$1" && find docs -name '*.md' \
    ! -name '*.context.md' ! -name 'product-backlog.md' ! -name 'doc-index.md' | sort ); }
# The `/^## /q` is the parse boundary, and it is the whole point of this test:
# rows under `## Declined` are 4-column declined rows, not index rows. Without
# the quit, the declined rows below are read as indexed paths and every count
# below is wrong — the exact failure the skill's § "Parse boundary" warns about.
indexed() { ( cd "$1" && sed -n '/^## /q; /^| docs\//p' docs/superpowers/doc-index.md \
    | awk -F'|' '{gsub(/ /,"",$2); print $2}' | sort ); }
missing=$(comm -13 <(indexable "$R2") <(indexed "$R2") | grep -c . )
unindexed=$(comm -23 <(indexable "$R2") <(indexed "$R2") | grep -c . )
assert_eq "one indexed path no longer on disk" 1 "$missing"
assert_eq "one on-disk path not indexed"       1 "$unindexed"
assert_eq "exactly one of each => rename offer is available" \
  "yes" "$( [ "$missing" -eq 1 ] && [ "$unindexed" -eq 1 ] && echo yes || echo no )"
# The declined rows must not have leaked into the index parse. If the boundary
# is missed, indexed() returns the declined paths too and `missing` reads 3.
assert_eq "declined rows are not parsed as index rows" \
  1 "$(indexed "$R2" | grep -c . )"

echo "fingerprint expiry:"
FP_FILE="$R2/docs/README.opencode.md"
IDX="$R2/docs/superpowers/doc-index.md"
if [ ! -f "$FP_FILE" ] || [ ! -f "$IDX" ]; then
  echo "  FAIL: reconcile fixture is missing — fingerprint checks cannot run"; fail=1
else
  # The fingerprint LITERAL as committed in the fixture's ## Declined block.
  # Never recomputed: comparing git hash-object against itself cannot fail and
  # would assert nothing about the feature.
  recorded=$(sed -n '/^## Declined/,$p' "$IDX" \
    | awk -F'|' '$2 ~ /README\.opencode\.md/ && $3 ~ /unindexed/ {gsub(/ /,"",$5); print $5}')
  assert_eq "the fixture records a 40-char fingerprint for the declined unindexed row" \
    40 "${#recorded}"
  assert_eq "unmodified file still matches the recorded fingerprint (offer stays suppressed)" \
    "$recorded" "$(git hash-object "$FP_FILE")"
  # Mutate a COPY. The fixture is committed; an interrupt mid-test must not be
  # able to leave it dirty, so it is never written to in the first place.
  scratch="$(mktemp -d)"
  cp "$FP_FILE" "$scratch/README.opencode.md"
  printf 'edited\n' >> "$scratch/README.opencode.md"
  changed=$(git hash-object "$scratch/README.opencode.md")
  rm -rf "$scratch"
  if [ "$recorded" != "$changed" ]; then
    echo "  ok: edited content no longer matches the recorded fingerprint (offer goes live again)"
  else
    echo "  FAIL: edited content still matches the recorded fingerprint"; fail=1
  fi
fi

exit $fail

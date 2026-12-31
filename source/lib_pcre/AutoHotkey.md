# PCRE 8.45 with machine code (JIT)

`source/lib_pcre/pcre` is PCRE 8.45 (the last release of PCRE 1, from its project's archive, SHA-256 of `pcre-8.45.tar.bz2`: 4dae6fdcd2bb0bb6c37b5f97c33c2be954da743985369cddac3546e3218bffb8) instead of upstream's 8.30, with its JIT
compiler (`SUPPORT_JIT`, `sljit/`: only the x86 files). About 190 KB more per program. A search without a match takes 1/6 of the time, replacing about 1/3.
- **The interpreted search is the reference: a pattern becomes machine code only if the result is the same.** `get_compiled_regex()` calls `pcre_study()` at the third use of a pattern
  (`AUTO_STUDY_USES`) or at once with option `S`. `RegExExec()` repeats a search interpreted if the machine code's 32 KB of stack aren't enough.
- `pcre_study()` does nothing for patterns with `PCRE_NOOPTIMIZE` (set by the compiler of the pattern): a group which refers to itself, verbs except `(*FAIL)`, callouts, `\C`, `(*LIMIT_MATCH)`. The JIT compiler
  refuses (`check_opcode_types`): groups in atomic groups and assertions, possessive groups, nested recursion. PCRE gives different results there, or crashed.
- Bugs of PCRE 8.45 fixed: `\k<name>` with duplicate names compared without case; the search for the first characters found the LF of a CRLF; `(?!$)` with several kinds of line ends;
  `(*SKIP:name)` without such a mark took forever; the automatic change of a repeated item to a possessive one, where the next item can match the same character
  (`\R?\s`, `\h?\S`, `\S*\v`; `autoposstab`) or follows an optional group in an atomic one (`\w+(?:-)?+c`); the minimum length of a reference to several groups with one number (`(?|(ab)|(c))\1`); the first use by two threads at once; half characters (surrogates) in the text could cause an endless loop.
- Changes for AutoHotkey as before: `(?CNumber:Function)`, names which begin with a digit, `pcre_get_first_set()`, only the ends of a text are checked for half characters. The compiled pattern has PCRE's own format: the
  length of a callout's function name is in the upper byte of its number, and `RegExCallout()` reads the name from the pattern. All changes are marked `AutoHotkey`.
- `regex.cpp`: half characters in a pattern are replaced (`FixSurrogates`), since PCRE can hang while compiling them; `\K` in a lookahead gives an empty match at the start (upstream reads
  invalid memory); a callout can use the same pattern.
- Tests: `tests/regex_jit.ahk` (random patterns; earlier crashes), `tests/regex_docs.ahk` (what the help describes, results of 8.30). PCRE itself was tested in C without AutoHotkey: its own test suite (the only differences are the patterns above which don't become
  machine code), and random patterns, interpreted against machine code, 64 and 32 bit, also with the AddressSanitizer.

The license is in `source/lib_pcre/LICENCE` and in the PCRE section of `license.txt`.

## Differences from PCRE 8.30 (AutoHotkey v2.0.36)

Found by comparing about 4,400 chosen cases, all pairs of about 40 items with `?`, `*` and `+`, and random patterns with the official program. Everything else gave the same position, length,
groups, replacement and error.

Other results for normal text:

| Pattern | v2.0.36 | Now |
|---|---|---|
| `\s`, `[\s]`, `\S` | a vertical tab (`Chr(11)`) is not a space | it is one, as in Perl |
| `\s*\R`, `\s+\R` in ``"a`r`n"`` | no match, `\s` keeps the line end | matches |
| `\h*\S`, `\S*\h`, `\S*\v` | no match if a character belongs to both (NBSP, NEL, LS, PS) | matches |
| `\X` | CR and LF are two; Hangul syllables, flags, some vowel signs and zero width joiners are split | one each |
| `i)` | a letter has one other case | all cases: `k` K (Kelvin), `s` `ſ`, `ß` `ẞ`, `å` Å (Angstrom), `µ` `μ`, `σ` `ς` and other Greek letters, `Ǆ` `ǅ`; also in `[...]` and `\1` |
| `i)İ`, `i)ı` | match `i` and `I` | don't |
| `i)k+\p{Lu}`, `i)é+\p{Lu}` in `kK`, `éÉ` | no match | matches |
| `\p{...}`, `(*UCP)\w` | Unicode 6.0 | Unicode 7.0: newer characters such as U+20BD (ruble sign); `ª` and `º` are `\p{Lo}`, U+180E is `\p{Cf}` |
| `(*UCP)\s`, `\p{Xsp}` | without U+0085 | with it |

Accepted now:

| Pattern | Before | Now |
|---|---|---|
| `(?C)`, `(?C1)` | error "Invalid callout" | calls `pcre_callout`, as documented |
| `\8`, `\9` | error | the digit |
| `\o{101}` | matched the text `o` 101 times | octal character code |
| `[[:<:]]`, `[[:>:]]` | error | start and end of a word |
| `x)a+ ?`, `x)a+ +` | error | spaces and comments are allowed in front of `?` and `+` |
| `x)` and a vertical tab | matched literally | ignored like a space |
| `(*UTF)`, `(*LIMIT_MATCH=n)`, `(*LIMIT_RECURSION=n)`, `(*NO_AUTO_POSSESS)`, `\p{Xuc}` | error | accepted |
| `(1+(?1))` | error "could loop" in some cases | accepted, never matches |

An error now:

| Pattern | Before | Now |
|---|---|---|
| `[a-\d]` | `a`, `-` or a digit | "invalid range in character class"; write `[a\d-]` |
| `\x{`, `\x{}`, `\o{}` | matched something else | error |

Rare:

| Pattern | Before | Now |
|---|---|---|
| `(?=a\K)`, `(?=ab\K)a` | length -1, and RegExReplace crashed | an empty match |
| `\S*?\s{0}` | matched one character | matches as little as possible: nothing |
| `((?:b?)*)*`, `((a?)*)*` | the group has the text of the round before the last | it is empty, as the last round was |
| `(\w*?)*+`, `(|a)++` in RegExReplace | matches again at the same position | a possessive group isn't entered again |
| `((.\K)++)` | `\K` ignored | `\K` works |
| `(x)|((*ACCEPT))` | groups with invalid positions | empty groups |
| `(((*COMMIT)))*+\p{L}`, `(((*ACCEPT)))++b`, `iJ)` with `\k<n>` and an unset group | | verbs in repeated groups and references to several groups with one name differ |
| `((())(?5))` and similar | "PCRE execution error. -26" | no match |
| Half characters (surrogates without their pair) | | `.` takes the following character too; `[...]` with one is an "execution error" |

Error texts: "(*VERB) not recognized or malformed" (was "not recognized"), other offsets, and a missing callout function is reported as `pcre_callout` instead of `C1`.

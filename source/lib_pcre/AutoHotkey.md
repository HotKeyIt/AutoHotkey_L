# PCRE 8.45 with machine code (JIT)

`source/lib_pcre/pcre` is PCRE 8.45 (the last release of PCRE 1, from its project's archive, SHA-256 of `pcre-8.45.tar.bz2`: 4dae6fdcd2bb0bb6c37b5f97c33c2be954da743985369cddac3546e3218bffb8) instead of upstream's 8.30, with its JIT
compiler (`SUPPORT_JIT`, `sljit/`: only the x86 files). About 190 KB more per program. A search without a match takes 1/6 of the time, replacing about 1/3.
- **The interpreted search is the reference: a pattern becomes machine code only if the result is the same.** `get_compiled_regex()` calls `pcre_study()` at the third use of a pattern
  (`AUTO_STUDY_USES`) or at once with option `S`. `RegExExec()` repeats a search interpreted if the machine code's 32 KB of stack aren't enough.
- `pcre_study()` does nothing for patterns with `PCRE_NOOPTIMIZE` (set by the compiler of the pattern): a group which refers to itself, verbs except `(*FAIL)`, callouts, `\C`. The JIT compiler
  refuses (`check_opcode_types`): groups in atomic groups and assertions, possessive groups, nested recursion. PCRE gives different results there, or crashed.
- Bugs of PCRE 8.45 fixed: `\k<name>` with duplicate names compared without case; the search for the first characters found the LF of a CRLF; `(?!$)` with several kinds of line ends;
  `(*SKIP:name)` without such a mark took forever; the first use by two threads at once; half characters (surrogates) in the text could cause an endless loop.
- Changes for AutoHotkey as before: `(?CNumber:Function)`, names which begin with a digit, `pcre_get_first_set()`, only the ends of a text are checked for half characters. The compiled pattern has PCRE's own format: the
  length of a callout's function name is in the upper byte of its number, and `RegExCallout()` reads the name from the pattern. All changes are marked `AutoHotkey`.
- `regex.cpp`: half characters in a pattern are replaced (`FixSurrogates`), since PCRE can hang while compiling them; `\K` in a lookahead gives an empty match at the start (upstream reads
  invalid memory); a callout can use the same pattern.
- Different from 8.30: `\s` matches a vertical tab (as in Perl), `i)k` and `i)s` also match the Kelvin sign and the long s, `\o{}`, `\8`, `(*UTF)` are accepted, `\X` takes a CRLF as one, with option x a space is allowed within a quantifier (`a+ ?`), and a repeated group whose last round matches nothing is empty (`((?:b?)*)*`; a bug of 8.30). Halves of characters are undefined.
- Tests: `tests/regex_jit.ahk` (random patterns; earlier crashes), `tests/regex_docs.ahk` (what the help describes, results of 8.30). PCRE itself was tested in C without AutoHotkey: its own test suite (the only differences are the patterns above which don't become
  machine code), and random patterns, interpreted against machine code, 64 and 32 bit, also with the AddressSanitizer.

The license is in `source/lib_pcre/LICENCE` and in the PCRE section of `license.txt`.

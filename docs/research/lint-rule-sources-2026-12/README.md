# Lint rule source research (2026-12-02)

Do-not-repeat record of the rule-source sweep run during 1.64 planning. SOURCES.md = every source consulted (URL, date, what it gave). CANDIDATES.md = 75 deduplicated candidates (H 7 / M 26 / L 42; all feasible without an extractor bump; 26 auto-fixable + ~10 existing rules that could get a fix). MISSING-FROM-PRO-LINTERS.md = gaps vs SonarDelphi / StaticCodeAnalyser / FixInsight / Pascal Analyzer / RAD Studio Audits. rules-shipped.json / ids.txt = the 488-rule baseline used for dedup (1.63.0-alpha).

Caveats: dedup by id/title/keyword (rows marked 'verify' may already be covered); RAD Studio audits + compiler-warning pages, docwiki, FixInsight PDF, Peganza help were unreadable; ReSharper / SpotBugs / community pitfalls tagged KNOW (not fetched). Not yet mined: the owner's own ORM3/Micronite hg bug history (separate lane).

Candidates not built in 1.64-1.66 stay here as the parked list for later releases.

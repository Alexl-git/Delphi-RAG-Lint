# QRULES24 -- design (wave 0-D, no compiler) -- 2026-12-22

Branch lane/v240-qrules24 (base tag v2.3.0 = 1cf002f6a), worktree E:\lanes-scratch\v240\QRULES24\wt.
Engine used for RED: E:\lanes-scratch\v240\_engine23\drag-lint.exe (2.3.0).

## A. FP-IFDEF-TAIL: QueryRules.pas:1432 used-before-assignment -- VERDICT: FALSE POSITIVE, fix the rule

Site (v2.3.0 line 1432, RegexNeedsOneOf):
    var Reader: TRegexNeedReader;  begin Result:= Reader.Read(APattern); end;
- TRegexNeedReader is a RECORD in the same unit (line 1259). Read assigns FPat, FPos, Failed before any
  other member reads them (lines 1418-1421). FPat is managed (zeroed anyway). No garbage is ever read; dcc
  gives no W1036. The code is correct: no code change.
- Fires ONLY store-free: `lint <file>` with no --db (the IFDEFPKG23 lane's run) -> 1 error. With the
  project DB (main tree) -> 0. Cause: FlowChecks.pas TRecordMethodDefPredicate (closure at ~6331) is nil when
  AStore = nil, and IsRecordType returns False without a store. The store path already suppresses it.
- Measured on fixture (scratch\uba2 = the test's unit): store-free 60 66 67 73 79 85 91 97 103;
  indexed 73 79 85 91 97 103. The fix makes store-free == indexed.

Fix (W1, FlowChecks.pas only -- NOT QueryRules.pas; plan row named the wrong unit):
1. New store-free fact table beside CollectSameUnitClassKinds: CollectSameUnitRecordMethods(ARoot, ASrc, ADict):
   lower-cased type name -> set of lower-cased METHOD names (procedure/function/constructor members of the
   declClass body; nested declType bodies are not descended), entered only when EVERY same-unit declaration of
   that name (any nesting depth, same as the class table) has shape kRecord. Any other shape for the name
   (class, object, interface, alias) -> name absent. Built lazily, freed with SameUnitClassKinds.
2. RecMethodDef is no longer nil without a store: when AStore = nil, OR the store's ResolveTypeCategory answers
   tcUnknown for ATypeText (a file the store has not indexed), answer from the table:
   AMemberName = '' -> name is in the table (the `with Rec do` entity, B-14); else member in the set.
   tcRecord/tcClass from the store -> today's path unchanged.
3. Same trade-off as the store path (comment at ~6323): any method counts, not only mutators. Deliberately
   NO naming fallback; class / object / unknown types keep firing (IsRecordType remarks 743-753 stay true:
   a same-unit declaration is a fact, not a guess). Update those remarks to name the new table.
4. Not touched: QueryRules.pas, extraction (no version bump), lint output shape.

Test (RED written): tests\dltester\areas\v240qrules24\DLT.V240qrules24.Rules.pas
- RecordMethodCallDefinesLocalWithoutIndex: TRuleTextFixture.Check, store-free. RED on 2.3.0 (extra 60 66 67).
- SameLinesWithIndex: same fixture, indexed. GREEN on 2.3.0 (control: the store path is the oracle).
- Six firing controls: field read before any call, class method on nil, object type, name shadowed by a nested
  class, type not in the unit, name that is not a method of the record.
- dpr: DLTester1.dpr +2 lines (append-only hub, INTPS union).

## B. LR-WEAKHASH-TAIL: digest handed straight to a cache-shaped callee

Today (WEAKHASH23) silences a digest whose ROUTINE or ASSIGNED VARIABLE is key-like. `FCache.Add(MD5(x), v)`
has neither, so it fires.

Fix (W1):
1. QueryRules.pas AncestorNamedLike (the routine WEAKHASH23 touched): for ANodeType = 'exprCall' with a regex,
   the regex reads the call's `entity` field, and only the NEAREST call that holds the capture inside its
   `args` (exprArgs) counts: the walk skips a call reached through its entity (the hash call itself) and stops
   at the first argument host, match or not. So `FCache.Add(Sign(MD5(x)))` fires (Sign is the host).
   No existing .scm uses #in?/#not-in? "exprCall" (checked: 0 hits), so no rule changes meaning.
   Update the header comment of the predicate and the rule-authoring doc that lists #in? (find with
   query --text "#in?" in docs) in the same change.
2. rules\weak-hash.scm: a 4th clause on each of the 3 patterns:
   (#not-in? @warn "exprCall" "(?i)^(?!.*(sign|token|pass|pwd|secret|auth|hmac|cred|login))(\w+\.)*\w*(cache|etag|fingerprint)\w*\.\w+$")
   i.e. the receiver segment is named *cache*/*etag*/*fingerprint*, any method; `key` is NOT in the list
   (FKeys / KeyRing are crypto-ambiguous). Header comment of the .scm gains one line.
3. Fixture: tests\lint\sonarcrypto\weak-hash.pas += HashIntoCallees (written). Existing test
   DLT.V170sonarcrypto.Rules.FiresOnMarkedLinesOnly('weak-hash') is the test.
   RED on 2.3.0: got ...,59,60,61,62,63,64,65,66 want ...,63,64,65,66 (4 silent lines fire).
   Silent: FCache.Add / pCache.AddOrSetValue / FEtagCache.TryAdd with THashMD5/SHA1, FCache.Add(MD5(..)).
   Controls fire: Sign(..), FSignatureCache.Add (sign word), FCache.Add(Sign(..)) (nearest host), pList.Add.

## Open points for W1
- Exact node types for record members (declProc inside declSection?) -- read with outline/AST on the fixture
  before coding the collector.
- FPFIX24-3 owns FlowChecks in wave 1 and FPFIX24-5 bases on this lane: tell the controller FlowChecks is a hub
  here too (new routine + the RecMethodDef closure only).
- Lint after W1: all rules on, both units (+ lint-all on a scratch DB copy).

# MISSING-FROM-PRO-LINTERS (shipped + planned compared, 2026-12-02)

Only checks that have no shipped rule and no planned id (A/B/C of PLAN-RULES-165) are listed. Feasibility: AST = tree only, IDX = needs index facts, none need an extractor bump.
Caveat: the whole competitor catalogue was already mined on 2026-11-23 (G-01..G-79); many of its gaps have since shipped. Rows below are what is STILL missing now.

## SonarDelphi (DelphiLint) -- 154 check classes, about 25 not shipped
Since the 2026-11-23 doc: latest source tree listing unchanged in size (about 150 files); no new check found.
| check | proposed id | feas |
|---|---|---|
| EmptyArgumentList | empty-argument-list | AST |
| SuperfluousSemicolon | superfluous-semicolon | AST |
| TabulationCharacter | tab-character | text |
| TrailingWhitespace | trailing-whitespace | text |
| TrailingCommaArgumentList | trailing-comma-argument-list | AST |
| ExplicitTObjectInheritance | none: it asks to write the ancestor, `explicit-tobject-inheritance` asks to leave it out | AST |
| LegacyInitializationSection | legacy-initialization-section | AST |
| ObjectType | legacy-object-type | AST |
| RoutineNestingDepth, TooManyNestedRoutines | routine-nesting-depth | AST |
| Consecutive{Const,Type,Var,Visibility}Section | consecutive-declaration-section | AST |
| EmptyVisibilitySection, EmptyFieldSection, EmptyInterface, EmptyFile | empty-declaration-section | AST |
| ProjectFileRoutine, ProjectFileVariable | dpr-declares-routine-or-variable | AST |
| Grouped{Field,Parameter,Variable}Declaration | grouped-declaration | AST |
| ExplicitDefaultPropertyReference | explicit-default-property-reference | IDX |
| IndexLastListElement | use-last-element | AST |
| TypeAlias | type-alias-not-distinct | AST |
| TooManyDefaultParameters | too-many-default-parameters | AST |
| PascalStyleResult | pascal-style-result | AST |
| PointerName, ConstructorName, DestructorName, (Class/Record/Enum/Helper/Attribute names: mostly covered by type-name-prefix) | pointer-type-name, ctor-dtor-name | AST |
| UnicodeToAnsiCast | unicode-to-ansi-cast | IDX |
| InlineDeclarationCapturedByAnonymousMethod | inline-declaration-captured-by-anonymous | AST |
| Inline{Var,Const,LoopVar}ExplicitType | (policy; skipped, low value) | AST |
| ExplicitBitwiseNot | (skipped; needs types, low value) | IDX |
| Forbidden*, CommentRegularExpression, StringLiteralRegularExpression | user-configured policy: disallowed-* shipped | -- |
Checked and already covered: MissingRaise, SwallowedException, RedundantJump/Cast/Parentheses, LoopExecutingAtMostOnce, Noreturn, ObjectPassedAsInterface, IterationPastHighBound, PlatformDependentCast/Truncation, StringListDuplicates, AssertMessage, AssignedAndFree, CastAndFree (partly, see SCA123).

## nrodear StaticCodeAnalyser (207 rules; checked as the most recent free catalogue)
Missing: SCA046-ish `for High to Low` is covered by loop rules; missing set = SCA041 (dfm-input-control-on-form-root), SCA061/063 (tab, trailing-whitespace), SCA066, SCA068, SCA075, SCA079, SCA082, SCA085 (free-then-nil-to-freeandnil), SCA087/092/073, SCA088, SCA100, SCA102, SCA118, SCA123 (cast before Free), SCA133 (bare-reraise-outside-handler), SCA141, SCA142, SCA168, SCA171 (generalised), SCA184, SCA204 (pascal-style-result). Everything else maps to a shipped id.

## TMS FixInsight (W501-W542, C101-C111, O801-O805)
W537-W542 verified covered. W501-W536/C/O were mined on 2026-11-23; not re-read this run (manual PDF unreadable). Net: nothing known missing.

## Peganza Pascal Analyzer / Pascal Expert
No readable catalogue this run; the 2026-11-23 doc is the reference. New datum only: STWA10/11, WARN27 -- shipped. Net: nothing new found.

## RAD Studio Audits, MMX, CnPack, GExperts, Castalia, ModelMaker
Audits page 403. MMX, CnPack, GExperts, Castalia: no lint-rule catalogue exists (IDE tools, metrics and refactorings). Nothing missing.

## Error Prone / clang-tidy / Roslyn (not Delphi linters; for completeness)
Missing and translated: double-checked-locking, monitor-wait-not-in-loop, compare-result-equals-literal, loop-var-too-narrow, fillchar-args-swapped, manual-rounding, raise-in-except-without-inner, implied-condition-nested, hardcoded-crypto-key, kdf-low-iterations, taint sinks (ssrf, regex, open-redirect, format-string), contains-before-remove. See CANDIDATES.md.
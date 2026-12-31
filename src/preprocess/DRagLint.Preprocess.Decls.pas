unit DRagLint.Preprocess.Decls;

// Lane INC3 (2026-10-27): the symbol table an IF directive is evaluated
// against. Delphi lets {$IF} use any TRUE constant declared before the
// directive -- in the same file, or in a unit of the uses clause -- and
// Declared(X) asks about any symbol kind. The preprocessor feeds every ACTIVE
// text chunk, in order, to a TPPDeclScanner; text inside an inactive branch is
// never fed, so a constant declared only there never counts.
//
// THE SCANNER is a token-level state machine, not a parser. It records:
//   * the uses clause (unit names, in order; 'in' file names skipped);
//   * const NAME = expr;      a TRUE constant; its value is computed at the ';'
//                             through OnEvalConst (the names it uses resolve in
//                             the same table, so later constants build on
//                             earlier ones);
//   * const NAME: T = v;      a TYPED constant: declared, NOT a true constant
//                             (dcc rejects it in $IF -- E2026);
//   * resourcestring, type, var/threadvar names and routine names: declared.
// Declarations are only recorded at block depth 0 (not inside a class/record
// body or a begin..end), so fields and class constants never count. Each
// declaration remembers whether it was in the INTERFACE section -- the part a
// unit exports to the units that use it.
//
// IPPUnitSource is how a uses-clause unit is asked about a name; the indexer
// side installs one process-wide (PPSetUnitSource) before it preprocesses.
//
// ENCODING: // comments only; no brace literals in comments.

interface

uses
  System.Generics.Collections,
  DRagLint.Preprocess.Expr;

type
  /// <summary>One declaration the scanner recorded.</summary>
  /// <remarks>
  /// Value is meaningful only when IsTrueConst and HasValue.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.PPUnitSource.pas) ?, DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.Create (DRagLint.Index.PPUnitSource.pas) ?, DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.LookupInUnit (DRagLint.Index.PPUnitSource.pas) ?, DRagLint.Index.PPUnitSource.TPPUnitSourceResolver.Scan (DRagLint.Index.PPUnitSource.pas) ?, DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl (DRagLint.Preprocess.Decls.pas) (+7 more)</para>
  /// <para>Used in units: DRagLint.Index.PPUnitSource, DRagLint.Preprocess, DRagLint.Preprocess.Decls</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPDecl = record
    Name       : string;
    IsTrueConst: Boolean;
    /// <summary>EXT-E4: a TYPED constant (`NAME: T = v`); never IsTrueConst.</summary>
    IsTypedConst: Boolean;
    HasValue   : Boolean;
    Value      : TPPValue;
    InInterface: Boolean;
  end;

  /// <summary>Computes a constant declaration's value from its expression text.</summary>
  /// <param name="AExpr"><!-- drag-lint:auto type -->const string</param>
  /// <param name="AValue"><!-- drag-lint:auto type -->out TPPValue</param>
  /// <returns><!-- drag-lint:auto type -->Boolean</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Preprocess.Decls.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPConstEvaluator = reference to function(const AExpr: string; out AValue: TPPValue): Boolean;

  /// <summary>Answers whether a used unit declares a name, and its value when
  /// it is a true constant.</summary>
  /// <remarks>
  /// Implementations must be thread-safe: index and lint runs may
  /// preprocess several files at once.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.pas), declaration (DRagLint.Core.Indexer.pas), DRagLint.CLI.IndexRun.BuildPlanItem (DRagLint.CLI.IndexRun.pas), DRagLint.CLI.MakeLspLintUnitScope (DRagLint.CLI.pas), DRagLint.CLI.TLintThreadSource.Create (DRagLint.CLI.pas) (+14 more)</para>
  /// <para>Used in units: DRagLint.CLI, DRagLint.CLI.IndexRun, DRagLint.Core.Indexer, DRagLint.Index.Closure, DRagLint.Index.PPUnitSource, DRagLint.Preprocess, DRagLint.Preprocess.Decls, DRagLint.Project.CondSelect</para>
  /// <para>Implemented by: TCountingUnitSource, TNoUnitSource, TPPUnitSourceResolver, TRecordingUnitSource</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IPPUnitSource = interface
    ['{6B0E3C5D-2F41-4C8A-9E7B-31D5A8C0F214}']
    /// <summary>Looks AName up among the symbols AUnit exports.</summary>
    /// <param name="AUnit">The unit name as the uses clause spells it (may be
    /// unqualified: SysUtils for System.SysUtils).</param>
    /// <param name="AName">The bare symbol name.</param>
    /// <param name="AValue">The value when pnkConst is returned.</param>
    /// <returns>pnkUnknown, pnkDeclared or pnkConst (see TPPNameKind); pnkNoEvidence (2.3
    /// DECLFIX23, 2.6 DECLAREDIF26) when AUnit has no source and no library DB holds it, so a miss in
    /// it proves nothing.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TRecordingUnitSource.LookupInUnit (DRagLint.Core.Indexer.pas), DRagLint.Index.Closure.TCountingUnitSource.LookupInUnit (DRagLint.Index.Closure.pas), DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.IPPUnitSource.HasLibraryEvidence"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LookupInUnit(const AUnit, AName: string; out AValue: TPPValue): TPPNameKind;
    /// <summary>YADF6: whether a miss in LookupInUnit proves anything about the
    /// platform library.</summary>
    /// <returns>True when at least one library DB could be opened, or (2.3 G4LIBDECL) when
    /// the source holds System itself (a walk of the RTL); False when the run has no
    /// library at all, so a miss only means nobody could be asked.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TRecordingUnitSource.HasLibraryEvidence (DRagLint.Core.Indexer.pas), DRagLint.Index.Closure.TCountingUnitSource.HasLibraryEvidence (DRagLint.Index.Closure.pas), DRagLint.Preprocess.LibraryMissKind (DRagLint.Preprocess.pas)</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.IPPUnitSource.LookupInUnit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasLibraryEvidence: Boolean;
  end;

  /// <summary>INCRPP: the source file an IPPUnitSource answers a unit from, so an
  /// incremental index can tell when the constants an IF read have changed.</summary>
  /// <remarks>
  /// Optional: query it with Supports on the installed IPPUnitSource. Thread-safe
  /// like IPPUnitSource.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Index.PPUnitSource.pas) ?, DRagLint.Core.Indexer.TRecordingUnitSource.UnitFiles (DRagLint.Core.Indexer.pas)</para>
  /// <para>Used in units: DRagLint.Core.Indexer, DRagLint.Index.PPUnitSource</para>
  /// <para>Implemented by: TPPUnitSourceResolver</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IPPUnitFiles = interface
    ['{0D7A41C2-9B3E-4F65-8C1A-52E6B7D90A33}']
    /// <summary>The project source file AUnit is answered from.</summary>
    /// <param name="AUnit">The unit name as the uses clause spells it.</param>
    /// <returns>The absolute path, or '' when the unit is not a project unit
    /// (a library unit, or unknown).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Core.Indexer.TRecordingUnitSource.UnitFiles (DRagLint.Core.Indexer.pas)</para>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitFilePath(const AUnit: string): string;
  end;

  /// <summary>The declaration scanner (see the unit header).</summary>
  /// <remarks>
  /// Not thread-safe; one instance per preprocess run, shared by
  /// reference with that run's include recursion.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Preprocess.pas) ?, DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
  /// <para>Used in units: DRagLint.Preprocess</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPPDeclScanner = class
  private type
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Preprocess.Decls.pas)</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Feed"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TSection = (secNone, secUses, secConst, secRes, secType, secVar, secSkip);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Used by: declaration (DRagLint.Preprocess.Decls.pas)</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Feed"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    TDeclState = (dsStart, dsAfterName, dsGeneric, dsConstExpr, dsTypeBody, dsTypeClassHead, dsSkipToSemi);
  private
    FDecls       : TDictionary<string, TPPDecl>;
    FUses        : TList<string>;
    FSection     : TSection;
    FState       : TDeclState;
    FParen       : Integer;
    FBlocks      : TList<Boolean>; // one entry per open block; True = a record body
    FInInterface : Boolean;
    FSawInterface: Boolean;
    FPrevTok     : string;
    FName        : string;
    FExpr        : string;
    FHintSeen    : Boolean;
    FGenericDepth: Integer;
    FVarNames    : TList<string>;
    FUsesCur     : string;
    FUsesAfterIn : Boolean;
    FRoutineNext : Boolean;
    FRoutineName : string;
    FInHeader    : Boolean; { 2.16: behind the header of a routine and before its body: a section here is the routine's own }
    FSkipIdent   : Boolean;
    FNestedHead  : Boolean;
    FVarMore     : Boolean;
    { 2.6 DECLAREDIF26: inside the value list of an enumeration; FEnumNext = the next name is a value. }
    FInEnum      : Boolean;
    FEnumNext    : Boolean;
    { 2.13: the SCOPEDENUMS switch now, and as each open PUSHOPT saved it; FEnumScoped = FInEnum's enumeration keeps its
      values to itself; FEnumNamed = its values may be kept (T = (a, b), not set of (a, b)). }
    FScopedEnums : Boolean;
    FScopedSaved : TArray<Boolean>;
    FEnumNamed   : Boolean;
    FEnumScoped  : Boolean;
    FOnEvalConst : TPPConstEvaluator;
    /// <param name="AName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIsTrueConst"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AHasValue"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AValue"><!-- drag-lint:auto type -->const TPPValue</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.FinishConst (DRagLint.Preprocess.Decls.pas), DRagLint.Preprocess.Decls.TPPDeclScanner.HandleDecl (DRagLint.Preprocess.Decls.pas), DRagLint.Preprocess.Decls.TPPDeclScanner.Token (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: Default, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FInInterface, FDecls</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddDecl(const AName: string; AIsTrueConst, AHasValue: Boolean; const AValue: TPPValue);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.Token (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add</para>
    /// <para>Reads: FUsesCur, FUses   Writes: FUsesCur, FUsesAfterIn</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure FlushUses;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.Token (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: Default, DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl, FOnEvalConst, System.SysUtils.Trim</para>
    /// <para>Reads: FOnEvalConst, FExpr, FName   Writes: FState</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure FinishConst;
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIsIdent"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AEscaped"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.Feed (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: Default, DRagLint.Preprocess.Decls.InList, DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl, DRagLint.Preprocess.Decls.TPPDeclScanner.FinishConst, DRagLint.Preprocess.Decls.TPPDeclScanner.FlushUses, DRagLint.Preprocess.Decls.TPPDeclScanner.HandleBlock, DRagLint.Preprocess.Decls.TPPDeclScanner.HandleDecl, DRagLint.Preprocess.Decls.TPPDeclScanner.HandleSectionKeyword, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 49 (cyclomatic, outer body), 84 lines (full implementation)</para>
    /// <para>Reads: FState, FParen, FHintSeen, FExpr, FRoutineName, FBlocks, FPrevTok, FSection (+4 more)   Writes: FParen, FPrevTok, FHintSeen, FExpr, FRoutineName, FInEnum, FEnumNext, FSection (+2 more)</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.InList"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.FinishConst"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.FlushUses"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.HandleBlock"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Token(const AText: string; AIsIdent, AEscaped: Boolean);
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="L"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIsIdent"><!-- drag-lint:auto type -->Boolean</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.Token (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.Last</para>
    /// <para>Complexity: 25 (cyclomatic, outer body), 33 lines (full implementation)</para>
    /// <para>Reads: FBlocks, FNestedHead, FSkipIdent, FPrevTok   Writes: FSkipIdent, FNestedHead</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Delete"/>
    /// <seealso cref="System.Generics.Collections.TList.Last"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HandleBlock(const AText, L: string; AIsIdent: Boolean): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Section keywords at block depth 0. True when
    /// the token was one.</summary>
    /// <param name="L"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.Token (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.Add</para>
    /// <para>Complexity: 22 (cyclomatic, outer body), 37 lines (full implementation)</para>
    /// <para>Reads: FBlocks   Writes: FInInterface, FSawInterface, FSection, FUsesCur, FUsesAfterIn, FRoutineNext, FState</para>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HandleSectionKeyword(const L: string): Boolean;
    /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="L"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AIsIdent"><!-- drag-lint:auto type -->Boolean</param>
    /// <param name="AEscaped"><!-- drag-lint:auto type -->Boolean</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.Decls.TPPDeclScanner.HandleDecl (DRagLint.Preprocess.Decls.pas), DRagLint.Preprocess.Decls.TPPDeclScanner.Token (DRagLint.Preprocess.Decls.pas)</para>
    /// <para>Calls: Default, DRagLint.Preprocess.Decls.InList, DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl, DRagLint.Preprocess.Decls.TPPDeclScanner.HandleDecl, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Clear, System.Generics.Collections.TList.Delete, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.LowerCase/1</para>
    /// <para>Complexity: 59 (cyclomatic, outer body), 136 lines (full implementation)</para>
    /// <para>Reads: FState, FSection, FName, FVarNames, FDecls, FGenericDepth, FBlocks, FSkipIdent (+2 more)   Writes: FState, FExpr, FHintSeen, FVarMore, FGenericDepth, FSkipIdent, FRoutineNext, FRoutineName (+1 more)</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.InList"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure HandleDecl(const AText, L: string; AIsIdent, AEscaped: Boolean);
  public
    /// <summary>Constructor: an empty scanner positioned before the first token.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Create/0</para>
    /// <para>constructor</para>
    /// <para>Writes: FDecls, FUses, FBlocks, FVarNames</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create;
    /// <summary>Frees the tables.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Reads: FVarNames, FBlocks, FUses, FDecls</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Feed"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.FinishConst"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Scans the next ACTIVE text chunk. Chunks must arrive in source
    /// order; state (an open const section, a half-read declaration) carries
    /// over from one chunk to the next.</summary>
    /// <param name="AText">The chunk text (directives already removed).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.PreprocessInto (DRagLint.Preprocess.pas)</para>
    /// <para>Calls: Copy, DRagLint.Preprocess.Decls.TPPDeclScanner.Token, System.StrUtils.MatchStr, System.SysUtils.CharInSet/2</para>
    /// <para>Complexity: 50 (cyclomatic, outer body), 104 lines (full implementation)</para>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Token"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Feed(const AText: string);
    /// <summary>2.13: takes note of a directive of the active text that decides what a later declaration declares:
    /// SCOPEDENUMS ON / OFF, and PUSHOPT / POPOPT around it.</summary>
    /// <param name="ABody">The directive without its brackets and dollar sign ('SCOPEDENUMS ON', 'R-,SCOPEDENUMS ON').
    /// Every other directive is ignored.</param>
    /// <remarks>Call it in source order with Feed. A value of an enumeration declared while the switch is ON is no name
    /// of the unit, so Declared(Value) is False, as dcc answers. The values of `set of (a, b)` stay names of the unit
    /// in either state (dcc64 37.0).</remarks>
    procedure NoteDirective(const ABody: string);
    /// <summary>Finds a declaration recorded so far (case-insensitive).</summary>
    /// <param name="AName">The bare name.</param>
    /// <param name="ADecl">The declaration when found.</param>
    /// <returns>True when AName was declared before this point.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: FDecls.TryGetValue(LowerCase(AName), ADecl)</para>
    /// <para>Reads: FDecls</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TryGet(const AName: string; out ADecl: TPPDecl): Boolean;
    /// <summary>The uses-clause units seen so far, in source order.</summary>
    /// <returns>Unit names as spelled (dotted names kept).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
    /// <para>Calls: System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: FUses.ToArray</para>
    /// <para>Reads: FUses</para>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Create"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.Destroy"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.ExportedDecls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UsedUnits: TArray<string>;
    /// <summary>The declarations another unit sees: the interface section's,
    /// or every one when the file has no interface section (a program, an
    /// include).</summary>
    /// <returns>The exported declarations, in no particular order.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.GetValues, System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator, System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent, System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext</para>
    /// <para>Reads: FDecls, FSawInterface</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.GetValues"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueCollection.GetEnumerator"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.GetCurrent"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TValueEnumerator.MoveNext"/>
    /// <seealso cref="DRagLint.Preprocess.Decls.TPPDeclScanner.AddDecl"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ExportedDecls: TArray<TPPDecl>;
    /// <summary>2.16: the word that opened the declaration section the scan stands in, where the next declaration would begin.</summary>
    /// <returns>const, resourcestring, type or var; '' inside a declaration, a class, a routine or outside of a section.</returns>
    function OpenSection: string;
    /// <summary>Computes a true constant's value at its ';'; nil = values are
    /// never computed (every constant is then declared-only).</summary>
    property OnEvalConst: TPPConstEvaluator read FOnEvalConst write FOnEvalConst;
  end;

/// <summary>Installs the process-wide used-unit symbol source every later
/// preprocess run consults; nil uninstalls it.</summary>
/// <param name="ASource">The source, or nil.</param>
/// <remarks>
/// Install before the run starts and uninstall after it ends; the
/// variable itself is not guarded against a concurrent swap.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItem (DRagLint.CLI.IndexRun.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas), DRagLint.Index.PPUnitSource.InstallPPUnitSource (DRagLint.Index.PPUnitSource.pas), DRagLint.Index.PPUnitSource.TPPUnitSourceScope.Destroy (DRagLint.Index.PPUnitSource.pas)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PPSetUnitSource(const ASource: IPPUnitSource);

/// <summary>The installed used-unit symbol source, or nil.</summary>
/// <returns>The source set by PPSetUnitSource.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.IndexRun.BuildPlanItem (DRagLint.CLI.IndexRun.pas), DRagLint.Core.Indexer.TIndexer.ExtractParse (DRagLint.Core.Indexer.pas), DRagLint.Index.Closure.TClosureResolver.Resolve.ScanUnit (DRagLint.Index.Closure.pas), DRagLint.Index.PPUnitSource.TPPUnitSourceScope.Create (DRagLint.Index.PPUnitSource.pas), DRagLint.Preprocess.PreprocessWithSites (DRagLint.Preprocess.pas)</para>
/// <para>Calls: IPPUnitSource</para>
/// <para>Returns: if GThreadUnitSource &lt;&gt; nil then IPPUnitSource(GThreadUnitSource)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PPUnitSource: IPPUnitSource;

/// <summary>1.71 PARWALK: installs a source for the CALLING THREAD only, ahead of the process-wide one.</summary>
/// <param name="ASource">The source; nil removes the thread's own. Not reference-counted here: the caller keeps it
/// alive until it removes it again.</param>
/// <remarks>The indexer's extraction workers each record which used units their file's IFs read.</remarks>
procedure PPSetThreadUnitSource(const ASource: IPPUnitSource);

implementation

uses
  System.SysUtils,
  System.StrUtils;

var
  GUnitSource: IPPUnitSource = nil;

threadvar
  GThreadUnitSource: Pointer; { weak IPPUnitSource of the calling thread; nil = use GUnitSource }

procedure PPSetUnitSource(const ASource: IPPUnitSource);
begin
  GUnitSource:= ASource;
end;

function PPUnitSource: IPPUnitSource;
begin
  Result:= if GThreadUnitSource <> nil then IPPUnitSource(GThreadUnitSource) else GUnitSource;
end;

procedure PPSetThreadUnitSource(const ASource: IPPUnitSource);
begin
  GThreadUnitSource:= Pointer(ASource);
end;

const
  // Highest 7-bit code; above it a character is a (Unicode) identifier letter.
  MAX_ASCII = 127;
  // Words that end a declaration's value (hint directives).
  HINT_WORDS: array[0..3] of string = ('deprecated', 'platform', 'library', 'experimental');
  // Reserved words that are never a declared name at a declaration start.
  RESERVED: array[0..24] of string = ('begin', 'end', 'class', 'object', 'record', 'packed',
    'of', 'array', 'set', 'file', 'string', 'nil', 'not', 'and', 'or', 'xor', 'div', 'mod',
    'shl', 'shr', 'in', 'is', 'as', 'property', 'inherited');

function InList(const S: string; const AList: array of string): Boolean;
begin
  for var X: string in AList do
    if X = S then Exit(True);
  Result:= False;
end;

{ TPPDeclScanner }

constructor TPPDeclScanner.Create;
begin
  inherited Create;
  FDecls   := TDictionary<string, TPPDecl>.Create;
  FUses    := TList<string>.Create;
  FBlocks  := TList<Boolean>.Create;
  FVarNames:= TList<string>.Create;
end;

destructor TPPDeclScanner.Destroy;
begin
  FVarNames.Free;
  FBlocks.Free;
  FUses.Free;
  FDecls.Free;
  inherited Destroy;
end;

procedure TPPDeclScanner.AddDecl(const AName: string; AIsTrueConst, AHasValue: Boolean; const AValue: TPPValue);
var
  D: TPPDecl;
begin
  if AName = '' then Exit;
  { 2.3 G4LIBDECL: the implementation body of an interface routine (procedure X; begin .. end)
    must not turn the exported declaration into a private one: ExportedDecls would drop it. }
  if (not FInInterface) and FDecls.TryGetValue(LowerCase(AName), D) and D.InInterface then Exit;
  D:= Default(TPPDecl);
  D.Name       := AName;
  D.IsTrueConst:= AIsTrueConst;
  D.HasValue   := AHasValue;
  D.Value      := AValue;
  D.InInterface:= FInInterface;
  FDecls.AddOrSetValue(LowerCase(AName), D);
end;

procedure TPPDeclScanner.FlushUses;
begin
  if FUsesCur <> '' then FUses.Add(FUsesCur);
  FUsesCur    := '';
  FUsesAfterIn:= False;
end;

procedure TPPDeclScanner.FinishConst;
var
  V  : TPPValue;
  Has: Boolean;
begin
  V:= Default(TPPValue);
  Has:= Assigned(FOnEvalConst) and FOnEvalConst(Trim(FExpr), V);
  AddDecl(FName, True, Has, V);
  FState:= dsStart;
end;

function TPPDeclScanner.TryGet(const AName: string; out ADecl: TPPDecl): Boolean;
begin
  Result:= FDecls.TryGetValue(LowerCase(AName), ADecl);
end;

function TPPDeclScanner.UsedUnits: TArray<string>;
begin
  Result:= FUses.ToArray;
end;

function TPPDeclScanner.OpenSection: string;
begin
  Result:= '';
  if (FState <> dsStart) or FInHeader or (FBlocks.Count > 0) or (FParen > 0) then Exit;
  case FSection of
    secConst: Result:= 'const';
    secRes  : Result:= 'resourcestring';
    secType : Result:= 'type';
    secVar  : Result:= 'var';
  end;
end;

function TPPDeclScanner.ExportedDecls: TArray<TPPDecl>;
begin
  Result:= nil;
  for var D: TPPDecl in FDecls.Values do
    if D.InInterface or not FSawInterface then Result:= Result + [D];
end;

// Inside an open block (a begin..end, a class or record body) nothing is
// declared; only the nesting is tracked. True when the token was consumed.
function TPPDeclScanner.HandleBlock(const AText, L: string; AIsIdent: Boolean): Boolean; // dl:ok too-many-exit-points@72ef -- REVIEWED 2026-12-23 SELFLZ25: each Exit consumes one class-head token
begin
  if FBlocks.Count = 0 then Exit(False);
  Result:= True;
  // A nested 'class' / 'interface' head inside a body: a body follows unless
  // the head is 'class of', a forward 'class;' or a short 'class(TBar);'.
  if FNestedHead then
  begin
    if (L = 'sealed') or (L = 'abstract') or (L = 'helper') then Exit;
    if L = 'for' then
    begin
      FSkipIdent:= True;
      Exit;
    end;
    if AIsIdent and FSkipIdent then
    begin
      FSkipIdent:= False;
      Exit;
    end;
    FNestedHead:= False;
    if (L = 'of') or (AText = ';') then Exit;
    if L = 'end' then Exit; // an empty body opens and closes at once
    FBlocks.Add(False);
    Exit;
  end;
  if not AIsIdent then Exit;
  if L = 'end' then
  begin
    FBlocks.Delete(FBlocks.Count - 1);
    if FBlocks.Count = 0 then FInHeader:= False;
  end
  else if (L = 'begin') or (L = 'try') or (L = 'asm') then FBlocks.Add(False)
  // A variant part's 'case' has no 'end' of its own (the record's closes it).
  else if (L = 'case') and not FBlocks.Last then FBlocks.Add(False)
  else if L = 'record' then FBlocks.Add(True)
  else if ((L = 'class') or (L = 'object') or (L = 'interface') or (L = 'dispinterface')) and (FPrevTok = '=') then
    FNestedHead:= True;
end;

// Section keywords at block depth 0. True when the token was one.
function TPPDeclScanner.HandleSectionKeyword(const L: string): Boolean;
begin
  Result:= True;
  if L = 'interface' then
  begin
    FInInterface := True;
    FSawInterface:= True;
    FSection     := secNone;
  end
  else if L = 'implementation' then
  begin
    FInInterface:= False;
    FSection    := secNone;
  end
  else if (L = 'uses') or (L = 'contains') or (L = 'requires') then
  begin
    FSection    := secUses;
    FUsesCur    := '';
    FUsesAfterIn:= False;
  end
  else if L = 'const' then FSection:= secConst
  else if L = 'resourcestring' then FSection:= secRes
  else if L = 'type' then FSection:= secType
  else if (L = 'var') or (L = 'threadvar') then FSection:= secVar
  else if (L = 'label') or (L = 'exports') then FSection:= secSkip
  else if (L = 'procedure') or (L = 'function') or (L = 'constructor') or (L = 'destructor') or (L = 'operator') then
  begin
    FSection    := secNone;
    FRoutineNext:= True;
    FInHeader   := not FInInterface;
  end
  else if (L = 'begin') or (L = 'initialization') or (L = 'finalization') then
  begin
    FSection:= secNone;
    FBlocks.Add(False);
  end
  else
  begin
    Result:= False;
    if (L = 'forward') or (L = 'external') then FInHeader:= False; { no body follows }
  end;
  if Result then FState:= dsStart;
end;

procedure TPPDeclScanner.HandleDecl(const AText, L: string; AIsIdent, AEscaped: Boolean); // dl:ok cognitive-complexity@5e1e, cyclomatic-complexity@b66e -- cognitive 75 (72 before GA-1): the declaration state machine, one case arm per state (EXT-E4 added the typed-const flag) (REVIEWED 2026-11-18 INT13: re-measured after 1.52 GA-1 counts if-expressions; shape and reason unchanged)
var
  Kw: Boolean;
begin
  Kw:= AIsIdent and not AEscaped;
  case FState of
    dsAfterName:
      begin
        if AText = '=' then
        begin
          case FSection of
            secConst:
              begin
                FState   := dsConstExpr;
                FExpr    := '';
                FHintSeen:= False;
              end;
            secRes:
              begin
                AddDecl(FName, False, False, Default(TPPValue));
                FState:= dsSkipToSemi;
              end;
            secType:
              begin
                AddDecl(FName, False, False, Default(TPPValue));
                FState:= dsTypeBody;
              end;
          else
            FState:= dsSkipToSemi;
          end;
        end
        else if (FSection = secVar) and (AText = ',') then
        begin
          FVarMore:= True; // A, B: T -- the next name joins this declaration
          FState  := dsStart;
        end
        else if (FSection = secVar) and (AText = ':') then
        begin
          for var N: string in FVarNames do AddDecl(N, False, False, Default(TPPValue));
          FVarNames.Clear;
          FState:= dsSkipToSemi;
        end
        else if (AText = ':') and (FSection = secConst) then
        begin
          AddDecl(FName, False, False, Default(TPPValue)); // typed constant
          var LTyped: TPPDecl;
          if FDecls.TryGetValue(LowerCase(FName), LTyped) then
          begin
            LTyped.IsTypedConst:= True;
            FDecls.AddOrSetValue(LowerCase(FName), LTyped);
          end;
          FState:= dsSkipToSemi;
        end
        else if (AText = '<') and (FSection = secType) then
        begin
          FGenericDepth:= 1;
          FState:= dsGeneric;
        end
        else FState:= dsStart;
      end;
    dsGeneric:
      begin
        if AText = '<' then Inc(FGenericDepth)
        else if AText = '>' then
        begin
          Dec(FGenericDepth);
          if FGenericDepth = 0 then FState:= dsAfterName;
        end
        else if AText = '>=' then // TFoo<T>= class: the close and the '=' fused
        begin
          Dec(FGenericDepth);
          if FGenericDepth = 0 then
          begin
            FState:= dsAfterName;
            HandleDecl('=', '', False, False);
          end;
        end;
      end;
    dsTypeBody:
      begin
        if Kw and (L = 'packed') then Exit;
        if Kw and ((L = 'class') or (L = 'object') or (L = 'interface') or (L = 'dispinterface')) then FState:= dsTypeClassHead
        else if Kw and (L = 'record') then
        begin
          FBlocks.Add(True);
          FState:= dsStart;
        end
        else FState:= if AText = ';' then dsStart else dsSkipToSemi;
      end;
    dsTypeClassHead:
      begin
        if AText = ';' then FState:= dsStart // forward declaration / class(TBar);
        else if Kw and (L = 'of') then FState:= dsSkipToSemi
        else if Kw and ((L = 'sealed') or (L = 'abstract') or (L = 'helper')) then Exit
        else if Kw and (L = 'for') then FSkipIdent:= True
        else if AIsIdent and FSkipIdent then FSkipIdent:= False
        else
        begin
          // The body starts: everything up to its 'end' is a nested block.
          FBlocks.Add(False);
          FState:= dsStart;
          if Kw and (L = 'end') then FBlocks.Delete(FBlocks.Count - 1);
        end;
      end;
    dsSkipToSemi:
      begin
        if AText = ';' then FState:= dsStart
        else if Kw and (L = 'record') then FBlocks.Add(True);
      end;
  else // dsStart
    begin
      if AIsIdent and FRoutineNext then
      begin
        FRoutineNext:= False;
        FRoutineName:= AText;
        Exit;
      end;
      if not AIsIdent then Exit;
      if Kw and InList(L, RESERVED) then Exit;
      case FSection of
        secConst, secRes, secType:
          begin
            FName := AText;
            FState:= dsAfterName;
          end;
        secVar:
          begin
            if not FVarMore then FVarNames.Clear;
            FVarMore:= False;
            FVarNames.Add(AText);
            FName := AText;
            FState:= dsAfterName;
          end;
      end;
    end;
  end;
end;

procedure TPPDeclScanner.Token(const AText: string; AIsIdent, AEscaped: Boolean); // dl:ok cyclomatic-complexity@2d49 -- REVIEWED 2026-12-29 INDEX313: grown to cyclomatic-complexity 54, the reason stands; token dispatch in precedence order (const value, parens, blocks, sections) (REVIEWED 2026-11-18 INT13: re-measured after 1.52 GA-1 counts if-expressions; shape and reason unchanged)
var
  L: string;
begin
  L:= if AIsIdent and not AEscaped then LowerCase(AText) else '';

  // A constant's value: everything to the ';' at paren depth 0.
  if FState = dsConstExpr then
  begin
    if (AText = '(') or (AText = '[') then Inc(FParen)
    else if ((AText = ')') or (AText = ']')) and (FParen > 0) then Dec(FParen);
    if (AText = ';') and (FParen = 0) then
    begin
      FinishConst;
      FPrevTok:= ';';
      Exit;
    end;
    if (FParen = 0) and (L <> '') and InList(L, HINT_WORDS) then FHintSeen:= True;
    if not FHintSeen then FExpr:= FExpr + ' ' + AText;
    Exit;
  end;

  // A routine name is recorded unless the next token qualifies it (TFoo.Bar).
  if FRoutineName <> '' then
  begin
    if (AText <> '.') and (FBlocks.Count = 0) then AddDecl(FRoutineName, False, False, Default(TPPValue));
    FRoutineName:= '';
  end;

  if (AText = '(') or (AText = '[') then
  begin
    // '[' right after an interface head is the GUID, i.e. the body has begun.
    if (FState = dsTypeClassHead) and (AText = '[') then HandleDecl(AText, L, AIsIdent, AEscaped);
    { 2.6 DECLAREDIF26: T = (a, b = 5) and set of (a, b) declare their values in the unit too. }
    if FParen = 0 then
    begin
      var TypeText: Boolean:= (FState = dsTypeBody) or ((FState = dsSkipToSemi) and SameText(FPrevTok, 'of'));
      FInEnum:= TypeText and (AText = '(') and (FSection = secType) and (FBlocks.Count = 0);
      FEnumNext:= FInEnum;
      FEnumNamed:= FInEnum and (FState = dsTypeBody);
      FEnumScoped:= False;
    end;
    Inc(FParen);
    FPrevTok:= AText;
    Exit;
  end;
  if (AText = ')') or (AText = ']') then
  begin
    if FParen > 0 then Dec(FParen);
    FPrevTok:= AText;
    Exit;
  end;
  if FParen > 0 then
  begin
    if FInEnum and (FParen = 1) then
    begin
      if AIsIdent and FEnumNext then
      begin
        { dcc reads the switch at the first value: a directive after the bracket counts, one after a value does not. }
        if FPrevTok = '(' then FEnumScoped:= FEnumNamed and FScopedEnums;
        if not FEnumScoped then AddDecl(AText, False, False, Default(TPPValue));
        if FEnumNamed then AddDecl(FName + '.' + AText, False, False, Default(TPPValue)); { asked for as Unit.TEnum.Value }
      end;
      FEnumNext:= AText = ',';
    end;
    FPrevTok:= AText;
    Exit;
  end;

  if not HandleBlock(AText, L, AIsIdent) then
  begin
    if FSection = secUses then
    begin
      if AText = ';' then
      begin
        FlushUses;
        FSection:= secNone;
      end
      else if AText = ',' then FlushUses
      else if L = 'in' then FUsesAfterIn:= True
      else if not FUsesAfterIn and (AIsIdent or (AText = '.')) then FUsesCur:= FUsesCur + AText;
    end
    else if (FSection = secSkip) and (AText = ';') then FSection:= secNone
    else if (FState = dsStart) and (L <> '') and HandleSectionKeyword(L) then
    // section switched
    else
      HandleDecl(AText, L, AIsIdent, AEscaped);
  end;
  FPrevTok:= AText;
end;

procedure TPPDeclScanner.NoteDirective(const ABody: string);
begin
  for var Part: string in ABody.Split([',']) do
  begin
    var Words: TArray<string>:= Part.Split([' ', #9, #10, #13], TStringSplitOptions.ExcludeEmpty);
    if Length(Words) = 0 then Continue;
    if SameText(Words[0], 'PUSHOPT') then FScopedSaved:= FScopedSaved + [FScopedEnums]
    else if SameText(Words[0], 'POPOPT') then
    begin
      if Length(FScopedSaved) = 0 then Continue;
      FScopedEnums:= FScopedSaved[High(FScopedSaved)];
      SetLength(FScopedSaved, High(FScopedSaved));
    end
    else if SameText(Words[0], 'SCOPEDENUMS') and (Length(Words) > 1) then
      FScopedEnums:= if SameText(Words[1], 'ON') then True else FScopedEnums and not SameText(Words[1], 'OFF');
  end;
end;

procedure TPPDeclScanner.Feed(const AText: string); // dl:ok cognitive-complexity@be07, cyclomatic-complexity@4bf7 -- REVIEWED 2026-12-23 SELFLZ25: the tokenizer: one arm per lexical class; the routine did not change, only the measure
var
  I, N, S: Integer;
  C      : Char;
begin
  N:= Length(AText);
  I:= 1;
  while I <= N do
  begin
    C:= AText[I];
    if CharInSet(C, [' ', #9, #10, #11, #12, #13]) then
    begin
      Inc(I);
      Continue;
    end;
    // Comments.
    if C = '{' then
    begin
      while (I <= N) and (AText[I] <> '}') do Inc(I);
      Inc(I);
      Continue;
    end;
    if (C = '(') and (I < N) and (AText[I + 1] = '*') then
    begin
      Inc(I, 2);
      while (I < N) and not ((AText[I] = '*') and (AText[I + 1] = ')')) do Inc(I);
      Inc(I, 2);
      Continue;
    end;
    if (C = '/') and (I < N) and (AText[I + 1] = '/') then
    begin
      while (I <= N) and not CharInSet(AText[I], [#10, #13]) do Inc(I);
      Continue;
    end;
    S:= I;
    // Identifiers (an '&' prefix escapes a reserved word).
    if CharInSet(C, ['A'..'Z', 'a'..'z', '_', '&']) or (Ord(C) > MAX_ASCII) then
    begin
      Inc(I);
      while (I <= N) and (CharInSet(AText[I], ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (Ord(AText[I]) > MAX_ASCII)) do Inc(I);
      if C = '&' then Token(Copy(AText, S + 1, I - S - 1), True, True)
      else Token(Copy(AText, S, I - S), True, False);
      Continue;
    end;
    // Numbers: $hex, digits, a fraction (not a '..' range), an exponent.
    if CharInSet(C, ['0'..'9', '$']) then
    begin
      Inc(I);
      while (I <= N) and CharInSet(AText[I], ['0'..'9', 'A'..'F', 'a'..'f']) do Inc(I);
      if (I < N) and (AText[I] = '.') and CharInSet(AText[I + 1], ['0'..'9']) then
      begin
        Inc(I);
        while (I <= N) and CharInSet(AText[I], ['0'..'9']) do Inc(I);
      end;
      if (I <= N) and CharInSet(AText[I], ['e', 'E']) and (I < N) and CharInSet(AText[I + 1], ['0'..'9', '+', '-']) then
      begin
        Inc(I, 2);
        while (I <= N) and CharInSet(AText[I], ['0'..'9']) do Inc(I);
      end;
      Token(Copy(AText, S, I - S), False, False);
      Continue;
    end;
    // Strings and #char codes, one token per run.
    if CharInSet(C, ['''', '#']) then
    begin
      while (I <= N) and CharInSet(AText[I], ['''', '#']) do
      begin
        if AText[I] = '#' then
        begin
          Inc(I);
          while (I <= N) and CharInSet(AText[I], ['0'..'9', 'A'..'F', 'a'..'f', '$']) do Inc(I);
        end
        else
        begin
          Inc(I);
          while I <= N do
          begin
            if AText[I] = '''' then
            begin
              if (I < N) and (AText[I + 1] = '''') then Inc(I, 2)
              else
              begin
                Inc(I);
                Break;
              end;
            end
            else if CharInSet(AText[I], [#10, #13]) then Break
            else Inc(I);
          end;
        end;
      end;
      Token(Copy(AText, S, I - S), False, False);
      Continue;
    end;
    // Two-character symbols, then single characters.
    if (I < N) and MatchStr(Copy(AText, I, 2), [':=', '<=', '>=', '<>', '..']) then
    begin
      Token(Copy(AText, I, 2), False, False);
      Inc(I, 2);
      Continue;
    end;
    Token(C, False, False);
    Inc(I);
  end;
end;

end.

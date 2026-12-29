unit DLT.V240dlautofix24.Tiers;

/// <summary>2.4 DLAUTOFIX24 (owner ruling O-FP10): every planned fix carries a tier -- certain (a batch
/// --fix --apply writes it), possible (a named safety net could not prove it; never written) or suggestion
/// (the rule only says what to do) -- and the fix-safety contract holds: line endings and 7-bit ASCII kept,
/// a second run changes nothing, a re-lint reports zero at the fixed sites.</summary>
/// <remarks>Design: docs\lint\DESIGN-autofix-tiers.md, sections 2 and 5.
/// Fixtures (one scratch folder each, indexed without a library DB): uA (naming + modern rules + suggestion
/// rules), uS (a unit that declares its own Min), uW (with on a local record and on a type of an unindexed unit),
/// uE (an LF-only file), uX + uY (a public const and a second project that names it).
/// RED on 2.3.0: every assertion on fix_tier / possible_reason / suggestion (the fields do not exist), --diff on
/// lint-all --fix (unknown flag), the literal-arm IfThen (the fixer declines it), the shadowed Min, the
/// attribute-mapped and the string-named field, the cross-project const (no such nets).
/// GREEN on 2.3.0 by design (regression controls): the certain fixes that ship today, CRLF and LF kept,
/// idempotence, re-lint zero. Category v240dlautofix24.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Auto-fix tiers and the fix-safety contract (DLAUTOFIX24).</summary>
  [TestFixture]
  [Category('v240dlautofix24')]
  TDLV240dlautofix24TiersTest = class
  strict private
    FA: TD4Fx;
    FS: TD4Fx;
    FW: TD4Fx;
    FE: TD4Fx;
    FX: TD4Fx;
    FY: TD4Fx;
    FD: TD4Fx;
    FLib: string;
    FPlanA: TJSONArray;
    FPlanS: TJSONArray;
    FPlanW: TJSONArray;
    FPlanX: TJSONArray;
    FPlanAOut: string;
    FPlanWOut: string;
    FApplyAOut: string;
    FFixedA: string;
    FFixedABytes: TBytes;
    FMd5AfterFirst: string;
    FMd5AfterSecond: string;
    FSecondOut: string;
    FRelint: TJSONArray;
    FRelintOut: string;
    FFixedS: string;
    FFixedW: string;
    FFixedEBytes: TBytes;
    FDiffOut: string;
    FDiffExit: Integer;
    FMd5DBefore: string;
    FMd5DAfter: string;
    FWarnOut: string;
    FOneFixOut: string;
    FFixedD: string;
    FRulesOut: string;
    class function LinesA: TArray<string>; static;
    class function LinesS: TArray<string>; static;
    class function LinesW: TArray<string>; static;
    class function LinesE: TArray<string>; static;
    class function LinesX: TArray<string>; static;
    class function LinesY: TArray<string>; static;
    class function RunOut(const pFx: TD4Fx; const pArgs: array of string; out pExit: Integer): string; static;
    class function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer; static;
    class function Rows(const pOut: string): TJSONArray; static;
    class function RowOf(pRows: TJSONArray; const pRule: string; pLine: Integer): TJSONObject; static;
    class function Str(pRow: TJSONObject; const pKey: string): string; static;
    class function Flag(pRow: TJSONObject; const pKey: string): Boolean; static;
    class function CountRule(pRows: TJSONArray; const pRule: string): Integer; static;
    class function HasLoneLf(const pBytes: TBytes): Boolean; static;
    class function HasCr(const pBytes: TBytes): Boolean; static;
    class function AllAscii(const pBytes: TBytes): Boolean; static;
    class procedure PutLf(const pFx: TD4Fx; const pLines: TArray<string>); static;
    function TierA(const pRule, pNeedle: string): string;
    function ReasonA(const pRule, pNeedle: string): string;
  public
    /// <summary>Stages the fixtures, plans every fix (--fix --json), applies uA twice, re-lints it, applies
    /// uS / uW / uE, and runs --fix --diff on a copy of uA.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed plans and drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;

    // ---- tier of each O-FP10 rule (plan rows) ----
    /// <summary>local-var-casing on a plain local is certain.</summary>
    [Test] procedure LocalVarCasingIsCertain;
    /// <summary>identifier-case-mismatch (a re-case) is certain.</summary>
    [Test] procedure IdentifierCaseMismatchIsCertain;
    /// <summary>is-not-operator is certain at the default target compiler.</summary>
    [Test] procedure IsNotOperatorIsCertain;
    /// <summary>IfThen with two literal arms is certain (RED on 2.3.0: the fixer declines the call shape).</summary>
    [Test] procedure IfThenLiteralArmsIsCertain;
    /// <summary>CONTROL (must NOT fix in a batch): an IfThen arm that dereferences is ifthen-both-branches'
    /// possible / arm-evaluation (owner ruling O1).</summary>
    [Test] procedure IfThenDereferencingArmIsPossible;
    /// <summary>O1: the warning at that site names the possible access violation (RED on 2.3.0: generic text).</summary>
    [Test] procedure IfThenDereferencingArmWarnsGuard;
    /// <summary>O1: one site asked for by --fix-line + --fix-rule IS rewritten to an if-expression (RED on 2.3.0).</summary>
    [Test] procedure IfThenDereferencingArmFixesOnRequest;
    /// <summary>O2: a local named with a trailing underscore (Name_) is not a casing finding (RED on 2.3.0).</summary>
    [Test] procedure TrailingUnderscoreLocalIsAccepted;
    /// <summary>rules --json names each rule's fix tier (RED on 2.3.0: no fix_tier key).</summary>
    [Test] procedure RulesJsonNamesFixTier;
    /// <summary>field-name-prefix on a plain private field is certain.</summary>
    [Test] procedure PlainFieldPrefixIsCertain;
    /// <summary>CONTROL (must NOT fix): an attribute-mapped field is possible / rtti-mapped.</summary>
    [Test] procedure AttributeFieldIsPossibleRtti;
    /// <summary>CONTROL (must NOT fix): a field whose name is a string literal is possible / name-in-string.</summary>
    [Test] procedure StringNamedFieldIsPossible;
    /// <summary>Where ifthen-to-if-expression and manual-min-max fix the same if, manual-min-max wins and the
    /// ifthen row names it in superseded_by (RED on 2.3.0: the winner depends on pass order).</summary>
    [Test] procedure OverlapPrefersMinMax;
    /// <summary>manual-min-max on Integer locals is certain.</summary>
    [Test] procedure IntegerMinMaxIsCertain;
    /// <summary>CONTROL (must NOT fix): manual-min-max on Double is possible / nan-semantics.</summary>
    [Test] procedure DoubleMinMaxIsPossible;
    /// <summary>A unit with its own Min: manual-min-max stays certain -- its fix calls System.Math.Min qualified,
    /// which the unit's Min cannot take (the design's name-shadowed net is not needed; DESIGN 2.2).</summary>
    [Test] procedure ShadowedMinStaysCertainQualified;
    /// <summary>with on a local record of the unit is certain (unwith proves it).</summary>
    [Test] procedure ProvenWithIsCertain;
    /// <summary>CONTROL (must NOT fix): with on a type the index cannot resolve is possible / resolver-uncertain.</summary>
    [Test] procedure UnresolvedWithIsPossible;
    /// <summary>raise-bare-exception is a suggestion.</summary>
    [Test] procedure RaiseBareExceptionIsSuggestion;
    /// <summary>concat-in-loop is a suggestion and names TStringBuilder.</summary>
    [Test] procedure ConcatInLoopIsSuggestion;
    /// <summary>mutable-global-variable is a suggestion.</summary>
    [Test] procedure MutableGlobalIsSuggestion;
    /// <summary>CONTROL (must NOT fix): a public const another project names is possible / cross-project-referenced.</summary>
    [Test] procedure CrossProjectConstIsPossible;
    /// <summary>Only certain rows are previewed: no possible or suggestion row has preview=true.</summary>
    [Test] procedure OnlyCertainRowsPreview;

    // ---- what the batch apply wrote ----
    /// <summary>The certain edits are in the file (ItemCount, ItemTotal, is not, FCount, Min, if-expression).</summary>
    [Test] procedure BatchWritesCertainEdits;
    /// <summary>CONTROL: the possible fields Tag and Title and the dereferencing IfThen are untouched.</summary>
    [Test] procedure BatchLeavesPossibleAlone;
    /// <summary>CONTROL: raise Exception.Create stays (a suggestion is never written by a batch).</summary>
    [Test] procedure BatchLeavesSuggestionAlone;
    /// <summary>uS's manual min becomes the qualified System.Math.Min, never the unit's own Min.</summary>
    [Test] procedure BatchQualifiesShadowedMin;
    /// <summary>uW: the proven with is gone, the unresolved one stays.</summary>
    [Test] procedure BatchRemovesOnlyProvenWith;

    // ---- the fix-safety contract ----
    /// <summary>CRLF kept: the fixed uA has no LF without a CR before it.</summary>
    [Test] procedure CrlfPreserved;
    /// <summary>The fixed uA is still 7-bit ASCII.</summary>
    [Test] procedure AsciiPreserved;
    /// <summary>An LF-only file stays LF-only after its fix (preserve, never normalise) and the fix landed.</summary>
    [Test] procedure LfOnlyFilePreserved;
    /// <summary>A second --fix --apply changes no byte.</summary>
    [Test] procedure SecondApplyIsIdempotent;
    /// <summary>After apply + reindex, the fixed rules report nothing at the certain sites.</summary>
    [Test] procedure RelintZeroAtCertainSites;
    /// <summary>CONTROL: the re-lint ran -- the possible and suggestion findings are still reported.</summary>
    [Test] procedure RelintStillReportsPossibleAndSuggestion;
    /// <summary>The text summary names the three tiers.</summary>
    [Test] procedure SummaryNamesTiers;

    // ---- the reviewable diff ----
    /// <summary>--fix --diff exits 0 and writes nothing.</summary>
    [Test] procedure DiffWritesNothing;
    /// <summary>--fix --diff prints a unified hunk with the certain edit.</summary>
    [Test] procedure DiffShowsCertainHunk;
    /// <summary>--fix --diff lists the possible rows with their reason and the rename command.</summary>
    [Test] procedure DiffListsPossibleWithCommand;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  DLT.WorkDir,
  DLT.Doc1.Util,
  DLT.T4f.Common,
  DLT.Process,
  DLT.Paths;

const
  FIX_RULES = 'local-var-casing,const-casing,identifier-case-mismatch,is-not-operator,ifthen-to-if-expression,ifthen-both-branches,' +
    'field-name-prefix,with-statement,manual-min-max,raise-bare-exception,mutable-global-variable,concat-in-loop';
  TIER_CERTAIN = 'certain';
  TIER_POSSIBLE = 'possible';
  TIER_SUGGESTION = 'suggestion';
  RULE_IFTHEN_BOTH = 'ifthen-both-branches';
  MAX_SHOWN = 2000;  // characters of rules --json shown on a failure
  BYTE_LF = 10;
  BYTE_CR = 13;
  BYTE_ASCII_LAST = 127;
  { uA's certain rows: itemCount, itemtotal, is not, IfThen literal, Count, Integer min, Double if-expression }
  MIN_CERTAIN_ROWS_A = 7;
  LIBRARY_SOURCE = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@a4d5 -- REVIEWED 2026-12-22 DLAUTOFIX24: only copied (TT4fDb.ScratchCopy), never given to an engine, as in DLT.T4fs13

// ---------------------------------------------------------------------------------------------------------
// fixtures

class function TDLV240dlautofix24TiersTest.LinesA: TArray<string>;
begin
  Result:= [
    'unit uA;',
    'interface',
    'uses',
    '  System.SysUtils, System.StrUtils;',
    'type',
    '  MappedAttribute = class(TCustomAttribute)',
    '  end;',
    '  TBox = class',
    '  private',
    '    Count: Integer;',
    '    [Mapped] Tag: Integer;',
    '    Title: string;',
    '  public',
    '    procedure Bump;',
    '    function ByName(const pName: string): string;',
    '    procedure Run(N: Integer; X: TObject);',
    '  end;',
    'var',
    '  GLog: string;',
    'implementation',
    'procedure TBox.Bump;',
    'begin',
    '  Count:= Count + 1;',
    '  Tag:= Tag + 1;',
    'end;',
    'function TBox.ByName(const pName: string): string;',
    'begin',
    '  Result:= '''';',
    '  if SameText(pName, ''Title'') then Result:= Title;',
    'end;',
    'procedure TBox.Run(N: Integer; X: TObject);',
    'var',
    '  itemCount: Integer;',
    '  ItemTotal: Integer;',
    '  A, B, M: Integer;',
    '  DA, DB, DM: Double;',
    '  S, T: string;',
    '  Name_: string;',
    '  I: Integer;',
    'begin',
    '  itemCount:= N;',
    '  itemtotal:= itemCount;',
    '  if not (X is TBox) then Exit;',
    '  S:= IfThen(N > 0, ''pos'', ''neg'');',
    '  T:= IfThen(X <> nil, X.ClassName, '''');',
    '  Name_:= T;',
    '  A:= N;',
    '  B:= 2;',
    '  if A < B then M:= A else M:= B;',
    '  DA:= N;',
    '  DB:= 2.5;',
    '  if DA < DB then DM:= DA else DM:= DB;',
    '  for I:= 1 to N do',
    '    GLog:= GLog + S + T + Name_;',
    '  if M + DM + ItemTotal < 0 then',
    '    raise Exception.Create(''boom'');',
    'end;',
    'end.'];
end;

class function TDLV240dlautofix24TiersTest.LinesS: TArray<string>;
begin
  Result:= [
    'unit uS;',
    'interface',
    '/// <summary>Deliberately NOT a minimum: the sum. It shadows System.Math.Min in this unit.</summary>',
    'function Min(const pA, pB: Integer): Integer;',
    'function Pick(const pA, pB: Integer): Integer;',
    'implementation',
    'function Min(const pA, pB: Integer): Integer;',
    'begin',
    '  Result:= pA + pB;',
    'end;',
    'function Pick(const pA, pB: Integer): Integer;',
    'var',
    '  A, B, M: Integer;',
    'begin',
    '  A:= pA;',
    '  B:= pB;',
    '  if A < B then M:= A else M:= B;',
    '  Result:= M;',
    'end;',
    'end.'];
end;

class function TDLV240dlautofix24TiersTest.LinesW: TArray<string>;
begin
  Result:= [
    'unit uW;',
    'interface',
    'type',
    '  TPair2 = record',
    '    A: Integer;',
    '    B: Integer;',
    '  end;',
    'procedure Fill;',
    'procedure FillPoint;',
    'implementation',
    'uses',
    '  uNotIndexed;',
    'procedure Fill;',
    'var',
    '  P: TPair2;',
    'begin',
    '  with P do',
    '    A:= 1;',
    '  if P.A < 0 then Exit;',
    'end;',
    'procedure FillPoint;',
    'var',
    '  Q: TGhost;',
    'begin',
    '  with Q do',
    '    X:= 1;',
    '  if Q.X < 0 then Exit;',
    'end;',
    'end.'];
end;

class function TDLV240dlautofix24TiersTest.LinesE: TArray<string>;
begin
  Result:= [
    'unit uE;',
    'interface',
    'function IsNotList(X: TObject): Boolean;',
    'implementation',
    'uses',
    '  System.Classes;',
    'function IsNotList(X: TObject): Boolean;',
    'begin',
    '  Result:= not (X is TObject);',
    'end;',
    'end.'];
end;

class function TDLV240dlautofix24TiersTest.LinesX: TArray<string>;
begin
  Result:= [
    'unit uX;',
    'interface',
    'const',
    '  cMaxItems = 10;',
    'implementation',
    'end.'];
end;

class function TDLV240dlautofix24TiersTest.LinesY: TArray<string>;
begin
  Result:= [
    'unit uY;',
    'interface',
    'function Limit: Integer;',
    'implementation',
    'uses',
    '  uX;',
    'function Limit: Integer;',
    'begin',
    '  Result:= uX.cMaxItems;',
    'end;',
    'end.'];
end;

// ---------------------------------------------------------------------------------------------------------
// helpers

class function TDLV240dlautofix24TiersTest.RunOut(const pFx: TD4Fx; const pArgs: array of string; out pExit: Integer): string;
begin
  // the engine exe in its own process (a fixer that spawns ParamStr(0) needs a real drag-lint.exe there)
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pFx.Dir);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

class function TDLV240dlautofix24TiersTest.LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  for var I:= 0 to High(pLines) do
    if ContainsStr(pLines[I], pNeedle) then Exit(I + 1);
  Result:= 0;
end;

class function TDLV240dlautofix24TiersTest.Rows(const pOut: string): TJSONArray;
var
  Lines: TArray<string>;
  First: Integer;
  Last: Integer;
  SB: TStringBuilder;
begin
  // TD4.Run returns stdout then stderr: the --json document is the lines from the first "[" to the last "]"
  Result:= nil;
  Lines:= pOut.Replace(#13, '').Split([#10]);
  First:= -1;
  Last:= -1;
  for var I:= 0 to High(Lines) do
  begin
    if (First < 0) and (Trim(Lines[I]) = '[') then First:= I;
    if (First >= 0) and (Trim(Lines[I]) = ']') then Last:= I;
  end;
  if (First < 0) or (Last < First) then Exit;
  SB:= TStringBuilder.Create;
  try
    for var I:= First to Last do SB.AppendLine(Lines[I]);
    var V:= TJSONObject.ParseJSONValue(SB.ToString);
    if V is TJSONArray then Result:= TJSONArray(V) else V.Free;
  finally
    SB.Free;
  end;
end;

class function TDLV240dlautofix24TiersTest.RowOf(pRows: TJSONArray; const pRule: string; pLine: Integer): TJSONObject;
begin
  // pLine 0 = the first row of the rule
  Result:= nil;
  if not Assigned(pRows) then Exit;
  for var V in pRows do
    if (V is TJSONObject) and SameText(Str(TJSONObject(V), 'rule'), pRule)
       and ((pLine = 0) or (TJSONObject(V).GetValue<Integer>('line', 0) = pLine)) then Exit(TJSONObject(V));
end;

class function TDLV240dlautofix24TiersTest.Str(pRow: TJSONObject; const pKey: string): string;
begin
  Result:= if not Assigned(pRow) then '<no row>' else pRow.GetValue<string>(pKey, '<absent>');
end;

class function TDLV240dlautofix24TiersTest.Flag(pRow: TJSONObject; const pKey: string): Boolean;
begin
  Result:= Assigned(pRow) and pRow.GetValue<Boolean>(pKey, False);
end;

class function TDLV240dlautofix24TiersTest.CountRule(pRows: TJSONArray; const pRule: string): Integer;
begin
  Result:= 0;
  if not Assigned(pRows) then Exit;
  for var V in pRows do
    if (V is TJSONObject) and SameText(Str(TJSONObject(V), 'rule'), pRule) then Inc(Result);
end;

class function TDLV240dlautofix24TiersTest.HasLoneLf(const pBytes: TBytes): Boolean;
begin
  for var I:= 0 to High(pBytes) do
    if (pBytes[I] = BYTE_LF) and ((I = 0) or (pBytes[I - 1] <> BYTE_CR)) then Exit(True);
  Result:= False;
end;

class function TDLV240dlautofix24TiersTest.HasCr(const pBytes: TBytes): Boolean;
begin
  for var B in pBytes do
    if B = BYTE_CR then Exit(True);
  Result:= False;
end;

class function TDLV240dlautofix24TiersTest.AllAscii(const pBytes: TBytes): Boolean;
begin
  for var B in pBytes do
    if B > BYTE_ASCII_LAST then Exit(False);
  Result:= True;
end;

class procedure TDLV240dlautofix24TiersTest.PutLf(const pFx: TD4Fx; const pLines: TArray<string>);
begin
  // TD4.Put writes CRLF; this fixture must be LF-only
  TFile.WriteAllBytes(pFx.Pas, TEncoding.ASCII.GetBytes(string.Join(#10, pLines) + #10));
end;

function TDLV240dlautofix24TiersTest.TierA(const pRule, pNeedle: string): string;
begin
  Result:= Str(RowOf(FPlanA, pRule, LineOf(LinesA, pNeedle)), 'fix_tier');
end;

function TDLV240dlautofix24TiersTest.ReasonA(const pRule, pNeedle: string): string;
begin
  Result:= Str(RowOf(FPlanA, pRule, LineOf(LinesA, pNeedle)), 'possible_reason');
end;

// ---------------------------------------------------------------------------------------------------------
// setup

procedure TDLV240dlautofix24TiersTest.SetupFixture;
var
  Ec: Integer;
begin
  FA:= TD4.Stage('afa', 'uA', LinesA);
  FS:= TD4.Stage('afs', 'uS', LinesS);
  FW:= TD4.Stage('afw', 'uW', LinesW);
  FE:= TD4.Stage('afe', 'uE', LinesE);
  FX:= TD4.Stage('afx', 'uX', LinesX);
  FY:= TD4.Stage('afy', 'uY', LinesY);
  FD:= TD4.Stage('afd', 'uA', LinesA);
  // the naming proofs refuse without the platform library ([no-library], measured on 2.3.0); one scratch copy
  // serves every run that needs it. uW and uE run without one on purpose.
  FLib:= TT4fDb.ScratchCopy(LIBRARY_SOURCE, TPath.Combine(FA.Work, 'lib'));
  Assert.IsTrue(FLib <> '', 'FATAL: platform library not found: ' + LIBRARY_SOURCE);

  // plans (write nothing). --no-budget: a loaded machine must not budget-skip a rule under test (measured: manual-min-max skipped)
  FWarnOut:= TD4.Run(FA, ['lint-all', '--no-budget', '--db', FA.Db, '--rule', 'ifthen-both-branches', '--json'], Ec);
  FRulesOut:= TD4.Run(FA, ['rules', '--json'], Ec);
  FPlanAOut:=TD4.Run(FA, ['lint-all', '--no-budget', '--db', FA.Db, '--library-db', FLib, '--rule', FIX_RULES, '--fix', '--json'], Ec);
  FPlanA:= Rows(FPlanAOut);
  FPlanS:= Rows(TD4.Run(FS, ['lint-all', '--no-budget', '--db', FS.Db, '--library-db', FLib, '--rule', 'manual-min-max', '--fix', '--json'], Ec));
  FPlanWOut:= RunOut(FW, ['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', 'with-statement', '--fix', '--json'], Ec);
  FPlanW:= Rows(FPlanWOut);
  FPlanX:= Rows(TD4.Run(FX, ['lint-all', '--no-budget', '--db', FX.Db, '--library-db', FLib, '--counterpart-db', FY.Db, '--rule', 'const-casing',
    '--fix', '--json'], Ec));

  // uA: apply, apply again, reindex, re-lint
  FApplyAOut:= TD4.Run(FA, ['lint-all', '--no-budget', '--db', FA.Db, '--library-db', FLib, '--rule', FIX_RULES, '--fix', '--apply', '--no-compile-gate',
    '--no-backup'], Ec);
  FFixedA:= TD1.Get(FA.Pas);
  FFixedABytes:= TFile.ReadAllBytes(FA.Pas);
  FMd5AfterFirst:= TD1.Md5(FA.Pas);
  TD4.Reindex(FA);
  FSecondOut:= TD4.Run(FA, ['lint-all', '--no-budget', '--db', FA.Db, '--library-db', FLib, '--rule', FIX_RULES, '--fix', '--apply', '--no-compile-gate',
    '--no-backup'], Ec);
  FMd5AfterSecond:= TD1.Md5(FA.Pas);
  TD4.Reindex(FA);
  FRelintOut:= TD4.Run(FA, ['lint-all', '--no-budget', '--db', FA.Db, '--library-db', FLib, '--rule', FIX_RULES, '--json'], Ec);
  FRelint:= Rows(FRelintOut);

  // uS / uW: apply. uW runs OUT of process (RunOut): the with fixer's after-proof re-index spawns its own exe, which in the
  // in-process route is the tester (exit 3, measured). Q's type TGhost lives in a unit no index holds: that with stays unresolvable
  TD4.Run(FS, ['lint-all', '--no-budget', '--db', FS.Db, '--library-db', FLib, '--rule', 'manual-min-max', '--fix', '--apply', '--no-compile-gate',
    '--no-backup'], Ec);
  FFixedS:= TD1.Get(FS.Pas);
  RunOut(FW, ['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', 'with-statement', '--fix', '--apply', '--no-compile-gate',
    '--no-backup'], Ec);
  FFixedW:= TD1.Get(FW.Pas);

  // uE: rewrite LF-only, reindex, apply
  PutLf(FE, LinesE);
  TD4.Reindex(FE);
  TD4.Run(FE, ['lint-all', '--no-budget', '--db', FE.Db, '--rule', 'is-not-operator', '--fix', '--apply', '--no-compile-gate',
    '--no-backup'], Ec);
  FFixedEBytes:= TFile.ReadAllBytes(FE.Pas);

  // a copy of uA: --diff
  FMd5DBefore:= TD1.Md5(FD.Pas);
  FDiffOut:= TD4.Run(FD, ['lint-all', '--no-budget', '--db', FD.Db, '--library-db', FLib, '--rule', FIX_RULES, '--fix', '--diff'], FDiffExit);
  FMd5DAfter:= TD1.Md5(FD.Pas);

  // the same copy: ONE arm-evaluation site asked for (owner ruling O1)
  FOneFixOut:= TD4.Run(FD, ['lint', FD.Pas, '--db', FD.Db, '--fix', '--fix-line', IntToStr(LineOf(LinesA, 'X.ClassName')),
    '--fix-rule', 'ifthen-both-branches', '--apply', '--no-compile-gate', '--no-backup'], Ec);
  FFixedD:= TD1.Get(FD.Pas);
end;

procedure TDLV240dlautofix24TiersTest.TearDownFixture;
begin
  FPlanA.Free;
  FPlanS.Free;
  FPlanW.Free;
  FPlanX.Free;
  FRelint.Free;
  TDLWorkDir.Drop(FA.Work);
  TDLWorkDir.Drop(FS.Work);
  TDLWorkDir.Drop(FW.Work);
  TDLWorkDir.Drop(FE.Work);
  TDLWorkDir.Drop(FX.Work);
  TDLWorkDir.Drop(FY.Work);
  TDLWorkDir.Drop(FD.Work);
end;

// ---------------------------------------------------------------------------------------------------------
// tiers

procedure TDLV240dlautofix24TiersTest.LocalVarCasingIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, TierA('local-var-casing', 'itemCount: Integer'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.IdentifierCaseMismatchIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, TierA('identifier-case-mismatch', 'itemtotal:='), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.IsNotOperatorIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, TierA('is-not-operator', 'not (X is TBox)'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.IfThenLiteralArmsIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, TierA('ifthen-to-if-expression', '''pos'''), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.IfThenDereferencingArmIsPossible;
begin
  Assert.IsNotNull(RowOf(FPlanA, RULE_IFTHEN_BOTH, LineOf(LinesA, 'X.ClassName')),
    'POSITIVE CONTROL: ifthen-both-branches must fire on the dereferencing IfThen' + #10 + FPlanAOut);
  Assert.AreEqual(TIER_POSSIBLE, TierA(RULE_IFTHEN_BOTH, 'X.ClassName'), FPlanAOut);
  Assert.AreEqual('arm-evaluation', ReasonA(RULE_IFTHEN_BOTH, 'X.ClassName'), FPlanAOut);
  Assert.IsFalse(Flag(RowOf(FPlanA, RULE_IFTHEN_BOTH, LineOf(LinesA, 'X.ClassName')), 'preview'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.IfThenDereferencingArmWarnsGuard;
begin
  Assert.IsTrue(TD1.M(FWarnOut, '"rule":\s*"ifthen-both-branches"'), 'POSITIVE CONTROL: the rule fired' + #10 + FWarnOut);
  Assert.IsTrue(TD1.M(FWarnOut, 'dereferences X, which the condition guards.*possible access violation'), FWarnOut);
end;

procedure TDLV240dlautofix24TiersTest.IfThenDereferencingArmFixesOnRequest;
begin
  Assert.IsTrue(TD1.MC(FFixedD, 'T:= if X <> nil then X\.ClassName else '''';'), FOneFixOut + #10 + FFixedD);
  Assert.IsTrue(TD1.MC(FFixedD, 'S:= IfThen\(N > 0'), 'CONTROL: only the one asked-for site changed' + #10 + FFixedD);
end;

procedure TDLV240dlautofix24TiersTest.TrailingUnderscoreLocalIsAccepted;
begin
  Assert.IsNotNull(RowOf(FPlanA, 'local-var-casing', LineOf(LinesA, 'itemCount: Integer')), 'POSITIVE CONTROL: the rule runs' + #10 + FPlanAOut);
  Assert.IsNull(RowOf(FPlanA, 'local-var-casing', LineOf(LinesA, 'Name_: string')), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.RulesJsonNamesFixTier;
begin
  Assert.IsTrue(TD1.M(FRulesOut, '"id":\s*"manual-min-max"[^}]*"fix_tier":\s*"auto-guarded"'), FRulesOut.Substring(0, MAX_SHOWN));
  Assert.IsTrue(TD1.M(FRulesOut, '"id":\s*"concat-in-loop"[^}]*"fix_tier":\s*"suggestion"'), FRulesOut.Substring(0, MAX_SHOWN));
  Assert.IsTrue(TD1.M(FRulesOut, '"id":\s*"with-statement"[^}]*"fix_tier":\s*"resolver-certain"'), FRulesOut.Substring(0, MAX_SHOWN));
end;

procedure TDLV240dlautofix24TiersTest.PlainFieldPrefixIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, TierA('field-name-prefix', 'Count: Integer;'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.AttributeFieldIsPossibleRtti;
begin
  Assert.AreEqual(TIER_POSSIBLE, TierA('field-name-prefix', '[Mapped] Tag'), FPlanAOut);
  Assert.AreEqual('rtti-mapped', ReasonA('field-name-prefix', '[Mapped] Tag'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.StringNamedFieldIsPossible;
begin
  Assert.AreEqual(TIER_POSSIBLE, TierA('field-name-prefix', 'Title: string;'), FPlanAOut);
  Assert.AreEqual('name-in-string', ReasonA('field-name-prefix', 'Title: string;'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.OverlapPrefersMinMax;
var
  R: TJSONObject;
begin
  R:= RowOf(FPlanA, 'ifthen-to-if-expression', LineOf(LinesA, 'if A < B then'));
  Assert.IsNotNull(R, 'POSITIVE CONTROL: ifthen-to-if-expression fires on the Integer min too');
  Assert.AreEqual('manual-min-max', Str(R, 'superseded_by'), FPlanAOut);
  Assert.IsFalse(Flag(R, 'preview'), FPlanAOut);
  Assert.IsTrue(Flag(RowOf(FPlanA, 'manual-min-max', LineOf(LinesA, 'if A < B then')), 'preview'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.IntegerMinMaxIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, TierA('manual-min-max', 'if A < B then'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.DoubleMinMaxIsPossible;
begin
  Assert.AreEqual(TIER_POSSIBLE, TierA('manual-min-max', 'if DA < DB then'), FPlanAOut);
  Assert.AreEqual('nan-semantics', ReasonA('manual-min-max', 'if DA < DB then'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.ShadowedMinStaysCertainQualified;
var
  R: TJSONObject;
begin
  R:= RowOf(FPlanS, 'manual-min-max', LineOf(LinesS, 'if A < B then'));
  Assert.IsNotNull(R, 'POSITIVE CONTROL: the rule must still fire on uS, else this test proves nothing');
  Assert.AreEqual(TIER_CERTAIN, Str(R, 'fix_tier'));
  Assert.IsTrue(Flag(R, 'preview'));
end;

procedure TDLV240dlautofix24TiersTest.ProvenWithIsCertain;
begin
  Assert.AreEqual(TIER_CERTAIN, Str(RowOf(FPlanW, 'with-statement', LineOf(LinesW, 'with P do')), 'fix_tier'), FPlanWOut);
end;

procedure TDLV240dlautofix24TiersTest.UnresolvedWithIsPossible;
var
  R: TJSONObject;
begin
  R:= RowOf(FPlanW, 'with-statement', LineOf(LinesW, 'with Q do'));
  Assert.IsNotNull(R, 'POSITIVE CONTROL: with-statement must fire on "with Q do"');
  Assert.AreEqual(TIER_POSSIBLE, Str(R, 'fix_tier'));
  Assert.AreEqual('resolver-uncertain', Str(R, 'possible_reason'));
end;

procedure TDLV240dlautofix24TiersTest.RaiseBareExceptionIsSuggestion;
begin
  Assert.AreEqual(TIER_SUGGESTION, TierA('raise-bare-exception', 'raise Exception.Create'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.ConcatInLoopIsSuggestion;
var
  R: TJSONObject;
begin
  R:= RowOf(FPlanA, 'concat-in-loop', 0);
  Assert.AreEqual(TIER_SUGGESTION, Str(R, 'fix_tier'), FPlanAOut);
  Assert.IsTrue(ContainsText(Str(R, 'suggestion'), 'TStringBuilder'), Str(R, 'suggestion'));
end;

procedure TDLV240dlautofix24TiersTest.MutableGlobalIsSuggestion;
begin
  Assert.AreEqual(TIER_SUGGESTION, Str(RowOf(FPlanA, 'mutable-global-variable', 0), 'fix_tier'), FPlanAOut);
end;

procedure TDLV240dlautofix24TiersTest.CrossProjectConstIsPossible;
var
  R: TJSONObject;
begin
  R:= RowOf(FPlanX, 'const-casing', LineOf(LinesX, 'cMaxItems'));
  Assert.IsNotNull(R, 'POSITIVE CONTROL: const-casing must fire on cMaxItems');
  Assert.AreEqual(TIER_POSSIBLE, Str(R, 'fix_tier'));
  Assert.AreEqual('cross-project-referenced', Str(R, 'possible_reason'));
  Assert.IsFalse(Flag(R, 'preview'), 'a possible rename must not be previewed as an edit');
end;

procedure TDLV240dlautofix24TiersTest.OnlyCertainRowsPreview;
begin
  Assert.IsNotNull(FPlanA, FPlanAOut);
  var Certain:= 0;
  for var V in FPlanA do
  begin
    var R:= TJSONObject(V);
    if SameStr(Str(R, 'fix_tier'), TIER_CERTAIN) then Inc(Certain)
    else Assert.IsFalse(Flag(R, 'preview'), Format('%s:%d is %s but previewed', [Str(R, 'rule'),
      R.GetValue<Integer>('line', 0), Str(R, 'fix_tier')]));
  end;
  Assert.IsTrue(Certain >= MIN_CERTAIN_ROWS_A, Format('POSITIVE CONTROL: at least %d certain rows expected, got %d',
    [MIN_CERTAIN_ROWS_A, Certain]));
end;

// ---------------------------------------------------------------------------------------------------------
// batch apply

procedure TDLV240dlautofix24TiersTest.BatchWritesCertainEdits;
begin
  Assert.IsTrue(TD1.MC(FFixedA, '\bItemCount:= N;'), 'local-var-casing' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, '\bItemTotal:= ItemCount;'), 'identifier-case-mismatch' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, 'X is not TBox'), 'is-not-operator' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, '\bFCount:= FCount \+ 1;'), 'field-name-prefix' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, 'M:= System\.Math\.Min\((A, B|B, A)\);'), 'manual-min-max' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, 'S:= if N > 0 then ''pos'' else ''neg'';'), 'ifthen literal arms' + #10 + FFixedA);
end;

procedure TDLV240dlautofix24TiersTest.BatchLeavesPossibleAlone;
begin
  Assert.IsTrue(TD1.MC(FFixedA, '\[Mapped\] Tag: Integer;'), 'rtti-mapped field renamed' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, '(?m)^\s*Title: string;'), 'string-named field renamed' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, 'T:= IfThen\(X <> nil, X\.ClassName'), 'dereferencing IfThen rewritten' + #10 + FFixedA);
  // the Double if is no Min (NaN), but it IS a certain if-expression: ifthen-to-if-expression rewrites that line
  Assert.IsFalse(TD1.MC(FFixedA, 'DM:= Min\('), 'Double min/max became Min' + #10 + FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, 'DM:= if DA < DB then DA else DB;'), 'CONTROL: the if-expression fix of that line' + #10 + FFixedA);
end;

procedure TDLV240dlautofix24TiersTest.BatchLeavesSuggestionAlone;
begin
  Assert.IsTrue(TD1.MC(FFixedA, 'raise Exception\.Create\(''boom''\);'), FFixedA);
  Assert.IsTrue(TD1.MC(FFixedA, 'GLog:= GLog \+ S \+ T \+ Name_;'), FFixedA);
end;

procedure TDLV240dlautofix24TiersTest.BatchQualifiesShadowedMin;
begin
  Assert.IsTrue(TD1.MC(FFixedS, 'M:= System\.Math\.Min\((A, B|B, A)\);'), FFixedS);
  Assert.IsFalse(TD1.MC(FFixedS, '(?<!\.)\bM:= Min\('), 'the unit''s own Min must never take the call' + #10 + FFixedS);
end;

procedure TDLV240dlautofix24TiersTest.BatchRemovesOnlyProvenWith;
begin
  Assert.IsFalse(TD1.MC(FFixedW, 'with P do'), FFixedW);
  Assert.IsTrue(TD1.MC(FFixedW, '\bP\.A:= 1;'), FFixedW);
  Assert.IsTrue(TD1.MC(FFixedW, 'with Q do'), 'CONTROL: the unresolved with must stay' + #10 + FFixedW);
end;

// ---------------------------------------------------------------------------------------------------------
// contract

procedure TDLV240dlautofix24TiersTest.CrlfPreserved;
begin
  Assert.IsTrue(Length(FFixedABytes) > 0, 'POSITIVE CONTROL: the fixed file was read');
  Assert.IsTrue(FMd5AfterFirst <> '', 'POSITIVE CONTROL: md5 taken');
  Assert.IsFalse(HasLoneLf(FFixedABytes), 'a fix wrote an LF line ending into a CRLF file');
end;

procedure TDLV240dlautofix24TiersTest.AsciiPreserved;
begin
  Assert.IsTrue(AllAscii(FFixedABytes), 'a fix wrote a byte > 127 into a 7-bit file');
end;

procedure TDLV240dlautofix24TiersTest.LfOnlyFilePreserved;
var
  Text: string;
begin
  Text:= TEncoding.ASCII.GetString(FFixedEBytes);
  Assert.IsTrue(ContainsStr(Text, 'X is not TObject'), 'POSITIVE CONTROL: the fix must have landed' + #10 + Text);
  Assert.IsFalse(HasCr(FFixedEBytes), 'an LF-only file got CR bytes: the applier normalised instead of preserving');
end;

procedure TDLV240dlautofix24TiersTest.SecondApplyIsIdempotent;
begin
  Assert.AreEqual(FMd5AfterFirst, FMd5AfterSecond, FSecondOut);
end;

procedure TDLV240dlautofix24TiersTest.RelintZeroAtCertainSites;
begin
  Assert.IsNotNull(FRelint, FRelintOut);
  Assert.AreEqual(0, CountRule(FRelint, 'local-var-casing'), FRelintOut);
  Assert.AreEqual(0, CountRule(FRelint, 'identifier-case-mismatch'), FRelintOut);
  Assert.AreEqual(0, CountRule(FRelint, 'is-not-operator'), FRelintOut);
  Assert.IsNull(RowOf(FRelint, 'field-name-prefix', LineOf(LinesA, 'Count: Integer;')), FRelintOut);
  Assert.IsNull(RowOf(FRelint, 'manual-min-max', LineOf(LinesA, 'if A < B then')), FRelintOut);
end;

procedure TDLV240dlautofix24TiersTest.RelintStillReportsPossibleAndSuggestion;
begin
  Assert.AreEqual(2, CountRule(FRelint, 'field-name-prefix'), 'Tag and Title stay reported' + #10 + FRelintOut);
  Assert.IsTrue(CountRule(FRelint, 'raise-bare-exception') = 1, FRelintOut);
  Assert.IsTrue(CountRule(FRelint, 'concat-in-loop') >= 1, FRelintOut);
  Assert.IsTrue(CountRule(FRelint, 'mutable-global-variable') = 1, FRelintOut);
end;

procedure TDLV240dlautofix24TiersTest.SummaryNamesTiers;
begin
  Assert.IsTrue(TD1.M(FApplyAOut, '\d+ certain') and TD1.M(FApplyAOut, '\d+ possible') and
    TD1.M(FApplyAOut, '\d+ suggestion'), FApplyAOut);
end;

// ---------------------------------------------------------------------------------------------------------
// diff

procedure TDLV240dlautofix24TiersTest.DiffWritesNothing;
begin
  Assert.AreEqual(0, FDiffExit, FDiffOut);
  Assert.AreEqual(FMd5DBefore, FMd5DAfter, '--diff wrote the file');
end;

procedure TDLV240dlautofix24TiersTest.DiffShowsCertainHunk;
begin
  Assert.IsTrue(TD1.M(FDiffOut, '(?m)^\+\+\+ .*uA\.pas') and TD1.M(FDiffOut, '(?m)^@@ -\d+'), FDiffOut);
  Assert.IsTrue(TD1.MC(FDiffOut, '(?m)^\+\s+FCount: Integer;'), FDiffOut);
  Assert.IsFalse(TD1.MC(FDiffOut, '(?m)^\+.*FTag'), 'CONTROL: a possible rename is not in the hunks' + #10 + FDiffOut);
end;

procedure TDLV240dlautofix24TiersTest.DiffListsPossibleWithCommand;
begin
  Assert.IsTrue(TD1.M(FDiffOut, '(?m)^possible:'), FDiffOut);
  Assert.IsTrue(TD1.M(FDiffOut, 'field-name-prefix.*rtti-mapped'), FDiffOut);
  Assert.IsTrue(TD1.M(FDiffOut, 'drag-lint rename --kind symbol .*Tag.* --to FTag'), FDiffOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240dlautofix24TiersTest);

end.

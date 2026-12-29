unit DLT.T4e6.ConvertApplyUsesReconcile;

/// <summary>Twin of run_convert_apply_uses_reconcile.ps1: C9 convert-apply RECONCILES a unit's uses clauses (#unuse /
/// #useswap Old are a watch list; kept / remove / moved / add rows, needed_by, unit-rule-* warnings, the in-memory re-index,
/// the project-DB refresh after --apply, batch equality), then compiles the converted units (dcc64) and loads every written
/// .dfm (DfmLoadCheck).</summary>
/// <remarks>The fixture (libraries, 43 form units, a P.dpr, 19 books, a castlib) is written fresh into a TT4e6Fx scratch folder
/// exactly as the runner's W / Form / Obj / Bare helpers write it (byte patches for EncForm / Enc2Form included) and indexed
/// into a scratch PROJECT --db there. FIXDCC: the dcc64 compiles (C1 / C2 / C3) and the DfmLoadCheck build go through
/// TT4e6.GatedBat (one TT4eDcc slot), in the scratch folder; the checker is built per run in the scratch folder instead of the
/// runner's shared C:\TEMP cache. 'info --json' gets --db on the scratch DB (the private engine has no manifest).
/// The script is one long set-up, so its three independent parts are three fixtures, each with files and an index of its own: the dry runs,
/// the casts / re-index / batches, and the written units. 114 checks -> 114 tests (the A1 / X / C3 / C2 / I2 loops expand to one id per fixed case). A missing engine exe is the
/// runner's FATAL exit 2: every id is recorded as not reached. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e6.Common;

type
  /// <summary>run_convert_apply_uses_reconcile.ps1 twin: the files, the helpers and the parts of the script. No test of its own.</summary>
  TDLT4e6UsesReconcileBase = class
  strict private
    FRec: TC4Rec;
    FFx: TT4e6Fx;
    FIds: TArray<string>;
    FNext: Integer;
    FDb: string;
    /// <summary>Records the next check; pTag must start its id (guards the order against drift).</summary>
    /// <param name="pTag">Check id prefix.</param>
    /// <param name="pOk">The checked condition.</param>
    /// <param name="pDetail">Failure detail text.</param>
    procedure Check(const pTag: string; pOk: Boolean; const pDetail: string = '');
    /// <summary>Runs convert-apply (stderr dropped) the way the runner's Run does.</summary>
    /// <param name="pUnit">Unit under test.</param>
    /// <param name="pRules">Comma list of rule ids.</param>
    /// <param name="pExtra">Extra engine arguments.</param>
    /// <returns>The helper result.</returns>
    function RunR(const pUnit, pRules: string; const pExtra: TArray<string> = nil): TC4Res;
    /// <summary>Runs convert-apply with --format json (the runner's J).</summary>
    /// <param name="pUnit">Unit under test.</param>
    /// <param name="pRules">Comma list of rule ids.</param>
    /// <param name="pExtra">Extra engine arguments.</param>
    /// <returns>The helper result.</returns>
    function JR(const pUnit, pRules: string; const pExtra: TArray<string> = nil): TC4Res;
    /// <summary>Reads a scratch file as text.</summary>
    /// <param name="pName">File or unit name.</param>
    /// <returns>The helper result.</returns>
    function Txt(const pName: string): string;
    /// <summary>The runner's Form: writes Name.pas and Name.dfm.</summary>
    /// <param name="pName">Unit and form name.</param>
    /// <param name="pIntfUses">Interface uses clause text.</param>
    /// <param name="pFields">Field declaration lines.</param>
    /// <param name="pImplUses">Implementation uses clause text.</param>
    /// <param name="pDecls">Declaration lines.</param>
    /// <param name="pBody">Method body text.</param>
    /// <param name="pObjs">DFM object lines.</param>
    /// <param name="pBase">Ancestor class name.</param>
    procedure Form(const pName, pIntfUses: string; const pFields: array of string; const pImplUses: string;
      const pDecls: array of string; const pBody: string; const pObjs: array of string; const pBase: string = 'TComponent');
    /// <summary>A form with one TOld instance Old1 and no code.</summary>
    /// <param name="pName">File or unit name.</param>
    /// <param name="pIntfUses">Interface uses clause text.</param>
    procedure Std(const pName: string; const pIntfUses: string = 'Classes, LibOld');
    /// <summary>Writes the library units LibOld .. LibAmbB.</summary>
    procedure WriteLibs;
    /// <summary>Writes the library units LibSolo .. LibDupI.</summary>
    procedure WriteLibsMore;
    /// <summary>Writes the form units, P.dpr, the books and the castlib.</summary>
    procedure WriteForms;
    /// <summary>Writes the books and the castlib.</summary>
    procedure WriteBooks;
    /// <summary>A1 loop, N1, R, I1, B1.</summary>
    procedure CastAndReindexChecks;
    /// <summary>B2: batch --apply equals single runs.</summary>
    /// <param name="pB2">The B2 batch arguments.</param>
    procedure BatchApplyChecks(const pB2: array of string);
    /// <summary>The runner's Dcc: writes a program using the units and compiles it (gated).</summary>
    /// <param name="pDpr">Program file text.</param>
    /// <param name="pUnits">Unit names the program uses.</param>
    /// <returns>The helper result.</returns>
    function Dcc(const pDpr: string; const pUnits: array of string): string;
    /// <summary>The runner's Test-DfmLoads: FAIL lines of DfmLoadCheck over the files.</summary>
    /// <param name="pPaths">Files to check.</param>
    /// <returns>The helper result.</returns>
    function DfmLoads(const pPaths: TArray<string>): TArray<string>;
  protected
    /// <summary>The dry-run contract checks (V .. A7-9 control).</summary>
    procedure DryRunChecks;
    /// <summary>A1 loop, N1, R, I1, B1 and B2.</summary>
    procedure CastAndBatchChecks;
    /// <summary>X / L / C / I2 / K.</summary>
    procedure ApplyCompileChecks;
    /// <summary>The check ids of this part, in the order of the script.</summary>
    /// <returns>The ids.</returns>
    function PartIds: TArray<string>; virtual; abstract;
    /// <summary>Runs this part.</summary>
    procedure RunPart; virtual; abstract;
    /// <summary>Asserts one recorded check.</summary>
    /// <param name="pId">Check id.</param>
    procedure AssertCheck(const pId: string);
  public
    /// <summary>Writes the fixture and runs its part of the runner script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
  end;

  /// <summary>The dry runs: which rows, warnings and refusals a unit gets.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6ConvertApplyUsesReconcileTest = class(TDLT4e6UsesReconcileBase)
  protected
    function PartIds: TArray<string>; override;
    procedure RunPart; override;
  public
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6ConvertApplyUsesReconcileCheck(const pId: string);
  end;

  /// <summary>The refused casts, the refresh of the project index, and batches against single runs.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6UsesReconcileBatchTest = class(TDLT4e6UsesReconcileBase)
  protected
    function PartIds: TArray<string>; override;
    procedure RunPart; override;
  public
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6UsesReconcileBatchCheck(const pId: string);
  end;

  /// <summary>The written units: they compile, their forms load, and a second run finds nothing to do.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6UsesReconcileWrittenTest = class(TDLT4e6UsesReconcileBase)
  protected
    function PartIds: TArray<string>; override;
    procedure RunPart; override;
  public
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6UsesReconcileWrittenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths;

type
  /// <summary>A Check call whose tag does not start the next id (the twin's check order drifted from Ids).</summary>
  EUsesRecDrift = class(Exception);

const
  OLD_RULES = 'old.rules';
  AL_RULES = 'al.rules';
  LINE_W2_DANGLING = 31;
  LINE_W4_KEEPER = 5;
  LINE_F4_ADD = 6;
  LINE_CAST_SITE = 20;
  ENC2_MARKS = 8;
  CP1252_COPYRIGHT = $A9;
  CAST_CASES: array[0..4, 0..2] of string = (('CastForm', 'cast.rules', 'CastA'), ('CastEForm', 'caste.rules', 'CastE'),
    ('AmbForm', 'amb.rules', 'CastAmb'), ('AmbUForm', 'ambu.rules', 'CastAmb'), ('NfForm', 'nf.rules', 'CastNf'));
  APPLY_CASES: array[0..19, 0..1] of string = (('W2Form', OLD_RULES), ('W3Form', OLD_RULES), ('W5Form', OLD_RULES),
    ('W6Form', AL_RULES), ('W6bForm', AL_RULES), ('W7Form', OLD_RULES), ('D1Form', 'db.rules'), ('D2Form', OLD_RULES),
    ('DescForm', OLD_RULES), ('CastForm', 'cast.rules'), ('CastEForm', 'caste.rules'), ('TieUForm', 'tieu.rules'),
    ('TieMForm', 'tieu.rules'), ('SoloForm', 'solo.rules'), ('W5bForm', OLD_RULES), ('SecIForm', 'olds.rules'),
    ('TieCForm', 'tiec.rules'), ('TieR2Form', 'tier2.rules'), ('Solo2Form', 'solo2.rules'), ('CvForm', 'cv.rules'));
  C3_CASES: array[0..1] of string = ('CastForm', 'CastEForm');
  BAD_CASES: array[0..2, 0..1] of string = (('W2Form', 'ELibOld'), ('W3Form', 'TOld'), ('W5Form', 'OldUpper'));
  I2_CASES: array[0..5, 0..1] of string = (('CastForm', 'cast.rules'), ('CastEForm', 'caste.rules'), ('D2Form', OLD_RULES),
    ('W6Form', AL_RULES), ('TieUForm', 'tieu.rules'), ('TieMForm', 'tieu.rules'));
  GOOD_UNITS: array[0..18] of string = ('W1Form', 'W4Form', 'W6Form', 'W6bForm', 'W7Form', 'D1Form', 'D2Form', 'BaseForm',
    'DescForm', 'O1Form', 'TieUForm', 'TieMForm', 'SoloForm', 'W5bForm', 'SecIForm', 'TieCForm', 'TieR2Form', 'Solo2Form', 'CvForm');
  INTF_TIEA = 'interface\s+uses\s+Classes, LibOld, LibTieA;';
  AMBIGUOUS = 'uses-unit-ambiguous';
  DANGLING = 'unit-rule-dangling';

function IdA1a(const pForm, pCast: string): string;
begin
  Result:= 'A1 ' + pForm + ': the cast link''s access site pic1.Picture (line 20) is REFUSED, one cast-not-applied naming ' + pCast;
end;

function IdA1b(const pForm: string): string;
begin
  Result:= 'A1 ... ' + pForm + ': so no reconcile add and no uses_unresolved row (the template never reaches the .pas)';
end;

function IdX(const pForm: string): string;
begin
  Result:= 'X ' + pForm + ' --apply exits 0';
end;

function IdC3(const pForm: string): string;
begin
  Result:= 'C3 (cast refusal) ' + pForm + ' parses; its only error is the refused site: E2003 Picture at ' + pForm + '.pas(20)';
end;

function IdC2(const pForm, pName: string): string;
begin
  Result:= 'C2 (ruling 1) ' + pForm + ' does NOT compile, and the error names ' + pName;
end;

function IdI2(const pForm: string): string;
begin
  Result:= 'I2 second run on the converted ' + pForm + ': no uses add/remove/moved row, no ambiguity warning';
end;

function DryRunIds: TArray<string>;
begin
  Result:= ['V the fixture PROJECT index was built',
    'W1 every TOld converts: LibOld REMOVED (remove row, source rule)',
    'W1 ... apply/1 carries uses_kept / uses_moved / uses_unresolved, always',
    'ENC a CP1252 byte in the unit: re-index stays on (not degraded), LibOld removed',
    'ENC2 eight CP1252 bytes before a reference: byte columns read as characters, not past the line end (on, LibOld removed)',
    'W2 (ruling 1/2) only .pas code (on E: ELibOld) needs LibOld: REMOVED anyway',
    'W2 ... the remove row names the dangling reference: needed_by ELibOld with its line',
    'W2 ... and warns unit-rule-dangling',
    'W3 a `var T: TOld` local alone: REMOVED, needed_by TOld',
    'W4 a second component type of LibOld (Old2: TOld2) still streams: LibOld KEPT',
    'W4 ... needed_by names the component, with its .dfm line',
    'W4 ... `kept` is a WARNING (Q5): items[] unit-rule-kept + a line N: warning',
    'W5 only a type-helper member (S.OldUpper) needs LibOld: REMOVED, needed_by OldUpper',
    'W6 alias: `#unuse LibAl` removes the entry Scope.LibAl',
    'W6b alias: entry LibAl, keeper TAl2 declared in Scope.LibAl: KEPT',
    'W7 a KEPT unit inside {$IFNDEF}: no refusal (R12), kept row',
    'W8 a REMOVED unit inside {$IFNDEF}: refused, message unchanged',
    'U1 (Q3) a watched unit no --db knows: KEPT with unit-rule-unverified',
    'A7-10 ... and the warning says how to fix it: pass the platform library --db (resolve-dbs --platform Win32|Win64)',
    'D1 `#use DB` on a unit using Fx.DB: no add (alias-aware presence)',
    'D2 the C13 move is now a uses[] row: moved LibNew to the interface',
    'DESC inherited Old1 (ancestor unconverted) still streams TOld: LibOld KEPT -- no R26 refusal',
    'O1 --only Old1: the C13 N4 skipped row, byte-identical to 1.26.6',
    'O1 ... and its unit-rule-skipped warning text unchanged',
    'A3 (owner ruling 2026-10-11) the To type TTie is declared in two units and nothing settles it: the unit is REFUSED with both candidates, nothing written',
    'A8-2 (owner ruling 2026-10-11) ... the fix names the #convert line (1) and its text, and each suggestion is that line qualified',
    'A8-1 #use LibTieA resolves the TTie tie: no ambiguity warning, no uses_unresolved row',
    'A8-1 ... LibTieA is added ONCE, to the INTERFACE uses (the retyped field is declared there), rule #use LibTieA',
    'A8-4 LibTieA used only in the implementation: MOVED to the interface (moved row), no ambiguity, no add',
    'A8-3 implementation{ glued }: the dangling ELibOld is in the IMPLEMENTATION section (line 31)',
    'A7-6 --only Old0 with 5 own left-out TOld instances + X2: TOld2 (6th keeper): KEPT, not skipped',
    'A7-7 TSolo (unit level in LibSolo, nested in LibNest): not ambiguous, nothing unresolved',
    'A7-8 S.OldUpper also provided by LibHelp2 (kept): LibOld removed with NO needed_by, no unit-rule-dangling',
    'F1 a tie settled only by the #convert block unit (LibTieA): no ambiguity, nothing unresolved (the write is checked in X F1 / C1 -- the #convert surface''s own add has no uses[] row)',
    'F2 #unuse LibTieB on a unit using LibTieB: LibTieB does not settle the tie (ambiguity reported) and its #unuse is not cancelled (a remove or kept row for it)',
    'F2 ... + #use LibTieA: the tie goes to LibTieA (interface), LibTieB REMOVED, no ambiguity',
    'F-minor #useswap LibAmbA -> LibTieA on a unit without LibAmbA settles nothing: the unit is REFUSED on the tie, LibTieA not added',
    'F3 swapped names / order (LibANest2 nested, LibZSolo2 unit level): no ambiguity, the unit added is LibZSolo2',
    'F-minor &implementation (an escaped identifier) is not the keyword: E1: ELibOld dangles in the INTERFACE',
    'F4 #convert TOld -> TNew, LibNew (no unit rules): ONE add row -- LibNew, interface, line 6, rule #convert, source rule -- and uses_added 1',
    'F4 ... with #unuse LibOld (the capture shape): remove LibOld AND add LibNew (interface, #convert, rule), uses_added 1, uses_removed 1',
    'F4 control: LibNew already in the uses -- no add row, uses_added 0',
    'N06 LibNew used through {$I CvIForm.Uses.inc}: no add row, uses_added 0 (already used via include)',
    'N06 the dry run leaves CvIForm.pas and its include byte-identical',
    'A7-9 TShared (interface field) declared by LibOldS (removed) and LibDupI (implementation uses only): dangling, section interface',
    'A7-9 control: TShared referenced only in the implementation, LibDupI in the implementation uses: NOT dangling'];
end;

function BatchIds: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= Low(CAST_CASES) to High(CAST_CASES) do
    Result:= Result + [IdA1a(CAST_CASES[I, 0], CAST_CASES[I, 2]), IdA1b(CAST_CASES[I, 0])];
  Result:= Result + ['N1 --no-reconcile-uses: uses_reconcile off, plain remove row, no needed_by, no dangling warning',
    'N1 ... W4: 1.26.6 REMOVES LibOld although Old2: TOld2 still streams (R26 only counts #convert types) -- the defect W4 pins',
    'N1 ... DESC refused by R26 exactly as 1.26.6',
    'N1 ... D2 move has no uses[] row (1.26.6)',
    'R1 dry run: uses_reindex dry-run naming the project DB it would refresh',
    'R2 --apply W1: exit 0, uses_reindex done on fx.sqlite',
    'R2 ... a DB not passed to the run is untouched',
    'I1 second run on the converted W1 (index refreshed by R2): no uses add/remove/moved/kept row, no refusal',
    'R3 --no-reindex: uses_reindex off',
    'B1 batch W2+W3: each units[] uses[] equals its single run',
    'B2 batch --apply Base2Form+Desc2Form: both units refreshed their project DB (uses_reindex done), single runs too',
    'B2 ... Desc2Form''s batch entry equals its single run made after BaseForm was applied',
    'B2 ... and the written Desc2Form.pas / .dfm are byte-identical',
    'B2 positive control: the same batch with --no-reindex gives a DIFFERENT Desc2Form entry (the comparison can fail)'];
end;

function WrittenIds: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= Low(APPLY_CASES) to High(APPLY_CASES) do
    Result:= Result + [IdX(APPLY_CASES[I, 0])];
  Result:= Result + ['X O1Form --apply --only Old1 exits 0',
    'X W7 uses bytes unchanged around the kept conditional entry',
    'X W6 Scope.LibAl gone, LibNew in',
    'X D1 no second DB unit',
    'L every written .dfm loads (DfmLoadCheck)',
    'X TieUForm LibTieA written into the INTERFACE uses',
    'X TieMForm LibTieA moved: in the interface uses, no longer in the implementation',
    'X SoloForm LibSolo added, LibNest not',
    'X F1 TieCForm LibTieA written into the INTERFACE uses',
    'X F2 TieR2Form LibTieB gone, LibTieA in the interface',
    'X F3 Solo2Form LibZSolo2 added, LibANest2 not',
    'C1 the reconciled units compile (dcc64)'];
  for var C: string in C3_CASES do
    Result:= Result + [IdC3(C)];
  for var I: Integer:= Low(BAD_CASES) to High(BAD_CASES) do
    Result:= Result + [IdC2(BAD_CASES[I, 0], BAD_CASES[I, 1])];
  for var I: Integer:= Low(I2_CASES) to High(I2_CASES) do
    Result:= Result + [IdI2(I2_CASES[I, 0])];
  Result:= Result + ['K info --json: capabilities.uses_reconcile is true'];
end;

{ JSON helpers (PowerShell semantics: -eq / -contains / -match are case-insensitive) }

function Rows(const pR: TC4Res; const pAction: string): TArray<TJSONObject>;
begin
  Result:= nil;
  if pR.J = nil then
    Exit;
  for var O: TJSONObject in C4Objs(pR.J, 'uses') do
    if SameText(C4Str(O, 'action'), pAction) then
      Result:= Result + [O];
end;

function RowsU(const pR: TC4Res; const pAction, pUnit: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in Rows(pR, pAction) do
    if SameText(C4Str(O, 'unit'), pUnit) then
      Result:= Result + [O];
end;

function CountActions(const pR: TC4Res; const pActions: array of string; const pUnit: string = ''): Integer;
begin
  Result:= 0;
  if pR.J = nil then
    Exit;
  for var O: TJSONObject in C4Objs(pR.J, 'uses') do
    if ((Length(pActions) = 0) or MatchText(C4Str(O, 'action'), pActions)) and ((pUnit = '') or SameText(C4Str(O, 'unit'), pUnit)) then
      Inc(Result);
end;

function HasKind(const pR: TC4Res; const pKind: string): Boolean;
begin
  Result:= False;
  if pR.J = nil then
    Exit;
  for var O: TJSONObject in C4Objs(pR.J, 'items') do
    if SameText(C4Str(O, 'kind'), pKind) then
      Exit(True);
end;

/// <summary>True when the run's JSON carries a uses_unresolved key and it is empty. The runner's `@($r.J.uses_unresolved).Count -eq 0` is false
/// for a missing JSON or a missing key (`@($null).Count` is 1), so the twin must be false there too.</summary>
function UsesUnresolvedEmpty(const pR: TC4Res): Boolean;
begin
  Result:= (pR.J <> nil) and (pR.J.FindValue('uses_unresolved') <> nil) and (C4Len(pR.J, 'uses_unresolved') = 0);
end;

function KindsText(const pR: TC4Res): string;
begin
  Result:= '';
  if pR.J = nil then
    Exit;
  for var O: TJSONObject in C4Objs(pR.J, 'items') do
    Result:= Result + (if Result = '' then '' else ',') + C4Str(O, 'kind');
end;

function JoinField(pO: TJSONValue; const pArr, pKey: string): string;
begin
  Result:= '';
  for var E: TJSONObject in C4Objs(pO, pArr) do
    Result:= Result + (if Result = '' then '' else ',') + C4Str(E, pKey);
end;

function Need(pRow: TJSONObject): string;
begin
  Result:= JoinField(pRow, 'needed_by', 'name');
end;

function Need0(pRow: TJSONObject): TJSONObject;
begin
  Result:= nil;
  var A: TArray<TJSONObject>:= C4Objs(pRow, 'needed_by');
  if Length(A) > 0 then
    Result:= A[0];
end;

function NumIs(pO: TJSONValue; const pKey: string; pN: Integer): Boolean;
begin
  Result:= False;
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.FindValue(pKey);
  Result:= (V is TJSONNumber) and (TJSONNumber(V).AsInt = pN);
end;

function NotNull(pO: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pO <> nil) and (pO.FindValue(pKey) <> nil) and (pO.FindValue(pKey) is not TJSONNull);
end;

function Falsy(pO: TJSONValue; const pKey: string): Boolean;
begin
  if pO = nil then
    Exit(True);
  var V: TJSONValue:= pO.FindValue(pKey);
  Result:= (V = nil) or (V is TJSONNull) or (V is TJSONFalse) or ((V is TJSONString) and (TJSONString(V).Value = ''));
end;

function PStr(pJ: TJSONValue; const pPath: string): string;
begin
  var A: TArray<string>:= C4Strs(pJ, pPath);
  Result:= (if Length(A) > 0 then A[0] else '');
end;

function JTxt(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pO = nil then
    Exit;
  var V: TJSONValue:= pO.FindValue(pKey);
  Result:= (if V = nil then 'null' else V.ToJSON);
end;

function RowsJson(const pRows: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var O: TJSONObject in pRows do
    Result:= Result + (if Result = '' then '' else ',') + O.ToJSON;
end;

function Warnings(const pR: TC4Res): TArray<string>;
begin
  Result:= nil;
  if pR.J <> nil then
    Result:= C4Strs(pR.J, 'warnings');
end;

function UnitAt(pJ: TJSONValue; pIndex: Integer): TJSONValue;
begin
  Result:= nil;
  if pJ = nil then
    Exit;
  var A: TJSONValue:= pJ.FindValue('units');
  if (A is TJSONArray) and (pIndex < TJSONArray(A).Count) then
    Result:= TJSONArray(A).Items[pIndex];
end;

/// <summary>The runner's Norm: the entry without uses_reindex / classes_built, compressed, the copy's folder as &lt;D&gt;.</summary>
/// <param name="pEntry">See the summary.</param>
/// <param name="pDir">See the summary.</param>
/// <returns>The helper result.</returns>
function Norm(pEntry: TJSONValue; const pDir: string): string;
begin
  if pEntry = nil then
    Exit('<null>');
  var C: TJSONValue:= TJSONValue(pEntry.Clone);
  try
    if C is TJSONObject then
    begin
      TJSONObject(C).RemovePair('uses_reindex').Free;
      TJSONObject(C).RemovePair('classes_built').Free;
    end;
    Result:= C.ToJSON.Replace(pDir.Replace('\', '\\'), '<D>');
  finally
    C.Free;
  end;
end;

function Splice(const pB: TBytes; pAt, pLen: Integer; const pIns: TBytes): TBytes;
begin
  SetLength(Result, Length(pB) - pLen + Length(pIns));
  if pAt > 0 then
    Move(pB[0], Result[0], pAt);
  if Length(pIns) > 0 then
    Move(pIns[0], Result[pAt], Length(pIns));
  var Rest: Integer:= Length(pB) - pAt - pLen;
  if Rest > 0 then
    Move(pB[pAt + pLen], Result[pAt + Length(pIns)], Rest);
end;

function ErrLines(const pText, pPattern: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in TT4e6.Lines(pText) do
    if C4Rx(L, pPattern) then
      Result:= Result + [L];
end;

function Obj(const pN, pT: string; const pKw: string = 'object'): string;
begin
  Result:= '  ' + pKw + ' ' + pN + ': ' + pT + #10'    Caption = ''' + pN + ''''#10'  end';
end;

function Bare(const pN, pT: string): string;
begin
  Result:= '  object ' + pN + ': ' + pT + #10'  end';
end;

function BodyTry(const pCls: string): string;
begin
  Result:= 'procedure ' + pCls + '.Run2;'#10'begin'#10'end;'#10#10'procedure ' + pCls + '.Run;'#10'begin'#10'  try'#10 +
    '    Run2;'#10'  except'#10'    on E: ELibOld do raise;'#10'  end;'#10'end;';
end;

function BodyUp(const pCls: string): string;
begin
  Result:= 'function ' + pCls + '.Up(const S: string): string;'#10'begin'#10'  Result:= S.OldUpper;'#10'end;';
end;

{ TDLT4e6UsesReconcileBase }

procedure TDLT4e6UsesReconcileBase.Check(const pTag: string; pOk: Boolean; const pDetail: string);
begin
  if (FNext > High(FIds)) or not FIds[FNext].StartsWith(pTag) then
    raise EUsesRecDrift.Create('t4e6 uses-reconcile twin: check order drift at #' + FNext.ToString + ' (' + pTag + ')');
  FRec.Add(FIds[FNext], pOk, pDetail);
  Inc(FNext);
end;

function TDLT4e6UsesReconcileBase.RunR(const pUnit, pRules: string; const pExtra: TArray<string>): TC4Res;
begin
  var A: TArray<string>:= ['convert-apply', '--unit', FFx.P(pUnit), '--rules', FFx.P(pRules), '--db', FDb, '--castlib',
    FFx.P('fx.castlib')];
  A:= A + pExtra;
  Result:= FFx.Run(A);
end;

function TDLT4e6UsesReconcileBase.JR(const pUnit, pRules: string; const pExtra: TArray<string>): TC4Res;
begin
  var A: TArray<string>:= ['--format', 'json'];
  A:= A + pExtra;
  Result:= RunR(pUnit, pRules, A);
end;

function TDLT4e6UsesReconcileBase.Txt(const pName: string): string;
begin
  Result:= FFx.Text(pName);
end;

procedure TDLT4e6UsesReconcileBase.Form(const pName, pIntfUses: string; const pFields: array of string;  // dl:ok too-many-parameters@b051 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Form(Name, IntfUses, Fields, ImplUses, Decls, Body, Objs, Base) signature, kept so each fixture line reads like the .ps1
  const pImplUses: string; const pDecls: array of string; const pBody: string; const pObjs: array of string; const pBase: string);
begin
  var F: string:= 'unit ' + pName + ';'#10#10'interface'#10#10'uses'#10'  ' + pIntfUses + ';'#10#10'type'#10'  T' + pName +
    ' = class(' + pBase + ')'#10;
  for var X: string in pFields do
    F:= F + '    ' + X + #10;
  for var X: string in pDecls do
    F:= F + '    ' + X + #10;
  F:= F + '  end;'#10#10'implementation'#10#10;
  if pImplUses <> '' then
    F:= F + 'uses'#10'  ' + pImplUses + ';'#10#10;
  F:= F + '{$R *.dfm}'#10#10;
  if pBody <> '' then
    F:= F + pBody + #10#10;
  FFx.Put(pName + '.pas', F + 'end.'#10);
  var D: string:= (if pBase = 'TComponent' then 'object' else 'inherited') + ' ' + pName + ': T' + pName + #10;
  for var O: string in pObjs do
    D:= D + O + #10;
  FFx.Put(pName + '.dfm', D + 'end'#10);
end;

procedure TDLT4e6UsesReconcileBase.Std(const pName, pIntfUses: string);
begin
  Form(pName, pIntfUses, ['Old1: TOld;'], '', [], '', [Obj('Old1', 'TOld')]);
end;

procedure TDLT4e6UsesReconcileBase.WriteLibs;
begin
  FFx.Put('LibOld.pas', '''
    unit LibOld;

    interface

    uses
      Classes, SysUtils;

    type
      TOld = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TOld2 = class(TComponent)
      end;

      ELibOld = class(Exception);

      TOldStrHelper = record helper for string
        function OldUpper: string;
      end;

    implementation

    function TOldStrHelper.OldUpper: string;
    begin
      Result:= UpperCase(Self);
    end;

    end.
    ''');
  FFx.Put('LibNew.pas', '''
    unit LibNew;

    interface

    uses
      Classes;

    type
      TNew = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''');
  FFx.Put('Scope.LibAl.pas', '''
    unit Scope.LibAl;

    interface

    uses
      Classes;

    type
      TAl = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TAl2 = class(TComponent)
      end;

    implementation

    end.
    ''');
  FFx.Put('Fx.DB.pas', '''
    unit Fx.DB;

    interface

    implementation

    end.
    ''');
  FFx.Put('LibTieA.pas', '''
    unit LibTieA;

    interface

    uses
      Classes;

    type
      TTie = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

    implementation

    end.
    ''');
  FFx.Put('LibTieB.pas', TRegEx.Replace(Txt('LibTieA.pas'), 'unit LibTieA;', 'unit LibTieB;', [roIgnoreCase]));
  FFx.Put('LibPicOld.pas', '''
    unit LibPicOld;

    interface

    uses
      Classes;

    type
      TSrcPic = class(TPersistent)
      private
        FData: string;
      published
        property Data: string read FData write FData;
      end;

      TPicOld = class(TComponent)
      private
        FPicture: TSrcPic;
      published
        property Picture: TSrcPic read FPicture write FPicture;
      end;

    implementation

    end.
    ''');
  FFx.Put('LibPicNew.pas', '''
    unit LibPicNew;

    interface

    uses
      Classes;

    type
      TDstGlyph = class(TPersistent)
      private
        FData: string;
      published
        property Data: string read FData write FData;
      end;

      TPicNew = class(TComponent)
      private
        FGlyph: TDstGlyph;
      published
        property Glyph: TDstGlyph read FGlyph write FGlyph;
      end;

    implementation

    end.
    ''');
  FFx.Put('LibEnum.pas', '''
    unit LibEnum;

    interface

    type
      TCastMode = (cmPlain, cmFancy);

    implementation

    end.
    ''');
  FFx.Put('LibCast.pas', '''
    unit LibCast;

    interface

    uses
      Classes, LibEnum;

    function CastPic(A: TPersistent): TPersistent;
    function CastPicMode(A: TPersistent; M: TCastMode): TPersistent;

    implementation

    function CastPic(A: TPersistent): TPersistent;
    begin
      Result:= A;
    end;

    function CastPicMode(A: TPersistent; M: TCastMode): TPersistent;
    begin
      Result:= A;
    end;

    end.
    ''');
  FFx.Put('LibAmbA.pas', '''
    unit LibAmbA;

    interface

    uses
      Classes;

    function AmbPic(A: TPersistent): TPersistent;

    implementation

    function AmbPic(A: TPersistent): TPersistent;
    begin
      Result:= A;
    end;

    end.
    ''');
  FFx.Put('LibAmbB.pas', TRegEx.Replace(Txt('LibAmbA.pas'), 'unit LibAmbA;', 'unit LibAmbB;', [roIgnoreCase]));
end;

procedure TDLT4e6UsesReconcileBase.WriteLibsMore;
begin
  // A7-7: TSolo is declared at UNIT level in LibSolo only; LibNest declares a class-level (nested) TSolo.
  FFx.Put('LibSolo.pas', TRegEx.Replace(TRegEx.Replace(Txt('LibTieA.pas'), 'unit LibTieA;', 'unit LibSolo;', [roIgnoreCase]),
    'TTie', 'TSolo', [roIgnoreCase]));
  FFx.Put('LibNest.pas', '''
    unit LibNest;

    interface

    uses
      Classes;

    type
      TNestHost = class(TComponent)
      public
        type
          TSolo = class(TComponent)
          private
            FCaption: string;
          published
            property Caption: string read FCaption write FCaption;
          end;
      end;

    implementation

    end.
    ''');
  // A7-8: a second unit whose string helper also provides OldUpper.
  FFx.Put('LibHelp2.pas', '''
    unit LibHelp2;

    interface

    type
      TOldStrHelper2 = record helper for string
        function OldUpper: string;
      end;

    implementation

    uses
      SysUtils;

    function TOldStrHelper2.OldUpper: string;
    begin
      Result:= UpperCase(Self);
    end;

    end.
    ''');
  // A7-9: TShared is declared by the watched LibOldS AND by LibDupI.
  FFx.Put('LibOldS.pas', '''
    unit LibOldS;

    interface

    uses
      Classes;

    type
      TOldS = class(TComponent)
      private
        FCaption: string;
      published
        property Caption: string read FCaption write FCaption;
      end;

      TShared = Integer;

    implementation

    end.
    ''');
  // F3: the nested-vs-unit-level shape with the names and the .dpr order SWAPPED.
  FFx.Put('LibZSolo2.pas', TRegEx.Replace(TRegEx.Replace(Txt('LibTieA.pas'), 'unit LibTieA;', 'unit LibZSolo2;', [roIgnoreCase]),
    'TTie', 'TSolo2', [roIgnoreCase]));
  FFx.Put('LibANest2.pas', TRegEx.Replace(TRegEx.Replace(Txt('LibNest.pas'), 'unit LibNest;', 'unit LibANest2;', [roIgnoreCase]),
    'TSolo', 'TSolo2', [roIgnoreCase]));
  FFx.Put('LibDupI.pas', '''
    unit LibDupI;

    interface

    type
      TShared = Integer;

    implementation

    end.
    ''');
end;

procedure TDLT4e6UsesReconcileBase.WriteForms;
const
  MARK = 'COPYRIGHT_MARK';
  MARK2 = 'EIGHT_MARKS';
begin
  Std('W1Form');
  // ENC: a CP1252 byte (0xA9) in a comment -- valid ANSI, invalid UTF-8.
  Std('EncForm');
  var T: string:= Txt('EncForm.pas').Replace('implementation', 'implementation'#13#10#13#10'{ ' + MARK + ' 2026 }');
  TFile.WriteAllBytes(FFx.P('EncForm.pas'), Splice(TEncoding.ASCII.GetBytes(T), T.IndexOf(MARK), Length(MARK), TBytes.Create(CP1252_COPYRIGHT)));
  Form('W2Form', 'Classes, LibOld', ['Old1: TOld;'], 'SysUtils', ['procedure Run;', 'procedure Run2;'], BodyTry('TW2Form'),
    [Obj('Old1', 'TOld')]);
  Form('W3Form', 'Classes, LibOld', ['Old1: TOld;'], '', ['procedure Run;'],
    'procedure TW3Form.Run;'#10'var'#10'  T: TOld;'#10'begin'#10'  T:= nil;'#10'  if T = nil then Exit;'#10'end;', [Obj('Old1', 'TOld')]);
  Form('W4Form', 'Classes, LibOld', ['Old1: TOld;', 'Old2: TOld2;'], '', [], '', [Obj('Old1', 'TOld'), Bare('Old2', 'TOld2')]);
  Form('W5Form', 'Classes, SysUtils, LibOld', ['Old1: TOld;'], '', ['function Up(const S: string): string;'], BodyUp('TW5Form'),
    [Obj('Old1', 'TOld')]);
  Form('W6Form', 'Classes, Scope.LibAl', ['Al1: TAl;'], '', [], '', [Obj('Al1', 'TAl')]);
  Form('W6bForm', 'Classes, LibAl', ['Al1: TAl;', 'Al2: TAl2;'], '', [], '', [Obj('Al1', 'TAl'), Bare('Al2', 'TAl2')]);
  Form('W7Form', 'Classes {$IFNDEF NEVERDEF}, LibOld{$ENDIF}', ['Old1: TOld;', 'Old2: TOld2;'], '', [], '',
    [Obj('Old1', 'TOld'), Bare('Old2', 'TOld2')]);
  Std('W8Form', 'Classes {$IFNDEF NEVERDEF}, LibOld{$ENDIF}');
  Std('U1Form', 'Classes, LibOld, GoneU');
  Std('D1Form', 'Classes, LibOld, Fx.DB');
  Form('D2Form', 'Classes, LibOld', ['Old1: TOld;'], 'LibNew', [], '', [Obj('Old1', 'TOld')]);
  Form('O1Form', 'Classes, LibOld', ['Old1: TOld;', 'Old2: TOld;'], '', [], '', [Obj('Old1', 'TOld'), Obj('Old2', 'TOld')]);
  Std('TieForm');
  Std('BaseForm');
  Form('DescForm', 'Classes, LibOld, BaseForm', ['Old3: TOld;'], '', [], '', [Obj('Old1', 'TOld', 'inherited'), Obj('Old3', 'TOld')],
    'TBaseForm');
  // ENC2: eight CP1252 0xA9 bytes before `Run2;` (byte column 8 past the character column).
  Form('Enc2Form', 'Classes, LibOld', ['Old1: TOld;'], '', ['procedure Run;', 'procedure Run2;'],
    'procedure TEnc2Form.Run2;'#10'begin'#10'end;'#10#10'procedure TEnc2Form.Run;'#10'var'#10'  S: string;'#10'begin'#10 +
    '  S:= ''' + MARK2 + '''; Run2;'#10'end;', [Obj('Old1', 'TOld')]);
  T:= Txt('Enc2Form.pas');
  var Eight: TBytes;
  SetLength(Eight, ENC2_MARKS);
  for var I: Integer:= 0 to High(Eight) do
    Eight[I]:= CP1252_COPYRIGHT;
  TFile.WriteAllBytes(FFx.P('Enc2Form.pas'), Splice(TEncoding.ASCII.GetBytes(T), T.IndexOf(MARK2), Length(MARK2), Eight));
  // B2: Desc2Form uses its ancestor's Old2 in CODE only.
  Form('Base2Form', 'Classes, LibOld', ['Old1: TOld;', 'Old2: TOld;'], '', [], '', [Obj('Old1', 'TOld'), Obj('Old2', 'TOld')]);
  Form('Desc2Form', 'Classes, LibOld, Base2Form', ['Old3: TOld;'], '', ['procedure Run;'],
    'procedure TDesc2Form.Run;'#10'begin'#10'  Old2.Caption:= ''x'';'#10'end;', [Obj('Old1', 'TOld', 'inherited'), Obj('Old3', 'TOld')],
    'TBase2Form');
  // A8-1 / A8-4
  Std('TieUForm');
  Form('TieMForm', 'Classes, LibOld', ['Old1: TOld;'], 'LibTieA', [], '', [Obj('Old1', 'TOld')]);
  // A8-3: W2Form with a comment glued to the implementation keyword.
  Form('W2iForm', 'Classes, LibOld', ['Old1: TOld;'], 'SysUtils', ['procedure Run;', 'procedure Run2;'], BodyTry('TW2iForm'),
    [Obj('Old1', 'TOld')]);
  FFx.Put('W2iForm.pas', TRegEx.Replace(Txt('W2iForm.pas'), '(?m)^implementation\r?$', 'implementation{ glued }', [roIgnoreCase]));
  // A7-6: --only Old0 leaves Old1..Old5 AND X2: TOld2.
  Form('O2Form', 'Classes, LibOld', ['Old0: TOld;', 'Old1: TOld;', 'Old2: TOld;', 'Old3: TOld;', 'Old4: TOld;', 'Old5: TOld;',
    'X2: TOld2;'], '', [], '', [Obj('Old0', 'TOld'), Obj('Old1', 'TOld'), Obj('Old2', 'TOld'), Obj('Old3', 'TOld'), Obj('Old4', 'TOld'),
    Obj('Old5', 'TOld'), Bare('X2', 'TOld2')]);
  Std('SoloForm');
  Form('W5bForm', 'Classes, SysUtils, LibOld, LibHelp2', ['Old1: TOld;'], '', ['function Up(const S: string): string;'],
    BodyUp('TW5bForm'), [Obj('Old1', 'TOld')]);
  Form('SecForm', 'Classes, LibOldS', ['Old1: TOldS;', 'X: TShared;'], 'LibDupI', [], '', [Obj('Old1', 'TOldS')]);
  Std('TieCForm');
  Std('TieRForm', 'Classes, LibOld, LibTieB');
  Std('TieR2Form', 'Classes, LibOld, LibTieB');
  Std('TieSForm');
  Std('Solo2Form');
  Form('AmpForm', 'Classes, LibOld', ['&implementation: Integer;', 'E1: ELibOld;', 'Old1: TOld;'], '', [], '', [Obj('Old1', 'TOld')]);
  Std('CvForm');
  Std('CvUForm');
  Std('CvPForm', 'Classes, LibOld, LibNew');
  // N-06: CvPForm with its interface uses clause moved into CvIForm.Uses.inc.
  Std('CvIForm', 'Classes, LibOld, LibNew');
  FFx.Put('CvIForm.Uses.inc', 'uses'#10'  Classes, LibOld, LibNew;'#10);
  FFx.Put('CvIForm.pas', Txt('CvIForm.pas').Replace('uses'#13#10'  Classes, LibOld, LibNew;', '{$I CvIForm.Uses.inc}'));
  Form('SecIForm', 'Classes, LibOldS', ['Old1: TOldS;'], 'LibDupI', ['procedure Run;'],
    'procedure TSecIForm.Run;'#10'var'#10'  X: TShared;'#10'begin'#10'  X:= 0;'#10'  if X = 0 then Exit;'#10'end;', [Obj('Old1', 'TOldS')]);
  for var I: Integer:= Low(CAST_CASES) to High(CAST_CASES) do
  begin
    var Cf: string:= CAST_CASES[I, 0];
    Form(Cf, 'Classes, LibPicOld', ['pic1: TPicOld;'], '', ['procedure Setup;'],
      'procedure T' + Cf + '.Setup;'#10'begin'#10'  pic1.Picture.Data := ''seed'';'#10'end;',
      ['  object pic1: TPicOld'#10'    Picture.Data = ''seed'''#10'  end']);
  end;
  FFx.Put('P.dpr', 'program P;'#10#10'uses'#10 +
    '  LibOld, LibNew, Scope.LibAl, Fx.DB, LibTieA, LibTieB, LibPicOld, LibPicNew, LibEnum, LibCast, LibAmbA, LibAmbB,'#10 +
    '  W1Form, W2Form, W3Form, W4Form, W5Form, W6Form, W6bForm, W7Form, W8Form, U1Form, D1Form, D2Form, O1Form,'#10 +
    '  LibSolo, LibNest, LibHelp2, LibOldS, LibDupI,'#10 +
    '  TieForm, BaseForm, DescForm, CastForm, CastEForm, AmbForm, AmbUForm, EncForm, Enc2Form, NfForm, Base2Form, Desc2Form,'#10 +
    '  TieUForm, TieMForm, W2iForm, O2Form, SoloForm, W5bForm, SecForm, SecIForm,'#10 +
    '  LibANest2, LibZSolo2, TieCForm, TieRForm, TieR2Form, TieSForm, Solo2Form, AmpForm, CvForm, CvUForm, CvPForm, CvIForm;'#10#10 +
    'begin'#10'end.');
end;

procedure TDLT4e6UsesReconcileBase.WriteBooks;
const
  CAP = '#link Caption <- Caption'#10;
  PIC = '#convert TPicOld -> TPicNew'#10'#link Glyph <- Picture : ';
begin
  FFx.Put(OLD_RULES, '#convert TOld -> TNew'#10 + CAP + '#unuse LibOld'#10);
  FFx.Put(AL_RULES, '#convert TAl -> TNew'#10 + CAP + '#unuse LibAl'#10);
  FFx.Put('gone.rules', '#convert TOld -> TNew'#10 + CAP + '#unuse GoneU'#10);
  FFx.Put('db.rules', '#convert TOld -> TNew'#10 + CAP + '#unuse LibOld'#10'#use DB'#10);
  FFx.Put('tie.rules', '#convert TOld -> TTie'#10 + CAP);
  FFx.Put('cast.rules', PIC + 'CastA'#10);
  FFx.Put('caste.rules', PIC + 'CastE'#10'#unuse LibPicOld'#10);
  FFx.Put('amb.rules', PIC + 'CastAmb'#10);
  FFx.Put('ambu.rules', PIC + 'CastAmb'#10'#use LibAmbA'#10);
  FFx.Put('nf.rules', PIC + 'CastNf'#10);
  FFx.Put('tieu.rules', '#convert TOld -> TTie'#10 + CAP + '#use LibTieA'#10);
  FFx.Put('solo.rules', '#convert TOld -> TSolo'#10 + CAP);
  FFx.Put('tiec.rules', '#convert TOld -> TTie, LibTieA'#10 + CAP);
  FFx.Put('tier.rules', '#convert TOld -> TTie'#10 + CAP + '#unuse LibTieB'#10);
  FFx.Put('tier2.rules', '#convert TOld -> TTie'#10 + CAP + '#unuse LibTieB'#10'#use LibTieA'#10);
  FFx.Put('ties.rules', '#convert TOld -> TTie'#10 + CAP + '#useswap LibAmbA -> LibTieA'#10);
  FFx.Put('solo2.rules', '#convert TOld -> TSolo2'#10 + CAP);
  FFx.Put('cv.rules', '#convert TOld -> TNew, LibNew'#10 + CAP);
  FFx.Put('cvu.rules', '#unuse LibOld'#10'#convert TOld -> TNew, LibNew'#10 + CAP);
  FFx.Put('olds.rules', '#convert TOldS -> TNew'#10 + CAP + '#unuse LibOldS'#10);
  FFx.Put('fx.castlib', 'cast CastA'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  pas     ''{dst}.Assign(CastPic({src}));'''#10'end'#10#10 +
    'cast CastE'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  pas     ''{dst}.Assign(CastPicMode({src}, cmFancy));'''#10'end'#10#10 +
    'cast CastAmb'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  pas     ''{dst}.Assign(AmbPic({src}));'''#10'end'#10#10 +
    'cast CastNf'#10'  accepts TSrcPic'#10'  yields  TDstGlyph'#10'  pas     ''{dst}.Assign(NoSuchPic({src}));'''#10'end');
end;

procedure TDLT4e6UsesReconcileBase.DryRunChecks;  // dl:ok cyclomatic-complexity@5761, cognitive-complexity@ebd1 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- one straight-line Check per runner Check; the count is the copied and-chains, no branching
begin
  FFx.IndexProject(FFx.P('P.dpr'), FDb);
  Check('V ', TFile.Exists(FDb));

  var R: TC4Res:= JR('W1Form.pas', OLD_RULES);
  var Rm: TArray<TJSONObject>:= Rows(R, 'remove');
  Check('W1 every', (R.Code = 0) and (Length(Rm) = 1) and SameText(C4Str(Rm[0], 'unit'), 'LibOld') and
    SameText(C4Str(Rm[0], 'source'), 'rule') and SameText(C4Str(R.J, 'uses_reconcile'), 'on'), R.Out);
  Check('W1 ...', (R.J <> nil) and NumIs(R.J, 'uses_kept', 0) and NumIs(R.J, 'uses_moved', 0) and NotNull(R.J, 'uses_unresolved') and
    (C4Len(R.J, 'uses_unresolved') = 0), R.Out);

  R:= JR('EncForm.pas', OLD_RULES);
  Check('ENC ', (R.Code = 0) and SameText(C4Str(R.J, 'uses_reconcile'), 'on') and (Length(Rows(R, 'remove')) = 1), R.Out);
  R:= JR('Enc2Form.pas', OLD_RULES);
  Check('ENC2 ', (R.Code = 0) and SameText(C4Str(R.J, 'uses_reconcile'), 'on') and (Length(Rows(R, 'remove')) = 1), R.Out);

  R:= JR('W2Form.pas', OLD_RULES);
  Rm:= Rows(R, 'remove');
  Check('W2 (ruling', (R.Code = 0) and (Length(Rm) = 1) and SameText(C4Str(Rm[0], 'unit'), 'LibOld'), R.Out);
  Check('W2 ... the remove', (Length(Rm) = 1) and SameText(Need(Rm[0]), 'ELibOld') and NumIs(Need0(Rm[0]), 'line', LINE_W2_DANGLING) and
    SameText(C4Str(Need0(Rm[0]), 'section'), 'implementation'), RowsJson(Rm));
  Check('W2 ... and warns', HasKind(R, DANGLING), KindsText(R));

  R:= JR('W3Form.pas', OLD_RULES);
  Rm:= Rows(R, 'remove');
  Check('W3 ', (Length(Rm) = 1) and SameText(Need(Rm[0]), 'TOld'), R.Out);

  R:= JR('W4Form.pas', OLD_RULES);
  var Kp: TArray<TJSONObject>:= Rows(R, 'kept');
  Check('W4 a second', (R.Code = 0) and (Length(Kp) = 1) and SameText(C4Str(Kp[0], 'unit'), 'LibOld') and (Length(Rows(R, 'remove')) = 0) and
    NumIs(R.J, 'uses_kept', 1), R.Out);
  Check('W4 ... needed_by', (Length(Kp) = 1) and SameText(Need(Kp[0]), 'Old2: TOld2') and NumIs(Need0(Kp[0]), 'line', LINE_W4_KEEPER),
    RowsJson(Kp));
  var N: Integer:= 0;
  for var W: string in Warnings(R) do
    if C4Rx(W, '^line 3: warning: #unuse LibOld kept LibOld -- still needed by \.dfm component\(s\) Old2: TOld2') then
      Inc(N);
  Check('W4 ... `kept`', HasKind(R, 'unit-rule-kept') and (N = 1), string.Join(' | ', Warnings(R)));

  R:= JR('W5Form.pas', OLD_RULES);
  Rm:= Rows(R, 'remove');
  Check('W5 ', (Length(Rm) = 1) and C4Rx(Need(Rm[0]), 'OldUpper'), R.Out);

  R:= JR('W6Form.pas', AL_RULES);
  Rm:= Rows(R, 'remove');
  Check('W6 ', (Length(Rm) = 1) and SameText(C4Str(Rm[0], 'unit'), 'Scope.LibAl') and SameText(C4Str(Rm[0], 'rule'), '#unuse LibAl'), R.Out);
  R:= JR('W6bForm.pas', AL_RULES);
  Kp:= Rows(R, 'kept');
  Check('W6b ', (Length(Kp) = 1) and SameText(C4Str(Kp[0], 'unit'), 'LibAl') and SameText(Need(Kp[0]), 'Al2: TAl2'), R.Out);

  R:= JR('W7Form.pas', OLD_RULES);
  Check('W7 ', (R.Code = 0) and Falsy(R.J, 'refused') and (Length(Rows(R, 'kept')) = 1), R.Out);
  R:= RunR('W8Form.pas', OLD_RULES);
  Check('W8 ', (R.Code = 1) and ContainsText(R.Out, 'REFUSED: W8Form.pas: "LibOld" sits inside a conditional ({$IF...}) region of ' +
    'the interface uses clause -- unit rules not applied to this unit'), R.Out);

  R:= JR('U1Form.pas', 'gone.rules');
  Kp:= Rows(R, 'kept');
  Check('U1 ', (Length(Kp) = 1) and SameText(C4Str(Kp[0], 'unit'), 'GoneU') and HasKind(R, 'unit-rule-unverified'), R.Out);
  N:= 0;
  for var W: string in Warnings(R) do
    if C4Rx(W, 'GoneU') and ContainsText(W, 'pass the platform library --db (resolve-dbs --platform Win32|Win64)') then
      Inc(N);
  Check('A7-10 ', N = 1, string.Join(' | ', Warnings(R)));

  R:= JR('D1Form.pas', 'db.rules');
  Check('D1 ', (R.Code = 0) and (CountActions(R, [], 'DB') = 0), R.Out);

  R:= JR('D2Form.pas', OLD_RULES);
  var Mv: TArray<TJSONObject>:= Rows(R, 'moved');
  Check('D2 ', (Length(Mv) = 1) and SameText(C4Str(Mv[0], 'unit'), 'LibNew') and SameText(C4Str(Mv[0], 'section'), 'interface') and
    NumIs(R.J, 'uses_moved', 1), R.Out);

  R:= JR('DescForm.pas', OLD_RULES);
  Kp:= Rows(R, 'kept');
  Check('DESC ', (R.Code = 0) and Falsy(R.J, 'refused') and (Length(Kp) = 1) and SameText(Need(Kp[0]), 'Old1: TOld'), R.Out);

  R:= JR('O1Form.pas', OLD_RULES, ['--only', 'Old1']);
  var Sk: TArray<TJSONObject>:= Rows(R, 'skipped');
  Check('O1 --only', (Length(Sk) = 1) and SameText(C4Str(Sk[0], 'unit'), 'LibOld') and
    SameText(C4Str(Sk[0], 'reason'), 'would leave 1 unconverted instance(s) of TOld') and SameText(C4Str(Sk[0], 'rule'), '#unuse LibOld') and
    (Length(Rows(R, 'kept')) = 0), R.Out);
  N:= 0;
  for var W: string in Warnings(R) do
    if SameText(W, 'line 3: warning: #unuse LibOld skipped -- it would leave 1 unconverted instance(s) of TOld left out by --only; ' +
      'LibOld kept in uses') then
      Inc(N);
  Check('O1 ... and', N = 1, string.Join(' | ', Warnings(R)));

  // OWNER RULING 2026-10-11: an unsettled bare To-type tie is REFUSED with qualify_fixes[].
  R:= JR('TieForm.pas', 'tie.rules');
  var Qf: TArray<TJSONObject>:= C4Objs(R.J, 'qualify_fixes');
  Check('A3 ', C4IsTrue(R.J, 'refused') and C4Rx(C4Str(R.J, 'reason'),  // dl:ok boolean-expression-complexity@4a65 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Check condition copied as one expression
    'the bare name TTie is ambiguous.*LibTieA\.TTie \(not in the unit''s uses\), LibTieB\.TTie \(not in the unit''s uses\)') and
    (Length(Qf) = 1) and SameText(C4Str(Qf[0], 'side'), 'to') and SameText(C4Str(Qf[0], 'outcome'), 'refused') and
    SameText(JoinField(Qf[0], 'suggestions', 'candidate'), 'LibTieA.TTie,LibTieB.TTie') and
    SameText(JoinField(Qf[0], 'suggestions', 'alternative'), '#use LibTieA,#use LibTieB') and
    not C4Rx(Txt('TieForm.pas'), 'LibTie'), R.Out);
  var Sg: TArray<TJSONObject>:= nil;
  if Length(Qf) > 0 then
    Sg:= C4Objs(Qf[0], 'suggestions');
  Check('A8-2 ', (Length(Qf) = 1) and NumIs(Qf[0], 'rule_line', 1) and SameText(C4Str(Qf[0], 'current'), '#convert TOld -> TTie') and  // dl:ok boolean-expression-complexity@773d -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Check condition copied as one expression
    (Length(Sg) >= 2) and SameText(C4Str(Sg[0], 'replacement'), '#convert TOld -> LibTieA.TTie') and
    SameText(C4Str(Sg[1], 'replacement'), '#convert TOld -> LibTieB.TTie'), RowsJson(Qf));

  // A8-1 / A8-4: a #use resolves the To-type tie, in the INTERFACE.
  R:= JR('TieUForm.pas', 'tieu.rules');
  var Ad: TArray<TJSONObject>:= RowsU(R, 'add', 'LibTieA');
  Check('A8-1 #use', (R.Code = 0) and not HasKind(R, AMBIGUOUS) and (C4Len(R.J, 'uses_unresolved') = 0), R.Out);
  Check('A8-1 ...', (Length(Ad) = 1) and SameText(C4Str(Ad[0], 'section'), 'interface') and SameText(C4Str(Ad[0], 'rule'), '#use LibTieA'),
    JTxt(R.J, 'uses'));
  R:= JR('TieMForm.pas', 'tieu.rules');
  Mv:= Rows(R, 'moved');
  Check('A8-4 ', (R.Code = 0) and (Length(Mv) = 1) and SameText(C4Str(Mv[0], 'unit'), 'LibTieA') and  // dl:ok boolean-expression-complexity@24ad -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Check condition copied as one expression
    SameText(C4Str(Mv[0], 'section'), 'interface') and (Length(Rows(R, 'add')) = 0) and not HasKind(R, AMBIGUOUS), R.Out);

  // A8-3: 'implementation{comment}' is still the implementation keyword.
  R:= JR('W2iForm.pas', OLD_RULES);
  Rm:= Rows(R, 'remove');
  Check('A8-3 ', (Length(Rm) = 1) and SameText(Need(Rm[0]), 'ELibOld') and NumIs(Need0(Rm[0]), 'line', LINE_W2_DANGLING) and
    SameText(C4Str(Need0(Rm[0]), 'section'), 'implementation'), RowsJson(Rm));

  R:= JR('O2Form.pas', OLD_RULES, ['--only', 'Old0']);
  Check('A7-6 ', (R.Code = 0) and (Length(Rows(R, 'kept')) = 1) and (Length(Rows(R, 'skipped')) = 0), R.Out);
  R:= JR('SoloForm.pas', 'solo.rules');
  Check('A7-7 ', (R.Code = 0) and not HasKind(R, AMBIGUOUS) and (C4Len(R.J, 'uses_unresolved') = 0), R.Out);
  R:= JR('W5bForm.pas', OLD_RULES);
  Rm:= Rows(R, 'remove');
  Check('A7-8 ', (Length(Rm) = 1) and (C4Len(Rm[0], 'needed_by') = 0) and not HasKind(R, DANGLING), R.Out);

  // review fix wave
  R:= JR('TieCForm.pas', 'tiec.rules');
  Check('F1 ', (R.Code = 0) and not HasKind(R, AMBIGUOUS) and (C4Len(R.J, 'uses_unresolved') = 0), R.Out);
  R:= JR('TieRForm.pas', 'tier.rules');
  Check('F2 #unuse', HasKind(R, AMBIGUOUS) and (CountActions(R, ['remove', 'kept'], 'LibTieB') = 1), R.Out);
  R:= JR('TieR2Form.pas', 'tier2.rules');
  N:= 0;
  for var O: TJSONObject in RowsU(R, 'add', 'LibTieA') do
    if SameText(C4Str(O, 'section'), 'interface') then
      Inc(N);
  Check('F2 ... +', not HasKind(R, AMBIGUOUS) and (Length(RowsU(R, 'remove', 'LibTieB')) = 1) and (N = 1), R.Out);
  R:= JR('TieSForm.pas', 'ties.rules');
  N:= 0;
  for var O: TJSONObject in C4Objs(R.J, 'qualify_fixes') do
    if SameText(C4Str(O, 'name'), 'TTie') and SameText(C4Str(O, 'outcome'), 'refused') then
      Inc(N);
  Check('F-minor #useswap', C4IsTrue(R.J, 'refused') and (N = 1) and (Length(RowsU(R, 'add', 'LibTieA')) = 0) and
    not C4Rx(Txt('TieSForm.pas'), 'LibTie'), R.Out);
  R:= JR('Solo2Form.pas', 'solo2.rules');
  Check('F3 ', not HasKind(R, AMBIGUOUS) and HasKind(R, 'field-retyped') and not C4Rx(R.Out, 'LibANest2'), R.Out);
  R:= JR('AmpForm.pas', OLD_RULES);
  Rm:= Rows(R, 'remove');
  Check('F-minor &impl', (Length(Rm) = 1) and SameText(Need(Rm[0]), 'ELibOld') and SameText(C4Str(Need0(Rm[0]), 'section'), 'interface'),
    R.Out);
  R:= JR('CvForm.pas', 'cv.rules');
  Ad:= Rows(R, 'add');
  Check('F4 #convert', (R.Code = 0) and (Length(Ad) = 1) and SameText(C4Str(Ad[0], 'unit'), 'LibNew') and  // dl:ok boolean-expression-complexity@7230 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Check condition copied as one expression
    SameText(C4Str(Ad[0], 'section'), 'interface') and NumIs(Ad[0], 'line', LINE_F4_ADD) and SameText(C4Str(Ad[0], 'rule'), '#convert') and
    SameText(C4Str(Ad[0], 'source'), 'rule') and NumIs(R.J, 'uses_added', 1), JTxt(R.J, 'uses'));
  R:= JR('CvUForm.pas', 'cvu.rules');
  Ad:= Rows(R, 'add');
  Check('F4 ... with', (R.Code = 0) and (Length(Ad) = 1) and SameText(C4Str(Ad[0], 'unit'), 'LibNew') and  // dl:ok boolean-expression-complexity@ccf9 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Check condition copied as one expression
    SameText(C4Str(Ad[0], 'section'), 'interface') and SameText(C4Str(Ad[0], 'rule'), '#convert') and
    SameText(C4Str(Ad[0], 'source'), 'rule') and NumIs(R.J, 'uses_added', 1) and NumIs(R.J, 'uses_removed', 1), JTxt(R.J, 'uses'));
  R:= JR('CvPForm.pas', 'cv.rules');
  Check('F4 control', (R.Code = 0) and (Length(Rows(R, 'add')) = 0) and NumIs(R.J, 'uses_added', 0), JTxt(R.J, 'uses'));
  // N-06: the same with the interface clause in an include
  var CiBefore: string:= Txt('CvIForm.pas') + '|' + Txt('CvIForm.Uses.inc');
  R:= JR('CvIForm.pas', 'cv.rules');
  Check('N06 LibNew', (R.Code = 0) and (Length(Rows(R, 'add')) = 0) and NumIs(R.J, 'uses_added', 0), JTxt(R.J, 'uses'));
  Check('N06 the dry', (Txt('CvIForm.pas') + '|' + Txt('CvIForm.Uses.inc')) = CiBefore, '');
  // A7-9: an interface name is not satisfied by an implementation-only unit
  R:= JR('SecForm.pas', 'olds.rules');
  Rm:= Rows(R, 'remove');
  Check('A7-9 TShared', (Length(Rm) = 1) and SameText(C4Str(Rm[0], 'unit'), 'LibOldS') and SameText(Need(Rm[0]), 'TShared') and
    SameText(C4Str(Need0(Rm[0]), 'section'), 'interface'), R.Out);
  R:= JR('SecIForm.pas', 'olds.rules');
  Rm:= Rows(R, 'remove');
  Check('A7-9 control', (Length(Rm) = 1) and SameText(C4Str(Rm[0], 'unit'), 'LibOldS') and (C4Len(Rm[0], 'needed_by') = 0) and
    not HasKind(R, DANGLING), R.Out);
end;

procedure TDLT4e6UsesReconcileBase.CastAndReindexChecks;  // dl:ok cyclomatic-complexity@be45 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's X / L / C / I2 / K sequence; the count is the copied and-chains
begin
  // 1.27.0: a cast link writes NO .pas access site; A1 pins the per-site refusal and the ABSENCE of reconcile adds.
  var R: TC4Res;
  for var I: Integer:= Low(CAST_CASES) to High(CAST_CASES) do
  begin
    var F: string:= CAST_CASES[I, 0];
    R:= JR(F + '.pas', CAST_CASES[I, 1]);
    var Cr: TArray<TJSONObject>:= nil;
    if R.J <> nil then
      for var O: TJSONObject in C4Objs(R.J, 'items') do
        if SameText(C4Str(O, 'kind'), 'cast-not-applied') and SameText(C4Str(O, 'instance'), 'pic1') and NumIs(O, 'line', LINE_CAST_SITE) then
          Cr:= Cr + [O];
    Check(IdA1a(F, CAST_CASES[I, 2]), (R.Code = 0) and (Length(Cr) = 1) and SameText(C4Str(Cr[0], 'value'), CAST_CASES[I, 2]) and
      C4Rx(C4Str(Cr[0], 'text'), F + '\.pas:20 pic1\.Picture') and C4Rx(C4Str(Cr[0], 'text'), 'convert this access site by hand'), R.Out);
    var Rec: Integer:= 0;
    for var O: TJSONObject in Rows(R, 'add') do
      if SameText(C4Str(O, 'source'), 'reconcile') then
        Inc(Rec);
    Check(IdA1b(F), (Rec = 0) and UsesUnresolvedEmpty(R) and not HasKind(R, AMBIGUOUS) and not HasKind(R, 'cast-applied'), R.Out);
  end;

  // N1: --no-reconcile-uses is 1.26.6
  R:= JR('W2Form.pas', OLD_RULES, ['--no-reconcile-uses']);
  var Rm: TArray<TJSONObject>:= Rows(R, 'remove');
  Check('N1 --no', (R.Code = 0) and SameText(C4Str(R.J, 'uses_reconcile'), 'off') and (Length(Rm) = 1) and
    (C4Len(Rm[0], 'needed_by') = 0) and not HasKind(R, DANGLING), R.Out);
  R:= JR('W4Form.pas', OLD_RULES, ['--no-reconcile-uses']);
  Check('N1 ... W4', (R.Code = 0) and (Length(Rows(R, 'remove')) = 1) and (Length(Rows(R, 'kept')) = 0), R.Out);
  R:= RunR('DescForm.pas', OLD_RULES, ['--no-reconcile-uses']);
  Check('N1 ... DESC', (R.Code = 1) and ContainsText(R.Out,
    'REFUSED: #unuse LibOld would leave 1 unconverted instance(s) of TOld -- unit not changed'), R.Out);
  R:= JR('D2Form.pas', OLD_RULES, ['--no-reconcile-uses']);
  Check('N1 ... D2', (R.Code = 0) and (C4Len(R.J, 'uses') = 1) and (Length(Rows(R, 'moved')) = 0), R.Out);

  // R: the re-index step
  R:= JR('W1Form.pas', OLD_RULES);
  var Ur: TJSONValue:= nil;
  if R.J <> nil then
    Ur:= R.J.FindValue('uses_reindex');
  Check('R1 ', (Ur <> nil) and (Ur is not TJSONNull) and SameText(C4Str(Ur, 'status'), 'dry-run') and SameText(C4Str(Ur, 'db'), FDb) and
    SameText(C4Str(Ur, 'project'), FFx.P('P.dpr')), JTxt(R.J, 'uses_reindex'));
  var Other: string:= FFx.P('other.sqlite');
  TFile.Copy(FDb, Other, True);
  var HOther: TBytes:= TFile.ReadAllBytes(Other);
  R:= JR('W1Form.pas', OLD_RULES, ['--apply', '--no-backup']);
  Check('R2 --apply', (R.Code = 0) and SameText(PStr(R.J, 'uses_reindex.status'), 'done') and SameText(PStr(R.J, 'uses_reindex.db'), FDb),
    R.Out);
  Check('R2 ... a DB', C4SameBytes(TFile.ReadAllBytes(Other), HOther));
  R:= JR('W1Form.pas', OLD_RULES);
  Check('I1 ', (R.Code = 0) and (CountActions(R, ['add', 'remove', 'moved', 'kept']) = 0), R.Out);
  R:= JR('W4Form.pas', OLD_RULES, ['--apply', '--no-backup', '--no-reindex']);
  Check('R3 ', (R.Code = 0) and SameText(PStr(R.J, 'uses_reindex.status'), 'off'), JTxt(R.J, 'uses_reindex'));

  // B1: batch entries equal single runs (the runner also runs W6Form single; its result is unused)
  var SingleW2: TJSONValue:= JR('W2Form.pas', OLD_RULES).J;
  JR('W6Form.pas', AL_RULES);
  var B: TC4Res:= FFx.Run(['convert-apply', '--unit', FFx.P('W2Form.pas'), '--unit', FFx.P('W3Form.pas'), '--rules', FFx.P(OLD_RULES),
    '--db', FDb, '--format', 'json']);
  var S2: TJSONValue:= JR('W3Form.pas', OLD_RULES).J;
  Check('B1 ', (B.J <> nil) and (UnitAt(B.J, 0) <> nil) and (UnitAt(B.J, 1) <> nil) and (SingleW2 <> nil) and (S2 <> nil) and  // dl:ok boolean-expression-complexity@80d9 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin copies the runner one for one -- the runner's Check condition copied as one expression
    SameText(JTxt(UnitAt(B.J, 0), 'uses'), JTxt(SingleW2, 'uses')) and SameText(JTxt(UnitAt(B.J, 1), 'uses'), JTxt(S2, 'uses')), B.Out);
end;

procedure TDLT4e6UsesReconcileBase.BatchApplyChecks(const pB2: array of string);

  function ApplyJ(const pDir: string; const pUnits: array of string; const pExtra: TArray<string> = nil): TJSONValue;
  begin
    var A: TArray<string>:= ['convert-apply'];
    for var U: string in pUnits do
      A:= A + ['--unit', TPath.Combine(pDir, U + '.pas')];
    A:= A + ['--rules', TPath.Combine(pDir, OLD_RULES), '--db', TPath.Combine(pDir, 'fx.sqlite'), '--apply', '--no-backup', '--format',
      'json'] + pExtra;
    Result:= FFx.Run(A).J;
  end;

begin
  // pB2 = batch, single, ctl copies, each indexed into its own project DB.
  for var D: string in pB2 do
    FFx.IndexProject(TPath.Combine(D, 'P.dpr'), TPath.Combine(D, 'fx.sqlite'));
  var Bb: TJSONValue:= ApplyJ(pB2[0], ['Base2Form', 'Desc2Form']);
  var Sb: TJSONValue:= ApplyJ(pB2[1], ['Base2Form']);
  var Sd: TJSONValue:= ApplyJ(pB2[1], ['Desc2Form']);
  var Nb: string:= (if Bb <> nil then Norm(UnitAt(Bb, 1), pB2[0]) else '<null>');
  var Ns: string:= Norm(Sd, pB2[1]);
  Check('B2 batch', (Bb <> nil) and SameText(PStr(Bb, 'units[0].uses_reindex.status'), 'done') and
    SameText(PStr(Bb, 'units[1].uses_reindex.status'), 'done') and SameText(PStr(Sb, 'uses_reindex.status'), 'done') and
    SameText(PStr(Sd, 'uses_reindex.status'), 'done'), 'batch: ' + JTxt(UnitAt(Bb, 0), 'uses_reindex') + ' ' +
    JTxt(UnitAt(Bb, 1), 'uses_reindex') + ' single: ' + JTxt(Sd, 'uses_reindex'));
  Check('B2 ... Desc2Form''s', SameText(Nb, Ns), 'batch : ' + Nb + #10'      single: ' + Ns);
  Check('B2 ... and the written', SameText(TFile.ReadAllText(TPath.Combine(pB2[0], 'Desc2Form.pas')),
    TFile.ReadAllText(TPath.Combine(pB2[1], 'Desc2Form.pas'))) and SameText(TFile.ReadAllText(TPath.Combine(pB2[0], 'Desc2Form.dfm')),
    TFile.ReadAllText(TPath.Combine(pB2[1], 'Desc2Form.dfm'))));
  var Cb: TJSONValue:= ApplyJ(pB2[2], ['Base2Form', 'Desc2Form'], ['--no-reindex']);
  var Nc: string:= (if Cb <> nil then Norm(UnitAt(Cb, 1), pB2[2]) else '<null>');
  Check('B2 positive', (Cb <> nil) and SameText(PStr(Cb, 'units[1].uses_reindex.status'), 'off') and not SameText(Nc, Ns), 'control: ' + Nc);
end;

function TDLT4e6UsesReconcileBase.Dcc(const pDpr: string; const pUnits: array of string): string;
begin
  FFx.Put(pDpr + '.dpr', 'program ' + pDpr + ';'#10#10'uses'#10'  ' + string.Join(', ', pUnits) + ';'#10#10'begin'#10'end.');
  var W: string:= FFx.Work;
  Result:= TT4e6.GatedBat(W, ['cd /d "' + W + '"', 'dcc64 -Q -B -NSSystem;Scope -E"' + W + '\bin" -NU"' + W + '\dcu" ' + pDpr + '.dpr']).StdOut;
end;

function TDLT4e6UsesReconcileBase.DfmLoads(const pPaths: TArray<string>): TArray<string>;
begin
  var Dir: string:= FFx.P('dfmloadcheck');
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TDLPaths.Repo('tests\tools\checkers\DfmLoadCheck.dpr'), TPath.Combine(Dir, 'DfmLoadCheck.dpr'), True);
  TT4e6.GatedBat(Dir, ['cd /d "' + Dir + '"', 'dcc64 -Q -B -NSSystem DfmLoadCheck.dpr']);
  var Exe: string:= TPath.Combine(Dir, 'DfmLoadCheck.exe');
  Result:= ['FAIL <checker>: DfmLoadCheck.exe could not be built (rsvars.bat / dcc64)'];
  if not TFile.Exists(Exe) then
    Exit;
  Result:= ErrLines(TDLProcess.Run(Exe, pPaths).Both, '^FAIL ');
end;

procedure TDLT4e6UsesReconcileBase.ApplyCompileChecks;  // dl:ok method-order@ff03 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  FFx.IndexProject(FFx.P('P.dpr'), FDb);
  RunR('W1Form.pas', OLD_RULES, ['--apply', '--no-backup']);
  RunR('W4Form.pas', OLD_RULES, ['--apply', '--no-backup', '--no-reindex']);
  var Written: TArray<string>:= [FFx.P('W1Form.dfm'), FFx.P('W4Form.dfm')];
  var R: TC4Res;
  for var I: Integer:= Low(APPLY_CASES) to High(APPLY_CASES) do
  begin
    R:= RunR(APPLY_CASES[I, 0] + '.pas', APPLY_CASES[I, 1], ['--apply', '--no-backup']);
    Check(IdX(APPLY_CASES[I, 0]), R.Code = 0, R.Out);
    Written:= Written + [FFx.P(APPLY_CASES[I, 0] + '.dfm')];
  end;
  R:= RunR('O1Form.pas', OLD_RULES, ['--apply', '--no-backup', '--only', 'Old1']);
  Written:= Written + [FFx.P('O1Form.dfm')];
  Check('X O1Form', R.Code = 0, R.Out);
  Check('X W7 ', Txt('W7Form.pas').Contains('{$IFNDEF NEVERDEF}, LibOld{$ENDIF}'), Txt('W7Form.pas'));
  Check('X W6 ', not C4Rx(Txt('W6Form.pas'), 'LibAl') and C4Rx(Txt('W6Form.pas'), 'LibNew'), Txt('W6Form.pas'));
  Check('X D1 ', not C4Rx(Txt('D1Form.pas'), '\bDB\b(?<!Fx\.DB)'), Txt('D1Form.pas'));

  var Bad: TArray<string>:= DfmLoads(Written);
  Check('L ', Length(Bad) = 0, string.Join(' | ', Bad));

  TDirectory.CreateDirectory(FFx.P('bin'));
  TDirectory.CreateDirectory(FFx.P('dcu'));
  Check('X TieUForm', C4Rx(Txt('TieUForm.pas'), INTF_TIEA), Txt('TieUForm.pas'));
  Check('X TieMForm', C4Rx(Txt('TieMForm.pas'), INTF_TIEA) and not C4Rx(Txt('TieMForm.pas'), 'implementation\s+uses'), Txt('TieMForm.pas'));
  Check('X SoloForm', C4Rx(Txt('SoloForm.pas'), '\bLibSolo\b') and not C4Rx(Txt('SoloForm.pas'), 'LibNest'), Txt('SoloForm.pas'));
  Check('X F1 ', C4Rx(Txt('TieCForm.pas'), INTF_TIEA), Txt('TieCForm.pas'));
  Check('X F2 ', C4Rx(Txt('TieR2Form.pas'), INTF_TIEA) and not C4Rx(Txt('TieR2Form.pas'), 'LibTieB'), Txt('TieR2Form.pas'));
  Check('X F3 ', C4Rx(Txt('Solo2Form.pas'), '\bLibZSolo2\b') and not C4Rx(Txt('Solo2Form.pas'), 'LibANest2'), Txt('Solo2Form.pas'));

  var Cl: string:= Dcc('CGood', GOOD_UNITS);
  Check('C1 ', C4Rx(Cl, 'BUILD_EXITCODE=0') and not C4Rx(Cl, '(?m)Error'), string.Join(' | ', ErrLines(Cl, 'Error|Fatal')));
  // C3: 1.27.0 refuses the cast site, so the converted unit PARSES and its one error is the refused access site.
  for var Cf: string in C3_CASES do
  begin
    Cl:= Dcc('CCast' + Cf, [Cf]);
    var Errs: TArray<string>:= ErrLines(Cl, '\b(Error|Fatal)\b');
    var Site: string:= Cf + '\.pas\(20\).*E2003.*\bPicture\b';
    var Other: Integer:= 0;
    var Hits: Integer:= 0;
    for var E: string in Errs do
    begin
      if not C4Rx(E, Site) and not C4Rx(E, 'F2063|Fatal: F2613|Could not compile used unit') then
        Inc(Other);
      if C4Rx(E, Site) then
        Inc(Hits);
    end;
    Check(IdC3(Cf), C4Rx(Cl, 'BUILD_EXITCODE=1') and (Length(Errs) >= 1) and (Other = 0) and (Hits = 1), string.Join(' | ', Errs));
  end;
  for var I: Integer:= Low(BAD_CASES) to High(BAD_CASES) do
  begin
    Cl:= Dcc('CBad' + BAD_CASES[I, 0], [BAD_CASES[I, 0]]);
    Check(IdC2(BAD_CASES[I, 0], BAD_CASES[I, 1]), C4Rx(Cl, 'BUILD_EXITCODE=1') and C4Rx(Cl, 'E2003.*\b' + BAD_CASES[I, 1] + '\b'),
      string.Join(' | ', ErrLines(Cl, 'Error|Fatal')));
  end;

  // I2: idempotence of the add / move / alias-removal paths
  for var I: Integer:= Low(I2_CASES) to High(I2_CASES) do
  begin
    R:= JR(I2_CASES[I, 0] + '.pas', I2_CASES[I, 1]);
    Check(IdI2(I2_CASES[I, 0]), (R.J <> nil) and Falsy(R.J, 'refused') and (CountActions(R, ['add', 'remove', 'moved']) = 0) and
      not HasKind(R, AMBIGUOUS), R.Out);
  end;

  // capability ('info' gets --db on the scratch DB: the private engine has no manifest)
  var Info: TC4Res:= FFx.Run(['info', '--json', '--db', FDb]);
  Check('K ', (Info.J <> nil) and C4IsTrue(Info.J, 'capabilities.uses_reconcile'));
end;

procedure TDLT4e6UsesReconcileBase.CastAndBatchChecks;
begin
  // B2: three untouched copies of the fixture, taken before anything is applied.
  var B2: TArray<string>:= [FFx.P('b2batch'), FFx.P('b2single'), FFx.P('b2ctl')];
  for var D: string in B2 do
  begin
    TDirectory.CreateDirectory(D);
    for var F: string in TDirectory.GetFiles(FFx.Work) do
      TFile.Copy(F, TPath.Combine(D, TPath.GetFileName(F)), True);
  end;
  FFx.IndexProject(FFx.P('P.dpr'), FDb);
  CastAndReindexChecks;
  BatchApplyChecks(B2);
end;

procedure TDLT4e6UsesReconcileBase.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FIds:= PartIds;
  FNext:= 0;
  if not TFile.Exists(TDLPaths.EngineExe) then
  begin
    TT4e6.NotReached(FRec, FIds, 0, 'FATAL: exe not found: ' + TDLPaths.EngineExe);
    Exit;
  end;
  FFx:= TT4e6Fx.Create('t4e6usesrec');
  try
    try
      FFx.OutOnly:= True;
      FDb:= FFx.Db;
      WriteLibs;
      WriteLibsMore;
      WriteForms;
      WriteBooks;
      RunPart;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, FIds, FNext, E.ClassName + ': ' + E.Message);
    end;
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLT4e6UsesReconcileBase.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6UsesReconcileBase.AssertCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

{ TDLT4e6ConvertApplyUsesReconcileTest }

function TDLT4e6ConvertApplyUsesReconcileTest.PartIds: TArray<string>;
begin
  Result:= DryRunIds;
end;

procedure TDLT4e6ConvertApplyUsesReconcileTest.RunPart;
begin
  DryRunChecks;
end;

procedure TDLT4e6ConvertApplyUsesReconcileTest.TT4e6ConvertApplyUsesReconcileCheck(const pId: string);
begin
  AssertCheck(pId);
end;

{ TDLT4e6UsesReconcileBatchTest }

function TDLT4e6UsesReconcileBatchTest.PartIds: TArray<string>;
begin
  Result:= BatchIds;
end;

procedure TDLT4e6UsesReconcileBatchTest.RunPart;
begin
  CastAndBatchChecks;
end;

procedure TDLT4e6UsesReconcileBatchTest.TT4e6UsesReconcileBatchCheck(const pId: string);
begin
  AssertCheck(pId);
end;

{ TDLT4e6UsesReconcileWrittenTest }

function TDLT4e6UsesReconcileWrittenTest.PartIds: TArray<string>;
begin
  Result:= WrittenIds;
end;

procedure TDLT4e6UsesReconcileWrittenTest.RunPart;
begin
  ApplyCompileChecks;
end;

procedure TDLT4e6UsesReconcileWrittenTest.TT4e6UsesReconcileWrittenCheck(const pId: string);
begin
  AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6ConvertApplyUsesReconcileCheck', DryRunIds);
  TC4Registry.Add('TT4e6UsesReconcileBatchCheck', BatchIds);
  TC4Registry.Add('TT4e6UsesReconcileWrittenCheck', WrittenIds);
  TDUnitX.RegisterTestFixture(TDLT4e6ConvertApplyUsesReconcileTest);
  TDUnitX.RegisterTestFixture(TDLT4e6UsesReconcileBatchTest);
  TDUnitX.RegisterTestFixture(TDLT4e6UsesReconcileWrittenTest);

end.

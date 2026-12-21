unit DLT.V230xres23j.HelperScope;

/// <summary>2.3 lane XRES23J: ONE helper-scope rule for every receiver shape -- Delphi activates one helper per
/// type, the nearest in scope; a library helper's member binds only where no PROJECT helper of the same type can
/// be the active one. Covers a TYPED receiver (`I.Size` with I: Integer; `G.ToString` with G: TGUID), a library
/// record type's head (`TGUID.NewGuid`), and the built-in head (`Integer.Size`, XRES23E A5). Also `for var X in
/// [A, B] do`: the loop variable of an open-array literal is typed by its elements' one declared type.</summary>
/// <remarks>One fixture project is written to a scratch folder and indexed with the platform library (read only;
/// DLTESTER_LIBRARY_DB names a copy, else the machine library). RED on the base: T1, T2, T3 (bound to the library
/// helper although the project helper is later in the uses), F1, F2, F3, F4 (loop variable untyped). Positive
/// controls TC1-TC3 (library unit later: bind before and after), HC1 (built-in head, unproven order: declines
/// before and after); negatives FN1 (elements of two types), FN2 (undeclared element) stay unbound.
/// Category v230xres23j.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EX23jSetup = class(Exception);

  /// <summary>Helper scope across receiver shapes, and for-in over an open-array literal.</summary>
  [TestFixture]
  [Category('v230xres23j')]
  TDLV230xres23jHelperScope = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pUnit: string; pLine: Integer; const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>T1 `I.Size`, I: Integer, project Integer helper later in the uses: declines.</summary>
    [Test] procedure T1TypedBuiltinDeclines;
    /// <summary>T2 `G.ToString`, G: TGUID, project TGUID helper later in the uses: declines.</summary>
    [Test] procedure T2TypedLibraryRecordDeclines;
    /// <summary>T3 `TGUID.NewGuid`, project TGUID helper later in the uses: declines.</summary>
    [Test] procedure T3LibraryRecordHeadDeclines;
    /// <summary>TC1 CONTROL `I.Size` with System.SysUtils after the project helper: TIntegerHelper.Size.</summary>
    [Test] procedure TC1TypedBuiltinLibraryLaterBinds;
    /// <summary>TC2 CONTROL `G.ToString` with System.SysUtils later: TGuidHelper.ToString.</summary>
    [Test] procedure TC2TypedLibraryRecordLibraryLaterBinds;
    /// <summary>TC3 CONTROL `TGUID.NewGuid` with System.SysUtils later: TGuidHelper.NewGuid.</summary>
    [Test] procedure TC3LibraryRecordHeadLibraryLaterBinds;
    /// <summary>HC1 CONTROL `Integer.Size` in a unit using only the project helper's unit (the order cannot
    /// prove the library helper active): declines before and after.</summary>
    [Test] procedure HC1BuiltinHeadUnprovenOrderDeclines;
    /// <summary>F1 `for var X in [A, B] do X.Touch`, A, B: TR23jFoo: TR23jFoo.Touch.</summary>
    [Test] procedure F1LiteralOfProjectClass;
    /// <summary>F2 `for var Y in [S1, S2] do Y.ToUpper`, strings: TStringHelper.ToUpper.</summary>
    [Test] procedure F2LiteralOfStrings;
    /// <summary>F3 `for var Z in [A] do Z.Touch`: one element.</summary>
    [Test] procedure F3LiteralOneElement;
    /// <summary>F4 the literal loop with its body on the next line.</summary>
    [Test] procedure F4LiteralBodyNextLine;
    /// <summary>FN1 `for var W in [A, S1]`: elements of two declared types -- unbound.</summary>
    [Test] procedure FN1MixedElementsUnbound;
    /// <summary>FN2 `for var V in [NoSuchR23j]`: an undeclared element -- unbound.</summary>
    [Test] procedure FN2UndeclaredElementUnbound;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'R23jFx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v230 XRES23J: the platform library DB lives at this fixed machine path (R22E / XRES23E precedent); read only, DLTESTER_LIBRARY_DB overrides it
  ENV_LIBRARY = 'DLTESTER_LIBRARY_DB';
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  LATE_UNIT = 'R23jLate.pas';
  EARLY_UNIT = 'R23jEarly.pas';
  ONLY_UNIT = 'R23jOnly.pas';
  LOOP_UNIT = 'R23jLoop.pas';
  LN_TYPED_INT = 14;
  LN_TYPED_GUID = 15;
  LN_GUID_HEAD = 16;
  LN_INT_HEAD = 17;
  LN_LIT_CLASS = 16;
  LN_LIT_STRINGS = 17;
  LN_LIT_ONE = 18;
  LN_LIT_MIXED = 19;
  LN_LIT_UNDECLARED = 20;
  LN_LIT_NEXT_LINE = 22;
  DPR =
    'program R23jFx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10 +
    '  R23jHelp in ''R23jHelp.pas'','#10'  R23jTypes in ''R23jTypes.pas'','#10 +
    '  R23jLate in ''R23jLate.pas'','#10'  R23jEarly in ''R23jEarly.pas'','#10 +
    '  R23jOnly in ''R23jOnly.pas'','#10'  R23jLoop in ''R23jLoop.pas'';'#10 +
    'begin'#10'  RunLate;'#10'  RunEarly;'#10'  RunOnly;'#10'  RunLoop;'#10'end.'#10;
  HELP =
    'unit R23jHelp;'#10'interface'#10'type'#10'  TR23jIntHelper = record helper for Integer'#10 +
    '    function Twice: Integer;'#10'  end;'#10'  TR23jGuidHelper = record helper for TGUID'#10 +
    '    function Tag: Integer;'#10'  end;'#10'implementation'#10 +
    'function TR23jIntHelper.Twice: Integer;'#10'begin'#10'  Result:= Self * 2;'#10'end;'#10 +
    'function TR23jGuidHelper.Tag: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10'end.'#10;
  TYPES =
    'unit R23jTypes;'#10'interface'#10'type'#10'  TR23jFoo = class'#10'  public'#10 +
    '    procedure Touch;'#10'  end;'#10'implementation'#10 +
    'procedure TR23jFoo.Touch;'#10'begin'#10'end;'#10'end.'#10;
  { %s: the unit name, the uses list, the routine }
  SCOPE_UNIT =
    'unit %s;'#10'interface'#10'uses'#10'  %s;'#10'procedure %s;'#10'implementation'#10'procedure %2:s;'#10 +
    'var'#10'  I: Integer;'#10'  G: TGUID;'#10'  S: string;'#10'begin'#10'  I:= 1;'#10 +
    '  I:= I.Size;'#10 +
    '  S:= G.ToString;'#10 +
    '  G:= TGUID.NewGuid;'#10 +
    '  I:= Integer.Size;'#10 +
    '  if (I > 0) and (S <> '''') then Exit;'#10'end;'#10'end.'#10;
  LOOP =
    'unit R23jLoop;'#10'interface'#10'uses'#10'  System.SysUtils, R23jTypes;'#10'procedure RunLoop;'#10 +
    'implementation'#10'procedure RunLoop;'#10'var'#10'  A, B: TR23jFoo;'#10'  S1, S2: string;'#10 +
    'begin'#10'  A:= nil;'#10'  B:= nil;'#10'  S1:= '''';'#10'  S2:= '''';'#10 +
    '  for var X in [A, B] do X.Touch;'#10 +
    '  for var Y in [S1, S2] do Y.ToUpper;'#10 +
    '  for var Z in [A] do Z.Touch;'#10 +
    '  for var W in [A, S1] do W.Touch;'#10 +
    '  for var V in [NoSuchR23j] do V.Touch;'#10 +
    '  for var U in [A, B] do'#10 +
    '    U.Touch;'#10 +
    'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV230xres23jHelperScope.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23j');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R23jHelp.pas'), HELP);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R23jTypes.pas'), TYPES);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, LATE_UNIT),
      Format(SCOPE_UNIT, ['R23jLate', 'System.SysUtils, R23jHelp', 'RunLate']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, EARLY_UNIT),
      Format(SCOPE_UNIT, ['R23jEarly', 'R23jHelp, System.SysUtils', 'RunEarly']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, ONLY_UNIT), Format(SCOPE_UNIT, ['R23jOnly', 'R23jHelp', 'RunOnly']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, LOOP_UNIT), LOOP);
    FDb:= TPath.Combine(FWork, 'r23j.sqlite');
    var Lib: string:= GetEnvironmentVariable(ENV_LIBRARY);
    if Lib = '' then Lib:= LIBRARY_DB;
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', Lib]);
    if not TFile.Exists(FDb) then
      raise EX23jSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 XRES23J: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230xres23jHelperScope.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ The project symbol (qualified name) or else the external target bound by the call / member access named pName
  on line pLine of unit pUnit; '' when unbound. The bound row wins when the name has several refs there. }
function TDLV230xres23jHelperScope.Probe(const pUnit: string; pLine: Integer; const pName: string): string;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Sql: string:= 'SELECT MAX(COALESCE((SELECT qualified_name FROM symbols WHERE id = r.symbol_id), ' +
    'r.external_target, ''-'')) FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%\' + pUnit +
    ''' AND r.start_line = ' + IntToStr(pLine) + ' AND r.name_text = ''' + pName +
    ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EX23jSetup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= if M.Groups[1].Value = '-' then '' else M.Groups[1].Value;
end;

procedure TDLV230xres23jHelperScope.T1TypedBuiltinDeclines;
begin
  Assert.AreEqual('', Probe(LATE_UNIT, LN_TYPED_INT, 'Size'), 'I.Size under R23jHelp');
end;

procedure TDLV230xres23jHelperScope.T2TypedLibraryRecordDeclines;
begin
  Assert.AreEqual('', Probe(LATE_UNIT, LN_TYPED_GUID, 'ToString'), 'G.ToString under R23jHelp');
end;

procedure TDLV230xres23jHelperScope.T3LibraryRecordHeadDeclines;
begin
  Assert.AreEqual('', Probe(LATE_UNIT, LN_GUID_HEAD, 'NewGuid'), 'TGUID.NewGuid under R23jHelp');
end;

procedure TDLV230xres23jHelperScope.TC1TypedBuiltinLibraryLaterBinds;
begin
  Assert.AreEqual('System.SysUtils.TIntegerHelper.Size', Probe(EARLY_UNIT, LN_TYPED_INT, 'Size'));
end;

procedure TDLV230xres23jHelperScope.TC2TypedLibraryRecordLibraryLaterBinds;
begin
  Assert.AreEqual('System.SysUtils.TGUIDHelper.ToString', Probe(EARLY_UNIT, LN_TYPED_GUID, 'ToString'));
end;

procedure TDLV230xres23jHelperScope.TC3LibraryRecordHeadLibraryLaterBinds;
begin
  Assert.AreEqual('System.SysUtils.TGUIDHelper.NewGuid', Probe(EARLY_UNIT, LN_GUID_HEAD, 'NewGuid'));
end;

procedure TDLV230xres23jHelperScope.HC1BuiltinHeadUnprovenOrderDeclines;
begin
  Assert.AreEqual('', Probe(ONLY_UNIT, LN_INT_HEAD, 'Size'), 'Integer.Size, uses R23jHelp only');
end;

procedure TDLV230xres23jHelperScope.F1LiteralOfProjectClass;
begin
  Assert.AreEqual('R23jTypes.TR23jFoo.Touch', Probe(LOOP_UNIT, LN_LIT_CLASS, 'Touch'));
end;

procedure TDLV230xres23jHelperScope.F2LiteralOfStrings;
begin
  Assert.AreEqual('System.SysUtils.TStringHelper.ToUpper', Probe(LOOP_UNIT, LN_LIT_STRINGS, 'ToUpper'));
end;

procedure TDLV230xres23jHelperScope.F3LiteralOneElement;
begin
  Assert.AreEqual('R23jTypes.TR23jFoo.Touch', Probe(LOOP_UNIT, LN_LIT_ONE, 'Touch'));
end;

procedure TDLV230xres23jHelperScope.F4LiteralBodyNextLine;
begin
  Assert.AreEqual('R23jTypes.TR23jFoo.Touch', Probe(LOOP_UNIT, LN_LIT_NEXT_LINE, 'Touch'));
end;

procedure TDLV230xres23jHelperScope.FN1MixedElementsUnbound;
begin
  Assert.AreEqual('', Probe(LOOP_UNIT, LN_LIT_MIXED, 'Touch'));
end;

procedure TDLV230xres23jHelperScope.FN2UndeclaredElementUnbound;
begin
  Assert.AreEqual('', Probe(LOOP_UNIT, LN_LIT_UNDECLARED, 'Touch'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23jHelperScope);

end.

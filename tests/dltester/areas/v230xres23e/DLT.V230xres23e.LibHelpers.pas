unit DLT.V230xres23e.LibHelpers;

/// <summary>2.3 lane XRES23E (R22E assumptions A5 / A6): members of a built-in type's library helper reached
/// through a dotted head (`Integer.MaxValue.ToString` -- the helper const is an Integer, whose helper answers
/// ToString), through the LongInt alias (`Longint.MaxValue`, `L.ToString` with L: Longint -- Integer's helper on
/// Windows), and the two-helper case: a PROJECT helper for Integer in scope may be the one Delphi activates, so
/// the library member declines unless the uses order proves the library unit comes later.</summary>
/// <remarks>One fixture project is written to a scratch folder and indexed with the platform library (read only;
/// DLTESTER_LIBRARY_DB names a copy, else the machine library). RED on the base: D1, D2, L1, L2, L3, H1. Positive
/// control H2 (uses order proves System.SysUtils is later: binds before and after); negative N1 (a member the
/// step type's helper lacks stays unbound). Category v230xres23e.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EX23eSetup = class(Exception);

  /// <summary>Dotted, alias and two-helper heads of built-in type helpers.</summary>
  [TestFixture]
  [Category('v230xres23e')]
  TDLV230xres23eLibHelpers = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pUnit: string; pLine: Integer; const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>D1 `Integer.MaxValue.ToString`: TIntegerHelper.ToString, the receiver typed TIntegerHelper.</summary>
    [Test] procedure D1DottedHelperConstHead;
    /// <summary>D2 `Longint.MinValue.ToString`: alias head, then the dotted step.</summary>
    [Test] procedure D2DottedAliasHead;
    /// <summary>L1 `Longint.MaxValue`: the alias head binds Integer's helper const.</summary>
    [Test] procedure L1AliasHeadConst;
    /// <summary>L2 `L.ToString` with L: Longint: a variable of the alias binds Integer's helper.</summary>
    [Test] procedure L2AliasTypedVariable;
    /// <summary>H1 TWO HELPERS `Integer.Size` in a unit whose uses list a project Integer helper AFTER
    /// System.SysUtils: the project helper is active, the library member declines.</summary>
    [Test] procedure H1ProjectHelperLaterDeclines;
    /// <summary>H2 CONTROL `Integer.Size` where the uses list System.SysUtils after the project helper's unit:
    /// the order proves TIntegerHelper active -- binds before and after.</summary>
    [Test] procedure H2LibraryLaterStillBinds;
    /// <summary>N1 `Integer.MaxValue.NoSuchR23eMember`: no helper of the step type declares it -- unbound.</summary>
    [Test] procedure N1MissingStepMemberStaysUnbound;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'R23eFx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v230 XRES23E: the platform library DB lives at this fixed machine path (R22E precedent); read only, DLTESTER_LIBRARY_DB overrides it
  ENV_LIBRARY = 'DLTESTER_LIBRARY_DB';
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  CASES_UNIT = 'R23eCases.pas';
  LN_DOTTED = 14;
  LN_ALIAS_HEAD = 15;
  LN_ALIAS_VAR = 16;
  LN_DOTTED_ALIAS = 17;
  LN_MISSING = 18;
  LN_SIZE = 11;
  DPR =
    'program R23eFx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10 +
    '  R23eHelp in ''R23eHelp.pas'','#10'  R23eCases in ''R23eCases.pas'','#10 +
    '  R23eLate in ''R23eLate.pas'','#10'  R23eEarly in ''R23eEarly.pas'';'#10 +
    'begin'#10'  RunAll;'#10'  RunLate;'#10'  RunEarly;'#10'end.'#10;
  CASES =
    'unit R23eCases;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'procedure RunAll;'#10 +
    'implementation'#10'procedure RunAll;'#10'var'#10'  I: Integer;'#10'  L: Longint;'#10'  S: string;'#10 +
    'begin'#10'  L:= 1;'#10 +
    '  S:= Integer.MaxValue.ToString;'#10 +
    '  I:= Longint.MaxValue;'#10 +
    '  S:= L.ToString;'#10 +
    '  S:= Longint.MinValue.ToString;'#10 +
    '  I:= Integer.MaxValue.NoSuchR23eMember;'#10 +
    '  if (I > 0) and (S <> '''') then Exit;'#10'end;'#10'end.'#10;
  HELP =
    'unit R23eHelp;'#10'interface'#10'type'#10'  TR23eIntHelper = record helper for Integer'#10 +
    '    function Twice: Integer;'#10'  end;'#10'implementation'#10 +
    'function TR23eIntHelper.Twice: Integer;'#10'begin'#10'  Result:= Self * 2;'#10'end;'#10'end.'#10;
  { %s: the unit name, the uses list, the routine }
  SIZE_UNIT =
    'unit %s;'#10'interface'#10'uses'#10'  %s;'#10'procedure %s;'#10'implementation'#10'procedure %2:s;'#10 +
    'var'#10'  I: Integer;'#10'begin'#10'  I:= Integer.Size;'#10'  if I > 0 then Exit;'#10'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV230xres23eLibHelpers.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v230xres23e');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, CASES_UNIT), CASES);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R23eHelp.pas'), HELP);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R23eLate.pas'),
      Format(SIZE_UNIT, ['R23eLate', 'System.SysUtils, R23eHelp', 'RunLate']));
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R23eEarly.pas'),
      Format(SIZE_UNIT, ['R23eEarly', 'R23eHelp, System.SysUtils', 'RunEarly']));
    FDb:= TPath.Combine(FWork, 'r23e.sqlite');
    var Lib: string:= GetEnvironmentVariable(ENV_LIBRARY);
    if Lib = '' then Lib:= LIBRARY_DB;
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', Lib]);
    if not TFile.Exists(FDb) then
      raise EX23eSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v230 XRES23E: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV230xres23eLibHelpers.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<receiver type text>' of the member access named pName on line pLine of unit pUnit; the
  resolved row wins when the name has several refs there }
function TDLV230xres23eLibHelpers.Probe(const pUnit: string; pLine: Integer; const pName: string): string;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(r.receiver_type_text, '''')) ' +
    'FROM refs r JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%\' + pUnit + ''' AND r.start_line = ' +
    IntToStr(pLine) + ' AND r.name_text = ''' + pName + ''' AND r.kind = ''member-access''';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EX23eSetup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV230xres23eLibHelpers.D1DottedHelperConstHead;
begin
  Assert.AreEqual('System.SysUtils.TIntegerHelper.ToString|TIntegerHelper', Probe(CASES_UNIT, LN_DOTTED, 'ToString'));
end;

procedure TDLV230xres23eLibHelpers.D2DottedAliasHead;
begin
  Assert.AreEqual('System.SysUtils.TIntegerHelper.ToString|TIntegerHelper',
    Probe(CASES_UNIT, LN_DOTTED_ALIAS, 'ToString'));
end;

procedure TDLV230xres23eLibHelpers.L1AliasHeadConst;
begin
  Assert.AreEqual('System.SysUtils.TIntegerHelper.MaxValue|TIntegerHelper',
    Probe(CASES_UNIT, LN_ALIAS_HEAD, 'MaxValue'));
end;

procedure TDLV230xres23eLibHelpers.L2AliasTypedVariable;
begin
  Assert.AreEqual('System.SysUtils.TIntegerHelper.ToString', Probe(CASES_UNIT, LN_ALIAS_VAR, 'ToString').Split(['|'])[0]);
end;

procedure TDLV230xres23eLibHelpers.H1ProjectHelperLaterDeclines;
begin
  Assert.AreEqual('', Probe('R23eLate.pas', LN_SIZE, 'Size').Split(['|'])[0], 'Integer.Size under R23eHelp');
end;

procedure TDLV230xres23eLibHelpers.H2LibraryLaterStillBinds;
begin
  Assert.AreEqual('System.SysUtils.TIntegerHelper.Size|TIntegerHelper', Probe('R23eEarly.pas', LN_SIZE, 'Size'));
end;

procedure TDLV230xres23eLibHelpers.N1MissingStepMemberStaysUnbound;
begin
  Assert.AreEqual('', Probe(CASES_UNIT, LN_MISSING, 'NoSuchR23eMember').Split(['|'])[0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230xres23eLibHelpers);

end.
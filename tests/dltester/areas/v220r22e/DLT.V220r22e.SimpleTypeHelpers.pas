unit DLT.V220r22e.SimpleTypeHelpers;

/// <summary>2.2 lane R22E (N34 row X11): a member whose receiver is the NAME of a built-in simple type --
/// `Integer.MaxValue`, `string.Join`, `Char.ConvertFromUtf32` -- is a member of that type's library helper
/// (TIntegerHelper, TStringHelper, TCharHelper). Delphi binds such a name through the one helper active for the
/// type at the site; the index left the head untyped, so the ref had no target.</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only;
/// DLTESTER_LIBRARY_DB names a copy, else the machine library) and asked, per probe member name, for its stored
/// external target and the receiver type text it recorded. RED on the base: P1-P5. Control C1 (`S.ToUpper` on a
/// string VARIABLE, the typed route) is green before and after. Negatives: N1 (a member the helper lacks stays
/// unbound), N2 (a project type of the same shape keeps its project binding). Category v220r22e.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  ER22eSetup = class(Exception);

  /// <summary>Members of built-in simple type names bind through the type's library helper.</summary>
  [TestFixture]
  [Category('v220r22e')]
  TDLV220R22eSimpleTypeHelpers = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A member access or call on a simple type name binds the helper member and records the helper
    /// as the receiver type.</summary>
    /// <param name="pName">The member named.</param>
    /// <param name="pExpected">'external target|receiver type text'.</param>
    [Test]
    [TestCase('P1 Integer.MaxValue', 'MaxValue,System.SysUtils.TIntegerHelper.MaxValue|TIntegerHelper')]
    [TestCase('P2 string.Join', 'Join,System.SysUtils.TStringHelper.Join|TStringHelper')]
    [TestCase('P3 Char.ConvertFromUtf32', 'ConvertFromUtf32,System.Character.TCharHelper.ConvertFromUtf32|TCharHelper')]
    [TestCase('P4 Int64.Parse', 'Parse,System.SysUtils.TInt64Helper.Parse|TInt64Helper')]
    [TestCase('P5 Double.PositiveInfinity', 'PositiveInfinity,System.SysUtils.TDoubleHelper.PositiveInfinity|TDoubleHelper')]
    procedure SimpleTypeNameBindsHelper(const pName, pExpected: string);
    /// <summary>C1 control: a string VARIABLE's helper call binds through its declared type (green on the base).</summary>
    [Test] procedure StringVariableStillBinds;
    /// <summary>N1: a member no helper of Integer declares stays unbound.</summary>
    [Test] procedure MissingHelperMemberStaysUnbound;
    /// <summary>N2: a project record's class function keeps its project call edge and no library target.</summary>
    [Test] procedure ProjectTypeKeepsProjectBinding;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'R22eFx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 R22E: the platform library DB lives at this fixed machine path (X7 precedent); read only, DLTESTER_LIBRARY_DB overrides it
  ENV_LIBRARY = 'DLTESTER_LIBRARY_DB';
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  NO_TARGET = '|';
  DPR =
    'program R22eFx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  R22eCases in ''R22eCases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit R22eCases;'#10'interface'#10'uses'#10'  System.SysUtils, System.Character;'#10 +
    'type'#10 +
    '  TR22eBox = record'#10'    class function Make: Integer; static;'#10'  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'class function TR22eBox.Make: Integer;'#10'begin'#10'  Result:= 0;'#10'end;'#10 +
    'procedure RunAll;'#10 +
    'var'#10'  I: Integer;'#10'  N: Int64;'#10'  D: Double;'#10'  S, T: string;'#10'  A: TArray<string>;'#10 +
    'begin'#10 +
    '  I:= Integer.MaxValue;'#10 +
    '  T:= string.Join('','', A);'#10 +
    '  T:= Char.ConvertFromUtf32(65);'#10 +
    '  N:= Int64.Parse(''1'');'#10 +
    '  D:= Double.PositiveInfinity;'#10 +
    '  T:= S.ToUpper;'#10 +
    '  I:= Integer.NoSuchR22eMember;'#10 +
    '  I:= TR22eBox.Make;'#10 +
    '  if (I > 0) and (N > 0) and (D > 0) and (T <> '''') then Exit;'#10 +
    'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV220R22eSimpleTypeHelpers.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220r22e');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'R22eCases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'r22e.sqlite');
    var Lib: string:= GetEnvironmentVariable(ENV_LIBRARY);
    if Lib = '' then Lib:= LIBRARY_DB;
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', Lib]);
    if not TFile.Exists(FDb) then
      raise ER22eSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 R22E: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220R22eSimpleTypeHelpers.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<receiver type text>' of the member access named pName (the call's twin carries the same);
  the resolved row wins when the name has several refs }
function TDLV220R22eSimpleTypeHelpers.Probe(const pName: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(r.receiver_type_text, '''')) ' +
    'FROM refs r WHERE r.name_text = ''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise ER22eSetup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV220R22eSimpleTypeHelpers.SimpleTypeNameBindsHelper(const pName, pExpected: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pExpected, Probe(pName), pName);
end;

procedure TDLV220R22eSimpleTypeHelpers.StringVariableStillBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('System.SysUtils.TStringHelper.ToUpper', Probe('ToUpper').Split(['|'])[0]);
end;

procedure TDLV220R22eSimpleTypeHelpers.MissingHelperMemberStaysUnbound;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Probe('NoSuchR22eMember').StartsWith(NO_TARGET), 'NoSuchR22eMember=' + Probe('NoSuchR22eMember'));
end;

procedure TDLV220R22eSimpleTypeHelpers.ProjectTypeKeepsProjectBinding;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Probe('Make').StartsWith(NO_TARGET), 'Make=' + Probe('Make'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220R22eSimpleTypeHelpers);

end.

unit DLT.V200genowned.Owned;

/// <summary>2.0 lane GENOWNED: a generated ORM row owns its list, picture and stream. A unit in the form older generators
/// wrote (the setter and Assign(Imc) keep the caller's object: the own one leaks, the caller's is freed twice) is compiled
/// and run, repaired by repo update-orm, then compiled and run again.</summary>
/// <remarks>The old form is the control: rule field-object-overwritten and the program tests\fieldrepo\owned200\OrmOwnedRun.dpr
/// must both see the defect there, so their silence after update-orm means something. Compiles go through the dcc gate
/// (DLT.T4e.Dcc); the engine is spawned (TDLPaths.EngineExe); scratch lives in one temp folder that TearDownFixture deletes;
/// the library DB is only read. Category v200genowned.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when a build, index or repo step cannot run.</summary>
  EOwnedSetup = class(Exception);

  /// <summary>Ownership of object columns before and after update-orm.</summary>
  [TestFixture]
  [Category('v200genowned')]
  TDLV200GenOwned = class
  strict private
    FWork, FOldRun, FNewRun, FUnit, FSetupError: string;
    FOldHits, FNewHits: Integer;
  public
    /// <summary>Builds both forms, runs the program and the rule on each.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the old form fails each named check of the program.</summary>
    /// <param name="pCheck">Check id of OrmOwnedRun.</param>
    [Test]
    [TestCase('setter double free', 'D3')]
    [TestCase('copy double free', 'C1')]
    [TestCase('leak', 'L1')]
    procedure OldFormFails(const pCheck: string);
    /// <summary>Control: the rule reports the setter and the copy of the list column in the old form.</summary>
    [Test] procedure OldFormIsReported;
    /// <summary>After update-orm the program passes every check: no double free, no leak, content copied.</summary>
    [Test] procedure UpdatedUnitPasses;
    /// <summary>After update-orm the rule is silent.</summary>
    [Test] procedure UpdatedUnitIsNotReported;
    /// <summary>The getter still returns the owned object.</summary>
    [Test] procedure GetterReturnsTheOwnedObject;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths,
  DLT.T4e.Dcc;

const
  PROG = 'OrmOwnedRun';
  UNIT_FILE = 'uORMFIX.PAS';
  RULE = 'field-object-overwritten';
  { the setter and the copy of the list column; the rule does not decide the picture and the stream column of this unit }
  OLD_HITS = 2;
  ALL_PASS = 'SUMMARY pass=6 fail=0';
  NAMESPACES = ' -NSSystem;Winapi;System.Win;Data;Vcl';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-20 v200 GENOWNED: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 10 * MS_PER_MIN;
  MSG_LEN = 900;
  { today's text of region 7 / region 5 for an object column, and the line older generators wrote instead }
  SETTER_RX = '(?s)(procedure TmcORMFIX\.Set(MEMO|PIC|STRM)\(const Value: \w+\);\r\nbegin\r\n).*?(  fModified:= True;)';
  SETTER_OLD = '$1  f$2:= Value;'#13#10'$3';
  COPY_RX = '(?s)    var L(MEMO|PIC|STRM):= Value\.\1;\r\n.*?(?=\r\n    (?:var L|f[A-Z]))';
  COPY_OLD = '    f$1:= Value.$1;';
  HASH_RX = '(\{\$REGION ''DB-RAD [57]) hash=[0-9a-f]+';

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

{ the unit as the generators before 1.54 / 1.65 wrote regions 5 and 7, without region hashes }
function OldForm(const pUnit: string): string;
begin
  Result:= TRegEx.Replace(pUnit, SETTER_RX, SETTER_OLD);
  Result:= TRegEx.Replace(Result, COPY_RX, COPY_OLD);
  Result:= TRegEx.Replace(Result, HASH_RX, '$1');
end;

{ compiles and runs the program in a folder: its output }
function BuildAndRun(const pDir: string): string;
begin
  var Build: TDLProcResult:= TT4eDcc.Dcc64(pDir, PROG + '.dpr', '-U"' + TDLPaths.Repo('tests\fieldrepo\ormgen') + '"' + NAMESPACES);
  var Exe: string:= TPath.Combine(pDir, 'bin\' + PROG + '.exe');
  if not TFile.Exists(Exe) then
    raise EOwnedSetup.Create('no exe: ' + Copy(Build.Both, Length(Build.Both) - MSG_LEN, MSG_LEN));
  Result:= TDLProcess.Run(Exe, [], pDir, STEP_TIMEOUT_MS).Both;
  TFile.Delete(Exe);
end;

{ findings of the rule on the u unit }
function RuleHits(const pDir: string): Integer;
begin
  var Db: string:= TPath.Combine(pDir, 'lint.sqlite');
  var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(pDir, PROG + '.dpr'), '--db', Db, '--library-db', LIBRARY_DB]);
  if not TFile.Exists(Db) then
    raise EOwnedSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  var Lint: TDLProcResult:= Engine(['lint-all', '--db', Db, '--library-db', LIBRARY_DB, '--rule', RULE, '--json']);
  if not Lint.StdOut.TrimLeft.StartsWith('[') then
    raise EOwnedSetup.Create('lint --json is not an array: ' + Copy(Lint.Both, 1, MSG_LEN));
  Result:= TRegEx.Matches(Lint.StdOut, '"rule"\s*:\s*"' + RULE + '"').Count;
end;

{ the PASS / FAIL line of one check }
function LineOf(const pRun, pCheck: string): string;
begin
  Result:= TRegEx.Match(pRun, '(?m)^(PASS|FAIL) ' + pCheck + ' [^\r\n]*').Value;
end;

procedure TDLV200GenOwned.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v200genowned');
  try
    var Tests: string:= TDLPaths.Repo('tests\fieldrepo\OrmGenTests.exe');
    if not TFile.Exists(Tests) then
      TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_ormgen_tests_local.bat'), []);
    TDirectory.CreateDirectory(FWork);
    var Fx: string:= TPath.Combine(FWork, 'fx');
    var Emit: TDLProcResult:= TDLProcess.Run(Tests, ['--emit-fixture', Fx], FWork, STEP_TIMEOUT_MS);
    if Emit.ExitCode <> 0 then
      raise EOwnedSetup.Create('--emit-fixture failed: ' + Copy(Emit.Both, 1, MSG_LEN));
    var Dir: string:= TPath.Combine(FWork, 'run');
    TDirectory.CreateDirectory(Dir);
    for var F: string in ['iORMFIX.PAS', UNIT_FILE, 'uMicStreamFields.PAS'] do
      TFile.Copy(TPath.Combine(Fx, 'new\' + F), TPath.Combine(Dir, F));
    TFile.Copy(TDLPaths.Repo('tests\fieldrepo\owned200\' + PROG + '.dpr'), TPath.Combine(Dir, PROG + '.dpr'));
    var Path: string:= TPath.Combine(Dir, UNIT_FILE);
    TFile.WriteAllText(Path, OldForm(TFile.ReadAllText(Path)), TEncoding.ASCII);
    FOldRun:= BuildAndRun(Dir);
    FOldHits:= RuleHits(Dir);
    var Upd: TDLProcResult:= Engine(['repo', 'update-orm', '--repo', TPath.Combine(Fx, 'fixture.dlrepo'), '--code-dir', Dir,
      '--table', 'ORMFIX', '--apply', '--no-backup', '--no-manifest']);
    if Upd.ExitCode <> 0 then
      raise EOwnedSetup.Create('update-orm failed: ' + Copy(Upd.Both, 1, MSG_LEN));
    FUnit:= TFile.ReadAllText(Path);
    FNewRun:= BuildAndRun(Dir);
    FNewHits:= RuleHits(Dir);
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-20 v200 GENOWNED: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV200GenOwned.TearDownFixture;
begin
  if (FWork <> '') and TDirectory.Exists(FWork) then
    TDirectory.Delete(FWork, True);
end;

procedure TDLV200GenOwned.OldFormFails(const pCheck: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(LineOf(FOldRun, pCheck).StartsWith('FAIL'), 'the old form does not fail ' + pCheck + ': ' + FOldRun);
end;

procedure TDLV200GenOwned.OldFormIsReported;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(OLD_HITS, FOldHits);
end;

procedure TDLV200GenOwned.UpdatedUnitPasses;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(FNewRun.Contains(ALL_PASS), FNewRun);
end;

procedure TDLV200GenOwned.UpdatedUnitIsNotReported;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(0, FNewHits);
end;

procedure TDLV200GenOwned.GetterReturnsTheOwnedObject;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  for var Column: string in ['MEMO', 'PIC', 'STRM'] do
    Assert.IsTrue(TRegEx.IsMatch(FUnit, 'function TmcORMFIX\.Get' + Column + ': \w+;\r\nbegin\r\n  result:= f' + Column + ';'), Column);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200GenOwned);

end.
unit DLT.V220copysel.LookupContext;

/// <summary>2.2 COPYSEL2 (finding F1 of COPYSEL22): cond-select compares the project's active-code
/// fingerprint of a library unit with the one the library walk stored, so it must compute it in the
/// library walk's context. The library walk evaluates IF name lookups ({$IF Declared(X)}, a constant of a
/// used unit) with no used-unit source; a project run has the library DB installed as its source. Before
/// this fix the two contexts gave different fingerprints for units such as System.Classes and Spring
/// even with no define difference, and those units were copied for no define reason.</summary>
/// <remarks>Fixture: the v220copysel private library plus DeclLib.pas (an IF Declared() lookup and an
/// empty PROJ_Y test) and project P2 (PROJ_X and PROJ_Y, uses CopyLib and DeclLib). Expected: CopyLib is
/// copied (PROJ_X changes its code: positive control), DeclLib is not (PROJ_Y changes nothing).
/// Seed cache off, LOCALAPPDATA and the Studio registry private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>A Declared() lookup alone never makes a copy; a real define difference still does.</summary>
  [TestFixture]
  [Category('v220copysel')]
  TDLV220CopySelLookupContextTest = class
  strict private
    FFx      : TC4Fx;
    FRoot    : string;
    FDb      : string;
    FLog     : string;
    FOldLocal: string;
    FOldReg  : string;
    FOldSeed : string;
    function CopyRows: TArray<string>;
  public
    /// <summary>Builds the private library and indexes P2 once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>DeclLib (an IF Declared() lookup, PROJ_Y tested but changing no code) is not copied.</summary>
    [Test] procedure L1_LookupAloneCopiesNothing;
    /// <summary>Positive control: CopyLib, whose code PROJ_X changes, is copied and attributed to proj_x.</summary>
    [Test] procedure L2_RealDefineDifferenceStillCopies;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  LocalEnv = 'LOCALAPPDATA';
  SeedEnv  = 'DRAGLINT_COND_SEED';
  RegEnv   = 'DRAGLINT_TEST_BDS_REGISTRY';
  CopyRowsSql = 'SELECT lower(f.path), pc.symbols FROM project_copies pc JOIN files f ON f.id = pc.file_id ORDER BY 1';

procedure TDLV220CopySelLookupContextTest.SetupFixture;
begin
  FFx  := TC4Fx.Create('v220-copysel2');
  FRoot:= TPath.Combine(FFx.Work, 'fx');
  FFx.CopyFixture('tests\dltester\areas\v220copysel\fixtures', 'fx');
  FOldLocal:= GetEnvironmentVariable(LocalEnv);
  var Local: string:= TPath.Combine(FFx.Work, 'local');
  TDirectory.CreateDirectory(Local);
  SetEnvironmentVariable(LocalEnv, PChar(Local));
  FOldSeed:= GetEnvironmentVariable(SeedEnv);
  SetEnvironmentVariable(SeedEnv, '0');
  { lib\ is the Studio's library path: its units are a library's, not the project's }
  FOldReg:= GetEnvironmentVariable(RegEnv);
  var Reg    : string:= TPath.Combine(FFx.Work, 'bds-registry.json');
  var LibPath: string:= '{"Search Path":"' + TPath.Combine(FRoot, 'lib').Replace('\', '\\') + '","Browsing Path":""}';
  TFile.WriteAllText(Reg, '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
    '},"Environment Variables":{}}}', TEncoding.ASCII);
  SetEnvironmentVariable(RegEnv, PChar(Reg));
  var Lib: string:= TPath.Combine(FFx.Work, 'library.sqlite');
  var R: TDLProcResult:= TT4S10.Eng(['index', TPath.Combine(FRoot, 'lib'), '--db', TT4fDb.Guard(Lib), '--platform', 'Win32'], FRoot);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  FDb:= TPath.Combine(FFx.Work, 'p2.sqlite');
  R:= TT4S10.Eng(['index', '--project', TPath.Combine(FRoot, 'p2\P2.dproj'), '--db', TT4fDb.Guard(FDb),
    '--library-db', Lib], FRoot);
  FLog:= R.Both;
  Assert.AreEqual(0, R.ExitCode, FLog);
end;

procedure TDLV220CopySelLookupContextTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
  SetEnvironmentVariable(SeedEnv, if FOldSeed = '' then nil else PChar(FOldSeed));
  FFx.Free;
end;

function TDLV220CopySelLookupContextTest.CopyRows: TArray<string>;
begin
  Result:= nil;
  for var Row: TArray<string> in TT4S10.SqlRows(FDb, CopyRowsSql, FRoot) do Result:= Result + [string.Join('|', Row)];
end;

procedure TDLV220CopySelLookupContextTest.L1_LookupAloneCopiesNothing;
begin
  var Rows: string:= string.Join(#10, CopyRows);
  Assert.DoesNotContain(Rows, 'decllib.pas', 'an IF Declared() lookup alone must not copy: ' + Rows + #10 + FLog);
end;

procedure TDLV220CopySelLookupContextTest.L2_RealDefineDifferenceStillCopies;
begin
  var Rows: TArray<string>:= CopyRows;
  var Hit: string:= '';
  for var Row: string in Rows do
    if Row.Contains('copylib.pas') then Hit:= Row;
  Assert.AreNotEqual('', Hit, 'CopyLib must be copied: ' + string.Join(#10, Rows) + #10 + FLog);
  Assert.IsTrue(LowerCase(Hit).EndsWith('|proj_x'), 'the copy is attributed to PROJ_X: ' + Hit);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220CopySelLookupContextTest);

end.

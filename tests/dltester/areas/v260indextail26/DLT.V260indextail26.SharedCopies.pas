unit DLT.V260indextail26.SharedCopies;

/// <summary>INDEXTAIL26-2 (2.6): two project sections on one database, one of which holds a conditional library copy.
/// The other section selects no copy; it must not evict the first one's.</summary>
/// <remarks>The v170libspeed fixture behind a private manifest: P2's define is changed so that it differs from no
/// library unit. LOCALAPPDATA and the BDS registry fixture are private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Library copies in a database that two project sections share.</summary>
  [TestFixture]
  [Category('v260indextail26')]
  TDLTV260SharedCopiesTest = class
  strict private
    FFx      : TC4Fx;
    FRoot    : string;
    FOldLocal: string;
    FOldReg  : string;
    procedure WriteManifest(const pDbOne, pDbTwo: string);
    procedure IndexAll;
    function CopyRows(const pDb: string): Integer;
  public
    /// <summary>Copies the fixture and sets the private environment.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the environment and frees the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One database: P1's copy is there after two runs, although P2 runs last and selects none.</summary>
    [Test] procedure SharedDb_KeepsTheOtherProjectsCopy;
    /// <summary>Control: a project with its own database still drops a copy it no longer selects.</summary>
    [Test] procedure OwnDb_UnselectedCopy_StillEvicted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths;

const
  LOCAL_ENV = 'LOCALAPPDATA';
  REG_ENV = 'DRAGLINT_TEST_BDS_REGISTRY';
  INDEX_TIMEOUT_MS = 180000;
  BOTH_DB = 'both.sqlite';

/// <summary>Changes the project define PROJ_X, the one the library unit tests, to a name no library unit tests.</summary>
/// <param name="pDproj">The project file.</param>
procedure DropTheDefine(const pDproj: string);
begin
  TFile.WriteAllText(pDproj, TFile.ReadAllText(pDproj, TEncoding.ASCII).Replace('PROJ_X', 'PROJ_UNTESTED'), TEncoding.ASCII);
end;

procedure TDLTV260SharedCopiesTest.Setup;
begin
  FFx  := TC4Fx.Create('v260it-copies');
  FRoot:= TPath.Combine(FFx.Work, 'fx');
  FFx.CopyFixture('tests\dltester\areas\v170libspeed\fixtures', 'fx');
  FOldLocal:= GetEnvironmentVariable(LOCAL_ENV);
  var Local: string:= TPath.Combine(FFx.Work, 'local');
  TDirectory.CreateDirectory(Local);
  SetEnvironmentVariable(LOCAL_ENV, PChar(Local));
  FOldReg:= GetEnvironmentVariable(REG_ENV);
  var Reg    : string:= TPath.Combine(FFx.Work, 'bds-registry.json');
  var LibPath: string:= '{"Search Path":"' + TPath.Combine(FRoot, 'lib').Replace('\', '\\') + '","Browsing Path":""}';
  TFile.WriteAllText(Reg, '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
    '},"Environment Variables":{}}}', TEncoding.ASCII);
  SetEnvironmentVariable(REG_ENV, PChar(Reg));
end;

procedure TDLTV260SharedCopiesTest.TearDown;
begin
  SetEnvironmentVariable(LOCAL_ENV, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(REG_ENV, if FOldReg = '' then nil else PChar(FOldReg));
  FFx.Free;
end;

procedure TDLTV260SharedCopiesTest.WriteManifest(const pDbOne, pDbTwo: string);
begin
  TFile.WriteAllText(TPath.Combine(FRoot, 'cfg.json'), '{ "indexes": { "outDir": "' +
    TPath.Combine(FFx.Work, 'out').Replace('\', '\\') + '", "sections": [' +
    '{ "name": "Library", "source": "registry-libraries", "platforms": ["Win32"], "include": ["lib"] },' +
    '{ "name": "P1", "db": "' + pDbOne + '", "include": ["p1\\P1.dproj"], "libraryResolve": true },' +
    '{ "name": "P2", "db": "' + pDbTwo + '", "include": ["p2\\P2.dproj"], "libraryResolve": true } ] } }', TEncoding.ASCII);
end;

procedure TDLTV260SharedCopiesTest.IndexAll;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe,
    ['index', '--all', '--config', TPath.Combine(FRoot, 'cfg.json'), '--jobs', '1'], FRoot, INDEX_TIMEOUT_MS);
  Assert.AreEqual(0, Integer(R.ExitCode), 'index --all: ' + R.Both);
end;

function TDLTV260SharedCopiesTest.CopyRows(const pDb: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['sql', '--db', TPath.Combine(FFx.Work, 'out\' + pDb), '--json',
    '--query', 'SELECT f.path FROM project_copies c JOIN files f ON f.id = c.file_id'], FRoot, INDEX_TIMEOUT_MS);
  Assert.AreEqual(0, Integer(R.ExitCode), 'sql: ' + R.Both);
  Result:= Integer(TRegEx.Matches(R.StdOut, '\bSeedLib\.pas"').Count);
end;

procedure TDLTV260SharedCopiesTest.SharedDb_KeepsTheOtherProjectsCopy;
begin
  DropTheDefine(TPath.Combine(FRoot, 'p2\P2.dproj'));
  WriteManifest(BOTH_DB, BOTH_DB);
  IndexAll;
  Assert.AreEqual(1, CopyRows(BOTH_DB), 'after the first run');
  IndexAll;
  Assert.AreEqual(1, CopyRows(BOTH_DB), 'after the second run');
end;

procedure TDLTV260SharedCopiesTest.OwnDb_UnselectedCopy_StillEvicted;
begin
  WriteManifest('one.sqlite', 'two.sqlite');
  IndexAll;
  Assert.AreEqual(1, CopyRows('one.sqlite'), 'P1 holds a copy');
  Assert.AreEqual(1, CopyRows('two.sqlite'), 'P2 holds a copy');
  DropTheDefine(TPath.Combine(FRoot, 'p2\P2.dproj'));
  IndexAll;
  Assert.AreEqual(1, CopyRows('one.sqlite'), 'P1 still selects its copy');
  Assert.AreEqual(0, CopyRows('two.sqlite'), 'P2 no longer selects it');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260SharedCopiesTest);

end.

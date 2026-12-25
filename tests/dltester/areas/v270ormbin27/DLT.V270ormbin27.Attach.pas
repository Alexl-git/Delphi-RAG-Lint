unit DLT.V270ormbin27.Attach;

/// <summary>2.7 lane ORMBIN27: bytes and stream columns in the component stream (regions 16 / 17) and in Load / Save.</summary>
/// <remarks>The column FILE_DATA of fixture\attach.sql gets the type TABZMemoryStream in the repository, as a project may write it there.
/// Category v270ormbin27.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Columns whose value has no form of its own in a component stream.</summary>
  [TestFixture]
  [Category('v270ormbin27')]
  TDLV270OrmAttach = class
  strict private
    FFx: TC4Fx;
    FSetupError: string;
    procedure Verb(const pArgs: TArray<string>);
    function Update(const pDir: string): string;
  public
    /// <summary>Generates the units of attach.sql.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>WriteComponent / ReadComponent and Save / Load give back every value: nil, empty, one byte, 1 MB, each read into an
    /// object that holds other values.</summary>
    [Test] procedure ProgramKeepsEveryValue;
    /// <summary>update-orm gives a unit without regions 16 / 17 whose only such column is a bytes column both of them: it then equals a new
    /// unit.</summary>
    [Test] procedure OldUnitGetsTheRegions;
    /// <summary>A class with a DefineProperties of its own keeps it, and the run names the column that regions 16 / 17 would write.</summary>
    [Test] procedure OwnDefinePropertiesIsNamed;
  end;

implementation

uses
  System.IOUtils, System.RegularExpressions, System.SysUtils, DLT.Paths, DLT.Process, DLT.T3s1.Common, DLT.T4ds1.Common, DLT.V270ormbin27.Common;

const
  FIXTURE = 'tests\dltester\areas\v270ormbin27\fixture\';
  SCHEMA = 'attach.sql';
  REPO = 'attach.dlrepo';
  BINARY_DIR = 'orm';
  MSG_LEN = 1500;
  { a region with its marker lines }
  PAT_BLANK_LINES = '(?:\r\n)+';
  PAT_REGIONS = '(?s)\{\$REGION ''DB-RAD 1[67][^'']*''\}.*?\{\$ENDREGION ''DB-RAD 1[67]''\}\r\n';

procedure TDLV270OrmAttach.Verb(const pArgs: TArray<string>);
begin
  var Args: TArray<string>:= ['repo'];
  Args:= Args + pArgs + ['--repo', FFx.P(REPO)];
  var R: TDLProcResult:= TT3.Go(FFx, Args);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV270OrmAttach.SetupFixture;
begin
  try
    FFx:= TC4Fx.Create('v270ormattach');
    for var Name: string in [SCHEMA, 'Attach.dpr.txt'] do
      FFx.Put(Name.Replace('.txt', ''), TFile.ReadAllText(TDLPaths.Repo(FIXTURE + Name)));
    TDirectory.CreateDirectory(FFx.P(BINARY_DIR));
    Verb(['init']);
    Verb(['seed-fb', '--ddl', FFx.P(SCHEMA), '--apply']);
    Assert.AreEqual(0, TT4.Exec(FFx.P(REPO), 'UPDATE DL_FIELDS_INFO SET VAR_TYPE = ''TABZMemoryStream'' WHERE FIELD_NAME = ''FILE_DATA'''));
    Verb(['gen-orm', '--code-dir', FFx.P(BINARY_DIR), '--base-units', 'on', '--save', '--apply']);
    Verb(['gen-dataservice', '--server-dir', FFx.P(BINARY_DIR), '--code-dir', FFx.P(BINARY_DIR), '--apply']);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-25 v270 ORMBIN27: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV270OrmAttach.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV270OrmAttach.ProgramKeepsEveryValue;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Attach', FFx.P(BINARY_DIR), 'out'), 1, MSG_LEN));
  var Output: string:= StartOnFirebird(FFx, 'out', 'Attach', SCHEMA);
  for var Line: string in ['nil, component: ok', 'empty, component: ok', 'short, component: ok', '1 MB, component: ok', 'no value, loaded: ok',
    'values, loaded: ok', 'ALL OK'] do
    Assert.Contains(Output, Line);
end;

{ the output of update-orm --apply on pDir }
function TDLV270OrmAttach.Update(const pDir: string): string;
begin
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(pDir), '--table', 'HASHES', '--apply']);
  Result:= R.Both;
end;

procedure TDLV270OrmAttach.OldUnitGetsTheRegions;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var Fresh: string:= FFx.Text(BINARY_DIR + '\uHASHES.PAS');
  Assert.AreEqual(2, TRegEx.Matches(Fresh, PAT_REGIONS).Count, 'a new unit has both regions');
  TDirectory.Copy(FFx.P(BINARY_DIR), FFx.P('old'));
  TFile.WriteAllText(FFx.P('old\uHASHES.PAS'), TRegEx.Replace(Fresh, PAT_REGIONS, ''), TEncoding.ASCII);
  var Output: string:= Update('old');
  { an inserted region may stand on the other side of a blank line }
  Assert.AreEqual(TRegEx.Replace(Fresh, PAT_BLANK_LINES, sLineBreak), TRegEx.Replace(FFx.Text('old\uHASHES.PAS'), PAT_BLANK_LINES, sLineBreak),
    False, Copy(Output, 1, MSG_LEN));
end;

procedure TDLV270OrmAttach.OwnDefinePropertiesIsNamed;
const
  OWN = '     procedure DefineProperties(pFiler: TFiler); override;' + sLineBreak;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  TDirectory.Copy(FFx.P(BINARY_DIR), FFx.P('own'));
  { hand code: the same declaration outside the regions }
  var Regions: TRegEx:= TRegEx.Create(PAT_REGIONS);
  var Hand: string:= Regions.Replace(Regions.Replace(FFx.Text(BINARY_DIR + '\uHASHES.PAS'), OWN, 1), '');
  TFile.WriteAllText(FFx.P('own\uHASHES.PAS'), Hand, TEncoding.ASCII);
  var Output: string:= Update('own');
  Assert.AreEqual(Hand, FFx.Text('own\uHASHES.PAS'));
  Assert.Contains(Output, 'declares its own DefineProperties');
  Assert.Contains(Output, 'HASHES.CHECKSUM');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270OrmAttach);

end.
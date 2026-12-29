unit DLT.V270ormbin27.Sample;

/// <summary>2.7 lane ORMBIN27: from the DDL of an invented schema to a console program that saves and loads a value of every supported
/// column type, with the generated units and the public base units (--base-units on) alone.</summary>
/// <remarks>The commands are those of the head comment of fixture\Sample.dpr.txt, on a private embedded Firebird 4. fixture\Bytes.dpr.txt
/// compares the binary form with the one the units of 2.6 write. Category v270ormbin27.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Raised when an engine step of the setup fails.</summary>
  EOrmBin27Setup = class(Exception);

  /// <summary>The sample project of the public base units.</summary>
  [TestFixture]
  [Category('v270ormbin27')]
  TDLV270OrmBinSample = class
  strict private
    FFx: TC4Fx;
    FSetupError: string;
    procedure Engine(const pSub: string; const pExtra: TArray<string>);
  public
    /// <summary>Runs the four commands of the sample and generates the same tables with both stream forms.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The sample program saves and loads every row: values in all 32 columns, empty ones, the longest, characters outside
    /// every code page, NULL, and it refuses a stream cut at any byte without leaving a part of a row.</summary>
    [Test] procedure ProgramSavesAndLoads;
    /// <summary>The same program compiles for Win32.</summary>
    [Test] procedure CompilesForWin32;
    /// <summary>The binary form is byte for byte the one the units with both forms write on the older base units, and each build reads
    /// the files of the other.</summary>
    [Test] procedure BytesAreThoseOfBothForms;
    /// <summary>No generated unit names MStreams, Spring4D or an internal project, and none is a client or a design-time unit.</summary>
    [Test] procedure NothingInternal;
    /// <summary>The saved settings hold: a second run needs no option and changes nothing.</summary>
    [Test] procedure SecondRunChangesNothing;
    /// <summary>A base unit the user has changed is left alone.</summary>
    [Test] procedure ChangedBaseUnitIsKept;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.V270ormbin27.Common;

const
  FIXTURE = 'tests\dltester\areas\v270ormbin27\fixture\';
  STUB_DIR = 'tests\fieldrepo\ormgen';
  SCHEMA = 'sample.sql';
  REPO = 'sample.dlrepo';
  BINARY_DIR = 'orm';
  BOTH_DIR = 'both';
  MSG_LEN = 1500;
  ROW_NAMES: array [0 .. 4] of string = ('default', 'all', 'empty', 'longest', 'foreign');

procedure TDLV270OrmBinSample.Engine(const pSub: string; const pExtra: TArray<string>);
begin
  var Args: TArray<string>:= ['repo', pSub, '--repo', FFx.P(REPO)];
  var R: TDLProcResult:= TT3.Go(FFx, Args + pExtra);
  if R.ExitCode <> 0 then
    raise EOrmBin27Setup.CreateFmt('%s: exit %d: %s', [pSub, R.ExitCode, Copy(R.Both, 1, MSG_LEN)]);
end;

procedure TDLV270OrmBinSample.SetupFixture;
begin
  try
    FFx:= TC4Fx.Create('v270ormbin');
    for var Name: string in [SCHEMA, 'Sample.dpr.txt', 'SampleRows.pas.txt', 'Bytes.dpr.txt'] do
      FFx.Put(Name.Replace('.txt', ''), TFile.ReadAllText(TDLPaths.Repo(FIXTURE + Name)));
    for var Dir: string in [BINARY_DIR, BOTH_DIR] do
      TDirectory.CreateDirectory(FFx.P(Dir));
    Engine('init', []);
    Engine('seed-fb', ['--ddl', FFx.P(SCHEMA), '--apply']);
    Engine('gen-orm', ['--code-dir', FFx.P(BOTH_DIR), '--stream-form', 'both', '--apply']);
    Engine('gen-orm', ['--code-dir', FFx.P(BINARY_DIR), '--base-units', 'on', '--save', '--apply']);
    Engine('gen-dataservice', ['--server-dir', FFx.P(BINARY_DIR), '--code-dir', FFx.P(BINARY_DIR), '--apply']);
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-24 v270 ORMBIN27: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV270OrmBinSample.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV270OrmBinSample.ProgramSavesAndLoads;
const
  STEPS: array [0 .. 3] of string = ('all types', 'empty', 'longest', 'foreign');
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', CompileProgram(FFx, WIN64_BITS, 'Sample', FFx.P(BINARY_DIR), 'out64'));
  var Output: string:= StartOnFirebird(FFx, 'out64', 'Sample', SCHEMA);
  for var Step: string in STEPS do
    for var Part: string in ['stream', 'saved', 'loaded'] do
      Assert.Contains(Output, Step + ', ' + Part + ': ok');
  for var Line: string in ['carrier: ok', 'null, loaded: ok', 'null, stream: ok', 'cut stream: ok', 'ALL OK'] do
    Assert.Contains(Output, Line);
end;

procedure TDLV270OrmBinSample.CompilesForWin32;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', CompileProgram(FFx, WIN32_BITS, 'Sample', FFx.P(BINARY_DIR), 'out32'));
end;

procedure TDLV270OrmBinSample.BytesAreThoseOfBothForms;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', CompileProgram(FFx, WIN64_BITS, 'Bytes', FFx.P(BINARY_DIR), 'bytesnew'));
  Assert.AreEqual('', CompileProgram(FFx, WIN64_BITS, 'Bytes', FFx.P(BOTH_DIR) + ';' + TDLPaths.Repo(STUB_DIR), 'bytesold'));
  { control: the older units do have both forms }
  Assert.Contains(FFx.Text(BOTH_DIR + '\uPARCEL.PAS'), 'function TmcPARCEL.Writer(');
  StartProgram(FFx, 'bytesnew', 'Bytes', [FFx.P('bytesnew')]);
  StartProgram(FFx, 'bytesold', 'Bytes', [FFx.P('bytesold')]);
  for var Name: string in ROW_NAMES do
  begin
    var Written: TBytes:= TFile.ReadAllBytes(FFx.P('bytesnew\' + Name + '.bin'));
    Assert.IsTrue(Length(Written) > 0, Name + ' is empty');
    Assert.AreEqual(TEncoding.ANSI.GetString(TFile.ReadAllBytes(FFx.P('bytesold\' + Name + '.bin'))), TEncoding.ANSI.GetString(Written), False, Name);
  end;
  StartProgram(FFx, 'bytesnew', 'Bytes', ['-', FFx.P('bytesold')]);
  StartProgram(FFx, 'bytesold', 'Bytes', ['-', FFx.P('bytesnew')]);
end;

procedure TDLV270OrmBinSample.NothingInternal;
const
  PAT_INTERNAL = '(?i)MStreams|TABZMemoryStream|Spring|InjectAttribute|ORM3|Micronite|M2022|owner ruling|the owner approved|named pipe';
var
  Count: Integer;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Count:= 0;
  for var FileName: string in TDirectory.GetFiles(FFx.P(BINARY_DIR)) do
  begin
    var Found: TMatch:= TRegEx.Match(TFile.ReadAllText(FileName), PAT_INTERNAL);
    Assert.IsFalse(Found.Success, TPath.GetFileName(FileName) + ': ' + Found.Value);
    Assert.IsFalse(FileName.ToUpper.Contains('_CLIENT') or FileName.EndsWith('.dpk'), FileName);
    Inc(Count);
  end;
  { 2 tables x 3 units, 10 public base units (2.11: uMicColumnValues, 2.12: uMicNextNumber), the service base unit }
  Assert.AreEqual(17, Count);
end;

procedure TDLV270OrmBinSample.SecondRunChangesNothing;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(BINARY_DIR), '--server-dir', FFx.P(BINARY_DIR)]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains('0 new, 0 changed, 6 unchanged, 0 skipped'), Copy(R.Both, 1, MSG_LEN));
  { control: without the settings the same run would bring the older form back }
  R:= TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(BINARY_DIR), '--stream-form', 'both']);
  Assert.Contains(R.Both, 'uMicStreamFields.PAS');
end;

procedure TDLV270OrmBinSample.ChangedBaseUnitIsKept;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  TDirectory.CreateDirectory(FFx.P('kept'));
  FFx.Put('kept\uMicStreamTypes.PAS', '// mine');
  Engine('gen-orm', ['--code-dir', FFx.P('kept'), '--apply']);
  Assert.AreEqual('// mine', FFx.Text('kept\uMicStreamTypes.PAS').Trim);
  Assert.IsTrue(TFile.Exists(FFx.P('kept\uMicObjectBase.PAS')), 'the absent ones are written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270OrmBinSample);

end.

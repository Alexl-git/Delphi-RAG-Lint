unit DLT.V270ormbin27.Words;

/// <summary>2.7 lane ORMBIN27: tables and columns named with reserved words of Delphi and of Firebird.</summary>
/// <remarks>fixture\words.sql: the table WORDS has every Delphi keyword, every Delphi directive and every reserved word of Firebird 4 as
/// a column, "GROUP" the column types that have code of their own. Category v270ormbin27.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.T2c4.Common;

type
  /// <summary>Reserved words as names.</summary>
  [TestFixture]
  [Category('v270ormbin27')]
  TDLV270OrmWords = class
  strict private
    FFx: TC4Fx;
    FSetupError: string;
    procedure Seed(const pName, pScript: string);
    procedure Units(const pRepo, pDir: string; const pExtra: TArray<string>);
  public
    /// <summary>Generates the units of words.sql.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The units compile, and a program saves, loads and streams a value in every column.</summary>
    [Test] procedure ProgramSavesAndLoads;
    /// <summary>The units with both stream forms, the client and server units and the generated tests compile.</summary>
    [Test] procedure BothFormsAndTestsCompile;
    /// <summary>In the units of both stream forms, client and server, and in the generated tests no keyword stands bare behind a dot
    /// or as a property name, and the SQL has every reserved word of Firebird in quotes; a name that is not reserved has neither.</summary>
    [Test] procedure EveryUseIsWritten;
    /// <summary>update-orm changes nothing in the units it has just written, and needs at most 12 times as long as gen-orm for them
    /// (2.8: 45 times, minutes for the table WORDS).</summary>
    [Test] procedure UpdateChangesNothing;
    /// <summary>Units of an older generator, whose names stand bare in regions without a hash, are brought up to date: those lines are no
    /// hand code.</summary>
    [Test] procedure OldBareNamesAreUpdated;
    /// <summary>A column CREATE cannot be a property beside the constructor: the table is refused with the name of the column.</summary>
    [Test] procedure CreateIsRefused;
  end;

implementation

uses
  System.Diagnostics, System.IOUtils, System.RegularExpressions, System.SysUtils, DLT.Paths, DLT.Process, DLT.T3s1.Common, DLT.V270ormbin27.Common;

const
  FIXTURE = 'tests\dltester\areas\v270ormbin27\fixture\';
  SCHEMA = 'words.sql';
  REPO = 'words.dlrepo';
  BINARY_DIR = 'orm';
  BOTH_DIR = 'both';
  MSG_LEN = 1500;

procedure TDLV270OrmWords.Seed(const pName, pScript: string);
begin
  var RepoFile: string:= FFx.P(pName);
  for var Args: TArray<string> in [['repo', 'init', '--repo', RepoFile], ['repo', 'seed-fb', '--repo', RepoFile, '--ddl', FFx.P(pScript), '--apply']] do
  begin
    var R: TDLProcResult:= TT3.Go(FFx, Args);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  end;
end;

procedure TDLV270OrmWords.Units(const pRepo, pDir: string; const pExtra: TArray<string>);
begin
  TDirectory.CreateDirectory(FFx.P(pDir));
  for var Args: TArray<string> in [['repo', 'gen-orm', '--repo', pRepo, '--code-dir', FFx.P(pDir), '--apply'],
    ['repo', 'gen-dataservice', '--repo', pRepo, '--code-dir', FFx.P(pDir), '--server-dir', FFx.P(pDir), '--client-dir', FFx.P(pDir), '--apply']] do
  begin
    var R: TDLProcResult:= TT3.Go(FFx, Args + pExtra);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  end;
end;

procedure TDLV270OrmWords.SetupFixture;
begin
  try
    FFx:= TC4Fx.Create('v270ormwords');
    for var Name: string in [SCHEMA, 'Words.dpr.txt'] do
      FFx.Put(Name.Replace('.txt', ''), TFile.ReadAllText(TDLPaths.Repo(FIXTURE + Name)));
    Seed(REPO, SCHEMA);
    Units(FFx.P(REPO), BINARY_DIR, ['--base-units', 'on']);
    Units(FFx.P(REPO), BOTH_DIR, ['--stream-form', 'both']);
    var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'gen-orm-tests', '--repo', FFx.P(REPO), '--tests-dir', FFx.P(BOTH_DIR), '--stream-form', 'both', '--apply']);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@836a -- REVIEWED 2026-12-25 v270 ORMBIN27: kept in FSetupError, every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.ClassName + ': ' + E.Message;
  end;
end;

procedure TDLV270OrmWords.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV270OrmWords.ProgramSavesAndLoads;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Words', FFx.P(BINARY_DIR), 'out'), 1, MSG_LEN));
  var Output: string:= StartOnFirebird(FFx, 'out', 'Words', SCHEMA);
  { control: all of them take part (303 columns and the key) }
  Assert.Contains(Output, 'columns 304');
  Assert.Contains(Output, 'group, loaded: ok');
  Assert.Contains(Output, 'ALL OK');
end;

procedure TDLV270OrmWords.BothFormsAndTestsCompile;
const
  STUB_DIR = 'tests\fieldrepo\ormgen';
  DUNITX_DIR = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\DUnitX';
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FFx.Put('Both.dpr', 'program Both;' + sLineBreak + 'uses uGROUP_CLIENT, uGROUP_SERVER, uWORDS_CLIENT, uWORDS_SERVER, ' +
    'Test.BinRoundTrip.GROUP, Test.BinRoundTrip.WORDS;' + sLineBreak + 'begin' + sLineBreak + 'end.');
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Both', string.Join(';', [FFx.P(BOTH_DIR), TDLPaths.Repo(STUB_DIR), DUNITX_DIR]),
    'outboth'), 1, MSG_LEN));
end;

procedure TDLV270OrmWords.EveryUseIsWritten;
const
  { literals and comments are skipped }
  PAT_SKIP = '''(?:[^''\r\n]|'''')*''(*SKIP)(*F)|//[^\r\n]*(*SKIP)(*F)|\{[^}]*\}(*SKIP)(*F)|';
  PAT_BARE = '(?i)' + PAT_SKIP + '(?:(?<!\.)\.|\bproperty\s+)(?:TYPE|LABEL|STRING|UNIT|SET)\b';
  PAT_NEEDLESS = '(?i)' + PAT_SKIP + '&(?:DATE|TIME|VALUE|ORDER|PLAIN)\b|"(?:TYPE|LABEL|UNIT|PLAIN)"';
  PAT_BARE_SQL = '(?i)\b(?:FROM|INTO|UPDATE)\s+GROUP\b|[(,.]\s*(?:ORDER|DATE|TIME|VALUE|SET)\s*[,)=]|\bAS\s+(?:ORDER|DATE|TIME|VALUE|SET)\b';
var
  Count: Integer;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Count:= 0;
  var Bare: TRegEx:= TRegEx.Create(PAT_BARE);
  var Needless: TRegEx:= TRegEx.Create(PAT_NEEDLESS);
  var Literals: TRegEx:= TRegEx.Create('''[^''\r\n]*''');
  var BareSql: TRegEx:= TRegEx.Create(PAT_BARE_SQL);
  for var FileName: string in TDirectory.GetFiles(FFx.P(BOTH_DIR), '*GROUP*.pas') + TDirectory.GetFiles(FFx.P(BINARY_DIR), '*GROUP*.pas') do
  begin
    var Text: string:= TFile.ReadAllText(FileName);
    for var Found: TMatch in [Bare.Match(Text), Needless.Match(Text)] do
      Assert.IsFalse(Found.Success, TPath.GetFileName(FileName) + ': ' + Found.Value);
    for var Literal: TMatch in Literals.Matches(Text) do
      Assert.IsFalse(BareSql.IsMatch(Literal.Value), TPath.GetFileName(FileName) + ': ' + Literal.Value);
    Inc(Count);
  end;
  { i, u, client, server, two tests; i, u, server }
  Assert.AreEqual(9, Count);
end;

procedure TDLV270OrmWords.UpdateChangesNothing;
const
  TIMES_GEN_ORM = 12;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  { the same work on the same machine is the measure, not a number of seconds }
  TDirectory.CreateDirectory(FFx.P('timed'));
  var Watch: TStopwatch:= TStopwatch.StartNew;
  var Made: TDLProcResult:= TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('timed')]);
  Assert.AreEqual(0, Made.ExitCode, Copy(Made.Both, 1, MSG_LEN));
  var Limit: Int64:= Watch.ElapsedMilliseconds * TIMES_GEN_ORM;
  for var Dir: string in [BINARY_DIR, BOTH_DIR] do
  begin
    Watch:= TStopwatch.StartNew;
    var Args: TArray<string>:= ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P(Dir), '--server-dir', FFx.P(Dir),
      '--client-dir', FFx.P(Dir)];
    if Dir = BINARY_DIR then
      Args:= Args + ['--base-units', 'on'];
    var R: TDLProcResult:= TT3.Go(FFx, Args);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, MSG_LEN));
    Assert.IsTrue(Watch.ElapsedMilliseconds < Limit, Format('%s: update-orm needed %d ms, the limit is %d', [Dir, Watch.ElapsedMilliseconds, Limit]));
    Assert.IsTrue(R.Both.Contains(Format(' 0 changed, %d unchanged', [if Dir = BINARY_DIR then 6 else 8])), Copy(R.Both, Length(R.Both) - MSG_LEN, MSG_LEN));
  end;
end;

procedure TDLV270OrmWords.OldBareNamesAreUpdated;
const
  UNITS_OF_GROUP: array [0 .. 2] of string = ('iGROUP.PAS', 'uGROUP.PAS', 'uGROUP_SERVER.PAS');
begin
  Assert.AreEqual('', FSetupError, 'setup');
  TDirectory.Copy(FFx.P(BOTH_DIR), FFx.P('bare'));
  var Hashes: TRegEx:= TRegEx.Create(' hash=[0-9a-f]+');
  var Quoted: TRegEx:= TRegEx.Create('"([A-Z]+)"');
  for var Name: string in UNITS_OF_GROUP do
  begin
    var Fresh: string:= FFx.Text(BOTH_DIR + '\' + Name);
    var Bare: string:= Quoted.Replace(Hashes.Replace(Fresh, ''), '$1').Replace('&', '');
    Assert.AreNotEqual(Fresh, Bare, Name);
    TFile.WriteAllText(FFx.P('bare\' + Name), Bare, TEncoding.ASCII);
  end;
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'update-orm', '--repo', FFx.P(REPO), '--code-dir', FFx.P('bare'), '--server-dir', FFx.P('bare'),
    '--table', 'GROUP', '--apply']);
  for var Name: string in UNITS_OF_GROUP do
    Assert.AreEqual(FFx.Text(BOTH_DIR + '\' + Name), FFx.Text('bare\' + Name), False, Name + ': ' + Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV270OrmWords.CreateIsRefused;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  FFx.Put('create.sql', 'CREATE TABLE MADE (ID INTEGER NOT NULL, "CREATE" INTEGER, CONSTRAINT PK_MADE PRIMARY KEY (ID));');
  Seed('create.dlrepo', 'create.sql');
  TDirectory.CreateDirectory(FFx.P('made'));
  var R: TDLProcResult:= TT3.Go(FFx, ['repo', 'gen-orm', '--repo', FFx.P('create.dlrepo'), '--code-dir', FFx.P('made'), '--apply']);
  Assert.IsTrue(R.Both.Contains('MADE.CREATE'), Copy(R.Both, 1, MSG_LEN));
  Assert.IsFalse(TFile.Exists(FFx.P('made\uMADE.PAS')), 'a unit that cannot be compiled was written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270OrmWords);

end.
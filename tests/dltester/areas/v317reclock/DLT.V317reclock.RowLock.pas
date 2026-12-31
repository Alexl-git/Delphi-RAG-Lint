unit DLT.V317reclock.RowLock;

/// <summary>2.17 lane RECLOCK317: gen-dataservice --row-lock, the lock on one record.</summary>
/// <remarks>The program RowLock runs on a private embedded Firebird 4 with a new database. Category v317reclock.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>The lock on one record of the _SERVER units.</summary>
  [TestFixture]
  [Category('v317reclock')]
  TDLV317RowLock = class
  strict private
    FRig: TOrmRig;
    function Services(const pMore: TArray<string>; pExitCode: Integer = 0): string;
    procedure Compiles(pBits: Integer);
    procedure Works;
  public
    /// <summary>A repository of rows.sql and its row classes.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Two users, a lock that ends, a foreign writer, free details, keys of every kind, an admin with connected and disconnected stations,
    /// a dead program, five users at the same moment.</summary>
    /// <param name="pBeginEnd">The value of --begin-end.</param>
    [TestCase('Short', 'off')]
    [TestCase('Blocks', 'on')]
    procedure OneUserHasTheRecord(const pBeginEnd: string);
    /// <summary>The same program compiles for Win32 and Win64 without a hint about a generated unit.</summary>
    [Test] procedure CompilesWithoutAHint;
    /// <summary>Without the option no unit and no file knows the lock, with --list-delete neither.</summary>
    [Test] procedure ControlWithoutTheOption;
    /// <summary>A later run without the option keeps the lock of a unit that has it, and the files the user may have changed.</summary>
    [Test] procedure LaterRunKeepsIt;
    /// <summary>update-orm knows a unit with the lock as one on the shared base: it changes nothing, and a new column gets into it.</summary>
    [Test] procedure UpdateFollowsTheTable;
    /// <summary>update-orm --list-delete leaves a unit with the lock alone: it has both.</summary>
    [Test] procedure ListDeleteIsInIt;
    /// <summary>A table without a key gets List and Delete, no lock, and is named.</summary>
    [Test] procedure TableWithoutKeyIsNamed;
    /// <summary>A base unit written by 2.13 serves the new units.</summary>
    [Test] procedure OldBaseUnitServes;
    /// <summary>The other verbs refuse the option.</summary>
    [Test] procedure OtherVerbsRefuse;
    /// <summary>The generated units have no finding of any rule but those the schema causes.</summary>
    [Test] procedure UnitsAreClean;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.JSON, System.RegularExpressions, DLT.V270ormbin27.Common, DLT.V314datasvc.Rows, DLT.Compiler, DLT.Paths, DLT.Process,
  DLT.T3s1.Common, DLT.T3s5b.Common;

const
  FIXTURE_317 = 'tests\dltester\areas\v317reclock\fixture\';
  REPO = 'r.dlrepo';
  UNITS = 'orm';
  SCRIPT = 'rows.sql';
  OPTION = '--row-lock';
  LIST_OPTION = '--list-delete';
  PROG = 'RowLock';
  LOCK_UNIT = UNITS + '\uMicServerLockService.PAS';
  LOCK_SQL = UNITS + '\dl_row_lock.sql';
  CUSTOMER = UNITS + '\uCUSTOMER_SERVER.PAS';
  LOCK_BASE = 'class(TMicServerLockService<ImcCUSTOMER>)';
  EXIT_UNKNOWN = 3;
  COMPILE_TIMEOUT_MS = 600000;
  LINT_TIMEOUT_MS = 900000;

procedure TDLV317RowLock.Setup;
begin
  FRig:= TOrmRig.Create('v317lock', FIXTURE_317);
  FRig.NewRepository(REPO, SCRIPT);
  TDirectory.CreateDirectory(FRig.Fx.P(UNITS));
  FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(UNITS), '--base-units', 'on', '--save', '--no-manifest', '--no-backup', '--apply']);
end;

procedure TDLV317RowLock.TearDown;
begin
  FreeAndNil(FRig);
end;

function TDLV317RowLock.Services(const pMore: TArray<string>; pExitCode: Integer): string;
begin
  var Common: TArray<string>:= ['gen-dataservice', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup',
    '--apply'];
  Result:= FRig.Verb(REPO, Common + pMore, pExitCode).Both;
end;

procedure TDLV317RowLock.Compiles(pBits: Integer);
begin
  Assert.AreEqual('', Copy(CompileProgram(FRig.Fx, pBits, PROG, FRig.Fx.P(UNITS), 'out'), 1, SHOWN_LEN));
end;

procedure TDLV317RowLock.Works;
begin
  Compiles(WIN64_BITS);
  Assert.Contains(StartOnFirebird(FRig.Fx, 'out', PROG, SCRIPT), 'ALL OK');
end;

procedure TDLV317RowLock.OneUserHasTheRecord(const pBeginEnd: string);
begin
  Services([OPTION, '--begin-end', pBeginEnd]);
  Works;
end;

procedure TDLV317RowLock.CompilesWithoutAHint;
begin
  Services([OPTION]);
  TDirectory.CreateDirectory(FRig.Fx.P('hints'));
  var Spoken: TRegEx:= TRegEx.Create('(?mi)^.*\.PAS\(\d+\).*\b[HW]\d{4}\b.*$');
  for var Bits: Integer in [WIN64_BITS, WIN32_BITS] do
  begin
    var R: TDLProcResult:= TDLProcess.Run(Format('%sdcc%d.exe', [STUDIO_BIN64, Bits]), ['-Q', '-B', '-CC', '-H+', '-W+',
      '-NSSystem;System.Win;Winapi;Vcl;Data;FireDAC;Xml', '-U' + FRig.Fx.P(UNITS), '-NU' + FRig.Fx.P('hints'), '-E' + FRig.Fx.P('hints'), PROG + '.dpr'],
      FRig.Fx.Work, COMPILE_TIMEOUT_MS);
    Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, SHOWN_LEN));
    Assert.AreEqual('', Spoken.Match(R.Both).Value);
  end;
end;

procedure TDLV317RowLock.ControlWithoutTheOption;
begin
  var Trace: TRegEx:= TRegEx.Create('(?i)LockService|ROW_LOCK');
  for var WithList: Boolean in [False, True] do
  begin
    var More: TArray<string>:= [];
    if WithList then
      More:= [LIST_OPTION];
    Services(More);
    Assert.IsFalse(TFile.Exists(FRig.Fx.P(LOCK_UNIT)) or TFile.Exists(FRig.Fx.P(LOCK_SQL)));
    for var FileName: string in TDirectory.GetFiles(FRig.Fx.P(UNITS)) do
      Assert.IsFalse(Trace.IsMatch(TFile.ReadAllText(FileName)), FileName);
  end;
  Assert.Contains(Services([OPTION]), 'run once in your database: ' + FRig.Fx.P(LOCK_SQL));
  Assert.IsTrue(TFile.Exists(FRig.Fx.P(LOCK_UNIT)) and TFile.Exists(FRig.Fx.P(LOCK_SQL)));
  Assert.Contains(FRig.Fx.Text(CUSTOMER), LOCK_BASE);
end;

procedure TDLV317RowLock.LaterRunKeepsIt;
const
  MINE = '// mine'#13#10;
begin
  Services([OPTION, '--table', 'CUSTOMER']);
  var Old: string:= FRig.Fx.Text(CUSTOMER);
  FRig.Fx.Put(LOCK_UNIT, MINE + FRig.Fx.Text(LOCK_UNIT));
  FRig.Fx.Put(LOCK_SQL, '-- mine'#13#10 + FRig.Fx.Text(LOCK_SQL));
  Services([]);
  Assert.AreEqual(Old, FRig.Fx.Text(CUSTOMER));
  Assert.DoesNotContain(FRig.Fx.Text(UNITS + '\uITEM_SERVER.PAS'), 'LockService', 'a unit that never had it');
  Services([LIST_OPTION]);
  Assert.AreEqual(Old, FRig.Fx.Text(CUSTOMER), 'the smaller option takes nothing away');
  Services([OPTION]);
  Assert.StartsWith(MINE, FRig.Fx.Text(LOCK_UNIT));
  Assert.StartsWith('-- mine', FRig.Fx.Text(LOCK_SQL));
end;

procedure TDLV317RowLock.UpdateFollowsTheTable;
begin
  Services([OPTION]);
  var Update: TArray<string>:= ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), '--no-manifest', '--no-backup'];
  var Output: string:= FRig.Verb(REPO, Update).Both;
  Assert.Contains(Output, '0 new, 0 changed', Copy(Output, 1, SHOWN_LEN));
  Assert.DoesNotContain(Output, 'hand code');
  var Ddl: string:= FRig.Fx.Text(SCRIPT);
  Assert.Contains(Ddl, '  CITY VARCHAR(30),');
  FRig.Fx.Put(SCRIPT, Ddl.Replace('  CITY VARCHAR(30),', '  CITY VARCHAR(30),'#13#10'  AREA VARCHAR(30),'));
  FRig.Verb(REPO, ['refresh-schema', '--ddl', FRig.Fx.P(SCRIPT), '--apply']);
  FRig.Verb(REPO, Update + ['--apply']);
  var Text: string:= FRig.Fx.Text(CUSTOMER);
  Assert.Contains(Text, 'AREA AS AREA');
  Assert.Contains(Text, LOCK_BASE);
  Works;
end;

procedure TDLV317RowLock.ListDeleteIsInIt;
begin
  Services([OPTION]);
  var Output: string:= FRig.Verb(REPO, ['update-orm', '--code-dir', FRig.Fx.P(UNITS), '--server-dir', FRig.Fx.P(UNITS), LIST_OPTION, '--no-manifest',
    '--no-backup']).Both;
  Assert.Contains(Output, '0 new, 0 changed', Copy(Output, 1, SHOWN_LEN));
  Assert.DoesNotContain(Output, 'REFUSED');
end;

procedure TDLV317RowLock.TableWithoutKeyIsNamed;
begin
  Assert.Contains(Services([OPTION]), 'NOTE: no lock, the table has no key');
  Assert.Contains(FRig.Fx.Text(UNITS + '\uNOTE_SERVER.PAS'), 'class(TMicServerListService<ImcNOTE>)');
end;

procedure TDLV317RowLock.OldBaseUnitServes;
begin
  for var Name: string in ['uMicServerDataService', 'IuMicObject'] do
    TFile.Copy(TDLPaths.Repo(FIXTURE_314 + Name + '-213.pas.txt'), FRig.Fx.P(UNITS + '\' + Name + '.PAS'), True);
  Services([OPTION]);
  Works;
end;

procedure TDLV317RowLock.OtherVerbsRefuse;
begin
  for var Verb: string in ['gen-orm', 'update-orm'] do
    Assert.Contains(FRig.Verb(REPO, [Verb, '--code-dir', FRig.Fx.P(UNITS), OPTION], EXIT_UNKNOWN).Both, OPTION);
end;

procedure TDLV317RowLock.UnitsAreClean;
const
  JUDGED = '(?i)^(?:uMicServerLockService|u\w+_SERVER)\.pas$';
  { those of KEPT_RULES of v311orm, and for the lock: the generator puts the uses in the order of their first name; Query, KeyQuery and InTransaction
    keep a prepared query or the log context and give an answer; one class has the whole lock; the program has no use for the table without a key }
  KEPT = '^(?:own-class-member-count|speculative-generality|repeated-string-literal|rule-skipped-error|uses-not-alphabetical|separate-query-from-modifier|' +
    'high-response|unit-used-by-no-unit uNOTE_SERVER\.PAS:\d+) ';
begin
  Services([OPTION, '--begin-end', 'on']);
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(FRig.Fx, ['rules', '--json']).StdOut);
  var Ids: TArray<string>:= nil;
  try
    for var Rule: TJSONValue in Json.GetValue<TJSONArray>('rules') do
      Ids:= Ids + [Rule.GetValue<string>('id')];
  finally
    Json.Free;
  end;
  { the program of the run test, with the units it uses listed }
  var Lines: TArray<string>:= nil;
  for var FileName: string in TDirectory.GetFiles(FRig.Fx.P(UNITS), '*.pas') do
    Lines:= Lines + [Format('  %s in ''%s\%s''', [TPath.GetFileNameWithoutExtension(FileName), UNITS, TPath.GetFileName(FileName)])];
  FRig.Fx.Put(PROG + '.dpr', TRegEx.Replace(FRig.Fx.Text(PROG + '.dpr'), '(?s)  IuMicObject, iLogging.*?;', string.Join(','#13#10, Lines).Replace('$', '$$') + ';'));
  Assert.IsTrue(TT3s5bLib.Available, 'environment: no library index');
  var Db: string:= FRig.Fx.P('l.sqlite');
  var R: TDLProcResult:= TT3.Go(FRig.Fx, ['index', '--project', FRig.Fx.P(PROG + '.dpr'), '--db', Db, '--library-db', TT3s5bLib.Path]);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, SHOWN_LEN));
  R:= TT3.Go(FRig.Fx, ['lint-all', '--db', Db, '--library-db', TT3s5bLib.Path, '--enable', string.Join(',', Ids), '--json'], False, LINT_TIMEOUT_MS);
  Json:= TJSONObject.ParseJSONValue(R.StdOut);
  var Left: string:= '';
  var Judge: TRegEx:= TRegEx.Create(JUDGED);
  var Keep: TRegEx:= TRegEx.Create(KEPT);
  try
    Assert.IsTrue(Json is TJSONArray, Copy(R.Both, 1, SHOWN_LEN));
    for var Item: TJSONValue in TJSONArray(Json) do
    begin
      var Where: string:= TPath.GetFileName(Item.GetValue<string>('file_path'));
      var Finding: string:= Format('%s %s:%d %s', [Item.GetValue<string>('rule'), Where, Item.GetValue<Integer>('start_line'), Item.GetValue<string>('message')]);
      if Judge.IsMatch(Where) and not Keep.IsMatch(Finding) then
        Left:= Left + Finding + sLineBreak;
    end;
  finally
    Json.Free;
  end;
  Assert.AreEqual('', Left);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV317RowLock);

end.

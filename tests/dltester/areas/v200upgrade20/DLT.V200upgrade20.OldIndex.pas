unit DLT.V200upgrade20.OldIndex;

/// <summary>An index built by an older drag-lint: every verb answers or says in one sentence that the index is older and which
/// command updates it, never an SQL error; reading it leaves the file as it was; the first index run upgrades it.</summary>
/// <remarks>Fixture: a two-unit program with a form, indexed by the engine under test, then aged on copies the way older versions
/// left them: OLD = stamps of 1.61 / schema 28 and no symbol_names table (the 1.71 table); V23 = OLD plus no files.size and
/// schema 23 (the index of a real project that failed with "no such column: size"). CURRENT is a copy with the table dropped
/// but the stamps kept: there the SQL error is a defect of the engine and stays visible (the positive control of the guard).
/// Category v200upgrade20.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>Verbs on aged copies of one project index.</summary>
  [TestFixture]
  [Category('v200upgrade20')]
  TDLV200Upgrade20Test = class
  strict private
    FWork: string;
    FFresh: string;
    function Aged(const pName: string; pDropSize, pOldStamps: Boolean; const pAlso: string = ''): string;
    function Run(const pArgs: array of string): TDLProcResult;
  public
    /// <summary>Builds and indexes the project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>explorer reads a table the older index lacks: one sentence with the update command, exit 2, no SQL.</summary>
    [Test] procedure ExplorerSaysOlderIndex;
    /// <summary>A schema-23 index without files.size answers query (the freshness sweep read the column).</summary>
    [Test] procedure QueryAnswersOnSchema23;
    /// <summary>lint-all on an index without a table a rule lane reads (symbol_extras) stops with the sentence instead of skipping a rule lane per file and reporting the rest as clean.</summary>
    [Test] procedure LintAllStopsWithSentence;
    /// <summary>sql keeps the SQLite text (the IDE plugin looks for it) and adds the sentence.</summary>
    [Test] procedure SqlKeepsTableNameAndAddsSentence;
    /// <summary>Positive control for the no-SQL-leak checks: SQL_LEAK matches the raw error of a current index.</summary>
    [Test] procedure SqlLeakPatternDetectsTheRawError;
    /// <summary>A verb that answers prints the note with the full index command, not the --resolve-only advice.</summary>
    [Test] procedure AnswerCarriesNote;
    /// <summary>No read verb changes the file.</summary>
    [Test] procedure ReadingLeavesFileAlone;
    /// <summary>Positive control: on an index stamped current the SQL error is not dressed up.</summary>
    [Test] procedure CurrentIndexKeepsSqlError;
    /// <summary>The first index run upgrades the older index: explorer answers afterwards, no note.</summary>
    [Test] procedure IndexRunUpgrades;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Temp,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  SENTENCE = 'this index was built by an older drag-lint \(version 1\.61\.0-alpha, schema v\d+\)';
  SQL_LEAK = 'no such (table|column)|FireDAC|ESQLite|FATAL';
  USAGE_EXIT = 2;
  OLD_FINGERPRINT = 'v=1.61.0-alpha;schema=28;pp=1;plat=win64;cfg=debug;defs=0';
  DPR = 'program App;'#13#10#13#10'uses'#13#10'  uMain in ''uMain.pas'' {MainForm},'#13#10'  uLogic in ''uLogic.pas'';'#13#10#13#10 +
    'begin'#13#10'end.'#13#10;
  LOGIC = 'unit uLogic;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TLogic = class'#13#10'  public'#13#10 +
    '    function AddUp(pA, pB: Integer): Integer;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'function TLogic.AddUp(pA, pB: Integer): Integer;'#13#10'begin'#13#10'  Result:= pA + pB;'#13#10'end;'#13#10#13#10'end.'#13#10;
  MAIN = 'unit uMain;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, uLogic;'#13#10#13#10'type'#13#10 +
    '  TMainForm = class(TForm)'#13#10'    procedure Go;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10 +
    'procedure TMainForm.Go;'#13#10'begin'#13#10'  TLogic.Create.AddUp(1, 2);'#13#10'end;'#13#10#13#10'end.'#13#10;
  DFM = 'object MainForm: TMainForm'#13#10'  Caption = ''Main window'''#13#10'end'#13#10;

procedure TDLV200Upgrade20Test.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('V200Upgrade20', 'old-index');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'proj'));
  TFile.WriteAllText(TPath.Combine(FWork, 'proj\App.dpr'), DPR);
  TFile.WriteAllText(TPath.Combine(FWork, 'proj\uLogic.pas'), LOGIC);
  TFile.WriteAllText(TPath.Combine(FWork, 'proj\uMain.pas'), MAIN);
  TFile.WriteAllText(TPath.Combine(FWork, 'proj\uMain.dfm'), DFM);
  FFresh:= TT4fDb.Guard(TPath.Combine(FWork, 'fresh.sqlite'));
  var R: TDLProcResult:= Run(['index', '--project', TPath.Combine(FWork, 'proj\App.dpr'), '--db', FFresh]);
  if R.ExitCode <> 0 then raise Exception.Create('fixture: index exit ' + IntToStr(R.ExitCode) + #10 + R.Both);  // dl:ok raise-bare-exception -- fixture abort, the message is the contract
end;

procedure TDLV200Upgrade20Test.TearDownFixture;
begin
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
end;

function TDLV200Upgrade20Test.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, FWork);
end;

{ A copy of the fresh index aged like an older version left it. }
function TDLV200Upgrade20Test.Aged(const pName: string; pDropSize, pOldStamps: Boolean; const pAlso: string): string;
begin
  Result:= TT4fDb.Guard(TPath.Combine(FWork, pName + '.sqlite'));
  TFile.Copy(FFresh, Result, True);
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= Result;
    C.LoginPrompt:= False;
    C.Open;
    for var Trigger: string in ['symbol_names_ai', 'symbol_names_ad', 'symbol_names_au'] do C.ExecSQL('DROP TRIGGER IF EXISTS ' + Trigger);
    C.ExecSQL('DROP TABLE IF EXISTS symbol_names');
    if pAlso <> '' then C.ExecSQL(pAlso);
    if pDropSize then C.ExecSQL('ALTER TABLE files DROP COLUMN size');
    if pOldStamps then
    begin
      C.ExecSQL('UPDATE schema_meta SET value = :v WHERE key = ''schema_version''', [if pDropSize then '23' else '28']);
      C.ExecSQL('UPDATE schema_meta SET value = :v WHERE key = ''indexer_fingerprint''', [OLD_FINGERPRINT]);
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLV200Upgrade20Test.ExplorerSaysOlderIndex;
begin
  var R: TDLProcResult:= Run(['explorer', '--db', Aged('ex', False, True, 'DROP TABLE comment_facts'), '--output', TPath.Combine(FWork, 'ex.html')]);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, SENTENCE) and R.Both.Contains('drag-lint index --project'), R.Both);
  Assert.IsFalse(TRegEx.IsMatch(R.Both, SQL_LEAK, [roIgnoreCase]), R.Both);
end;

procedure TDLV200Upgrade20Test.QueryAnswersOnSchema23;
begin
  var R: TDLProcResult:= Run(['query', '--name', 'AddUp', '--db', Aged('q23', True, True)]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdOut.Contains('uLogic.TLogic.AddUp'), R.Both);
  Assert.IsFalse(TRegEx.IsMatch(R.Both, SQL_LEAK, [roIgnoreCase]), R.Both);
end;

procedure TDLV200Upgrade20Test.LintAllStopsWithSentence;
begin
  { 2.4 PROFILECERT24 (0bbd41883): lint-all skips the lane work of a rule the run reports nothing for; the lane that reads
    symbol_extras is the OFF rule variant-record-punning, so the run enables it -- a lane that DOES read the missing table. }
  var R: TDLProcResult:= Run(['lint-all', '--db', Aged('la', False, True, 'DROP TABLE symbol_extras'), '--enable', 'variant-record-punning',
    '--output', TPath.Combine(FWork, 'la.txt')]);
  Assert.AreEqual(USAGE_EXIT, R.ExitCode, R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, SENTENCE), R.Both);
  Assert.IsFalse(TRegEx.IsMatch(R.Both, SQL_LEAK + '|skipped for|lint-all: skip', [roIgnoreCase]), R.Both);
end;

procedure TDLV200Upgrade20Test.SqlKeepsTableNameAndAddsSentence;
begin
  var R: TDLProcResult:= Run(['sql', '--query', 'SELECT COUNT(*) FROM symbol_names', '--db', Aged('sq', False, True)]);
  Assert.IsTrue(R.Both.Contains('no such table: symbol_names') and TRegEx.IsMatch(R.Both, SENTENCE), R.Both);
end;

procedure TDLV200Upgrade20Test.AnswerCarriesNote;
begin
  var R: TDLProcResult:= Run(['query', '--name', 'AddUp', '--db', Aged('note', False, True)]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsTrue(TRegEx.IsMatch(R.StdErr, 'note: ' + SENTENCE + ' and answers with what that version recorded; update it with: drag-lint index --project'), R.StdErr);
  Assert.IsFalse(R.StdErr.Contains('--resolve-only'), R.StdErr);
end;

procedure TDLV200Upgrade20Test.ReadingLeavesFileAlone;
begin
  var Db: string:= Aged('ro', True, True);
  var Before: string:= THashSHA2.GetHashStringFromFile(Db);
  Run(['query', '--name', 'AddUp', '--db', Db]);
  Run(['explorer', '--db', Db, '--output', TPath.Combine(FWork, 'ro.html')]);
  Run(['lint-all', '--db', Db, '--output', TPath.Combine(FWork, 'ro.txt')]);
  Run(['context', '--task', 'modify uLogic.TLogic.AddUp', '--db', Db]);
  Assert.AreEqual(Before, THashSHA2.GetHashStringFromFile(Db));
  Assert.IsFalse(TFile.Exists(Db + '-wal') or TFile.Exists(Db + '-shm'), 'a sidecar was left behind');
end;

procedure TDLV200Upgrade20Test.CurrentIndexKeepsSqlError;
begin
  var R: TDLProcResult:= Run(['sql', '--query', 'SELECT COUNT(*) FROM symbol_names', '--db', Aged('cur', False, False)]);
  Assert.IsTrue(R.Both.Contains('no such table: symbol_names'), R.Both);
  Assert.IsFalse(R.Both.Contains('built by an older drag-lint'), R.Both);
  { positive control: the same query on an aged index DOES carry the sentence, so the absence above is the stamp, not a dead verb }
  R:= Run(['sql', '--query', 'SELECT COUNT(*) FROM symbol_names', '--db', Aged('cur-ctl', False, True)]);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, SENTENCE), 'control: ' + R.Both);
end;

procedure TDLV200Upgrade20Test.SqlLeakPatternDetectsTheRawError;
begin
  var R: TDLProcResult:= Run(['sql', '--query', 'SELECT COUNT(*) FROM symbol_names', '--db', Aged('leak-ctl', False, False)]);
  Assert.IsTrue(TRegEx.IsMatch(R.Both, SQL_LEAK, [roIgnoreCase]), 'positive control: SQL_LEAK matches a real raw error, so the no-leak checks can fail: ' + R.Both);
end;

procedure TDLV200Upgrade20Test.IndexRunUpgrades;
begin
  var Db: string:= Aged('up', True, True);
  var R: TDLProcResult:= Run(['index', '--project', TPath.Combine(FWork, 'proj\App.dpr'), '--db', Db]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  R:= Run(['explorer', '--db', Db, '--output', TPath.Combine(FWork, 'up.html')]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.IsFalse(R.Both.Contains('built by an older drag-lint'), R.Both);
  R:= Run(['sql', '--query', 'SELECT COUNT(*) AS n FROM symbol_names WHERE name = ''AddUp''', '--db', Db]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV200Upgrade20Test);

end.

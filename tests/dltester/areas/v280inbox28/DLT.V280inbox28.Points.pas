unit DLT.V280inbox28.Points;

/// <summary>Small open points of the backlog, one or two tests each: the
/// report file of lint-all --fix --json, a review behind a comment of several lines, component bindings of a qualified
/// name (a guard: right since 2.7), a domain two scripts declare, a none record whose parent has none, resolve-dbs for a project no section
/// names, and the short folders a killed Paradox module leaves.</summary>
/// <remarks>Category v280inbox28. The Control tests and QualifiedNameListsComponentBindings pass on the engine before the
/// change too; the other engine tests are red there.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The points, each on small sources of its own.</summary>
  [TestFixture]
  [Category('v280inbox28')]
  TDLTV280InboxTest = class
  strict private
    FFx: TC4Fx;
    procedure IndexSources;
    procedure SeedRepo(const pScripts: string; pExpect: Integer; const pSays: string);
    function DdlWith(const pRecords: TArray<string>): TC4Res;
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>lint-all --fix --json --output writes the array to the file and leaves stdout empty.</summary>
    [Test] procedure FixJsonGoesToTheOutputFile;
    /// <summary>Control: without --output the array stays on stdout.</summary>
    [Test] procedure ControlFixJsonOnStdout;
    /// <summary>A dl:ok behind the closer of a block comment of several lines reviews it.</summary>
    [Test] procedure ReviewBehindTheCommentCounts;
    /// <summary>Control: a dl:ok on the line after the comment does not.</summary>
    [Test] procedure ControlReviewBelowTheCommentDoesNotCount;
    /// <summary>find-callers --resolved of a qualified component name lists its .dfm bindings.</summary>
    [Test] procedure QualifiedNameListsComponentBindings;
    /// <summary>Control: a name of another class with the same last part does not.</summary>
    [Test] procedure ControlOtherClassListsNone;
    /// <summary>Two scripts with the same domain fill the repository.</summary>
    [Test] procedure SameDomainInTwoScripts;
    /// <summary>The same name with another type is refused with file, line and name.</summary>
    [Test] procedure OtherDomainOfTheSameNameIsRefused;
    /// <summary>A none record whose parent has none is named; with one for the parent, or a NULL key, nothing is said.</summary>
    [Test] procedure NoneRecordWithoutParentIsNamed;
    /// <summary>resolve-dbs for a project no section names points at the index beside it and still exits 2.</summary>
    [Test] procedure ResolveDbsNamesTheIndexBesideTheProject;
    /// <summary>Guard, right since 1.56: a procedural variable that is also used without parentheses proves nothing; one that is
    /// only called with parentheses, or asked for with Assigned, does.</summary>
    /// <param name="pFirst">The statement before the write.</param>
    /// <param name="pVerdict">The expected answer of check-init.</param>
    [Test]
    [TestCase('assigned', 'Ok := Assigned(pCb);,SET')]
    [TestCase('expression', 'Ok := pCb;,MAY-BE-UNSET')]
    [TestCase('condition', 'if pCb then Ok := True;,MAY-BE-UNSET')]
    [TestCase('statement', 'pCb;,MAY-BE-UNSET')]
    procedure CallWithoutParenthesesProvesNothing(const pFirst, pVerdict: string);
    /// <summary>The repository commands and the console create folders with the routine that survives a second creator.</summary>
    [Test] procedure FoldersAreCreatedRaceSafe;
    /// <summary>The sweep takes an old folder and leaves a new one, a foreign one and one with an open file.</summary>
    [Test] procedure SweepTakesOldFoldersOnly;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  PipeMod.Paradox.ShortDir;

// positive-control: commented-out-code
const
  EOL = #13#10;
  UNIT_HEAD = 'unit uS;' + EOL + 'interface' + EOL;
  UNIT_TAIL = 'implementation' + EOL + 'end.' + EOL;
  REPO_FILE = 'r.sqlite';
  DOMAIN_A = 'CREATE DOMAIN D_NAME AS VARCHAR(20);' + EOL;
  PARENT_REC = 'PARENT:ID=0';
  CHILD_REC = 'CHILD:ID=0;PARENT_ID=0';
  CHILD_NULL_REC = 'CHILD:ID=0;PARENT_ID=NULL';
  GAP_TEXT = 'none record of CHILD points to PARENT';
  EXIT_NOTHING_RESOLVED = 2;
  DAYS_OLD = 3;

procedure TDLTV280InboxTest.Setup;
begin
  FFx:= TC4Fx.Create('v280inbox28');
end;

procedure TDLTV280InboxTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLTV280InboxTest.IndexSources;
begin
  var R: TC4Res:= FFx.Run(['index', FFx.P('src'), '--db', FFx.P('a.sqlite'), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
end;

procedure TDLTV280InboxTest.FixJsonGoesToTheOutputFile;
begin
  FFx.Put('src\uS.pas', UNIT_HEAD + 'procedure Lonely;' + EOL + 'implementation' + EOL + 'procedure Lonely;' + EOL + 'begin' + EOL + 'end;' + EOL + 'end.' + EOL);
  IndexSources;
  var R: TC4Res:= FFx.Run(['lint-all', '--db', FFx.P('a.sqlite'), '--fix', '--json', '--output', FFx.P('fix.json'), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(TFile.Exists(FFx.P('fix.json')), 'no file; output: ' + R.Out);
  Assert.Contains(FFx.Text('fix.json'), '"fix_tier"');
  Assert.IsFalse(R.Out.Contains('"fix_tier"'), R.Out);
end;

procedure TDLTV280InboxTest.ControlFixJsonOnStdout;
begin
  FFx.Put('src\uS.pas', UNIT_HEAD + 'procedure Lonely;' + EOL + 'implementation' + EOL + 'procedure Lonely;' + EOL + 'begin' + EOL + 'end;' + EOL + 'end.' + EOL);
  IndexSources;
  Assert.Contains(FFx.Run(['lint-all', '--db', FFx.P('a.sqlite'), '--fix', '--json', '--library-db', 'none']).Out, '"fix_tier"');
end;

const
  BLOCK = UNIT_HEAD + 'implementation' + EOL + 'procedure P;' + EOL + 'begin' + EOL + '  { X := 1;' + EOL + '    Y := 2; }%s' + EOL + '  %s' + EOL +
    'end;' + EOL + 'end.' + EOL;
  REVIEW = '  // dl:ok commented-out-code -- kept as an example';
  COMMENT_FINDING = '] commented-out-code:';

procedure TDLTV280InboxTest.ReviewBehindTheCommentCounts;
begin
  FFx.Put('src\uS.pas', Format(BLOCK, ['', '']));
  Assert.Contains(FFx.Run(['lint', FFx.P('src\uS.pas'), '--enable', 'commented-out-code']).Out, COMMENT_FINDING, 'without a review');
  FFx.Put('src\uS.pas', Format(BLOCK, [REVIEW, '']));
  var S: string:= FFx.Run(['lint', FFx.P('src\uS.pas'), '--enable', 'commented-out-code']).Out;
  Assert.IsFalse(S.Contains(COMMENT_FINDING), S);
end;

procedure TDLTV280InboxTest.ControlReviewBelowTheCommentDoesNotCount;
begin
  FFx.Put('src\uS.pas', Format(BLOCK, ['', REVIEW]));
  Assert.Contains(FFx.Run(['lint', FFx.P('src\uS.pas'), '--enable', 'commented-out-code']).Out, COMMENT_FINDING);
end;

const
  FORM_SOURCE = 'unit uForm;' + EOL + 'interface' + EOL + 'type' + EOL + '  TForm1 = class(TForm)' + EOL + '    qry1: TDataSet;' + EOL +
    '    DataSource1: TDataSource;' + EOL + '  end;' + EOL + '  TOther = class' + EOL + '    qry2: TDataSet;' + EOL + '  end;' + EOL +
    'implementation' + EOL + '{$R *.dfm}' + EOL + 'end.' + EOL;
  FORM_LAYOUT = 'object Form1: TForm1' + EOL + '  object qry1: TDataSet' + EOL + '  end' + EOL + '  object DataSource1: TDataSource' + EOL +
    '    DataSet = qry1' + EOL + '  end' + EOL + 'end' + EOL;
  BINDING_ROW = 'uForm.DataSource1';

procedure TDLTV280InboxTest.QualifiedNameListsComponentBindings;
begin
  FFx.Put('src\uForm.pas', FORM_SOURCE);
  FFx.Put('src\uForm.dfm', FORM_LAYOUT);
  IndexSources;
  for var Name: string in ['qry1', 'TForm1.qry1', 'uForm.TForm1.qry1'] do
    Assert.Contains(FFx.Run(['query', 'find-callers', '--name', Name, '--resolved', '--db', FFx.P('a.sqlite')]).Out, BINDING_ROW, Name);
end;

procedure TDLTV280InboxTest.ControlOtherClassListsNone;
begin
  FFx.Put('src\uForm.pas', FORM_SOURCE);
  FFx.Put('src\uForm.dfm', FORM_LAYOUT);
  IndexSources;
  var S: string:= FFx.Run(['query', 'find-callers', '--name', 'TOther.qry1', '--resolved', '--db', FFx.P('a.sqlite')]).Out;
  Assert.IsFalse(S.Contains(BINDING_ROW), S);
end;

procedure TDLTV280InboxTest.SeedRepo(const pScripts: string; pExpect: Integer; const pSays: string);
begin
  var R: TC4Res:= FFx.Run(['repo', 'init', '--repo', FFx.P(REPO_FILE)]);
  Assert.AreEqual(0, R.Code, R.Out);
  R:= FFx.Run(['repo', 'seed-fb', '--repo', FFx.P(REPO_FILE), '--ddl', pScripts, '--apply']);
  Assert.AreEqual(pExpect, R.Code, R.Out);
  Assert.Contains(R.Out, pSays);
end;

procedure TDLTV280InboxTest.SameDomainInTwoScripts;
begin
  FFx.Put('a.sql', DOMAIN_A + 'CREATE TABLE T1 (ID INTEGER NOT NULL PRIMARY KEY, N D_NAME);' + EOL);
  FFx.Put('b.sql', DOMAIN_A + 'CREATE TABLE T2 (ID INTEGER NOT NULL PRIMARY KEY, N D_NAME);' + EOL);
  SeedRepo(FFx.P('a.sql') + ';' + FFx.P('b.sql'), 0, 'datasets inserted: 2');
end;

procedure TDLTV280InboxTest.OtherDomainOfTheSameNameIsRefused;
begin
  FFx.Put('a.sql', DOMAIN_A);
  FFx.Put('b.sql', '-- second' + EOL + 'CREATE DOMAIN D_NAME AS VARCHAR(30);' + EOL);
  SeedRepo(FFx.P('a.sql') + ';' + FFx.P('b.sql'), 1, 'b.sql(2): domain D_NAME is declared before');
end;

function TDLTV280InboxTest.DdlWith(const pRecords: TArray<string>): TC4Res;
begin
  var Args: TArray<string>:= ['repo', 'ddl', '--repo', FFx.P(REPO_FILE), '--output', FFx.P('ddl')];
  for var Rec: string in pRecords do
    Args:= Args + ['--none-record', Rec];
  Result:= FFx.Run(Args);
  Assert.AreEqual(0, Result.Code, Result.Out);
end;

procedure TDLTV280InboxTest.NoneRecordWithoutParentIsNamed;
begin
  FFx.Put('a.sql', 'CREATE TABLE PARENT (ID INTEGER NOT NULL PRIMARY KEY);' + EOL +
    'CREATE TABLE CHILD (ID INTEGER NOT NULL PRIMARY KEY, PARENT_ID INTEGER, CONSTRAINT FK_CP FOREIGN KEY (PARENT_ID) REFERENCES PARENT (ID));' + EOL);
  SeedRepo(FFx.P('a.sql'), 0, 'datasets inserted: 2');
  Assert.Contains(DdlWith([CHILD_REC]).Out, GAP_TEXT + ' through the foreign key FK_CP');
  Assert.IsFalse(DdlWith([CHILD_REC, PARENT_REC]).Out.Contains(GAP_TEXT), 'the parent has a record');
  Assert.IsFalse(DdlWith([CHILD_NULL_REC]).Out.Contains(GAP_TEXT), 'a NULL key is not checked');
end;

procedure TDLTV280InboxTest.ResolveDbsNamesTheIndexBesideTheProject;
begin
  FFx.Put('P.dproj', '<Project/>');
  var R: TC4Res:= FFx.Run(['resolve-dbs', '--project', FFx.P('P.dproj')]);
  Assert.AreEqual(EXIT_NOTHING_RESOLVED, R.Code, R.Out);
  Assert.Contains(R.Out, 'build it with: drag-lint index --project');
  FFx.Put('_D-RAG\P.sqlite', '');
  R:= FFx.Run(['resolve-dbs', '--project', FFx.P('P.dproj')]);
  Assert.AreEqual(EXIT_NOTHING_RESOLVED, R.Code, R.Out);
  Assert.Contains(R.Out, 'there is an index at the usual place beside the project: ' + FFx.P('_D-RAG\P.sqlite'));
end;

procedure TDLTV280InboxTest.CallWithoutParenthesesProvesNothing(const pFirst, pVerdict: string);
begin
  FFx.Put('src\uS.pas', 'unit uS;' + EOL + 'interface' + EOL + 'uses System.Classes;' + EOL + 'type' + EOL + '  TFn = function: Boolean;' + EOL +
    'var' + EOL + '  GCfg: TStringList;' + EOL + 'implementation' + EOL + 'function UseCfg: Boolean;' + EOL + 'begin' + EOL +
    '  Result := GCfg.Count > 0;' + EOL + 'end;' + EOL + 'procedure Each(pCb: TFn);' + EOL + 'var' + EOL + '  Ok: Boolean;' + EOL + 'begin' + EOL +
    '  ' + pFirst + EOL + '  GCfg := TStringList.Create;' + EOL + '  Ok := pCb();' + EOL + 'end;' + EOL + 'initialization' + EOL + '  Each(UseCfg);' + EOL +
    'end.' + EOL);
  IndexSources;
  Assert.Contains(FFx.Run(['check-init', 'uS.GCfg', '--db', FFx.P('a.sqlite')]).Out, 'verdict  ' + pVerdict + ' ');
end;

{ The calls that ask first and create then; the safe routine itself is in src\core. }
function PlainCreations(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '\b(TDirectory\.CreateDirectory|ForceDirectories)\s*\(').Count;
end;

procedure TDLTV280InboxTest.FoldersAreCreatedRaceSafe;
begin
  Assert.AreEqual(1, PlainCreations('  TDirectory.CreateDirectory(VDir);'), 'the scan sees a planted call');
  for var Folder: string in ['src\sql', 'src\tools\dl-console'] do
    for var Source: string in TDirectory.GetFiles(TPath.Combine(TDLPaths.RepoRoot, Folder), '*.pas') do
      if not Source.EndsWith('Console.ErrorReport.pas') then { one writer: the error report of this process }
        Assert.AreEqual(0, PlainCreations(TFile.ReadAllText(Source)), Source);
end;

procedure TDLTV280InboxTest.SweepTakesOldFoldersOnly;
begin
  for var Name: string in ['dlpdx-old', 'dlpdx-held', 'dlpdx-new', 'other-old'] do
  begin
    FFx.Put('lad\' + Name + '\bde-net\x.net', 'x');
    if not Name.EndsWith('new') then
      TDirectory.SetLastWriteTime(FFx.P('lad\' + Name), Now - DAYS_OLD);
  end;
  var Held: TFileStream:= TFileStream.Create(FFx.P('lad\dlpdx-held\bde-net\x.net'), fmOpenRead or fmShareExclusive);
  try
    Assert.AreEqual(1, SweepShortBdeDirs(FFx.P('lad')));
  finally
    Held.Free;
  end;
  Assert.IsFalse(TDirectory.Exists(FFx.P('lad\dlpdx-old')), 'old');
  for var Name: string in ['dlpdx-held', 'dlpdx-new', 'other-old'] do
    Assert.IsTrue(TFile.Exists(FFx.P('lad\' + Name + '\bde-net\x.net')), Name);
  Assert.AreEqual(1, SweepShortBdeDirs(FFx.P('lad')), 'the held folder goes once it is free');
  Assert.AreEqual(0, SweepShortBdeDirs(FFx.P('no-such-folder')));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280InboxTest);

end.
unit DLT.V315preview.Database;

/// <summary>2.15 PREVIEW315: `repo preview-change --connection`: the objects of the live database, what Firebird says to the change, and
/// the rows in the way.</summary>
/// <remarks>Spec: docs\wiki\repo-preview-change.md. Category v315preview. Every database is made by the test in a private embedded
/// Firebird 4.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V314repocheck.Fb;

type
  /// <summary>One table with a view, a trigger, an index and four rows.</summary>
  [TestFixture]
  [Category('v315preview')]
  TDLV315DatabaseTest = class
  strict private
    FFb: TScratchFb;
    function Preview(const pField, pChange: string): string;
  public
    /// <summary>The private Firebird, the database and a repository filled from it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Without a Firebird 4 on the machine there is nothing to test.</summary>
    [Setup] procedure Setup;
    /// <summary>NOT NULL: the rows without a value, with their keys and the SELECT for all.</summary>
    [Test] procedure RowsInTheWay;
    /// <summary>NOT NULL on a field that always has a value: said so.</summary>
    [Test] procedure NoRowInTheWay;
    /// <summary>A new CHECK: the rows that break it, and none for one they all pass.</summary>
    [Test] procedure NewCheck;
    /// <summary>A shorter type: the values that do not fit; Firebird refuses it.</summary>
    [Test] procedure ShorterType;
    /// <summary>A new name: the view and the trigger break, and Firebird refuses it.</summary>
    [Test] procedure Rename;
    /// <summary>A wider type: Firebird can do it, the statement is shown.</summary>
    [Test] procedure WiderType;
    /// <summary>A caption is not asked of the database; the password never shows.</summary>
    [Test] procedure CaptionAndPassword;
    /// <summary>After all previews the table is as it was.</summary>
    [Test] procedure NothingIsWritten;
  end;

implementation

uses
  System.RegularExpressions, System.SysUtils, DLT.Process;

const
  R_FILE = 'r.dlrepo';
  DB = 'live.fdb';
  { NAME is NULL in 2 and 4; QTY is always there; NOTE is used by nothing }
  SCHEMA = 'CREATE TABLE T (ID INTEGER NOT NULL, NAME VARCHAR(20), QTY INTEGER, NOTE VARCHAR(10), CONSTRAINT PK_T PRIMARY KEY (ID));'#10 +
    'CREATE VIEW V_T AS SELECT ID, NAME FROM T;'#10'SET TERM ^ ;'#10 +
    'CREATE TRIGGER T_BI FOR T BEFORE INSERT AS BEGIN IF (NEW.NAME = ''x'') THEN NEW.NAME = NULL; END^'#10'SET TERM ; ^'#10'COMMIT;'#10 +
    'INSERT INTO T VALUES (1, ''a name with 19 char'', 10, ''n'');'#10'INSERT INTO T VALUES (2, NULL, 5, NULL);'#10 +
    'INSERT INTO T VALUES (3, ''short'', -7, NULL);'#10'INSERT INTO T VALUES (4, NULL, 1, ''long note'');';

procedure TDLV315DatabaseTest.SetupFixture;
var
  Run: TDLProcResult;
begin
  if not TScratchFb.Available then Exit;
  FFb:= TScratchFb.Create('v315preview');
  FFb.NewWork;
  FFb.Make(DB, SCHEMA);
  Run:= FFb.Repo(['init', '--repo', R_FILE]);
  Assert.AreEqual<Integer>(0, Run.ExitCode, Run.Both);
  Run:= FFb.Repo(['seed-fb', '--repo', R_FILE, '--connection', FFb.Connection(DB), '--apply']);
  Assert.AreEqual<Integer>(0, Run.ExitCode, Run.Both);
end;

procedure TDLV315DatabaseTest.TearDownFixture;
begin
  FreeAndNil(FFb);
end;

procedure TDLV315DatabaseTest.Setup;
begin
  if FFb = nil then Assert.Pass('SKIP no Firebird 4 on this machine');
end;

function TDLV315DatabaseTest.Preview(const pField, pChange: string): string;
begin
  var Run: TDLProcResult:= FFb.Repo(['preview-change', '--repo', R_FILE, '--connection', FFb.Connection(DB), '--field', pField, '--change', pChange]);
  Assert.AreEqual<Integer>(0, Run.ExitCode, Run.Both);
  Assert.IsFalse(Run.Both.Contains(PW), 'the password shows');
  Result:= Run.StdOut;
end;

procedure TDLV315DatabaseTest.RowsInTheWay;
begin
  var Text: string:= Preview('T.NAME', 'not-null=yes');
  Assert.IsMatch('(?m)^  \[breaking\] NOT NULL on NAME', Text);
  Assert.Contains(Text, '2 row(s): ID=2; ID=4; all of them: SELECT ');
  Assert.IsMatch('(?m)^  rows in the way +1 ', Text);
end;

procedure TDLV315DatabaseTest.NoRowInTheWay;
begin
  Assert.IsMatch('(?m)^  \[harmless\] NOT NULL on QTY', Preview('T.QTY', 'not-null=yes'));
end;

procedure TDLV315DatabaseTest.NewCheck;
begin
  var Text: string:= Preview('T.QTY', 'check=QTY > 0');
  Assert.IsMatch('(?m)^  \[breaking\] CHECK \(new\)', Text);
  Assert.Contains(Text, '1 row(s): ID=3; ');
  Assert.IsMatch('(?m)^  \[harmless\] CHECK \(new\)', Preview('T.QTY', 'check=VALUE > -10'));
end;

procedure TDLV315DatabaseTest.ShorterType;
begin
  var Text: string:= Preview('T.NAME', 'type=VARCHAR(10)');
  Assert.IsMatch('(?m)^  \[breaking\] ALTER TABLE T', Text);
  Assert.IsMatch('(?s)\[breaking\] values that do not convert\s+1 row\(s\)', Text);
  Assert.IsMatch('(?s)\[harmless\] values that do not convert\s+0 row\(s\)', Preview('T.NAME', 'type=VARCHAR(19)'));
end;

procedure TDLV315DatabaseTest.Rename;
begin
  var Text: string:= Preview('T.NAME', 'rename=LABEL');
  Assert.IsMatch('(?m)^  \[breaking\] V_T', Text);
  Assert.IsMatch('(?m)^  \[breaking\] T_BI', Text);
  Assert.IsMatch('(?s)\[breaking\] ALTER TABLE T\s+dependency: ', Text);
  Assert.IsMatch('(?s)\[harmless\] ALTER TABLE T\s+ALTER TABLE "T" ALTER "NOTE" TO "REMARK"', Preview('T.NOTE', 'rename=REMARK').Replace('ALTER COLUMN', 'ALTER'));
end;

procedure TDLV315DatabaseTest.WiderType;
begin
  var Text: string:= Preview('T.NOTE', 'type=VARCHAR(30)');
  Assert.IsMatch('(?s)\[harmless\] ALTER TABLE T\s+ALTER TABLE "T"[^\n]*VARCHAR\(30\)', Text);
  Assert.IsFalse(TRegEx.IsMatch(Text, 'rows in the way'));
end;

procedure TDLV315DatabaseTest.CaptionAndPassword;
begin
  Assert.IsFalse(TRegEx.IsMatch(Preview('T.NAME', 'caption=Label'), 'ALTER TABLE'));
end;

procedure TDLV315DatabaseTest.NothingIsWritten;
begin
  { NAME can still be NULL and QTY still be negative }
  FFb.Sql(DB, 'INSERT INTO T (ID, QTY) VALUES (9, -1);'#10'DELETE FROM T WHERE ID = 9;');
  Assert.IsMatch('(?m)^  \[breaking\] NOT NULL on NAME', Preview('T.NAME', 'not-null=yes'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315DatabaseTest);

end.

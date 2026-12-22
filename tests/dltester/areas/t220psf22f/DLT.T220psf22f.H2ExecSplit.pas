unit DLT.T220psf22f.H2ExecSplit;

/// <summary>Self-test of the t4fs16 helper TH2.Exec: it splits a script on ';' but must NOT split inside a single-quoted SQL string literal (a '' pair inside a literal is an escaped quote, not the end of it).</summary>
/// <remarks>Found while twinning run_about_freshness_states (2.2 PSF22F): the fingerprint values hold semicolons and the twin had to build them with char(59). Scratch DB in the temp folder, deleted by the test.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TH2.Exec statement splitting.</summary>
  [TestFixture]
  [Category('t220psf22f')]
  TDLT220psf22fH2ExecSplitTest = class
  public
    /// <summary>A semicolon inside a string literal stays in the stored value.</summary>
    [Test]
    procedure SemicolonInLiteralIsKept;
    /// <summary>A doubled quote inside a literal does not end it, so a following semicolon is still inside.</summary>
    [Test]
    procedure EscapedQuoteThenSemicolonIsKept;
    /// <summary>Statements outside literals are still split on ';' (control: the splitter still splits).</summary>
    [Test]
    procedure SeparateStatementsStillSplit;
  end;

implementation

uses
  DLT.Temp,
  System.SysUtils,
  System.IOUtils,
  DLT.T4fs16.H2Common;

function NewDb: string;
begin
  Result:= TPath.Combine(TDLTemp.NewTestDir('t220psf22f', 'h2exec'), 'h2exec-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.sqlite');
  TH2.Exec(Result, 'CREATE TABLE t(k INTEGER, v TEXT)');  // dl:ok sql-table-without-primary-key@4dce -- scratch table in a throwaway in-memory database, only the exec split is under test
end;

procedure TDLT220psf22fH2ExecSplitTest.SemicolonInLiteralIsKept;
begin
  var Db: string:= NewDb;
  try
    TH2.Exec(Db, 'INSERT INTO t VALUES (1, ''v=1;schema=2;pp=3'')');
    Assert.AreEqual('v=1;schema=2;pp=3', TH2.Scalar(Db, 'SELECT v FROM t WHERE k=1'));
  finally
    TFile.Delete(Db);
  end;
end;

procedure TDLT220psf22fH2ExecSplitTest.EscapedQuoteThenSemicolonIsKept;
begin
  var Db: string:= NewDb;
  try
    TH2.Exec(Db, 'INSERT INTO t VALUES (1, ''it''''s;here'')');
    Assert.AreEqual('it''s;here', TH2.Scalar(Db, 'SELECT v FROM t WHERE k=1'));
  finally
    TFile.Delete(Db);
  end;
end;

procedure TDLT220psf22fH2ExecSplitTest.SeparateStatementsStillSplit;
begin
  var Db: string:= NewDb;
  try
    TH2.Exec(Db, 'INSERT INTO t VALUES (1, ''a''); INSERT INTO t VALUES (2, ''b;c''); UPDATE t SET v=''z'' WHERE k=1');
    Assert.AreEqual('z', TH2.Scalar(Db, 'SELECT v FROM t WHERE k=1'));
    Assert.AreEqual('b;c', TH2.Scalar(Db, 'SELECT v FROM t WHERE k=2'));
  finally
    TFile.Delete(Db);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT220psf22fH2ExecSplitTest);

end.

unit DLT.D2b1.DfmPasswordEditUnmasked;

/// <summary>Rule dfm-password-edit-unmasked (project-wide, info, CWE-549): edits whose name matches
/// pass|pwd and that have no mask fire (TEdit, TcxTextEdit, TMaskEdit); masked edits, non-matching
/// names and labels stay silent; the fix inserts the mask property and a second run is a no-op.</summary>
/// <remarks>Twin of tests\autotest\run_dfm_password_edit_unmasked.ps1 (9 checks -> 9 tests, same
/// expectations; the fixture and expected\uLogin.fixed.dfm stay in
/// tests\lint-project\dfm-password-edit-unmasked). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_dfm_password_edit_unmasked.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDfmPasswordTest = class
  strict private
    FWork: string;
    FIndexCode: Integer;
    FFindings: TArray<TDLFinding>;
    FFixedEqual: Boolean;
    FSecondRunEqual: Boolean;
    FReindexCode: Integer;
    FAfterCount: Integer;
    function HasLine(pLine: Integer): Boolean;
  public
    /// <summary>Indexes a scratch copy, lints, fixes twice, reindexes.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>positive: TEdit edtPassword flagged (line 2).</summary>
    [Test] procedure TEditFlagged;
    /// <summary>positive: TcxTextEdit edtPwdConfirm flagged (line 5).</summary>
    [Test] procedure CxTextEditFlagged;
    /// <summary>positive: TMaskEdit edtOldPass flagged (line 20).</summary>
    [Test] procedure MaskEditFlagged;
    /// <summary>negative: edtUserName / edtPassMasked / edtPassCx / lblPassword silent (exactly 3 findings).</summary>
    [Test] procedure OnlyThreeFindings;
    /// <summary>severity is info.</summary>
    [Test] procedure SeverityInfo;
    /// <summary>fix: result is byte-identical to expected\uLogin.fixed.dfm.</summary>
    [Test] procedure FixMatchesExpected;
    /// <summary>fix: second run leaves the bytes unchanged.</summary>
    [Test] procedure SecondRunNoOp;
    /// <summary>fix: the reindexed fixed file no longer fires.</summary>
    [Test] procedure FixedFileClean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.Misc,
  DLT.Paths,
  DLT.WorkDir;

const
  RULE = 'dfm-password-edit-unmasked';

function TDLD2bDfmPasswordTest.HasLine(pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TDLFinding in FFindings do
    if F.StartLine = pLine then
      Exit(True);
end;

procedure TDLD2bDfmPasswordTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('dfmpwd');
  var Fx: string:= TPath.Combine(FWork, 'fx');
  TDirectory.CreateDirectory(Fx);
  var Source: string:= TDLPaths.Repo('tests\lint-project\' + RULE);
  for var F: string in TDirectory.GetFiles(Source) do
    TFile.Copy(F, TPath.Combine(Fx, TPath.GetFileName(F)), True);
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  FIndexCode:= TDLEngine.Run(['index', Fx, '--db', Db], FWork).ExitCode;
  FFindings:= TD2b.LintAll(Db, RULE, FWork);
  var Dfm: string:= TPath.Combine(Fx, 'uLogin.dfm');
  var Want: string:= TPath.Combine(Source, 'expected\uLogin.fixed.dfm');
  TDLEngine.Run(['lint-all', '--db', Db, '--rule', RULE, '--fix', '--fix-rule', RULE, '--apply', '--no-compile-gate',
    '--no-backup'], FWork);
  FFixedEqual:= TMisc.SameBytes(TMisc.Bytes(Dfm), TMisc.Bytes(Want));
  var Before: TBytes:= TMisc.Bytes(Dfm);
  TDLEngine.Run(['lint-all', '--db', Db, '--rule', RULE, '--fix', '--fix-rule', RULE, '--apply', '--no-compile-gate',
    '--no-backup'], FWork);
  FSecondRunEqual:= TMisc.SameBytes(Before, TMisc.Bytes(Dfm));
  FReindexCode:= TDLEngine.Run(['index', Fx, '--db', Db], FWork).ExitCode;
  FAfterCount:= Length(TD2b.LintAll(Db, RULE, FWork));
end;

procedure TDLD2bDfmPasswordTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDfmPasswordTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDfmPasswordTest.TEditFlagged;
begin
  Assert.IsTrue(HasLine(2), 'TEdit edtPassword (line 2) flagged');
end;

procedure TDLD2bDfmPasswordTest.CxTextEditFlagged;
begin
  Assert.IsTrue(HasLine(5), 'TcxTextEdit edtPwdConfirm (line 5) flagged');  // dl:ok magic-literal@289c -- REVIEWED 2026-12-03 DTEST2b: the fixture line number the runner asserts on
end;

procedure TDLD2bDfmPasswordTest.MaskEditFlagged;
begin
  Assert.IsTrue(HasLine(20), 'TMaskEdit edtOldPass (line 20) flagged');  // dl:ok magic-literal@2bf5 -- REVIEWED 2026-12-03 DTEST2b: the fixture line number the runner asserts on
end;

procedure TDLD2bDfmPasswordTest.OnlyThreeFindings;
begin
  Assert.AreEqual(3, Integer(Length(FFindings)), 'finding count');
end;

procedure TDLD2bDfmPasswordTest.SeverityInfo;
begin
  Assert.IsTrue(Length(FFindings) > 0, 'there is a finding to read');
  Assert.AreEqual('info', FFindings[0].Severity, 'severity of the first finding');
end;

procedure TDLD2bDfmPasswordTest.FixMatchesExpected;
begin
  Assert.IsTrue(FFixedEqual, 'fixed uLogin.dfm is byte-identical to expected\uLogin.fixed.dfm');
end;

procedure TDLD2bDfmPasswordTest.SecondRunNoOp;
begin
  Assert.IsTrue(FSecondRunEqual, 'second --fix --apply run left the bytes unchanged');
end;

procedure TDLD2bDfmPasswordTest.FixedFileClean;
begin
  Assert.AreEqual(0, FReindexCode, 'reindex exit code');
  Assert.AreEqual(0, FAfterCount, 'findings after the fix');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDfmPasswordTest);

end.

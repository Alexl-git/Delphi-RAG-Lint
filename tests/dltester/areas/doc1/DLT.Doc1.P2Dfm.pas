unit DLT.Doc1.P2Dfm;

/// <summary>document emits a Handles: fact from the form's DFM event wiring and none for an unwired handler (run_doc_p2_dfm.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_dfm.ps1 (6 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document emits a Handles: fact from the form's DFM event wiring and none for an unwired handler (run_doc_p2_dfm.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1P2DfmTest = class
  strict private
    FWork: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FClickBlock: string;
    FClickFound: Boolean;
    FUnwiredBlock: string;
    FUnwiredFound: Boolean;
    FBefore: string;
    FAfter: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure ApplyExitsZero;
    /// <summary>Button1Click has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure ClickHasManagedBlock;
    /// <summary>Button1Click Handles is exactly Button1.OnClick.</summary>
    [Test] procedure ClickHandlesButton1OnClick;
    /// <summary>Unwired has NO Handles fact (absence over a guessed fact).</summary>
    [Test] procedure UnwiredNoHandles;
    /// <summary>idempotent: Handles value unchanged after reindex + 2nd apply.</summary>
    [Test] procedure HandlesIdempotent;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.FX,
  System.RegularExpressions;

  function HandlesValue(const pBlock: string): string;
  begin
    var Mt: TMatch:= TRegEx.Match(pBlock, 'Handles: ([^\r\n]*)');
    Result:= (if Mt.Success then Mt.Groups[1].Value.Trim else '');
  end;

  function BlockOf(const pLines: TArray<string>; const pDecl: string; out pFound: Boolean): string;
  begin
    pFound:= False;
    for var L: string in pLines do
      if TD1.M(L, pDecl) then
        pFound:= True;
    Result:= TD1.BlockAbove(pLines, pDecl).Replace('<para>', '').Replace('</para>', '');
  end;

procedure TDLDoc1P2DfmTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('docp2dfm', ['tests\autodoc\fixtures\docp2\dfmwire\uForm.pas', 'tests\autodoc\fixtures\docp2\dfmwire\uForm.dfm'], Src);
  var Pas: string:= Src + '\uForm.pas';
  var Db: string:= FWork + '\docp2dfm.sqlite';
  FIdxRc:= TFX.Index(Src, Db, FWork).ExitCode;
  FApplyRc:= TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--apply'], FWork).ExitCode;
  var Ls: TArray<string>:= TD1.Lines(TD1.Get(Pas));
  FClickBlock:= BlockOf(Ls, '^\s*procedure Button1Click\(Sender: TObject\);\s*$', FClickFound);
  FUnwiredBlock:= BlockOf(Ls, '^\s*procedure Unwired\(Sender: TObject\);\s*$', FUnwiredFound);
  FBefore:= HandlesValue(FClickBlock);
  TFX.Index(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--apply'], FWork);
  var Dummy: Boolean;
  FAfter:= HandlesValue(BlockOf(TD1.Lines(TD1.Get(Pas)), '^\s*procedure Button1Click\(Sender: TObject\);\s*$', Dummy));
end;

procedure TDLDoc1P2DfmTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1P2DfmTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1P2DfmTest.ApplyExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLDoc1P2DfmTest.ClickHasManagedBlock;
begin
  Assert.IsTrue(FClickFound and TD1.M(FClickBlock, '<!-- drag-lint:auto BEGIN -->'), FClickBlock);
end;

procedure TDLDoc1P2DfmTest.ClickHandlesButton1OnClick;
begin
  Assert.AreEqual('Button1.OnClick', FBefore, FClickBlock);
end;

procedure TDLDoc1P2DfmTest.UnwiredNoHandles;
begin
  Assert.IsTrue((not FUnwiredFound) or (FUnwiredBlock = '') or (not TD1.M(FUnwiredBlock, 'Handles:')), FUnwiredBlock);
end;

procedure TDLDoc1P2DfmTest.HandlesIdempotent;
begin
  Assert.IsTrue((FAfter <> '') and (FBefore = FAfter), 'before=' + FBefore + ' after=' + FAfter);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1P2DfmTest);

end.

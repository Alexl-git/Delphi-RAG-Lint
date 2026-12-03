unit DLT.Fix.ExtractMethod;

/// <summary>`extract-method`: dry-run preview, json edit set, --apply result (compiles, with or without a .bak), a
/// refusal when a local is read after the selection, the orphan `var` cleanup, the single-routine refusal and the usage
/// error.</summary>
/// <remarks>Twin of tests\refactor\run_extract_method.ps1 (17 checks -> 17 tests, same expectations; the compile
/// checks run dcc64 through rsvars.bat and pass when it is absent, as the old runner). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_extract_method.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixExtractMethodTest = class
  strict private
    FWork: string;
    FDry: string;
    FJsonRows: Integer;
    FJsonFields: Boolean;
    FApplyText: string;
    FApplyBak: Boolean;
    FApplyCompiles: Boolean;
    FApplyDetail: string;
    FBackupBak: Boolean;
    FReadAfterRc: Integer;
    FReadAfterText: string;
    FMultiText: string;
    FMultiCompiles: Boolean;
    FMultiDetail: string;
    FRefuseRc: Integer;
    FRefuseText: string;
    FUsageRc: Integer;
  public
    /// <summary>Runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>dry-run preview mentions the new method name.</summary>
    [Test] procedure DryRunMentionsName;
    /// <summary>json edit set non-empty.</summary>
    [Test] procedure JsonNonEmpty;
    /// <summary>json edit has file/line/text fields.</summary>
    [Test] procedure JsonFields;
    /// <summary>apply inserted the new method.</summary>
    [Test] procedure ApplyInsertedMethod;
    /// <summary>apply replaced the run with a call.</summary>
    [Test] procedure ApplyReplacedWithCall;
    /// <summary>apply: no .bak written with --no-backup.</summary>
    [Test] procedure ApplyNoBakWithNoBackup;
    /// <summary>apply result compiles (dcc64).</summary>
    [Test] procedure ApplyCompiles;
    /// <summary>apply without --no-backup writes a .bak.</summary>
    [Test] procedure ApplyWritesBak;
    /// <summary>carried#1: refuses (nonzero exit).</summary>
    [Test] procedure ReadAfterRefusesExit;
    /// <summary>carried#1: reason says used outside the selection.</summary>
    [Test] procedure ReadAfterReason;
    /// <summary>carried#2: orphan 'var' keyword removed from caller.</summary>
    [Test] procedure MultiVarOrphanVarGone;
    /// <summary>carried#2: new method still declares t and u.</summary>
    [Test] procedure MultiVarNewMethod;
    /// <summary>carried#2: caller body reduced to the call.</summary>
    [Test] procedure MultiVarCallerCall;
    /// <summary>carried#2: apply result compiles (dcc64).</summary>
    [Test] procedure MultiVarCompiles;
    /// <summary>refuse: nonzero exit.</summary>
    [Test] procedure RefuseExit;
    /// <summary>refuse: reason mentions single routine.</summary>
    [Test] procedure RefuseReason;
    /// <summary>usage error: missing --from-line/--to-line/--name exits nonzero.</summary>
    [Test] procedure UsageErrorExit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

const
  SRC = 'tests\refactor\extractmethod\';

procedure TDLFixExtractMethodTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('extractmethod');
  var Basic: string:= TFX.Fixture(SRC + 'Basic.pas');
  FDry:= TDLEngine.Run(['extract-method', '--file', Basic, '--from-line', '8', '--to-line', '9', '--name', 'Extracted',
    '--dry-run'], FWork).StdOut;
  var Root: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['extract-method', '--file', Basic, '--from-line', '8', '--to-line', '9',
    '--name', 'Extracted', '--json'], FWork).StdOut, '[');
  try
    if Root is TJSONArray then
    begin
      FJsonRows:= TJSONArray(Root).Count;
      if (FJsonRows > 0) and (TJSONArray(Root).Items[0] is TJSONObject) then
      begin
        var O: TJSONObject:= TJSONObject(TJSONArray(Root).Items[0]);
        FJsonFields:= (O.GetValue('file') <> nil) and (O.GetValue('line') <> nil) and (O.GetValue('text') <> nil);
      end;
    end;
  finally
    Root.Free;
  end;

  var D1: string:= TPath.Combine(FWork, 'apply');
  TDirectory.CreateDirectory(D1);
  var T1: string:= TDLWorkDir.CopyInto(Basic, D1);
  TDLEngine.Run(['extract-method', '--file', T1, '--from-line', '8', '--to-line', '9', '--name', 'Extracted', '--apply',
    '--no-compile-gate', '--no-backup'], FWork);
  FApplyText:= TFile.ReadAllText(T1);
  FApplyBak:= TFile.Exists(T1 + '.bak');
  FApplyCompiles:= TFix.Compiles(D1, 'Basic.pas', '-B', FApplyDetail);

  var D2: string:= TPath.Combine(FWork, 'backup');
  TDirectory.CreateDirectory(D2);
  var T2: string:= TDLWorkDir.CopyInto(Basic, D2);
  TDLEngine.Run(['extract-method', '--file', T2, '--from-line', '8', '--to-line', '9', '--name', 'Extracted', '--apply',
    '--no-compile-gate'], FWork);
  FBackupBak:= TFile.Exists(T2 + '.bak');

  var RA: TDLRunResult:= TDLEngine.Run(['extract-method', '--file', TFX.Fixture(SRC + 'ReadAfter.pas'), '--from-line', '8',
    '--to-line', '9', '--name', 'Extracted', '--dry-run'], FWork);
  FReadAfterRc:= RA.ExitCode;
  FReadAfterText:= RA.Both;

  var D3: string:= TPath.Combine(FWork, 'multivar');
  TDirectory.CreateDirectory(D3);
  var T3: string:= TDLWorkDir.CopyInto(TFX.Fixture(SRC + 'MultiVar.pas'), D3);
  TDLEngine.Run(['extract-method', '--file', T3, '--from-line', '10', '--to-line', '12', '--name', 'Inner', '--apply',
    '--no-compile-gate', '--no-backup'], FWork);
  FMultiText:= TFile.ReadAllText(T3);
  FMultiCompiles:= TFix.Compiles(D3, 'MultiVar.pas', '-B', FMultiDetail);

  var RF: TDLRunResult:= TDLEngine.Run(['extract-method', '--file', TFX.Fixture(SRC + 'Refuse.pas'), '--from-line', '8',
    '--to-line', '11', '--name', 'Nope', '--dry-run'], FWork);
  FRefuseRc:= RF.ExitCode;
  FRefuseText:= RF.Both;

  FUsageRc:= TDLEngine.Run(['extract-method', '--file', Basic], FWork).ExitCode;
end;

procedure TDLFixExtractMethodTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixExtractMethodTest.DryRunMentionsName;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDry, 'Extracted'), FDry);
end;

procedure TDLFixExtractMethodTest.JsonNonEmpty;
begin
  Assert.IsTrue(FJsonRows >= 1, 'json edit rows: ' + IntToStr(FJsonRows));
end;

procedure TDLFixExtractMethodTest.JsonFields;
begin
  Assert.IsTrue(FJsonFields, 'first edit must carry file, line and text');
end;

procedure TDLFixExtractMethodTest.ApplyInsertedMethod;
begin
  Assert.IsTrue(TRegEx.IsMatch(FApplyText, 'procedure Extracted\(a: Integer\)'), FApplyText);
end;

procedure TDLFixExtractMethodTest.ApplyReplacedWithCall;
begin
  Assert.IsTrue(TRegEx.IsMatch(FApplyText, 'Extracted\(a\);'), FApplyText);
end;

procedure TDLFixExtractMethodTest.ApplyNoBakWithNoBackup;
begin
  Assert.IsFalse(FApplyBak, '.bak written despite --no-backup');
end;

procedure TDLFixExtractMethodTest.ApplyCompiles;
begin
  Assert.IsTrue(FApplyCompiles, FApplyDetail);
end;

procedure TDLFixExtractMethodTest.ApplyWritesBak;
begin
  Assert.IsTrue(FBackupBak, 'no .bak written');
end;

procedure TDLFixExtractMethodTest.ReadAfterRefusesExit;
begin
  Assert.AreNotEqual(0, FReadAfterRc, 'exit code');
end;

procedure TDLFixExtractMethodTest.ReadAfterReason;
begin
  Assert.IsTrue(TRegEx.IsMatch(FReadAfterText, 'used outside the selection'), FReadAfterText);
end;

procedure TDLFixExtractMethodTest.MultiVarOrphanVarGone;
begin
  Assert.IsFalse(TRegEx.IsMatch(FMultiText, 'procedure P\(a: Integer\);\s*var\s*begin'), FMultiText);
end;

procedure TDLFixExtractMethodTest.MultiVarNewMethod;
begin
  Assert.IsTrue(TRegEx.IsMatch(FMultiText, 'procedure Inner\(a: Integer\)'), FMultiText);
end;

procedure TDLFixExtractMethodTest.MultiVarCallerCall;
begin
  Assert.IsTrue(TRegEx.IsMatch(FMultiText, 'Inner\(a\);'), FMultiText);
end;

procedure TDLFixExtractMethodTest.MultiVarCompiles;
begin
  Assert.IsTrue(FMultiCompiles, FMultiDetail);
end;

procedure TDLFixExtractMethodTest.RefuseExit;
begin
  Assert.AreNotEqual(0, FRefuseRc, 'exit code');
end;

procedure TDLFixExtractMethodTest.RefuseReason;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRefuseText, 'single routine'), FRefuseText);
end;

procedure TDLFixExtractMethodTest.UsageErrorExit;
begin
  Assert.AreNotEqual(0, FUsageRc, 'exit code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixExtractMethodTest);

end.

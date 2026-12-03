unit DLT.Fix.FixUnit;

/// <summary>`lint &lt;file&gt; --fix [--apply]` with no targeting flags fixes ALL fixable findings of a unit: the
/// preview writes nothing, the apply writes both fixes and a .bak.</summary>
/// <remarks>Twin of tests\autofix\run_fix_unit.ps1 (12 checks -> 12 tests, same expectations). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_fix_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixUnitTest = class
  strict private
    FWork: string;
    FPreviewText: string;
    FApplyText: string;
    FSamePreview: Boolean;
    FBakAfterPreview: Boolean;
    FLines: TArray<string>;
    FBakExists: Boolean;
    FBakText: string;
  public
    /// <summary>Runs the preview and the apply once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>preview: summary reports 2 fixable finding(s).</summary>
    [Test] procedure PreviewSummary;
    /// <summary>preview: dry-run mentions delete lines 8..8.</summary>
    [Test] procedure PreviewDelete;
    /// <summary>preview: dry-run mentions replace on L7.</summary>
    [Test] procedure PreviewReplace;
    /// <summary>preview: file NOT modified on disk.</summary>
    [Test] procedure PreviewFileUntouched;
    /// <summary>preview: NO .bak written.</summary>
    [Test] procedure PreviewNoBak;
    /// <summary>apply: summary reports applied 2 edit(s) across 1 file(s).</summary>
    [Test] procedure ApplySummary;
    /// <summary>apply: line 7 parens stripped.</summary>
    [Test] procedure ApplyParensStripped;
    /// <summary>apply: self-assignment line removed.</summary>
    [Test] procedure ApplySelfAssignmentRemoved;
    /// <summary>apply: file line count shrank by 1 (11 lines -> 10).</summary>
    [Test] procedure ApplyLineCount;
    /// <summary>apply: .bak written.</summary>
    [Test] procedure ApplyBakWritten;
    /// <summary>apply: .bak holds the ORIGINAL "((A + B))".</summary>
    [Test] procedure BakHasParens;
    /// <summary>apply: .bak holds the ORIGINAL "X := X;".</summary>
    [Test] procedure BakHasSelfAssignment;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.Fix.Common,
  DLT.FX;

procedure TDLFixUnitTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixunit');
  var Target: string:= TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\multi.pas'), FWork);
  var Bak: string:= Target + '.bak';
  var Before: TArray<Byte>:= TFix.Bytes(Target);
  FPreviewText:= TDLEngine.Run(['lint', Target, '--fix'], FWork).StdOut;
  var After: TArray<Byte>:= TFix.Bytes(Target);
  FSamePreview:= (Length(Before) = Length(After)) and CompareMem(@Before[0], @After[0], Length(Before));
  FBakAfterPreview:= TFile.Exists(Bak);
  TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\multi.pas'), FWork);
  FApplyText:= TDLEngine.Run(['lint', Target, '--fix', '--apply'], FWork).StdOut;
  FLines:= TFile.ReadAllLines(Target);
  FBakExists:= TFile.Exists(Bak);
  FBakText:= (if FBakExists then TFile.ReadAllText(Bak) else '');
end;

procedure TDLFixUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixUnitTest.PreviewSummary;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPreviewText, 'autofix: 2 fixable finding\(s\) -- pass --apply to write'), FPreviewText);
end;

procedure TDLFixUnitTest.PreviewDelete;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPreviewText, 'delete lines 8\.\.8'), FPreviewText);
end;

procedure TDLFixUnitTest.PreviewReplace;
begin
  Assert.IsTrue(TRegEx.IsMatch(FPreviewText, 'replace L7:'), FPreviewText);
end;

procedure TDLFixUnitTest.PreviewFileUntouched;
begin
  Assert.IsTrue(FSamePreview, 'file bytes changed by the preview');
end;

procedure TDLFixUnitTest.PreviewNoBak;
begin
  Assert.IsFalse(FBakAfterPreview, '.bak written by the preview');
end;

procedure TDLFixUnitTest.ApplySummary;
begin
  Assert.IsTrue(TRegEx.IsMatch(FApplyText, 'autofix: applied 2 edit\(s\) across 1 file\(s\) \(\.bak written\)'), FApplyText);
end;

procedure TDLFixUnitTest.ApplyParensStripped;
begin
  Assert.IsTrue((Length(FLines) >= 7) and (FLines[6].Trim = 'X := (A + B);'), 'line 7');  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
end;

procedure TDLFixUnitTest.ApplySelfAssignmentRemoved;
begin
  var Left: Integer:= 0;
  for var L: string in FLines do
    if TRegEx.IsMatch(L, '^\s*X := X;\s*$') then
      Inc(Left);
  Assert.AreEqual(0, Left, 'X := X; lines left');
end;

procedure TDLFixUnitTest.ApplyLineCount;
begin
  Assert.AreEqual<Integer>(10, Length(FLines), 'line count after the fix');  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: expected line count of the old runner check
end;

procedure TDLFixUnitTest.ApplyBakWritten;
begin
  Assert.IsTrue(FBakExists, '.bak exists');
end;

procedure TDLFixUnitTest.BakHasParens;
begin
  Assert.IsTrue(FBakExists and FBakText.Contains('((A + B))'), '.bak keeps ((A + B))');
end;

procedure TDLFixUnitTest.BakHasSelfAssignment;
begin
  Assert.IsTrue(FBakExists and FBakText.Contains('X := X;'), '.bak keeps X := X;');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixUnitTest);

end.

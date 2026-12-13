unit DLT.V169allowfix.YadfMirror;

/// <summary>Guard: the YADF vendor copy of the review-marker unit stays identical to src\lint.</summary>
/// <remarks>INBOX-v1683-verify2-real-reds item 3: the copy at C:\Projects\YADF\vendor\drag-lint had drifted from
/// src\lint\DRagLint.Lint.ReviewMarker.pas until YADF b07d5ac re-synced it. Byte comparison. When YADF is not
/// checked out on this machine the test passes with a stated reason (DLTester has no skip state), so a machine
/// without YADF is not red. Category v169allowfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>ReviewMarker vendor mirror guard.</summary>
  [TestFixture]
  [Category('v169allowfix')]
  TDLTV169YadfMirrorTest = class
  public
    /// <summary>The two files are byte-identical (or YADF is absent: reason in the pass message).</summary>
    [Test] procedure ReviewMarkerMirrorIdentical;
    /// <summary>CONTROL: the comparison can fail - a copy with one byte changed is reported different.</summary>
    [Test] procedure ControlComparisonCanFail;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

const
  YADF_COPY = 'C:\Projects\YADF\vendor\drag-lint\DRagLint.Lint.ReviewMarker.pas';  // dl:ok hardcoded-absolute-path@8190 -- REVIEWED 2026-12-12 ALLOW-FIX: the sibling YADF checkout is the point of this guard; absent = reported pass

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLTV169YadfMirrorTest.ReviewMarkerMirrorIdentical;
begin
  if not TFile.Exists(YADF_COPY) then
  begin
    Assert.Pass('SKIPPED: YADF vendor copy not present at ' + YADF_COPY);
    Exit;
  end;
  Assert.IsTrue(SameBytes(TFile.ReadAllBytes(TDLPaths.Repo('src\lint\DRagLint.Lint.ReviewMarker.pas')),
    TFile.ReadAllBytes(YADF_COPY)),
    'YADF vendor copy differs from src\lint\DRagLint.Lint.ReviewMarker.pas: hand the synced file to YADF (docs\CROSS-TEAM-BUGS.md)');
end;

procedure TDLTV169YadfMirrorTest.ControlComparisonCanFail;
begin
  var A: TBytes:= TFile.ReadAllBytes(TDLPaths.Repo('src\lint\DRagLint.Lint.ReviewMarker.pas'));
  var B: TBytes:= Copy(A);
  B[Length(B) div 2]:= B[Length(B) div 2] xor 1;
  Assert.IsFalse(SameBytes(A, B), 'one changed byte must be reported as different');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV169YadfMirrorTest);

end.
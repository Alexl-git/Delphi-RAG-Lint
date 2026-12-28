unit DLT.Misc.MarkerMisplacedVsChanged;

/// <summary>`review-marker-stale` must not assert a cause it has not established: a marker on the span
/// tail of a wrapped statement is MISPLACED (names both lines and the remediation), a marker on the anchor
/// stays quiet, and a genuinely edited line still reports stale.</summary>
/// <remarks>Twin of tests\reviewmarker\run_marker_misplaced_vs_changed.ps1 (11 checks -> 11 tests, same
/// expectations; the three scenarios run once in SetupFixture). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_marker_misplaced_vs_changed.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscMarkerMisplacedTest = class
  strict private
    FWork: string;
    FBase: string;
    FTailLine: string;
    FStale1: string;
    FOut2: string;
    FStale3: string;
    function Lint(const pFile: string): string;
    function StaleMsg(const pOut: string): string;
    function FirstLineWith(const pOut, pNeedle: string): string;
  public
    /// <summary>Builds the three fixtures, runs allow and lint.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SETUP: concat-in-loop reports line 17.</summary>
    [Test] procedure SetupAnchorReported;
    /// <summary>CASE 1: the marker landed on the span tail.</summary>
    [Test] procedure MarkerLandedOnTail;
    /// <summary>CASE 1: a stale hint is produced.</summary>
    [Test] procedure StaleHintProduced;
    /// <summary>CASE 1: it does NOT assert the code changed.</summary>
    [Test] procedure DoesNotAssertChange;
    /// <summary>CASE 1: it names the marker line AND the anchor line.</summary>
    [Test] procedure NamesBothLines;
    /// <summary>CASE 1: it says the marker is on the wrong anchor.</summary>
    [Test] procedure SaysWrongAnchor;
    /// <summary>CASE 1: it names the remediation line.</summary>
    [Test] procedure NamesRemediation;
    /// <summary>CASE 2: the finding is suppressed.</summary>
    [Test] procedure AnchorMarkerSuppresses;
    /// <summary>CASE 2: no stale hint is raised.</summary>
    [Test] procedure AnchorMarkerNoStale;
    /// <summary>POSITIVE CONTROL: an edited line still reports stale.</summary>
    [Test] procedure EditedLineStillStale;
    /// <summary>POSITIVE CONTROL: that message is not the misplaced one.</summary>
    [Test] procedure EditedMessageNotMisplaced;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

const
  ANCHOR = 17;
  TAIL = 18;

function TDLMiscMarkerMisplacedTest.Lint(const pFile: string): string;
begin
  Result:= TDLEngine.Run(['lint', pFile, '--enable', 'concat-in-loop'], FWork).Both;
end;

function TDLMiscMarkerMisplacedTest.FirstLineWith(const pOut, pNeedle: string): string;
begin
  Result:= '';
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pNeedle) then
      Exit(L.Trim);
end;

function TDLMiscMarkerMisplacedTest.StaleMsg(const pOut: string): string;
begin
  var L: string:= FirstLineWith(pOut, 'review-marker-stale');
  var P: Integer:= L.IndexOf('review-marker-stale:');
  Result:= (if P < 0 then L else L.Substring(P + Length('review-marker-stale:')));
end;

procedure TDLMiscMarkerMisplacedTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('markermisplaced');
  var Src: string:= TMisc.Crlf(['unit Wrapped;', '', 'interface', '', 'implementation', '', 'uses', '  System.SysUtils;', '',
    'procedure Accumulate;', 'var', '  S: string;', '  I: Integer;', 'begin', '  S := '''';', '  for I := 0 to 1000 do',
    '    S := S +', '         IntToStr(I);', '  Writeln(S);', 'end;', '', 'end.']);
  var F: string:= TPath.Combine(FWork, 'Wrapped.pas');
  TMisc.Put(F, Src);
  FBase:= Lint(F);
  TDLEngine.Run(['allow', F, '--fix-line', IntToStr(TAIL), '--fix-rule', 'concat-in-loop', '--apply'], FWork);
  FTailLine:= TFile.ReadAllLines(F)[TAIL - 1];
  { allow records the hash of the statement now; a marker of an older version has the hash of its own line }
  TMisc.Put(F, Src.Replace('IntToStr(I);', 'IntToStr(I);  // dl:ok concat-in-loop@7742'));
  FStale1:= Lint(F);
  var F2: string:= TPath.Combine(FWork, 'Anchor.pas');
  TMisc.Put(F2, Src);
  TDLEngine.Run(['allow', F2, '--fix-line', IntToStr(ANCHOR), '--fix-rule', 'concat-in-loop', '--apply'], FWork);
  FOut2:= Lint(F2);
  var Edited: TArray<string>:= TFile.ReadAllLines(F2);
  for var I: Integer:= 0 to High(Edited) do
    Edited[I]:= TRegEx.Replace(Edited[I], '\bS\b', 'Acc');
  TMisc.Put(F2, TMisc.Crlf(Edited));
  FStale3:= Lint(F2);
end;

procedure TDLMiscMarkerMisplacedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscMarkerMisplacedTest.SetupAnchorReported;
begin
  Assert.IsTrue(TRegEx.IsMatch(FBase, Format(':%d:\d+\s+\[info\] concat-in-loop', [ANCHOR])), FBase);
end;

procedure TDLMiscMarkerMisplacedTest.MarkerLandedOnTail;
begin
  Assert.IsTrue(FTailLine.Contains('dl:ok concat-in-loop@'), FTailLine.Trim);
end;

procedure TDLMiscMarkerMisplacedTest.StaleHintProduced;
begin
  Assert.AreNotEqual('', FirstLineWith(FStale1, 'review-marker-stale'), 'a stale hint is produced: ' + FStale1);
end;

procedure TDLMiscMarkerMisplacedTest.DoesNotAssertChange;
begin
  Assert.IsFalse(StaleMsg(FStale1).Contains('the line changed since it was reviewed'), StaleMsg(FStale1).Trim);
end;

procedure TDLMiscMarkerMisplacedTest.NamesBothLines;
begin
  var Msg: string:= StaleMsg(FStale1);
  Assert.IsTrue(TRegEx.IsMatch(Msg, Format('\b%d\b', [TAIL])) and TRegEx.IsMatch(Msg, Format('\b%d\b', [ANCHOR])), Msg.Trim);
end;

procedure TDLMiscMarkerMisplacedTest.SaysWrongAnchor;
begin
  Assert.IsTrue(TRegEx.IsMatch(StaleMsg(FStale1), 'anchor|wrong line|misplaced'), StaleMsg(FStale1).Trim);
end;

procedure TDLMiscMarkerMisplacedTest.NamesRemediation;
begin
  Assert.IsTrue(TRegEx.IsMatch(StaleMsg(FStale1), Format('--fix-line\s+%d', [ANCHOR])), StaleMsg(FStale1).Trim);
end;

procedure TDLMiscMarkerMisplacedTest.AnchorMarkerSuppresses;
begin
  Assert.IsFalse(TRegEx.IsMatch(FOut2, '\[info\] concat-in-loop'), FOut2);
end;

procedure TDLMiscMarkerMisplacedTest.AnchorMarkerNoStale;
begin
  Assert.IsFalse(FOut2.Contains('review-marker-stale'), FOut2);
end;

procedure TDLMiscMarkerMisplacedTest.EditedLineStillStale;
begin
  Assert.AreNotEqual('', FirstLineWith(FStale3, 'review-marker-stale'), 'an edited line still reports stale: ' + FStale3);
end;

procedure TDLMiscMarkerMisplacedTest.EditedMessageNotMisplaced;
begin
  Assert.AreNotEqual('', FirstLineWith(FStale3, 'review-marker-stale'), 'positive control: a stale line exists');
  Assert.IsFalse(TRegEx.IsMatch(StaleMsg(FStale3), 'anchor|misplaced'), StaleMsg(FStale3).Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscMarkerMisplacedTest);

end.

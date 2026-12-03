unit DLT.Misc.ReviewMarkerProse;

/// <summary>Prose ABOUT a dl:ok marker is not a marker: no review-marker-unused inside a braced block or a
/// /// doc tag, a real marker still suppresses (the reporter-only gate), and a stranded own-line marker is
/// still reported.</summary>
/// <remarks>Twin of tests\reviewmarker\run_review_marker_prose.ps1 (5 checks -> 5 tests, same expectations;
/// lint-all runs on a scratch one-file index inside the test's own work folder). Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_review_marker_prose.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscReviewMarkerProseTest = class
  strict private
    FWork: string;
    FOut: string;
    FRowBlock: Integer;
    FRowDoc: Integer;
    FRowReal: Integer;
    FRowStranded: Integer;
    function RowOf(const pLines: TArray<string>; const pNeedle: string): Integer;
    function HasFinding(pRow: Integer; const pRule: string): Boolean;
  public
    /// <summary>Writes the fixture, indexes it and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1: no review-marker-unused inside the braced block.</summary>
    [Test] procedure NoUnusedInBracedBlock;
    /// <summary>2: no review-marker-unused in the /// doc tag.</summary>
    [Test] procedure NoUnusedInDocTag;
    /// <summary>3: the bare-except with a real marker is suppressed.</summary>
    [Test] procedure RealMarkerSuppresses;
    /// <summary>3b: the real marker row is reported unverifiable (proves the marker was read).</summary>
    [Test] procedure RealMarkerReadAsUnverifiable;
    /// <summary>4: a stranded own-line marker is still reported unused.</summary>
    [Test] procedure StrandedStillReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

function TDLMiscReviewMarkerProseTest.RowOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

function TDLMiscReviewMarkerProseTest.HasFinding(pRow: Integer; const pRule: string): Boolean;
begin
  Result:= TRegEx.IsMatch(FOut, Format('uProse\.pas:%d:\d+\s+\[\w+\]\s+%s\b', [pRow, TRegEx.Escape(pRule)]));
end;

procedure TDLMiscReviewMarkerProseTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('markerprose');
  var File_: string:= TPath.Combine(FWork, 'uProse.pas');
  TMisc.Put(File_, TMisc.Crlf(['unit uProse;', '', '{ Header block documenting the marker syntax. The line below LOOKS like code',
    '  plus a trailing marker, and is entirely commented out:', '', '    except // dl:ok bare-except@7f3a -- rethrown by the caller', '',
    '  It must not be reported as an unused marker. }', '', 'interface', '', '/// <summary>Formats one marker.</summary>',
    '/// <returns>e.g. `dl:ok bare-except@7f3a -- rethrown by the caller`.</returns>', 'function FormatIt: string;', '',
    'procedure RealMarked;', 'procedure Stranded;', '', 'implementation', '', 'function FormatIt: string;', 'begin',
    '  Result := ''x'';', 'end;', '', 'procedure RealMarked;', 'begin', '  try', '    Writeln(''a'');',
    '  except // dl:ok bare-except -- accepted here', '    Writeln(''b'');', '  end;', 'end;', '', 'procedure Stranded;',
    'begin', '  // dl:ok bare-except@dead', '  Writeln(''c'');', 'end;', '', 'end.']));
  var Lines: TArray<string>:= TFile.ReadAllLines(File_);
  FRowBlock:= RowOf(Lines, 'except // dl:ok bare-except@7f3a');
  FRowDoc:= RowOf(Lines, '/// <returns>e.g. `dl:ok');
  FRowReal:= RowOf(Lines, 'except // dl:ok bare-except -- accepted here');
  FRowStranded:= RowOf(Lines, '// dl:ok bare-except@dead');
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TDLEngine.Run(['index', FWork, '--db', Db], FWork);
  FOut:= TDLEngine.Run(['lint-all', '--db', Db], FWork).Both;
end;

procedure TDLMiscReviewMarkerProseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscReviewMarkerProseTest.NoUnusedInBracedBlock;
begin
  Assert.IsTrue(FRowBlock > 0, 'fixture anchor block found');
  Assert.IsFalse(HasFinding(FRowBlock, 'review-marker-unused'), 'row ' + IntToStr(FRowBlock));
end;

procedure TDLMiscReviewMarkerProseTest.NoUnusedInDocTag;
begin
  Assert.IsTrue(FRowDoc > 0, 'fixture anchor doc tag found');
  Assert.IsFalse(HasFinding(FRowDoc, 'review-marker-unused'), 'row ' + IntToStr(FRowDoc));
end;

procedure TDLMiscReviewMarkerProseTest.RealMarkerSuppresses;
begin
  Assert.IsTrue(FRowReal > 0, 'fixture anchor real found');
  Assert.IsFalse(HasFinding(FRowReal, 'bare-except'), 'bare-except on row ' + IntToStr(FRowReal) + ' is SUPPRESSED by its marker');
end;

procedure TDLMiscReviewMarkerProseTest.RealMarkerReadAsUnverifiable;
begin
  Assert.IsTrue(HasFinding(FRowReal, 'review-marker-stale'), 'row ' + IntToStr(FRowReal) + ' reported unverifiable (no @hash)');
end;

procedure TDLMiscReviewMarkerProseTest.StrandedStillReported;
begin
  Assert.IsTrue(FRowStranded > 0, 'fixture anchor stranded found');
  Assert.IsTrue(HasFinding(FRowStranded, 'review-marker-unused'), 'row ' + IntToStr(FRowStranded) + ': ' + FOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscReviewMarkerProseTest);

end.

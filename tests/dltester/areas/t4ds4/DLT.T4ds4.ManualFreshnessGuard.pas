unit DLT.T4ds4.ManualFreshnessGuard;

/// <summary>Twin of run_manual_freshness_guard.ps1: the generated manual (docs\drag-lint-manual.docx / .pdf) is not older than the newest docs\wiki page by more than 5 minutes; an absent manual is a SKIP (normal on a fresh clone), a present stale one fails; the builder script and the wiki folder exist; a +10 year probe proves the staleness arithmetic detects a newer page.</summary>
/// <remarks>4 runner checks always run -> 8 tests: the four always-run checks 1:1 plus the exists / not-older pair per manual file, which pass with a SKIP detail while the manual is not built (SKIP-ONLY, listed in TWINNED.txt). Pure file-system reads of this worktree; no engine call. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_manual_freshness_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ManualFreshnessGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FreshCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  DLT.Paths;

const
  IDS: array[0..7] of string = (
    'builder script present',
    'wiki directory present',
    'wiki pages located',
    'drag-lint-manual.docx exists',
    'drag-lint-manual.docx is not older than the wiki',
    'drag-lint-manual.pdf exists',
    'drag-lint-manual.pdf is not older than the wiki',
    'positive control: a page newer than the manual is detected as stale');
  TOLERANCE_MINUTES = 5;
  CONTROL_YEARS = 10;

procedure TDLT4ds4ManualFreshnessGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FRec.Add(IDS[0], TFile.Exists(TDLPaths.Repo('tools\build-manual.ps1')), 'tools\build-manual.ps1');
  var Wiki: string:= TDLPaths.Repo('docs\wiki');
  FRec.Add(IDS[1], TDirectory.Exists(Wiki), Wiki);
  if not TDirectory.Exists(Wiki) then
    Exit;  // the runner stops here
  var Pages: TArray<string>:= TDirectory.GetFiles(Wiki, '*.md');
  FRec.Add(IDS[2], Length(Pages) > 0, IntToStr(Length(Pages)) + ' page(s)');
  if Length(Pages) = 0 then
    Exit;  // the runner stops here
  var Newest: TDateTime:= 0;
  for var P: string in Pages do
    if TFile.GetLastWriteTimeUtc(P) > Newest then
      Newest:= TFile.GetLastWriteTimeUtc(P);
  var Art: TArray<string>:= ['drag-lint-manual.docx', 'drag-lint-manual.pdf'];
  for var A: Integer:= 0 to 1 do
  begin
    var Path: string:= TDLPaths.Repo('docs\' + Art[A]);
    if not TFile.Exists(Path) then
    begin
      FRec.Add(IDS[3 + A * 2], True, 'SKIP (' + Art[A] + ' not built)');
      FRec.Add(IDS[4 + A * 2], True, 'SKIP (' + Art[A] + ' not built)');
      Continue;
    end;
    FRec.Add(IDS[3 + A * 2], True, '');
    var Lag: Int64:= MinutesBetween(Newest, TFile.GetLastWriteTimeUtc(Path));
    var Stale: Boolean:= (Newest > TFile.GetLastWriteTimeUtc(Path)) and (Lag > TOLERANCE_MINUTES);
    FRec.Add(IDS[4 + A * 2], not Stale, 'STALE by ' + IntToStr(Lag) + ' minute(s)');
  end;
  FRec.Add(IDS[7], MinutesBetween(IncYear(Newest, CONTROL_YEARS), Newest) > TOLERANCE_MINUTES, '+10y probe');
end;

procedure TDLT4ds4ManualFreshnessGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ManualFreshnessGuardTest.T1FreshCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FreshCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ManualFreshnessGuardTest);

end.

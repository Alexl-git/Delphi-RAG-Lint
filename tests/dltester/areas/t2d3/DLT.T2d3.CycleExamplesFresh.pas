unit DLT.T2d3.CycleExamplesFresh;

/// <summary>The checked-in circular-uses-demo examples (REPORT.md and README.md) equal what `cycles` emits today:
/// every `dl:verbatim-cycles` block is byte-for-byte the engine output (scratch root stripped from paths), every
/// `dl:excerpt-cycles` line is a verbatim engine output line, and a doc with no marker fails.</summary>
/// <remarks>Twin of tests\autotest\run_cycle_examples_fresh.ps1 (compare mode only; `-Update` rewrites docs and is
/// not twinned). NOT twinned: the three circular-demo docs (CYCLE-REPORT.md, the wiki page, the root README) -- their
/// blocks were generated with a copy of the platform library DB, which a hermetic run does not have. Runs use
/// `--library-db none`. Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Outcome of checking one example doc; each field lists the failing markers (empty = none).</summary>
  TDocResult = record
    Exists: Boolean;
    IndexExit: Integer;
    Markers: Integer;
    FailRan: string;
    FailFence: string;
    FailMatch: string;
    FailQuoted: string;
    FailExcerpt: string;
    Problem: string;
  end;

  /// <summary>run_cycle_examples_fresh.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d3')]
  TDLT2d3CycleExamplesFreshTest = class
  strict private
    FWork: string;
    FReport, FReadme: TDocResult;
    function CheckDoc(const pDocRel: string): TDocResult;
  public
    /// <summary>Stages the project once per doc and checks every marker.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>REPORT.md exists and the project indexed the documented way.</summary>
    [Test] procedure Report_ExistsAndIndexed;
    /// <summary>REPORT.md carries at least one marker (positive control).</summary>
    [Test] procedure Report_HasMarkers;
    /// <summary>REPORT.md: every cycles run printed something with exit 0.</summary>
    [Test] procedure Report_RunsPrint;
    /// <summary>REPORT.md: the outer fence is longer than any fence inside the output.</summary>
    [Test] procedure Report_FenceLonger;
    /// <summary>REPORT.md: every verbatim block matches the engine.</summary>
    [Test] procedure Report_BlocksMatch;
    /// <summary>README.md exists and the project indexed the documented way.</summary>
    [Test] procedure Readme_ExistsAndIndexed;
    /// <summary>README.md carries at least one marker (positive control).</summary>
    [Test] procedure Readme_HasMarkers;
    /// <summary>README.md: every cycles run printed something with exit 0.</summary>
    [Test] procedure Readme_RunsPrint;
    /// <summary>README.md: the outer fence is longer than any fence inside the output.</summary>
    [Test] procedure Readme_FenceLonger;
    /// <summary>README.md: every verbatim block matches the engine.</summary>
    [Test] procedure Readme_BlocksMatch;
    /// <summary>README.md: each excerpt quotes at least one line.</summary>
    [Test] procedure Readme_ExcerptQuotes;
    /// <summary>README.md: every excerpt line is verbatim engine output.</summary>
    [Test] procedure Readme_ExcerptVerbatim;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T2d1.Common;

function TDLT2d3CycleExamplesFreshTest.CheckDoc(const pDocRel: string): TDocResult;  // dl:ok cyclomatic-complexity@60c1 -- REVIEWED 2026-12-04 DLINT: measured 31 (max 30): one flat run of independent checks over a document; each branch is a separate recorded check, a split would only rename them
begin
  Result:= Default(TDocResult);
  var DocPath: string:= TDLPaths.Repo(pDocRel);
  Result.Exists:= TFile.Exists(DocPath);
  if not Result.Exists then
    Exit;
  var RunDir: string:= TPath.Combine(FWork, 'docs\examples');
  var Dst: string:= TPath.Combine(RunDir, 'circular-uses-demo');
  TDirectory.CreateDirectory(Dst);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('docs\examples\circular-uses-demo')) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') or (Ext = '.inc') or (Ext = '.dfm') then
      TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
  end;
  var Db: string:= 'demo.sqlite';
  Result.IndexExit:= TDA.Run(['index', 'circular-uses-demo', '--db', Db], RunDir).ExitCode;
  var Text: string:= TFile.ReadAllText(DocPath);
  var Lines: TArray<string>:= Text.Replace(#13#10, #10).Split([#10]);
  var I: Integer:= 0;
  while I < Length(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^<!--\s*dl:(verbatim|excerpt)-cycles\s+(.*?)\s*-->\s*$');
    if not M.Success then
    begin
      Inc(I);
      Continue;
    end;
    var Kind: string:= M.Groups[1].Value;
    var ArgText: string:= M.Groups[2].Value;
    Inc(Result.Markers);
    var Open: Integer:= I + 1;
    var FM: TMatch:= TRegEx.Match(if Open < Length(Lines) then Lines[Open] else '', '^(`{3,})');
    if not FM.Success then
    begin
      Result.Problem:= Result.Problem + 'marker ' + ArgText + ' not followed by a fence; ';
      Inc(I);
      Continue;
    end;
    var Fence: string:= FM.Groups[1].Value;
    var Close: Integer:= Open + 1;
    while (Close < Length(Lines)) and (Lines[Close] <> Fence) do
      Inc(Close);
    if Close >= Length(Lines) then
    begin
      Result.Problem:= Result.Problem + 'fence for ' + ArgText + ' not closed; ';
      Inc(I);
      Continue;
    end;
    I:= Close + 1;
    var Args: TArray<string>:= ['cycles', '--db', Db];
    for var A: string in ArgText.Trim.Split([' '], TStringSplitOptions.ExcludeEmpty) do
      Args:= Args + [A];
    Args:= Args + ['--library-db', 'none'];
    var R: TDLRunResult:= TDA.Run(Args, RunDir);
    var Fresh: TList<string>:= TList<string>.Create;
    try
      for var L: string in R.OutLines do
        Fresh.Add(L.Replace(RunDir + '\', '').Replace(FWork + '\', '').TrimRight);
      while (Fresh.Count > 0) and (Fresh[Fresh.Count - 1] = '') do
        Fresh.Delete(Fresh.Count - 1);
      if Kind = 'excerpt' then
      begin
        var Quoted: Integer:= 0;
        var Missing: string:= '';
        for var K: Integer:= Open + 1 to Close - 1 do
        begin
          var Ln: string:= Lines[K].TrimRight;
          if (Ln = '') or (Ln = '...') then
            Continue;
          Inc(Quoted);
          if (Missing = '') and not Fresh.Contains(Ln) then
            Missing:= Ln;
        end;
        if Quoted = 0 then
          Result.FailQuoted:= Result.FailQuoted + ArgText + '; ';
        if Missing <> '' then
          Result.FailExcerpt:= Result.FailExcerpt + 'cycles ' + ArgText + ': first line not in engine output: ' + Missing + '; ';
      end
      else
      begin
        if (R.ExitCode <> 0) or (Fresh.Count = 0) then
          Result.FailRan:= Result.FailRan + ArgText + ' (exit=' + R.ExitCode.ToString + ' lines=' + Fresh.Count.ToString + '); ';
        for var L: string in Fresh do
          if L.StartsWith(Fence) then
          begin
            Result.FailFence:= Result.FailFence + ArgText + '; ';
            Break;
          end;
        var N: Integer:= Close - Open - 1;
        for var K: Integer:= 0 to Max(N, Fresh.Count) - 1 do
        begin
          var A: string:= if K < N then Lines[Open + 1 + K].TrimRight else '<missing>';
          var B: string:= if K < Fresh.Count then Fresh[K] else '<missing>';
          if A <> B then
          begin
            Result.FailMatch:= Result.FailMatch + 'cycles ' + ArgText + ' differs at block line ' + (K + 1).ToString + ': doc=''' + A +
              ''' engine=''' + B + '''; ';
            Break;
          end;
        end;
      end;
    finally
      Fresh.Free;
    end;
  end;
end;

procedure TDLT2d3CycleExamplesFreshTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2d3-cycexamples');
  FReport:= CheckDoc('docs\examples\circular-uses-demo\REPORT.md');
  FReadme:= CheckDoc('docs\examples\circular-uses-demo\README.md');
end;

procedure TDLT2d3CycleExamplesFreshTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CycleExamplesFreshTest.Report_ExistsAndIndexed;
begin
  Assert.IsTrue(FReport.Exists, 'REPORT.md is missing');
  Assert.AreEqual(0, FReport.IndexExit, 'index exit');
end;

procedure TDLT2d3CycleExamplesFreshTest.Report_HasMarkers;
begin
  Assert.IsTrue(FReport.Markers > 0, 'markers=' + FReport.Markers.ToString + ' ' + FReport.Problem);
end;

procedure TDLT2d3CycleExamplesFreshTest.Report_RunsPrint;
begin
  Assert.AreEqual('', FReport.FailRan, 'runs that printed nothing / failed');
end;

procedure TDLT2d3CycleExamplesFreshTest.Report_FenceLonger;
begin
  Assert.AreEqual('', FReport.FailFence, 'blocks whose output holds a line starting with the outer fence');
end;

procedure TDLT2d3CycleExamplesFreshTest.Report_BlocksMatch;
begin
  Assert.AreEqual('', FReport.FailMatch + FReport.Problem, 'verbatim blocks that differ from the engine');
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_ExistsAndIndexed;
begin
  Assert.IsTrue(FReadme.Exists, 'README.md is missing');
  Assert.AreEqual(0, FReadme.IndexExit, 'index exit');
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_HasMarkers;
begin
  Assert.IsTrue(FReadme.Markers > 0, 'markers=' + FReadme.Markers.ToString + ' ' + FReadme.Problem);
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_RunsPrint;
begin
  Assert.AreEqual('', FReadme.FailRan, 'runs that printed nothing / failed');
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_FenceLonger;
begin
  Assert.AreEqual('', FReadme.FailFence, 'blocks whose output holds a line starting with the outer fence');
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_BlocksMatch;
begin
  Assert.AreEqual('', FReadme.FailMatch + FReadme.Problem, 'verbatim blocks that differ from the engine');
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_ExcerptQuotes;
begin
  Assert.AreEqual('', FReadme.FailQuoted, 'excerpts that quote no line');
end;

procedure TDLT2d3CycleExamplesFreshTest.Readme_ExcerptVerbatim;
begin
  Assert.AreEqual('', FReadme.FailExcerpt, 'excerpt lines missing from the engine output');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2d3CycleExamplesFreshTest);

end.

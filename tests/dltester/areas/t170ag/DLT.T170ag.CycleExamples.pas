unit DLT.T170ag.CycleExamples;

/// <summary>Twin of the retired tests/autotest/run_cycle_examples_fresh.ps1 (compare mode): every checked-in circular-dependency example doc equals what `cycles` emits today -- each `dl:verbatim-cycles` block is byte for byte the engine output (scratch root stripped from paths), each `dl:excerpt-cycles` line is a verbatim engine output line, a doc without a marker fails.</summary>
/// <remarks>39 checks -> 39 tests, check for check: the runner's Check lines, ids = the label text before its detail (the runner's own wording). The five examples (circular-demo CYCLE-REPORT.md, the wiki page, the root README, circular-uses-demo REPORT.md and README.md) run once in [SetupFixture] into a TC4Rec. The platform library DB is passed read only (the runner copied it; the copy is not needed: `cycles` opens it read only) -- the DB the env var DLTESTER_AG_LIBRARY_DB names, else the platform library; without it the three circular-demo examples are SKIPPED as in the runner (their ids then pass with the SKIP text). `-Update` (rewrites the docs) is not twinned. Category t170ag. Not thread-safe; one scratch folder per fixture.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycle_examples_fresh.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ag')]
  TDLT170agCycleExamplesFreshTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    FSkipDemo: string;
  public
    /// <summary>Runs every example once and records each Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT170agCycleExamplesFreshCheck(const pId: string);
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
  DLT.T170ag.Common,
  DLT.T2d1.Common;

type
  /// <summary>One example: project, doc, run directory, index arguments, db path (as in the runner).</summary>
  TExample = record
    Name, Project, Doc, RunFrom, Db: string;
    Index: TArray<string>;
    Demo: Boolean;
  end;

const
  PLAN_ARGS = '--edges --causes --plan --format text';
  DEMO_INDEX_DB = 'circular-demo\_D-RAG\CircularDemo.sqlite';
  USES_INDEX_DB = 'demo.sqlite';
  SKIP_NOLIB = 'SKIP: no platform library DB (circular-demo examples skipped as in the runner)';

function Examples: TArray<TExample>;
  function Demo(const pName, pDoc: string): TExample;
  begin
    Result.Name:= pName;
    Result.Project:= 'circular-demo';
    Result.Doc:= pDoc;
    Result.RunFrom:= '';
    Result.Db:= DEMO_INDEX_DB;
    Result.Index:= ['index', '--project', 'circular-demo\CircularDemo.dproj', '--db', DEMO_INDEX_DB];
    Result.Demo:= True;
  end;
  function UsesDemo(const pName, pDoc: string): TExample;
  begin
    Result.Name:= pName;
    Result.Project:= 'docs\examples\circular-uses-demo';
    Result.Doc:= pDoc;
    Result.RunFrom:= 'docs\examples';
    Result.Db:= USES_INDEX_DB;
    Result.Index:= ['index', 'circular-uses-demo', '--db', USES_INDEX_DB];
    Result.Demo:= False;
  end;
begin
  Result:= [
    Demo('circular-demo', 'circular-demo\CYCLE-REPORT.md'),
    Demo('wiki-circular-demo', 'docs\wiki\Circular-Dependency-Report.md'),
    Demo('readme-circular-demo', 'README.md'),
    UsesDemo('circular-uses-demo', 'docs\examples\circular-uses-demo\REPORT.md'),
    UsesDemo('circular-uses-demo-readme', 'docs\examples\circular-uses-demo\README.md')];
end;

{ The --library-db of the cycles runs: DLTESTER_AG_LIBRARY_DB (a COPY, for lanes that must not open the real one) or the platform library. }
function LibDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_AG_LIBRARY_DB');
  if Result = '' then
    Result:= AG_LIBRARY_WIN64;
end;

{ Ids of one verbatim marker: ran, fence, block. }
function VerbatimIds(const pName, pArgs: string; pFence: Integer): TArray<string>;
begin
  Result:= [pName + ': cycles ' + pArgs + ' ran and printed something',
    pName + ': the ' + pFence.ToString + '-backtick outer fence is longer than any fence inside the output',
    pName + ': the block for ''cycles ' + pArgs + ''' matches the engine'];
end;

{ Ids of one excerpt marker: quotes, verbatim. }
function ExcerptIds(const pName, pArgs: string): TArray<string>;
begin
  Result:= [pName + ': excerpt of ''cycles ' + pArgs + ''' quotes at least one line',
    pName + ': every excerpt line of ''cycles ' + pArgs + ''' is verbatim engine output'];
end;

{ The ids of the five docs in the runner's order. }
function AllIds: TArray<string>;
  function Frame(const pName: string; const pMarkers: TArray<string>): TArray<string>;
  begin
    Result:= [pName + ': doc exists', pName + ': indexed the documented way'] + pMarkers +
      [pName + ': the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)'];
  end;
begin
  Result:=
    Frame('circular-demo', VerbatimIds('circular-demo', PLAN_ARGS, 4)) +
    Frame('wiki-circular-demo', ExcerptIds('wiki-circular-demo', PLAN_ARGS)) +
    Frame('readme-circular-demo', ExcerptIds('readme-circular-demo', PLAN_ARGS)) +
    Frame('circular-uses-demo', VerbatimIds('circular-uses-demo', '--edges', 3) + VerbatimIds('circular-uses-demo', '--causes', 3) +
      VerbatimIds('circular-uses-demo', '--plan', 4)) +
    Frame('circular-uses-demo-readme', VerbatimIds('circular-uses-demo-readme', '--edges', 3) +
      VerbatimIds('circular-uses-demo-readme', '--causes', 3) + ExcerptIds('circular-uses-demo-readme', '--plan'));
end;

{ Copies the sources of the example project into the scratch root at the same relative path. }
procedure StageProject(const pWork, pProject: string);
begin
  var Dst: string:= TPath.Combine(pWork, pProject);
  TDirectory.CreateDirectory(Dst);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pProject)) do
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') or (Ext = '.inc') or (Ext = '.dfm') then
      TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
  end;
end;

{ Runs `cycles` for one marker and returns the output lines relative to the run dir / scratch root. }
function FreshLines(const pEx: TExample; const pArgText, pRunDir, pWork: string; out pExit: Integer): TArray<string>;
begin
  var Args: TArray<string>:= ['cycles', '--db', pEx.Db];
  for var A: string in pArgText.Trim.Split([' '], TStringSplitOptions.ExcludeEmpty) do
    Args:= Args + [A];
  if TFile.Exists(LibDb) then
    Args:= Args + ['--library-db', LibDb];
  var R: TDLRunResult:= TDA.Run(Args, pRunDir);
  pExit:= R.ExitCode;
  Result:= nil;
  for var L: string in R.OutLines do
    Result:= Result + [L.Replace(pRunDir + '\', '').Replace(pWork + '\', '').TrimRight];
end;

{ One verbatim block: the three checks. }
procedure CheckVerbatim(pRec: TC4Rec; const pEx: TExample; const pArgText, pFence, pRunDir, pWork: string; const pLines: TArray<string>;  // dl:ok too-many-parameters@2223 -- REVIEWED 2026-12-22 INT23E: test check helper fed from one marker parse; a record would only rename the arguments
  pOpen, pClose: Integer);
begin
  var Exit0: Integer;
  var Fresh: TArray<string>:= FreshLines(pEx, pArgText, pRunDir, pWork, Exit0);
  var Cnt: Integer:= Length(Fresh);
  while (Cnt > 0) and (Fresh[Cnt - 1] = '') do
    Dec(Cnt);
  SetLength(Fresh, Cnt);
  var Ids: TArray<string>:= VerbatimIds(pEx.Name, pArgText, Length(pFence));
  pRec.Add(Ids[0], (Exit0 = 0) and (Cnt > 0), 'exit=' + Exit0.ToString + ' lines=' + Cnt.ToString);
  var Inner: Integer:= 0;
  for var L: string in Fresh do
    if L.StartsWith(pFence) then
      Inc(Inner);
  pRec.Add(Ids[1], Inner = 0, 'inner lines starting with the outer fence: ' + Inner.ToString);
  var N: Integer:= pClose - pOpen - 1;
  var Detail: string:= Cnt.ToString + ' line(s)';
  var Same: Boolean:= True;
  for var K: Integer:= 0 to Max(N, Cnt) - 1 do
  begin
    var A: string:= if K < N then pLines[pOpen + 1 + K].TrimRight else '<missing>';
    var B: string:= if K < Cnt then Fresh[K] else '<missing>';
    if A <> B then
    begin
      Same:= False;
      Detail:= 'first difference at block line ' + (K + 1).ToString + ': doc=''' + A + ''' engine=''' + B + '''';
      Break;
    end;
  end;
  pRec.Add(Ids[2], Same, Detail);
end;

{ One excerpt block: the two checks. }
procedure CheckExcerpt(pRec: TC4Rec; const pEx: TExample; const pArgText, pRunDir, pWork: string; const pLines: TArray<string>;  // dl:ok too-many-parameters@6aff -- REVIEWED 2026-12-22 INT23E: test check helper fed from one marker parse; a record would only rename the arguments
  pOpen, pClose: Integer);
begin
  var Exit0: Integer;
  var Fresh: TArray<string>:= FreshLines(pEx, pArgText, pRunDir, pWork, Exit0);
  var Quoted: Integer:= 0;
  var Missing: Integer:= 0;
  var First: string:= '';
  for var K: Integer:= pOpen + 1 to pClose - 1 do
  begin
    var Ln: string:= pLines[K].TrimRight;
    if (Ln = '') or (Ln = '...') then
      Continue;
    Inc(Quoted);
    if not TArray.Contains<string>(Fresh, Ln) then
    begin
      Inc(Missing);
      if First = '' then
        First:= Ln;
    end;
  end;
  var Ids: TArray<string>:= ExcerptIds(pEx.Name, pArgText);
  pRec.Add(Ids[0], Quoted > 0, 'quoted=' + Quoted.ToString);
  pRec.Add(Ids[1], Missing = 0, Missing.ToString + ' line(s) not in the engine output, first: ''' + First + ''' -- re-pick the excerpt lines from fresh output');
end;

{ One example: staging, index, every marker, the positive control. }
procedure RunExample(pRec: TC4Rec; const pEx: TExample; const pWork: string);
begin
  var DocPath: string:= TDLPaths.Repo(pEx.Doc);
  pRec.Add(pEx.Name + ': doc exists', TFile.Exists(DocPath), DocPath);
  if not TFile.Exists(DocPath) then
    Exit;
  StageProject(pWork, pEx.Project);
  var RunDir: string:= if pEx.RunFrom <> '' then TPath.Combine(pWork, pEx.RunFrom) else pWork;
  TDirectory.CreateDirectory(TPath.GetDirectoryName(TPath.Combine(RunDir, pEx.Db)));
  var IdxExit: Integer:= TDA.Run(pEx.Index, RunDir).ExitCode;
  pRec.Add(pEx.Name + ': indexed the documented way', IdxExit = 0, 'exit=' + IdxExit.ToString);
  var Lines: TArray<string>:= TFile.ReadAllText(DocPath).Replace(#13#10, #10).Split([#10]);
  var Markers: Integer:= 0;
  var I: Integer:= 0;
  var ReMarker: TRegEx:= TRegEx.Create('^<!--\s*dl:(verbatim|excerpt)-cycles\s+(.*?)\s*-->\s*$');
  var ReFence: TRegEx:= TRegEx.Create('^(`{3,})');
  while I < Length(Lines) do
  begin
    var M: TMatch:= ReMarker.Match(Lines[I]);
    if not M.Success then
    begin
      Inc(I);
      Continue;
    end;
    Inc(Markers);
    var Open: Integer:= I + 1;
    var FM: TMatch:= ReFence.Match(if Open < Length(Lines) then Lines[Open] else '');
    if not FM.Success then
    begin
      pRec.Add(pEx.Name + ': marker ''' + M.Groups[2].Value + ''' is followed by a fence', False, 'line ' + (Open + 1).ToString);
      Inc(I);
      Continue;
    end;
    var Fence: string:= FM.Groups[1].Value;
    var Close: Integer:= Open + 1;
    while (Close < Length(Lines)) and (Lines[Close] <> Fence) do
      Inc(Close);
    if M.Groups[1].Value = 'excerpt' then
      CheckExcerpt(pRec, pEx, M.Groups[2].Value, RunDir, pWork, Lines, Open, Close)
    else if Close >= Length(Lines) then
      pRec.Add(pEx.Name + ': fence for ''' + M.Groups[2].Value + ''' is closed by the same ' + Length(Fence).ToString + '-backtick line', False)
    else
      CheckVerbatim(pRec, pEx, M.Groups[2].Value, Fence, RunDir, pWork, Lines, Open, Close);
    I:= Close + 1;
  end;
  pRec.Add(pEx.Name + ': the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)', Markers > 0, 'markers=' + Markers.ToString);
end;

{ TDLT170agCycleExamplesFreshTest }

procedure TDLT170agCycleExamplesFreshTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FWork:= TDLWorkDir.New('t170ag-cycexamples');
  FSkipDemo:= '';
  if not TFile.Exists(LibDb) then
    FSkipDemo:= SKIP_NOLIB;
  for var Ex: TExample in Examples do
    if not (Ex.Demo and (FSkipDemo <> '')) then
      RunExample(FRec, Ex, FWork);
end;

procedure TDLT170agCycleExamplesFreshTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT170agCycleExamplesFreshTest.TT170agCycleExamplesFreshCheck(const pId: string);
begin
  if (FSkipDemo <> '') and (pId.StartsWith('circular-demo: ') or pId.StartsWith('wiki-circular-demo: ') or
    pId.StartsWith('readme-circular-demo: ')) then
    Assert.Pass(FSkipDemo);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT170agCycleExamplesFreshCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT170agCycleExamplesFreshTest);

end.

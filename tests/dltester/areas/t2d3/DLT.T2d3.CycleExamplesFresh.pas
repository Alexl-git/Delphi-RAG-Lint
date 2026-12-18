unit DLT.T2d3.CycleExamplesFresh;

/// <summary>The checked-in circular-dependency examples (circular-demo\CYCLE-REPORT.md, the wiki page, the root README.md, and the
/// two docs of docs\examples\circular-uses-demo) equal what `cycles` emits today: every `dl:verbatim-cycles` block is byte-for-byte
/// the engine output (scratch root stripped from paths), every `dl:excerpt-cycles` line is a verbatim engine output line, and a doc
/// with no marker fails.</summary>
/// <remarks>Twin of tests\autotest\run_cycle_examples_fresh.ps1, all 39 checks (compare mode only; `-Update` rewrites docs and is
/// not twinned). Every `cycles` run gets --library-db on a scratch COPY of the platform library DB (R2 reads class ancestry from
/// it), as the runner does; without the library the three circular-demo examples are skipped as in the runner (their ids record a
/// SKIP pass). One test per check id. A structural problem the runner reports under a check name outside the 39 (a marker with no
/// fence, an unclosed fence) is kept in FExtra and fails the first test. Category t2d3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cycle_examples_fresh.ps1 twin.</summary>
  [TestFixture]
  [Category('t2d3')]
  TDLT2d3CycleExamplesFreshTest = class
  strict private
    FRec: TC4Rec;
    FWork: string;
    FLib: string;
    FExtra: string;
    procedure CheckExample(const pName, pProject, pDoc, pRunFrom: string; const pIndexArgs: TArray<string>; const pDb: string);
  public
    /// <summary>Stages every example once and records every check of the runner.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CycleExamplesFreshCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine,
  DLT.T2d1.Common;

const
  LIB_SRC = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@8d70 -- REVIEWED 2026-12-18 TESTCONVAF: the runner's -LibraryDb default
  CD_DB = 'circular-demo\_D-RAG\CircularDemo.sqlite';
  EX_IDS_0: array[0..5] of string = (
    'circular-demo: doc exists',
    'circular-demo: indexed the documented way',
    'circular-demo: cycles --edges --causes --plan --format text ran and printed something',
    'circular-demo: the 4-backtick outer fence is longer than any fence inside the output',
    'circular-demo: the block for ''cycles --edges --causes --plan --format text'' matches the engine',
    'circular-demo: the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)');
  EX_IDS_1: array[0..4] of string = (
    'wiki-circular-demo: doc exists',
    'wiki-circular-demo: indexed the documented way',
    'wiki-circular-demo: excerpt of ''cycles --edges --causes --plan --format text'' quotes at least one line',
    'wiki-circular-demo: every excerpt line of ''cycles --edges --causes --plan --format text'' is verbatim engine output',
    'wiki-circular-demo: the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)');
  EX_IDS_2: array[0..4] of string = (
    'readme-circular-demo: doc exists',
    'readme-circular-demo: indexed the documented way',
    'readme-circular-demo: excerpt of ''cycles --edges --causes --plan --format text'' quotes at least one line',
    'readme-circular-demo: every excerpt line of ''cycles --edges --causes --plan --format text'' is verbatim engine output',
    'readme-circular-demo: the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)');
  EX_IDS_3: array[0..11] of string = (
    'circular-uses-demo: doc exists',
    'circular-uses-demo: indexed the documented way',
    'circular-uses-demo: cycles --edges ran and printed something',
    'circular-uses-demo: the 3-backtick outer fence is longer than any fence inside the output',
    'circular-uses-demo: the block for ''cycles --edges'' matches the engine',
    'circular-uses-demo: cycles --causes ran and printed something',
    'circular-uses-demo: the 3-backtick outer fence is longer than any fence inside the output',
    'circular-uses-demo: the block for ''cycles --causes'' matches the engine',
    'circular-uses-demo: cycles --plan ran and printed something',
    'circular-uses-demo: the 4-backtick outer fence is longer than any fence inside the output',
    'circular-uses-demo: the block for ''cycles --plan'' matches the engine',
    'circular-uses-demo: the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)');
  EX_IDS_4: array[0..10] of string = (
    'circular-uses-demo-readme: doc exists',
    'circular-uses-demo-readme: indexed the documented way',
    'circular-uses-demo-readme: cycles --edges ran and printed something',
    'circular-uses-demo-readme: the 3-backtick outer fence is longer than any fence inside the output',
    'circular-uses-demo-readme: the block for ''cycles --edges'' matches the engine',
    'circular-uses-demo-readme: cycles --causes ran and printed something',
    'circular-uses-demo-readme: the 3-backtick outer fence is longer than any fence inside the output',
    'circular-uses-demo-readme: the block for ''cycles --causes'' matches the engine',
    'circular-uses-demo-readme: excerpt of ''cycles --plan'' quotes at least one line',
    'circular-uses-demo-readme: every excerpt line of ''cycles --plan'' is verbatim engine output',
    'circular-uses-demo-readme: the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)');

procedure AddAll(var pTo: TArray<string>; const pFrom: array of string);
begin
  for var S: string in pFrom do
    pTo:= pTo + [S];
end;

function AllIds: TArray<string>;
begin
  Result:= [];
  AddAll(Result, EX_IDS_0);
  AddAll(Result, EX_IDS_1);
  AddAll(Result, EX_IDS_2);
  AddAll(Result, EX_IDS_3);
  AddAll(Result, EX_IDS_4);
end;

function CdIndex: TArray<string>;
begin
  Result:= ['index', '--project', 'circular-demo\CircularDemo.dproj', '--db', CD_DB];
end;
procedure TDLT2d3CycleExamplesFreshTest.CheckExample(const pName, pProject, pDoc, pRunFrom: string;  // dl:ok cyclomatic-complexity@d128 -- REVIEWED 2026-12-18 TESTCONVAF: one flat run of independent checks over a document, the shape of the runner's loop body
  const pIndexArgs: TArray<string>; const pDb: string);
begin
  var DocPath: string:= TDLPaths.Repo(pDoc);
  FRec.Add(pName + ': doc exists', TFile.Exists(DocPath), DocPath);
  if not TFile.Exists(DocPath) then
    Exit;
  var Dst: string:= TPath.Combine(FWork, pProject);
  TDirectory.CreateDirectory(Dst);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pProject)) do  // dl:ok taint-path-traversal@9a63 -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
  begin
    var Ext: string:= LowerCase(TPath.GetExtension(F));
    if (Ext = '.pas') or (Ext = '.dpr') or (Ext = '.dproj') or (Ext = '.inc') or (Ext = '.dfm') then
      TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
  end;
  var RunDir: string:= (if pRunFrom <> '' then TPath.Combine(FWork, pRunFrom) else FWork);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(TPath.Combine(RunDir, pDb)));
  var Ix: Integer:= TDA.Run(pIndexArgs, RunDir).ExitCode;
  FRec.Add(pName + ': indexed the documented way', Ix = 0, 'exit=' + Ix.ToString);

  var Lines: TArray<string>:= TFile.ReadAllText(DocPath, TEncoding.UTF8).Replace(#13#10, #10).Split([#10]);  // dl:ok taint-path-traversal@fe3a -- REVIEWED 2026-12-18 TESTCONVAF: test-only read of a repo fixture; the path is TDLPaths.Repo (the DLTESTER_REPO checkout root), the shape of every twin of this area
  var Markers: Integer:= 0;
  var I: Integer:= 0;
  while I < Length(Lines) do
  begin
    var M: TMatch:= TRegEx.Match(Lines[I], '^<!--\s*dl:(verbatim|excerpt)-cycles\s+(.*?)\s*-->\s*$');
    if not M.Success then
    begin
      Inc(I);
      Continue;
    end;
    var Excerpt: Boolean:= M.Groups[1].Value = 'excerpt';
    var ArgText: string:= M.Groups[2].Value;
    Inc(Markers);
    var Open: Integer:= I + 1;
    var FM: TMatch:= TRegEx.Match(if Open < Length(Lines) then Lines[Open] else '', '^(`{3,})');
    if not FM.Success then
    begin
      FExtra:= FExtra + pName + ': marker ''' + ArgText + ''' is not followed by a fence (line ' + (Open + 1).ToString + '); ';
      Inc(I);
      Continue;
    end;
    var Fence: string:= FM.Groups[1].Value;
    var Close: Integer:= Open + 1;
    while (Close < Length(Lines)) and (Lines[Close] <> Fence) do
      Inc(Close);
    if (not Excerpt) and (Close >= Length(Lines)) then
    begin
      FExtra:= FExtra + pName + ': fence for ''' + ArgText + ''' is not closed; ';
      Inc(I);
      Continue;
    end;
    var Args: TArray<string>:= ['cycles', '--db', pDb];
    for var A: string in ArgText.Trim.Split([' '], TStringSplitOptions.ExcludeEmpty) do
      Args:= Args + [A];
    if FLib <> '' then
      Args:= Args + ['--library-db', FLib];
    var R: TDLRunResult:= TDA.Run(Args, RunDir);
    var Fresh: TList<string>:= TList<string>.Create;
    try
      for var L: string in R.OutLines do
        Fresh.Add(L.Replace(RunDir + '\', '').Replace(FWork + '\', '').TrimRight);
      if Excerpt then
      begin
        var Quoted: Integer:= 0;
        var Missing: TArray<string>:= nil;
        for var K: Integer:= Open + 1 to Close - 1 do
        begin
          var Ln: string:= Lines[K].TrimRight;
          if (Ln = '') or (Ln = '...') then
            Continue;
          Inc(Quoted);
          if not Fresh.Contains(Ln) then
            Missing:= Missing + [Ln];
        end;
        FRec.Add(pName + ': excerpt of ''cycles ' + ArgText + ''' quotes at least one line', Quoted > 0, 'quoted=' + Quoted.ToString);
        FRec.Add(pName + ': every excerpt line of ''cycles ' + ArgText + ''' is verbatim engine output', Length(Missing) = 0,
          (if Length(Missing) = 0 then Quoted.ToString + ' line(s) all found'
           else Length(Missing).ToString + ' line(s) not in the engine output, first: ''' + Missing[0] + ''' -- re-pick the excerpt lines from fresh output'));
        I:= Close + 1;
        Continue;
      end;
      while (Fresh.Count > 0) and (Fresh.Last = '') do
        Fresh.Delete(Fresh.Count - 1);
      FRec.Add(pName + ': cycles ' + ArgText + ' ran and printed something', (R.ExitCode = 0) and (Fresh.Count > 0),
        'exit=' + R.ExitCode.ToString + ' lines=' + Fresh.Count.ToString);
      var Inner: Integer:= 0;
      for var L: string in Fresh do
        if L.StartsWith(Fence) then
          Inc(Inner);
      FRec.Add(pName + ': the ' + Fence.Length.ToString + '-backtick outer fence is longer than any fence inside the output', Inner = 0,
        'inner lines starting with the outer fence: ' + Inner.ToString);
      var N: Integer:= Close - Open - 1;
      var FirstDiff: Integer:= -1;
      for var K: Integer:= 0 to Max(N, Fresh.Count) - 1 do
      begin
        var A: string:= (if K < N then Lines[Open + 1 + K].TrimRight else '<missing>');
        var B: string:= (if K < Fresh.Count then Fresh[K] else '<missing>');
        if A <> B then
        begin
          FirstDiff:= K;
          Break;
        end;
      end;
      FRec.Add(pName + ': the block for ''cycles ' + ArgText + ''' matches the engine', FirstDiff < 0,
        (if FirstDiff < 0 then Fresh.Count.ToString + ' line(s)' else 'first difference at block line ' + (FirstDiff + 1).ToString));
    finally
      Fresh.Free;
    end;
    I:= Close + 1;
  end;
  FRec.Add(pName + ': the doc carries at least one dl:verbatim-cycles marker (POSITIVE CONTROL)', Markers > 0, 'markers=' + Markers.ToString);
end;

procedure TDLT2d3CycleExamplesFreshTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FExtra:= '';
  FLib:= '';
  FWork:= TDLWorkDir.New('t2d3-cycexamples');
  if TFile.Exists(LIB_SRC) then
  begin
    FLib:= TPath.Combine(FWork, 'library-copy.sqlite');
    TFile.Copy(LIB_SRC, FLib, True);
  end;
  if FLib = '' then
    begin
      var Sk: TArray<string>:= [];
      AddAll(Sk, EX_IDS_0);
      AddAll(Sk, EX_IDS_1);
      AddAll(Sk, EX_IDS_2);
      for var S: string in Sk do
        FRec.Add(S, True, 'SKIP: no platform library DB at ' + LIB_SRC);
    end
  else
  begin
    CheckExample('circular-demo', 'circular-demo', 'circular-demo\CYCLE-REPORT.md', '', CdIndex, CD_DB);
    CheckExample('wiki-circular-demo', 'circular-demo', 'docs\wiki\Circular-Dependency-Report.md', '', CdIndex, CD_DB);
    CheckExample('readme-circular-demo', 'circular-demo', 'README.md', '', CdIndex, CD_DB);
  end;
  CheckExample('circular-uses-demo', 'docs\examples\circular-uses-demo', 'docs\examples\circular-uses-demo\REPORT.md', 'docs\examples',
    ['index', 'circular-uses-demo', '--db', 'demo.sqlite'], 'demo.sqlite');
  CheckExample('circular-uses-demo-readme', 'docs\examples\circular-uses-demo', 'docs\examples\circular-uses-demo\README.md', 'docs\examples',
    ['index', 'circular-uses-demo', '--db', 'demo.sqlite'], 'demo.sqlite');
end;

procedure TDLT2d3CycleExamplesFreshTest.TearDownFixture;
begin
  FRec.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2d3CycleExamplesFreshTest.T1CycleExamplesFreshCheck(const pId: string);
begin
  if pId = EX_IDS_0[0] then
    Assert.AreEqual('', FExtra, 'structural problems of the example docs');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CycleExamplesFreshCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT2d3CycleExamplesFreshTest);

end.
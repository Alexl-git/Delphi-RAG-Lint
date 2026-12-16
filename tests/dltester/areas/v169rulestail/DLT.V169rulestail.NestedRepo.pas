unit DLT.V169rulestail.NestedRepo;

/// <summary>G-50 tail: `lint-all --changed-since &lt;rev&gt;` in a repository that holds another repository (ORM3:
/// COMMON\OBJECTS is its own hg repository inside the CLIENT one). The outer tool tracks none of the inner files, so
/// every finding in them used to be dropped as unchanged.</summary>
/// <remarks>Built per tool (git, hg) in a scratch folder: an outer and an inner repository with one unit each, one
/// routine committed and one pending. The revision names an outer changeset; the inner repository is compared with its
/// own working-copy parent. Positive control: without the flag all four routines are reported. Category
/// v169rulestail.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>--changed-since judges a nested repository by itself.</summary>
  [TestFixture]
  [Category('v169rulestail')]
  TDLTV169RulestailNestedRepoTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds both repository pairs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V169RulestailNestedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  INNER_DIR = 'COMMON\Objects';
  EXIT_FINDINGS_MAX = 1; { 0 = clean, 1 = findings; 2 = refused }

/// <summary>A unit with one exported empty routine per name.</summary>
function UnitText(const pUnit: string; const pRoutines: TArray<string>): string;
begin
  var Decls: string:= '';
  var Bodies: string:= '';
  for var Routine: string in pRoutines do
  begin
    Decls:= Decls + 'procedure ' + Routine + ';' + sLineBreak;
    Bodies:= Bodies + 'procedure ' + Routine + ';' + sLineBreak + 'begin' + sLineBreak + 'end;' + sLineBreak + sLineBreak;
  end;
  Result:= 'unit ' + pUnit + ';' + sLineBreak + sLineBreak + 'interface' + sLineBreak + sLineBreak + Decls + sLineBreak +
    'implementation' + sLineBreak + sLineBreak + Bodies + 'end.' + sLineBreak;
end;

/// <summary>The exported routines a --json run reports, sorted and comma-joined; '&lt;not json&gt;' when stdout is
/// no findings array.</summary>
function Routines(const pRun: TDLRunResult): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pRun.StdOut.Trim);
  var Names: TList<string>:= TList<string>.Create;
  try
    if Doc is not TJSONArray then Exit('<not json>');
    for var Item: TJSONValue in TJSONArray(Doc) do
    begin
      var Found: TMatch:= TRegEx.Match(C4Str(Item, 'message'), 'Exported routine (\w+) ');
      Names.Add(if Found.Success then Found.Groups[1].Value else '?' + C4Str(Item, 'message'));
    end;
    Names.Sort;
    Result:= string.Join(',', Names.ToArray);
  finally
    Doc.Free;
    Names.Free;
  end;
end;

/// <summary>Makes pFolder a repository of the tool and adds pFile to it; nothing is committed.</summary>
procedure InitRepo(const pTool, pFolder, pFile: string);
begin
  if pTool = 'git' then
  begin
    TTwinKit.Tool(pFolder, 'git', ['init', '-q']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'user.name', 'g50']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'user.email', 'g50@example.invalid']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'core.autocrlf', 'false']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'commit.gpgsign', 'false']);
  end
  else TTwinKit.Tool(pFolder, 'hg', ['init']);
  TTwinKit.Tool(pFolder, pTool, ['add', pFile]);
end;

/// <summary>Commits one file of the repository.</summary>
procedure CommitFile(const pTool, pFolder, pFile: string);
begin
  if pTool = 'git' then TTwinKit.Tool(pFolder, 'git', ['commit', '-q', '-m', 'step', '--', pFile])
  else TTwinKit.Tool(pFolder, 'hg', ['commit', '-q', '-u', 'g50', '-m', 'step', pFile]);
end;

/// <summary>Builds one tool's repository pair and records every check.</summary>
procedure TestTool(pRec: TC4Rec; pFx: TC4Fx; const pTool: string);
begin
  var Outer: string:= TPath.Combine(pFx.P(pTool), 'repo');
  var Inner: string:= TPath.Combine(Outer, INNER_DIR);
  var Db: string:= TPath.Combine(pFx.P(pTool), 'db\g50.sqlite');
  var Tip: string:= if pTool = 'git' then 'HEAD' else '.';
  var OuterUnit: string:= TPath.Combine(Outer, 'OutUnit.pas');
  var InnerUnit: string:= TPath.Combine(Inner, 'InUnit.pas');
  TDirectory.CreateDirectory(Inner);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
  TFile.WriteAllText(OuterUnit, UnitText('OutUnit', ['OutKept']), TEncoding.ASCII);
  TFile.WriteAllText(InnerUnit, UnitText('InUnit', ['InKept']), TEncoding.ASCII);
  InitRepo(pTool, Inner, 'InUnit.pas');
  CommitFile(pTool, Inner, 'InUnit.pas');
  InitRepo(pTool, Outer, 'OutUnit.pas');
  CommitFile(pTool, Outer, 'OutUnit.pas');
  TFile.WriteAllText(OuterUnit, UnitText('OutUnit', ['OutKept', 'OutNew']), TEncoding.ASCII);
  TFile.WriteAllText(InnerUnit, UnitText('InUnit', ['InKept', 'InNew']), TEncoding.ASCII);

  TDLEngine.Run(['index', Outer, '--db', Db], Outer);
  var Common: TArray<string>:= ['lint-all', '--db', Db, '--rule', 'unused-public-symbol', '--library-db', 'none'];
  var AsJson: TArray<string>:= Common + ['--json', '--changed-since', Tip];
  var AsText: TArray<string>:= Common + ['--changed-since', Tip, '--output', TPath.Combine(pFx.P(pTool), 'report.txt')];

  var Run: TDLRunResult:= TDLEngine.Run(Common + ['--json'], Outer);
  pRec.Add(pTool + ' CONTROL no flag = all four routines', Routines(Run) = 'InKept,InNew,OutKept,OutNew', Routines(Run));
  Run:= TDLEngine.Run(AsJson, Outer);
  pRec.Add(pTool + ' pending lines of BOTH repositories are kept, committed ones dropped', Routines(Run) = 'InNew,OutNew',
    Routines(Run) + ' ' + Run.StdErr.Trim);
  Run:= TDLEngine.Run(AsText, Outer);
  pRec.Add(pTool + ' the note names the nested repository, what it was compared with and the count',
    TRegEx.IsMatch(Run.StdOut, 'nested ' + pTool + ' repository .*COMMON\\Objects: compared with its own working-copy ' +
    'parent [0-9a-f]{12}, 1 of 2 finding\(s\) kept', [roIgnoreCase]), Run.StdOut);

  CommitFile(pTool, Inner, 'InUnit.pas');
  Run:= TDLEngine.Run(AsJson, Outer);
  pRec.Add(pTool + ' a line committed in the nested repository is not pending there', Routines(Run) = 'OutNew', Routines(Run));

  // last: the nested folder is BOTH kinds of working copy, so it cannot be compared
  TDirectory.CreateDirectory(TPath.Combine(Inner, if pTool = 'git' then '.hg' else '.git'));
  Run:= TDLEngine.Run(AsJson, Outer);
  pRec.Add(pTool + ' an unreadable nested repository keeps its findings (reported, never hidden)',
    (Routines(Run) = 'InKept,InNew,OutNew') and (Run.ExitCode <= EXIT_FINDINGS_MAX), Routines(Run) + ' exit ' + IntToStr(Run.ExitCode));
  Run:= TDLEngine.Run(AsText, Outer);
  pRec.Add(pTool + ' ... and the note says why', TRegEx.IsMatch(Run.StdOut, 'could not be compared \(.*holds both a \.git ' +
    'and a \.hg.*\), all 2 finding\(s\) kept', [roIgnoreCase]), Run.StdOut);
end;

procedure TDLTV169RulestailNestedRepoTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169rulestail');
  try
    TestTool(FRec, Fx, 'git');
    TestTool(FRec, Fx, 'hg');
  finally
    TTwinKit.Unlock(Fx.Work);
    Fx.Free;
  end;
end;

procedure TDLTV169RulestailNestedRepoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169RulestailNestedRepoTest.V169RulestailNestedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids, per tool.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var Tool: string in ['git', 'hg'] do
    Result:= Result + [Tool + ' CONTROL no flag = all four routines',
      Tool + ' pending lines of BOTH repositories are kept, committed ones dropped',
      Tool + ' the note names the nested repository, what it was compared with and the count',
      Tool + ' a line committed in the nested repository is not pending there',
      Tool + ' an unreadable nested repository keeps its findings (reported, never hidden)',
      Tool + ' ... and the note says why'];
end;

initialization
  TC4Registry.Add('V169RulestailNestedCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLTV169RulestailNestedRepoTest);

end.
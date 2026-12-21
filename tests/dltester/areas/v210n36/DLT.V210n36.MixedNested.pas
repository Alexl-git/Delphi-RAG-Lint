unit DLT.V210n36.MixedNested;

/// <summary>N36 (G-50 tail, STALE2 CLI168-A): `lint-all --changed-since &lt;rev&gt;` where an hg repository sits inside
/// a git working tree, or a git repository inside an hg one, run from the INNER folder and from the outer one.</summary>
/// <remarks>The 1.69 guard (v169rulestail NestedRepo) nests a repository of the SAME tool and runs from the outer
/// folder only. Here the kinds are mixed: the outer tool lists the inner files as untracked, so a run that took the
/// outer repository from the inner folder would keep the committed inner routine too. Run from the inner folder, the
/// inner repository and its own revision must be used: only the pending inner routine is kept. Run from the outer
/// folder, both pending routines are kept. Positive controls: without the flag all four routines are reported; a plain
/// git and a plain hg tree keep only their pending routine. Category v210n36.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>--changed-since in mixed git / hg nesting uses the repository that holds the current folder.</summary>
  [TestFixture]
  [Category('v210n36')]
  TDLTV210n36MixedNestedTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds every repository layout once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V210n36MixedNestedCheck(const pId: string);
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
  INNER_DIR = 'sub\inner';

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

/// <summary>Makes pFolder a repository of the tool and commits pFile in it.</summary>
procedure InitRepo(const pTool, pFolder, pFile: string);
begin
  if pTool = 'git' then
  begin
    TTwinKit.Tool(pFolder, 'git', ['init', '-q']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'user.name', 'n36']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'user.email', 'n36@example.invalid']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'core.autocrlf', 'false']);
    TTwinKit.Tool(pFolder, 'git', ['config', 'commit.gpgsign', 'false']);
    TTwinKit.Tool(pFolder, 'git', ['add', pFile]);
    TTwinKit.Tool(pFolder, 'git', ['commit', '-q', '-m', 'step', '--', pFile]);
  end
  else
  begin
    TTwinKit.Tool(pFolder, 'hg', ['init']);
    TTwinKit.Tool(pFolder, 'hg', ['add', pFile]);
    TTwinKit.Tool(pFolder, 'hg', ['commit', '-q', '-u', 'n36', '-m', 'step', pFile]);
  end;
end;

/// <summary>The working-copy-parent revision spelling of a tool.</summary>
function TipOf(const pTool: string): string;
begin
  Result:= if pTool = 'git' then 'HEAD' else '.';
end;

/// <summary>The lint-all arguments every run shares.</summary>
function CommonArgs(const pDb: string): TArray<string>;
begin
  Result:= ['lint-all', '--db', pDb, '--rule', 'unused-public-symbol', '--library-db', 'none', '--json'];
end;

/// <summary>Builds one outer / inner pair of tools and records its checks.</summary>
procedure TestPair(pRec: TC4Rec; pFx: TC4Fx; const pOuterTool, pInnerTool: string);
begin
  var Name: string:= pInnerTool + ' in ' + pOuterTool;
  var Base: string:= pFx.P(pInnerTool + '-in-' + pOuterTool);
  var Outer: string:= TPath.Combine(Base, 'repo');
  var Inner: string:= TPath.Combine(Outer, INNER_DIR);
  var Db: string:= TPath.Combine(Base, 'db\n36.sqlite');
  var OuterUnit: string:= TPath.Combine(Outer, 'OutUnit.pas');
  var InnerUnit: string:= TPath.Combine(Inner, 'InUnit.pas');
  TDirectory.CreateDirectory(Inner);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
  TFile.WriteAllText(OuterUnit, UnitText('OutUnit', ['OutKept']), TEncoding.ASCII);
  TFile.WriteAllText(InnerUnit, UnitText('InUnit', ['InKept']), TEncoding.ASCII);
  InitRepo(pInnerTool, Inner, 'InUnit.pas');
  InitRepo(pOuterTool, Outer, 'OutUnit.pas');
  TFile.WriteAllText(OuterUnit, UnitText('OutUnit', ['OutKept', 'OutNew']), TEncoding.ASCII);
  TFile.WriteAllText(InnerUnit, UnitText('InUnit', ['InKept', 'InNew']), TEncoding.ASCII);
  TDLEngine.Run(['index', Outer, '--db', Db], Outer);

  var Run: TDLRunResult:= TDLEngine.Run(CommonArgs(Db), Inner);
  pRec.Add(Name + ' CONTROL no flag = all four routines', Routines(Run) = 'InKept,InNew,OutKept,OutNew', Routines(Run));
  Run:= TDLEngine.Run(CommonArgs(Db) + ['--changed-since', TipOf(pInnerTool)], Inner);
  pRec.Add(Name + ' from the inner folder the inner repository is used: only its pending routine',
    Routines(Run) = 'InNew', Routines(Run) + ' exit ' + IntToStr(Run.ExitCode) + ' ' + Run.StdErr.Trim);
  Run:= TDLEngine.Run(CommonArgs(Db) + ['--changed-since', TipOf(pOuterTool)], Outer);
  pRec.Add(Name + ' from the outer folder both pending routines are kept', Routines(Run) = 'InNew,OutNew',
    Routines(Run) + ' exit ' + IntToStr(Run.ExitCode) + ' ' + Run.StdErr.Trim);
end;

/// <summary>Positive control: one plain repository of the tool keeps only its pending routine.</summary>
procedure TestPlain(pRec: TC4Rec; pFx: TC4Fx; const pTool: string);
begin
  var Base: string:= pFx.P('plain-' + pTool);
  var Repo: string:= TPath.Combine(Base, 'repo');
  var Db: string:= TPath.Combine(Base, 'db\n36.sqlite');
  var TheUnit: string:= TPath.Combine(Repo, 'OutUnit.pas');
  TDirectory.CreateDirectory(Repo);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
  TFile.WriteAllText(TheUnit, UnitText('OutUnit', ['OutKept']), TEncoding.ASCII);
  InitRepo(pTool, Repo, 'OutUnit.pas');
  TFile.WriteAllText(TheUnit, UnitText('OutUnit', ['OutKept', 'OutNew']), TEncoding.ASCII);
  TDLEngine.Run(['index', Repo, '--db', Db], Repo);
  var Run: TDLRunResult:= TDLEngine.Run(CommonArgs(Db) + ['--changed-since', TipOf(pTool)], Repo);
  pRec.Add('plain ' + pTool + ' CONTROL keeps only the pending routine', Routines(Run) = 'OutNew',
    Routines(Run) + ' exit ' + IntToStr(Run.ExitCode) + ' ' + Run.StdErr.Trim);
end;

procedure TDLTV210n36MixedNestedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210n36');
  try
    TestPair(FRec, Fx, 'git', 'hg');
    TestPair(FRec, Fx, 'hg', 'git');
    TestPlain(FRec, Fx, 'git');
    TestPlain(FRec, Fx, 'hg');
  finally
    TTwinKit.Unlock(Fx.Work);
    Fx.Free;
  end;
end;

procedure TDLTV210n36MixedNestedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV210n36MixedNestedTest.V210n36MixedNestedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids, per layout.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var Name: string in ['hg in git', 'git in hg'] do
    Result:= Result + [Name + ' CONTROL no flag = all four routines',
      Name + ' from the inner folder the inner repository is used: only its pending routine',
      Name + ' from the outer folder both pending routines are kept'];
  Result:= Result + ['plain git CONTROL keeps only the pending routine', 'plain hg CONTROL keeps only the pending routine'];
end;

initialization
  TC4Registry.Add('V210n36MixedNestedCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLTV210n36MixedNestedTest);

end.

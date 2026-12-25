unit DLT.T2n1.Vcs1;

/// <summary>Twin of run_v156_VCS1.ps1: `lint-all --changed-since &lt;rev&gt;` on a scratch git repository and a scratch hg repository built from tests\fixtures\v156\VCS-1 (base, step2 committed, step3 pending incl. an untracked file and a rename), rule unused-public-symbol.</summary>
/// <remarks>Same checks and expectations as the runner, per tool (ids carry the tool name). The engine runs in-process (TDLEngine) in the scratch folder with stdout and stderr apart; git and hg run as children through TDLProcess. Scratch folder from TC4Fx (under no .git / .hg). Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_VCS1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1Vcs1Test = class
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
    procedure N7Vcs1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.TwinKit;

/// <summary>The routine names of a lint-all --json answer, sorted and comma-joined; '&lt;not json&gt;' when stdout is not the findings array.</summary>
function Routines(const pRun: TDLRunResult): string;
begin
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pRun.StdOut.Trim);
  var L: TList<string>:= TList<string>.Create;
  try
    if J is not TJSONArray then
      Exit('<not json>');
    for var V: TJSONValue in TJSONArray(J) do
    begin
      var M: TMatch:= TRegEx.Match(C4Str(V, 'message'), 'Exported routine (\w+) ');
      L.Add((if M.Success then M.Groups[1].Value else '?' + C4Str(V, 'message')));
    end;
    L.Sort(TComparer<string>.Construct(
      function(const pL, pR: string): Integer
      begin
        Result:= CompareText(pL, pR);
      end));
    Result:= string.Join(',', L.ToArray);
  finally
    J.Free;
    L.Free;
  end;
end;

/// <summary>Copies the files of one fixture step into the working copy.</summary>
procedure CopyStep(const pStep, pInto: string);
begin
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\fixtures\v156\VCS-1\' + pStep)) do
    TFile.Copy(F, TPath.Combine(pInto, TPath.GetFileName(F)), True);
end;

/// <summary>Builds one tool's history, indexes the working copy and records every check.</summary>
procedure TestTool(pRec: TC4Rec; pFx: TC4Fx; const pTool: string);
begin
  var Root: string:= pFx.P(pTool);
  var Wc: string:= TPath.Combine(Root, 'repo');
  var Db: string:= TPath.Combine(Root, 'db\vcs1.sqlite');
  var Outside: string:= TPath.Combine(Root, 'outside');
  TDirectory.CreateDirectory(Wc);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
  TDirectory.CreateDirectory(Outside);
  CopyStep('base', Wc);
  var Base, Tip: string;
  if pTool = 'git' then
  begin
    TTwinKit.Tool(Wc, 'git', ['init', '-q']);
    TTwinKit.Tool(Wc, 'git', ['config', 'user.name', 'vcs1']);
    TTwinKit.Tool(Wc, 'git', ['config', 'user.email', 'vcs1@example.invalid']);
    TTwinKit.Tool(Wc, 'git', ['config', 'core.autocrlf', 'false']);
    TTwinKit.Tool(Wc, 'git', ['config', 'commit.gpgsign', 'false']);
    TTwinKit.Tool(Wc, 'git', ['add', '--', '.']);
    TTwinKit.Tool(Wc, 'git', ['commit', '-q', '-m', 'base']);
    Base:= TTwinKit.Tool(Wc, 'git', ['rev-parse', 'HEAD']);
    CopyStep('step2', Wc);
    TTwinKit.Tool(Wc, 'git', ['commit', '-q', '-m', 'step2', '--', 'VcsEdit.pas']);
    CopyStep('step3', Wc);
    TTwinKit.Tool(Wc, 'git', ['mv', 'VcsMove.pas', 'VcsMoved.pas']);
    Tip:= 'HEAD';
  end
  else
  begin
    TTwinKit.Tool(Wc, 'hg', ['init']);
    TTwinKit.Tool(Wc, 'hg', ['add', '-q']);
    TTwinKit.Tool(Wc, 'hg', ['commit', '-q', '-u', 'vcs1', '-m', 'base']);
    Base:= TTwinKit.Tool(Wc, 'hg', ['log', '-r', '.', '--template', '{node}']);
    CopyStep('step2', Wc);
    TTwinKit.Tool(Wc, 'hg', ['commit', '-q', '-u', 'vcs1', '-m', 'step2']);
    CopyStep('step3', Wc);
    TTwinKit.Tool(Wc, 'hg', ['mv', '-q', 'VcsMove.pas', 'VcsMoved.pas']);
    Tip:= '.';
  end;

  pRec.Add(pTool + ' index of the working copy', TDLEngine.Run(['index', Wc, '--db', Db], Wc).ExitCode = 0);
  var Common: TArray<string>:= ['lint-all', '--db', Db, '--rule', 'unused-public-symbol', '--library-db', 'none'];

  var R: TDLRunResult:= TDLEngine.Run(Common + ['--json'], Wc);
  pRec.Add(pTool + ' CONTROL no flag = all six routines', Routines(R) = 'Committed,Fresh,Kept,Moved,OldRoutine,Pending', Routines(R));
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', Base], Wc);
  pRec.Add(pTool + ' since BASE = the committed, the pending, the untracked and the renamed', Routines(R) = 'Committed,Fresh,Moved,Pending', 'exit ' + IntToStr(R.ExitCode) + ': ' + Routines(R) + ' ' + R.StdErr.Trim);
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', Base.Substring(0, 12)], Wc);  // dl:ok magic-literal@d766 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
  pRec.Add(pTool + ' since BASE by a 12-digit id = the same', Routines(R) = 'Committed,Fresh,Moved,Pending', 'exit ' + IntToStr(R.ExitCode) + ': ' + Routines(R));
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', Tip], Wc);
  pRec.Add(pTool + ' since the tip = only what is not committed', Routines(R) = 'Fresh,Moved,Pending', 'exit ' + IntToStr(R.ExitCode) + ': ' + Routines(R) + ' ' + R.StdErr.Trim);
  R:= TDLEngine.Run(Common + ['--changed-since', Base, '--output', TPath.Combine(Root, 'report.txt')], Wc);
  pRec.Add(pTool + ' text run prints the note with the counts', TRegEx.IsMatch(R.StdOut, '--changed-since .*\(' + pTool + ' [0-9a-f]{12}, working copy .*\) -- 4 of 6 finding\(s\) are on lines changed', [roIgnoreCase]), R.StdOut);
  pRec.Add(pTool + ' text run: the note counts the two findings on unchanged lines', TRegEx.IsMatch(R.StdOut, 'dropped: 2 on unchanged lines, 0 outside the working copy, 0 without a file', [roIgnoreCase]), R.StdOut);
  R:= TDLEngine.Run(Common + ['--json', '--project', TPath.Combine(Wc, 'Vcs1.dproj'), '--changed-since', Base], Outside);
  pRec.Add(pTool + ' --project from a foreign folder finds the working copy', Routines(R) = 'Committed,Pending', 'exit ' + IntToStr(R.ExitCode) + ': ' + Routines(R) + ' ' + R.StdErr.Trim);
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', 'no-such-revision-156'], Wc);
  pRec.Add(pTool + ' unknown revision: exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
  pRec.Add(pTool + ' unknown revision: named as such, nothing on stdout', TRegEx.IsMatch(R.StdErr, 'ERROR: lint-all: --changed-since no-such-revision-156: unknown revision', [roIgnoreCase]) and R.StdOut.Trim.StartsWith('{"schema":"drag-lint/cli-error/1"'), R.StdErr.Trim + ' | ' + R.StdOut.Trim);
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', 'a\'], Wc);
  pRec.Add(pTool + ' a revision that cannot be passed on: exit 2, refused', (R.ExitCode = 2) and TRegEx.IsMatch(R.StdErr, 'is not a revision name this flag passes on', [roIgnoreCase]), 'exit ' + IntToStr(R.ExitCode) + ': ' + R.StdErr.Trim);
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', Base], Outside);
  pRec.Add(pTool + ' no version control (foreign folder, no --project): exit 2 with the reason', (R.ExitCode = 2) and TRegEx.IsMatch(R.StdErr, 'is under no version control', [roIgnoreCase]) and R.StdOut.Trim.StartsWith('{"schema":"drag-lint/cli-error/1"'), 'exit ' + IntToStr(R.ExitCode) + ': ' + R.StdErr.Trim);
  if pTool = 'hg' then
  begin
    R:= TDLEngine.Run(Common + ['--json', '--changed-since', 'all()'], Wc);
    pRec.Add('hg a revset naming two changesets: exit 2, not the first one', (R.ExitCode = 2) and TRegEx.IsMatch(R.StdErr, 'names 2 changesets', [roIgnoreCase]), 'exit ' + IntToStr(R.ExitCode) + ': ' + R.StdErr.Trim);
  end;
  // last: a folder that is BOTH kinds of working copy
  TDirectory.CreateDirectory(TPath.Combine(Wc, (if pTool = 'git' then '.hg' else '.git')));
  R:= TDLEngine.Run(Common + ['--json', '--changed-since', Base], Wc);
  pRec.Add(pTool + ' a folder with both .git and .hg: exit 2, the tool is not chosen', (R.ExitCode = 2) and TRegEx.IsMatch(R.StdErr, 'holds both a \.git and a \.hg', [roIgnoreCase]), 'exit ' + IntToStr(R.ExitCode) + ': ' + R.StdErr.Trim);
end;

procedure TDLT2n1Vcs1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nvcs1');
  try
    TestTool(FRec, Fx, 'git');
    TestTool(FRec, Fx, 'hg');
  finally
    TTwinKit.Unlock(Fx.Work);
    Fx.Free;
  end;
end;

procedure TDLT2n1Vcs1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1Vcs1Test.N7Vcs1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids in runner order, per tool.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var T: string in ['git', 'hg'] do
  begin
    Result:= Result + [T + ' index of the working copy', T + ' CONTROL no flag = all six routines', T + ' since BASE = the committed, the pending, the untracked and the renamed',
      T + ' since BASE by a 12-digit id = the same', T + ' since the tip = only what is not committed', T + ' text run prints the note with the counts',
      T + ' text run: the note counts the two findings on unchanged lines', T + ' --project from a foreign folder finds the working copy', T + ' unknown revision: exit 2',
      T + ' unknown revision: named as such, nothing on stdout', T + ' a revision that cannot be passed on: exit 2, refused',
      T + ' no version control (foreign folder, no --project): exit 2 with the reason'];
    if T = 'hg' then
      Result:= Result + ['hg a revset naming two changesets: exit 2, not the first one'];
    Result:= Result + [T + ' a folder with both .git and .hg: exit 2, the tool is not chosen'];
  end;
end;

initialization
  TC4Registry.Add('N7Vcs1Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT2n1Vcs1Test);

end.
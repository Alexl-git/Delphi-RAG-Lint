unit DLT.T4fs9.RepoOwnrootsTracked;

/// <summary>Twin of run_repo_ownroots_tracked.ps1: this repo's own projects must carry a TRACKED _D-RAG\drag-lint-project.json, so lint-all in a fresh clone or a git worktree lints the whole project and not just the .dproj folder. A: each in-repo project with an index has its declaration tracked (git ls-files); B: the declaration at HEAD for src\cli covers EVERY `in '...'` member of drag-lint.dpr (positive control: the default root ["."] leaves members uncovered); C: behaviour on a fixture with the repo's shape (src\cli\App.dpr, member src\index\U2.pas with an unused local): with the TRACKED declaration text lint-all reports the U2 finding, with ownRoots ["."] it does not.</summary>
/// <remarks>Twin of run_repo_ownroots_tracked.ps1. 10 checks, 1:1 with the runner (the four A passes, B0, B1, B2, B3, C0, C1). The git calls (ls-files, show HEAD:...) are spawns of git against the worktree the twin runs in (TDLPaths.RepoRoot), read only; the C fixture is written to a scratch folder, indexed with `index --project` and linted with `lint-all --db ... --output` (spawned, working directory = the scratch folder as the runner's Push-Location). No real database. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_ownroots_tracked.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9RepoOwnrootsTrackedTest = class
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
    procedure T1RepoOwnrootsTrackedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  GitMs = 60000;
  Decls: array[0..3] of string = ('src/cli', 'src/delphi-plugin', 'tests', 'tools/corpusscan');
  AppDpr =
    'program App;'#13#10 +
    #13#10 +
    'uses'#13#10 +
    '  U1 in ''U1.pas'','#13#10 +
    '  U2 in ''..\index\U2.pas'';'#13#10 +
    #13#10 +
    'begin'#13#10 +
    '  Go;'#13#10 +
    '  Help;'#13#10 +
    'end.'#13#10;
  U1Pas =
    'unit U1;'#13#10 +
    #13#10 +
    'interface'#13#10 +
    #13#10 +
    'procedure Go;'#13#10 +
    #13#10 +
    'implementation'#13#10 +
    #13#10 +
    'procedure Go;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'end.'#13#10;
  U2Pas =
    'unit U2;'#13#10 +
    #13#10 +
    'interface'#13#10 +
    #13#10 +
    'procedure Help;'#13#10 +
    #13#10 +
    'implementation'#13#10 +
    #13#10 +
    'procedure Help;'#13#10 +
    'var'#13#10 +
    '  Idle: Integer;'#13#10 +
    'begin'#13#10 +
    'end;'#13#10 +
    #13#10 +
    'end.'#13#10;

/// <summary>The runner's Get-Members: every `in '&lt;path&gt;.pas'` of a project file, resolved against the project folder.</summary>
function Members(const pDpr: string): TArray<string>;
begin
  Result:= nil;
  var Dir: string:= TPath.GetDirectoryName(pDpr);
  for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(pDpr), '\bin\s+''([^'']+\.pas)''', [roIgnoreCase]) do
    Result:= Result + [TPath.GetFullPath(TPath.Combine(Dir, M.Groups[1].Value))];
end;

/// <summary>The runner's Get-Uncovered: the members not under any of the roots (relative to the project folder).</summary>
function Uncovered(const pDpr: string; const pRoots: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Dir: string:= TPath.GetDirectoryName(pDpr);
  var Abs: TArray<string>:= nil;
  for var R: string in pRoots do
    Abs:= Abs + [TPath.GetFullPath(TPath.Combine(Dir, R)).TrimRight(['\']) + '\'];
  for var P: string in Members(pDpr) do
  begin
    var Covered: Boolean:= False;
    for var A: string in Abs do
      if P.StartsWith(A, True) then
        Covered:= True;
    if not Covered then
      Result:= Result + [P];
  end;
end;

procedure TDLT4fs9RepoOwnrootsTrackedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Repo: string:= TDLPaths.RepoRoot;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-ownroots');
  try
    // A. the in-repo declarations are tracked
    for var D: string in Decls do
    begin
      var Rel: string:= D + '/_D-RAG/drag-lint-project.json';
      var G: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', Repo, 'ls-files', '--', Rel], '', GitMs);
      FRec.Add('A ' + Rel + ' tracked', G.StdOut.Trim = Rel, 'RED = a worktree/clone lints only the project folder');
    end;

    // B. the tracked src\cli declaration covers every drag-lint.dpr member
    var Dpr: string:= TPath.Combine(Repo, 'src\cli\drag-lint.dpr');
    var Show: TDLProcResult:= TDLProcess.Run('git.exe', ['-C', Repo, 'show', 'HEAD:src/cli/_D-RAG/drag-lint-project.json'], '', GitMs);
    var Decl: string:= Show.StdOut.Replace(#13#10, #10).TrimRight([#10]);
    var Mem: TArray<string>:= Members(Dpr);
    FRec.Add('B0 CONTROL: the .dpr parses to members', Length(Mem) > 100, 'members=' + IntToStr(Length(Mem)));  // dl:ok magic-literal@f1e1 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    var Ctl: TArray<string>:= Uncovered(Dpr, ['.']);
    FRec.Add('B1 CONTROL: the default root ["."] leaves members uncovered', Length(Ctl) > 0, 'uncovered=' + IntToStr(Length(Ctl)) + ' (proves B2 can fail)');
    var Roots: TArray<string>:= nil;
    if Decl <> '' then
    begin
      var J: TJSONValue:= TJSONObject.ParseJSONValue(Decl);
      try
        var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('ownRoots'));
        if Arr is TJSONArray then
          for var E: TJSONValue in TJSONArray(Arr) do
            Roots:= Roots + [E.Value];
      finally
        J.Free;
      end;
    end;
    FRec.Add('B2 HEAD declaration has ownRoots', Length(Roots) > 0, 'roots=' + string.Join(',', Roots));
    if Length(Roots) > 0 then
    begin
      // ownRoots resolve against the anchor = the folder that holds _D-RAG = the .dpr folder.
      var Unc: TArray<string>:= Uncovered(Dpr, Roots);
      FRec.Add('B3 every member covered', Length(Unc) = 0, 'uncovered=' + IntToStr(Length(Unc)) + ' ' + string.Join('; ', Copy(Unc, 0, 3)));  // dl:ok magic-literal@cc79 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    end;

    // C. lint-all reports a finding in a member outside the .dproj folder
    Fx.Put('repo\src\cli\App.dpr', AppDpr);
    Fx.Put('repo\src\cli\U1.pas', U1Pas);
    Fx.Put('repo\src\index\U2.pas', U2Pas);
    TDirectory.CreateDirectory(Fx.P('repo\src\cli\_D-RAG'));
    var Db: string:= Fx.P('repo\src\cli\_D-RAG\App.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('repo\src\cli\App.dpr'), '--db', Db]);
    Assert.IsTrue(TFile.Exists(Db), 'FATAL: no index');
    var LintAll: TFunc<string>:= function: string
      begin
        Result:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Fx.P('rep.txt')]).Both;
      end;
    var U2Rx: string:= 'U2\.pas:\d+:\d+\s+\[\w+\]\s+unused-local';
    // 1.54 OWNFILTER: an undeclared default no longer hides U2, so the control is a NARROW declaration
    TFile.WriteAllText(Fx.P('repo\src\cli\_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }', TEncoding.ASCII);
    var C0: string:= LintAll();
    FRec.Add('C0 CONTROL: with ownRoots ["."] the U2 finding is dropped', not TRegEx.IsMatch(C0, U2Rx), 'if it shows, the fixture lost the worktree shape');
    if Decl <> '' then
      TFile.WriteAllText(Fx.P('repo\src\cli\_D-RAG\drag-lint-project.json'), Decl, TEncoding.ASCII);
    var C1: string:= LintAll();
    FRec.Add('C1 with the TRACKED declaration the U2 finding is reported', TRegEx.IsMatch(C1, U2Rx), 'RED = the repo declaration does not widen lint-all');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9RepoOwnrootsTrackedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9RepoOwnrootsTrackedTest.T1RepoOwnrootsTrackedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RepoOwnrootsTrackedCheck', ['A src/cli/_D-RAG/drag-lint-project.json tracked', 'A src/delphi-plugin/_D-RAG/drag-lint-project.json tracked',
    'A tests/_D-RAG/drag-lint-project.json tracked', 'A tools/corpusscan/_D-RAG/drag-lint-project.json tracked', 'B0 CONTROL: the .dpr parses to members',
    'B1 CONTROL: the default root ["."] leaves members uncovered', 'B2 HEAD declaration has ownRoots', 'B3 every member covered',
    'C0 CONTROL: with ownRoots ["."] the U2 finding is dropped', 'C1 with the TRACKED declaration the U2 finding is reported']);
  TDUnitX.RegisterTestFixture(TDLT4fs9RepoOwnrootsTrackedTest);

end.

unit DLT.T4cs3.MarkerUnusedOptinGatedRules;

/// <summary>Twin of run_marker_unused_optin_gated_rules.ps1: a file-scoped `lint <file> --db` must not call a dl:ok marker unused when the marker rule is one that run never evaluates because TProjectLintRules.Run gates it on OptedIn: the rule ids are READ from the OptedIn(...) calls in src\lint\DRagLint.Lint.ProjectRules.pas (minus the LINT_FILE_OPTIN_ON ids read from DRagLint.CLI.pas, which per-file runs DO evaluate); no review-marker-unused for any gated id, the ON opt-in rules ARE judged per file, a self-assignment marker on an unrelated line IS reported unused per file, and lint-all still judges a uses-global-census marker.</summary>
/// <remarks>7 tests for the runner 13 checks (6 + n, n = 7 ON ids today): the runner emits one Check per LINT_FILE_OPTIN_ON id (the list is read from CLI.pas, so its length is data); the twin folds them into ONE test "the ON opt-in rules ARE judged per file (every id)" that fails when any id fails. Source files are read from the worktree (TDLPaths.Repo). Spawned hermetic index / lint / lint-all. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_unused_optin_gated_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3MarkerUnusedOptinGatedRulesTest = class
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
    procedure T1MarkerUnusedOptinGatedRulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_IDS = 'OptedIn-gated ids found in ProjectRules.pas';
  ID_ON = 'LINT_FILE_OPTIN_ON found in CLI.pas';
  ID_INDEXED = 'fixture indexed';
  ID_NONE = 'no review-marker-unused for any OptedIn-gated rule';
  ID_ON_JUDGED_PRE = 'the ON opt-in rule ';
  ID_ON_JUDGED_SUF = ' IS judged per file (its marker reported unused)';
  ON_RULES: array[0..6] of string = ('discarded-effect-free-result', 'is-always-true', 'upcast-then-downcast', 'with-on-temporary', 'interface-holder-of-non-refcounted', 'argument-narrows', 'redundant-cast');
  ID_PLANTED = 'review-marker-unused fires on uMark.pas:2';
  ID_CENSUS = 'lint-all reports the uses-global-census marker unused';
  MIN_GATED_IDS = 8;
  MARK_TAIL = ' -- REVIEWED 2026-10-25: fixture, marker for a rule this run never evaluates';
  ON_TAIL = ' -- REVIEWED 2026-10-27: fixture, an ON rule this run DOES evaluate';

/// <summary>Sorted unique rule ids captured by group 1 of a pattern.</summary>
function Ids(const pText, pPattern: string): TStringList;
begin
  Result:= TStringList.Create;
  Result.Sorted:= True;
  Result.Duplicates:= dupIgnore;
  for var M: TMatch in TRegEx.Matches(pText, pPattern) do
    Result.Add(M.Groups[1].Value);
end;

procedure TDLT4cs3MarkerUnusedOptinGatedRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  TDLProcess.PlainDefaults:= True; { the subject is what a run without --enable judges }
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3optin');
  var Gated: TStringList:= nil;
  var OnIds: TStringList:= nil;
  try
    Gated:= Ids(TFile.ReadAllText(TDLPaths.Repo('src\lint\DRagLint.Lint.ProjectRules.pas')), '(?:OptedIn|DueOpt)\(''([a-z-]+)''\)');
    FRec.Add(ID_IDS, Gated.Count >= MIN_GATED_IDS, 'count=' + IntToStr(Gated.Count));
    var Cli: string:= TDLPaths.CliSource;
    var OnDecl: TMatch:= TRegEx.Match(Cli, 'LINT_FILE_OPTIN_ON\s*:\s*array\[[^\]]*\]\s*of\s*string\s*=\s*\(([^)]*)\)');
    OnIds:= Ids(OnDecl.Groups[1].Value, '''([a-z-]+)''');
    var OnSet: TStringList:= TStringList.Create;
    try
      OnSet.Sorted:= True;
      OnSet.AddStrings(ON_RULES);
      FRec.Add(ID_ON, (OnIds.Count >= 1) and (OnIds.CommaText = OnSet.CommaText), 'ids=' + OnIds.CommaText + ' registered=' + OnSet.CommaText);
    finally
      OnSet.Free;
    end;
    var Use: TStringList:= TStringList.Create;
    try
      for var G: string in Gated do
        if OnIds.IndexOf(G) < 0 then
          Use.Add(G);
      var Src: string:= Fx.P('src');
      TDirectory.CreateDirectory(Src);
      var Pas: string:= Src + '\uMark.pas';
      var Db: string:= Fx.P('probe.sqlite');
      var Body: TStringList:= TStringList.Create;
      try
        Body.AddStrings(['unit uMark;', '', 'interface', '', 'implementation', '', 'procedure Plain;', 'begin', 'end;', '']);
        for var Id: string in Use do
          Body.Add('// dl:ok ' + Id + MARK_TAIL);
        Body.AddStrings(['', 'end.']);
        TFile.WriteAllLines(Pas, Body.ToStringArray, TEncoding.ASCII);
      finally
        Body.Free;
      end;
      FRec.Add(ID_INDEXED, TT4cs3.Eng(Fx, ['index', Src, '--db', Db]).ExitCode = 0);
      var R: string:= TT4cs3.Eng(Fx, ['lint', Pas, '--db', Db]).StdOut;
      var Bad: Integer:= 0;
      for var L: string in R.Split([#10]) do
        if L.Contains('review-marker-unused') then
          Inc(Bad);
      FRec.Add(ID_NONE, Bad = 0, 'unused findings=' + IntToStr(Bad));
      var P0: TArray<string>:= TFile.ReadAllLines(Pas);
      var WithOn: TArray<string>:= Copy(P0, 0, Length(P0) - 2);
      for var Id: string in OnIds do
        WithOn:= WithOn + ['// dl:ok ' + Id + ON_TAIL];
      WithOn:= WithOn + Copy(P0, Length(P0) - 2, 2);
      TFile.WriteAllLines(Pas, WithOn, TEncoding.ASCII);
      R:= TT4cs3.Eng(Fx, ['lint', Pas, '--db', Db]).StdOut;
      for var Id: string in ON_RULES do
        FRec.Add(ID_ON_JUDGED_PRE + Id + ID_ON_JUDGED_SUF, TT4cs3.Rx(R, 'review-marker-unused: dl:ok marker for "' + Id + '"'));
      TFile.WriteAllLines(Pas, P0, TEncoding.ASCII);
      var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
      Lines[1]:= Lines[1] + '  // dl:ok self-assignment -- planted on an unrelated line';
      TFile.WriteAllLines(Pas, Lines, TEncoding.ASCII);
      R:= TT4cs3.Eng(Fx, ['lint', Pas, '--db', Db]).StdOut;
      FRec.Add(ID_PLANTED, TT4cs3.Rx(R, 'uMark\.pas:2:.*review-marker-unused'), R);
      var All: string:= TT4cs3.Eng(Fx, ['lint-all', '--output', Fx.P('lintall.txt'), '--db', Db]).Both;
      var Census: Integer:= 0;
      for var L: string in All.Split([#10]) do
        if L.Contains('review-marker-unused') and L.Contains('uses-global-census') then
          Inc(Census);
      FRec.Add(ID_CENSUS, Census >= 1, 'census findings=' + IntToStr(Census));
    finally
      Use.Free;
    end;
  finally
    OnIds.Free;
    Gated.Free;
    Fx.Free;
    TDLProcess.PlainDefaults:= False;
  end;
end;

procedure TDLT4cs3MarkerUnusedOptinGatedRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3MarkerUnusedOptinGatedRulesTest.T1MarkerUnusedOptinGatedRulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerUnusedOptinGatedRulesCheck', [
    ID_IDS,
    ID_ON,
    ID_INDEXED,
    ID_NONE,
    ID_ON_JUDGED_PRE + 'discarded-effect-free-result' + ID_ON_JUDGED_SUF,
    ID_ON_JUDGED_PRE + 'is-always-true' + ID_ON_JUDGED_SUF,
    ID_ON_JUDGED_PRE + 'upcast-then-downcast' + ID_ON_JUDGED_SUF,
    ID_ON_JUDGED_PRE + 'with-on-temporary' + ID_ON_JUDGED_SUF,
    ID_ON_JUDGED_PRE + 'interface-holder-of-non-refcounted' + ID_ON_JUDGED_SUF,
    ID_ON_JUDGED_PRE + 'argument-narrows' + ID_ON_JUDGED_SUF,
    ID_ON_JUDGED_PRE + 'redundant-cast' + ID_ON_JUDGED_SUF,
    ID_PLANTED,
    ID_CENSUS]);
  TDUnitX.RegisterTestFixture(TDLT4cs3MarkerUnusedOptinGatedRulesTest);

end.
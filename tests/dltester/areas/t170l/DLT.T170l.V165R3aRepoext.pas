unit DLT.T170l.V165R3aRepoext;

// positive-control: repo-derived-field-editable
// positive-control: repo-handler-orphan

/// <summary>Twin of run_v165_R3a_repoext.ps1 (1.65 lane R3a REPO-EXT) on tests\fixtures\repo-ext\form1: repo-derived-field-editable fires on the four
/// editable derived grid columns and repo-handler-orphan on the five orphan handlers while every CONTROL stays silent (T1); without the DL_EXCEPTIONS row
/// the NAME6 binding fires (P1); --rule narrows to one rule (P2, P3); no repository configured is silent (P4).</summary>
/// <remarks>All 6 checks of the runner, one test case each (the ids are the runner's messages). The rules run through tests\V165RepoExtTests.exe and the
/// repository is built by tests\V164RepoFactsTests.exe (both built by build\_build_v16*_tests_local.bat / tests\battery.bat prepare); a missing exe fails the test, as the
/// runner's exit 2. PATH carries the engine folder so the test exes find sqlite3.dll. Only a scratch folder is written. Category t170l.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v165_R3a_repoext.ps1 twin.</summary>
  [TestFixture]
  [Category('t170l')]
  TDLT170lV165R3aRepoextTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V165R3aRepoextCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CEd = 'repo-derived-field-editable';
  COrph = 'repo-handler-orphan';

/// <summary>One indexed copy of the fixture: the folder, its DB and the index exit code.</summary>
type
  TCase = record
    Dir: string;
    Db: string;
    Rc: Integer;
  end;

/// <summary>Runs a test exe with the engine folder first on PATH (sqlite3.dll), the runner's $env:PATH change.</summary>
function RunTool(const pTool: string; const pArgs: array of string): TDLProcResult;
begin
  var OldPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('PATH', PChar(string.Join(';', [ExtractFileDir(TT3.Exe), OldPath])));
  try
    Result:= TDLProcess.Run(pTool, pArgs, '', CTimeoutMs);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
  end;
end;

/// <summary>Copies the fixture, indexes it and, with a repository, writes the project config and builds the repository (the runner's NewCase).</summary>
function NewCase(pFx: TC4Fx; const pName: string; pWithRepo: Boolean; const pDropSpec, pFacts: string): TCase;
begin
  pFx.CopyFixture('tests\fixtures\repo-ext\form1', pName);
  Result.Dir:= pFx.P(pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  if pDropSpec <> '' then
  begin
    var Kept: TStringList:= TStringList.Create;
    try
      for var L: string in TFile.ReadAllLines(TPath.Combine(Result.Dir, 'repo.spec'), TEncoding.ASCII) do
        if not TRegEx.IsMatch(L, pDropSpec) then
          Kept.Add(L);
      Kept.SaveToFile(TPath.Combine(Result.Dir, 'repo.spec'), TEncoding.ASCII);
    finally
      Kept.Free;
    end;
  end;
  Result.Rc:= TTwinKit.Eng(pFx, ['index', Result.Dir, '--db', Result.Db]).ExitCode;
  if pWithRepo then
  begin
    TDirectory.CreateDirectory(TPath.Combine(Result.Dir, '_D-RAG'));
    TFile.WriteAllText(TPath.Combine(Result.Dir, '_D-RAG\drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }', TEncoding.ASCII);
    RunTool(pFacts, ['build-repo', TPath.Combine(Result.Dir, 'repo.dlrepo'), TPath.Combine(Result.Dir, 'repo.spec')]);
  end;
end;

/// <summary>Findings of the rules exe as sorted 'rule|component|prop' keys; an error line answers a single ERROR key (the runner's Found).</summary>
function Found(const pRules: string; const pCase: TCase; const pExtra: array of string): TArray<string>;
begin
  var Dfm: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pCase.Dir, 'uExt.dfm'), TEncoding.ASCII);
  var Args: TArray<string>:= ['lint', pCase.Db, '--project', TPath.Combine(pCase.Dir, 'RepoExt.dproj')];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLProcResult:= RunTool(pRules, Args);
  var Lines: TArray<string>:= R.Both.Replace(#13#10, #10).Split([#10]);
  var Errs: TArray<string>:= nil;
  for var L: string in Lines do
    if L.StartsWith('error'#9) then
      Errs:= Errs + [L];
  if Length(Errs) > 0 then
  begin
    Result:= ['ERROR: ' + string.Join(' / ', Errs)];
    Exit;
  end;
  var Keys: TList<string>:= TList<string>.Create;
  try
    for var L: string in Lines do
      if L.StartsWith('finding'#9) then
      begin
        var F: TArray<string>:= L.Split([#9]);
        var Line: Integer:= StrToInt(F[3]);
        var Comp: string:= '';
        var Prop: string:= '';
        var M: TMatch:= TRegEx.Match(Dfm[Line - 1], '^\s*object (\w+):');
        if M.Success then
          Comp:= M.Groups[1].Value
        else
        begin
          var Pm: TMatch:= TRegEx.Match(Dfm[Line - 1], '^\s*([\w.]+) =');
          if Pm.Success then
            Prop:= Pm.Groups[1].Value;
          for var I: Integer:= Line - 1 downto 0 do
          begin
            var Om: TMatch:= TRegEx.Match(Dfm[I], '^\s*object (\w+):');
            if Om.Success then
            begin
              Comp:= Om.Groups[1].Value;
              Break;
            end;
          end;
        end;
        Keys.Add(F[1] + '|' + Comp + '|' + Prop);
      end;
    Keys.Sort(TStringComparer.Ordinal);
    Result:= Keys.ToArray;
  finally
    Keys.Free;
  end;
end;

/// <summary>The runner's Same: the sorted lists are equal, case-sensitively.</summary>
function Same(const pGot, pWant: TArray<string>): Boolean;
begin
  var G: TList<string>:= TList<string>.Create;
  var W: TList<string>:= TList<string>.Create;
  try
    G.AddRange(pGot);
    W.AddRange(pWant);
    G.Sort(TStringComparer.Ordinal);
    W.Sort(TStringComparer.Ordinal);
    Result:= string.Join(';', G.ToArray) = string.Join(';', W.ToArray);
  finally
    W.Free;
    G.Free;
  end;
end;

/// <summary>The wanted keys that start with a rule id.</summary>
function OfRule(const pAll: TArray<string>; const pRule: string): TArray<string>;
begin
  Result:= nil;
  for var K: string in pAll do
    if K.StartsWith(pRule) then
      Result:= Result + [K];
end;

procedure TDLT170lV165R3aRepoextTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1V165R3aRepoextCheck');
  var Rules: string:= TDLPaths.Repo('tests\V165RepoExtTests.exe');
  var Facts: string:= TDLPaths.Repo('tests\V164RepoFactsTests.exe');
  for var P: string in [Rules, Facts] do
    if not TFile.Exists(P) then
      raise EFileNotFoundException.Create('missing: ' + P + ' -- "tests\battery.bat prepare" builds it');
  var Fx: TC4Fx:= TC4Fx.Create('r3a');
  try
    var Expected: TArray<string>:= [CEd + '|colTotal|', CEd + '|colCust|', CEd + '|colSum|', CEd + '|colInt|', COrph + '|qryOrdNAME1|', COrph + '|qryOrdNAME5|',
      COrph + '|colDraw1|', COrph + '|qryOrdNAME3|OnGetText', COrph + '|colDisp1|OnGetDisplayText'];
    var T: TCase:= NewCase(Fx, 't', True, '', Facts);
    FRec.Add('T0 fixture indexed', T.Rc = 0, 'rc=' + IntToStr(T.Rc));
    var All: TArray<string>:= Found(Rules, T, []);
    FRec.Add('T1 exactly the 4 editable derived columns and the 5 orphans (every CONTROL silent)', Same(All, Expected), 'got [' + string.Join(' ; ', All) + ']');
    var P1: TCase:= NewCase(Fx, 'p1', True, 'DL_EXCEPTIONS', Facts);
    var Pe: TArray<string>:= Found(Rules, P1, []);
    FRec.Add('P1 without the DL_EXCEPTIONS row the NAME6 binding fires (the exception silenced it)', Same(Pe, Expected + [COrph + '|qryOrdNAME6|OnGetText']),
      'got [' + string.Join(' ; ', Pe) + ']');
    var Pn: TArray<string>:= Found(Rules, T, ['--rule', CEd]);
    FRec.Add('P2 --rule narrows to repo-derived-field-editable', Same(Pn, OfRule(Expected, CEd)), 'got [' + string.Join(' ; ', Pn) + ']');
    var Po: TArray<string>:= Found(Rules, T, ['--rule', COrph]);
    FRec.Add('P3 --rule narrows to repo-handler-orphan', Same(Po, OfRule(Expected, COrph)), 'got [' + string.Join(' ; ', Po) + ']');
    var P4: TCase:= NewCase(Fx, 'p4', False, '', Facts);
    var Pnr: TArray<string>:= Found(Rules, P4, []);
    FRec.Add('P4 no repository configured: silent', Length(Pnr) = 0, 'got [' + string.Join(' ; ', Pnr) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT170lV165R3aRepoextTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170lV165R3aRepoextTest.T1V165R3aRepoextCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V165R3aRepoextCheck', ['T0 fixture indexed', 'T1 exactly the 4 editable derived columns and the 5 orphans (every CONTROL silent)',
    'P1 without the DL_EXCEPTIONS row the NAME6 binding fires (the exception silenced it)', 'P2 --rule narrows to repo-derived-field-editable',
    'P3 --rule narrows to repo-handler-orphan', 'P4 no repository configured: silent']);
  TDUnitX.RegisterTestFixture(TDLT170lV165R3aRepoextTest);

end.
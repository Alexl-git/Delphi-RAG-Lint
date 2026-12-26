unit DLT.V240ps2405.V164R2Repolookup;

// positive-control: repo-lookup-keyfields-drift
// positive-control: repo-lookup-dataset-missing

/// <summary>Twin of run_v164_R2_repolookup.ps1 (1.64 lane R2 REPO-LOOKUP) on tests\fixtures\repo-lookup\form1: repo-lookup-keyfields-drift fires on the
/// three drifting lookup fields at the drifting property and repo-lookup-dataset-missing on qryOrdGONE while every CONTROL field stays silent (T1); without
/// the DL_EXCEPTIONS row EXC fires (P1); a declared dsGone silences the missing dataset (P2); --rule narrows to one rule (P3, P4); with the default config
/// both OFF rules stay uncomputed unless enabled or named by --rule (G1-G3); no repository configured is silent (P5).</summary>
/// <remarks>All 10 checks of the runner, one test case each (the ids are the runner's messages). The rules run through tests\V164RepoLookupTests.exe and the
/// repository is built by tests\V164RepoFactsTests.exe (both built by build\_build_v164_*_tests_local.bat / tests\battery.bat prepare); a missing exe fails the test,
/// as the runner's exit 2. PATH carries the engine folder so the test exes find sqlite3.dll. Only a scratch folder is written. Category v240ps2405.
/// The two positive-control markers above make this unit the own positive-control runner of both rules (t4ds4 fpc_ownrunner.txt).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v164_R2_repolookup.ps1 twin.</summary>
  [TestFixture]
  [Category('v240ps2405')]
  TDLV240ps2405V164R2RepolookupTest = class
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
    procedure T1V164R2RepolookupCheck(const pId: string);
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
  CDrift = 'repo-lookup-keyfields-drift';
  CMiss = 'repo-lookup-dataset-missing';
  CIds: array[0..9] of string = ('T0 fixture indexed', 'T1 exactly the 3 drifts and the missing dataset (every CONTROL field silent)',
    'P1 without the DL_EXCEPTIONS row the EXC drift fires (the exception silenced it)',
    'P2 with a dsGone component declared the missing-dataset finding is gone, the drifts stay', 'P3 --rule narrows to repo-lookup-dataset-missing',
    'P4 --rule narrows to repo-lookup-keyfields-drift', 'G1 default config: both rules OFF -> nothing computed, nothing reported',
    'G2 --enable repo-lookup-dataset-missing only: the drift rule stays uncomputed',
    'G3 --rule repo-lookup-keyfields-drift, default config: the named OFF rule is computed', 'P5 no repository configured: silent');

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

/// <summary>Copies the fixture (repo.spec minus the lines matching pDropSpec, uLook.dfm with pFrom replaced by pTo), indexes it and, with a repository,
/// writes the project config and builds the repository (the runner's NewCase).</summary>
function NewCase(pFx: TC4Fx; const pName: string; pWithRepo: Boolean; const pDropSpec, pFrom, pTo, pFacts: string): TCase;
begin
  pFx.CopyFixture('tests\fixtures\repo-lookup\form1', pName);
  Result.Dir:= pFx.P(pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  if pDropSpec <> '' then
  begin
    var Kept: TStringList:= TStringList.Create;
    try
      for var L: string in TFile.ReadAllLines(TPath.Combine(Result.Dir, 'repo.spec'), TEncoding.ASCII) do
        if not TRegEx.IsMatch(L, pDropSpec) then  // dl:ok regex-created-in-loop@3100 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
          Kept.Add(L);
      Kept.SaveToFile(TPath.Combine(Result.Dir, 'repo.spec'), TEncoding.ASCII);
    finally
      Kept.Free;
    end;
  end;
  if pFrom <> '' then
  begin
    var DfmPath: string:= TPath.Combine(Result.Dir, 'uLook.dfm');
    TFile.WriteAllText(DfmPath, TFile.ReadAllText(DfmPath, TEncoding.ASCII).Replace(pFrom, pTo), TEncoding.ASCII);
  end;
  Result.Rc:= TTwinKit.Eng(pFx, ['index', Result.Dir, '--db', Result.Db]).ExitCode;
  if pWithRepo then
  begin
    TDirectory.CreateDirectory(TPath.Combine(Result.Dir, '_D-RAG'));
    TFile.WriteAllText(TPath.Combine(Result.Dir, '_D-RAG\drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }', TEncoding.ASCII);
    RunTool(pFacts, ['build-repo', TPath.Combine(Result.Dir, 'repo.dlrepo'), TPath.Combine(Result.Dir, 'repo.spec')]);
  end;
end;

/// <summary>Findings of the rules exe as sorted 'rule|component|prop' keys; both rules --enable'd unless pDefaultConfig; an error line answers a single
/// ERROR key (the runner's Found).</summary>
function Found(const pRules: string; const pCase: TCase; const pExtra: array of string; pDefaultConfig: Boolean): TArray<string>;
begin
  var Dfm: TArray<string>:= TFile.ReadAllLines(TPath.Combine(pCase.Dir, 'uLook.dfm'), TEncoding.ASCII);
  var Args: TArray<string>:= ['lint', pCase.Db, '--project', TPath.Combine(pCase.Dir, 'RepoLook.dproj')];
  if not pDefaultConfig then
    Args:= Args + ['--enable', CDrift, '--enable', CMiss];  // dl:ok duplicate-code@7cef -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the argument-building block mirrors the sibling repo runner twin (t170l V165R3aRepoext) one to one; a shared helper would couple two areas fixtures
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
        var M: TMatch:= TRegEx.Match(Dfm[Line - 1], '^\s*object (\w+):');  // dl:ok regex-created-in-loop@28ce -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
        if M.Success then
          Comp:= M.Groups[1].Value
        else
        begin
          var Pm: TMatch:= TRegEx.Match(Dfm[Line - 1], '^\s*([\w.]+) =');  // dl:ok regex-created-in-loop@03ca -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
          if Pm.Success then
            Prop:= Pm.Groups[1].Value;
          for var I: Integer:= Line - 1 downto 0 do
          begin
            var Om: TMatch:= TRegEx.Match(Dfm[I], '^\s*object (\w+):');  // dl:ok regex-created-in-loop@121d -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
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

/// <summary>The wanted keys that start (pKeep) or do not start (not pKeep) with a rule id.</summary>
function OfRule(const pAll: TArray<string>; const pRule: string; pKeep: Boolean): TArray<string>;
begin
  Result:= nil;
  for var K: string in pAll do
    if K.StartsWith(pRule) = pKeep then
      Result:= Result + [K];
end;

/// <summary>'got [a ; b]', the runner's detail text.</summary>
function Got(const pKeys: TArray<string>): string;
begin
  Result:= 'got [' + string.Join(' ; ', pKeys) + ']';
end;

procedure TDLV240ps2405V164R2RepolookupTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1V164R2RepolookupCheck');
  var Rules: string:= TDLPaths.Repo('tests\V164RepoLookupTests.exe');
  var Facts: string:= TDLPaths.Repo('tests\V164RepoFactsTests.exe');
  for var P: string in [Rules, Facts] do
    if not TFile.Exists(P) then
      raise EFileNotFoundException.Create('missing: ' + P + ' -- "tests\battery.bat prepare" builds it');
  var Fx: TC4Fx:= TC4Fx.Create('r2');
  try
    var Expected: TArray<string>:= [CDrift + '|qryOrdSTATA|KeyFields', CDrift + '|qryOrdSTATB|LookupKeyFields', CDrift + '|qryOrdSTATC|LookupResultField',
      CMiss + '|qryOrdGONE|'];
    var T: TCase:= NewCase(Fx, 't', True, '', '', '', Facts);
    FRec.Add(CIds[0], T.Rc = 0, 'rc=' + IntToStr(T.Rc));
    var All: TArray<string>:= Found(Rules, T, [], False);
    FRec.Add(CIds[1], Same(All, Expected), Got(All));
    var P1: TCase:= NewCase(Fx, 'p1', True, 'DL_EXCEPTIONS', '', '', Facts);
    var Pe: TArray<string>:= Found(Rules, P1, [], False);
    FRec.Add(CIds[2], Same(Pe, Expected + [CDrift + '|qryOrdEXC|KeyFields']), Got(Pe));
    var P2: TCase:= NewCase(Fx, 'p2', True, '', '  object qryStat: TFDQuery'#13#10, '  object dsGone: TFDQuery'#13#10'  end'#13#10'  object qryStat: TFDQuery'#13#10,
      Facts);
    var Pg: TArray<string>:= Found(Rules, P2, [], False);
    FRec.Add(CIds[3], Same(Pg, OfRule(Expected, CMiss, False)), Got(Pg));
    var Pn: TArray<string>:= Found(Rules, T, ['--rule', CMiss], False);
    FRec.Add(CIds[4], Same(Pn, [CMiss + '|qryOrdGONE|']), Got(Pn));
    var Pd: TArray<string>:= Found(Rules, T, ['--rule', CDrift], False);
    FRec.Add(CIds[5], Same(Pd, OfRule(Expected, CDrift, True)), Got(Pd));
    var G1: TArray<string>:= Found(Rules, T, [], True);
    FRec.Add(CIds[6], Length(G1) = 0, Got(G1));
    var G2: TArray<string>:= Found(Rules, T, ['--enable', CMiss], True);
    FRec.Add(CIds[7], Same(G2, [CMiss + '|qryOrdGONE|']), Got(G2));
    var G3: TArray<string>:= Found(Rules, T, ['--rule', CDrift], True);
    FRec.Add(CIds[8], Same(G3, OfRule(Expected, CDrift, True)), Got(G3));
    var P5: TCase:= NewCase(Fx, 'p5', False, '', '', '', Facts);
    var Pnr: TArray<string>:= Found(Rules, P5, [], False);
    FRec.Add(CIds[9], Length(Pnr) = 0, Got(Pnr));
  finally
    Fx.Free;
  end;
end;

procedure TDLV240ps2405V164R2RepolookupTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV240ps2405V164R2RepolookupTest.T1V164R2RepolookupCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V164R2RepolookupCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLV240ps2405V164R2RepolookupTest);

end.

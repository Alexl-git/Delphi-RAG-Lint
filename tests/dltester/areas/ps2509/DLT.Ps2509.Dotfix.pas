unit DLT.Ps2509.Dotfix;

/// <summary>Twin of run_v167_DOTFIX.ps1 (1.67 DOTFIX): ONE lookup order for Graphviz dot.exe in the test helpers.</summary>
/// <remarks>Same checks as the runner, one test each (10): 'helper exists', H1 env wins, H2 an env naming a missing file falls through, H3 settings "dot" beats PATH, H4 PATH beats known folders, H5 a known folder beats GraphWiz, H6 GraphWiz newest version, H7 nothing found = empty, R1 no runner hard-codes the GraphWiz folder, R2 the Site2Depth twin SKIPs when DotExe is empty. The runner drove tests\autotest\lib\DotExe.ps1; the twin drives DLT.DotExe.DotExeWalk, the Delphi walk every twin uses, with the same hermetic inputs (a scratch folder of empty dot.exe files). Category ps2509.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_DOTFIX.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2509')]
  TDLPs2509DotfixTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every check once and records it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2509DotfixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.DotExe;

const
  ID_HELPER = 'helper exists';
  ID_H1 = 'H1 env wins';
  ID_H2 = 'H2 env naming a missing file falls through to settings';
  ID_H3 = 'H3 settings "dot" beats PATH';
  ID_H4 = 'H4 PATH beats known folders';
  ID_H5 = 'H5 known folder beats GraphWiz';
  ID_H6 = 'H6 GraphWiz newest version';
  ID_H7 = 'H7 nothing found -> empty';
  ID_R1 = 'R1 no runner hard-codes the GraphWiz folder';
  ID_R2 = 'R2 unfindable dot: the Site2Depth twin SKIPs (DotExe empty -> Assert.Pass SKIP: DotSkipReason)';
  DOT_HELPER_REL = 'tests\dltester\common\DLT.DotExe.pas';
  SITE2_TWIN_REL = 'tests\dltester\areas\t3s2\DLT.T3s2.Site2Depth.pas';
  RUNNERS_REL = 'tests\autotest';
  HARDCODED_NEEDLE = 'GraphWiz\Graphviz';
  SKIP_BRANCH_1 = 'if DotExe = '''' then';
  SKIP_BRANCH_2 = 'Assert.' + 'Pass(''SKIP: '' + DotSkipReason)'; { split: the skip-text guard of area hyg reads every Assert.Pass literal }

type
  /// <summary>The inputs of one walk, the runner's -EnvValue / -SettingsPath / -PathValue / -KnownDirs / -GraphWizRoots.</summary>
  TWalkInput = record
    Env: string;
    Settings: string;
    PathValue: string;
    Known: TArray<string>;
    Roots: TArray<string>;
    /// <summary>Runs the walk.</summary>
    /// <returns>The path found, or ''.</returns>
    function Walk: string;
  end;

function TWalkInput.Walk: string;
begin
  Result:= DotExeWalk(Env, Settings, PathValue, Known, Roots);
end;

/// <summary>The runner's Fake without a result: a folder holding an empty dot.exe.</summary>
/// <param name="pDir">The folder to create.</param>
procedure Touch(const pDir: string);
begin
  TDirectory.CreateDirectory(pDir);
  TFile.WriteAllText(TPath.Combine(pDir, 'dot.exe'), '');
end;

/// <summary>The runner's Fake: a folder holding an empty dot.exe.</summary>
/// <param name="pDir">The folder to create.</param>
/// <returns>The dot.exe path.</returns>
function Fake(const pDir: string): string;
begin
  Touch(pDir);
  Result:= TPath.Combine(pDir, 'dot.exe');
end;

/// <summary>The runner's R1: every runner script except the three that may name the folder.</summary>
/// <returns>The offending file:line list, '' when clean.</returns>
function HardCodedHits: string;
begin
  Result:= '';
  var Skip: TArray<string>:= ['run_v167_DOTFIX.ps1', 'run_v167_dot_default_guard.ps1', 'run_shipped_docs_private_paths_guard.ps1'];
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(RUNNERS_REL), '*.ps1') do
  begin
    var Name: string:= ExtractFileName(F);
    var Excluded: Boolean:= False;
    for var S: string in Skip do
    begin
      if SameText(S, Name) then
      begin
        Excluded:= True;
      end;
    end;
    if Excluded then
    begin
      Continue;
    end;
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Lines) do
    begin
      if Lines[I].ToLower.Contains(HARDCODED_NEEDLE.ToLower) then
      begin
        Result:= Result + (if Result = '' then '' else ', ') + Name + ':' + IntToStr(I + 1);
      end;
    end;
  end;
end;

procedure TDLPs2509DotfixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('ps2509dot');
  try
    FRec.Add(ID_HELPER, TFile.Exists(TDLPaths.Repo(DOT_HELPER_REL)), DOT_HELPER_REL);
    var None: string:= TPath.Combine(Work, 'none');
    var EnvDot: string:= Fake(TPath.Combine(Work, 'env'));
    var PathDot: string:= Fake(TPath.Combine(Work, 'path'));
    var PfDot: string:= Fake(TPath.Combine(Work, 'pf\Graphviz\bin'));
    var Gw: string:= TPath.Combine(Work, 'gw');
    Touch(TPath.Combine(Gw, 'Graphviz-15.0.0-win64\bin'));
    var GwNew: string:= Fake(TPath.Combine(Gw, 'Graphviz-16.1.0-win64\bin'));
    var SetDot: string:= Fake(TPath.Combine(Work, 'set'));
    var SetPath: string:= TPath.Combine(Work, 'settings.json');
    var Json: TJSONObject:= TJSONObject.Create;
    try
      Json.AddPair('dot', SetDot);
      TFile.WriteAllText(SetPath, Json.ToJSON);
    finally
      Json.Free;
    end;
    var A: TWalkInput;
    A.Env:= EnvDot;
    A.Settings:= SetPath;
    A.PathValue:= TPath.Combine(Work, 'path');
    A.Known:= [TPath.Combine(Work, 'pf\Graphviz\bin')];
    A.Roots:= [Gw];
    FRec.Add(ID_H1, SameText(A.Walk, EnvDot), A.Walk);
    A.Env:= TPath.Combine(Work, 'missing\dot.exe');
    FRec.Add(ID_H2, SameText(A.Walk, SetDot), A.Walk);
    A.Env:= '';
    FRec.Add(ID_H3, SameText(A.Walk, SetDot), A.Walk);
    A.Settings:= None;
    FRec.Add(ID_H4, SameText(A.Walk, PathDot), A.Walk);
    A.PathValue:= '';
    FRec.Add(ID_H5, SameText(A.Walk, PfDot), A.Walk);
    A.Known:= [];
    FRec.Add(ID_H6, SameText(A.Walk, GwNew), A.Walk);
    var Base: TWalkInput;
    Base.Settings:= None;
    FRec.Add(ID_H7, Base.Walk = '', Base.Walk);
    var Hits: string:= HardCodedHits;
    FRec.Add(ID_R1, Hits = '', Hits);
    var Twin: string:= TFile.ReadAllText(TDLPaths.Repo(SITE2_TWIN_REL));
    FRec.Add(ID_R2, Twin.Contains(SKIP_BRANCH_1) and Twin.Contains(SKIP_BRANCH_2), SITE2_TWIN_REL);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2509DotfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2509DotfixTest.TPs2509DotfixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2509DotfixCheck', [ID_HELPER, ID_H1, ID_H2, ID_H3, ID_H4, ID_H5, ID_H6, ID_H7, ID_R1, ID_R2]);
  TDUnitX.RegisterTestFixture(TDLPs2509DotfixTest);

end.

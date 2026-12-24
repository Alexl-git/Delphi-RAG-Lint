unit DLT.Ps2513.LintDependentProject;

/// <summary>Twin of run_lint_dependent_project_not_recompiled.ps1 (R2's guard for the dependent-project-not-recompiled rule): a unit marked `dl:shared` is compiled by three fixture projects; ProjB is really compiled (refresh-findings stamps it), ProjC never is, then the shared unit is edited WITHOUT reindexing ProjA. The rule must fire for ProjB against the CURRENT DISK mtime, stay silent for ProjC (a NULL stamp is not stale), be ON by default, and clear once ProjB is reindexed and rebuilt.</summary>
/// <remarks>Same checks as the runner, 1:1 (8 tests). The runner SKIPs (exit 0) when dcc32 is missing or refresh-findings stamped nothing; a skipped check is not a pass, so the twin FAILS every check from the one it could not reach. The fixture projects are REAL msbuild projects (they import CodeGear.Delphi.Targets; the runner's targetless .dproj could not build, so it always SKIPped on 13.2 with stamped=0). The fixture manifest is the runner's: its own drag-lint.json-shaped file passed through --config, three sections, one DB per project folder (_D-RAG\base.sqlite). The engine is always SPAWNED (refresh-findings runs the compiler). Category ps2513.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_dependent_project_not_recompiled.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2513')]
  TDLPs2513LintDependentProjectTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the fixture and runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2513DependentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths;

const
  ID_INDEXED = 'all three fixture projects indexed';
  ID_STAMP = 'the fixture reached the state under test (ProjB carries a stamp)';
  ID_CONTROL = 'CONTROL a stamped fixture produces at least one row';
  ID_POS = 'POS a project that compiled BEFORE the edit is reported';
  ID_POS_DISK = 'POS it fires against the CURRENT DISK mtime, with A''s index deliberately stale';
  ID_NEG = 'NEG a NULL stamp (never compiled) is SILENT, not stale';
  ID_DEFAULT = 'the rule is ON by default -- no --enable needed (owner ruling 2026-09-14)';
  ID_CLEARS = 'the finding CLEARS once that project is rebuilt';
  RULE = 'dependent-project-not-recompiled';
  EDIT_GAP_MS = 2000;
  TIMEOUT_MS = 300000;
  TAIL_CHARS = 300;
  EXIT_OK = 0;

function Ids: TArray<string>;
begin
  Result:= [ID_INDEXED, ID_STAMP, ID_CONTROL, ID_POS, ID_POS_DISK, ID_NEG, ID_DEFAULT, ID_CLEARS];
end;

{ The shared unit with Answer = pN; the dl:shared marker names the three projects. }
procedure WriteShared(const pWork: string; pN: Integer);
begin
  TFile.WriteAllText(TPath.Combine(pWork, 'SharedThing.pas'),
    'unit SharedThing;   // dl:shared ProjA, ProjB, ProjC'#13#10#13#10 +
    'interface'#13#10#13#10 +
    'function Answer: Integer;'#13#10#13#10 +
    'implementation'#13#10#13#10 +
    'function Answer: Integer;'#13#10'begin'#13#10'  Result:= ' + IntToStr(pN) + ';'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ASCII);
end;

procedure WriteProject(const pWork, pName: string);
begin
  TFile.WriteAllText(TPath.Combine(pWork, pName + '.dpr'),
    'program ' + pName + ';'#13#10'{$APPTYPE CONSOLE}'#13#10'uses'#13#10'  SharedThing in ''SharedThing.pas'';'#13#10 +
    'begin'#13#10'  Writeln(Answer);'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pWork, pName + '.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><MainSource>' + pName + '.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config><Platform Condition="''$(Platform)''==''''">Win32</Platform>' +
    '<DCC_ExeOutput>.\out</DCC_ExeOutput><DCC_DcuOutput>.\out</DCC_DcuOutput></PropertyGroup>'#13#10 +
    '  <ItemGroup><DCCReference Include="SharedThing.pas"/></ItemGroup>'#13#10 +
    '  <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists(''$(BDS)\Bin\CodeGear.Delphi.Targets'')"/>'#13#10 +
    '</Project>'#13#10, TEncoding.ASCII);
end;

{ The manifest the runner writes: three sections, no "db" key (a project's DB is derived). }
procedure WriteManifest(const pFile, pWork: string);
begin
  var Esc: string:= pWork.Replace('\', '\\');
  TFile.WriteAllText(pFile,
    '{'#13#10 +
    '  "settings": { "defaultPlatform": "Win32", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },'#13#10 +
    '  "indexes": {'#13#10 +
    '    "sections": ['#13#10 +
    '      { "name": "ProjA", "include": ["' + Esc + '\\ProjA.dproj"] },'#13#10 +
    '      { "name": "ProjB", "include": ["' + Esc + '\\ProjB.dproj"] },'#13#10 +
    '      { "name": "ProjC", "include": ["' + Esc + '\\ProjC.dproj"] }'#13#10 +
    '    ]'#13#10 +
    '  }'#13#10 +
    '}'#13#10, TEncoding.ASCII);
end;

{ One spawned engine call in the fixture folder. }
function Engine(const pWork: string; const pArgs: array of string): TDLProcResult;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
  begin
    raise EFileNotFoundException.Create('no engine exe: set DLTESTER_ENGINE_EXE');
  end;
  Result:= TDLProcess.Run(Exe, pArgs, pWork, TIMEOUT_MS);
end;

{ The lint-all lines (stdout only) that carry the rule id; pOnly filters to a project name when not empty. }
function RuleRows(const pOut, pOnly: string): TArray<string>;
begin
  Result:= [];
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
  begin
    if L.Contains(RULE) and ((pOnly = '') or L.Contains(pOnly)) then
    begin
      Result:= Result + [L];
    end;
  end;
end;

function CountOf(const pRows: TArray<string>; const pProj: string): Integer;
begin
  Result:= 0;
  for var L: string in pRows do
  begin
    if L.Contains(pProj) then
    begin
      Inc(Result);
    end;
  end;
end;

function StampedOf(const pJson: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pJson, '"stamped"\s*:\s*(\d+)');
  Result:= (if M.Success then StrToIntDef(M.Groups[1].Value, 0) else 0);
end;

procedure TDLPs2513LintDependentProjectTest.SetupFixture;
const
  PROJECTS: array[0..2] of string = ('ProjA', 'ProjB', 'ProjC');
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2513dep');
  try
    var Work: string:= Fx.Work;
    WriteShared(Work, 1);
    for var P: string in PROJECTS do
    begin
      WriteProject(Work, P);
    end;
    var Cfg: string:= TPath.Combine(Work, 'manifest.drag-lint.json');
    WriteManifest(Cfg, Work);
    var IdxExit: Integer:= Engine(Work, ['index', '--all', '--config', Cfg, '--jobs', '1']).ExitCode;
    var DbA: string:= TPath.Combine(Work, '_D-RAG\ProjA.sqlite');
    var DbB: string:= TPath.Combine(Work, '_D-RAG\ProjB.sqlite');
    FRec.Add(ID_INDEXED, TFile.Exists(DbA) and TFile.Exists(DbB) and TFile.Exists(TPath.Combine(Work, '_D-RAG\ProjC.sqlite')), Work + '; index exit ' + IntToStr(IdxExit));
    var Rf: TDLProcResult:= Engine(Work, ['refresh-findings', '--project', TPath.Combine(Work, 'ProjB.dproj'), '--db', DbB, '--json']);
    var Stamped: Integer:= StampedOf(Rf.Both);
    FRec.Add(ID_STAMP, Stamped >= 1, 'stamped=' + IntToStr(Stamped) + ' (the runner SKIPs here; a skip is not a pass): ' + Copy(Rf.Both, 1, TAIL_CHARS));
    if Stamped < 1 then
    begin
      for var Id: string in [ID_CONTROL, ID_POS, ID_POS_DISK, ID_NEG, ID_DEFAULT, ID_CLEARS] do
      begin
        FRec.Add(Id, False, 'not reached: the fixture never reached the state under test');
      end;
      Exit;
    end;
    Sleep(EDIT_GAP_MS);
    WriteShared(Work, 2);   // the edit: disk mtime moves past ProjB's stamp; ProjA is deliberately NOT reindexed
    var Out1: string:= Engine(Work, ['lint-all', '--db', DbA, '--config', Cfg, '--quiet', '--enable', RULE]).StdOut;
    var Rows: TArray<string>:= RuleRows(Out1, '');
    FRec.Add(ID_CONTROL, Length(Rows) >= 1, 'rows: ' + IntToStr(Length(Rows)));
    FRec.Add(ID_POS, CountOf(Rows, 'ProjB') >= 1, 'rows: ' + IntToStr(Length(Rows)));
    FRec.Add(ID_POS_DISK, CountOf(Rows, 'ProjB') >= 1, 'comparing the STORED mtime would call a just-edited file current');
    FRec.Add(ID_NEG, CountOf(Rows, 'ProjC') = 0, 'a fresh checkout would flood with findings about work nobody has done');
    var RowsDef: TArray<string>:= RuleRows(Engine(Work, ['lint-all', '--db', DbA, '--config', Cfg, '--quiet']).StdOut, 'ProjB');
    FRec.Add(ID_DEFAULT, Length(RowsDef) >= 1, 'all THREE gates must agree: catalog default_enabled, the print filter, ShouldKeep(id, ADefaultDisabled=False)');
    // Rebuild ProjB: reindex first (refresh-findings reads the STORED mtime), then re-stamp.
    var Idx2: Integer:= Engine(Work, ['index', '--all', '--config', Cfg, '--only', 'ProjB', '--jobs', '1']).ExitCode;
    var Rf2: Integer:= Engine(Work, ['refresh-findings', '--project', TPath.Combine(Work, 'ProjB.dproj'), '--db', DbB]).ExitCode;
    var Rows2: TArray<string>:= RuleRows(Engine(Work, ['lint-all', '--db', DbA, '--config', Cfg, '--quiet', '--enable', RULE]).StdOut, 'ProjB');
    FRec.Add(ID_CLEARS, Length(Rows2) = 0, 'a finding that never clears is one people learn to ignore; rows: ' + IntToStr(Length(Rows2)) +
      '; reindex exit ' + IntToStr(Idx2) + ', refresh exit ' + IntToStr(Rf2) + ' (ok = ' + IntToStr(EXIT_OK) + ')');
  finally
    Fx.Free;
  end;
end;

procedure TDLPs2513LintDependentProjectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2513LintDependentProjectTest.TPs2513DependentCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2513DependentCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLPs2513LintDependentProjectTest);

end.

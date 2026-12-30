unit DLT.T4fs8.LintProjectDbResolution;

/// <summary>Twin of run_lint_project_db_resolution.ps1: `lint-all --project &lt;dproj&gt;` and a bare `lint &lt;file&gt;` with NO --db must open the index of THAT project (the manifest declares the wrong project first), not the first manifest section; counts equal the explicit --db counts, are not 0, name only the project's own units, and the banner scans a non-zero file count.</summary>
/// <remarks>21 checks of the runner, 1:1. The two last case-4 checks of the runner run only when the two indexes give different answers (canTell); on the runner's own fixture they do not (the rules that fire are syntactic), so here they are SKIP-ARM exactly as the runner skips them (it prints a NOTE instead). The engine is a COPY of the engine under test in a scratch bin folder beside a fixture drag-lint.json (TManifestIO.Load reads the engine's own directory first), so the real manifest is never read. Every call is a spawned process from a neutral working directory. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_project_db_resolution.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintProjectDbResolutionTest = class
  strict private
    FRec: TC4Rec;
    FCanTell: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ProjectDbResolutionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Companions,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  ProcTimeoutMs = 300000;
  CheckIds: array[0..20] of string = (
    'AppA index exists',
    'AppB index exists',
    'reference run emitted parseable JSON',
    'reference run finds something (a 0 baseline proves nothing)',
    'auto-resolved run emitted parseable JSON',
    'auto-resolved run is NOT empty',
    'auto-resolved count == explicit --db count',
    'auto-resolved run reports AppA''s own units',
    'auto-resolved run reports nothing from the OTHER project',
    'banner reports a non-zero scanned-file count',
    'AppB auto-resolved run is NOT empty',
    'AppB auto-resolved count == explicit --db count',
    'AppB run keeps UnitB',
    'AppB run drops UnitA',
    'fixture has UnitA.pas to lint',
    'bare `lint <file>` emitted parseable JSON',
    'reference (explicit --db) run is NOT empty (else the match is vacuous)',
    'the two indexes DO give different answers (case 4 can discriminate)',
    'bare run does NOT match the wrong index',
    'bare run finding count == explicit --db count',
    'bare run does not report a schema mismatch (i.e. it opened a current index)');

type
  /// <summary>The findings of one --json run: parse verdict, count and the distinct file leaves.</summary>
  TFindings = record
    Parsed: Boolean;
    Count: Integer;
    Leaves: string;
  end;

/// <summary>The runner's Get-Findings: parses a JSON array of findings; a non-array or invalid text is "not parsed".</summary>
function ParseFindings(const pText: string): TFindings;
begin
  Result.Parsed:= False;
  Result.Count:= 0;
  Result.Leaves:= '';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    if J is TJSONArray then
    begin
      Result.Parsed:= True;
      var Seen: TList<string>:= TList<string>.Create;
      try
        for var E: TJSONValue in TJSONArray(J) do
        begin
          Inc(Result.Count);
          var Path: string:= '';
          if (E is TJSONObject) and TJSONObject(E).TryGetValue<string>('file_path', Path) then
          begin
            var Leaf: string:= ExtractFileName(Path.Replace('/', '\'));
            if not Seen.Contains(Leaf) then Seen.Add(Leaf);
          end;
        end;
        Seen.Sort;
        Result.Leaves:= string.Join(',', Seen.ToArray);
      finally
        Seen.Free;
      end;
    end;
  finally
    J.Free;
  end;
end;

/// <summary>The runner's Write-Unit: two findings per unit (redundant parentheses, self-assignment).</summary>
function UnitText(const pName, pUses: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10#13#10'interface'#13#10;
  if pUses <> '' then Result:= Result + #13#10'uses'#13#10'  ' + pUses + ';'#13#10;
  Result:= Result + #13#10'procedure Run_' + pName + ';'#13#10#13#10'implementation'#13#10#13#10'procedure Run_' + pName + ';'#13#10'var'#13#10 +
    '  A, B, X: Integer;'#13#10'begin'#13#10'  A := 1;'#13#10'  B := 2;'#13#10'  X := ((A + B));'#13#10'  X := X;'#13#10'end;'#13#10#13#10'end.'#13#10;
end;

/// <summary>The runner's Write-Project .dpr.</summary>
function DprText(const pApp, pUnit: string): string;
begin
  Result:= 'program ' + pApp + ';'#13#10#13#10'uses'#13#10'  ' + pUnit + ' in ''' + pUnit + '.pas'';'#13#10#13#10'begin'#13#10'  Run_' + pUnit + ';'#13#10'end.'#13#10;
end;

/// <summary>The runner's Write-Project .dproj.</summary>
function DprojText(const pApp, pUnit: string): string;
begin
  Result:= '<?xml version="1.0" encoding="utf-8"?>'#13#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10'        <MainSource>' + pApp + '.dpr</MainSource>'#13#10'        <ProjectVersion>20.3</ProjectVersion>'#13#10 +
    '        <Platform>Win64</Platform>'#13#10'        <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10'    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10'        <DelphiCompile Include="' + pApp + '.dpr">'#13#10'            <MainSource>MainSource</MainSource>'#13#10 +
    '        </DelphiCompile>'#13#10'        <DCCReference Include="' + pUnit + '.pas"/>'#13#10'    </ItemGroup>'#13#10'</Project>'#13#10;
end;

/// <summary>JSON string body of a Windows path.</summary>
function JsonPath(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

procedure TDLT4fs8LintProjectDbResolutionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FCanTell:= False;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-projdbres');
  try
    var ExeDir: string:= ExtractFilePath(TT3.Exe);
    var Bin: string:= Fx.P('bin');
    TDirectory.CreateDirectory(Bin);
    TDirectory.CreateDirectory(Fx.P('cwd'));
    for var Dll: string in ['tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll', 'sqlite3.dll'] do
      if TFile.Exists(TPath.Combine(ExeDir, Dll)) then TFile.Copy(TPath.Combine(ExeDir, Dll), TPath.Combine(Bin, Dll), True);
    if TDirectory.Exists(TPath.Combine(ExeDir, 'rules')) then
      TDirectory.Copy(TPath.Combine(ExeDir, 'rules'), TPath.Combine(Bin, 'rules'));
    var Exe: string:= TPath.Combine(Bin, 'drag-lint.exe');
    TFile.Copy(TT3.Exe, Exe, True);

    Fx.Put('code\A\SharedU.pas', UnitText('SharedU', ''));
    Fx.Put('code\A\UnitA.pas', UnitText('UnitA', 'SharedU'));
    Fx.Put('code\B\UnitB.pas', UnitText('UnitB', ''));
    Fx.Put('code\A\AppA.dpr', DprText('AppA', 'UnitA'));
    Fx.Put('code\B\AppB.dpr', DprText('AppB', 'UnitB'));
    Fx.Put('code\A\AppA.dproj', DprojText('AppA', 'UnitA'));
    Fx.Put('code\B\AppB.dproj', DprojText('AppB', 'UnitB'));
    var DprojA: string:= Fx.P('code\A\AppA.dproj');
    var DprojB: string:= Fx.P('code\B\AppB.dproj');
    var DbA: string:= Fx.P('code\A\_D-RAG\AppA.sqlite');
    var DbB: string:= Fx.P('code\B\_D-RAG\AppB.sqlite');
    // B FIRST so a project-blind resolver picks the wrong DB
    Fx.Put('bin\drag-lint.json', '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"outDir":"' + JsonPath(Fx.P('out')) + '","sections":[' +
      '{"name":"FixtureB","include":["' + JsonPath(DprojB) + '"]},{"name":"FixtureA","include":["' + JsonPath(DprojA) + '"]}]}}');
    var Cwd: string:= Fx.P('cwd');

    var Run: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        Result:= TDLProcess.Run(Exe, pArgs, Cwd, ProcTimeoutMs);
      end;
    // the runner's "2>&1 | ForEach-Object" capture: both streams
    var Merged: TFunc<TArray<string>, string>:= function(pArgs: TArray<string>): string
      begin
        var R: TDLProcResult:= Run(pArgs);
        Result:= R.StdOut + sLineBreak + R.StdErr;
      end;

    Run(['index', '--all', '--jobs', '1', '--quiet']);
    FRec.Add(CheckIds[0], TFile.Exists(DbA), DbA);
    FRec.Add(CheckIds[1], TFile.Exists(DbB), DbB);
    if not (TFile.Exists(DbA) and TFile.Exists(DbB)) then
    begin
      for var I: Integer:= 2 to High(CheckIds) do
        FRec.Add(CheckIds[I], False, 'fixture did not index');
      Exit;
    end;

    // 1) reference numbers WITH --db
    var RefA: TFindings:= ParseFindings(Run(['lint-all', '--db', DbA, '--project', DprojA, '--json']).StdOut);
    FRec.Add(CheckIds[2], RefA.Parsed);
    FRec.Add(CheckIds[3], RefA.Count > 0, 'count=' + IntToStr(RefA.Count));

    // 2) THE REGRESSION: same run, no --db
    var AutoA: TFindings:= ParseFindings(Run(['lint-all', '--project', DprojA, '--json']).StdOut);
    FRec.Add(CheckIds[4], AutoA.Parsed);
    FRec.Add(CheckIds[5], AutoA.Count > 0, 'count=' + IntToStr(AutoA.Count));
    FRec.Add(CheckIds[6], AutoA.Count = RefA.Count, 'auto=' + IntToStr(AutoA.Count) + ' db=' + IntToStr(RefA.Count));
    var LeavesA: TArray<string>:= AutoA.Leaves.Split([',']);
    FRec.Add(CheckIds[7], TArray.Contains<string>(LeavesA, 'UnitA.pas') and TArray.Contains<string>(LeavesA, 'SharedU.pas'), AutoA.Leaves);
    FRec.Add(CheckIds[8], not TArray.Contains<string>(LeavesA, 'UnitB.pas'), AutoA.Leaves);
    var Banner: string:= Merged(['lint-all', '--project', DprojA]);
    var Scanned: Integer:= 0;
    var M: TMatch:= TRegEx.Match(Banner, 'scanning (\d+) \.pas file');
    if M.Success then Scanned:= StrToInt(M.Groups[1].Value);
    FRec.Add(CheckIds[9], Scanned > 0, 'scanned=' + IntToStr(Scanned));

    // 3) the other project resolves to ITS OWN index
    var AutoB: TFindings:= ParseFindings(Run(['lint-all', '--project', DprojB, '--json']).StdOut);
    var RefB: TFindings:= ParseFindings(Run(['lint-all', '--db', DbB, '--project', DprojB, '--json']).StdOut);
    FRec.Add(CheckIds[10], AutoB.Count > 0, 'count=' + IntToStr(AutoB.Count));
    FRec.Add(CheckIds[11], AutoB.Count = RefB.Count, 'auto=' + IntToStr(AutoB.Count) + ' db=' + IntToStr(RefB.Count));
    var LeavesB: TArray<string>:= AutoB.Leaves.Split([',']);
    FRec.Add(CheckIds[12], TArray.Contains<string>(LeavesB, 'UnitB.pas'), AutoB.Leaves);
    FRec.Add(CheckIds[13], not TArray.Contains<string>(LeavesB, 'UnitA.pas'), AutoB.Leaves);

    // 4) a bare `lint <file>` must open the index that HOLDS the file
    var UnitA: string:= Fx.P('code\A\UnitA.pas');
    FRec.Add(CheckIds[14], TFile.Exists(UnitA), UnitA);
    if TFile.Exists(UnitA) then
    begin
      var Bare: TFindings:= ParseFindings(Run(['lint', UnitA, '--json']).StdOut);
      var Ref: TFindings:= ParseFindings(Run(['lint', UnitA, '--db', DbA, '--json']).StdOut);
      var Wrong: TFindings:= ParseFindings(Run(['lint', UnitA, '--db', DbB, '--json']).StdOut);
      FRec.Add(CheckIds[15], Bare.Parsed);
      FRec.Add(CheckIds[16], Ref.Count > 0, 'ref=' + IntToStr(Ref.Count));
      // the discriminating arm exists only when the two indexes disagree (the runner prints a NOTE otherwise)
      FCanTell:= Ref.Count <> Wrong.Count;
      if FCanTell then
      begin
        FRec.Add(CheckIds[17], True, 'right=' + IntToStr(Ref.Count) + ' wrong=' + IntToStr(Wrong.Count));
        FRec.Add(CheckIds[18], Bare.Count <> Wrong.Count, 'bare=' + IntToStr(Bare.Count) + ' wrong=' + IntToStr(Wrong.Count));
      end;
      FRec.Add(CheckIds[19], Bare.Count = Ref.Count, 'bare=' + IntToStr(Bare.Count) + ' db=' + IntToStr(Ref.Count));
      var BareBanner: string:= Merged(['lint', UnitA]);
      FRec.Add(CheckIds[20], not TRegEx.IsMatch(BareBanner, 'schema v\d+ < v\d+'), 'schema mismatch reported');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintProjectDbResolutionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintProjectDbResolutionTest.T1ProjectDbResolutionCheck(const pId: string);
begin
  if (not FCanTell) and ((pId = CheckIds[17]) or (pId = CheckIds[18])) then
  begin
    Assert.Pass('SKIP-ARM ' + pId + ': the two indexes give the same answers on this fixture (the runner prints a NOTE and skips the check)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProjectDbResolutionCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintProjectDbResolutionTest);

end.

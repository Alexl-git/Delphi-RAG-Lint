unit DLT.T4cs7.V166SbomVex;

/// <summary>Twin of run_v166_SBOM_VEX.ps1 (SBOM-VEX, 1.66): `sbom --vex` states not_affected / code_not_reachable from the CALL GRAPH, not only from the absence of a name reference. A reference inside a library routine that nothing in the project reaches does not count; a reference in project code, outside any routine, in an initialization section, in a published or virtual routine does. Fixture tests\fixtures\sbom-vex-reach (never compiled); the positive control P1 makes project code call DeadHelper and Dead2, which flips 01 and 02 to in_triage while the closed cycle 03 stays not_affected.</summary>
/// <remarks>22 runner checks -> 22 tests, 1:1. Spawned engine; project and library fixtures are indexed into scratch DBs and passed as --db / --library-db (no real DB). The SCHEMA check builds the bundled CycloneDX 1.6 schema exactly as the runner does (spdx enum inlined, jsf signature ref replaced) and validates the document with pwsh Test-Json, the same validator the runner uses; the P1 copy of the project is edited in the scratch folder only. Category t4cs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_SBOM_VEX.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs7')]
  TDLT4cs7V166SbomVexTest = class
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
    procedure T4cs7SbomVexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_S1 = 'setup: project fixture indexed';
  ID_S2 = 'setup: library fixture indexed';
  ID_V1 = 'V exit 0';
  ID_V2 = 'V stdout parses as JSON';
  ID_V3 = 'V SCHEMA valid against the vendored CycloneDX 1.6 schema';
  ID_V4 = 'V one vulnerabilities entry per input row (9)';
  ID_V01 = 'V CVE-REACH-01 VulnDead, called only by DeadHelper which nothing calls: not_affected/code_not_reachable, the dead caller named';
  ID_V02 = 'V CVE-REACH-02 VulnDeep, Dead2 -> Dead1 -> VulnDeep, nothing calls Dead2: not_affected/code_not_reachable, the dead caller named';
  ID_V03 = 'V CVE-REACH-03 VulnCyc, called inside a cycle nothing outside enters: not_affected/code_not_reachable, the dead caller named';
  ID_V04 = 'V CVE-REACH-04 VulnLive, ReachMain -> LiveEntry -> Mid -> VulnLive: in_triage, the chain and the project site named';
  ID_V05 = 'V CVE-REACH-05 VulnPub, called by a published method: in_triage, says published';
  ID_V06 = 'V CVE-REACH-06 VulnVirt, called by a virtual method: in_triage, says virtual';
  ID_V07 = 'V CVE-REACH-07 VulnInit, called by the initialization section: in_triage, says initialization';
  ID_V08 = 'V CVE-REACH-08 VulnPtr, named in a unit-level const table: in_triage, says outside any routine';
  ID_V09 = 'V CVE-REACH-09 VulnExp, named in an exports clause: in_triage, says outside any routine';
  ID_V10 = 'V no verdict other than not_affected / in_triage is ever written';
  ID_V11 = 'V no build-machine path in the document';
  ID_P0 = 'P1 setup: ReachMain now calls DeadHelper and Dead2';
  ID_P1S = 'P1 setup: indexed';
  ID_P01 = 'P1 CVE-REACH-01 flips to in_triage, the ReachMain call site named';
  ID_P02 = 'P1 CVE-REACH-02 flips to in_triage, the ReachMain call site named';
  ID_P03 = 'P1 CVE-REACH-03 (the closed cycle) stays not_affected/code_not_reachable';
  NR = 'not_affected/code_not_reachable';
  IT = 'in_triage/';

/// <summary>The vulnerability entry with the given id; nil when absent.</summary>
function Vuln(pDoc: TJSONObject; const pId: string): TJSONObject;
begin
  Result:= nil;
  var A: TJSONArray:= pDoc.GetValue<TJSONArray>('vulnerabilities', nil);
  if A <> nil then
    for var E: TJSONValue in A do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('id', '') = pId) then
        Exit(TJSONObject(E));
end;

/// <summary>The runner's State: "state/justification" of an entry, or "&lt;none&gt;".</summary>
function State(pDoc: TJSONObject; const pId: string): string;
begin
  var V: TJSONObject:= Vuln(pDoc, pId);
  if V = nil then
    Exit('<none>');
  Result:= V.GetValue<string>('analysis.state', '') + '/' + V.GetValue<string>('analysis.justification', '');
end;

/// <summary>The runner's Detail: the analysis detail text of an entry.</summary>
function Detail(pDoc: TJSONObject; const pId: string): string;
begin
  var V: TJSONObject:= Vuln(pDoc, pId);
  Result:= (if V = nil then '' else V.GetValue<string>('analysis.detail', ''));
end;

/// <summary>One verdict check of the V block: the state and (when given) a pattern the detail must match.</summary>
function Verdict(pDoc: TJSONObject; const pId, pState: string; const pPatterns: array of string): Boolean;
begin
  Result:= State(pDoc, pId) = pState;
  for var P: string in pPatterns do
    Result:= Result and C4Rx(Detail(pDoc, pId), P);
end;

/// <summary>Builds the runner's bundled CycloneDX schema (spdx enum inlined, jsf signature ref replaced) next to the document and validates the document with pwsh Test-Json.</summary>
function SchemaValid(pFx: TC4Fx; const pJson: string): Boolean;
begin
  var Dir: string:= TDLPaths.Repo('tests\fixtures\sbom\schema');
  var Spdx: TJSONObject:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Dir, 'spdx.schema.json'))) as TJSONObject;
  var Enum: string;
  try
    Enum:= '"type": "string", "enum": ' + Spdx.GetValue<TJSONArray>('enum').ToJSON;
  finally
    Spdx.Free;
  end;
  var Text: string:= TFile.ReadAllText(TPath.Combine(Dir, 'bom-1.6.schema.json'));
  Text:= Text.Replace('"$ref": "spdx.schema.json"', Enum).Replace('"$ref": "jsf-0.82.schema.json#/definitions/signature"', '"type": "object"');
  var Bundle: string:= pFx.P('bom-1.6.bundled.schema.json');
  TFile.WriteAllText(Bundle, Text, TEncoding.UTF8);
  var Doc: string:= pFx.P('vex-out.json');
  TFile.WriteAllText(Doc, pJson, TEncoding.UTF8);
  var Cmd: string:= 'try { if (Test-Json -Json ([IO.File]::ReadAllText(''' + Doc + ''')) -SchemaFile ''' + Bundle + ''' -ErrorAction Stop) { exit 0 } else { exit 1 } } catch { Write-Output $_; exit 1 }';
  Result:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-Command', Cmd], pFx.Work).ExitCode = 0;
end;

procedure TDLT4cs7V166SbomVexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs7sbomvex');
  try
    Fx.CopyFixture('tests\fixtures\sbom-vex-reach', 'fix');
    var Fix: string:= Fx.P('fix');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var Dproj: string:= TPath.Combine(Fix, 'proj\app\ReachApp.dproj');
    var Vex: string:= TPath.Combine(Fix, 'vex.json');
    var R: TDLProcResult:= TT3.Go(Fx, ['index', TPath.Combine(Fix, 'proj'), '--db', ProjDb]);
    FRec.Add(ID_S1, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['index', TPath.Combine(Fix, 'libs'), '--db', LibDb]);
    FRec.Add(ID_S2, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));

    R:= TT3.Go(Fx, ['sbom', '--project', Dproj, '--db', ProjDb, '--library-db', LibDb, '--vex', Vex]);
    FRec.Add(ID_V1, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' ' + R.StdErr);
    var J: TJSONObject:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
    try
      FRec.Add(ID_V2, J <> nil, 'stdout does not parse');
      if J <> nil then
      begin
        FRec.Add(ID_V3, SchemaValid(Fx, R.StdOut), 'Test-Json rejected the document');
        var N: Integer:= (if J.GetValue<TJSONArray>('vulnerabilities', nil) = nil then 0 else J.GetValue<TJSONArray>('vulnerabilities').Count);
        FRec.Add(ID_V4, N = 9, IntToStr(N));  // dl:ok magic-literal@1c32 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        FRec.Add(ID_V01, Verdict(J, 'CVE-REACH-01', NR, ['DeadHelper']), State(J, 'CVE-REACH-01') + ' ' + Detail(J, 'CVE-REACH-01'));
        FRec.Add(ID_V02, Verdict(J, 'CVE-REACH-02', NR, ['Dead1']), State(J, 'CVE-REACH-02') + ' ' + Detail(J, 'CVE-REACH-02'));
        FRec.Add(ID_V03, Verdict(J, 'CVE-REACH-03', NR, ['CycA']), State(J, 'CVE-REACH-03') + ' ' + Detail(J, 'CVE-REACH-03'));
        FRec.Add(ID_V04, Verdict(J, 'CVE-REACH-04', IT, ['Mid', 'LiveEntry', 'ReachMain\.pas:\d+']), State(J, 'CVE-REACH-04') + ' ' + Detail(J, 'CVE-REACH-04'));
        FRec.Add(ID_V05, Verdict(J, 'CVE-REACH-05', IT, ['published']), State(J, 'CVE-REACH-05') + ' ' + Detail(J, 'CVE-REACH-05'));
        FRec.Add(ID_V06, Verdict(J, 'CVE-REACH-06', IT, ['virtual']), State(J, 'CVE-REACH-06') + ' ' + Detail(J, 'CVE-REACH-06'));
        FRec.Add(ID_V07, Verdict(J, 'CVE-REACH-07', IT, ['initialization']), State(J, 'CVE-REACH-07') + ' ' + Detail(J, 'CVE-REACH-07'));
        FRec.Add(ID_V08, Verdict(J, 'CVE-REACH-08', IT, ['outside any routine']), State(J, 'CVE-REACH-08') + ' ' + Detail(J, 'CVE-REACH-08'));
        FRec.Add(ID_V09, Verdict(J, 'CVE-REACH-09', IT, ['outside any routine']), State(J, 'CVE-REACH-09') + ' ' + Detail(J, 'CVE-REACH-09'));
        var Never: Integer:= 0;
        var A: TJSONArray:= J.GetValue<TJSONArray>('vulnerabilities', nil);
        if A <> nil then
          for var E: TJSONValue in A do
          begin
            var St: string:= E.GetValue<string>('analysis.state', '');
            if (St <> 'not_affected') and (St <> 'in_triage') then
              Inc(Never);
          end;
        FRec.Add(ID_V10, Never = 0, IntToStr(Never) + ' other verdicts');
        FRec.Add(ID_V11, not R.StdOut.ToLower.Contains(Fix.Replace('\', '\\').ToLower), 'the document names the fixture path');
      end;
    finally
      J.Free;
    end;

    // P1: project code calling DeadHelper and Dead2 makes 01 / 02 reachable
    var P1: string:= Fx.P('p1');
    TDirectory.CreateDirectory(TPath.Combine(P1, 'proj\app'));
    for var F: string in ['ReachApp.dproj', 'ReachApp.dpr', 'ReachMain.pas'] do
      TFile.Copy(TPath.Combine(Fix, 'proj\app\' + F), TPath.Combine(P1, 'proj\app\' + F), True);
    var Am: string:= TPath.Combine(P1, 'proj\app\ReachMain.pas');
    TFile.WriteAllText(Am, TFile.ReadAllText(Am).Replace('  LiveEntry;'#13#10, '  LiveEntry;'#13#10'  DeadHelper;'#13#10'  Dead2;'#13#10), TUTF8Encoding.Create(False));
    FRec.Add(ID_P0, TFile.ReadAllText(Am).Contains('Dead2;'), 'ReachMain.pas has no Dead2 call');
    var P1Db: string:= Fx.P('p1.sqlite');
    R:= TT3.Go(Fx, ['index', TPath.Combine(P1, 'proj'), '--db', P1Db]);
    FRec.Add(ID_P1S, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['sbom', '--project', TPath.Combine(P1, 'proj\app\ReachApp.dproj'), '--db', P1Db, '--library-db', LibDb, '--vex', Vex]);
    var J1: TJSONObject:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
    try
      if J1 <> nil then
      begin
        FRec.Add(ID_P01, Verdict(J1, 'CVE-REACH-01', IT, ['ReachMain\.pas:\d+']), State(J1, 'CVE-REACH-01') + ' ' + Detail(J1, 'CVE-REACH-01'));
        FRec.Add(ID_P02, Verdict(J1, 'CVE-REACH-02', IT, ['ReachMain\.pas:\d+']), State(J1, 'CVE-REACH-02') + ' ' + Detail(J1, 'CVE-REACH-02'));
        FRec.Add(ID_P03, State(J1, 'CVE-REACH-03') = NR, State(J1, 'CVE-REACH-03'));
      end
      else
      begin
        FRec.Add(ID_P01, False, 'P1 sbom output does not parse');
        FRec.Add(ID_P02, False, 'P1 sbom output does not parse');
        FRec.Add(ID_P03, False, 'P1 sbom output does not parse');
      end;
    finally
      J1.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs7V166SbomVexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs7V166SbomVexTest.T4cs7SbomVexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs7SbomVexCheck', [ID_S1, ID_S2, ID_V1, ID_V2, ID_V3, ID_V4, ID_V01, ID_V02, ID_V03, ID_V04, ID_V05, ID_V06, ID_V07, ID_V08, ID_V09, ID_V10, ID_V11, ID_P0, ID_P1S, ID_P01, ID_P02, ID_P03]);
  TDUnitX.RegisterTestFixture(TDLT4cs7V166SbomVexTest);

end.

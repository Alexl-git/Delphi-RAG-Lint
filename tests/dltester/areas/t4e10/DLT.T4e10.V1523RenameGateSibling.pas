unit DLT.T4e10.V1523RenameGateSibling;

/// <summary>Twin of run_v1523_RENAME_GATE_sibling.ps1: B24 (1.52.3), `rename --apply` in a unit a SIBLING project also compiles builds that sibling even when its index was never built (cases g1 refused + rolled back, g2 renamed, g3 --plan names B, g4 positive control).</summary>
/// <remarks>ENGDCC: the rename compile gate spawns msbuild, so every --apply runs inside one TT4eDcc.Slot. The engine is a COPY (exe, tree-sitter DLLs, casts.castlib, rules) in a scratch folder with its OWN drag-lint.json naming only the scratch projects; no real DB is read. rsvars missing -> the runner's SKIP (every check passes as SKIP). 9 checks -> 9 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_RENAME_GATE_sibling.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V1523RenameGateSiblingTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10RenameGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.Companions,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e10.Common;

const
  C_G1SETUP = 'g1 setup: B.sqlite does not exist';
  C_G3 = 'g3 --plan: exit 0, the also: line names B, nothing written';
  C_G1 = 'g1 B breaks after, A alone passes: [compile-error] naming B, exit 1';
  C_G1ROLL = 'g1 rolled back: sources byte-identical';
  C_G2EXIT = 'g2 apply: exit 0';
  C_G2REN = 'g2 renamed in uShared and uA';
  C_G2GATE = 'g2 the gate built both projects, naming B';
  C_G2NOTE = 'g2 a note says B has no index';
  C_G4 = 'g4 control: a unit only A compiles: renamed, exit 0, one project, B not named';
  ENGINE_FILES: array[0..4] of string = ('drag-lint.exe', 'sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll');
  BUILD_TIMEOUT_S = '600';

type
  /// The runner's script-level state (engine copy, work folder, lib DB, dproj template, last exit).
  TLab = class
  public
    Work: string;
    Eng: string;
    Exe: string;
    Lib: string;
    Template: string;
    LastExit: Integer;
    function Run(const pArgs: array of string; pGate: Boolean): string;
    procedure WriteProject(const pDir, pP, pGuid: string);
    function NewLab(const pName, pBBody: string): string;
    function Sources(const pRoot: string): string;
    function Apply(const pRoot, pQName, pTo: string): string;
  end;

function Ids: TArray<string>;
begin
  Result:= [C_G1SETUP, C_G3, C_G1, C_G1ROLL, C_G2EXIT, C_G2REN, C_G2GATE, C_G2NOTE, C_G4];
end;

function Join(const pLines: array of string): string;
begin
  Result:= string.Join(#13#10, pLines) + #13#10;
end;

function TLab.Run(const pArgs: array of string; pGate: Boolean): string;  // dl:ok boolean-flag-parameter@3b2f -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  var Held: IT4eSlot:= nil;  // dl:ok write-only-local@a59a -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin line mirrors the runner; reviewed 1:1 against it
  if pGate then
    Held:= TT4eDcc.Slot(False);
  var R: TDLProcResult:= TDLProcess.Run(Exe, pArgs, Work, T4E_BUILD_TIMEOUT_MS);
  Held:= nil;
  LastExit:= R.ExitCode;
  Result:= R.Both;
end;

procedure TLab.WriteProject(const pDir, pP, pGuid: string);
begin
  var X: string:= Template.Replace('PrecRen', pP).Replace('{6A1F3C52-91B7-4D3E-8E20-5C7A2B9D1E44}', '{' + pGuid + '}');
  X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnTypes\.pas"/>\r?\n', '');
  X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnUse\.pas"/>\r?\n', '');
  X:= X.Replace('<DelphiCompile ', '<DCCReference Include="..\shared\uShared.pas"/>'#13#10'        <DCCReference Include="u' + pP +
    '.pas"/>'#13#10'        <DelphiCompile ');
  TFile.WriteAllText(TPath.Combine(pDir, pP + '.dproj'), X, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pDir, pP + '.dpr'), Join(['program ' + pP + ';', '', '{$APPTYPE CONSOLE}', '', 'uses',
    '  uShared in ''..\shared\uShared.pas'',', '  u' + pP + ' in ''u' + pP + '.pas'';', '', 'begin', '  Writeln(u' + pP + '.Get);',
    'end.']), TEncoding.ASCII);
end;

function UnitUser(const pName, pBody: string; pOnlyA: Boolean): string;
begin
  Result:= Join(['unit ' + pName + ';', '', 'interface', '', 'function Get: Integer;', '', 'implementation', '', 'uses',
    (if pOnlyA then '  uShared, uOnlyA;' else '  uShared;'), '', 'function Get: Integer;', 'var', '  S: TShared;', 'begin',
    '  S:= TShared.Create;', pBody, '  S.Free;', 'end;', '', 'end.']);
end;

function TLab.NewLab(const pName, pBBody: string): string;
begin
  var Root: string:= TPath.Combine(Work, pName);
  for var D: string in ['shared', 'A', 'B'] do
    TDirectory.CreateDirectory(TPath.Combine(Root, D));
  TFile.WriteAllText(TPath.Combine(Root, 'shared\uShared.pas'), Join(['unit uShared;', '', 'interface', '', 'type', '  TShared = class',
    '  public', '    function Compute: Integer;', '  end;', '', 'implementation', '', 'function TShared.Compute: Integer;', 'begin',
    '  Result:= 42;', 'end;', '', 'end.']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Root, 'A\uA.pas'), UnitUser('uA', '  Result:= S.Compute + OnlyA;', True), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Root, 'A\uOnlyA.pas'), Join(['unit uOnlyA;', '', 'interface', '', 'function OnlyA: Integer;', '',
    'implementation', '', 'function OnlyA: Integer;', 'begin', '  Result:= 0;', 'end;', '', 'end.']), TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Root, 'B\uB.pas'), UnitUser('uB', pBBody, False), TEncoding.ASCII);
  WriteProject(TPath.Combine(Root, 'A'), 'A', 'A1A1A1A1-0000-4000-8000-000000000001');
  WriteProject(TPath.Combine(Root, 'B'), 'B', 'B2B2B2B2-0000-4000-8000-000000000002');
  var J: string:= Root.Replace('\', '\\');
  TFile.WriteAllText(TPath.Combine(Eng, 'drag-lint.json'), Join(['{ "indexes": { "sections": [',
    '  { "name": "A", "include": ["' + J + '\\A\\A.dproj"], "db": "' + J + '\\A.sqlite" },'#13#10 +  // dl:ok hardcoded-absolute-path@aaaa -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
    '  { "name": "B", "include": ["' + J + '\\B\\B.dproj"], "db": "' + J + '\\B.sqlite" }', ']}}']), TEncoding.ASCII);  // dl:ok hardcoded-absolute-path@993c -- REVIEWED 2026-12-08 DTEST4E-LINT: fixture text or tool location that mirrors the runner; guarded by an existence check, never written
  Run(['index', '--project', Root + '\A\A.dproj', '--db', Root + '\A.sqlite', '--library-db', 'none'], False);
  Result:= Root;
end;

function TLab.Sources(const pRoot: string): string;  // dl:ok method-could-be-static@18ec -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX fixture helper kept as an instance method so the fixture can override it
begin
  Result:= TFile.ReadAllText(pRoot + '\shared\uShared.pas') + TFile.ReadAllText(pRoot + '\A\uA.pas') +
    TFile.ReadAllText(pRoot + '\B\uB.pas') + TFile.ReadAllText(pRoot + '\A\uOnlyA.pas');
end;

function TLab.Apply(const pRoot, pQName, pTo: string): string;
begin
  Result:= Run(['rename', '--kind', 'symbol', '--name', pQName, '--to', pTo, '--db', pRoot + '\A.sqlite', '--library-db', Lib,
    '--project', pRoot + '\A\A.dproj', '--build-timeout', BUILD_TIMEOUT_S, '--apply', '--no-backup'], True);
end;

procedure TDLT4e10V1523RenameGateSiblingTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10rengate');
  var L: TLab:= TLab.Create;
  try
    try
      if not TT4eDcc.Available then
      begin
        for var Id: string in Ids do
          FRec.Add(Id, True, 'SKIP: no rsvars');
        Exit;
      end;
      L.Work:= Fx.Work;
      L.Eng:= Fx.P('eng');
      TDirectory.CreateDirectory(L.Eng);
      var EngDir: string:= TPath.GetDirectoryName(TDLPaths.EngineExe);
      for var F: string in ENGINE_FILES do
        if TFile.Exists(TPath.Combine(EngDir, F)) then
          TFile.Copy(TPath.Combine(EngDir, F), TPath.Combine(L.Eng, F), True);
      if TFile.Exists(TPath.Combine(EngDir, 'casts.castlib')) then
        TFile.Copy(TPath.Combine(EngDir, 'casts.castlib'), TPath.Combine(L.Eng, 'casts.castlib'), True);
      TDirectory.Copy(TDLPaths.Repo('rules'), TPath.Combine(L.Eng, 'rules'));
      L.Exe:= TPath.Combine(L.Eng, 'drag-lint.exe');
      var LibDir: string:= Fx.P('libsrc');
      TDirectory.CreateDirectory(LibDir);
      TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\rename\libstub\LibStub.pas'), TPath.Combine(LibDir, 'LibStub.pas'), True);
      L.Lib:= Fx.P('lib.sqlite');
      L.Run(['index', LibDir, '--db', L.Lib, '--library-db', 'none'], False);
      L.Template:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\refactor\rename\PrecRen.dproj'));
      { g1 + g3 }
      var P: string:= L.NewLab('g1', '  Result:= S.Compute;');
      FRec.Add(C_G1SETUP, not TFile.Exists(P + '\B.sqlite'));
      var H: string:= L.Sources(P);
      var Pl: string:= L.Run(['rename', '--kind', 'symbol', '--name', 'uShared.TShared.Compute', '--to', 'Tally', '--db', P + '\A.sqlite',
        '--library-db', L.Lib, '--project', P + '\A\A.dproj', '--plan'], False);
      FRec.Add(C_G3, (L.LastExit = 0) and TRegEx.IsMatch(Pl, 'also: .*B\.dproj') and (L.Sources(P) = H), Pl);
      var O: string:= L.Apply(P, 'uShared.TShared.Compute', 'Tally');
      FRec.Add(C_G1, (L.LastExit = 1) and C4Rx(O, 'refused \[compile-error\]') and C4Rx(O, 'B\.dproj'), O);
      FRec.Add(C_G1ROLL, L.Sources(P) = H);
      { g2 }
      P:= L.NewLab('g2', '  Result:= 7;');
      O:= L.Apply(P, 'uShared.TShared.Compute', 'Tally');
      FRec.Add(C_G2EXIT, L.LastExit = 0, O);
      FRec.Add(C_G2REN, TRegEx.IsMatch(TFile.ReadAllText(P + '\shared\uShared.pas'), 'TShared\.Tally') and
        TRegEx.IsMatch(TFile.ReadAllText(P + '\A\uA.pas'), 'S\.Tally'));
      FRec.Add(C_G2GATE, C4Rx(O, '2 project\(s\)') and C4Rx(O, 'B\.dproj'), O);
      FRec.Add(C_G2NOTE, C4Rx(O, 'note: .*B.*no index'), O);
      { g4 }
      P:= L.NewLab('g4', '  Result:= S.Compute;');
      O:= L.Apply(P, 'uOnlyA.OnlyA', 'SoleA');
      FRec.Add(C_G4, (L.LastExit = 0) and C4Rx(O, 'compile gate') and not C4Rx(O, 'project\(s\)') and not C4Rx(O, 'B\.dproj') and
        TRegEx.IsMatch(TFile.ReadAllText(P + '\A\uOnlyA.pas'), 'SoleA'), O);
    except
      on Ex: Exception do
        TT4e10.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    L.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e10V1523RenameGateSiblingTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V1523RenameGateSiblingTest.TT4e10RenameGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10RenameGateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V1523RenameGateSiblingTest);

end.

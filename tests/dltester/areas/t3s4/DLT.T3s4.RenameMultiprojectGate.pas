unit DLT.T3s4.RenameMultiprojectGate;

/// <summary>Twin of run_rename_multiproject_gate.ps1 (PARTIAL, 4 of its 13 checks). E-RENAME-MULTIPROJECT: `rename --apply` in a unit other projects also compile proves the rename in EVERY owner's index. Twinned: c4 (B has the name in an inactive branch: exit 2, [no-ref-occurrence] in uB.pas, nothing written), c5 (--plan names project B and its refusal and writes nothing), c7 (a library owner refuses by name [owner-library], nothing written).</summary>
/// <remarks>NOT twinned (9 checks, they build the projects A and B with msbuild before and after the write): c1 (apply exit 0, the unit and both callers renamed, "2 project(s)" in the gate output, B's rebuilt binary prints 42), c2 (B dirty before: [dirty-baseline]; nothing written) , c3 (B fails after through a {$I} text: [compile-error] naming B, rolled back) and c6 (the single-owner control through the gate). Each case's two project files are the PrecRen.dproj template with the project name and GUID replaced, as the runner does; the lab's manifest is a scratch file named by DRAGLINT_MANIFEST (the runner writes it beside its engine copy). Spawned hermetic engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_multiproject_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameMultiprojectGateTest = class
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
    procedure T1RenameMultiprojectGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T3s4.Common;

const
  TEMPLATE_GUID = '{6A1F3C52-91B7-4D3E-8E20-5C7A2B9D1E44}';

/// <summary>The runner's Write-Project: the PrecRen.dproj template renamed to a project of uShared plus its own unit.</summary>
procedure WriteProject(const pDir, pName, pGuid: string);
begin
  var X: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\refactor\rename\PrecRen.dproj'), TEncoding.ASCII);
  X:= X.Replace('PrecRen', pName).Replace(TEMPLATE_GUID, '{' + pGuid + '}');
  X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnTypes\.pas"/>\r?\n', '');
  X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnUse\.pas"/>\r?\n', '');
  X:= X.Replace('<DelphiCompile ', '<DCCReference Include="..\shared\uShared.pas"/>'#13#10'        <DCCReference Include="u' + pName + '.pas"/>'#13#10'        <DelphiCompile ');
  TFile.WriteAllText(pDir + '\' + pName + '.dproj', X, TEncoding.ASCII);
  TT3s4.PutAscii(pDir + '\' + pName + '.dpr', TT3s4.Lines(['program ' + pName + ';', '', '{$APPTYPE CONSOLE}', '', 'uses', '  uShared in ''..\shared\uShared.pas'',',
    '  u' + pName + ' in ''u' + pName + '.pas'';', '', 'begin', '  Writeln(u' + pName + '.Get);', 'end.']));
end;

/// <summary>The runner's UnitUser: a unit that reads TShared.Compute in its Get.</summary>
function UnitUser(const pName: string; const pBody: array of string): string;
begin
  var L: TArray<string>:= ['unit ' + pName + ';', '', 'interface', '', 'function Get: Integer;', '', 'implementation', '', 'uses', '  uShared;', '', 'function Get: Integer;', 'var', '  S: TShared;', 'begin',
    '  S:= TShared.Create;'];
  for var S: string in pBody do
    L:= L + [S];
  L:= L + ['  S.Free;', 'end;', '', 'end.'];
  Result:= TT3s4.Lines(L);
end;

/// <summary>The runner's New-Lab: shared uShared, projects A and B, the manifest, the project indexes (and a library section over the shared folder when asked).</summary>
function NewLab(pFx: TC4Fx; const pName: string; const pBBody: array of string; pLibrary: Boolean): string;
begin
  var Root: string:= pFx.P(pName);
  TT3s4.PutAscii(Root + '\shared\uShared.pas', TT3s4.Lines(['unit uShared;', '', 'interface', '', 'type', '  TShared = class', '  public', '    function Compute: Integer;', '  end;', '',
    'implementation', '', 'function TShared.Compute: Integer;', 'begin', '  Result:= 42;', 'end;', '', 'end.']));
  TT3s4.PutAscii(Root + '\A\uA.pas', UnitUser('uA', ['  Result:= S.Compute;']).Replace('uses'#13#10'  uShared;', 'uses'#13#10'  uShared, uOnlyA;'));
  TT3s4.PutAscii(Root + '\A\uOnlyA.pas', TT3s4.Lines(['unit uOnlyA;', '', 'interface', '', 'function OnlyA: Integer;', '', 'implementation', '', 'function OnlyA: Integer;', 'begin', '  Result:= 1;', 'end;', '', 'end.']));
  TT3s4.PutAscii(Root + '\B\uB.pas', UnitUser('uB', pBBody));
  WriteProject(Root + '\A', 'A', 'A1A1A1A1-0000-4000-8000-000000000001');
  WriteProject(Root + '\B', 'B', 'B2B2B2B2-0000-4000-8000-000000000002');
  var J: string:= Root.Replace('\', '\\');
  var Secs: string:= '  { "name": "A", "include": ["' + J + '\\A\\A.dproj"], "db": "' + J + '\\A.sqlite" },'#13#10 +  // dl:ok hardcoded-absolute-path@c571 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "B", "include": ["' + J + '\\B\\B.dproj"], "db": "' + J + '\\B.sqlite" }';  // dl:ok hardcoded-absolute-path@3c11 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
  if pLibrary then
    Secs:= Secs + ','#13#10'  { "name": "LIB", "source": "registry-libraries", "platforms": ["Win32", "Win64"], "db": "' + J + '\\LIB.sqlite" }';
  TT3s4.PutAscii(Root + '\manifest.json', '{ "indexes": { "sections": ['#13#10 + Secs + #13#10']}}'#13#10);
  SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(Root + '\manifest.json'));
  for var P: string in ['A', 'B'] do
    TT3s4.Eng(pFx, ['index', '--project', Root + '\' + P + '\' + P + '.dproj', '--db', Root + '\' + P + '.sqlite', '--library-db', 'none']);
  if pLibrary then
    TT3s4.Eng(pFx, ['index', Root + '\shared', '--db', Root + '\LIB.sqlite', '--library-db', 'none']);
  Result:= Root;
end;

function Sources(const pRoot: string): string;
begin
  Result:= TT3s4.Txt(pRoot + '\shared\uShared.pas') + TT3s4.Txt(pRoot + '\A\uA.pas') + TT3s4.Txt(pRoot + '\B\uB.pas');
end;

procedure TDLT3s4RenameMultiprojectGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4multiproject');
  try
    var Lib: string:= TT3s4.MakeLib(Fx);
    var Base: TArray<string>:= ['rename', '--kind', 'symbol', '--name', 'uShared.TShared.Compute', '--to', 'Tally'];
    var P: string:= NewLab(Fx, 'c4', ['  {$IFDEF NEVER_DEFINED}', '  Result:= S.Compute + 1;', '  {$ELSE}', '  Result:= S.Compute;', '  {$ENDIF}'], False);
    var H: string:= Sources(P);
    var O: TDLProcResult:= TT3s4.Eng(Fx, Base + ['--db', P + '\A.sqlite', '--library-db', Lib, '--project', P + '\A\A.dproj', '--build-timeout', '600', '--apply', '--no-backup']);
    FRec.Add('c4 B''s inactive branch: exit 2, [no-ref-occurrence] in uB.pas', (O.ExitCode = 2) and C4Rx(O.Both, 'uB\.pas') and C4Rx(O.Both, 'no-ref-occurrence'), O.Both);
    FRec.Add('c4 nothing written', Sources(P) = H);
    H:= Sources(P);
    O:= TT3s4.Eng(Fx, Base + ['--db', P + '\A.sqlite', '--library-db', Lib, '--plan']);
    FRec.Add('c5 --plan: exit 0, names project B and B''s refusal, writes nothing', (O.ExitCode = 0) and C4Rx(O.Both, 'also: .*B') and C4Rx(O.Both, 'no-ref-occurrence') and (Sources(P) = H), O.Both);
    P:= NewLab(Fx, 'c7', ['  Result:= S.Compute;'], True);
    H:= Sources(P);
    O:= TT3s4.Eng(Fx, Base + ['--db', P + '\A.sqlite', '--library-db', Lib, '--project', P + '\A\A.dproj', '--build-timeout', '600', '--apply', '--no-backup']);
    FRec.Add('c7 a library owner refuses by name, exit 2, nothing written', (O.ExitCode = 2) and C4Rx(O.Both, 'owner-library') and C4Rx(O.Both, 'LIB') and (Sources(P) = H), O.Both);
  finally
    SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameMultiprojectGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameMultiprojectGateTest.T1RenameMultiprojectGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameMultiprojectGateCheck', ['c4 B''s inactive branch: exit 2, [no-ref-occurrence] in uB.pas', 'c4 nothing written',
    'c5 --plan: exit 0, names project B and B''s refusal, writes nothing', 'c7 a library owner refuses by name, exit 2, nothing written']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameMultiprojectGateTest);

end.

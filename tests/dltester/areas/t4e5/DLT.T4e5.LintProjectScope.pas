unit DLT.T4e5.LintProjectScope;

/// <summary>Twin of run_lint_project_scope.ps1: lint-all --project <dproj> reports ONLY on the units that project compiles (member, transitive dependency kept; the other project's unit and an unreferenced stray dropped; summary only in text mode; an unresolvable --project exits 2).</summary>
/// <remarks>13 runner checks -> 13 tests, 1:1 (one test per Check of the runner, ids in the runner's order). One scratch folder holds two projects (AppA, AppB) and one shared DB (index <dir> --db). Findings are the leaves of file_path in the JSON array of stdout (the runner discards stderr for the JSON runs). Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_project_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5LintProjectScopeTest = class
  strict private
    FRec: TC4Rec;
    procedure Chk(const pKey: string; pOk: Boolean; const pDetail: string = '');
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LintProjectScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Process,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4e5.Common;

const
  KEYS: array[0..12] of string = (
  'B1',
  'B2',
  'S1',
  'S2',
  'S3',
  'S4',
  'S5',
  'S6',
  'S7',
  'S8',
  'B3',
  'B4',
  'X1');
  CHECKS: array[0..12] of string = (
  'bare run emitted parseable JSON',
  'bare run sees all four units',
  'scoped run emitted parseable JSON',
  'scoped run KEEPS the project member',
  'scoped run KEEPS the transitive dependency',
  'scoped run DROPS the other project''s unit',
  'scoped run DROPS the unreferenced stray',
  'scoping actually reduces the finding count',
  'scope summary stays out of the JSON and out of stderr under --json',
  'control: text mode prints the scope summary',
  'AppB scope keeps UnitB',
  'AppB scope drops UnitA',
  'unresolvable --project exits 2 (usage), not 0');

procedure WriteUnit(pFx: TC4Fx; const pName, pUses: string);
begin
  var Lines: TArray<string>:= ['unit ' + pName + ';', '', 'interface'];
  if pUses <> '' then
    Lines:= Lines + ['', 'uses', '  ' + pUses + ';'];
  Lines:= Lines + ['', 'procedure Run_' + pName + ';', '', 'implementation', '', 'procedure Run_' + pName + ';', 'var', '  A, B, X: Integer;', 'begin', '  A := 1;', '  B := 2;', '  X := ((A + B));', '  X := X;', 'end;', '', 'end.'];
  pFx.Put('proj\' + pName + '.pas', TT5.L(Lines));
end;

procedure WriteProj(pFx: TC4Fx; const pApp, pUnit: string);
begin
  pFx.Put('proj\' + pApp + '.dpr', TT5.L(['program ' + pApp + ';', '', 'uses', '  ' + pUnit + ' in ''' + pUnit + '.pas'';', '', 'begin', '  Run_' + pUnit + ';', 'end.']));
  pFx.Put('proj\' + pApp + '.dproj', TT5.L(['<?xml version="1.0" encoding="utf-8"?>', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '    <PropertyGroup>',
    '        <MainSource>' + pApp + '.dpr</MainSource>', '        <ProjectVersion>20.3</ProjectVersion>', '        <Platform>Win64</Platform>', '        <Config Condition="''$(Config)''==''''">Debug</Config>',
    '    </PropertyGroup>', '    <ItemGroup>', '        <DelphiCompile Include="' + pApp + '.dpr">', '            <MainSource>MainSource</MainSource>', '        </DelphiCompile>',
    '        <DCCReference Include="' + pUnit + '.pas"/>', '    </ItemGroup>', '</Project>']));
end;

function Leaves(const pJson: string; out pCount: Integer): TArray<string>;
begin
  Result:= nil;
  pCount:= -1;
  var J: TJSONValue:= TT5.Json(pJson, True);
  try
    if J is TJSONArray then
    begin
      pCount:= TJSONArray(J).Count;
      for var E: TJSONValue in TJSONArray(J) do
        Result:= Result + [ExtractFileName(C4Str(E, 'file_path'))];
    end;
  finally
    J.Free;
  end;
end;


/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5LintProjectScopeTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5LintProjectScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5projscope');
  try
    WriteUnit(Fx, 'SharedU', '');
    WriteUnit(Fx, 'UnitA', 'SharedU');
    WriteUnit(Fx, 'UnitB', '');
    WriteUnit(Fx, 'Stray', '');
    WriteProj(Fx, 'AppA', 'UnitA');
    WriteProj(Fx, 'AppB', 'UnitB');
    var Db: string:= Fx.P('scope.sqlite');
    TT5.Both(Fx, ['index', Fx.P('proj'), '--db', Db, '--quiet']);
    var BareN, ScopeN, BN: Integer;
    var Bare: TArray<string>:= Leaves(TT3.Go(Fx, ['lint-all', '--db', Db, '--json']).StdOut, BareN);
    Chk('B1', BareN >= 0);
    Chk('B2', TT5.Has(Bare, 'UnitA.pas') and TT5.Has(Bare, 'SharedU.pas') and TT5.Has(Bare, 'UnitB.pas') and TT5.Has(Bare, 'Stray.pas'), string.Join(',', Bare));
    var DprojA: string:= Fx.P('proj\AppA.dproj');
    var ScopeRes: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--project', DprojA, '--json']);
    var Scoped: TArray<string>:= Leaves(ScopeRes.StdOut, ScopeN);
    Chk('S1', ScopeN >= 0);
    Chk('S2', TT5.Has(Scoped, 'UnitA.pas'), string.Join(',', Scoped));
    Chk('S3', TT5.Has(Scoped, 'SharedU.pas'), 'closure follows uses, not just DCCReference');
    Chk('S4', not TT5.Has(Scoped, 'UnitB.pas'));
    Chk('S5', not TT5.Has(Scoped, 'Stray.pas'));
    Chk('S6', ScopeN < BareN, IntToStr(ScopeN) + ' < ' + IntToStr(BareN));
    Chk('S7', not C4Rx(ScopeRes.StdErr, 'belong to the project') and not C4Rx(ScopeRes.StdOut, 'belong to the project'));
    Chk('S8', C4Rx(TT5.Both(Fx, ['lint-all', '--db', Db, '--project', DprojA]), 'belong to the project'));
    var ScopedB: TArray<string>:= Leaves(TT3.Go(Fx, ['lint-all', '--db', Db, '--project', Fx.P('proj\AppB.dproj'), '--json']).StdOut, BN);
    Chk('B3', TT5.Has(ScopedB, 'UnitB.pas'), string.Join(',', ScopedB));
    Chk('B4', not TT5.Has(ScopedB, 'UnitA.pas'));
    var Code: Integer:= TT5.Code(Fx, ['lint-all', '--db', Db, '--project', Fx.P('proj\NoSuch.dproj'), '--json']);
    Chk('X1', Code = 2, 'exit=' + IntToStr(Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5LintProjectScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5LintProjectScopeTest.T1LintProjectScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: string in CHECKS do
    Result:= Result + [C];
end;

initialization
  TC4Registry.Add('T1LintProjectScopeCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5LintProjectScopeTest);

end.

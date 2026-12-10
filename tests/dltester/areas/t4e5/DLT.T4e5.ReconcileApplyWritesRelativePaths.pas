unit DLT.T4e5.ReconcileApplyWritesRelativePaths;

/// <summary>Twin of run_reconcile_apply_writes_relative_paths.ps1: reconcile-project --apply writes portable relative paths (walking up with ..\) into the .dpr and .dproj and inserts before the main unit, never after it.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (one test per Check of the runner, ids in the runner's order). Fixture: repo\app (App.dpr, App.dproj, uMain) and sibling repo\lib (uKnown, uHelper); --apply runs with cwd repo\app in scratch, as the runner does. Scratch is a TDLWorkDir folder; engine calls are spawned processes against the lane engine (DLTESTER_ENGINE_EXE), --db always on scratch. No compiler is started. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_apply_writes_relative_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5ReconcileApplyWritesRelativePathsTest = class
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
    procedure T1ReconcileApplyWritesRelativePathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.T4e5.Common;

const
  KEYS: array[0..7] of string = (
  'P1',
  'P2',
  'D1A',
  'D1B',
  'D1C',
  'D2A',
  'D2B',
  'AG');
  CHECKS: array[0..7] of string = (
  '.dpr now references uHelper',
  '.dproj now references uHelper',
  '.dpr entry is relative, not absolute',
  '.dproj entry is relative, not absolute',
  '.dpr entry walks up with ..\',
  'both units are in the clause',
  'uHelper is inserted BEFORE uMain',
  'a second run reports MISSING (0) -- the edit was understood');

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e5ReconcileApplyWritesRelativePathsTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e5ReconcileApplyWritesRelativePathsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5relpaths');
  try
    Fx.Put('repo\lib\uHelper.pas', TT5.L(['unit uHelper;', 'interface', 'function HelperValue: Integer;', 'implementation', 'function HelperValue: Integer;', 'begin', '  Result := 5;', 'end;', 'end.']));
    Fx.Put('repo\lib\uKnown.pas', TT5.L(['unit uKnown;', 'interface', 'uses uHelper;', 'function KnownValue: Integer;', 'implementation', 'function KnownValue: Integer;', 'begin', '  Result := HelperValue + 2;', 'end;', 'end.']));
    Fx.Put('repo\app\uMain.pas', TT5.L(['unit uMain;', 'interface', 'uses uKnown;', 'function MainValue: Integer;', 'implementation', 'function MainValue: Integer;', 'begin', '  Result := KnownValue;', 'end;', 'end.']));
    Fx.Put('repo\app\App.dpr', TT5.L(['program App;', 'uses', '  System.SysUtils,', '  uKnown in ''..\lib\uKnown.pas'',', '  uMain in ''uMain.pas'';', 'begin', '  Writeln(MainValue);', 'end.']));
    Fx.Put('repo\app\App.dproj', TT5.Dproj('App.dpr', '', '<DCCReference Include="uMain.pas"/><DCCReference Include="..\lib\uKnown.pas"/>'));
    Fx.Cwd:= Fx.P('repo\app');
    TT5.Both(Fx, ['reconcile-project', Fx.P('repo\app\App.dproj'), '--apply']);
    var Dpr: string:= Fx.Text('repo\app\App.dpr');
    var Dproj: string:= Fx.Text('repo\app\App.dproj');
    Chk('P1', C4Rx(Dpr, 'uHelper'), Dpr);
    Chk('P2', C4Rx(Dproj, 'uHelper'), Dproj);
    Chk('D1A', not C4Rx(Dpr, 'in\s+''[A-Za-z]:\\'), Dpr);
    Chk('D1B', not C4Rx(Dproj, 'Include="[A-Za-z]:\\'), Dproj);
    Chk('D1C', C4Rx(Dpr, 'uHelper in ''\.\.\\lib\\uHelper\.pas'''), Dpr);
    var Clause: string:= '';
    var M: TMatch:= TRegEx.Match(Dpr, '\buses\b(.*?);', [roIgnoreCase, roSingleLine]);
    if M.Success then
      Clause:= M.Groups[1].Value;
    var IMain: Integer:= Pos('umain', LowerCase(Clause)) - 1;
    var IHelper: Integer:= Pos('uhelper', LowerCase(Clause)) - 1;
    Chk('D2A', (IMain >= 0) and (IHelper >= 0), 'uMain@' + IntToStr(IMain) + ' uHelper@' + IntToStr(IHelper));
    Chk('D2B', (IHelper >= 0) and (IMain > IHelper), 'uMain@' + IntToStr(IMain) + ' uHelper@' + IntToStr(IHelper));
    var Again: string:= TT5.Both(Fx, ['reconcile-project', Fx.P('repo\app\App.dproj')]);
    Chk('AG', C4Rx(Again, 'MISSING \(0\)'), Again);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5ReconcileApplyWritesRelativePathsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5ReconcileApplyWritesRelativePathsTest.T1ReconcileApplyWritesRelativePathsCheck(const pId: string);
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
  TC4Registry.Add('T1ReconcileApplyWritesRelativePathsCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5ReconcileApplyWritesRelativePathsTest);

end.

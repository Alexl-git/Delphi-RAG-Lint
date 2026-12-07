unit DLT.T4e4.V166TailsReconcileStaleReason;

/// <summary>Twin of run_v166_TAILS_reconcile_stale_reason.ps1 (ACCEPT-REL-165 / 1.66 TAILS166): reconcile-project names WHY a unit is STALE (the manifest glob "*BACKUP*" and where it came from, the built-in pattern, the date stamp), in the text report and in --json.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (the runner's pass / fail counter is not a Check). The runner copies the engine beside no drag-lint.json so only the --config manifest adds stale globs; the twin uses the hermetic engine of TT3 (TT3.Go pHermetic = True) and a scratch manifest. Scratch is a TDLWorkDir folder. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS_reconcile_stale_reason.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4V166TailsReconcileStaleReasonTest = class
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
    procedure T1V166TailsReconcileStaleReasonCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T4e4.Common;

const
  KEYS: array[0..7] of string = (
  'S1',
  'S2',
  'S3',
  'S4',
  'S5',
  'S6',
  'S7',
  'S8');
  CHECKS: array[0..7] of string = (
  'scenario fires: the manifest glob *BACKUP* makes Conv.Backup STALE',
  'text: Conv.Backup names the manifest glob "*BACKUP*" and indexes.exclude',
  'text: uCache_BACKUP names a built-in pattern',
  'text: uData_20240101 names the date stamp',
  'json parses',
  'json: Conv.Backup reason names *BACKUP* and indexes.exclude',
  'json: uCache_BACKUP reason says built-in',
  'control: without the manifest Conv.Backup is not stale, uCache_BACKUP still is');

/// <summary>The runner's `$line` block: the first line of the STALE section that starts with the unit name and ' ->'.</summary>
function UnitLine(const pStale, pUnit: string): string;
begin
  var M: TMatch:= TRegEx.Match(pStale, '^[ \t]+' + TRegEx.Escape(pUnit) + ' ->[^\r\n]*', [roMultiLine, roIgnoreCase]);
  Result:= (if M.Success then M.Value else '');
end;

function StaleOf(const pText: string): string;
begin
  Result:= TT4.Slice(pText, 'STALE', 'SUGGESTED|COHERENCE');
end;

/// <summary>Records one runner check by its short key (the position in KEYS names the full id).</summary>
procedure TDLT4e4V166TailsReconcileStaleReasonTest.Chk(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  FRec.Add(CHECKS[IndexStr(pKey, KEYS)], pOk, pDetail);
end;

procedure TDLT4e4V166TailsReconcileStaleReasonTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4v166tailsreconcilestalereason');
  try
    Fx.Put('proj\App.dpr', TT4.L(['program App;', 'uses', '  uMain in ''uMain.pas'';', 'begin', 'end.']));
    Fx.Put('proj\App.dproj', '<?xml version="1.0" encoding="utf-8"?>'#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <ItemGroup>'#10'    <DCCReference Include="uMain.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
    Fx.Put('proj\uMain.pas', TT4.L(['unit uMain;', 'interface', 'uses Conv.Backup, uCache_BACKUP, uData_20240101;', 'implementation', 'end.']));
    TT4.Stub(Fx, 'Conv.Backup', 'proj');
    TT4.Stub(Fx, 'uCache_BACKUP', 'proj');
    TT4.Stub(Fx, 'uData_20240101', 'proj');
    var Cfg: string:= Fx.P('manifest.drag-lint.json');
    Fx.Put('manifest.drag-lint.json', '{ "indexes": { "exclude": [ "*BACKUP*" ], "sections": [] } }');
    var Txt: string:= TT4.Both(Fx, ['reconcile-project', Fx.P('proj\App.dpr'), '--config', Cfg], True);
    var Stale: string:= StaleOf(Txt);
    var Lb: string:= UnitLine(Stale, 'Conv.Backup');
    var Lc: string:= UnitLine(Stale, 'uCache_BACKUP');
    var Ld: string:= UnitLine(Stale, 'uData_20240101');
    Chk('S1', Lb <> '', Stale);
    Chk('S2', (Lb <> '') and ContainsStr(Lb, '*BACKUP*') and C4Rx(Lb, 'indexes\.exclude'), Lb);
    Chk('S3', (Lc <> '') and C4Rx(Lc, 'built-in'), Lc);
    Chk('S4', (Ld <> '') and C4Rx(Ld, 'date'), Ld);
    var Js: string:= TT4.Both(Fx, ['reconcile-project', Fx.P('proj\App.dpr'), '--config', Cfg, '--json'], True);
    var J: TJSONValue:= TT4.Json(Js);
    try
      Chk('S5', J <> nil, Js);
      var Rb: string:= TT4.Field(J, 'stale', 'unit', 'Conv.Backup', 'reason');
      var Rc: string:= TT4.Field(J, 'stale', 'unit', 'uCache_BACKUP', 'reason');
      Chk('S6', (Rb <> '') and ContainsStr(Rb, '*BACKUP*') and C4Rx(Rb, 'indexes\.exclude'), Rb);
      Chk('S7', (Rc <> '') and C4Rx(Rc, 'built-in'), Rc);
    finally
      J.Free;
    end;
    var Stale2: string:= StaleOf(TT4.Both(Fx, ['reconcile-project', Fx.P('proj\App.dpr')], True));
    Chk('S8', C4Rx(Stale2, 'uCache_BACKUP') and not C4Rx(Stale2, 'Conv\.Backup'), Stale2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4V166TailsReconcileStaleReasonTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4V166TailsReconcileStaleReasonTest.T1V166TailsReconcileStaleReasonCheck(const pId: string);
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
  TC4Registry.Add('T1V166TailsReconcileStaleReasonCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4V166TailsReconcileStaleReasonTest);

end.
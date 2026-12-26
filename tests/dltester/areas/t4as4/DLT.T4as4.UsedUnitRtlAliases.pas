unit DLT.T4as4.UsedUnitRtlAliases;

/// <summary>Twin of run_used_unit_rtl_aliases.ps1: on an index with no library DB, used-unit-not-resolvable still flags an unknown unit but not the legacy RTL / Windows unit names (ActiveX, ComObj, CommCtrl, ShellAPI, WinSock, Ole2, OleAuto, Registry, Windows, SysUtils), and its message carries no Orpheus or BDE advice.</summary>
/// <remarks>Same 14 checks as the runner: one spawned `index` of the one-unit fixture and one spawned `lint-project` (stdout and stderr merged). Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_used_unit_rtl_aliases.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UsedUnitRtlAliasesTest = class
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
    procedure T4RtlAliasCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as4.Fixtures;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4as4UsedUnitRtlAliasesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4rtlalias');
  try
    Fx.Put('fixture\Legacy.pas', TT44Fix.UsedUnitRtlAliases1);
    var Idx: TDLProcResult:= TT4.Go(Fx, ['index', Fx.P('fixture'), '--db', Fx.Db]);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode));
    { 2.8: the rule judges nothing without a platform library }
    Fx.Put('lib\uRtlStandIn.pas', 'unit uRtlStandIn;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    TT4.Go(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]);
    var Out: string:= TT4.Go(Fx, ['lint-project', '--db', Fx.Db, '--library-db', Fx.P('lib.sqlite'), '--rule', 'used-unit-not-resolvable']).Both.Replace(#13#10, #10);
    FRec.Add('flags NoSuchUnitXyz (positive control)', Rx(Out, 'NoSuchUnitXyz'), 'out=' + Out);
    for var U: string in ['ActiveX', 'ComObj', 'CommCtrl', 'ShellAPI', 'WinSock', 'Ole2', 'OleAuto', 'Registry', 'Windows', 'SysUtils'] do
      FRec.Add('does NOT flag ' + U, not Rx(Out, 'Unit ''' + U + ''''), 'out=' + Out);
    FRec.Add('message has no Orpheus', not Rx(Out, 'Orpheus'), 'out=' + Out);
    FRec.Add('message has no BDE advice', not Rx(Out, 'FireDAC'), 'out=' + Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UsedUnitRtlAliasesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UsedUnitRtlAliasesTest.T4RtlAliasCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4RtlAliasCheck', ['index exits 0', 'flags NoSuchUnitXyz (positive control)', 'does NOT flag ActiveX', 'does NOT flag ComObj', 'does NOT flag CommCtrl',
    'does NOT flag ShellAPI', 'does NOT flag WinSock', 'does NOT flag Ole2', 'does NOT flag OleAuto', 'does NOT flag Registry', 'does NOT flag Windows', 'does NOT flag SysUtils',
    'message has no Orpheus', 'message has no BDE advice']);
  TDUnitX.RegisterTestFixture(TDLT4as4UsedUnitRtlAliasesTest);

end.

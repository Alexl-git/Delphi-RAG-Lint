unit DLT.T4ds5.UnusedUnitHelpers;

/// <summary>Twin of run_unused_unit_helpers.ps1: unused-unit-in-uses counts type-helper members as references and sets its severity per finding: a project-local helper member keeps its unit alive, a genuinely unused import is still flagged (warning when it has no initialization section, info with a why-message when it has one, both in one run) and the rules catalogue advertises warning as the default severity.</summary>
/// <remarks>12 runner checks -> 12 tests, 1:1 (ids = the runner Check names). Spawned engine; fixture tests\autotest\fixtures\unusedunit copied. The library-helper check (System.SysUtils) is as weak as the runner: the private engine has no platform library DB, so it asserts only that no such finding appears. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_helpers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedUnitHelpersTest = class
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
    procedure T1UnusedUnitHelpersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.JSON;

const
  IDS: array[0..11] of string = (
    'the fixture index recorded a type_helpers row',
    'a project-local helper member counts as a use of its unit',
    'a LIBRARY helper member (System.SysUtils.TStringHelper.ToUpper) counts too',
    'CONTROL: a genuinely unused import IS still flagged',
    'CONTROL: and so is the second one',
    'no initialization section -> warning',
    'HAS an initialization section -> info',
    'CONTROL: the two differ -- neither "always info" nor "always warning" passes',
    'the info finding SAYS why it is only info',
    'the warning finding does NOT repeat the old helper confession',
    'the rule is in the catalogue (scan is not vacuous)',
    'its default severity is warning, the higher of the two it emits');

function FirstWith(const pLines: TArray<string>; const pUnit: string): string;
begin
  Result:= '';
  for var L: string in pLines do
    if TT5.Rx(L, pUnit) and TT5.Rx(L, 'unused-unit-in-uses') then
      Exit(L);
end;

procedure TDLT4ds5UnusedUnitHelpersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedunithe');
  try
    Fx.CopyFixture('tests\autotest\fixtures\unusedunit', 'src');
    var Db: string:= Fx.P('unusedunit.sqlite');
    TT5.Out(Fx, ['index', Fx.P('src'), '--db', Db]);
    var HelperRows: string:= TT5.Out(Fx, ['sql', '--db', Db, '--query', 'select count(*) as n from type_helpers']);
    FRec.Add(IDS[0], TT5.Rx(HelperRows, '\b1\b'), HelperRows);
    var Out1: string:= TT5.Out(Fx, ['lint-project', '--db', Db, '--rule', 'unused-unit-in-uses']);
    TT5.AddNamed(FRec, [IDS[1], IDS[2], IDS[3], IDS[4]], Out1, ['uUuHelpProvider', 'System\.SysUtils', 'uUuNoInit', 'uUuWithInit'], [False, False, True, True]);
    var Lines: TArray<string>:= Out1.Split([#10]);
    var WarnLine: string:= FirstWith(Lines, 'uUuNoInit');
    var InfoLine: string:= FirstWith(Lines, 'uUuWithInit');
    FRec.Add(IDS[5], (WarnLine <> '') and TT5.Rx(WarnLine, '\[warning\]'), 'matched: ' + WarnLine);
    { 2.4 UNUSEDUNIT24 (O-FP4): ids kept for PARITY; the INFO finding became a possible WARNING that names its reason }
    FRec.Add(IDS[6], (InfoLine <> '') and TT5.Rx(InfoLine, '\[warning\].*POSSIBLE dead import'), 'matched: ' + InfoLine);
    FRec.Add(IDS[7], (WarnLine <> '') and (InfoLine <> '') and TT5.Rx(WarnLine, '\[warning\]') and not TT5.Rx(WarnLine, 'POSSIBLE') and TT5.Rx(InfoLine, 'POSSIBLE'));
    FRec.Add(IDS[8], (InfoLine <> '') and TT5.Rx(InfoLine, '\(init-effect: Randomize in its initialization'), InfoLine);
    FRec.Add(IDS[9], (WarnLine <> '') and not TT5.Rx(WarnLine, 'invisible to this check'), WarnLine);
    var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TT5.Out(Fx, ['rules', '--json']));
    try
      var RowsV: TJSONValue:= Doc;
      if Doc is TJSONObject then
        RowsV:= TJSONObject(Doc).GetValue('rules');
      var Sev: string:= '';
      var Found: Boolean:= False;
      if RowsV is TJSONArray then
        for var R: TJSONValue in TJSONArray(RowsV) do
          if TT5.Str(R, 'id') = 'unused-unit-in-uses' then
          begin
            Found:= True;
            Sev:= TT5.Str(R, 'default_severity');
            Break;
          end;
      FRec.Add(IDS[10], Found);
      FRec.Add(IDS[11], Found and (Sev = 'warning'), 'default_severity=' + Sev);
    finally
      Doc.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedUnitHelpersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedUnitHelpersTest.T1UnusedUnitHelpersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedUnitHelpersCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedUnitHelpersTest);

end.
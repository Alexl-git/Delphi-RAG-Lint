unit DLT.T4ds5.UnusedUnitEnumValues;

/// <summary>Twin of run_unused_unit_enum_values.ps1: unused-unit-in-uses counts enum values as uses of their unit: the extractor records the enum-value refs and enum_value symbols, a unit used only through enum values (uUeEnums) is not flagged by lint-project nor by the per-file lint, a unit used through a type is not flagged, and a genuinely unused import (uUeDead) is still flagged.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner Check names). Spawned engine; stdout only (the runner sent stderr to a file); fixture written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_enum_values.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedUnitEnumValuesTest = class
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
    procedure T1UnusedUnitEnumValuesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common;

const
  IDS: array[0..5] of string = (
    'P1 refs hold ueTop and ubNone from uUeConsumer',
    'P2 the symbols table holds them as enum_value children',
    'E1 a unit used only through ENUM VALUES is not flagged',
    'E2 CONTROL: a unit used through a TYPE is not flagged',
    'E3 CONTROL: a genuinely unused import IS still flagged (its own enum values do not keep it alive)',
    'E4 the per-file lint agrees (it runs the same project rule narrowed to the file)');


procedure TDLT4ds5UnusedUnitEnumValuesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unuseduniten');
  try
    TT5.Put(Fx, 'src\uUeEnums.pas', TT5.Src(['unit uUeEnums;', '', 'interface', '', 'type', '  TUeAlign = (ueNone, ueTop, ueClient);',
      '  TUeBevel = (ubNone, ubRaised);', '', 'implementation', '', 'end.']));
    TT5.Put(Fx, 'src\uUeTypes.pas', TT5.Src(['unit uUeTypes;', '', 'interface', '', 'type', '  TUeThing = class', '  end;', '',
      'implementation', '', 'end.']));
    TT5.Put(Fx, 'src\uUeDead.pas', TT5.Src(['unit uUeDead;', '', 'interface', '', 'type', '  TUeNobody = (unA, unB);', '', 'const',
      '  UE_NOBODY = 1;', '', 'implementation', '', 'end.']));
    TT5.Put(Fx, 'src\uUeConsumer.pas', TT5.Src(['unit uUeConsumer;', '', 'interface', '', 'uses', '  uUeEnums, uUeTypes, uUeDead;', '',
      'type', '  TUePanel = class', '  public', '    Align: Integer;', '    procedure Run(AThing: TUeThing);', '  end;', '',
      'implementation', '', 'procedure TUePanel.Run(AThing: TUeThing);', 'var', '  B: Integer;', 'begin', '  Align:= Ord(ueTop);',
      '  B:= Ord(ubNone);', '  if B = Align then Exit;', 'end;', '', 'end.']));
    var Db: string:= Fx.P('uuenum.sqlite');
    TT5.Out(Fx, ['index', Fx.P('src'), '--db', Db]);
    var P1: string:= TT5.Out(Fx, ['sql', '--db', Db, '--query', 'select count(*) as n from refs where name_text in (''ueTop'',''ubNone'')']);
    FRec.Add(IDS[0], TT5.RxM(P1, '^\s*2\s*$'), P1);
    var P2: string:= TT5.Out(Fx, ['sql', '--db', Db, '--query', 'select count(*) as n from symbols where kind = ''enum_value'' and name in (''ueTop'',''ubNone'')']);
    FRec.Add(IDS[1], TT5.RxM(P2, '^\s*2\s*$'), P2);
    var Out1: string:= TT5.Out(Fx, ['lint-project', '--db', Db, '--rule', 'unused-unit-in-uses']);
    FRec.Add(IDS[2], not TT5.Rx(Out1, 'Unit ''uUeEnums'''), Out1);
    FRec.Add(IDS[3], not TT5.Rx(Out1, 'Unit ''uUeTypes'''), Out1);
    FRec.Add(IDS[4], TT5.Rx(Out1, 'Unit ''uUeDead'''), Out1);
    var Out2: string:= TT5.Out(Fx, ['lint', Fx.P('src\uUeConsumer.pas'), '--db', Db]);
    FRec.Add(IDS[5], not TT5.Rx(Out2, 'Unit ''uUeEnums''') and TT5.Rx(Out2, 'Unit ''uUeDead'''), Out2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedUnitEnumValuesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedUnitEnumValuesTest.T1UnusedUnitEnumValuesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedUnitEnumValuesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedUnitEnumValuesTest);

end.
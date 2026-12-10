unit DLT.T4fs17.LargeMagicDateArgs;

/// <summary>Twin of run_large_magic_number_date_args.ps1: the large-magic-number rule must not fire on the arguments of a date/time constructor (EncodeDate, EncodeDateTime) but must still fire on a bare literal in the same file (control 1) and on a literal in a call NESTED inside EncodeDate (control 2).</summary>
/// <remarks>Twin of run_large_magic_number_date_args.ps1. 4 checks as the runner (1:1, same line keys 21..24 of the one fixture unit). The fixture is written into a scratch folder; `lint --rule large-magic-number --json` is spawned from the scratch folder against the private engine and only stdout is read (the runner discards stderr). Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_large_magic_number_date_args.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17LargeMagicDateArgsTest = class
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
    procedure T1S17LargeMagicDateArgsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  IdEncodeDate = 'EncodeDate(2026, 8, 11) arguments do NOT fire';
  IdBare = 'CONTROL: a bare X := 2026 in the same file STILL fires';
  IdEncodeDateTime = 'EncodeDateTime arguments do NOT fire';
  IdNested = 'CONTROL: a literal in a NESTED call inside EncodeDate STILL fires';
  LineEncodeDate = 21;
  LineBare = 22;
  LineEncodeDateTime = 23;
  LineNested = 24;
  Fixture = 'unit uDateArgs;'#10#10'interface'#10#10'implementation'#10#10'uses'#10'  System.SysUtils, System.DateUtils;'#10#10 +
    'var'#10'  GBase : TDateTime;'#10'  GPlain: Integer  ;'#10#10'function Foo(const AValue: Integer): Integer;'#10'begin'#10'  Result := AValue;'#10'end;'#10#10 +
    'procedure Go;'#10'begin'#10'  GBase  := EncodeDate(2026, 8, 11);'#10'  GPlain := 2026;'#10'  GBase  := EncodeDateTime(2027, 8, 11, 9, 0, 0, 0);'#10 +
    '  GBase  := EncodeDate(2028, 8, Foo(5000));'#10'end;'#10#10'end.'#10;

procedure TDLT4fs17LargeMagicDateArgsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-magicdate');
  try
    Fx.Put('uDateArgs.pas', Fixture);
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Fx.P('uDateArgs.pas'), '--rule', 'large-magic-number']);
    var Lines: TArray<Integer>:= TT3.LinesOf(All, 'large-magic-number');
    var Shown: string:= TT3.Show(Lines);
    FRec.Add(IdEncodeDate, not TT3.Has(Lines, LineEncodeDate), 'line 21 reported -- the year is being called a magic number; reported ' + Shown);
    FRec.Add(IdBare, TT3.Has(Lines, LineBare), 'line 22 not reported -- the exemption is silencing the rule, not scoping it; reported ' + Shown);
    FRec.Add(IdEncodeDateTime, not TT3.Has(Lines, LineEncodeDateTime), 'line 23 reported -- EncodeDateTime was omitted from the list; reported ' + Shown);
    FRec.Add(IdNested, TT3.Has(Lines, LineNested), 'line 24 not reported -- the climb went past the nearest argument list and over-exempted; reported ' + Shown);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17LargeMagicDateArgsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17LargeMagicDateArgsTest.T1S17LargeMagicDateArgsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17LargeMagicDateArgsCheck', [IdEncodeDate, IdBare, IdEncodeDateTime, IdNested]);
  TDUnitX.RegisterTestFixture(TDLT4fs17LargeMagicDateArgsTest);

end.

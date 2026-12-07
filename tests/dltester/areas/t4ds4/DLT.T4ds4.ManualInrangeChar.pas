unit DLT.T4ds4.ManualInrangeChar;

/// <summary>Twin of run_manual_inrange_char.ps1: manual-inrange must not suggest System.Math.InRange for Char operands (no Char overload, E2250): G1..G4 (Char / indexed string / or-ed ranges / #nn literals) stay silent, P1..P3 (Integer / Byte / Double) fire; asserted on lint --json findings bucketed by start_line.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names). The fixture unit is written in Delphi byte for byte; the lint run is a spawned engine (stdout only, as 2&gt;$null). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_manual_inrange_char.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ManualInrangeCharTest = class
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
    procedure T1InRangeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..7] of string = (
    'all routine headers located',
    'P1 Integer range -> fires',
    'P2 Byte range -> fires',
    'P3 Double range -> fires',
    'G1 Char var, literal bounds',
    'G2 indexed string char',
    'G3 two Char ranges or-ed',
    'G4 #nn char literals');
  NAMES: array[0..6] of string = ('G1', 'G2', 'G3', 'G4', 'P1', 'P2', 'P3');
  BODY =
    'unit InRangeChar;'#10'interface'#10'function G1(C: Char): Boolean;'#10'function G2(const S: string; I: Integer): Boolean;'#10 +
    'function G3(C: Char): Boolean;'#10'function G4(C: Char): Boolean;'#10'function P1(I: Integer): Boolean;'#10 +
    'function P2(B: Byte): Boolean;'#10'function P3(D: Double): Boolean;'#10'implementation'#10 +
    'function G1(C: Char): Boolean;'#10'begin'#10'  Result:= (C >= ''a'') and (C <= ''z'');'#10'end;'#10 +
    'function G2(const S: string; I: Integer): Boolean;'#10'begin'#10'  Result:= (S[I] >= ''a'') and (S[I] <= ''z'');'#10'end;'#10 +
    'function G3(C: Char): Boolean;'#10'begin'#10'  Result:= ((C >= ''A'') and (C <= ''Z'')) or ((C >= ''a'') and (C <= ''z''));'#10'end;'#10 +
    'function G4(C: Char): Boolean;'#10'begin'#10'  Result:= (C >= #32) and (C <= #126);'#10'end;'#10 +
    'function P1(I: Integer): Boolean;'#10'begin'#10'  Result:= (I >= 1) and (I <= 9);'#10'end;'#10 +
    'function P2(B: Byte): Boolean;'#10'begin'#10'  Result:= (B >= $C2) and (B <= $DF);'#10'end;'#10 +
    'function P3(D: Double): Boolean;'#10'begin'#10'  Result:= (D >= 0.5) and (D <= 2.5);'#10'end;'#10 +
    'end.'#10;

procedure TDLT4ds4ManualInrangeCharTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4inrange');
  try
    var Src: string:= Fx.P('InRangeChar.pas');
    TT4s4.Put(Src, BODY);
    var Lines: TArray<string>:= Fx.Text('InRangeChar.pas').Split([#13#10]);
    var Start: array[0..6] of Integer;
    var Found: Integer:= 0;
    for var N: Integer:= 0 to High(NAMES) do
    begin
      Start[N]:= 0;
      for var I: Integer:= High(Lines) downto 0 do
        if Lines[I].StartsWith('function ' + NAMES[N] + '(', True) then
        begin
          Start[N]:= I + 1;
          Inc(Found);
          Break;
        end;
    end;
    FRec.Add(IDS[0], Found = Length(NAMES), '');
    var Fin: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint', Src, '--rule', 'manual-inrange']);
    var Cnt: array[0..6] of Integer;
    for var N: Integer:= 0 to High(NAMES) do
    begin
      var Hi: Integer:= (if N < High(NAMES) then Start[N + 1] else Length(Lines) + 1);
      Cnt[N]:= 0;
      for var F: TTwinFind in Fin do
        if (F.Line >= Start[N]) and (F.Line < Hi) then
          Inc(Cnt[N]);
    end;
    FRec.Add(IDS[1], Cnt[4] >= 1, 'findings=' + IntToStr(Cnt[4]));
    FRec.Add(IDS[2], Cnt[5] >= 1, 'findings=' + IntToStr(Cnt[5]));
    FRec.Add(IDS[3], Cnt[6] >= 1, 'findings=' + IntToStr(Cnt[6]));
    FRec.Add(IDS[4], Cnt[0] = 0, 'findings=' + IntToStr(Cnt[0]));
    FRec.Add(IDS[5], Cnt[1] = 0, 'findings=' + IntToStr(Cnt[1]));
    FRec.Add(IDS[6], Cnt[2] = 0, 'findings=' + IntToStr(Cnt[2]));
    FRec.Add(IDS[7], Cnt[3] = 0, 'findings=' + IntToStr(Cnt[3]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ManualInrangeCharTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ManualInrangeCharTest.T1InRangeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InRangeCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ManualInrangeCharTest);

end.

unit DLT.T4bs4.RmuUnknownRuleId;

/// <summary>Twin of run_v151_RMU_unknown_rule_id.ps1: review-marker-malformed names the rule a mistyped id was most likely meant to be (dl:ok and drag-lint:ignore, one catalogue id within edit distance 2), stays silent about a guess otherwise, and does not report a known id followed by prose.</summary>
/// <remarks>Same 9 checks as the runner (one test per Check line). The engine is the HERMETIC copy as in the runner. Marker lines are located by their {A}..{D} tags (lines 10 13 16 19). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_RMU_unknown_rule_id.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4RmuUnknownRuleIdTest = class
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
    procedure T1RmuUnknownRuleIdCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4RmuUnknownRuleIdTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4rmu');
  try
    var Src: TArray<string>:= [
      'unit RmuUnit;', '', 'interface', '', 'implementation', '', 'procedure P;', 'begin',
      '  try', '  except // dl:ok empty-excpet -- typo {A}', '  end;',
      '  try', '  except // drag-lint:ignore empty-excpet {B}', '  end;',
      '  try', '  except // dl:ok no-such-rule -- nothing close {C}', '  end;',
      '  try', '  except // drag-lint:ignore empty-except -- known id, then a reason {D}', '  end;',
      'end;', '', 'end.'];
    var LA: Integer:= -1;
    var LB: Integer:= -1;
    var LC: Integer:= -1;
    var LD: Integer:= -1;
    for var I: Integer:= 0 to High(Src) do
    begin
      if Src[I].Contains('{A}') then LA:= I + 1;
      if Src[I].Contains('{B}') then LB:= I + 1;
      if Src[I].Contains('{C}') then LC:= I + 1;
      if Src[I].Contains('{D}') then LD:= I + 1;
    end;
    Fx.Put('RmuUnit.pas', string.Join(#10, Src) + #10);
    var Msg: TFunc<TArray<TS4Find>, Integer, string>:=
      function(pAll: TArray<TS4Find>; pLine: Integer): string
      begin
        Result:= '';
        var N: Integer:= 0;
        for var F: TS4Find in pAll do
          if (F.Rule = 'review-marker-malformed') and (F.Line = pLine) then
          begin
            Inc(N);
            Result:= Result + F.Msg;  // dl:ok concat-in-loop@e54a -- REVIEWED 2026-12-06 DTEST4B: small bounded test-message join
          end;
        Result:= IntToStr(N) + '|' + Result;
      end;
    var Cnt: TFunc<string, Integer>:=
      function(pS: string): Integer
      begin
        Result:= StrToInt(pS.Substring(0, pS.IndexOf('|')));
      end;
    var All: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Fx.P('RmuUnit.pas'), '--json'], True).StdOut, '');
    FRec.Add('lint returned findings (non-empty answer)', Length(All) > 0, 'count=' + IntToStr(Length(All)));
    var A: string:= Msg(All, LA);
    var B: string:= Msg(All, LB);
    var C: string:= Msg(All, LC);
    var D: string:= Msg(All, LD);
    FRec.Add('A: dl:ok typo reported (line ' + IntToStr(LA) + ')', Cnt(A) = 1, 'n=' + IntToStr(Cnt(A)));
    FRec.Add('A: suggests empty-except', A.Contains('Did you mean "empty-except"?'), A);
    FRec.Add('B: drag-lint:ignore typo reported (line ' + IntToStr(LB) + ')', Cnt(B) = 1, 'n=' + IntToStr(Cnt(B)));
    FRec.Add('B: suggests empty-except', B.Contains('Did you mean "empty-except"?'), B);
    FRec.Add('C: far-off id reported (line ' + IntToStr(LC) + ')', Cnt(C) = 1, 'n=' + IntToStr(Cnt(C)));
    FRec.Add('C: no guess offered', not C.Contains('Did you mean'), C);
    FRec.Add('D: known id + reason not reported (line ' + IntToStr(LD) + ')', Cnt(D) = 0, 'n=' + IntToStr(Cnt(D)));
    var Off: TArray<TS4Find>:= TT4s.Parse(TT3.Go(Fx, ['lint', Fx.P('RmuUnit.pas'), '--json', '--disable', 'review-marker-malformed'], True).StdOut, '');
    FRec.Add('P: positive control -- rule disabled, A and B gone', Cnt(Msg(Off, LA)) + Cnt(Msg(Off, LB)) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4RmuUnknownRuleIdTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4RmuUnknownRuleIdTest.T1RmuUnknownRuleIdCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RmuUnknownRuleIdCheck', ['lint returned findings (non-empty answer)',
    'A: dl:ok typo reported (line 10)',
    'A: suggests empty-except',
    'B: drag-lint:ignore typo reported (line 13)',
    'B: suggests empty-except',
    'C: far-off id reported (line 16)',
    'C: no guess offered',
    'D: known id + reason not reported (line 19)',
    'P: positive control -- rule disabled, A and B gone']);
  TDUnitX.RegisterTestFixture(TDLT4bs4RmuUnknownRuleIdTest);

end.
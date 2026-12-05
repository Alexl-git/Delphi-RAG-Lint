unit DLT.T2h1.StringEqualityFp;

/// <summary>The string-equality-comparison rule on the STORE path (check-ast --db, type-aware) does not fire on a Word-vs-integer-constant or an enum-vs-enum-constant `=` but still flags a genuine string `=` string; the no-store path (lint --rule) still fires the type-blind rule (the documented limitation).</summary>
/// <remarks>Twin of tests\autotest\run_string_equality_fp.ps1 (5 tests, same expectations). Line numbers of the three comparisons are found in the fixture text, so a moved line cannot hide a finding. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_string_equality_fp.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1StringEqualityFpTest = class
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
    procedure H1StringEqualityFpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

procedure TDLT2h1StringEqualityFpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hstreq');
  try
    Fx.Put('src\StrEqFp.pas', 'unit StrEqFp;'#10#10'interface'#10#10'const'#10'  VK_F10 = 121;'#10#10'type'#10'  TBoxKind = (bkNone, bkFlex);'#10#10 +
      'const'#10'  Kind_Flex = bkFlex;'#10#10'implementation'#10#10'procedure Test(var Key: Word; B: TBoxKind; const S1, S2: string);'#10'begin'#10 +
      '  if Key = VK_F10 then Exit;'#10'  if B = Kind_Flex then Exit;'#10'  if S1 = S2 then Exit;'#10'end;'#10#10'end.'#10);
    var Pas: string:= Fx.P('src\StrEqFp.pas');
    var Db: string:= Fx.P('seq.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\StrEqFp.pas').Replace(#13, '').Split([#10]);
    var KeyLine: Integer:= LineOf(Src, 'if Key = VK_F10');
    var EnumLine: Integer:= LineOf(Src, 'if B = Kind_Flex');
    var StrLine: Integer:= LineOf(Src, 'if S1 = S2');
    var Hits: string:= ',';
    var Store: TC4Res:= Fx.Run(['check-ast', Pas, '--db', Db]);
    for var L: string in Store.Out.Split([#10]) do
      if L.Contains('string-equality-comparison') then
      begin
        var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):');
        if M.Success then
          Hits:= Hits + M.Groups[1].Value + ',';
      end;
    FRec.Add('store_key', not Hits.Contains(',' + IntToStr(KeyLine) + ','), 'FP on Key = VK_F10 (line ' + IntToStr(KeyLine) + '), hits ' + Hits);
    FRec.Add('store_enum', not Hits.Contains(',' + IntToStr(EnumLine) + ','), 'FP on B = Kind_Flex (line ' + IntToStr(EnumLine) + '), hits ' + Hits);
    FRec.Add('store_string', Hits.Contains(',' + IntToStr(StrLine) + ','), 'genuine S1 = S2 (line ' + IntToStr(StrLine) + ') not flagged, hits ' + Hits);
    var NoStore: TC4Res:= Fx.Run(['lint', Pas, '--rule', 'string-equality-comparison']);
    var N: Integer:= 0;
    for var L: string in NoStore.Out.Split([#10]) do
      if L.Contains('string-equality-comparison') then
        Inc(N);
    FRec.Add('nostore', N >= 1, 'no-store lint fired ' + IntToStr(N) + ' times, expected the type-blind rule to fire');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1StringEqualityFpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1StringEqualityFpTest.H1StringEqualityFpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1StringEqualityFpCheck', ['index', 'store_key', 'store_enum', 'store_string', 'nostore']);
  TDUnitX.RegisterTestFixture(TDLT2h1StringEqualityFpTest);

end.

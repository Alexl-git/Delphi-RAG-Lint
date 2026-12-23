unit DLT.V250ruleconflict25b.Empty;

/// <summary>2.5 RULECONFLICT25B: length-zero-compare advises S = '' / S &lt;&gt; ''; string-equality-comparison must stay silent on that compare (the empty literal has no case). Controls: S = 'abc' still fires string-equality; Length(S) = 0 still fires length-zero-compare.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One source, both rules enabled, three spellings of an emptiness test plus two controls.</summary>
  [TestFixture]
  [Category('v250ruleconflict25b')]
  TDLTV250ruleconflict25bEmptyTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250ruleconflict25bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  EMPTY_SRC =
    'unit EmpRc;'#10#10'interface'#10#10'implementation'#10#10 +
    'uses System.SysUtils;'#10#10 +
    'procedure Test(const S: string);'#10'begin'#10 +
    '  if Length(S) > 0 then Exit;'#10 +
    '  if S <> '''' then Exit;'#10 +
    '  if S = '''' then Exit;'#10 +
    '  if Length(S) = 0 then Exit;'#10 +
    '  if S = ''abc'' then Exit;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;

function HitLines(const pOut, pRule: string): string;
begin
  Result:= ',';
  for var L: string in pOut.Split([#10]) do
    if L.Contains(pRule) then
    begin
      var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-23 RULECONFLICT25B: test helper over a few lint-output lines
      if M.Success then
        for var G: Integer:= 1 to M.Groups.Count - 1 do
          Result:= Result + M.Groups[G].Value;  // dl:ok concat-in-loop@ee72 -- REVIEWED 2026-12-23 RULECONFLICT25B: test helper over a few lint-output lines
        Result:= Result + ',';  // dl:ok concat-in-loop@1b94 -- REVIEWED 2026-12-23 RULECONFLICT25B: test helper over a few lint-output lines
    end;
end;

procedure TDLTV250ruleconflict25bEmptyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250ruleconflict25b');
  try
    Fx.Put('src\EmpRc.pas', EMPTY_SRC);
    var Db: string:= Fx.P('rc.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Src: TArray<string>:= Fx.Text('src\EmpRc.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint', Fx.P('src\EmpRc.pas'), '--db', Db, '--enable', 'string-equality-comparison,length-zero-compare']);
    var Seq: string:= HitLines(Lint.Out, 'string-equality-comparison');
    var Lzc: string:= HitLines(Lint.Out, 'length-zero-compare');
    var Gt: Integer:= LineOf(Src, 'Length(S) > 0');
    var Ne: Integer:= LineOf(Src, 'S <> ''''');
    var Eq: Integer:= LineOf(Src, 'if S = ''''');
    var Z: Integer:= LineOf(Src, 'Length(S) = 0');
    var Abc: Integer:= LineOf(Src, '''abc''');
    FRec.Add('empty_ne_clean', not Seq.Contains(',' + IntToStr(Ne) + ',') and not Lzc.Contains(',' + IntToStr(Ne) + ','), 'S <> '''' (line ' + IntToStr(Ne) + ') flagged: seq ' + Seq + ' lzc ' + Lzc);
    FRec.Add('empty_eq_clean', not Seq.Contains(',' + IntToStr(Eq) + ',') and not Lzc.Contains(',' + IntToStr(Eq) + ','), 'S = '''' (line ' + IntToStr(Eq) + ') flagged: seq ' + Seq + ' lzc ' + Lzc);
    FRec.Add('lzc_gt_control', Lzc.Contains(',' + IntToStr(Gt) + ','), 'Length(S) > 0 (line ' + IntToStr(Gt) + ') not flagged, lzc ' + Lzc);
    FRec.Add('lzc_eq_control', Lzc.Contains(',' + IntToStr(Z) + ','), 'Length(S) = 0 (line ' + IntToStr(Z) + ') not flagged, lzc ' + Lzc);
    FRec.Add('seq_abc_control', Seq.Contains(',' + IntToStr(Abc) + ','), 'S = ''abc'' (line ' + IntToStr(Abc) + ') not flagged, seq ' + Seq);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250ruleconflict25bEmptyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250ruleconflict25bEmptyTest.V250ruleconflict25bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250ruleconflict25bCheck', ['index', 'empty_ne_clean', 'empty_eq_clean', 'lzc_gt_control', 'lzc_eq_control', 'seq_abc_control']);
  TDUnitX.RegisterTestFixture(TDLTV250ruleconflict25bEmptyTest);

end.
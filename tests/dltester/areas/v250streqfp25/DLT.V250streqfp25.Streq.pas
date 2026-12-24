unit DLT.V250streqfp25.Streq;

/// <summary>2.5 STREQFP25: on the no-index (lint without --db) path string-equality-comparison fires at base on integer compares (Rows.IndexOf(S1) = I, Cnt - I = Length('True'), Pos('x', S1) = Cnt, Rows.Count = Cnt, Cnt = Rows.Count, Length(S1) = Cnt) and on a compare with an all-caps named constant (Snap = INVALID_HANDLE_VALUE after an inline `var Snap: THandle:= ...`); all must be silent. Controls: S1 = S2, S1 = 'yes', Trim(S1) = S2 and Copy(S1, 1, Length(S2)) = S2 still fire; the inline var line itself is not a comparison.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The integer / constant shapes with their positive controls.</summary>
  [TestFixture]
  [Category('v250streqfp25')]
  TDLTV250streqfp25StreqTest = class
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
    procedure V250streqfp25Check(const pId: string);
    /// <summary>REGEXGRP26: a lint line in the "(12,3):" form takes the first alternative, whose Groups[2] is not in the collection; HitLines answers ",12," instead of raising ERegularExpressionError.</summary>
    [Test]
    procedure HitLinesParenForm;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  STREQ_SRC =
    'unit SeqNum;'#10#10'interface'#10#10'implementation'#10#10 +
    'uses'#10'  System.SysUtils, System.Classes, Winapi.Windows, Winapi.TlHelp32;'#10#10 +
    'function CountSnap: Integer;'#10'begin'#10'  Result:= 0;'#10 +
    '  var Snap: THandle:= CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);'#10 +
    '  if Snap = INVALID_HANDLE_VALUE then'#10'    Exit;'#10'end;'#10#10 +
    'procedure Test(const S1, S2: string; Rows: TStringList);'#10 +
    'var'#10'  I: Integer;'#10'  Cnt: Integer;'#10'begin'#10 +
    '  I:= 0;'#10 +
    '  Cnt:= Rows.Count;'#10 +
    '  if Rows.IndexOf(S1) = I then Exit;'#10 +
    '  if Cnt - I = Length(''True'') then Exit;'#10 +
    '  if Pos(''x'', S1) = Cnt then Exit;'#10 +
    '  if Rows.Count = Cnt then Exit;'#10 +
    '  if Cnt = Rows.Count then Exit;'#10 +
    '  if Length(S1) = Cnt then Exit;'#10 +
    '  if S1 = S2 then Exit;'#10 +
    '  if S1 = ''yes'' then Exit;'#10 +
    '  if Trim(S1) = S2 then Exit;'#10 +
    '  if Copy(S1, 1, Length(S2)) = S2 then Exit;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  var I: Integer:= 0;
  repeat
    Inc(I);
  until (I > Length(pLines)) or pLines[I - 1].Contains(pNeedle);
  Result:= (if I <= Length(pLines) then I else 0);
end;

function HitLines(const pOut, pRule: string): string;
begin
  Result:= ',';
  for var L: string in pOut.Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-23 STREQFP25: test helper over a few lint-output lines
    if L.Contains(pRule) and M.Success then
    begin
      Result:= Result + M.Groups[1].Value + (if M.Groups.Count > 2 then M.Groups[2].Value else '') + ',';  // dl:ok concat-in-loop@a521 -- REVIEWED 2026-12-23 STREQFP25: test helper over a few lint-output lines
    end;
  end;
end;

procedure TDLTV250streqfp25StreqTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250streqfp25');
  try
    Fx.Put('src\SeqNum.pas', STREQ_SRC);
    // no index covers the file: the type-blind .scm rule is the one that runs
    var R: TC4Res:= Fx.Run(['lint', Fx.P('src\SeqNum.pas'), '--rule', 'string-equality-comparison']);
    FRec.Add('lint', (R.Code = 0) or (R.Code = 1), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Seq: TArray<string>:= Fx.Text('src\SeqNum.pas').Replace(#13, '').Split([#10]);
    var Hits: string:= HitLines(R.Out, 'string-equality-comparison');
    var Ix: Integer:= LineOf(Seq, 'Rows.IndexOf(S1) = I');
    var Ln: Integer:= LineOf(Seq, 'Length(''True'')');
    var Ps: Integer:= LineOf(Seq, 'Pos(''x''');
    var Rc: Integer:= LineOf(Seq, 'Rows.Count = Cnt');
    var Cr: Integer:= LineOf(Seq, 'Cnt = Rows.Count');
    var Ls: Integer:= LineOf(Seq, 'Length(S1) = Cnt');
    var Cn: Integer:= LineOf(Seq, 'Snap = INVALID_HANDLE_VALUE');
    var Iv: Integer:= LineOf(Seq, 'var Snap: THandle');
    var Gen: Integer:= LineOf(Seq, 'if S1 = S2');
    var Lit: Integer:= LineOf(Seq, 'S1 = ''yes''');
    var Fn: Integer:= LineOf(Seq, 'Trim(S1) = S2');
    var Nest: Integer:= LineOf(Seq, 'Copy(S1, 1, Length(S2))');
    FRec.Add('int_indexof', not Hits.Contains(',' + IntToStr(Ix) + ','), 'FP on IndexOf(..) = I (line ' + IntToStr(Ix) + '), hits ' + Hits);
    FRec.Add('int_length_rhs', not Hits.Contains(',' + IntToStr(Ln) + ','), 'FP on .. = Length(''True'') (line ' + IntToStr(Ln) + '), hits ' + Hits);
    FRec.Add('int_pos', not Hits.Contains(',' + IntToStr(Ps) + ','), 'FP on Pos(..) = Cnt (line ' + IntToStr(Ps) + '), hits ' + Hits);
    FRec.Add('int_count_lhs', not Hits.Contains(',' + IntToStr(Rc) + ','), 'FP on Rows.Count = Cnt (line ' + IntToStr(Rc) + '), hits ' + Hits);
    FRec.Add('int_count_rhs', not Hits.Contains(',' + IntToStr(Cr) + ','), 'FP on Cnt = Rows.Count (line ' + IntToStr(Cr) + '), hits ' + Hits);
    FRec.Add('int_length_lhs', not Hits.Contains(',' + IntToStr(Ls) + ','), 'FP on Length(S1) = Cnt (line ' + IntToStr(Ls) + '), hits ' + Hits);
    FRec.Add('named_const', not Hits.Contains(',' + IntToStr(Cn) + ','), 'FP on Snap = INVALID_HANDLE_VALUE (line ' + IntToStr(Cn) + '), hits ' + Hits);
    FRec.Add('inline_var', not Hits.Contains(',' + IntToStr(Iv) + ','), 'inline var line ' + IntToStr(Iv) + ' read as a comparison, hits ' + Hits);
    FRec.Add('control_vars', Hits.Contains(',' + IntToStr(Gen) + ','), 'genuine S1 = S2 (line ' + IntToStr(Gen) + ') not flagged, hits ' + Hits);
    FRec.Add('control_literal', Hits.Contains(',' + IntToStr(Lit) + ','), 'S1 = literal (line ' + IntToStr(Lit) + ') not flagged, hits ' + Hits);
    FRec.Add('control_func', Hits.Contains(',' + IntToStr(Fn) + ','), 'Trim(S1) = S2 (line ' + IntToStr(Fn) + ') not flagged, hits ' + Hits);
    FRec.Add('control_nested', Hits.Contains(',' + IntToStr(Nest) + ','), 'Copy(.., Length(S2)) = S2 (line ' + IntToStr(Nest) + ') not flagged, hits ' + Hits);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250streqfp25StreqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250streqfp25StreqTest.V250streqfp25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLTV250streqfp25StreqTest.HitLinesParenForm;
begin
  Assert.AreEqual(',12,', HitLines('U.pas(12,3): [string-equality-comparison] x', 'string-equality-comparison'));
  Assert.AreEqual(',7,', HitLines('U.pas:7:3 [string-equality-comparison] x', 'string-equality-comparison'), 'the colon form is unchanged');
end;

initialization
  TC4Registry.Add('V250streqfp25Check', ['lint', 'int_indexof', 'int_length_rhs', 'int_pos', 'int_count_lhs', 'int_count_rhs', 'int_length_lhs', 'named_const', 'inline_var', 'control_vars', 'control_literal', 'control_func', 'control_nested']);
  TDUnitX.RegisterTestFixture(TDLTV250streqfp25StreqTest);

end.

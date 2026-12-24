unit DLT.V250streqfp25b.Streq;

/// <summary>2.5 STREQFP25B: on the no-index (lint without --db) path string-equality-comparison fires at base on Char compares: S[I] = '''' (an apostrophe literal), S[I] = 'x', Ch = 'x' and 'x' = Ch; all must be silent (a Char is case-exact). Controls: S1 = S2, S1 = 'yes', S1[I] = S2 (element vs string variable), Ch = S2, Branch = 'x' (a name that merely ends in "ch") and S1 = 'xy' still fire. Shapes that need a type (Hit = Wanted of two Booleans, an Integer field vs a variable) cannot be told from strings without an index and are left; with --db the store path is silent on them.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The Char shapes with their positive controls.</summary>
  [TestFixture]
  [Category('v250streqfp25b')]
  TDLTV250streqfp25bStreqTest = class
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
    procedure V250streqfp25bCheck(const pId: string);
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
    'unit SeqChar;'#10#10'interface'#10#10'implementation'#10#10 +
    'uses'#10'  System.SysUtils;'#10#10 +
    'procedure Test(const S1, S2: string; I: Integer);'#10 +
    'var'#10'  Ch: Char;'#10'  Branch: string;'#10'begin'#10 +
    '  Ch:= S1[1];'#10 +
    '  if S1[I] = '''''''' then Exit;'#10 +
    '  if S1[I] = ''x'' then Exit;'#10 +
    '  if Ch = ''x'' then Exit;'#10 +
    '  if ''x'' = Ch then Exit;'#10 +
    '  if S1 = S2 then Exit;'#10 +
    '  if S1 = ''yes'' then Exit;'#10 +
    '  if S1[I] = S2 then Exit;'#10 +
    '  if Ch = S2 then Exit;'#10 +
    '  if Branch = ''x'' then Exit;'#10 +
    '  if S1 = ''xy'' then Exit;'#10'end;'#10#10'end.'#10;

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
    var M: TMatch:= TRegEx.Match(L, '\((\d+),\d+\):|:(\d+):\d+\s+\[');  // dl:ok regex-created-in-loop@22ea -- REVIEWED 2026-12-23 STREQFP25B: test helper over a few lint-output lines
    if L.Contains(pRule) and M.Success then
    begin
      Result:= Result + M.Groups[1].Value + (if M.Groups.Count > 2 then M.Groups[2].Value else '') + ',';  // dl:ok concat-in-loop@a521 -- REVIEWED 2026-12-23 STREQFP25B: test helper over a few lint-output lines
    end;
  end;
end;

procedure TDLTV250streqfp25bStreqTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250streqfp25b');
  try
    Fx.Put('src\SeqChar.pas', STREQ_SRC);
    // no index covers the file: the type-blind .scm rule is the one that runs
    var R: TC4Res:= Fx.Run(['lint', Fx.P('src\SeqChar.pas'), '--rule', 'string-equality-comparison']);
    FRec.Add('lint', (R.Code = 0) or (R.Code = 1), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Seq: TArray<string>:= Fx.Text('src\SeqChar.pas').Replace(#13, '').Split([#10]);
    var Hits: string:= HitLines(R.Out, 'string-equality-comparison');
    var Ap: Integer:= LineOf(Seq, 'S1[I] = ''''''''');
    var El: Integer:= LineOf(Seq, 'S1[I] = ''x''');
    var Cl: Integer:= LineOf(Seq, 'if Ch = ''x''');
    var Cr: Integer:= LineOf(Seq, 'if ''x'' = Ch');
    var Gen: Integer:= LineOf(Seq, 'if S1 = S2');
    var Lit: Integer:= LineOf(Seq, 'S1 = ''yes''');
    var Ev: Integer:= LineOf(Seq, 'S1[I] = S2');
    var Cv: Integer:= LineOf(Seq, 'Ch = S2');
    var Br: Integer:= LineOf(Seq, 'Branch = ''x''');
    var Two: Integer:= LineOf(Seq, 'S1 = ''xy''');
    FRec.Add('char_apostrophe', not Hits.Contains(',' + IntToStr(Ap) + ','), 'FP on S1[I] = '''''''' (line ' + IntToStr(Ap) + '), hits ' + Hits);
    FRec.Add('char_element', not Hits.Contains(',' + IntToStr(El) + ','), 'FP on S1[I] = ''x'' (line ' + IntToStr(El) + '), hits ' + Hits);
    FRec.Add('char_var_lhs', not Hits.Contains(',' + IntToStr(Cl) + ','), 'FP on Ch = ''x'' (line ' + IntToStr(Cl) + '), hits ' + Hits);
    FRec.Add('char_var_rhs', not Hits.Contains(',' + IntToStr(Cr) + ','), 'FP on ''x'' = Ch (line ' + IntToStr(Cr) + '), hits ' + Hits);
    FRec.Add('control_vars', Hits.Contains(',' + IntToStr(Gen) + ','), 'genuine S1 = S2 (line ' + IntToStr(Gen) + ') not flagged, hits ' + Hits);
    FRec.Add('control_literal', Hits.Contains(',' + IntToStr(Lit) + ','), 'S1 = literal (line ' + IntToStr(Lit) + ') not flagged, hits ' + Hits);
    FRec.Add('control_element_var', Hits.Contains(',' + IntToStr(Ev) + ','), 'S1[I] = S2 (line ' + IntToStr(Ev) + ') not flagged, hits ' + Hits);
    FRec.Add('control_char_var', Hits.Contains(',' + IntToStr(Cv) + ','), 'Ch = S2 (line ' + IntToStr(Cv) + ') not flagged, hits ' + Hits);
    FRec.Add('control_branch', Hits.Contains(',' + IntToStr(Br) + ','), 'Branch = ''x'' (line ' + IntToStr(Br) + ') not flagged, hits ' + Hits);
    FRec.Add('control_two_chars', Hits.Contains(',' + IntToStr(Two) + ','), 'S1 = ''xy'' (line ' + IntToStr(Two) + ') not flagged, hits ' + Hits);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250streqfp25bStreqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250streqfp25bStreqTest.V250streqfp25bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure TDLTV250streqfp25bStreqTest.HitLinesParenForm;
begin
  Assert.AreEqual(',12,', HitLines('U.pas(12,3): [string-equality-comparison] x', 'string-equality-comparison'));
  Assert.AreEqual(',7,', HitLines('U.pas:7:3 [string-equality-comparison] x', 'string-equality-comparison'), 'the colon form is unchanged');
end;

initialization
  TC4Registry.Add('V250streqfp25bCheck', ['lint', 'char_apostrophe', 'char_element', 'char_var_lhs', 'char_var_rhs', 'control_vars', 'control_literal', 'control_element_var', 'control_char_var', 'control_branch', 'control_two_chars']);
  TDUnitX.RegisterTestFixture(TDLTV250streqfp25bStreqTest);

end.

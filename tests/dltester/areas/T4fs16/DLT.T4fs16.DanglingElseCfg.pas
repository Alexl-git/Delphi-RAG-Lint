unit DLT.T4fs16.DanglingElseCfg;

/// <summary>Twin of run_dangling_else_cfg.ps1: a nested single-statement `if A then if B(out V) then S1 else S2` (typed exprIf by the grammar) must be DECOMPOSED by the CFG builder, not swallowed as one opaque block item -- `lint` reports NO used-before-assignment for the dangling-else shape (Bad) nor for the begin..end shape (Good), while a genuinely unassigned read after an ELSELESS `if Fill(...)` (Unsafe) still reports (positive control: the rule is on).</summary>
/// <remarks>Twin of run_dangling_else_cfg.ps1. Same 3 checks as the runner (1:1). One spawned `lint &lt;file&gt;` on a scratch fixture; the anchor rows are derived from the fixture (LAST match of each routine header, interface + implementation both name it) and the findings are attributed to the routine they fall in, exactly as the runner. The runner's FATAL exit-2 for anchors out of order is a hard failure of the twin's setup. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dangling_else_cfg.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16DanglingElseTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16DanglingElseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  Fixture: array[0..42] of string = (
    'unit uDangle;',
    'interface',
    'function Fill(const A: string; out E: DWord): Boolean;',
    'procedure Bad(const F: string);',
    'procedure Good(const F: string);',
    'procedure Unsafe(const F: string);',
    'implementation',
    'function Fill(const A: string; out E: DWord): Boolean;',
    'begin',
    '  E := Length(A);',
    '  Result := E > 0;',
    'end;',
    'procedure Bad(const F: string);',
    'var',
    '  Err: DWord;',
    'begin',
    '  if F <> '''' then',
    '    if Fill(F, Err) then',
    '      Writeln(''ok'')',
    '    else',
    '      Writeln(Err + 1);',
    'end;',
    'procedure Good(const F: string);',
    'var',
    '  Err: DWord;',
    'begin',
    '  if F <> '''' then',
    '  begin',
    '    if Fill(F, Err) then',
    '      Writeln(''ok'')',
    '    else',
    '      Writeln(Err + 1);',
    '  end;',
    'end;',
    'procedure Unsafe(const F: string);',
    'var',
    '  Err: DWord;',
    'begin',
    '  if F <> '''' then',
    '    Fill(F, Err);',
    '  Writeln(Err + 1);',
    'end;',
    'end.');

/// <summary>The runner's Line-Of: the 1-based row of the LAST line containing pNeedle (0 when none).</summary>
function LastRowOf(const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(Fixture) do
    if Fixture[I].Contains(pNeedle) then
      Result:= I + 1;
end;

procedure TDLT4fs16DanglingElseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-dangling');
  try
    var SB: TStringBuilder:= TStringBuilder.Create;
    try
      for var Ln: string in Fixture do
        SB.Append(Ln).Append(#10);
      Fx.Put('uDangle.pas', SB.ToString);
    finally
      SB.Free;
    end;
    var BadRow: Integer:= LastRowOf('procedure Bad(const F: string);');
    var GoodRow: Integer:= LastRowOf('procedure Good(const F: string);');
    var UnsafeRow: Integer:= LastRowOf('procedure Unsafe(const F: string);');
    if (BadRow >= GoodRow) or (GoodRow >= UnsafeRow) then
      raise EArgumentException.Create('anchor rows not in source order (Bad=' + IntToStr(BadRow) + ' Good=' + IntToStr(GoodRow) + ' Unsafe=' + IntToStr(UnsafeRow) + ')');
    var Res: string:= TT3.Go(Fx, ['lint', Fx.P('uDangle.pas')]).Both;
    var Bad: string:= '';
    var Good: string:= '';
    var Unsafe: string:= '';
    for var M: TMatch in TRegEx.Matches(Res, 'uDangle\.pas:(\d+):(\d+)\s+\[(\w+)\]\s+used-before-assignment') do
    begin
      var Row: Integer:= StrToInt(M.Groups[1].Value);
      var Sep: string:= IntToStr(Row);
      if Row >= UnsafeRow then
        Unsafe:= Unsafe + (if Unsafe = '' then '' else ',') + Sep
      else if Row >= GoodRow then
        Good:= Good + (if Good = '' then '' else ',') + Sep
      else if Row >= BadRow then
        Bad:= Bad + (if Bad = '' then '' else ',') + Sep;
    end;
    FRec.Add('Bad: no used-before-assignment (out arg in the inner condition dominates both branches)', Bad = '', 'rows=' + Bad);
    FRec.Add('Good: no used-before-assignment (the begin..end shape still works)', Good = '', 'rows=' + Good);
    FRec.Add('Unsafe: the rule STILL FIRES on a genuinely unassigned read', Unsafe <> '', 'rows=' + Unsafe);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16DanglingElseTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16DanglingElseTest.T1S16DanglingElseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16DanglingElseCheck', ['Bad: no used-before-assignment (out arg in the inner condition dominates both branches)',
    'Good: no used-before-assignment (the begin..end shape still works)', 'Unsafe: the rule STILL FIRES on a genuinely unassigned read']);
  TDUnitX.RegisterTestFixture(TDLT4fs16DanglingElseTest);

end.

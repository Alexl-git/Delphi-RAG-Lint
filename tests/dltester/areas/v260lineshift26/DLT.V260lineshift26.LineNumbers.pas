unit DLT.V260lineshift26.LineNumbers;

/// <summary>2.6 lane LINESHIFT26: the preprocessor blanked a directive without keeping the line ends inside
/// it, so a conditional written over several lines moved every later symbol of the unit up (System.pas: 1
/// line from line 9432, 5 lines from line 23755). A lone CR in blanked text was lost the same way.</summary>
/// <remarks>Each case is asked twice: Preprocess in process (line ends of the output) and a spawned engine
/// that indexes the unit (symbols.start_line against the line of the source text that holds the name).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Every symbol is recorded on the line that declares it.</summary>
  [TestFixture]
  [Category('v260lineshift26')]
  TDLV260LineShiftTest = class
  strict private
    FRows: string;
    procedure OnItsLine(const pUnit: string);
  public
    /// <summary>Writes one unit per case and indexes the folder, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>An IF, an ELSEIF, a DEFINE and an ENDIF written over several lines
    /// do not move the symbols after them.</summary>
    [Test] procedure P1_MultiLineDirective;
    /// <summary>The same directive inside an inactive branch does not either.</summary>
    [Test] procedure P2_MultiLineDirectiveInInactiveBranch;
    /// <summary>A line that ends in a lone CR is still a line when its branch is inactive or when it lies
    /// inside a directive.</summary>
    [Test] procedure P3_LoneCrInBlankedText;
    /// <summary>Control: one-line directives, an inactive branch, a block comment and a multi-line string
    /// never moved a symbol.</summary>
    [Test] procedure P4_ControlOneLineDirectives;
    /// <summary>The output keeps the length and each line end of the input, and no directive text.</summary>
    [Test] procedure P5_BytesKeepLengthAndLineEnds;
    /// <summary>Control: the CR of a CRLF inside blanked text becomes a space, as before.</summary>
    [Test] procedure P6_CrOfCrLfIsBlanked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Preprocess,
  DRagLint.Preprocess.Types,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  Eol       = #13#10;
  LoneCr    = #13;
  Units     : array[0..3] of string = ('UMulti', 'UInactive', 'ULoneCr', 'UControl');
  ProbesSql = 'select name || ''='' || start_line || '';'' from symbols where kind = ''procedure'' and name like ''Pr%'' order by name';
  CrOfCrLf  = 'const A = 1;'#13#10'{$IFDEF DL_NEVER}'#13#10'x'#13#10'{$ENDIF}'#13#10;

function Proc(const pName: string): string;
begin
  Result:= 'procedure ' + pName + ';' + Eol;
end;

{ The interface text of one case; PrXxx1..n are its probes in source order. }
function CaseBody(const pUnit: string): string;
begin
  if SameText(pUnit, 'UMulti') then
    Result:= Proc('PrMulti1') +
      '{$IF defined(DL_A) or' + Eol + '     defined(DL_B)  or' + Eol + '     defined(DL_C)}' + Eol + Proc('PrMultiOff1') +
      '{$ELSEIF defined(DL_D) or' + Eol + '   not defined(DL_E)}' + Eol + Proc('PrMulti2') + '{$ENDIF defined(DL_A)' + Eol + '}' + Eol +
      Proc('PrMulti3') + '{$DEFINE DL_F' + Eol + '}' + Eol + '{$IFDEF DL_F}' + Eol + Proc('PrMulti4') + '{$ENDIF}' + Eol
  else if SameText(pUnit, 'UInactive') then
    Result:= '{$IFDEF DL_NEVER}' + Eol + '{$IF defined(DL_A) or' + Eol + '  defined(DL_B)}' + Eol + Proc('PrInactiveOff1') +
      '{$ENDIF}' + Eol + '{$ENDIF}' + Eol + Proc('PrInactive1')
  else if SameText(pUnit, 'ULoneCr') then
    Result:= Proc('PrLoneCr1') + '{$IFDEF DL_NEVER}' + Eol + 'one' + LoneCr + 'two' + LoneCr + 'three' + Eol + '{$ENDIF}' + Eol +
      Proc('PrLoneCr2') + '{$IF defined(DL_A) or' + LoneCr + 'defined(DL_B)}' + Eol + '{$ENDIF}' + Eol + Proc('PrLoneCr3')
  else
    Result:= Proc('PrControl1') + '{$IFDEF DL_NEVER}' + Eol + Proc('PrControlOff1') + '{$ELSE}' + Eol + Proc('PrControl2') +
      '{$ENDIF}' + Eol + '{ a comment' + Eol + '  of two lines }' + Eol + 'const' + Eol + '  DlText = ''''''' + Eol + '    one' + Eol +
      '    two' + Eol + '    '''''';' + Eol + Proc('PrControl3');
end;

function UnitText(const pUnit: string): string;
begin
  Result:= 'unit ' + pUnit + ';' + Eol + 'interface' + Eol + CaseBody(pUnit) + 'implementation' + Eol + 'end.' + Eol;
end;

{ The source with every line end (CRLF, lone CR, LF) as one LF. }
function SourceLines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(Eol, #10).Replace(LoneCr, #10).Split([#10]);
end;

procedure TDLV260LineShiftTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v260-lineshift26');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    for var U: string in Units do
    begin
      TDirectory.CreateDirectory(Fx.P('src'));
      TFile.WriteAllBytes(Fx.P('src\' + U + '.pas'), TEncoding.ASCII.GetBytes(UnitText(U)));
    end;
    FRows:= TT4.OutOf(Eng, Fx.Work, ['index', Fx.P('src'), '--db', Fx.P('t.sqlite')]);
    FRows:= FRows + TT4.OutOf(Eng, Fx.Work, ['sql', '--query', ProbesSql, '--db', Fx.P('t.sqlite')]);
  finally
    Fx.Free;
  end;
end;

{ Each probe of pUnit is indexed on its source line; a probe named ..Off.. is not indexed at all. }
procedure TDLV260LineShiftTest.OnItsLine(const pUnit: string);
begin
  var Lines: TArray<string>:= SourceLines(UnitText(pUnit));
  var Asked: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
  begin
    if not Lines[I].StartsWith('procedure ') then Continue;
    var Name: string:= Lines[I].Substring(Length('procedure ')).TrimRight([';']);
    Inc(Asked);
    if Name.Contains('Off') then Assert.IsFalse(FRows.Contains(Name + '='), Name + ' is in an inactive branch: ' + FRows)
    else Assert.IsTrue(FRows.Contains(Format('%s=%d;', [Name, I + 1])), Format('%s expected on line %d: %s', [Name, I + 1, FRows]));
  end;
  Assert.IsTrue(Asked > 1, 'probes asked in ' + pUnit);
end;

procedure TDLV260LineShiftTest.P1_MultiLineDirective;
begin
  OnItsLine('UMulti');
end;

procedure TDLV260LineShiftTest.P2_MultiLineDirectiveInInactiveBranch;
begin
  OnItsLine('UInactive');
end;

procedure TDLV260LineShiftTest.P3_LoneCrInBlankedText;
begin
  OnItsLine('ULoneCr');
end;

procedure TDLV260LineShiftTest.P4_ControlOneLineDirectives;
begin
  OnItsLine('UControl');
end;

procedure TDLV260LineShiftTest.P5_BytesKeepLengthAndLineEnds;
begin
  for var U: string in Units do
  begin
    var Src: TBytes:= TEncoding.ASCII.GetBytes(UnitText(U));
    var Res: TBytes:= Preprocess(Src, TPPOptionsDefault);
    Assert.AreEqual(Length(Src), Length(Res), U + ': length');
    var Before: TBytes:= NormalizeLoneCR(Src);
    var After : TBytes:= NormalizeLoneCR(Res);
    for var I: Integer:= 0 to High(Before) do
    begin
      if (Before[I] = Ord(#10)) <> (After[I] = Ord(#10)) then
        Assert.Fail(Format('%s: line end differs at byte %d', [U, I]));
    end;
    Assert.IsFalse(TEncoding.ASCII.GetString(Res).Contains('defined('), U + ': directive text survived');
  end;
end;

procedure TDLV260LineShiftTest.P6_CrOfCrLfIsBlanked;
begin
  var Res: string:= TEncoding.ASCII.GetString(Preprocess(TEncoding.ASCII.GetBytes(CrOfCrLf), TPPOptionsDefault));
  Assert.AreEqual('const A = 1;'#13#10 + StringOfChar(' ', Length('{$IFDEF DL_NEVER}') + 1) + #10'  '#10 +
    StringOfChar(' ', Length('{$ENDIF}')) + #13#10, Res);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260LineShiftTest);

end.

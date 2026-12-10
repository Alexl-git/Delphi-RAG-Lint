unit DLT.T4bs5.Cols1523Tails;

/// <summary>Twin of run_v1523_COLS-TAILS.ps1 (1.52.3 COLS-TAILS): finding columns are CHARACTER (UTF-16) columns after 2-byte, 3-byte and non-BMP (surrogate pair) characters on every column path -- .scm rule after each width (Q2/Q3/Q4) and after a blanked inactive {$IFDEF} (Q5), field-by-name-in-loop (L1), raise-bare-exception (L2), unconnected-control (A1), hardcoded-string (T1), a .dfm parser-error (D1) and the index DIAG column of the same parse error (D2).</summary>
/// <remarks>Same 10 checks as the runner; each asserts that the expected character column differs from the UTF-8 byte column first, so a byte-column engine fails. The engine is a SPAWNED hermetic engine (DLT.T3s1.Common, as the runner's Get-HermeticEngine). The non-ASCII fixture characters are built from code points, so this unit stays 7-bit. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1523_COLS-TAILS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5Cols1523TailsTest = class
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
    procedure T1Cols1523TailsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common;

const
  PasSrc = 'unit uCols;'#13#10#13#10'interface'#13#10#13#10'uses Classes, Forms, StdCtrls;'#13#10#13#10'type'#13#10'  TForm1 = class(TForm)'#13#10 +
    '    {X~4} Button1: TEdit;'#13#10'  end;'#13#10#13#10'procedure P1(PC: PChar; Q: TObject);'#13#10'procedure Say(const S: string);'#13#10#13#10 +
    'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'uses SysUtils, DB;'#13#10#13#10'procedure Say(const S: string);'#13#10'begin'#13#10 +
    '  if S = '''' then Exit;'#13#10'end;'#13#10#13#10'procedure P1(PC: PChar; Q: TObject);'#13#10'var'#13#10'  S: string;'#13#10'  I: Integer;'#13#10'begin'#13#10 +
    '  S:= ''~2''; S:= StrPas(PC); // Q2'#13#10'  S:= ''~3''; S:= StrPas(PC); // Q3'#13#10'  S:= ''~4''; S:= StrPas(PC); // Q4'#13#10 +
    '  {$IFDEF NEVER_DEFINED_X} ~4~3 {$ENDIF} S:= StrPas(PC); // Q5'#13#10 +
    '  for I:= 0 to 3 do begin S:= ''~4''; S:= TDataSet(Q).FieldByName(''a'').AsString; end; // L1'#13#10 +
    '  for I:= 0 to 3 do begin S:= ''~4~3''; raise Exception.Create(''x''); end; // L2'#13#10 +
    '  Say(''~4~3 is here'' + ''Hello there my friend''); // T1'#13#10'end;'#13#10#13#10'end.';

type
  /// <summary>One finding with its character column.</summary>
  TColFind = record
    Rule: string;
    Line: Integer;
    Col: Integer;
  end;

/// <summary>lint --json of one file of the scratch folder (spawned hermetic engine).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pFile">File name.</param>
/// <param name="pExtra">Extra arguments.</param>
/// <returns>The findings with line and column.</returns>
function LintJ(pFx: TC4Fx; const pFile: string; const pExtra: array of string): TArray<TColFind>;
begin
  Result:= nil;
  var A: TArray<string>:= ['lint', pFx.P(pFile), '--db', pFx.P('cols.sqlite'), '--json'];
  for var S: string in pExtra do
    A:= A + [S];
  var Txt: string:= TT3.Go(pFx, A, True).StdOut;  // dl:ok duplicate-code@b3a0 -- REVIEWED 2026-12-07 DTEST4B: duplicate is in another area (callresolve G3Util); areas stay independent
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));  // dl:ok duplicate-code@dd97 -- REVIEWED 2026-12-07 DTEST4B: duplicate is in another area (doc1 Util); areas stay independent
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
      begin
        var F: TColFind;
        F.Rule:= E.GetValue<string>('rule', '');
        F.Line:= E.GetValue<Integer>('start_line', -1);
        F.Col:= E.GetValue<Integer>('start_col', -1);
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

/// <summary>1-based line number of the line carrying a tag; 0 when absent.</summary>
/// <param name="pLines">The lines.</param>
/// <param name="pTag">The tag.</param>
/// <returns>The line number.</returns>
function LineOf(const pLines: TArray<string>; const pTag: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pTag) then
      Exit(I + 1);
end;

/// <summary>Character (UTF-16) column and UTF-8 byte column of a word on a line (1-based).</summary>
/// <param name="pLine">The line.</param>
/// <param name="pWord">The word.</param>
/// <param name="pChar">The character column.</param>
/// <param name="pByte">The byte column.</param>
procedure Cols(const pLine, pWord: string; out pChar, pByte: Integer);
begin
  var K: Integer:= pLine.IndexOf(pWord);
  pChar:= K + 1;
  pByte:= TEncoding.UTF8.GetByteCount(pLine.Substring(0, K)) + 1;
end;

/// <summary>Checks one finding column against the expected character column.</summary>
/// <param name="pRec">The recorder.</param>
/// <param name="pId">Check id prefix.</param>
/// <param name="pRule">Rule id.</param>
/// <param name="pFinds">The findings.</param>
/// <param name="pLines">The source lines.</param>
/// <param name="pTagLine">Tag identifying the source line.</param>
/// <param name="pWord">Word whose column is expected.</param>
procedure ColCheck(pRec: TC4Rec; const pId, pRule: string; const pFinds: TArray<TColFind>; const pLines: TArray<string>; const pTagLine, pWord: string);
begin
  var Ln: Integer:= LineOf(pLines, pTagLine);
  var Cc, Cb: Integer;
  Cols(pLines[Ln - 1], pWord, Cc, Cb);
  var Hit: TArray<Integer>:= nil;
  for var F: TColFind in pFinds do
    if (F.Rule = pRule) and (F.Line = Ln) then
      Hit:= Hit + [F.Col];
  pRec.Add(pId + ' ' + pRule + ' at the character column', (Cc <> Cb) and (Length(Hit) >= 1) and (Hit[0] = Cc),
    'line ' + IntToStr(Ln) + ' want char col ' + IntToStr(Cc) + ' (byte col ' + IntToStr(Cb) + ') got=' + (if Length(Hit) > 0 then IntToStr(Hit[0]) else '-'));
end;

procedure TDLT4bs5Cols1523TailsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5cols');
  try
    var C2: string:= #$FC;
    var C3: string:= #$20AC;
    var C4: string:= #$D83D#$DE00;
    var PasText: string:= PasSrc.Replace('~2', C2).Replace('~3', C3).Replace('~4', C4);
    var Utf8: TEncoding:= TUTF8Encoding.Create(False);
    try
      TFile.WriteAllBytes(Fx.P('uCols.pas'), Utf8.GetBytes(PasText));
      var DfmText: string:= 'object Form1: TForm1'#13#10'  Caption = ''' + C4 + C3 + C2 + ''''#13#10'  object Button1: TButton'#13#10'    Caption = ''' + C4 + ''' @@@'#13#10'  end'#13#10'end'#13#10;
      TFile.WriteAllBytes(Fx.P('uCols.dfm'), Utf8.GetBytes(DfmText));
      var Idx: string:= TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.P('cols.sqlite')], True).Both;
      var PasF: TArray<TColFind>:= LintJ(Fx, 'uCols.pas', ['--full-rules']);
      var TxtF: TArray<TColFind>:= LintJ(Fx, 'uCols.pas', ['--enable', 'hardcoded-string']);
      var DfmF: TArray<TColFind>:= LintJ(Fx, 'uCols.dfm', ['--full-rules']);
      var PasLines: TArray<string>:= PasText.Split([#13#10]);
      var DfmLines: TArray<string>:= DfmText.Split([#13#10]);
      ColCheck(FRec, 'Q2', 'deprecated-rtl-function', PasF, PasLines, '// Q2', 'StrPas');
      ColCheck(FRec, 'Q3', 'deprecated-rtl-function', PasF, PasLines, '// Q3', 'StrPas');
      ColCheck(FRec, 'Q4', 'deprecated-rtl-function', PasF, PasLines, '// Q4', 'StrPas');
      ColCheck(FRec, 'Q5', 'deprecated-rtl-function', PasF, PasLines, '// Q5', 'StrPas');
      ColCheck(FRec, 'L1', 'field-by-name-in-loop', PasF, PasLines, '// L1', 'FieldByName');
      ColCheck(FRec, 'L2', 'raise-bare-exception', PasF, PasLines, '// L2', 'raise');
      ColCheck(FRec, 'A1', 'unconnected-control', PasF, PasLines, 'Button1: TEdit', 'Button1');
      ColCheck(FRec, 'T1', 'hardcoded-string', TxtF, PasLines, '// T1', '''Hello');
      ColCheck(FRec, 'D1', 'parser-error', DfmF, DfmLines, '@@@', '@@@');
      var Dl: Integer:= LineOf(DfmLines, '@@@');
      var Dcc, Dcb: Integer;
      Cols(DfmLines[Dl - 1], '@@@', Dcc, Dcb);
      var Dcol: Integer:= -1;
      var Mt: TMatch:= TRegEx.Match(Idx, 'uCols\.dfm\((\d+),(\d+)\): parse error');
      if Mt.Success then
        Dcol:= StrToInt(Mt.Groups[2].Value);
      FRec.Add('D2 index DIAG for the .dfm parse error prints the character column', (Dcc <> Dcb) and (Dcol = Dcc), 'want ' + IntToStr(Dcc) + ' (byte ' + IntToStr(Dcb) + ') got=' + IntToStr(Dcol));
    finally
      Utf8.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5Cols1523TailsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5Cols1523TailsTest.T1Cols1523TailsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Cols1523TailsCheck', ['Q2 deprecated-rtl-function at the character column', 'Q3 deprecated-rtl-function at the character column',
    'Q4 deprecated-rtl-function at the character column', 'Q5 deprecated-rtl-function at the character column', 'L1 field-by-name-in-loop at the character column',
    'L2 raise-bare-exception at the character column', 'A1 unconnected-control at the character column', 'T1 hardcoded-string at the character column',
    'D1 parser-error at the character column', 'D2 index DIAG for the .dfm parse error prints the character column']);
  TDUnitX.RegisterTestFixture(TDLT4bs5Cols1523TailsTest);

end.

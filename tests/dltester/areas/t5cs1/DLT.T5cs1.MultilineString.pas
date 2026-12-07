unit DLT.T5cs1.MultilineString;

/// <summary>Twin of run_multiline_string.ps1: P1: Delphi 12+ multi-line string literals (triple-quote, five-quote, with an odd apostrophe, an open brace, (* and a {$IFDEF} inside) must neither make the unit unparseable nor let the preprocessor treat the body as code: control uPlain.pas comes out of preprocess-file byte-identical and lints clean; uMl.pas keeps its byte length (offset identity) and every LF, lints with no syntax/parser error, indexes with exit 0, its routine after the {$IFDEF}-bearing literal has its body at line 36 and the literal text is harvested into string_literals.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. Every engine call is a SPAWNED engine; the two fixture units are written in the scratch folder (ASCII, CRLF) from the runner here-strings; sql answers are read as JSON (rows[][], row_count). Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_multiline_string.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1MultilineStringTest = class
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
    procedure T1MultilineStringCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T5cs1.Common;

const
  ID_01 = 'uPlain preprocess-file output is byte-identical to the input';
  ID_02 = 'uPlain lints with no syntax/parser error';
  ID_03 = 'offset identity: preprocess-file output length = input length';
  ID_04 = 'every LF preserved';
  ID_05 = 'uMl lints with no syntax/parser error';
  ID_06 = 'index exits 0';
  ID_07 = 'After (the routine behind the IFDEF-bearing literal) has its body at line 36';
  ID_08 = 'the Page literal text is harvested (content kept)';

procedure TDLT5cs1MultilineStringTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1mlstr');
  try
    TT5.PutAscii(Fx.P('uMl.pas'), [
      'unit uMl;',
      '',
      'interface',
      '',
      'function Page: string;',
      'function Five: string;',
      'function Guarded: string;',
      'function After: Integer;',
      '',
      'implementation',
      '',
      'function Page: string;',
      'begin',
      '  Result := ''''''',
      '    <html lang="en">',
      '    it''s a { brace and a (* star',
      '    ''''''',
      '    + ''tail'';',
      'end;',
      '',
      'function Five: string;',
      'begin',
      '  Result := ''''''''''',
      '    holds '''''' inside',
      '    '''''''''';',
      'end;',
      '',
      'function Guarded: string;',
      'begin',
      '  Result := ''''''',
      '    {$IFDEF NEVER_DEFINED}',
      '    text',
      '    '''''';',
      'end;',
      '',
      'function After: Integer;',
      'begin',
      '  Result := 42;',
      'end;',
      '',
      'end.']);
    TT5.PutAscii(Fx.P('uPlain.pas'), [
      'unit uPlain;',
      '',
      'interface',
      '',
      'function Q: string;',
      '',
      'implementation',
      '',
      'function Q: string;',
      'begin',
      '  Result := '''''''' + ''it''''s'' + '''' + ''''''x'''''';',
      'end;',
      '',
      'end.']);
    var Db: string:= Fx.P('mlstr.sqlite');
    var Ex: Integer;
    var PlainIn: TBytes:= TFile.ReadAllBytes(Fx.P('uPlain.pas'));
    var PlainOut: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', Fx.P('uPlain.pas')], 'uPlain.pp', Ex);
    FRec.Add(ID_01, TT5.BytesEqual(PlainIn, PlainOut), 'in=' + IntToStr(Length(PlainIn)) + ' out=' + IntToStr(Length(PlainOut)));
    var Pl: string:= TT3.Go(Fx, ['lint', Fx.P('uPlain.pas')]).Both;
    FRec.Add(ID_02, not C4Rx(Pl, 'syntax-error|parser-error'));
    var MlIn: TBytes:= TFile.ReadAllBytes(Fx.P('uMl.pas'));
    var MlOut: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', Fx.P('uMl.pas')], 'uMl.pp', Ex);
    FRec.Add(ID_03, Length(MlIn) = Length(MlOut), 'in=' + IntToStr(Length(MlIn)) + ' out=' + IntToStr(Length(MlOut)));
    var LfIn: Integer:= 0;
    var LfOut: Integer:= 0;
    for var B: Byte in MlIn do
      if B = BYTE_LF then
        Inc(LfIn);
    for var B: Byte in MlOut do
      if B = BYTE_LF then
        Inc(LfOut);
    FRec.Add(ID_04, LfIn = LfOut, 'in=' + IntToStr(LfIn) + ' out=' + IntToStr(LfOut));
    var Ml: string:= TT3.Go(Fx, ['lint', Fx.P('uMl.pas')]).Both;
    FRec.Add(ID_05, not C4Rx(Ml, 'syntax-error|parser-error'));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', ExcludeTrailingPathDelimiter(Fx.Work), '--db', Db]);
    FRec.Add(ID_06, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    var Found36: Boolean:= False;
    var LinesTxt: string:= '';
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['sql', '--db', Db, '--query',
      'select coalesce(impl_start_line, 0) from symbols where name = ''After'' and kind = ''function''', '--json']).StdOut);
    try
      var Rows: TJSONValue:= (if J <> nil then J.FindValue('rows') else nil);
      if Rows is TJSONArray then
        for var Row: TJSONValue in TJSONArray(Rows) do
          if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) then
          begin
            var V: string:= TJSONArray(Row).Items[0].Value;
            LinesTxt:= LinesTxt + V + ',';
            if V = '36' then
              Found36:= True;
          end;
    finally
      J.Free;
    end;
    FRec.Add(ID_07, Found36, 'impl_start_line: ' + LinesTxt);
    var RowCount: Integer:= 0;
    var J2: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['sql', '--db', Db, '--query',
      'select text from string_literals where text like ''%html lang%''', '--json']).StdOut);
    try
      if (J2 <> nil) and (J2.FindValue('row_count') <> nil) then
        RowCount:= StrToIntDef(J2.FindValue('row_count').Value, 0);
    finally
      J2.Free;
    end;
    FRec.Add(ID_08, RowCount >= 1, 'rows=' + IntToStr(RowCount));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1MultilineStringTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1MultilineStringTest.T1MultilineStringCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MultilineStringCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08]);
  TDUnitX.RegisterTestFixture(TDLT5cs1MultilineStringTest);

end.

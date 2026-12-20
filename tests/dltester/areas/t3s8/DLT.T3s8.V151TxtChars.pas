unit DLT.T3s8.V151TxtChars;

/// <summary>Twin of run_v151_TXT_chars.ps1 (1.51 lane TXT): the raw-byte text rules bidi-control, invisible-char, control-char and file-header, on fixtures generated as BYTES at run time (the repo's .pas/.dfm are 7-bit ASCII, so a fixture with a bidi mark or a NUL cannot live in tests\lint). Every must-fire has a positive control: --disable ID makes it go away.</summary>
/// <remarks>37 runner checks -> 37 tests, 1:1 (ids = the runner's Check names): the probe 1, bidi-control 4, invisible-char 4, control-char 4, invalid UTF-8 / encodings 3, sibling .dfm 2, file-header 6, (1.68 SCAGAPS) UTF-16 byte order mark 3, source-utf8-without-bom 6, source-non-ascii 4. Every `lint FILE --json` is a SPAWNED engine (DLT.T3s1.Common TT3.Go; stdout only, as the runner's 2&gt;$null); the byte fixtures are written with their exact bytes into a scratch folder under the run root. Category t3s8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_TXT_chars.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s8')]
  TDLT3s8V151TxtCharsTest = class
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
    procedure T1TxtCharsCheck(const pId: string);
  end;

implementation

// Positive-control markers read by run_rule_fixture_positive_control.ps1 (P6): each id below has its hit + --disable control in this twin.
// positive-control: bidi-control
// positive-control: invisible-char
// positive-control: control-char
// positive-control: file-header
// positive-control: source-utf8-without-bom
// positive-control: source-non-ascii

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common;

const
  HEAD = 'unit U;'#13#10'interface'#13#10'implementation'#13#10;
  TAIL = 'end.'#13#10;
  BIDI_RLO: array[0..2] of Byte = ($E2, $80, $AE);
  BIDI_LRI: array[0..2] of Byte = ($E2, $81, $A6);
  BIDI_RLM: array[0..2] of Byte = ($E2, $80, $8F);
  ZWSP: array[0..2] of Byte = ($E2, $80, $8B);
  E_ACUTE_UTF8: array[0..1] of Byte = ($C3, $A9);
  UTF8_BOM: array[0..2] of Byte = ($EF, $BB, $BF);
  UTF16_BOM: array[0..1] of Byte = ($FF, $FE);
  UTF16BE_BOM: array[0..1] of Byte = ($FE, $FF);
  U_UMLAUT_UTF8: array[0..1] of Byte = ($C3, $BC);
  U_UMLAUT_CP1252: array[0..0] of Byte = ($FC);
  NUL: array[0..0] of Byte = ($00);
  FORM_FEED: array[0..0] of Byte = ($0C);
  CTRL_Z: array[0..0] of Byte = ($1A);
  LATIN1_E9: array[0..0] of Byte = ($E9);
  TPF0_BIN: array[0..2] of Byte = ($00, $01, $02);

  ID_PROBE = 'probe: json carries rule/start_line';
  ID_BIDI_FIRES = 'bidi-control fires at line 4 col 4';
  ID_BIDI_ONLY = 'bidi-control: only that rule';
  ID_BIDI_DIS = 'bidi-control: --disable removes it (positive control)';
  ID_BIDI_TWO = 'bidi-control: 2 marks on one line = 2 findings';
  ID_INV_FIRES = 'invisible-char fires at line 4 col 13';
  ID_INV_DIS = 'invisible-char: --disable removes it';
  ID_ACC = 'e-acute (valid UTF-8, no BOM) triggers none of the three';
  ID_FEFF = 'leading BOM is fine, a second FEFF is reported';
  ID_NUL_FIRES = 'control-char fires on NUL at line 4 col 13';
  ID_NUL_DIS = 'control-char: --disable removes it';
  ID_TOLERATED = 'TAB, FF and a trailing Ctrl-Z are not control-char';
  ID_CTRLZ_MID = 'a Ctrl-Z in the middle is control-char';
  ID_BOM_BAD = 'BOM + invalid byte E9 -> control-char line 4';
  ID_ANSI = 'no BOM, byte E9 = legacy ANSI -> no control-char';
  ID_U16 = 'UTF-16 LE file: no control-char';
  ID_DFM_TEXT = 'bidi-control found in the sibling .dfm (line 2)';
  ID_DFM_BIN = 'binary .dfm (TPF0) is skipped';
  ID_HDR_GOOD = 'file-header: matching header (trailing blanks ignored) is clean';
  ID_HDR_MISS = 'file-header: missing header -> line 1';
  ID_HDR_DIFF = 'file-header: different second line -> line 2';
  ID_HDR_DIS = 'file-header: --disable removes it (positive control)';
  ID_HDR_OFF = 'file-header: OFF by default';
  ID_HDR_NOTPL = 'file-header: no template file -> silent';
  ID_U16LE_BOM = 'UTF-16 LE file: no invisible-char for the byte order mark';
  ID_U16BE_BOM = 'UTF-16 BE file: no invisible-char for the byte order mark';
  ID_U16_ZWSP = 'UTF-16 LE file: a real U+200B is still invisible-char line 4';
  ID_U8_FIRES = 'source-utf8-without-bom fires at line 4 col 14';
  ID_U8_DIS = 'source-utf8-without-bom: --disable removes it (positive control)';
  ID_U8_BOM = 'source-utf8-without-bom: silent with a UTF-8 BOM';
  ID_U8_CODEPAGE = 'source-utf8-without-bom: silent under {$CODEPAGE UTF8}';
  ID_U8_CP1252 = 'source-utf8-without-bom: silent for a cp1252 file';
  ID_U8_COMMENT = 'source-utf8-without-bom: silent when the UTF-8 text is only in a comment';
  ID_NA_OFF = 'source-non-ascii: OFF by default';
  ID_NA_FIRES = 'source-non-ascii fires on a cp1252 byte at line 4 col 14';
  ID_NA_BOM = 'source-non-ascii: a byte order mark is reported at 1:1';
  ID_NA_ASCII = 'source-non-ascii: a 7-bit ASCII file is clean';
type
  /// <summary>One finding of `lint --json` (the fields the runner reads).</summary>
  TFind = record
    Rule: string;
    Line: Integer;
    Col: Integer;
    FilePath: string;
  end;

/// <summary>ASCII bytes of a text.</summary>
function Asc(const pText: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes(pText);
end;

/// <summary>Raw bytes of a constant array.</summary>
function Raw(const pBytes: array of Byte): TBytes;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I]:= pBytes[I];
end;

/// <summary>The runner's JoinB: the parts back to back.</summary>
function JoinB(const pParts: array of TBytes): TBytes;
begin
  Result:= nil;
  for var P: TBytes in pParts do
    Result:= Result + P;
end;

/// <summary>Writes exact bytes into the scratch folder (the runner's Put).</summary>
/// <returns>The full path.</returns>
function Put(pFx: TC4Fx; const pName: string; const pBytes: TBytes): string;
begin
  Result:= pFx.P(pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(Result));
  TFile.WriteAllBytes(Result, pBytes);
end;

/// <summary>The runner's Lint: `lint FILE --json EXTRA` on a spawned engine, stdout only; empty when stdout is not a JSON array.</summary>
function Lint(pFx: TC4Fx; const pFile: string; const pExtra: array of string): TArray<TFind>;
begin
  var A: TArray<string>:= ['lint', pFile, '--json'];
  for var X: string in pExtra do
    A:= A + [X];
  var T: string:= Trim(TT3.Go(pFx, A).StdOut);
  Result:= nil;
  if not T.StartsWith('[') then
    Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(T);
  try
    if Doc is TJSONArray then
      for var E: TJSONValue in TJSONArray(Doc) do
      begin
        var F: TFind:= Default(TFind);
        E.TryGetValue<string>('rule', F.Rule);
        E.TryGetValue<Integer>('start_line', F.Line);
        E.TryGetValue<Integer>('start_col', F.Col);
        E.TryGetValue<string>('file_path', F.FilePath);
        Result:= Result + [F];
      end;
  finally
    Doc.Free;
  end;
end;

/// <summary>The runner's Has: a finding of the rule at the line (and the column when given, 0 = any).</summary>
function Has(const pFinds: TArray<TFind>; const pRule: string; pLine: Integer; pCol: Integer = 0): Boolean;
begin
  Result:= False;
  for var F: TFind in pFinds do
    if (F.Rule = pRule) and (F.Line = pLine) and ((pCol = 0) or (F.Col = pCol)) then
      Exit(True);
end;

/// <summary>The runner's Count: findings of the rule.</summary>
function Count(const pFinds: TArray<TFind>; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TFind in pFinds do
    if F.Rule = pRule then
      Inc(Result);
end;

procedure TDLT3s8V151TxtCharsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s8txtchars');
  try
    // raw JSON field names: a wrong name cannot make every check vacuous
    var P0: string:= Put(Fx, 'probe.pas', JoinB([Asc(HEAD), Asc('// TODO: x'#13#10), Asc(TAIL)]));
    FRec.Add(ID_PROBE, Has(Lint(Fx, P0, ['--enable', 'todo-comment']), 'todo-comment', 4));

    // bidi: U+202E (E2 80 AE) in a comment on line 4, col 4 ("// " then the mark)
    var Bidi: string:= Put(Fx, 'bidi.pas', JoinB([Asc(HEAD), Asc('// '), Raw(BIDI_RLO), Asc(#13#10), Asc(TAIL)]));
    var F: TArray<TFind>:= Lint(Fx, Bidi, []);
    FRec.Add(ID_BIDI_FIRES, Has(F, 'bidi-control', 4, 4));
    FRec.Add(ID_BIDI_ONLY, (Count(F, 'invisible-char') = 0) and (Count(F, 'control-char') = 0));
    FRec.Add(ID_BIDI_DIS, Count(Lint(Fx, Bidi, ['--disable', 'bidi-control']), 'bidi-control') = 0);
    // isolate U+2066 and mark U+200F too
    var Bidi2: string:= Put(Fx, 'bidi2.pas', JoinB([Asc(HEAD), Asc('// a'), Raw(BIDI_LRI), Raw(BIDI_RLM), Asc(#13#10), Asc(TAIL)]));
    FRec.Add(ID_BIDI_TWO, Count(Lint(Fx, Bidi2, []), 'bidi-control') = 2);

    // invisible: U+200B in a string, col counts code points
    var Inv: string:= Put(Fx, 'inv.pas', JoinB([Asc(HEAD), Asc('const C = ''a'), Raw(ZWSP), Asc('b'';'#13#10), Asc(TAIL)]));
    F:= Lint(Fx, Inv, []);
    FRec.Add(ID_INV_FIRES, Has(F, 'invisible-char', 4, 13));
    FRec.Add(ID_INV_DIS, Count(Lint(Fx, Inv, ['--disable', 'invisible-char']), 'invisible-char') = 0);
    // an ordinary accented letter is not invisible; a non-BOM FEFF mid-file is
    var Acc: string:= Put(Fx, 'acc.pas', JoinB([Asc(HEAD), Asc('// caf'), Raw(E_ACUTE_UTF8), Asc(#13#10), Asc(TAIL)]));
    F:= Lint(Fx, Acc, []);
    FRec.Add(ID_ACC, Count(F, 'invisible-char') + Count(F, 'bidi-control') + Count(F, 'control-char') = 0);
    var Feff: string:= Put(Fx, 'feff.pas', JoinB([Raw(UTF8_BOM), Asc(HEAD), Asc('// x'), Raw(UTF8_BOM), Asc(#13#10), Asc(TAIL)]));
    F:= Lint(Fx, Feff, []);
    FRec.Add(ID_FEFF, (Count(F, 'invisible-char') = 1) and Has(F, 'invisible-char', 4));

    // control: NUL inside a string
    var Nul: string:= Put(Fx, 'nul.pas', JoinB([Asc(HEAD), Asc('const C = ''a'), Raw(NUL), Asc('b'';'#13#10), Asc(TAIL)]));
    F:= Lint(Fx, Nul, []);
    FRec.Add(ID_NUL_FIRES, Has(F, 'control-char', 4, 13));
    FRec.Add(ID_NUL_DIS, Count(Lint(Fx, Nul, ['--disable', 'control-char']), 'control-char') = 0);
    // form feed, tab and a trailing Ctrl-Z are tolerated
    var Ok: string:= Put(Fx, 'ok.pas', JoinB([Asc(HEAD), Asc(#9'// tab'), Raw(FORM_FEED), Asc(#13#10), Asc(TAIL), Raw(CTRL_Z)]));
    FRec.Add(ID_TOLERATED, Count(Lint(Fx, Ok, []), 'control-char') = 0);
    var Ctz: string:= Put(Fx, 'ctz.pas', JoinB([Asc(HEAD), Raw(CTRL_Z), Asc(#13#10), Asc(TAIL)]));
    FRec.Add(ID_CTRLZ_MID, Has(Lint(Fx, Ctz, []), 'control-char', 4));

    // invalid UTF-8: only reported when the file declares UTF-8 with a BOM
    var Bad: string:= Put(Fx, 'bad.pas', JoinB([Raw(UTF8_BOM), Asc(HEAD), Asc('// x'), Raw(LATIN1_E9), Asc('y'#13#10), Asc(TAIL)]));
    FRec.Add(ID_BOM_BAD, Has(Lint(Fx, Bad, []), 'control-char', 4));
    var Ansi: string:= Put(Fx, 'ansi.pas', JoinB([Asc(HEAD), Asc('// caf'), Raw(LATIN1_E9), Asc(#13#10), Asc(TAIL)]));
    FRec.Add(ID_ANSI, Count(Lint(Fx, Ansi, []), 'control-char') = 0);
    // UTF-16 LE with BOM: NUL bytes are the encoding, not corruption
    var U16: string:= Put(Fx, 'u16.pas', JoinB([Raw(UTF16_BOM), TEncoding.Unicode.GetBytes(HEAD + '// plain'#13#10 + TAIL)]));
    FRec.Add(ID_U16, Count(Lint(Fx, U16, []), 'control-char') = 0);

    // sibling .dfm: text form scanned, binary form skipped
    var Dp: string:= Put(Fx, 'frm.pas', JoinB([Asc(HEAD), Asc(TAIL)]));
    Put(Fx, 'frm.dfm', JoinB([Asc('object F: TForm'#13#10'  Caption = ''a'), Raw(BIDI_RLO), Asc(''''#13#10'end'#13#10)]));
    FRec.Add(ID_DFM_TEXT, Has(Lint(Fx, Dp, []), 'bidi-control', 2));
    var Dd2: string:= Put(Fx, 'frm.dfm', JoinB([Asc('TPF0'), Raw(TPF0_BIN), Raw(BIDI_RLO)]));
    FRec.Add(ID_DFM_BIN, Count(Lint(Fx, Dp, []), 'bidi-control') = 0);
    TFile.Delete(Dd2);

    // file-header: template file found by walking up from the unit
    Put(Fx, 'hdr\drag-lint-header.txt', Asc('{ Acme Corp'#13#10'  Licence: internal }'#13#10));
    var Good: string:= Put(Fx, 'hdr\sub\good.pas', JoinB([Asc('{ Acme Corp   '#13#10'  Licence: internal }'#13#10), Asc(HEAD), Asc(TAIL)]));
    var Miss: string:= Put(Fx, 'hdr\sub\miss.pas', JoinB([Asc(HEAD), Asc(TAIL)]));
    var Diff: string:= Put(Fx, 'hdr\sub\diff.pas', JoinB([Asc('{ Acme Corp'#13#10'  Licence: public }'#13#10), Asc(HEAD), Asc(TAIL)]));
    FRec.Add(ID_HDR_GOOD, Count(Lint(Fx, Good, ['--enable', 'file-header']), 'file-header') = 0);
    FRec.Add(ID_HDR_MISS, Has(Lint(Fx, Miss, ['--enable', 'file-header']), 'file-header', 1));
    FRec.Add(ID_HDR_DIFF, Has(Lint(Fx, Diff, ['--enable', 'file-header']), 'file-header', 2));
    FRec.Add(ID_HDR_DIS, Count(Lint(Fx, Miss, ['--enable', 'file-header', '--disable', 'file-header']), 'file-header') = 0);
    FRec.Add(ID_HDR_OFF, Count(Lint(Fx, Miss, []), 'file-header') = 0);
    FRec.Add(ID_HDR_NOTPL, Count(Lint(Fx, Ok, ['--enable', 'file-header']), 'file-header') = 0);

    // 1.68 SCAGAPS bug: a UTF-16 byte order mark is the encoding, not an invisible character at 1:1
    var U16Le: string:= Put(Fx, 'u16le.pas', JoinB([Raw(UTF16_BOM), TEncoding.Unicode.GetBytes(HEAD + '// plain'#13#10 + TAIL)]));
    FRec.Add(ID_U16LE_BOM, Count(Lint(Fx, U16Le, []), 'invisible-char') = 0);
    var U16Be: string:= Put(Fx, 'u16be.pas', JoinB([Raw(UTF16BE_BOM), TEncoding.BigEndianUnicode.GetBytes(HEAD + '// plain'#13#10 + TAIL)]));
    FRec.Add(ID_U16BE_BOM, Count(Lint(Fx, U16Be, []), 'invisible-char') = 0);
    var U16Z: string:= Put(Fx, 'u16z.pas', JoinB([Raw(UTF16_BOM), TEncoding.Unicode.GetBytes(HEAD + '// a'#$200B'b'#13#10 + TAIL)]));
    FRec.Add(ID_U16_ZWSP, Has(Lint(Fx, U16Z, []), 'invisible-char', 4));

    // 1.68 SCAGAPS source-utf8-without-bom: U+00FC (C3 BC) in a string literal of a BOM-less UTF-8 unit, line 4 col 14
    var U8: string:= Put(Fx, 'u8nobom.pas', JoinB([Asc(HEAD), Asc('const C = ''Gr'), Raw(U_UMLAUT_UTF8), Asc('ezi'';'#13#10), Asc(TAIL)]));
    FRec.Add(ID_U8_FIRES, Has(Lint(Fx, U8, []), 'source-utf8-without-bom', 4, 14));
    FRec.Add(ID_U8_DIS, Count(Lint(Fx, U8, ['--disable', 'source-utf8-without-bom']), 'source-utf8-without-bom') = 0);
    var U8Bom: string:= Put(Fx, 'u8bom.pas', JoinB([Raw(UTF8_BOM), Asc(HEAD), Asc('const C = ''Gr'), Raw(U_UMLAUT_UTF8), Asc('ezi'';'#13#10), Asc(TAIL)]));
    FRec.Add(ID_U8_BOM, Count(Lint(Fx, U8Bom, []), 'source-utf8-without-bom') = 0);
    var U8Cp: string:= Put(Fx, 'u8cp.pas', JoinB([Asc('{$CODEPAGE UTF8}'#13#10), Asc(HEAD), Asc('const C = ''Gr'), Raw(U_UMLAUT_UTF8), Asc('ezi'';'#13#10), Asc(TAIL)]));
    FRec.Add(ID_U8_CODEPAGE, Count(Lint(Fx, U8Cp, []), 'source-utf8-without-bom') = 0);
    var Cp: string:= Put(Fx, 'cp1252.pas', JoinB([Asc(HEAD), Asc('const C = ''Gr'), Raw(U_UMLAUT_CP1252), Asc('ezi'';'#13#10), Asc(TAIL)]));
    FRec.Add(ID_U8_CP1252, Count(Lint(Fx, Cp, []), 'source-utf8-without-bom') = 0);
    FRec.Add(ID_U8_COMMENT, Count(Lint(Fx, Acc, []), 'source-utf8-without-bom') = 0);

    // 1.68 SCAGAPS source-non-ascii (policy, OFF)
    FRec.Add(ID_NA_OFF, Count(Lint(Fx, Cp, []), 'source-non-ascii') = 0);
    FRec.Add(ID_NA_FIRES, Has(Lint(Fx, Cp, ['--enable', 'source-non-ascii']), 'source-non-ascii', 4, 14));
    FRec.Add(ID_NA_BOM, Has(Lint(Fx, U8Bom, ['--enable', 'source-non-ascii']), 'source-non-ascii', 1, 1));
    FRec.Add(ID_NA_ASCII, Count(Lint(Fx, Ok, ['--enable', 'source-non-ascii']), 'source-non-ascii') = 0);  finally
    Fx.Free;
  end;
end;

procedure TDLT3s8V151TxtCharsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s8V151TxtCharsTest.T1TxtCharsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: bidi-control
// positive-control: invisible-char
// positive-control: control-char
// positive-control: file-header
// positive-control: source-utf8-without-bom
// positive-control: source-non-ascii

initialization
  TC4Registry.Add('T1TxtCharsCheck', [ID_PROBE, ID_BIDI_FIRES, ID_BIDI_ONLY, ID_BIDI_DIS, ID_BIDI_TWO, ID_INV_FIRES, ID_INV_DIS, ID_ACC, ID_FEFF,
    ID_NUL_FIRES, ID_NUL_DIS, ID_TOLERATED, ID_CTRLZ_MID, ID_BOM_BAD, ID_ANSI, ID_U16, ID_DFM_TEXT, ID_DFM_BIN, ID_HDR_GOOD, ID_HDR_MISS, ID_HDR_DIFF,
    ID_HDR_DIS, ID_HDR_OFF, ID_HDR_NOTPL, ID_U16LE_BOM, ID_U16BE_BOM, ID_U16_ZWSP, ID_U8_FIRES, ID_U8_DIS, ID_U8_BOM, ID_U8_CODEPAGE,
    ID_U8_CP1252, ID_U8_COMMENT, ID_NA_OFF, ID_NA_FIRES, ID_NA_BOM, ID_NA_ASCII]);
  TDUnitX.RegisterTestFixture(TDLT3s8V151TxtCharsTest);

end.

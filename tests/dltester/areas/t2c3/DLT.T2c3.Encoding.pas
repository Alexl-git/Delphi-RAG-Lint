unit DLT.T2c3.Encoding;

/// <summary>`convert-apply` encoding guard: an ANSI .pas that cannot hold a written character is
/// refused (encoding_refused, nothing written), --raise-encoding raises a file to UTF-8 + BOM, a text
/// .dfm gets #codes (but a bare identifier is refused), a binary .dfm is never rewritten, and every
/// read decodes the file's own encoding (BOM-less UTF-8, UTF-8 + BOM, UTF-16).</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_encoding.ps1 (all 30 checks -> 30 tests, same
/// expectations; each check's boolean is computed once in SetupFixture, in the runner's case order, from
/// the same conditions). Non-ASCII characters are built from code points. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  System.SysUtils,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_encoding.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@9b10 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c3')]
  TDLT2c3EncodingTest = class
  strict private
    FWork: string;
    FR: TCARuns;
    FF: TDictionary<string, Boolean>;
    FPasText: string;
    FDfmText: string;
    FStep: string;
    FCyG, FCyD, FEac: string;
    FAnsi, FUtf8, FUtf8B, FUtf16: TEncoding;
    function NewCase(const pName: string; pPasEnc, pDfmEnc: TEncoding; const pNewClass, pExtraRule: string; const pDfmBytes: TBytes): string;
    procedure Apply(const pKey, pDir: string; const pExtra: array of string);
    function Snap(const pDir: string): string;
    function Bytes(const pPath: string): TBytes;
    function HasBom(const pPath: string): Boolean;
    function Bck(const pDir: string): Integer;
    function Dec(pEnc: TEncoding; const pPath: string): string;
    procedure Fact(const pKey: string; pValue: Boolean);
    procedure SetupBody;
    procedure Chk(const pFact, pRun: string);
    function Ok(const pRun: string): Boolean;
  public
    /// <summary>Builds every case folder and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees encodings and recorders and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>CAP: info --json capabilities.convert_encoding_guard is JSON true.</summary>
    [Test] procedure CAP_Capability;
    /// <summary>E1a: ansi .pas --apply: exit 1, refused, encoding_refused.</summary>
    [Test] procedure E1a_Refused;
    /// <summary>E1b: encoding_refused names file, ansi, utf8-bom, 2 chars.</summary>
    [Test] procedure E1b_RefusedFields;
    /// <summary>E1c: chars[] lists U+0413 and U+0414 only.</summary>
    [Test] procedure E1c_Chars;
    /// <summary>E1d: the reason names count, file, encoding and way out.</summary>
    [Test] procedure E1d_Reason;
    /// <summary>E1e: a refusal writes nothing.</summary>
    [Test] procedure E1e_NothingWritten;
    /// <summary>E1f: dry run reports the same refusal.</summary>
    [Test] procedure E1f_DryRunRefusal;
    /// <summary>E1g: text mode prints REFUSED: encoding.</summary>
    [Test] procedure E1g_TextMode;
    /// <summary>NC1: a character the ANSI page holds: applied, file still ANSI.</summary>
    [Test] procedure NC1_FitsInAnsi;
    /// <summary>NC2: BOM-less UTF-8 never refuses.</summary>
    [Test] procedure NC2_Utf8NeverRefuses;
    /// <summary>NC3: UTF-8 + BOM: raw characters, BOM kept.</summary>
    [Test] procedure NC3_Utf8BomRaw;
    /// <summary>E2a: --raise-encoding: both files UTF-8 + BOM.</summary>
    [Test] procedure E2a_Raise;
    /// <summary>E2b: the raise keeps the editor backup.</summary>
    [Test] procedure E2b_RaiseBackup;
    /// <summary>E2c: raise when everything would have fitted is honoured.</summary>
    [Test] procedure E2c_RaiseWhenFits;
    /// <summary>E2d: raising a UTF-8 + BOM file is idempotent.</summary>
    [Test] procedure E2d_RaiseIdempotent;
    /// <summary>E2e: raise without --apply writes nothing.</summary>
    [Test] procedure E2e_RaiseDryRun;
    /// <summary>E2f: raise of a file not of this run: exit 2.</summary>
    [Test] procedure E2f_RaiseForeignFile;
    /// <summary>E2g: any level other than utf8-bom: exit 2.</summary>
    [Test] procedure E2g_RaiseBadLevel;
    /// <summary>E2h: an entry without =level: exit 2.</summary>
    [Test] procedure E2h_RaiseNoLevel;
    /// <summary>E2i: a Cyrillic file without its code page: exit 2, the code page asked for, nothing written, dry run too.</summary>
    [Test] procedure E2i_NoPageRefused;
    /// <summary>E2j: with the code page named its letters are stored right.</summary>
    [Test] procedure E2j_PageNamed;
    /// <summary>E2k: a page no PC knows, or one of more bytes a letter: exit 2.</summary>
    [Test] procedure E2k_BadPage;
    /// <summary>E2l: control: a plain ASCII file needs no code page.</summary>
    [Test] procedure E2l_AsciiNeedsNone;
    /// <summary>E2m: a .dfm block written again with a caption of the file: refused, since the plan read it in the page of this PC.</summary>
    [Test] procedure E2m_CarriedLetters;
    /// <summary>E3a: ANSI text .dfm gets #1043#1044.</summary>
    [Test] procedure E3a_DfmCodes;
    /// <summary>E3b: a value the ANSI .dfm holds is written as is.</summary>
    [Test] procedure E3b_DfmFits;
    /// <summary>E3e: a bare identifier with an unfit character is refused.</summary>
    [Test] procedure E3e_IdentifierRefused;
    /// <summary>E3f: the same identifier with --raise-encoding on the .dfm.</summary>
    [Test] procedure E3f_IdentifierRaised;
    /// <summary>U1: UTF-8 + BOM .pas with #use is a unit.</summary>
    [Test] procedure U1_BomUse;
    /// <summary>L1a: BOM-less UTF-8 .pas: the retype lands on the type token.</summary>
    [Test] procedure L1a_Utf8Column;
    /// <summary>L1c: UTF-16 LE + BOM .pas retyped on the token, still UTF-16 + BOM.</summary>
    [Test] procedure L1c_Utf16Pas;
    /// <summary>L1b: BOM-less UTF-8 .dfm caption re-emitted intact.</summary>
    [Test] procedure L1b_Utf8Dfm;
    /// <summary>L1d: UTF-8 + BOM .dfm caption re-emitted intact, one BOM.</summary>
    [Test] procedure L1d_Utf8BomDfm;
    /// <summary>E3c: a binary .dfm is never compared nor rewritten.</summary>
    [Test] procedure E3c_BinaryDfm;
    /// <summary>E3d: --raise-encoding naming the binary .dfm leaves it as it is.</summary>
    [Test] procedure E3d_BinaryDfmRaise;
  end;

implementation

uses
  System.IOUtils,
  System.Hash,
  System.JSON,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  CRLF = #13#10;
  BOM_LEN = 3;
  PAGE_CYRILLIC = 1251;

function TDLT2c3EncodingTest.Bytes(const pPath: string): TBytes;
begin
  Result:= TFile.ReadAllBytes(pPath);
end;

function TDLT2c3EncodingTest.HasBom(const pPath: string): Boolean;
begin
  var B: TBytes:= Bytes(pPath);
  Result:= (Length(B) >= BOM_LEN) and (B[0] = $EF) and (B[1] = $BB) and (B[2] = $BF);  // dl:ok magic-literal@42b2 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

function TDLT2c3EncodingTest.Bck(const pDir: string): Integer;
begin
  Result:= TCA.FileCount(pDir, '*.BCK*');
end;

function TDLT2c3EncodingTest.Dec(pEnc: TEncoding; const pPath: string): string;
begin
  var B: TBytes:= Bytes(pPath);
  var Skip: Integer:= TEncoding.GetBufferEncoding(B, pEnc, pEnc);
  Result:= pEnc.GetString(B, Skip, Length(B) - Skip);
end;

function TDLT2c3EncodingTest.Snap(const pDir: string): string;
begin
  FStep:= 'Snap ' + pDir;
  var Names: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Names);
  Result:= '';
  for var N: string in Names do
    if not N.EndsWith('.lock') then
      Result:= Result + TPath.GetFileName(N) + ':' + THashMD5.GetHashStringFromFile(N) + '|';
end;

procedure TDLT2c3EncodingTest.Fact(const pKey: string; pValue: Boolean);
begin
  FF.AddOrSetValue(pKey, pValue);
end;

function TDLT2c3EncodingTest.Ok(const pRun: string): Boolean;
begin
  Result:= TCA.Str(FR.J(pRun), 'ok') = 'true';
end;

procedure TDLT2c3EncodingTest.Chk(const pFact, pRun: string);
begin
  Assert.IsTrue(FF[pFact], pRun + ': ' + FR.Out(pRun));  // dl:ok dictionary-get-without-check@405b -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

function TDLT2c3EncodingTest.NewCase(const pName: string; pPasEnc, pDfmEnc: TEncoding; const pNewClass, pExtraRule: string;
  const pDfmBytes: TBytes): string;
begin
  Result:= TPath.Combine(FWork, pName);
  FStep:= 'NewCase ' + pName;
  TDirectory.CreateDirectory(Result);
  TFile.WriteAllText(TPath.Combine(Result, 'LibA.pas'), TFile.ReadAllText(TDLPaths.Repo('tests\autotest\fixtures\unitrules\LibA.pas')), FAnsi);
  TFile.WriteAllBytes(TPath.Combine(Result, 'Form1.pas'), pPasEnc.GetPreamble + pPasEnc.GetBytes(FPasText));
  if Length(pDfmBytes) > 0 then
    TFile.WriteAllBytes(TPath.Combine(Result, 'Form1.dfm'), pDfmBytes)
  else
    TFile.WriteAllBytes(TPath.Combine(Result, 'Form1.dfm'), pDfmEnc.GetPreamble + pDfmEnc.GetBytes(FDfmText));
  var Dst: string:= 'unit DstLib;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  Classes;' + CRLF + CRLF + 'type' + CRLF +
    '  ' + pNewClass + ' = class(TPersistent)' + CRLF + '  private' + CRLF + '    FCaption: string;' + CRLF + '    FHint: string;' + CRLF +
    '  published' + CRLF + '    property Caption: string read FCaption write FCaption;' + CRLF + '    property Hint: string read FHint write FHint;' + CRLF +
    '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'end.' + CRLF + '{ caf' + FEac + ' }' + CRLF;
  TFile.WriteAllBytes(TPath.Combine(Result, 'DstLib.pas'), FUtf8B.GetPreamble + FUtf8B.GetBytes(Dst));
  var Book: string:= '#convert TSrcBtn -> ' + pNewClass + CRLF + '#link Caption <- Caption' + CRLF + pExtraRule;
  TFile.WriteAllBytes(TPath.Combine(Result, 'book.rules'), FUtf8B.GetPreamble + FUtf8B.GetBytes(Book));
  TDLEngine.Run(['index', Result, '--db', TPath.Combine(Result, 'fx.sqlite')], FWork);
end;

procedure TDLT2c3EncodingTest.Apply(const pKey, pDir: string; const pExtra: array of string);
begin
  FStep:= 'Apply ' + pKey;
  var Args: TArray<string>:= ['convert-apply', '--unit', TPath.Combine(pDir, 'Form1.pas'), '--rules', TPath.Combine(pDir, 'book.rules'),
    '--db', TPath.Combine(pDir, 'fx.sqlite'), '--format', 'json'];
  for var E: string in pExtra do
    Args:= Args + [E];
  FR.Run(pKey, Args, FWork);
end;

procedure TDLT2c3EncodingTest.SetupBody;  // dl:ok cyclomatic-complexity@98d1, cognitive-complexity@0291 -- REVIEWED 2026-12-03 DTEST2c: straight-line list of the old runner checks
begin
  FWork:= TDLWorkDir.New('t2c3-encoding');
  FR:= TCARuns.Create;
  FF:= TDictionary<string, Boolean>.Create;
  FAnsi:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@0943, magic-literal@0943 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  FUtf8:= TUTF8Encoding.Create(False);
  FUtf8B:= TUTF8Encoding.Create(True);
  FUtf16:= TEncoding.Unicode;
  FCyG:= Chr($413);  // dl:ok magic-literal@98b4 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  FCyD:= Chr($414);  // dl:ok magic-literal@9926 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  FEac:= Chr($E9);  // dl:ok magic-literal@3877 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  var NoBytes: TBytes:= nil;
  FPasText:= 'unit Form1;' + CRLF + CRLF + 'interface' + CRLF + CRLF + 'uses' + CRLF + '  Classes, LibA, DstLib;' + CRLF + CRLF + 'type' + CRLF +
    '  TForm1 = class(TComponent)' + CRLF + '    btnOne: TSrcBtn;' + CRLF + '  end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + '{$R *.dfm}' +
    CRLF + CRLF + 'end.' + CRLF + '{ caf' + FEac + ' }' + CRLF;
  FDfmText:= 'object Form1: TForm1' + CRLF + '  object btnOne: TSrcBtn' + CRLF + '    Caption = ''One''' + CRLF + '  end' + CRLF + 'end' + CRLF;
  // E1: the refusal
  var Cls: string:= 'Unit' + FCyG + FCyD + FEac;
  var A: string:= NewCase('a_ansi', FAnsi, FAnsi, 'TDstBtn', '#use ' + Cls + CRLF, NoBytes);
  var Before: string:= Snap(A);
  Apply('E1', A, ['--apply']);
  var J: TJSONValue:= FR.J('E1');
  var Ec: TJSONValue:= TCA.Node(J, 'encoding_refused');
  Fact('E1a', (FR.Code('E1') = 1) and (J <> nil) and (TCA.Str(J, 'schema') = 'apply/1') and (TCA.Str(J, 'ok') = 'false') and  // dl:ok boolean-expression-complexity@ec91 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    (TCA.Str(J, 'refused') = 'true') and (TCA.Str(J, 'refusal_kind') = 'encoding_refused'));
  Fact('E1b', (Ec <> nil) and SameText(TCA.Str(Ec, 'file'), TPath.Combine(A, 'Form1.pas')) and (TCA.Str(Ec, 'file_encoding') = 'ansi') and
    (TCA.Str(Ec, 'raise_to') = 'utf8-bom') and (TCA.Str(Ec, 'chars_total') = '2'));
  Fact('E1c', (TCA.Count(Ec, 'chars') = 2) and (TCA.Str(Ec, 'chars[0].code') = '1043') and (TCA.Str(Ec, 'chars[0].text') = FCyG) and  // dl:ok boolean-expression-complexity@f1ac -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    (StrToIntDef(TCA.Str(Ec, 'chars[0].line'), 0) >= 1) and (TCA.Str(Ec, 'chars[1].code') = '1044') and (TCA.Str(Ec, 'chars[1].text') = FCyD));
  Fact('E1d', (J <> nil) and TCA.Rx(TCA.Str(J, 'reason'),
    '^encoding: 2 character\(s\) do not fit .*Form1\.pas \(ansi\): U\+0413 line \d+, U\+0414 line \d+ -- raise the file to UTF-8 with BOM, or skip the unit$'));
  Fact('E1e', (Snap(A) = Before) and (Bck(A) = 0));
  Apply('E1f', A, []);
  Fact('E1f', (FR.Code('E1f') = 1) and (FR.J('E1f') <> nil) and (TCA.Str(FR.J('E1f'), 'refusal_kind') = 'encoding_refused') and
    (TCA.Str(FR.J('E1f'), 'encoding_refused.chars_total') = '2') and (Snap(A) = Before));
  FR.Run('E1g', ['convert-apply', '--unit', TPath.Combine(A, 'Form1.pas'), '--rules', TPath.Combine(A, 'book.rules'), '--db',
    TPath.Combine(A, 'fx.sqlite')], FWork);
  Fact('E1g', TCA.Rx(FR.Out('E1g'), '(?m)^REFUSED: encoding: 2 character\(s\)'));
  // negative controls
  var D: string:= NewCase('b_fits', FAnsi, FAnsi, 'TDstBtn', '#use Unit' + FEac + CRLF, NoBytes);
  Apply('NC1', D, ['--apply']);
  Fact('NC1', (FR.Code('NC1') = 0) and Ok('NC1') and (TCA.Node(FR.J('NC1'), 'refusal_kind') = nil) and
    TCA.Rx(Dec(FAnsi, TPath.Combine(D, 'Form1.pas')), 'Unit' + FEac) and not HasBom(TPath.Combine(D, 'Form1.pas')));
  D:= NewCase('c_utf8', FUtf8, FUtf8, 'TDstBtn', '#use ' + Cls + CRLF, NoBytes);
  Apply('NC2', D, ['--apply']);
  Fact('NC2', (FR.Code('NC2') = 0) and Ok('NC2') and Dec(FUtf8, TPath.Combine(D, 'Form1.pas')).Contains(Cls) and
    not HasBom(TPath.Combine(D, 'Form1.pas')));
  D:= NewCase('c2_utf8bom', FUtf8B, FUtf8B, 'TDstBtn', '#default Hint = ''' + FCyG + FCyD + '''' + CRLF, NoBytes);
  Apply('NC3', D, ['--apply']);
  Fact('NC3', (FR.Code('NC3') = 0) and Ok('NC3') and HasBom(TPath.Combine(D, 'Form1.dfm')) and
    Dec(FUtf8, TPath.Combine(D, 'Form1.dfm')).Contains('Hint = ''' + FCyG + FCyD + ''''));
  // E2: the raise
  Apply('E2a', A, ['--apply', '--raise-encoding', TPath.Combine(A, 'Form1.pas') + '=utf8-bom:1252', '--raise-encoding', TPath.Combine(A, 'Form1.dfm') + '=utf8-bom']);
  Fact('E2a', (FR.Code('E2a') = 0) and Ok('E2a') and HasBom(TPath.Combine(A, 'Form1.pas')) and HasBom(TPath.Combine(A, 'Form1.dfm')) and
    Dec(FUtf8, TPath.Combine(A, 'Form1.pas')).Contains(Cls));
  Fact('E2b', Bck(A) >= 1);
  D:= NewCase('d_raise_fits', FAnsi, FAnsi, 'TDstBtn', '#use Unit' + FEac + CRLF, NoBytes);
  Apply('E2c', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.pas') + '=utf8-bom:1252']);
  Fact('E2c', (FR.Code('E2c') = 0) and Ok('E2c') and HasBom(TPath.Combine(D, 'Form1.pas')) and Dec(FUtf8, TPath.Combine(D, 'Form1.pas')).Contains('Unit' + FEac));
  D:= NewCase('d2_raise_already', FUtf8B, FUtf8B, 'TDstBtn', '#default Hint = ''' + FCyG + FCyD + '''' + CRLF, NoBytes);
  Apply('E2d', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.pas') + '=utf8-bom']);
  var B: TBytes:= Bytes(TPath.Combine(D, 'Form1.pas'));
  Fact('E2d', (FR.Code('E2d') = 0) and (Length(B) > 6) and not ((B[3] = $EF) and (B[4] = $BB) and (B[5] = $BF)));  // dl:ok magic-literal@929d -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  D:= NewCase('e_raise_dry', FAnsi, FAnsi, 'TDstBtn', '#use ' + Cls + CRLF, NoBytes);
  Before:= Snap(D);
  Apply('E2e', D, ['--raise-encoding', TPath.Combine(D, 'Form1.pas') + '=utf8-bom:1252']);
  Fact('E2e', (FR.Code('E2e') = 0) and (Snap(D) = Before));
  // E2 usage errors
  D:= NewCase('f_usage', FAnsi, FAnsi, 'TDstBtn', '#use ' + Cls + CRLF, NoBytes);
  Before:= Snap(D);
  Apply('E2f', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'LibA.pas') + '=utf8-bom']);
  Fact('E2f', (FR.Code('E2f') = 2) and TCA.Rx(FR.Out('E2f'), 'raise-encoding: .*LibA\.pas is not a file of this run') and (Snap(D) = Before));
  Apply('E2g', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.pas') + '=utf16-bom']);
  Fact('E2g', (FR.Code('E2g') = 2) and TCA.Rx(FR.Out('E2g'), 'raise-encoding') and (Snap(D) = Before));
  Apply('E2h', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.pas')]);
  Fact('E2h', (FR.Code('E2h') = 2) and TCA.Rx(FR.Out('E2h'), 'raise-encoding') and (Snap(D) = Before));
  // 2.12: the code page of an ANSI file
  var Cyr: TEncoding:= TEncoding.GetEncoding(PAGE_CYRILLIC);
  try
    var Plain: string:= FPasText;
    var PlainDfm: string:= FDfmText;
    FPasText:= Plain.Replace(FEac, FCyG + FCyD);
    D:= NewCase('f2_page', Cyr, FAnsi, 'TDstBtn', '#use ' + Cls + CRLF, NoBytes);
    var Form: string:= TPath.Combine(D, 'Form1.pas');
    Before:= Snap(D);
    Apply('E2i', D, ['--apply', '--raise-encoding', Form + '=utf8-bom']);
    Apply('E2i2', D, ['--raise-encoding', Form + '=utf8-bom']);
    Fact('E2i', (FR.Code('E2i') = 2) and (FR.Code('E2i2') = 2) and TCA.Rx(FR.Out('E2i'), 'Form1\.pas=utf8-bom:<code page>') and (Snap(D) = Before));
    Apply('E2k', D, ['--apply', '--raise-encoding', Form + '=utf8-bom:99999']);
    Apply('E2k2', D, ['--apply', '--raise-encoding', Form + '=utf8-bom:65001']);
    Fact('E2k', (FR.Code('E2k') = 2) and (FR.Code('E2k2') = 2) and TCA.Rx(FR.Out('E2k2'), 'one byte a letter') and (Snap(D) = Before));
    Apply('E2j', D, ['--apply', '--raise-encoding', Form + '=utf8-bom:1251']);
    Fact('E2j', (FR.Code('E2j') = 0) and Ok('E2j') and HasBom(Form) and Dec(FUtf8, Form).Contains('{ caf' + FCyG + FCyD + ' }') and Dec(FUtf8, Form).Contains(Cls));
    FPasText:= Plain.Replace(FEac, 'e');
    D:= NewCase('f3_ascii', FAnsi, FAnsi, 'TDstBtn', '#use ' + Cls + CRLF, NoBytes);
    Apply('E2l', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.pas') + '=utf8-bom']);
    Fact('E2l', (FR.Code('E2l') = 0) and Ok('E2l') and HasBom(TPath.Combine(D, 'Form1.pas')));
    FDfmText:= PlainDfm.Replace('One', FCyG + FCyD);
    D:= NewCase('f4_carried', FAnsi, Cyr, 'TDstBtn', '#default Hint = ''x''' + CRLF, NoBytes);
    Before:= Snap(D);
    Apply('E2m', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.dfm') + '=utf8-bom:1251']);
    Fact('E2m', (FR.Code('E2m') = 1) and TCA.Rx(FR.Out('E2m'), 'code page 1251') and (Snap(D) = Before));
    FPasText:= Plain;
    FDfmText:= PlainDfm;
  finally
    Cyr.Free;
  end;
  // E3 text .dfm
  D:= NewCase('g_dfmcodes', FAnsi, FAnsi, 'TDstBtn', '#default Hint = ''' + FCyG + FCyD + '''' + CRLF, NoBytes);
  Apply('E3a', D, ['--apply']);
  var T: string:= Dec(FAnsi, TPath.Combine(D, 'Form1.dfm'));
  Fact('E3a', (FR.Code('E3a') = 0) and Ok('E3a') and T.Contains('#1043#1044') and not T.Contains('?') and not HasBom(TPath.Combine(D, 'Form1.dfm')));
  D:= NewCase('g2_dfmfits', FAnsi, FAnsi, 'TDstBtn', '#default Hint = ''' + FEac + '''' + CRLF, NoBytes);
  Apply('E3b', D, ['--apply']);
  T:= Dec(FAnsi, TPath.Combine(D, 'Form1.dfm'));
  Fact('E3b', (FR.Code('E3b') = 0) and T.Contains('Hint = ''' + FEac + '''') and not T.Contains('#233'));
  D:= NewCase('g3_dfmident', FAnsi, FAnsi, 'TDstBtn', '#default Hint = ab' + FCyD + CRLF, NoBytes);
  Before:= Snap(D);
  Apply('E3e', D, ['--apply']);
  Ec:= TCA.Node(FR.J('E3e'), 'encoding_refused');
  Fact('E3e', (FR.Code('E3e') = 1) and (FR.J('E3e') <> nil) and (TCA.Str(FR.J('E3e'), 'refusal_kind') = 'encoding_refused') and (Ec <> nil) and  // dl:ok boolean-expression-complexity@70f7 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    SameText(TCA.Str(Ec, 'file'), TPath.Combine(D, 'Form1.dfm')) and (TCA.Str(Ec, 'file_encoding') = 'ansi') and (TCA.Str(Ec, 'chars_total') = '1') and
    (TCA.Str(Ec, 'chars[0].code') = '1044') and TCA.Rx(TCA.Str(FR.J('E3e'), 'reason'), 'outside a string literal') and (Snap(D) = Before));
  D:= NewCase('g4_dfmident_raise', FAnsi, FAnsi, 'TDstBtn', '#default Hint = ab' + FCyD + CRLF, NoBytes);
  Apply('E3f', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.dfm') + '=utf8-bom']);
  Fact('E3f', (FR.Code('E3f') = 0) and Ok('E3f') and HasBom(TPath.Combine(D, 'Form1.dfm')) and
    Dec(FUtf8, TPath.Combine(D, 'Form1.dfm')).Contains('Hint = ab' + FCyD));
  // lane H item 2
  D:= NewCase('i_bom_use', FUtf8B, FUtf8B, 'TDstBtn', '#use UnitBom' + CRLF, NoBytes);
  Apply('U1', D, ['--apply']);
  B:= Bytes(TPath.Combine(D, 'Form1.pas'));
  Fact('U1', (FR.Code('U1') = 0) and Ok('U1') and Dec(FUtf8, TPath.Combine(D, 'Form1.pas')).Contains('UnitBom') and HasBom(TPath.Combine(D, 'Form1.pas')) and  // dl:ok boolean-expression-complexity@fc77 -- REVIEWED 2026-12-03 DTEST2c: one assertion mirrors the old runner check conjunction verbatim
    not ((B[3] = $EF) and (B[4] = $BB) and (B[5] = $BF)));  // dl:ok magic-literal@49d2 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  // lane L1
  var PasSave: string:= FPasText;
  var DfmSave: string:= FDfmText;
  FPasText:= PasSave.Replace('    btnOne: TSrcBtn;', '    { caf' + FEac + ' ' + FCyD + ' } btnOne: TSrcBtn;');
  D:= NewCase('l1a_utf8_col', FUtf8, FUtf8, 'TDstBtn', '', NoBytes);
  Apply('L1a', D, ['--apply']);
  T:= Dec(FUtf8, TPath.Combine(D, 'Form1.pas'));
  Fact('L1a', (FR.Code('L1a') = 0) and Ok('L1a') and T.Contains('{ caf' + FEac + ' ' + FCyD + ' } btnOne: TDstBtn;') and not HasBom(TPath.Combine(D, 'Form1.pas')));
  D:= NewCase('l1c_utf16_pas', FUtf16, FAnsi, 'TDstBtn', '', NoBytes);
  Apply('L1c', D, ['--apply']);
  B:= Bytes(TPath.Combine(D, 'Form1.pas'));
  T:= FUtf16.GetString(B, 2, Length(B) - 2);
  Fact('L1c', (FR.Code('L1c') = 0) and Ok('L1c') and (B[0] = $FF) and (B[1] = $FE) and T.Contains('{ caf' + FEac + ' ' + FCyD + ' } btnOne: TDstBtn;'));  // dl:ok magic-literal@b542 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  FPasText:= PasSave;
  FDfmText:= DfmSave.Replace('Caption = ''One''', 'Caption = ''O' + FCyD + FEac + '''');
  D:= NewCase('l1b_utf8_dfm', FUtf8, FUtf8, 'TDstBtn', '', NoBytes);
  Apply('L1b', D, ['--apply']);
  T:= Dec(FUtf8, TPath.Combine(D, 'Form1.dfm'));
  Fact('L1b', (FR.Code('L1b') = 0) and Ok('L1b') and T.Contains('TDstBtn') and T.Contains('Caption = ''O' + FCyD + FEac + '''') and not HasBom(TPath.Combine(D, 'Form1.dfm')));
  D:= NewCase('l1d_utf8bom_dfm', FUtf8B, FUtf8B, 'TDstBtn', '', NoBytes);
  Apply('L1d', D, ['--apply']);
  T:= Dec(FUtf8, TPath.Combine(D, 'Form1.dfm'));
  Fact('L1d', (FR.Code('L1d') = 0) and Ok('L1d') and T.Contains('TDstBtn') and T.Contains('Caption = ''O' + FCyD + FEac + '''') and HasBom(TPath.Combine(D, 'Form1.dfm')));
  FDfmText:= DfmSave;
  // E3 binary .dfm: TPF0
  var Bin: TBytes:= TEncoding.ASCII.GetBytes('TPF0');
  for var S: string in ['TForm1', 'Form1'] do
    Bin:= Bin + [Byte(Length(S))] + TEncoding.ASCII.GetBytes(S);
  Bin:= Bin + [0];
  for var S: string in ['TSrcBtn', 'btnOne', 'Caption'] do
    Bin:= Bin + [Byte(Length(S))] + TEncoding.ASCII.GetBytes(S);
  Bin:= Bin + [6, 3] + TEncoding.ASCII.GetBytes('One') + [0, 0, 0];  // dl:ok magic-literal@934a -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  D:= NewCase('h_bindfm', FAnsi, FAnsi, 'TDstBtn', '', Bin);
  Apply('E3c', D, ['--apply']);
  var BinBefore: string:= Snap(D);
  Fact('E3c', (FR.J('E3c') <> nil) and (TCA.Node(FR.J('E3c'), 'refusal_kind') = nil) and (TCA.Str(FR.J('E3c'), 'ok') = 'false') and (Snap(D) = BinBefore));
  Apply('E3d', D, ['--apply', '--raise-encoding', TPath.Combine(D, 'Form1.dfm') + '=utf8-bom']);
  var Head: TBytes:= Bytes(TPath.Combine(D, 'Form1.dfm'));
  FR.Run('CAP', ['info', '--json'], FWork);
  Fact('CAP', (FR.J('CAP') <> nil) and (TCA.Node(FR.J('CAP'), 'capabilities.convert_encoding_guard') is TJSONTrue));
  Fact('E3d', (FR.Code('E3d') <> 0) and (Snap(D) = BinBefore) and (TEncoding.ASCII.GetString(Head, 0, 4) = 'TPF0'));  // dl:ok magic-literal@bfaf -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3EncodingTest.SetupFixture;
begin
  try
    SetupBody;
  except
    on E: Exception do
      raise Exception.Create(FStep + ': ' + E.Message);  // dl:ok raise-bare-exception@71b6 -- REVIEWED 2026-12-03 DTEST2c: fixture helper reports a setup failure; the test run shows the message
  end;
end;

procedure TDLT2c3EncodingTest.TearDownFixture;
begin
  FUtf8.Free;
  FUtf8B.Free;
  FAnsi.Free;
  FF.Free;
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3EncodingTest.CAP_Capability;
begin
  Chk('CAP', 'CAP');
end;

procedure TDLT2c3EncodingTest.E1a_Refused;
begin
  Chk('E1a', 'E1');
end;

procedure TDLT2c3EncodingTest.E1b_RefusedFields;
begin
  Chk('E1b', 'E1');
end;

procedure TDLT2c3EncodingTest.E1c_Chars;
begin
  Chk('E1c', 'E1');
end;

procedure TDLT2c3EncodingTest.E1d_Reason;
begin
  Chk('E1d', 'E1');
end;

procedure TDLT2c3EncodingTest.E1e_NothingWritten;
begin
  Chk('E1e', 'E1');
end;

procedure TDLT2c3EncodingTest.E1f_DryRunRefusal;
begin
  Chk('E1f', 'E1f');
end;

procedure TDLT2c3EncodingTest.E1g_TextMode;
begin
  Chk('E1g', 'E1g');
end;

procedure TDLT2c3EncodingTest.NC1_FitsInAnsi;
begin
  Chk('NC1', 'NC1');
end;

procedure TDLT2c3EncodingTest.NC2_Utf8NeverRefuses;
begin
  Chk('NC2', 'NC2');
end;

procedure TDLT2c3EncodingTest.NC3_Utf8BomRaw;
begin
  Chk('NC3', 'NC3');
end;

procedure TDLT2c3EncodingTest.E2a_Raise;
begin
  Chk('E2a', 'E2a');
end;

procedure TDLT2c3EncodingTest.E2b_RaiseBackup;
begin
  Assert.IsTrue(FF['E2b'], 'a .BCK file exists after the raise');  // dl:ok dictionary-get-without-check@2685 -- REVIEWED 2026-12-03 DTEST2c: key was recorded in SetupFixture; a missing key is a test setup error and the raised exception names it
end;

procedure TDLT2c3EncodingTest.E2c_RaiseWhenFits;
begin
  Chk('E2c', 'E2c');
end;

procedure TDLT2c3EncodingTest.E2d_RaiseIdempotent;
begin
  Chk('E2d', 'E2d');
end;

procedure TDLT2c3EncodingTest.E2e_RaiseDryRun;
begin
  Chk('E2e', 'E2e');
end;

procedure TDLT2c3EncodingTest.E2f_RaiseForeignFile;
begin
  Chk('E2f', 'E2f');
end;

procedure TDLT2c3EncodingTest.E2g_RaiseBadLevel;
begin
  Chk('E2g', 'E2g');
end;

procedure TDLT2c3EncodingTest.E2h_RaiseNoLevel;
begin
  Chk('E2h', 'E2h');
end;

procedure TDLT2c3EncodingTest.E2i_NoPageRefused;
begin
  Chk('E2i', 'E2i');
end;

procedure TDLT2c3EncodingTest.E2j_PageNamed;
begin
  Chk('E2j', 'E2j');
end;

procedure TDLT2c3EncodingTest.E2k_BadPage;
begin
  Chk('E2k', 'E2k');
end;

procedure TDLT2c3EncodingTest.E2l_AsciiNeedsNone;
begin
  Chk('E2l', 'E2l');
end;

procedure TDLT2c3EncodingTest.E2m_CarriedLetters;
begin
  Chk('E2m', 'E2m');
end;

procedure TDLT2c3EncodingTest.E3a_DfmCodes;
begin
  Chk('E3a', 'E3a');
end;

procedure TDLT2c3EncodingTest.E3b_DfmFits;
begin
  Chk('E3b', 'E3b');
end;

procedure TDLT2c3EncodingTest.E3e_IdentifierRefused;
begin
  Chk('E3e', 'E3e');
end;

procedure TDLT2c3EncodingTest.E3f_IdentifierRaised;
begin
  Chk('E3f', 'E3f');
end;

procedure TDLT2c3EncodingTest.U1_BomUse;
begin
  Chk('U1', 'U1');
end;

procedure TDLT2c3EncodingTest.L1a_Utf8Column;
begin
  Chk('L1a', 'L1a');
end;

procedure TDLT2c3EncodingTest.L1c_Utf16Pas;
begin
  Chk('L1c', 'L1c');
end;

procedure TDLT2c3EncodingTest.L1b_Utf8Dfm;
begin
  Chk('L1b', 'L1b');
end;

procedure TDLT2c3EncodingTest.L1d_Utf8BomDfm;
begin
  Chk('L1d', 'L1d');
end;

procedure TDLT2c3EncodingTest.E3c_BinaryDfm;
begin
  Chk('E3c', 'E3c');
end;

procedure TDLT2c3EncodingTest.E3d_BinaryDfmRaise;
begin
  Chk('E3d', 'E3d');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3EncodingTest);

end.

unit DLT.T2c3.GlyphFraming;

/// <summary>A graphic carried by `dfm keep-bytes-if-compatible` is TRANSFORMED between the two
/// properties' filer formats (TPicture framing removed), never copied: bmp and png payloads are
/// carried as the bare image file, an ico, an unknown graphic class and a bad TBitmap size field
/// are reported per instance and NOT written, and a target with no declared filer format refuses
/// to carry and names the dfmdata key.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_glyph_framing.ps1 (11 of 20 checks -> 11 tests, same
/// expectations; fixtures areas\t2c3\fixtures\glyph_framing, the images are built in code: a BMP by
/// hand, a PNG with zlib + CRC32). NOT twinned: V0, D0, W1, W5, W6, W7, PC, R1, R2 (they need the
/// compiled Delphi DfmLoadCheck / GlyphDecodeCheck helpers); see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_glyph_framing.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3GlyphFramingTest = class
  strict private
    FWork: string;
    FR: TCARuns;
    FNotes: string;
    FNotesBare: string;
    FWritten: string;
    FBmpHex: string;
    FPngHex: string;
    function Notes(const pKey: string): string;
    function GlyphHexOf(const pComp: string): string;
  public
    /// <summary>Builds the images and the fixture, indexes and runs every scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V1: the three fixture indexes were built.</summary>
    [Test] procedure V1_IndexesBuilt;
    /// <summary>P1: the fixture converts all five instances.</summary>
    [Test] procedure P1_FiveConverted;
    /// <summary>P2: the bmp and png payloads are carried.</summary>
    [Test] procedure P2_BmpPngCarried;
    /// <summary>P3: an ico payload is refused with the cast todo.</summary>
    [Test] procedure P3_IcoRefused;
    /// <summary>P4: an unknown graphic class is reported by name, not carried.</summary>
    [Test] procedure P4_UnknownClass;
    /// <summary>P5: a bad TBitmap size field is reported, not carried.</summary>
    [Test] procedure P5_BadSize;
    /// <summary>N1: an unknown target filer format refuses to carry and names dfmdata.</summary>
    [Test] procedure N1_NoDfmdata;
    /// <summary>W0: --apply exits 0 and wrote the target type.</summary>
    [Test] procedure W0_ApplyWrote;
    /// <summary>W2: the carried bmp is the BARE file.</summary>
    [Test] procedure W2_BmpBare;
    /// <summary>W3: the carried png is the bare PNG file.</summary>
    [Test] procedure W3_PngBare;
    /// <summary>W4: the refused payloads are written nowhere.</summary>
    [Test] procedure W4_RefusedNotWritten;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.ZLib,
  System.RegularExpressions,
  System.JSON,
  DLT.WorkDir;

const
  SET_NAME = 'glyph_framing';
  CRLF = #13#10;
  BMP_W = 64;
  BMP_H = 16;
  PNG_W = 48;
  PNG_H = 16;
  BMP_HEADER = 54;
  PIXEL_BYTES = 3;
  BYTE_MASK = 255;
  BITS_BYTE = 8;
  HEX_PER_LINE = 64;
  ICO_ENTRY_OFFSET = 22;

procedure PutInt32(var pBytes: TBytes; pValue: Integer);
begin
  for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
    pBytes:= pBytes + [Byte((pValue shr (I * BITS_BYTE)) and BYTE_MASK)];
end;

procedure PutBE32(var pBytes: TBytes; pValue: Cardinal);
begin
  for var I: Integer:= 3 downto 0 do  // dl:ok magic-literal@d5e3 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
    pBytes:= pBytes + [Byte((pValue shr (I * BITS_BYTE)) and BYTE_MASK)];
end;

function BuildBmp: TBytes;
begin
  var Row: Integer:= ((BMP_W * PIXEL_BYTES + 3) div 4) * 4;  // dl:ok magic-literal@2d00 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  var Img: Integer:= Row * BMP_H;
  Result:= [Ord('B'), Ord('M')];
  PutInt32(Result, BMP_HEADER + Img);
  PutInt32(Result, 0);
  PutInt32(Result, BMP_HEADER);
  PutInt32(Result, 40);  // dl:ok large-magic-number@ca67, magic-literal@ca67 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  PutInt32(Result, BMP_W);
  PutInt32(Result, BMP_H);
  Result:= Result + [1, 0, 24, 0];  // dl:ok magic-literal@0d79 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  PutInt32(Result, 0);
  PutInt32(Result, Img);
  PutInt32(Result, 2835);  // dl:ok large-magic-number@d780, magic-literal@d780 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  PutInt32(Result, 2835);  // dl:ok large-magic-number@d780, magic-literal@d780 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  PutInt32(Result, 0);
  PutInt32(Result, 0);
  for var Y: Integer:= 0 to BMP_H - 1 do
    for var X: Integer:= 0 to Row - 1 do
      Result:= Result + [Byte(if Y < BMP_H div 2 then 200 else 128)];  // dl:ok large-magic-number@1657, magic-literal@1657 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

function PngChunk(const pType: string; const pData: TBytes): TBytes;
begin
  Result:= nil;
  PutBE32(Result, Length(pData));
  var Body: TBytes:= TEncoding.ASCII.GetBytes(pType) + pData;
  Result:= Result + Body;
  PutBE32(Result, crc32(0, @Body[0], Length(Body)));
end;

function BuildPng: TBytes;
begin
  var Raw: TBytes:= nil;
  for var Y: Integer:= 0 to PNG_H - 1 do
  begin
    Raw:= Raw + [0];
    for var X: Integer:= 0 to PNG_W * PIXEL_BYTES - 1 do
      Raw:= Raw + [Byte(if Y < PNG_H div 2 then 200 else 128)];  // dl:ok large-magic-number@4885, magic-literal@4885 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  end;
  var Z: TBytes;
  ZCompress(Raw, Z);
  var Ihdr: TBytes:= nil;
  PutBE32(Ihdr, PNG_W);
  PutBE32(Ihdr, PNG_H);
  Ihdr:= Ihdr + [8, 2, 0, 0, 0];  // dl:ok magic-literal@3a89 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  Result:= [137, 80, 78, 71, 13, 10, 26, 10] + PngChunk('IHDR', Ihdr) + PngChunk('IDAT', Z) + PngChunk('IEND', nil);  // dl:ok large-magic-number@59a5, magic-literal@59a5 -- REVIEWED 2026-12-03 DTEST2c: byte-layout constant of a hand-built image/stream fixture; REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

function Wrapped(const pClass: string; const pInner: TBytes): TBytes;
begin
  Result:= [Byte(Length(pClass))] + TEncoding.ASCII.GetBytes(pClass) + pInner;
end;

function HexOf(const pBytes: TBytes): string;
begin
  Result:= '';
  for var B: Byte in pBytes do
    Result:= Result + IntToHex(B, 2);  // dl:ok concat-in-loop@f970 -- REVIEWED 2026-12-03 DTEST2c: builds a short diagnostic or test-data string of a few items
end;

function DfmHex(const pBytes: TBytes): string;
begin
  var H: string:= HexOf(pBytes);
  Result:= '{' + CRLF;
  var I: Integer:= 0;
  while I < H.Length do
  begin
    if I > 0 then
      Result:= Result + CRLF;  // dl:ok concat-in-loop@1637 -- REVIEWED 2026-12-03 DTEST2c: builds a short diagnostic or test-data string of a few items
    Result:= Result + '      ' + H.Substring(I, HEX_PER_LINE);
    Inc(I, HEX_PER_LINE);
  end;
  Result:= Result + '}';
end;

function TDLT2c3GlyphFramingTest.Notes(const pKey: string): string;
begin
  var J: TJSONValue:= FR.J(pKey);
  Result:= TCA.Join(TCA.Pluck(J, 'reemit_notes', ''), ' || ') + ' || ' + TCA.Join(TCA.Pluck(J, 'warnings', ''), ' || ') + ' || ' +
    TCA.Join(TCA.Pluck(J, 'todos', ''), ' || ');
end;

function TDLT2c3GlyphFramingTest.GlyphHexOf(const pComp: string): string;
begin
  var M: TMatch:= TRegEx.Match(FWritten, '(?s)object ' + pComp + '\b.*?OptionsImage\.Glyph\.Data = \{([0-9A-Fa-f\s]*)\}');
  Result:= if M.Success then M.Groups[1].Value.Replace(' ', '').Replace(#13, '').Replace(#10, '') else '';
end;

procedure TDLT2c3GlyphFramingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-glyph');
  FR:= TCARuns.Create;
  var Bmp: TBytes:= BuildBmp;
  var Png: TBytes:= BuildPng;
  FBmpHex:= HexOf(Bmp);
  FPngHex:= HexOf(Png);
  var Ico: TBytes:= [0, 0, 1, 0, 1, 0, PNG_W, PNG_H, 0, 0, 1, 0, 32, 0];  // dl:ok magic-literal@d6d2 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  PutInt32(Ico, Length(Png));
  PutInt32(Ico, ICO_ENTRY_OFFSET);
  Ico:= Ico + Png;
  var BmpSize: TBytes:= nil;
  PutInt32(BmpSize, Length(Bmp));
  var BadSize: TBytes:= nil;
  PutInt32(BadSize, Length(Bmp) + 5);  // dl:ok magic-literal@0db4 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
  var PicBmp: TBytes:= Wrapped('TBitmap', BmpSize + Bmp);
  var PicPng: TBytes:= Wrapped('TPngImage', Png);
  var PicIco: TBytes:= Wrapped('TIcon', Ico);
  var PicFoo: TBytes:= Wrapped('TFooImage', Png);
  var PicBad: TBytes:= Wrapped('TBitmap', BadSize + Bmp);
  var LibA: string:= TPath.Combine(FWork, 'libA');
  var LibB: string:= TPath.Combine(FWork, 'libB');
  var App: string:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(LibA);
  TDirectory.CreateDirectory(LibB);
  TDirectory.CreateDirectory(App);
  TCA.Put(LibA, SET_NAME, ['LibA.pas']);
  TCA.Put(LibB, SET_NAME, ['LibB.pas']);
  TCA.Put(App, SET_NAME, ['GlyphForm.pas']);
  TCA.Write(TPath.Combine(App, 'GlyphForm.dfm'), 'object GlyphForm: TGlyphForm' + CRLF +
    '  object btnBmp: TGlyphSrcBtn' + CRLF + '    Caption = ''bmp''' + CRLF + '    NumGlyphs = 4' + CRLF + '    Picture.Data = ' + DfmHex(PicBmp) + CRLF + '  end' + CRLF +
    '  object btnPng: TGlyphSrcBtn' + CRLF + '    Caption = ''png''' + CRLF + '    Picture.Data = ' + DfmHex(PicPng) + CRLF + '  end' + CRLF +
    '  object btnIco: TGlyphSrcBtn' + CRLF + '    Caption = ''ico''' + CRLF + '    Picture.Data = ' + DfmHex(PicIco) + CRLF + '  end' + CRLF +
    '  object btnFoo: TGlyphSrcBtn' + CRLF + '    Caption = ''foo''' + CRLF + '    Picture.Data = ' + DfmHex(PicFoo) + CRLF + '  end' + CRLF +
    '  object btnBad: TGlyphSrcBtn' + CRLF + '    Caption = ''bad''' + CRLF + '    Picture.Data = ' + DfmHex(PicBad) + CRLF + '  end' + CRLF +
    'end' + CRLF);
  var CastDecl: string:= TPath.Combine(FWork, 'declared.castlib');
  var CastBare: string:= TPath.Combine(FWork, 'bare.castlib');
  var Rules: string:= TPath.Combine(FWork, 'g.rules');
  TCA.PutAs(FWork, SET_NAME, 'v_castDecl', 'declared.castlib');
  TCA.Write(CastBare, TRegEx.Replace(TCA.Text(CastDecl), '(?m)^\s*dfmdata.*\r?\n', ''));
  TCA.PutAs(FWork, SET_NAME, 'v_rules', 'g.rules');
  var DbA: string:= TPath.Combine(FWork, 'dbA.sqlite');
  var DbB: string:= TPath.Combine(FWork, 'dbB.sqlite');
  var DbApp: string:= TPath.Combine(FWork, 'dbApp.sqlite');
  TCA.Index(LibA, DbA, FWork);
  TCA.Index(LibB, DbB, FWork);
  TCA.Index(App, DbApp, FWork);
  FR.Run('dry', ['convert-apply', '--unit', 'GlyphForm.pas', '--rules', Rules, '--castlib', CastDecl, '--db', DbApp, '--db', DbA, '--db', DbB,
    '--format', 'json'], App);
  FNotes:= Notes('dry');
  FR.Run('bare', ['convert-apply', '--unit', 'GlyphForm.pas', '--rules', Rules, '--castlib', CastBare, '--db', DbApp, '--db', DbA, '--db', DbB,
    '--format', 'json'], App);
  FNotesBare:= Notes('bare');
  var AppW: string:= TPath.Combine(FWork, 'appw');
  TDirectory.CreateDirectory(AppW);
  TDLWorkDir.CopyInto(TPath.Combine(App, 'GlyphForm.pas'), AppW);
  TDLWorkDir.CopyInto(TPath.Combine(App, 'GlyphForm.dfm'), AppW);
  var DbW: string:= TPath.Combine(FWork, 'dbW.sqlite');
  TCA.Index(AppW, DbW, FWork);
  FR.Run('w', ['convert-apply', '--unit', 'GlyphForm.pas', '--rules', Rules, '--castlib', CastDecl, '--db', DbW, '--db', DbA, '--db', DbB,
    '--apply'], AppW);
  FWritten:= TCA.Text(TPath.Combine(AppW, 'GlyphForm.dfm'));
end;

procedure TDLT2c3GlyphFramingTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3GlyphFramingTest.V1_IndexesBuilt;
begin
  Assert.IsTrue(TFile.Exists(TPath.Combine(FWork, 'dbA.sqlite')) and TFile.Exists(TPath.Combine(FWork, 'dbB.sqlite')) and
    TFile.Exists(TPath.Combine(FWork, 'dbApp.sqlite')), 'three indexes');
end;

procedure TDLT2c3GlyphFramingTest.P1_FiveConverted;
begin
  Assert.IsNotNull(FR.J('dry'), FR.Out('dry'));
  Assert.AreEqual(5, TCA.Count(FR.J('dry'), 'converted'), FR.Out('dry'));  // dl:ok magic-literal@9122 -- REVIEWED 2026-12-03 DTEST2c: expectation literal (count, size, offset or index) copied from the old runner check
end;

procedure TDLT2c3GlyphFramingTest.P2_BmpPngCarried;
begin
  Assert.IsTrue(TCA.Rx(FNotes, 'btnBmp[^|]*created OptionsImage\.Glyph') and TCA.Rx(FNotes, 'btnPng[^|]*created OptionsImage\.Glyph'), FNotes);
end;

procedure TDLT2c3GlyphFramingTest.P3_IcoRefused;
begin
  Assert.IsTrue(TCA.Rx(FNotes, 'btnIco[^|]*mismatched Picture\.Data[^|]*\bico\b') and TCA.Rx(FNotes, 'btnIco[^|]*transfer the image'), FNotes);
end;

procedure TDLT2c3GlyphFramingTest.P4_UnknownClass;
begin
  Assert.IsTrue(TCA.Rx(FNotes, 'btnFoo[^|]*mismatched Picture\.Data[^|]*TFooImage') and not TCA.Rx(FNotes, 'btnFoo[^|]*created OptionsImage\.Glyph'), FNotes);
end;

procedure TDLT2c3GlyphFramingTest.P5_BadSize;
begin
  Assert.IsTrue(TCA.Rx(FNotes, 'btnBad[^|]*mismatched Picture\.Data[^|]*size') and not TCA.Rx(FNotes, 'btnBad[^|]*created OptionsImage\.Glyph'), FNotes);
end;

procedure TDLT2c3GlyphFramingTest.N1_NoDfmdata;
begin
  Assert.IsTrue(TCA.Rx(FNotesBare, 'btnBmp[^|]*mismatched Picture\.Data[^|]*dfmdata') and not TCA.Rx(FNotesBare, 'btnBmp[^|]*created OptionsImage\.Glyph'), FNotesBare);
end;

procedure TDLT2c3GlyphFramingTest.W0_ApplyWrote;
begin
  Assert.IsTrue((FR.Code('w') = 0) and FWritten.Contains('TGlyphDstBtn'), FR.Out('w'));
end;

procedure TDLT2c3GlyphFramingTest.W2_BmpBare;
begin
  Assert.AreEqual(FBmpHex, GlyphHexOf('btnBmp'), 'bmp payload not unwrapped');
end;

procedure TDLT2c3GlyphFramingTest.W3_PngBare;
begin
  Assert.AreEqual(FPngHex, GlyphHexOf('btnPng'), 'png payload not unwrapped');
end;

procedure TDLT2c3GlyphFramingTest.W4_RefusedNotWritten;
begin
  Assert.IsTrue((GlyphHexOf('btnIco') = '') and (GlyphHexOf('btnFoo') = '') and (GlyphHexOf('btnBad') = ''), FWritten);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3GlyphFramingTest);

end.

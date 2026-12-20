unit DLT.T4ds2.GlyphVacuum;

/// <summary>Twin of run_glyph_vacuum.ps1: `glyph-vacuum` walks .dfm files, extracts every streamed graphic, decodes it, pairs it with its count property and writes instances.tsv, classes.tsv, skipped.tsv, images\ and gallery.html. The guard generates its OWN fixtures (24bpp BMP strips wrapped exactly as a .dfm streams a TPicture: [len]'TBitmap' [4-byte size] BM..., a TIcon/TPngImage with no size field, a length-prefixed bare bitmap, raw SVG, a non-image blob that must not sniff as EMF, a genuine EMF control, a bare BMP at offset 0, an Int32-equals-Length-4 collision, a binary TPF0 .dfm, a UTF-16 .dfm) and checks the walk summary, every column of the instance rows, the class summary (qualification columns with an index DB, runtime refs, distributions), the gallery page, append / replace semantics and the exit codes.</summary>
/// <remarks>120 tests = the runner's 119 executed checks + 'T2 twelve rows', which the runner never executes (a missing line break in the runner glues it onto the previous Check call as extra arguments; the twin runs it, it holds). Ids = the runner's Check names. The .dfm fixtures are templates in tests\dltester\areas\t4ds2\fixtures (gv_*.txt) whose hex blocks are filled at run time; the library fixture (Abcbtn, UsesBtn) is indexed into a scratch DB; every engine call is a SPAWNED engine. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_glyph_vacuum.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@4819 -- REVIEWED 2026-12-06 DTEST4D: the response set is the runner transcription (one engine verb and one TSV read per check)
  [Category('t4ds2')]
  TDLT4ds2GlyphVacuumTest = class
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
    procedure T1GlyphCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Math,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds2.Common;

type
  /// <summary>One TSV row: column name to value.</summary>
  TRow = TDictionary<string, string>;

  /// <summary>A loaded TSV: owns its rows.</summary>
  TTsv = class
  strict private
    FRows: TObjectList<TRow>;
  public
    /// <summary>Loads a tab-separated file with a header line (the runner's Import-Csv -Delimiter tab).</summary>
    /// <param name="pPath">The file; a missing file gives no rows.</param>
    constructor Create(const pPath: string);
    /// <summary>Frees the rows.</summary>
    destructor Destroy; override;
    /// <summary>Number of data rows.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>A row by index.</summary>
    /// <param name="pIdx">0-based index.</param>
    /// <returns>The row, or nil when there is no such row (an empty or missing TSV) -- V() reads nil as '', so the check fails instead of raising.</returns>
    function Row(pIdx: Integer): TRow;
    /// <summary>The row whose object_path equals a value (case-sensitive), nil when absent.</summary>
    /// <param name="pPath">The object path.</param>
    /// <returns>The row or nil.</returns>
    function ByPath(const pPath: string): TRow;
  end;

const
  ICO_HEAD: array[0..21] of Byte = ($00, $00, $01, $00, $01, $00, $10, $10, $00, $00, $01, $00, $20, $00, $68, $04, $00, $00, $16, $00, $00, $00);
  IDS: array[0..119] of string = (
    'T1 exit 0 on a completed walk',
    'T1 summary line names the counts',
    'T1 instances.tsv written',
    'T1 dfm_path is the fixture',
    'T1 pas_unit is the sibling',
    'T1 surface=dfm',
    'T1 form_class',
    'T1 object_path is dotted',
    'T1 component_name',
    'T1 component_class bare',
    'T1 property is the leaf path',
    'T1 wrapper TBitmap',
    'T1 format bmp',
    'T1 bytes = payload length',
    'T1 width 128',
    'T1 height 32',
    'T1 bpp 24',
    'T1 palette_entries 0',
    'T1 payload_sha is SHA-256 of the payload',
    'T1 image_file names images\<sha>.bmp',
    'T1 image file exists',
    'T1 image file is the BARE image (BM first), not the wrapped payload',
    'T2c Png1 wrapper TPngImage, format png',
    'T2c Png1 image file is exactly the PNG (image starts right after the class name)',
    'T2c BtnIco image file is exactly the ICO (no 4-byte size assumed)',
    'T2 twelve rows',
    'T2 Btn1 count_prop NumGlyphs',
    'T2 Btn1 count_value 4',
    'T2 Btn1 count_effective 4 (no db: from the value)',
    'T2 Btn1 inferred_n 4 (128/32)',
    'T2 Btn1 agree Y',
    'T2 Btn1 kind strip',
    'T2 Btn1 inherited empty',
    'T2 Btn2 inherited Y',
    'T2 Btn2 form_class TFrmB',
    'T2 Btn2 count_value 3 vs inferred 2 -> agree N',
    'T2 icon wrapper TIcon format ico',
    'T2 icon has no count -> count_prop, agree, inferred_n empty',
    'T2 icon kind single',
    'T2 icon width/height 0 (not a BMP)',
    'T2 TImageList.Bitmap kind container, wrapper empty',
    'T2 TImageList image_file uses .bin',
    'T2 cxImageList item row property ImageInfo[0].Image.Data',
    'T2 cxImageList item kind container, format bmp',
    'T2 cxImageList item shares Btn1 sha',
    'T8 BitBtn1 wrapper empty (no class-name preamble)',
    'T8 BitBtn1 format bmp',
    'T8 BitBtn1 width 64 height 32',
    'T8 BitBtn1 count_value 2, inferred_n 2, agree Y, kind strip',
    'T8 BitBtn1 image_file .bmp',
    'T8 BitBtn1 image file is the bare BMP (BM first), length = image length',
    'T8 Svg1 format svg, wrapper empty',
    'T8 Svg1 width/height 0 (not inferred for SVG)',
    'T8 Svg1 kind single',
    'T8 Svg1 image_file .svg',
    'T8 Svg1 image file text starts with <?xml',
    'T8 Fake1 format empty (NOT emf)',
    'T8 Fake1 image_file .bin',
    'T8 EmfCtl format emf',
    'T9 Bare1 wrapper empty (bare, no preamble)',
    'T9 Bare1 format bmp',
    'T9 Bare1 width 96 height 32',
    'T9 Bare1 bpp 24',
    'T9 Bare1 inferred_n 3 (96/32)',
    'T9 Bare1 image file is the exact bare BMP, same length as the source strip',
    'T9 Coll1 format empty (falls through, not length-prefixed)',
    'T9 Coll1 wrapper empty (preamble also rejects it)',
    'T9 Coll1 image_file .bin',
    'T2 positive control: no count property -> count_value, count_effective, agree EMPTY; inferred_n still 4',
    'T2 positive control: kind strip from inferred_n alone',
    'T2 dotted count_prop keeps full dotted name OptionsImage.NumGlyphs',
    'T2 dotted count_value 2',
    'T2 dotted count_effective 2, inferred_n 2, agree Y',
    'T3 db run exit 0',
    'T3 class_unit Abcbtn for TabcToggleBtn',
    'T3 count_default 1 (declared on the ancestor)',
    'T3 count_effective stays 4 when the value is present',
    'T3 TSpeedButton not in this index -> class_unit empty, count_default empty',
    'T3 no value + declared default 1 -> count_effective 1, inferred 4, agree N, kind strip',
    'T4 classes.tsv written',
    'T4 eight classes',
    'T4 TabcToggleBtn instances 2',
    'T4 graphic_props Picture.Data',
    'T4 count_props NumGlyphs',
    'T4 count_default 1',
    'T4 n_distribution 4:1;3:1',
    'T4 inferred_distribution 4:1;2:1',
    'T4 disagreements 1',
    'T4 formats bmp:2',
    'T4 distinct_payloads 2',
    'T4 runtime_refs 2 (UsesBtn.pas touches Picture twice)',
    'T4 unresolved class -> runtime_refs empty',
    'T5 gallery.html written',
    'T5 gallery references every image file and nothing else',
    'T5 one h2 per class',
    'T5 Btn1 strip has 3 separators at 32/64/96 px',
    'T5 caption carries N/inferred/agree',
    'T5 no script tag',
    'T6 append of the same root is idempotent',
    'T6 append of a second root adds its rows',
    'T6 merged classes.tsv counts both roots',
    'T6 images dir holds one file per distinct sha (11)',
    'T6 without --append the file is REPLACED',
    'T7 binary .dfm decoded: one row, object_path BtnBin, count 4, 128x32',
    'T7 binary row keeps the ORIGINAL dfm_path',
    'T7 unparseable file listed in skipped.tsv with a reason',
    'T7 summary counts skipped=1 dfm=2',
    'T7 skipped.tsv exists even when empty (db run)',
    'T13 finding3: exactly one row from the cxImageList1 collection',
    'T13 finding3: the row is ImageInfo[0].Image.Data',
    'T13 finding3: no row property mentions Caption (no phantom blob)',
    'T14 finding1: append+db runtime_refs stays 2 when the LAST append walks none of this class',
    'T14 finding1: append+db instances 3 across the merge',
    'T15 finding2: dotted tree fallback count_prop/default/effective/inferred/agree',
    'T16 finding4: gallery.html is byte-identical across repeated runs',
    'E1 utf16 dfm: walk completes, skipped=0',
    'E1 utf16 dfm: the file is parsed, its object row present',
    'T1 empty tree -> exit 0 and says 0 graphics',
    'T1 missing root -> exit 2',
    'T1 no --root -> exit 2 with usage');
  SVG_TEXT = '<?xml version="1.0"?><svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><rect width="16" height="16"/></svg>';

/// <summary>A column value of a row; '' when the row is nil or the column absent.</summary>
function V(pRow: TRow; const pCol: string): string;
begin
  Result:= '';
  if pRow <> nil then
    pRow.TryGetValue(pCol, Result);
end;

constructor TTsv.Create(const pPath: string);
begin
  inherited Create;
  FRows:= TObjectList<TRow>.Create(True);
  if not TFile.Exists(pPath) then
    Exit;
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.UTF8);
  if Length(Lines) = 0 then
    Exit;
  var Head: TArray<string>:= Lines[0].Split([#9]);
  for var I: Integer:= 1 to High(Lines) do
  begin
    if Lines[I] = '' then
      Continue;
    var F: TArray<string>:= Lines[I].Split([#9]);
    var R: TRow:= TRow.Create;
    for var C: Integer:= 0 to High(Head) do
      R.AddOrSetValue(Head[C], (if C <= High(F) then F[C] else ''));
    FRows.Add(R);
  end;
end;

destructor TTsv.Destroy;
begin
  FRows.Free;
  inherited Destroy;
end;

function TTsv.Count: Integer;
begin
  Result:= FRows.Count;
end;

function TTsv.Row(pIdx: Integer): TRow;
begin
  Result:= if (pIdx >= 0) and (pIdx < FRows.Count) then FRows[pIdx] else nil;
end;

function TTsv.ByPath(const pPath: string): TRow;
begin
  Result:= nil;
  for var R: TRow in FRows do
    if V(R, 'object_path') = pPath then
      Exit(R);
end;

procedure PutInt32(var pB: TBytes; pOfs: Integer; pVal: Integer);
begin
  if (pOfs < 0) or (pOfs + 3 > High(pB)) then  // dl:ok magic-literal@e33e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    raise ERangeError.Create('PutInt32 out of range');
  for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    pB[pOfs + I]:= Byte((pVal shr (8 * I)) and $FF);  // dl:ok magic-literal@882a -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
end;

procedure PutInt16(var pB: TBytes; pOfs: Integer; pVal: Integer);
begin
  if (pOfs < 0) or (pOfs + 1 > High(pB)) then
    raise ERangeError.Create('PutInt16 out of range');
  pB[pOfs]:= Byte(pVal and $FF);  // dl:ok magic-literal@57b9 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  pB[pOfs + 1]:= Byte((pVal shr 8) and $FF);  // dl:ok magic-literal@4468 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
end;

/// <summary>The runner's New-StripBmp: a 24bpp bottom-up BMP, W x H, split into pSlots vertical bands of distinct solid colour.</summary>
function NewStripBmp(pW, pH, pSlots: Integer): TBytes;
begin
  var Stride: Integer:= ((pW * 3 + 3) div 4) * 4;  // dl:ok magic-literal@9ea5 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  var Pix: Integer:= Stride * pH;
  SetLength(Result, 54 + Pix);  // dl:ok large-magic-number@6302, magic-literal@6302 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  Result[0]:= $42;  // dl:ok magic-literal@e3f3 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  Result[1]:= $4D;  // dl:ok magic-literal@98fc -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt32(Result, 2, 54 + Pix);  // dl:ok magic-literal@5867, large-magic-number@5867 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt32(Result, 10, 54);  // dl:ok large-magic-number@d9e6, magic-literal@d9e6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt32(Result, 14, 40);  // dl:ok magic-literal@489c, large-magic-number@489c -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt32(Result, 18, pW);  // dl:ok magic-literal@10e5, large-magic-number@10e5 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt32(Result, 22, pH);  // dl:ok magic-literal@c26f, large-magic-number@c26f -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt16(Result, 26, 1);  // dl:ok magic-literal@d8d2, large-magic-number@d8d2 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt16(Result, 28, 24);  // dl:ok large-magic-number@03a3, magic-literal@03a3 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  PutInt32(Result, 34, Pix);  // dl:ok large-magic-number@3b1e, magic-literal@3b1e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  var SlotW: Integer:= pW div pSlots;
  for var Y: Integer:= 0 to pH - 1 do
    for var X: Integer:= 0 to pW - 1 do
    begin
      var S: Integer:= Min(X div SlotW, pSlots - 1);
      var O: Integer:= 54 + Y * Stride + X * 3;  // dl:ok magic-literal@ca35, large-magic-number@ca35 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Result[O]:= Byte(40 * S);  // dl:ok large-magic-number@2fb4, magic-literal@2fb4 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Result[O + 1]:= Byte(200 - 30 * S);  // dl:ok magic-literal@7ec1, large-magic-number@7ec1 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Result[O + 2]:= Byte(60 + 50 * S);  // dl:ok magic-literal@cccc -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    end;
end;

/// <summary>The runner's New-PicturePayload: [len]Class [int32 size] bytes.</summary>
function NewPicturePayload(const pClass: string; const pImg: TBytes): TBytes;
begin
  var C: TBytes:= TEncoding.ASCII.GetBytes(pClass);
  SetLength(Result, 1 + Length(C) + 4 + Length(pImg));  // dl:ok magic-literal@bde6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  Result[0]:= Byte(Length(C));
  Move(C[0], Result[1], Length(C));
  PutInt32(Result, 1 + Length(C), Length(pImg));
  Move(pImg[0], Result[1 + Length(C) + 4], Length(pImg));
end;

/// <summary>The runner's New-RawPicturePayload: [len]Class bytes (TIcon, TPngImage, ... write no size field).</summary>
function NewRawPicturePayload(const pClass: string; const pImg: TBytes): TBytes;
begin
  var C: TBytes:= TEncoding.ASCII.GetBytes(pClass);
  SetLength(Result, 1 + Length(C) + Length(pImg));
  Result[0]:= Byte(Length(C));
  Move(C[0], Result[1], Length(C));
  Move(pImg[0], Result[1 + Length(C)], Length(pImg));
end;

/// <summary>The runner's ConvertTo-DfmHex: a .dfm binary-property block `{`, hex 64 chars per line, `}`.</summary>
function ToDfmHex(const pB: TBytes): string;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    for var X: Byte in pB do
      Sb.Append(IntToHex(X, 2));
    var Hex: string:= Sb.ToString;
    Sb.Clear;
    Sb.Append('{');
    var I: Integer:= 0;
    while I < Hex.Length do
    begin
      Sb.Append(#10'    ').Append(Hex.Substring(I, Min(64, Hex.Length - I)));  // dl:ok magic-literal@ce6a -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Inc(I, 64);  // dl:ok magic-literal@f6d6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    end;
    Sb.Append('}');
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

function Sha256Of(const pB: TBytes): string;
begin
  var H: THashSHA2:= THashSHA2.Create(SHA256);
  H.Update(pB);
  Result:= H.HashAsString;
end;

function BytesEqual(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

/// <summary>Fills a fixture template: `$(ConvertTo-DfmHex $name)` becomes the hex block of the named payload.</summary>
function Fill(const pTemplate: string; const pPayloads: TDictionary<string, TBytes>): string;
begin
  Result:= pTemplate;
  for var K: string in pPayloads.Keys do
    Result:= Result.Replace('$(ConvertTo-DfmHex $' + K + ')', ToDfmHex(pPayloads[K]));
end;

/// <summary>The runner's New-BinaryDfm: a TPF0 .dfm written by hand in the TWriter format (TFrmBin root, one TabcToggleBtn child with NumGlyphs = 4 and Picture.Data).</summary>
function BinaryDfm(const pPay: TBytes): TBytes;
begin
  var Ms: TBytesStream:= TBytesStream.Create;
  try
    var WrS: TProc<string>:=
      procedure(pS: string)
      begin
        var Bs: TBytes:= TEncoding.ASCII.GetBytes(pS);
        var L: Byte:= Length(Bs);
        Ms.WriteBuffer(L, 1);
        if Length(Bs) > 0 then
          Ms.WriteBuffer(Bs[0], Length(Bs));
      end;
    var WrB: TProc<Byte>:=
      procedure(pB: Byte)
      begin
        Ms.WriteBuffer(pB, 1);
      end;
    var Tpf: TBytes:= TEncoding.ASCII.GetBytes('TPF0');
    Ms.WriteBuffer(Tpf[0], 4);  // dl:ok magic-literal@09d3 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    WrS('TFrmBin');
    WrS('FrmBin');
    WrB(0);
    WrS('TabcToggleBtn');
    WrS('BtnBin');
    WrS('NumGlyphs');
    WrB(2);
    WrB(4);  // dl:ok magic-literal@bf1e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    WrS('Picture.Data');
    WrB(10);  // dl:ok magic-literal@3fd4 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var Len: Integer:= Length(pPay);
    Ms.WriteBuffer(Len, 4);  // dl:ok magic-literal@2c27 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Ms.WriteBuffer(pPay[0], Length(pPay));
    WrB(0);
    WrB(0);
    WrB(0);
    Result:= Copy(Ms.Bytes, 0, Ms.Size);
  finally
    Ms.Free;
  end;
end;
procedure TDLT4ds2GlyphVacuumTest.SetupFixture;  // dl:ok routine-nesting-depth@7b3e, cognitive-complexity@a823, cyclomatic-complexity@bdb3, method-too-long@bdac -- REVIEWED 2026-12-06 DTEST4D: the nested helpers close over the fixture state of the one transcribed script; moving them out would pass that state as a parameter list; REVIEWED 2026-12-06 DTEST4D: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
var
  Fx: TC4Fx;
  Pay: TDictionary<string, TBytes>;
  Keep: TObjectList<TTsv>;
  function Chk(const pId: string; pOk: Boolean; const pDetail: string = ''): Boolean;
  begin
    FRec.Add(pId, pOk, pDetail);
    Result:= pOk;
  end;

  function Load(const pOutDir, pName: string): TTsv;
  begin
    Result:= TTsv.Create(TPath.Combine(pOutDir, pName));
    Keep.Add(Result);
  end;

  function Gv(const pArgs: array of string): TDLProcResult;
  begin
    var A: TArray<string>:= ['glyph-vacuum'];
    for var S: string in pArgs do
      A:= A + [S];
    Result:= TT3.Go(Fx, A);
  end;

  function FileBytes(const pOutDir, pRel: string): TBytes;
  begin
    Result:= nil;
    if (pRel <> '') and TFile.Exists(TPath.Combine(pOutDir, pRel)) then
      Result:= TFile.ReadAllBytes(TPath.Combine(pOutDir, pRel));
  end;

  procedure PutDfm(const pTpl, pTarget: string);
  begin
    Fx.Put(pTarget, Fill(TT4s2.FixText(pTpl), Pay));
  end;

begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('t4ds2glyph');
  Pay:= TDictionary<string, TBytes>.Create;
  Keep:= TObjectList<TTsv>.Create(True);
  try
    var Strip4: TBytes:= NewStripBmp(128, 32, 4);  // dl:ok magic-literal@e91d -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var Pay4: TBytes:= NewPicturePayload('TBitmap', Strip4);
    Pay.Add('pay4', Pay4);
    Pay.Add('pay2', NewPicturePayload('TBitmap', NewStripBmp(64, 32, 2)));  // dl:ok magic-literal@8b55 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var Ico: TBytes;
    SetLength(Ico, Length(ICO_HEAD) + 1128);  // dl:ok magic-literal@8f54, large-magic-number@8f54 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Move(ICO_HEAD[0], Ico[0], Length(ICO_HEAD));
    Pay.Add('payIco', NewRawPicturePayload('TIcon', Ico));
    var Blob: TBytes;
    SetLength(Blob, 40);  // dl:ok magic-literal@cbcb, large-magic-number@cbcb -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    for var I: Integer:= 0 to 39 do  // dl:ok magic-literal@0a15, large-magic-number@0a15 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Blob[I]:= Byte(I * 3);  // dl:ok magic-literal@5ffa -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Pay.Add('blob', Blob);
    var StripBB: TBytes:= NewStripBmp(64, 32, 2);  // dl:ok magic-literal@02ff -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var PayBB: TBytes;
    SetLength(PayBB, 4 + Length(StripBB));  // dl:ok magic-literal@c14f -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    PutInt32(PayBB, 0, Length(StripBB));
    Move(StripBB[0], PayBB[4], Length(StripBB));
    Pay.Add('payBB', PayBB);
    Pay.Add('paySvg', TEncoding.ASCII.GetBytes(SVG_TEXT));
    Pay.Add('fake1', TBytes.Create(1, 0, 0, 0, 1, 2, 3, 4, 5, 6));
    var EmfCtl: TBytes;
    SetLength(EmfCtl, 100);  // dl:ok magic-literal@9127 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    EmfCtl[0]:= 1;
    EmfCtl[40]:= $20;  // dl:ok magic-literal@7f6d -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    EmfCtl[41]:= $45;  // dl:ok magic-literal@b98d -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    EmfCtl[42]:= $4D;  // dl:ok magic-literal@6f9f -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    EmfCtl[43]:= $46;  // dl:ok magic-literal@92ae -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Pay.Add('emfCtl', EmfCtl);
    var StripBare1: TBytes:= NewStripBmp(96, 32, 3);  // dl:ok large-magic-number@8a85, magic-literal@8a85 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Pay.Add('payBare1', StripBare1);
    var CollPay: TBytes;
    SetLength(CollPay, 12);  // dl:ok magic-literal@463e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    CollPay[0]:= 8;  // dl:ok magic-literal@c406 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Pay.Add('collPay', CollPay);
    var Png: TBytes:= TBytes.Create($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
    for var I: Integer:= 1 to 40 do  // dl:ok large-magic-number@8eaf, magic-literal@8eaf -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Png:= Png + [Byte(I * 5)];  // dl:ok magic-literal@97c6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Pay.Add('payPng', NewRawPicturePayload('TPngImage', Png));
    Pay.Add('payCx', NewPicturePayload('TBitmap', NewStripBmp(64, 32, 2)));  // dl:ok magic-literal@2588 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Pay.Add('payDot', NewPicturePayload('TBitmap', NewStripBmp(96, 32, 3)));  // dl:ok magic-literal@9f83, large-magic-number@9f83 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check

    // ---- fixtures 1-3: src (FrmA, FrmB, FrmD) ----
    Fx.Put('src\FrmA.pas', 'unit FrmA;'#10'interface'#10'implementation'#10'end.');
    PutDfm('gv_src_FrmA.dfm.txt', 'src\FrmA.dfm');
    PutDfm('gv_src_FrmB.dfm.txt', 'src\FrmB.dfm');
    PutDfm('gv_src_FrmD.dfm.txt', 'src\FrmD.dfm');
    var Src: string:= Fx.P('src');
    var OutDir: string:= Fx.P('out');
    var Run1: TDLProcResult:= Gv(['--root', Src, '--out', OutDir]);
    var O1: string:= Run1.Both;
    Chk('T1 exit 0 on a completed walk', Run1.ExitCode = 0, 'exit=' + IntToStr(Run1.ExitCode));
    Chk('T1 summary line names the counts', O1.Contains('glyph-vacuum: dfm=3 graphics=12 distinct=11 skipped=0'), O1);
    Chk('T1 instances.tsv written', TFile.Exists(TPath.Combine(OutDir, 'instances.tsv')));
    var Inst: TTsv:= Load(OutDir, 'instances.tsv');
    var A1: TRow:= Inst.ByPath('Panel1.Btn1');
    Chk('T1 dfm_path is the fixture', SameText(V(A1, 'dfm_path'), TPath.Combine(Src, 'FrmA.dfm')), V(A1, 'dfm_path'));
    Chk('T1 pas_unit is the sibling', V(A1, 'pas_unit') = 'FrmA.pas', V(A1, 'pas_unit'));
    Chk('T1 surface=dfm', V(A1, 'surface') = 'dfm');
    Chk('T1 form_class', V(A1, 'form_class') = 'TFrmA', V(A1, 'form_class'));
    Chk('T1 object_path is dotted', V(A1, 'object_path') = 'Panel1.Btn1', V(A1, 'object_path'));
    Chk('T1 component_name', V(A1, 'component_name') = 'Btn1');
    Chk('T1 component_class bare', V(A1, 'component_class') = 'TabcToggleBtn', V(A1, 'component_class'));
    Chk('T1 property is the leaf path', V(A1, 'property') = 'Picture.Data', V(A1, 'property'));
    Chk('T1 wrapper TBitmap', V(A1, 'wrapper') = 'TBitmap', V(A1, 'wrapper'));
    Chk('T1 format bmp', V(A1, 'format') = 'bmp', V(A1, 'format'));
    Chk('T1 bytes = payload length', StrToIntDef(V(A1, 'bytes'), -1) = Length(Pay4), V(A1, 'bytes') + ' vs ' + IntToStr(Length(Pay4)));
    Chk('T1 width 128', StrToIntDef(V(A1, 'width'), -1) = 128, V(A1, 'width'));  // dl:ok magic-literal@cdfb -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Chk('T1 height 32', StrToIntDef(V(A1, 'height'), -1) = 32, V(A1, 'height'));  // dl:ok magic-literal@d83e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Chk('T1 bpp 24', StrToIntDef(V(A1, 'bpp'), -1) = 24, V(A1, 'bpp'));  // dl:ok magic-literal@7e26 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Chk('T1 palette_entries 0', StrToIntDef(V(A1, 'palette_entries'), -1) = 0, V(A1, 'palette_entries'));
    var Sha: string:= Sha256Of(Pay4);
    Chk('T1 payload_sha is SHA-256 of the payload', V(A1, 'payload_sha') = Sha, V(A1, 'payload_sha') + ' vs ' + Sha);
    Chk('T1 image_file names images\<sha>.bmp', V(A1, 'image_file') = 'images\' + Sha + '.bmp', V(A1, 'image_file'));
    var Ib: TBytes:= FileBytes(OutDir, V(A1, 'image_file'));
    Chk('T1 image file exists', Length(Ib) > 0);
    Chk('T1 image file is the BARE image (BM first), not the wrapped payload',
      (Length(Ib) = Length(Strip4)) and (Length(Ib) > 1) and (Ib[0] = $42) and (Ib[1] = $4D), 'len=' + IntToStr(Length(Ib)));  // dl:ok magic-literal@6bae -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var B2: TRow:= Inst.ByPath('Btn2');
    var IcoRow: TRow:= Inst.ByPath('BtnIco');
    var Il: TRow:= Inst.ByPath('ImageList1');
    var Cx: TRow:= Inst.ByPath('cxImageList1');
    var Bb: TRow:= Inst.ByPath('BitBtn1');
    var Sv: TRow:= Inst.ByPath('Svg1');
    var Fk: TRow:= Inst.ByPath('Fake1');
    var Ec: TRow:= Inst.ByPath('EmfCtl');
    var Ba: TRow:= Inst.ByPath('Bare1');
    var Cl: TRow:= Inst.ByPath('Coll1');
    var Pg: TRow:= Inst.ByPath('Png1');
    Chk('T2c Png1 wrapper TPngImage, format png', (V(Pg, 'wrapper') = 'TPngImage') and (V(Pg, 'format') = 'png'), V(Pg, 'wrapper') + '/' + V(Pg, 'format'));
    Chk('T2c Png1 image file is exactly the PNG (image starts right after the class name)', BytesEqual(FileBytes(OutDir, V(Pg, 'image_file')), Png), V(Pg, 'image_file'));
    Chk('T2c BtnIco image file is exactly the ICO (no 4-byte size assumed)', BytesEqual(FileBytes(OutDir, V(IcoRow, 'image_file')), Ico), V(IcoRow, 'image_file'));
    Chk('T2 twelve rows', Inst.Count = 12, 'rows=' + IntToStr(Inst.Count));  // dl:ok magic-literal@d33e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Chk('T2 Btn1 count_prop NumGlyphs', V(A1, 'count_prop') = 'NumGlyphs', V(A1, 'count_prop'));
    Chk('T2 Btn1 count_value 4', V(A1, 'count_value') = '4', V(A1, 'count_value'));
    Chk('T2 Btn1 count_effective 4 (no db: from the value)', V(A1, 'count_effective') = '4', V(A1, 'count_effective'));
    Chk('T2 Btn1 inferred_n 4 (128/32)', V(A1, 'inferred_n') = '4', V(A1, 'inferred_n'));
    Chk('T2 Btn1 agree Y', V(A1, 'agree') = 'Y', V(A1, 'agree'));
    Chk('T2 Btn1 kind strip', V(A1, 'kind') = 'strip', V(A1, 'kind'));
    Chk('T2 Btn1 inherited empty', V(A1, 'inherited') = '', V(A1, 'inherited'));
    Chk('T2 Btn2 inherited Y', V(B2, 'inherited') = 'Y', V(B2, 'inherited'));
    Chk('T2 Btn2 form_class TFrmB', V(B2, 'form_class') = 'TFrmB', V(B2, 'form_class'));
    Chk('T2 Btn2 count_value 3 vs inferred 2 -> agree N', (V(B2, 'count_value') = '3') and (V(B2, 'inferred_n') = '2') and (V(B2, 'agree') = 'N'),
      V(B2, 'count_value') + '/' + V(B2, 'inferred_n') + '/' + V(B2, 'agree'));
    Chk('T2 icon wrapper TIcon format ico', (V(IcoRow, 'wrapper') = 'TIcon') and (V(IcoRow, 'format') = 'ico'), V(IcoRow, 'wrapper') + '/' + V(IcoRow, 'format'));
    Chk('T2 icon has no count -> count_prop, agree, inferred_n empty', (V(IcoRow, 'count_prop') = '') and (V(IcoRow, 'agree') = '') and (V(IcoRow, 'inferred_n') = ''),
      V(IcoRow, 'count_prop') + '/' + V(IcoRow, 'agree') + '/' + V(IcoRow, 'inferred_n'));
    Chk('T2 icon kind single', V(IcoRow, 'kind') = 'single', V(IcoRow, 'kind'));
    Chk('T2 icon width/height 0 (not a BMP)', (V(IcoRow, 'width') = '0') and (V(IcoRow, 'height') = '0'), V(IcoRow, 'width') + 'x' + V(IcoRow, 'height'));
    Chk('T2 TImageList.Bitmap kind container, wrapper empty', (V(Il, 'kind') = 'container') and (V(Il, 'wrapper') = ''), V(Il, 'kind') + '/' + V(Il, 'wrapper'));
    Chk('T2 TImageList image_file uses .bin', TRegEx.IsMatch(V(Il, 'image_file'), '^images\\.*\.bin$', [roIgnoreCase]), V(Il, 'image_file'));
    Chk('T2 cxImageList item row property ImageInfo[0].Image.Data', V(Cx, 'property') = 'ImageInfo[0].Image.Data', V(Cx, 'property'));
    Chk('T2 cxImageList item kind container, format bmp', (V(Cx, 'kind') = 'container') and (V(Cx, 'format') = 'bmp'), V(Cx, 'kind') + '/' + V(Cx, 'format'));
    Chk('T2 cxImageList item shares Btn1 sha', V(Cx, 'payload_sha') = V(A1, 'payload_sha'));
    // Task 10: length-prefixed bare bitmap (TBitBtn.Glyph.Data, no class name)
    Chk('T8 BitBtn1 wrapper empty (no class-name preamble)', V(Bb, 'wrapper') = '', V(Bb, 'wrapper'));
    Chk('T8 BitBtn1 format bmp', V(Bb, 'format') = 'bmp', V(Bb, 'format'));
    Chk('T8 BitBtn1 width 64 height 32', (V(Bb, 'width') = '64') and (V(Bb, 'height') = '32'), V(Bb, 'width') + 'x' + V(Bb, 'height'));
    Chk('T8 BitBtn1 count_value 2, inferred_n 2, agree Y, kind strip', (V(Bb, 'count_value') = '2') and (V(Bb, 'inferred_n') = '2') and (V(Bb, 'agree') = 'Y') and (V(Bb, 'kind') = 'strip'),
      V(Bb, 'count_value') + '/' + V(Bb, 'inferred_n') + '/' + V(Bb, 'agree') + '/' + V(Bb, 'kind'));
    Chk('T8 BitBtn1 image_file .bmp', TRegEx.IsMatch(V(Bb, 'image_file'), '^images\\.*\.bmp$', [roIgnoreCase]), V(Bb, 'image_file'));
    var BbBytes: TBytes:= FileBytes(OutDir, V(Bb, 'image_file'));
    Chk('T8 BitBtn1 image file is the bare BMP (BM first), length = image length', (Length(BbBytes) = Length(StripBB)) and (Length(BbBytes) > 1) and (BbBytes[0] = $42) and (BbBytes[1] = $4D),  // dl:ok magic-literal@161e -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      'len=' + IntToStr(Length(BbBytes)) + ' vs ' + IntToStr(Length(StripBB)));
    // raw SVG text, no preamble
    Chk('T8 Svg1 format svg, wrapper empty', (V(Sv, 'format') = 'svg') and (V(Sv, 'wrapper') = ''), V(Sv, 'format') + '/' + V(Sv, 'wrapper'));
    Chk('T8 Svg1 width/height 0 (not inferred for SVG)', (V(Sv, 'width') = '0') and (V(Sv, 'height') = '0'), V(Sv, 'width') + 'x' + V(Sv, 'height'));
    Chk('T8 Svg1 kind single', V(Sv, 'kind') = 'single', V(Sv, 'kind'));
    Chk('T8 Svg1 image_file .svg', TRegEx.IsMatch(V(Sv, 'image_file'), '^images\\.*\.svg$', [roIgnoreCase]), V(Sv, 'image_file'));
    var SvTxt: string:= TEncoding.ASCII.GetString(FileBytes(OutDir, V(Sv, 'image_file')));
    Chk('T8 Svg1 image file text starts with <?xml', SvTxt.StartsWith('<?xml'), SvTxt.Substring(0, Min(20, SvTxt.Length)));  // dl:ok magic-literal@e884 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    // a short non-image blob must NOT sniff as EMF from iType alone; the real ' EMF' signature is the positive control
    Chk('T8 Fake1 format empty (NOT emf)', V(Fk, 'format') = '', V(Fk, 'format'));
    Chk('T8 Fake1 image_file .bin', TRegEx.IsMatch(V(Fk, 'image_file'), '^images\\.*\.bin$', [roIgnoreCase]), V(Fk, 'image_file'));
    Chk('T8 EmfCtl format emf', V(Ec, 'format') = 'emf', V(Ec, 'format'));
    // fix round 1, finding 1: bare BMP at offset 0 reaching ReadDibHeader
    Chk('T9 Bare1 wrapper empty (bare, no preamble)', V(Ba, 'wrapper') = '', V(Ba, 'wrapper'));
    Chk('T9 Bare1 format bmp', V(Ba, 'format') = 'bmp', V(Ba, 'format'));
    Chk('T9 Bare1 width 96 height 32', (V(Ba, 'width') = '96') and (V(Ba, 'height') = '32'), V(Ba, 'width') + 'x' + V(Ba, 'height'));
    Chk('T9 Bare1 bpp 24', V(Ba, 'bpp') = '24', V(Ba, 'bpp'));
    Chk('T9 Bare1 inferred_n 3 (96/32)', V(Ba, 'inferred_n') = '3', V(Ba, 'inferred_n'));  // dl:ok duplicate-code@41ad -- REVIEWED 2026-12-06 DTEST4D: parallel check blocks of one runner with the same arrange/assert shape per case, kept 1:1 with the runner checks
    var BaBytes: TBytes:= FileBytes(OutDir, V(Ba, 'image_file'));
    Chk('T9 Bare1 image file is the exact bare BMP, same length as the source strip', (Length(BaBytes) = Length(StripBare1)) and (Length(BaBytes) > 1) and (BaBytes[0] = $42) and (BaBytes[1] = $4D),  // dl:ok magic-literal@7de8 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      'len=' + IntToStr(Length(BaBytes)) + ' vs ' + IntToStr(Length(StripBare1)));
    // fix round 1, finding 2: Int32-equals-Length-4 collision with no magic at offset 4
    Chk('T9 Coll1 format empty (falls through, not length-prefixed)', V(Cl, 'format') = '', V(Cl, 'format'));
    Chk('T9 Coll1 wrapper empty (preamble also rejects it)', V(Cl, 'wrapper') = '', V(Cl, 'wrapper'));
    Chk('T9 Coll1 image_file .bin', TRegEx.IsMatch(V(Cl, 'image_file'), '^images\\.*\.bin$', [roIgnoreCase]), V(Cl, 'image_file'));

    // ---- positive control: count column stays empty with no count property (src3) ----
    PutDfm('gv_src3_FrmC.dfm.txt', 'src3\FrmC.dfm');
    Gv(['--root', Fx.P('src3'), '--out', Fx.P('out3')]);
    var R3: TRow:= Load(Fx.P('out3'), 'instances.tsv').Row(0);
    Chk('T2 positive control: no count property -> count_value, count_effective, agree EMPTY; inferred_n still 4',
      (V(R3, 'count_prop') = '') and (V(R3, 'count_value') = '') and (V(R3, 'count_effective') = '') and (V(R3, 'agree') = '') and (V(R3, 'inferred_n') = '4'),
      V(R3, 'count_prop') + '/' + V(R3, 'count_value') + '/' + V(R3, 'count_effective') + '/' + V(R3, 'agree') + '/' + V(R3, 'inferred_n'));
    Chk('T2 positive control: kind strip from inferred_n alone', V(R3, 'kind') = 'strip', V(R3, 'kind'));
    // ---- dotted count property (TcxButton-style OptionsImage.NumGlyphs) ----
    PutDfm('gv_src4_FrmD.dfm.txt', 'src4\FrmD.dfm');
    Gv(['--root', Fx.P('src4'), '--out', Fx.P('out4')]);
    var R4: TRow:= Load(Fx.P('out4'), 'instances.tsv').Row(0);
    Chk('T2 dotted count_prop keeps full dotted name OptionsImage.NumGlyphs', V(R4, 'count_prop') = 'OptionsImage.NumGlyphs', V(R4, 'count_prop'));
    Chk('T2 dotted count_value 2', V(R4, 'count_value') = '2', V(R4, 'count_value'));
    Chk('T2 dotted count_effective 2, inferred_n 2, agree Y', (V(R4, 'count_effective') = '2') and (V(R4, 'inferred_n') = '2') and (V(R4, 'agree') = 'Y'),
      V(R4, 'count_effective') + '/' + V(R4, 'inferred_n') + '/' + V(R4, 'agree'));
    // ---- an index that DECLARES the class, for the qualification columns ----
    TT4s2.PutFix(Fx, 'gv_lib_Abcbtn.pas.txt', 'lib\Abcbtn.pas');
    TT4s2.PutFix(Fx, 'gv_lib_UsesBtn.pas.txt', 'lib\UsesBtn.pas');
    var LibDb: string:= Fx.P('lib.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    var OutDb: string:= Fx.P('out-db');
    var Run6: TDLProcResult:= Gv(['--root', Src, '--out', OutDb, '--db', LibDb]);
    Chk('T3 db run exit 0', Run6.ExitCode = 0, Run6.Both);
    var InstDb: TTsv:= Load(OutDb, 'instances.tsv');
    var A1d: TRow:= InstDb.ByPath('Panel1.Btn1');
    var Icd: TRow:= InstDb.ByPath('BtnIco');
    Chk('T3 class_unit Abcbtn for TabcToggleBtn', V(A1d, 'class_unit') = 'Abcbtn', V(A1d, 'class_unit'));
    Chk('T3 count_default 1 (declared on the ancestor)', V(A1d, 'count_default') = '1', V(A1d, 'count_default'));
    Chk('T3 count_effective stays 4 when the value is present', V(A1d, 'count_effective') = '4', V(A1d, 'count_effective'));
    Chk('T3 TSpeedButton not in this index -> class_unit empty, count_default empty', (V(Icd, 'class_unit') = '') and (V(Icd, 'count_default') = ''),
      V(Icd, 'class_unit') + '/' + V(Icd, 'count_default'));
    Gv(['--root', Fx.P('src3'), '--out', Fx.P('out3-db'), '--db', LibDb]);
    var R3d: TRow:= Load(Fx.P('out3-db'), 'instances.tsv').Row(0);
    Chk('T3 no value + declared default 1 -> count_effective 1, inferred 4, agree N, kind strip',
      (V(R3d, 'count_value') = '') and (V(R3d, 'count_default') = '1') and (V(R3d, 'count_effective') = '1') and (V(R3d, 'agree') = 'N') and (V(R3d, 'kind') = 'strip'),
      V(R3d, 'count_value') + '/' + V(R3d, 'count_default') + '/' + V(R3d, 'count_effective') + '/' + V(R3d, 'agree') + '/' + V(R3d, 'kind'));
    // ---- classes.tsv, the per-class summary ----
    Chk('T4 classes.tsv written', TFile.Exists(TPath.Combine(OutDb, 'classes.tsv')));
    var Cls: TTsv:= Load(OutDb, 'classes.tsv');
    var Tb: TRow:= nil;
    var Sp: TRow:= nil;
    for var I: Integer:= 0 to Cls.Count - 1 do
    begin
      if V(Cls.Row(I), 'component_class') = 'TabcToggleBtn' then
        Tb:= Cls.Row(I);
      if V(Cls.Row(I), 'component_class') = 'TSpeedButton' then
        Sp:= Cls.Row(I);
    end;
    Chk('T4 eight classes', Cls.Count = 8, 'n=' + IntToStr(Cls.Count));  // dl:ok magic-literal@36de -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Chk('T4 TabcToggleBtn instances 2', V(Tb, 'instances') = '2', V(Tb, 'instances'));
    Chk('T4 graphic_props Picture.Data', V(Tb, 'graphic_props') = 'Picture.Data', V(Tb, 'graphic_props'));
    Chk('T4 count_props NumGlyphs', V(Tb, 'count_props') = 'NumGlyphs', V(Tb, 'count_props'));
    Chk('T4 count_default 1', V(Tb, 'count_default') = '1', V(Tb, 'count_default'));
    Chk('T4 n_distribution 4:1;3:1', V(Tb, 'n_distribution') = '4:1;3:1', V(Tb, 'n_distribution'));
    Chk('T4 inferred_distribution 4:1;2:1', V(Tb, 'inferred_distribution') = '4:1;2:1', V(Tb, 'inferred_distribution'));
    Chk('T4 disagreements 1', V(Tb, 'disagreements') = '1', V(Tb, 'disagreements'));
    Chk('T4 formats bmp:2', V(Tb, 'formats') = 'bmp:2', V(Tb, 'formats'));
    Chk('T4 distinct_payloads 2', V(Tb, 'distinct_payloads') = '2', V(Tb, 'distinct_payloads'));
    Chk('T4 runtime_refs 2 (UsesBtn.pas touches Picture twice)', V(Tb, 'runtime_refs') = '2', V(Tb, 'runtime_refs'));
    Chk('T4 unresolved class -> runtime_refs empty', V(Sp, 'runtime_refs') = '', V(Sp, 'runtime_refs'));
    // ---- gallery.html, the visual-review page ----
    var GalPath: string:= TPath.Combine(OutDb, 'gallery.html');
    Chk('T5 gallery.html written', TFile.Exists(GalPath));
    var Gal: string:= (if TFile.Exists(GalPath) then TFile.ReadAllText(GalPath) else '');
    var Refs: TStringList:= TStringList.Create;
    var Files: TStringList:= TStringList.Create;
    try
      Refs.Sorted:= True;
      Refs.Duplicates:= dupIgnore;
      Files.Sorted:= True;
      Files.Duplicates:= dupIgnore;
      for var M: TMatch in TRegEx.Matches(Gal, 'src="(images/[0-9a-f]{64}\.[a-z]+)"') do
        Refs.Add(M.Groups[1].Value);
      if TDirectory.Exists(TPath.Combine(OutDb, 'images')) then
        for var F: string in TDirectory.GetFiles(TPath.Combine(OutDb, 'images')) do
          Files.Add('images/' + ExtractFileName(F));
      Chk('T5 gallery references every image file and nothing else', Refs.CommaText = Files.CommaText, 'refs=' + Refs.CommaText + ' files=' + Files.CommaText);
    finally
      Refs.Free;
      Files.Free;
    end;
    Chk('T5 one h2 per class', TRegEx.Matches(Gal, '<h2>').Count = 8);  // dl:ok magic-literal@5267 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Chk('T5 Btn1 strip has 3 separators at 32/64/96 px', Gal.Contains('left:32px') and Gal.Contains('left:64px') and Gal.Contains('left:96px'));
    Chk('T5 caption carries N/inferred/agree', Gal.Contains('N=4 inferred=4 agree=Y'));
    Chk('T5 no script tag', not Gal.Contains('<script'));
    // ---- append: same roots twice = same rows; a second root adds, never duplicates ----
    var OutA: string:= Fx.P('out-append');
    Gv(['--root', Src, '--out', OutA]);
    var N1: Integer:= Load(OutA, 'instances.tsv').Count;
    Gv(['--root', Src, '--out', OutA, '--append']);
    var N2: Integer:= Load(OutA, 'instances.tsv').Count;
    Chk('T6 append of the same root is idempotent', (N1 = 12) and (N2 = 12), 'n1=' + IntToStr(N1) + ' n2=' + IntToStr(N2));  // dl:ok magic-literal@46a5 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Gv(['--root', Fx.P('src3'), '--out', OutA, '--append']);
    var N3: Integer:= Load(OutA, 'instances.tsv').Count;
    Chk('T6 append of a second root adds its rows', N3 = 13, 'n=' + IntToStr(N3));  // dl:ok magic-literal@cbdc -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var Merged: TTsv:= Load(OutA, 'classes.tsv');
    var MergedTb: TRow:= nil;
    for var I: Integer:= 0 to Merged.Count - 1 do
      if V(Merged.Row(I), 'component_class') = 'TabcToggleBtn' then
        MergedTb:= Merged.Row(I);
    Chk('T6 merged classes.tsv counts both roots', V(MergedTb, 'instances') = '3', V(MergedTb, 'instances'));
    Chk('T6 images dir holds one file per distinct sha (11)', Length(TDirectory.GetFiles(TPath.Combine(OutA, 'images'))) = 11);  // dl:ok magic-literal@fbcf -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    Gv(['--root', Fx.P('src3'), '--out', OutA]);
    var N4: Integer:= Load(OutA, 'instances.tsv').Count;
    Chk('T6 without --append the file is REPLACED', N4 = 1, 'n=' + IntToStr(N4));
    // ---- a BINARY .dfm (TPF0) written by hand in the TWriter format ----
    var Bin: TBytes:= BinaryDfm(Pay4);
    TDirectory.CreateDirectory(Fx.P('srcbin'));
    TFile.WriteAllBytes(Fx.P('srcbin\FrmBin.dfm'), Bin);
    TFile.WriteAllText(Fx.P('srcbin\Broken.dfm'), 'this is not a dfm at all: no object block', TEncoding.ASCII);
    var OutBin: string:= Fx.P('out-bin');
    var O8: string:= Gv(['--root', Fx.P('srcbin'), '--out', OutBin]).Both;
    var Rb: TTsv:= Load(OutBin, 'instances.tsv');
    Chk('T7 binary .dfm decoded: one row, object_path BtnBin, count 4, 128x32',
      (Rb.Count = 1) and (V(Rb.Row(0), 'object_path') = 'BtnBin') and (V(Rb.Row(0), 'count_value') = '4') and (V(Rb.Row(0), 'width') = '128'), 'rows=' + IntToStr(Rb.Count));
    Chk('T7 binary row keeps the ORIGINAL dfm_path', (Rb.Count > 0) and SameText(V(Rb.Row(0), 'dfm_path'), Fx.P('srcbin\FrmBin.dfm')), (if Rb.Count > 0 then V(Rb.Row(0), 'dfm_path') else ''));
    var Sk: TTsv:= Load(OutBin, 'skipped.tsv');
    Chk('T7 unparseable file listed in skipped.tsv with a reason', (Sk.Count = 1) and V(Sk.Row(0), 'dfm_path').EndsWith('Broken.dfm') and (V(Sk.Row(0), 'reason') <> ''), 'rows=' + IntToStr(Sk.Count));
    Chk('T7 summary counts skipped=1 dfm=2', O8.Contains('dfm=2 graphics=1 distinct=1 skipped=1'), O8);
    Chk('T7 skipped.tsv exists even when empty (db run)', TFile.Exists(TPath.Combine(OutDb, 'skipped.tsv')));
    // ---- final-review finding 3: a string VALUE containing ' = {' must not start a phantom blob ----
    var CapCount: Integer:= 0;
    var CapProp: string:= '';
    var CaptionRows: Integer:= 0;
    for var I: Integer:= 0 to Inst.Count - 1 do
    begin
      if V(Inst.Row(I), 'object_path') = 'cxImageList1' then
      begin
        Inc(CapCount);
        CapProp:= V(Inst.Row(I), 'property');
      end;
      if V(Inst.Row(I), 'property').Contains('Caption') then
        Inc(CaptionRows);
    end;
    Chk('T13 finding3: exactly one row from the cxImageList1 collection', CapCount = 1, 'count=' + IntToStr(CapCount));
    Chk('T13 finding3: the row is ImageInfo[0].Image.Data', CapProp = 'ImageInfo[0].Image.Data', CapProp);
    Chk('T13 finding3: no row property mentions Caption (no phantom blob)', CaptionRows = 0, 'unexpected Caption row found');
    // ---- final-review finding 1: --append + --db must not report a FALSE ZERO for runtime_refs ----
    var OutAppendDb: string:= Fx.P('out-append-db');
    Gv(['--root', Src, '--out', OutAppendDb, '--db', LibDb]);
    Gv(['--root', Fx.P('src3'), '--out', OutAppendDb, '--append', '--db', LibDb]);
    Gv(['--root', Fx.P('src4'), '--out', OutAppendDb, '--append', '--db', LibDb]);
    var ClsAp: TTsv:= Load(OutAppendDb, 'classes.tsv');
    var TbAp: TRow:= nil;
    for var I: Integer:= 0 to ClsAp.Count - 1 do
      if V(ClsAp.Row(I), 'component_class') = 'TabcToggleBtn' then
        TbAp:= ClsAp.Row(I);
    Chk('T14 finding1: append+db runtime_refs stays 2 when the LAST append walks none of this class', V(TbAp, 'runtime_refs') = '2', V(TbAp, 'runtime_refs'));
    Chk('T14 finding1: append+db instances 3 across the merge', V(TbAp, 'instances') = '3', V(TbAp, 'instances'));
    // ---- final-review finding 2: class-tree count fallback composes with a DOTTED path ----
    PutDfm('gv_srcDot_FrmDot.dfm.txt', 'srcdot\FrmDot.dfm');
    var OutDot: string:= Fx.P('out-dot');
    Gv(['--root', Fx.P('srcdot'), '--out', OutDot, '--db', LibDb]);
    var DotLabel: string:= 'T15 finding2: dotted tree fallback count_prop/default/effective/inferred/agree';
    if TFile.Exists(TPath.Combine(OutDot, 'instances.tsv')) then
    begin
      var RDot: TRow:= Load(OutDot, 'instances.tsv').Row(0);
      Chk(DotLabel, (V(RDot, 'count_prop') = 'Options.NumGlyphs') and (V(RDot, 'count_value') = '') and (V(RDot, 'count_default') = '3') and  // dl:ok boolean-expression-complexity@eb99 -- REVIEWED 2026-12-06 DTEST4D: one runner check is one conjunction; kept as the runner states it
        (V(RDot, 'count_effective') = '3') and (V(RDot, 'inferred_n') = '3') and (V(RDot, 'agree') = 'Y'),
        V(RDot, 'count_prop') + '/' + V(RDot, 'count_value') + '/' + V(RDot, 'count_default') + '/' + V(RDot, 'count_effective') + '/' + V(RDot, 'inferred_n') + '/' + V(RDot, 'agree'));
    end
    else
      Chk(DotLabel, False, 'instances.tsv missing');
    // ---- final-review finding 4: gallery.html card order must be deterministic ----
    Gv(['--root', Src, '--out', Fx.P('out-gallery-1'), '--db', LibDb]);
    Gv(['--root', Src, '--out', Fx.P('out-gallery-2'), '--db', LibDb]);
    var G1: TBytes:= FileBytes(Fx.P('out-gallery-1'), 'gallery.html');
    Chk('T16 finding4: gallery.html is byte-identical across repeated runs', (Length(G1) > 0) and BytesEqual(G1, FileBytes(Fx.P('out-gallery-2'), 'gallery.html')));
    // ---- E1: a text .dfm is decoded by the project's .dfm encoding rule (UTF-16 LE BOM file) ----
    var TxtU: string:= 'object FrmU: TFrmU'#13#10'  Caption = ''U' + #$E9 + ''''#13#10'  object BtnU: TabcToggleBtn'#13#10'    NumGlyphs = 4'#13#10'    Picture.Data = ' +
      ToDfmHex(Pay4).Replace(#10, #13#10) + #13#10'  end'#13#10'end'#13#10;
    var UBytes: TBytes:= TBytes.Create($FF, $FE) + TEncoding.Unicode.GetBytes(TxtU);  // dl:ok magic-literal@4624 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    TDirectory.CreateDirectory(Fx.P('src-utf16'));
    TFile.WriteAllBytes(Fx.P('src-utf16\FrmU.dfm'), UBytes);
    var RunU: TDLProcResult:= Gv(['--root', Fx.P('src-utf16'), '--out', Fx.P('out-utf16')]);
    Chk('E1 utf16 dfm: walk completes, skipped=0', (RunU.ExitCode = 0) and RunU.Both.Contains('skipped=0'), RunU.Both);
    var RowsU: TTsv:= Load(Fx.P('out-utf16'), 'instances.tsv');
    var UHit: Integer:= 0;
    for var I: Integer:= 0 to RowsU.Count - 1 do
      if V(RowsU.Row(I), 'object_path') = 'BtnU' then
        Inc(UHit);
    Chk('E1 utf16 dfm: the file is parsed, its object row present', UHit = 1, 'rows=' + IntToStr(RowsU.Count));
    // ---- exit codes ----
    TDirectory.CreateDirectory(Fx.P('empty'));
    var O2: TDLProcResult:= Gv(['--root', Fx.P('empty'), '--out', Fx.P('out-empty')]);
    Chk('T1 empty tree -> exit 0 and says 0 graphics', (O2.ExitCode = 0) and O2.Both.Contains('graphics=0'), O2.Both);
    var O3: TDLProcResult:= Gv(['--root', Fx.P('nope'), '--out', Fx.P('out-nope')]);
    Chk('T1 missing root -> exit 2', O3.ExitCode = 2, O3.Both);
    var O4: TDLProcResult:= Gv(['--out', Fx.P('out-noroot')]);
    Chk('T1 no --root -> exit 2 with usage', (O4.ExitCode = 2) and O4.Both.Contains('Usage'), O4.Both);
  finally
    Keep.Free;
    Pay.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds2GlyphVacuumTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2GlyphVacuumTest.T1GlyphCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GlyphCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds2GlyphVacuumTest);

end.

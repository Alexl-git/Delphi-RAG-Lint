unit DLT.T4ds1b.ConvertGlyphStrip;

/// <summary>Twin of run_convert_glyph_strip.ps1: `convert-apply --glyph-stitch` realises a #link's G[I/N] expression on the .dfm surface (slices a TBitmap strip, stitches the chosen slots, writes the G[count] leaf after the image leaf); the switch is OFF by default, the ruled 3.4 table holds per instance, the bytes are PIXEL-COMPARED against the source columns at 1/4/8/16/24/32 bpp, the three TODO outcomes write nothing, and a G-link on a class with no N reader is a validate error only under the switch.</summary>
/// <remarks>67 checks, 1:1 with the runner's Check lines: the four R checks read the 20 real TabcToggleBtn payloads of the ORM3 project VARINSP.DFM (a COPY of its bytes is built into a scratch form; the original is never written) and record SKIP when that file is absent, as the runner does (R3 / R4 also SKIP without the cached decode checker). The runner's W1 (.dfm load guard) is done in-process through the RTL's ObjectTextToBinary round trip, which is what its compiled DfmLoadCheck.exe does. The D checks (TdxSmartGlyph really decodes the result) need the compiled DevExpress checker the runner builds with dcc64 into C:\TEMP\draglint_glyphdecode\&lt;hash&gt;: the twin uses that cached exe when it exists and records `SKIP` when it does not (it never builds). BMP / DFM byte builders: DLT.T4ds1b.GlyphKit. Category t4ds1b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_glyph_strip.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@d25d -- REVIEWED 2026-12-06 DTEST4D: one twin fixture holds the whole script of its runner; the per-check tests are one method
  [Category('t4ds1b')]
  TDLT4ds1bConvertGlyphStripTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script of run_convert_glyph_strip.ps1 against the engine under test (TT3.Exe) and records every check in pRec. In-process entry that run_v156_GLYPH's twin (DLT.T4fs18.V156Glyph, check G9) uses as its behaviour control instead of spawning the retired PS runner.</summary>
    /// <param name="pRec">Recorder that receives one verdict per check of the script; the caller owns it.</param>
    class procedure RunInto(pRec: TC4Rec);
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConvertGlyphStripCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1b.GlyphKit;

type
  /// <summary>One convert-apply run: merged output, the parsed JSON line (owned by the TGRunner), exit code.</summary>
  TGRun = record
    Raw: string;
    J: TJSONObject;
    Code: Integer;
  end;

  /// <summary>The fixture of one twin run: the scratch folder, the lib DBs and the helpers that call the engine.</summary>
  TGRunner = class
  strict private
    FFx: TC4Fx;
    FOwn: TObjectList<TJSONValue>;
    FDbA: string;
    FDbB: string;
  public
    constructor Create(pFx: TC4Fx);
    destructor Destroy; override;
    function Engine(const pDir: string; const pArgs: array of string): TDLProcResult;
    function Run(const pDir, pDb, pBook: string; const pExtra: array of string): TGRun;
    property DbA: string read FDbA write FDbA;
    property DbB: string read FDbB write FDbB;
  end;

const
  /// <summary>The runner's slot-picking expression.</summary>
  EXPR = 'G[*/4], G[1/5]G[2/5]G[3/5]G[4/5], G[3/3]G[1/3]';
  /// <summary>Instances with a glyph, in the runner's fixture order.</summary>
  KEYS: array[0..7] of string = ('btn4', 'btn5', 'btn3', 'btnP8', 'btnP4', 'btnP1', 'btn16', 'btn32');
  NOF: array[0..7] of Integer = (4, 5, 3, 4, 4, 5, 4, 4);
  BPPOF: array[0..7] of Integer = (24, 24, 24, 8, 4, 1, 16, 32);
  /// <summary>Strip width and height in pixels per instance (btn4 identity, btn5 slot 5 dropped, btn3 reordered, then the 8 / 4 / 1 / 16 / 32 bpp strips).</summary>
  WOF: array[0..7] of Integer = (128, 160, 96, 64, 52, 65, 32, 32);
  HOF: array[0..7] of Integer = (32, 32, 16, 8, 8, 8, 8, 8);
  TODO_KEYS: array[0..3] of string = ('btn2', 'btnOdd', 'btnPng', 'btnDef');
  CNT_KEYS: array[0..3] of string = ('btn4', 'btn5', 'btn3', 'btnP1');
  CNT_WANT: array[0..3] of Integer = (4, 4, 2, 4);
  DEC_WANT: array[0..3] of string = ('btn4 empty=False w=128 h=32 n=4', 'btn5 empty=False w=128 h=32 n=4', 'btn3 empty=False w=64 h=16 n=2', 'btnP8 empty=False w=64 h=8 n=4');
  BMP_CLS = 'TBitmap';
  /// <summary>The real ORM3 form the R checks read (read-only; a scratch copy of its button blocks is what the engine converts).</summary>
  REAL_DFM = 'C:\Projects\DB\ORM3\CLIENT\VARINSP.DFM';  // dl:ok hardcoded-absolute-path@21c6 -- REVIEWED 2026-12-18 TWINGAPS: read-only input of the runner's own R arms (its -RealDfm default); the file is only read, an absent file records SKIP
  R_BUTTONS = 20;
  /// <summary>Bytes of the TBitmap stream header (07 'TBitmap' + Int32 size) before the BMP file.</summary>
  R_PIC_HEADER = 12;
  R_BMP_WIDTH_AT = 18;
  R_BMP_HEIGHT_AT = 22;
  /// <summary>The runner's R2 strip: N=4, output slots 2 then 1.</summary>
  R_STRIP_N = 4;
  R_SLOTS: array[0..1] of Integer = (2, 1);
  ID_R1 = 'R1 all 20 real VARINSP buttons stitch (want 20)';
  ID_R2 = 'R2 every real payload: slot 2 then slot 1 equal the source columns, pixel by pixel';
  ID_R3 = 'R3 all 20 real results DECODE in TdxSmartGlyph: half the source width, same height, two glyphs';
  ID_R4 = 'R4 no real glyph fails to decode';
  FIX_DIR = 'tests\dltester\areas\t4ds1b\fixtures\glyph\';

function SlotsOf(pIdx: Integer): TArray<Integer>;
begin
  Result:= [1, 2, 3, 4];  // dl:ok magic-literal@dfcd -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  if pIdx = 2 then
    Result:= [3, 1];  // dl:ok magic-literal@70bc -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
end;

function SlotsText(const pS: TArray<Integer>): string;
begin
  Result:= '';
  for var S: Integer in pS do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(S);
end;

function IdW2(pIdx: Integer): string;
begin
  Result:= Format('W2 %s: stitched pixels equal the source columns (N=%d, slots %s, %dbpp)', [KEYS[pIdx], NOF[pIdx], SlotsText(SlotsOf(pIdx)), BPPOF[pIdx]]);
end;

function IdW4(pIdx: Integer): string;
begin
  Result:= Format('W4 %s: a TODO outcome writes neither the image nor the count', [TODO_KEYS[pIdx]]);
end;

function IdC1(pIdx: Integer): string;
begin
  Result:= Format('C1 %s: G[count] = %d, the chosen alternative''s slots', [CNT_KEYS[pIdx], CNT_WANT[pIdx]]);
end;

function IdC2(pIdx: Integer): string;
begin
  Result:= Format('C2 %s: the count leaf is AFTER the image leaf', [CNT_KEYS[pIdx]]);
end;

function IdD2(pIdx: Integer): string;
begin
  Result:= 'D2 TdxSmartGlyph reads ' + DEC_WANT[pIdx];
end;

function AllIds: TArray<string>;
begin
  Result:= ['V1 the three fixture indexes were built',
    'O1 without the switch a G-link book is still REFUSED (exit 1, not yet realised)',
    'I1 info --json advertises glyph_stitch (1.56 GLYPH promotion; the switch stays OFF by default per run)',
    'A0 dry run exits 0 with a parsed apply/1',
    'A1 N=4: glyph-stitched, identity, no dropped slot, rule line 3',
    'A2 N=5: glyph-stitched, slots 1-4, dropped_slots [5], named to the rule line',
    'A3 N=2: glyph-no-alternative with source_n',
    'A4 N=3 on a 64 wide bitmap: glyph-not-a-strip',
    'A5 a PNG payload: glyph-format-unsupported',
    'A6 count property ABSENT = the declared default 1: no N=1 alternative here, so glyph-no-alternative with source_n 1',
    'A7 an EMPTY source glyph is not an error: no outcome at all',
    'A8 a count link produces no outcome of its own (one per instance with a glyph)',
    'A9 invariant 1 holds: items[] = the sum of the six arrays',
    'A10 converted[] still counts INSTANCES (13), not outcomes',
    'A11 three TODO kinds are items with field todos',
    'A12 the source count property is not reported dropped: G[count] replaced it',
    'A13 Picture.Data is not reported dropped or mismatched',
    'W0 --apply exits 0 and wrote the target type',
    'W1 the converted .dfm parses (DfmLoadCheck)'];
  for var I: Integer:= 0 to High(KEYS) do
    Result:= Result + [IdW2(I)];
  Result:= Result + ['W3 POSITIVE CONTROL the pixel compare FAILS on the wrong slot order'];
  for var I: Integer:= 0 to High(TODO_KEYS) do
    Result:= Result + [IdW4(I)];
  Result:= Result + ['W5 btnNone: no source glyph, no target leaf'];
  for var I: Integer:= 0 to High(CNT_KEYS) do
    Result:= Result + [IdC1(I), IdC2(I)];
  Result:= Result + ['T1 one TODO line per TODO outcome, in the unit',
    'T2 the TODOs sit at the TOP of the implementation section',
    'T3 each TODO names instance, source path and rule line',
    'T4 text mode prints a prominent GLYPH TODO line per TODO outcome',
    'T5 text mode prints the ruled glyph-stitched sentence',
    'P1 a book with no G-link has no glyph outcome and no glyph TODO',
    'P2 glyphs[] is present and empty with the switch off too (additive)',
    'K1 no --castlib: nothing is stitched, every glyph is a TODO naming the cast library',
    'V2 a descendant of a table class validates under the switch',
    'V3 a class outside the table is a validate ERROR under the switch, naming the class',
    'V4 POSITIVE CONTROL without the switch the same book is not refused for its reader',
    'V5 parse-only stays silent: nothing to resolve',
    'S1 a plain-path G-link does NOT rename its .pas access site',
    'S2 the site is reported, never silent',
    'S3 a no-cast G-link across different leaf types writes nothing (no identity to keep the framing by)',
    'D0 the decode checker builds (RAD Studio + DevExpress dcus)',
    'D1 POSITIVE CONTROL the hand-built source payloads decode in the VCL'];
  for var I: Integer:= 0 to High(DEC_WANT) do
    Result:= Result + [IdD2(I)];
  Result:= Result + ['D3 no glyph on the converted form fails to decode', ID_R1, ID_R2, ID_R3, ID_R4];
end;

constructor TGRunner.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FOwn:= TObjectList<TJSONValue>.Create(True);
end;

destructor TGRunner.Destroy;
begin
  FOwn.Free;
  inherited Destroy;
end;

function TGRunner.Engine(const pDir: string; const pArgs: array of string): TDLProcResult;
begin
  FFx.Cwd:= pDir;
  Result:= TT3.Go(FFx, pArgs);
end;

function TGRunner.Run(const pDir, pDb, pBook: string; const pExtra: array of string): TGRun;
begin
  var A: TArray<string>:= ['convert-apply', '--unit', 'GlyphForm.pas', '--rules', pBook, '--db', pDb, '--db', FDbA, '--db', FDbB];
  for var S: string in pExtra do
    A:= A + [S];
  var P: TDLProcResult:= Engine(pDir, A);
  Result.Raw:= P.Both;
  Result.Code:= P.ExitCode;
  Result.J:= nil;
  for var L: string in Result.Raw.Split([#10]) do
    if L.TrimLeft.StartsWith('{') then
    begin
      var V: TJSONValue:= TJSONObject.ParseJSONValue(L.Trim);
      if V <> nil then
      begin
        FOwn.Add(V);
        if V is TJSONObject then
          Result.J:= TJSONObject(V);
      end;
      Break;
    end;
end;

function GArr(pObj: TJSONObject; const pKey: string): TJSONArray;
begin
  Result:= nil;
  if pObj <> nil then
  begin
    var V: TJSONValue:= pObj.GetValue(pKey);
    if V is TJSONArray then
      Result:= TJSONArray(V);
  end;
end;

function GCnt(pObj: TJSONValue; const pKey: string): Integer;
begin
  Result:= 0;
  if pObj is TJSONObject then
  begin
    var A: TJSONArray:= GArr(TJSONObject(pObj), pKey);
    if A <> nil then
      Result:= A.Count;
  end;
end;

function GStr(pObj: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    if (V <> nil) and (V is not TJSONNull) then
      Result:= V.Value;
  end;
end;

function GInt(pObj: TJSONValue; const pKey: string): Int64;
begin
  Result:= -1;
  if pObj is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
    if V is TJSONNumber then
      Result:= TJSONNumber(V).AsInt64;
  end;
end;

function GJson(pV: TJSONValue): string;
begin
  Result:= (if pV = nil then '' else pV.ToJSON);
end;

function GlyphOf(pJ: TJSONObject; const pInst: string): TJSONValue;
begin
  Result:= nil;
  var A: TJSONArray:= GArr(pJ, 'glyphs');
  if A <> nil then
    for var E: TJSONValue in A do
      if GStr(E, 'instance') = pInst then
        Exit(E);
end;

function GlyphCountOf(pJ: TJSONObject; const pKind, pMsgRx: string): Integer;
begin
  Result:= 0;
  var A: TJSONArray:= GArr(pJ, 'glyphs');
  if A <> nil then
    for var E: TJSONValue in A do
      if (GStr(E, 'kind') = pKind) and ((pMsgRx = '') or TRegEx.IsMatch(GStr(E, 'message'), pMsgRx)) then
        Inc(Result);
end;

function StringsJoined(pJ: TJSONObject; const pKeys: array of string; const pSep: string): string;
begin
  Result:= '';
  for var K: string in pKeys do
  begin
    var A: TJSONArray:= GArr(pJ, K);
    if A <> nil then
      for var E: TJSONValue in A do
        Result:= Result + (if Result = '' then '' else pSep) + E.Value;
  end;
end;

function DfmLoadFailure(const pPath: string): string;
begin
  Result:= '';
  var Src: TMemoryStream:= TMemoryStream.Create;
  var Bin1: TMemoryStream:= TMemoryStream.Create;
  var Txt: TMemoryStream:= TMemoryStream.Create;
  var Bin2: TMemoryStream:= TMemoryStream.Create;
  try
    try
      Src.LoadFromFile(pPath);  // dl:ok default-encoding-io@2918 -- REVIEWED 2026-12-06 DTEST4D: LoadFromFile of a .dfm into a memory stream is the runner checker's own call (DfmLoadCheck.dpr)
      ObjectTextToBinary(Src, Bin1);
      Bin1.Position:= 0;
      ObjectBinaryToText(Bin1, Txt);
      Txt.Position:= 0;
      ObjectTextToBinary(Txt, Bin2);
      if not ((Bin1.Size = Bin2.Size) and CompareMem(Bin1.Memory, Bin2.Memory, Bin1.Size)) then
        Result:= 'FAIL ' + pPath + ': binary -> text -> binary is not byte-identical';
    except
      on E: Exception do
        Result:= 'FAIL ' + pPath + ': ' + E.ClassName + ': ' + E.Message;
    end;
  finally
    Bin2.Free;
    Txt.Free;
    Bin1.Free;
    Src.Free;
  end;
end;

function BlockOf(const pText, pComp: string): string;
begin
  Result:= TRegEx.Match(pText, '(?s)object ' + pComp + '\b.*?\r?\n  end').Value;
end;

function GlyphBytes(const pText, pComp: string): TBytes;
begin
  var M: TMatch:= TRegEx.Match(BlockOf(pText, pComp), '(?s)OptionsImage\.Glyph\.Data = \{([0-9A-Fa-f\s]*)\}');
  Result:= (if M.Success then TGlyphKit.FromHex(TRegEx.Replace(M.Groups[1].Value, '\s', '')) else nil);
end;

function WriteBook(pFx: TC4Fx; const pName, pText: string): string;
begin
  pFx.Put(pName, pText);
  Result:= pFx.P(pName);
end;

function FixText(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(FIX_DIR + pName), TEncoding.ASCII);
end;

/// <summary>The cached DevExpress glyph decode checker the runner compiles with dcc64, or '' when it was never built here.</summary>
function DecodeChecker: string;
begin
  Result:= '';
  var Dpr: string:= TDLPaths.Repo('tests\tools\checkers\GlyphDecodeCheck.dpr');
  if not TFile.Exists(Dpr) then
    Exit;
  var Hash: string:= THashSHA2.GetHashStringFromFile(Dpr).Substring(0, 12).ToUpper;  // dl:ok magic-literal@a0d5 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
  var Exe: string:= GetEnvironmentVariable('SystemDrive') + '\TEMP\draglint_glyphdecode\' + Hash + '\GlyphDecodeCheck.exe';
  if TFile.Exists(Exe) then
    Result:= Exe;
end;

function Lines(const pText: string): TArray<string>;
begin
  Result:= TRegEx.Split(pText, '\r?\n');
end;

function HasLine(const pLines: TArray<string>; const pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if L = pLine then
      Exit(True);
end;

/// <summary>The R checks: the 20 real buttons of VARINSP.DFM, stitched and pixel-compared; SKIP rows when the real form is absent.</summary>
procedure RealArms(pRec: TC4Rec; pFx: TC4Fx; pG: TGRunner; const pCast, pChecker: string);
begin
  if not TFile.Exists(REAL_DFM) then
  begin
    for var Id: string in [ID_R1, ID_R2, ID_R3, ID_R4] do
      pRec.Add(Id, True, 'SKIP: -RealDfm absent');
    Exit;
  end;
  // ASCII is enough: only hex payloads and NumGlyphs are lifted out of the real blocks (a copy; REAL_DFM is never written).
  var Real: string:= TEncoding.ASCII.GetString(TFile.ReadAllBytes(REAL_DFM));
  var Names: TArray<string>:= [];
  var Before: string:= 'object GlyphForm: TGlyphForm'#13#10;
  var Fields: string:= '';
  for var M: TMatch in TRegEx.Matches(Real, '(?ms)^(\s*)object (\w+): TabcToggleBtn\r?\n.*?^\1end\r?\n') do
  begin
    Names:= Names + [M.Groups[2].Value];
    // Only the properties the fixture classes declare; the rest of the real block is irrelevant to the bytes.
    Before:= Before + '  object ' + M.Groups[2].Value + ': TabcToggleBtn'#13#10'    ' + TRegEx.Match(M.Value, '(?s)Picture\.Data = \{[0-9A-Fa-f\s]*\}').Value +
      #13#10'    ' + TRegEx.Match(M.Value, 'NumGlyphs = \d+').Value + #13#10'  end'#13#10;
    Fields:= Fields + '    ' + M.Groups[2].Value + ': TabcToggleBtn;'#13#10;
  end;
  Before:= Before + 'end'#13#10;
  pFx.Put('appr\GlyphForm.dfm', Before);
  pFx.Put('appr\GlyphForm.pas', 'unit GlyphForm;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Classes, Abcbtn;'#13#10#13#10'type'#13#10'  TGlyphForm = class(TDataModule)'#13#10 + Fields +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  var AppR: string:= pFx.P('appr');
  var DbR: string:= pFx.P('dbR.sqlite');
  pG.Engine(pFx.Work, ['index', AppR, '--db', DbR]);
  var Book: string:= WriteBook(pFx, 'r.rules', '#convert Abcbtn.TabcToggleBtn -> LibB.TGlyphDstBtn, LibB'#13#10'#link OptionsImage.Glyph <- Picture G[2/4]G[1/4] : AssignGraphic'#13#10'#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10);
  var Rr: TGRun:= pG.Run(AppR, DbR, Book, ['--glyph-stitch', '--castlib', pCast, '--apply', '--format', 'json']);
  var Stitched: Integer:= GlyphCountOf(Rr.J, 'glyph-stitched', '');
  pRec.Add(ID_R1, (Length(Names) = R_BUTTONS) and (Stitched = R_BUTTONS), Rr.Raw);
  var DfmR: string:= TPath.Combine(AppR, 'GlyphForm.dfm');
  var After: string:= TFile.ReadAllText(DfmR, TEncoding.ASCII);
  var Bad: string:= '';
  var WantDec: TArray<string>:= [];
  for var Nm: string in Names do
  begin
    var Mb: TMatch:= TRegEx.Match(Before, '(?s)object ' + Nm + '\b.*?Picture\.Data = \{([0-9A-Fa-f\s]*)\}');
    var Pay: TBytes:= TGlyphKit.FromHex(TRegEx.Replace(Mb.Groups[1].Value, '\s', ''));
    var Src: TBytes:= Copy(Pay, R_PIC_HEADER, Length(Pay) - R_PIC_HEADER);
    var Ma: TMatch:= TRegEx.Match(After, '(?s)object ' + Nm + '\b.*?OptionsImage\.Glyph\.Data = \{([0-9A-Fa-f\s]*)\}');
    if not Ma.Success then
    begin
      Bad:= Nm + ': no glyph written';
      Break;
    end;
    var Cmp: string:= TGlyphKit.ComparePixels(TGlyphKit.FromHex(TRegEx.Replace(Ma.Groups[1].Value, '\s', '')), Src, R_STRIP_N, R_SLOTS);
    if Cmp <> '' then
    begin
      Bad:= Nm + ': ' + Cmp;
      Break;
    end;
    WantDec:= WantDec + [Format('GLYPH GlyphForm.dfm %s empty=False w=%d h=%d n=2', [Nm, TGlyphKit.Int32At(Src, R_BMP_WIDTH_AT) div 2, TGlyphKit.Int32At(Src, R_BMP_HEIGHT_AT)])];
  end;
  pRec.Add(ID_R2, Bad = '', Bad);
  if pChecker = '' then
  begin
    pRec.Add(ID_R3, True, 'SKIP: GlyphDecodeCheck.exe is not built on this machine');
    pRec.Add(ID_R4, True, 'SKIP: GlyphDecodeCheck.exe is not built on this machine');
    Exit;
  end;
  var Dec: TArray<string>:= Lines(TDLProcess.Run(pChecker, [DfmR], pFx.Work).Both);
  var Missing: string:= '';
  for var W: string in WantDec do
    if not HasLine(Dec, W) then
      Missing:= Missing + W + #10;
  pRec.Add(ID_R3, (Length(WantDec) = R_BUTTONS) and (Missing = ''), Missing + #10 + string.Join(#10, Dec));
  pRec.Add(ID_R4, not TRegEx.IsMatch(string.Join(#10, Dec), '(?m)^(GLYPHFAIL|FATAL|ERR) '), string.Join(#10, Dec));
end;

procedure TDLT4ds1bConvertGlyphStripTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunInto(FRec);
end;

class procedure TDLT4ds1bConvertGlyphStripTest.RunInto(pRec: TC4Rec);  // dl:ok cyclomatic-complexity@90f7 -- REVIEWED 2026-12-18 GLYPHG9: one script transcribed check for check from the runner (now an in-process entry, RunInto, shared with the V156Glyph twin); the R arms live in RealArms
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1bglyph');
  var G: TGRunner:= TGRunner.Create(Fx);
  try
    var LibA: string:= Fx.P('libA');
    var LibB: string:= Fx.P('libB');
    var App: string:= Fx.P('app');
    Fx.Put('libA\Abcbtn.pas', FixText('Abcbtn.pas.txt'));
    Fx.Put('libB\LibB.pas', FixText('LibB.pas.txt'));
    var Cast: string:= WriteBook(Fx, 'g.castlib', FixText('g.castlib.txt'));

    // ---- the images and the form: every pixel has a known value ----
    var Files: array[0..7] of TBytes;
    for var I: Integer:= 0 to High(KEYS) do
      Files[I]:= TGlyphKit.MakeBmp(WOF[I], HOF[I], BPPOF[I]);
    var Ind: string:= '      ';
    var PngFile: TBytes:= [$89, $50, $4E, $47, $0D, $0A, $1A, $0A, 0, 0, 0, 0];  // dl:ok magic-literal@7839 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var Dfm: string:= 'object GlyphForm: TGlyphForm'#13#10;
    for var I: Integer:= 0 to High(KEYS) do
    begin
      // btn4 streams the count BEFORE the picture, everything else after it: the output order must not depend on that.
      var Pic: string:= '    Picture.Data = ' + TGlyphKit.DfmHex(TGlyphKit.Pic(Files[I], BMP_CLS), Ind) + #13#10;
      var Num: string:= '    NumGlyphs = ' + IntToStr(NOF[I]) + #13#10;
      Dfm:= Dfm + '  object ' + KEYS[I] + ': TabcToggleBtn'#13#10'    Caption = ''' + KEYS[I] + ''''#13#10 + (if I = 0 then Num + Pic else Pic + Num) + '  end'#13#10;
    end;
    var Bmp64: string:= TGlyphKit.DfmHex(TGlyphKit.Pic(TGlyphKit.MakeBmp(64, 16, 24), BMP_CLS), Ind);  // dl:ok magic-literal@a01d -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Dfm:= Dfm + '  object btn2: TabcToggleBtn'#13#10'    Picture.Data = ' + Bmp64 + #13#10'    NumGlyphs = 2'#13#10'  end'#13#10;
    Dfm:= Dfm + '  object btnOdd: TabcToggleBtn'#13#10'    Picture.Data = ' + Bmp64 + #13#10'    NumGlyphs = 3'#13#10'  end'#13#10;
    Dfm:= Dfm + '  object btnPng: TabcToggleBtn'#13#10'    Picture.Data = ' + TGlyphKit.DfmHex(TGlyphKit.Pic(PngFile, 'TPngImage'), Ind) + #13#10'    NumGlyphs = 4'#13#10'  end'#13#10;
    Dfm:= Dfm + '  object btnDef: TabcToggleBtn'#13#10'    Picture.Data = ' + TGlyphKit.DfmHex(TGlyphKit.Pic(TGlyphKit.MakeBmp(32, 16, 24), BMP_CLS), Ind) + #13#10'  end'#13#10;  // dl:ok magic-literal@12b8 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    Dfm:= Dfm + '  object btnNone: TabcToggleBtn'#13#10'    Caption = ''no glyph at all'''#13#10'  end'#13#10;
    Dfm:= Dfm + 'end'#13#10;
    Fx.Put('app\GlyphForm.dfm', Dfm);
    var Fields: string:= '';
    for var I: Integer:= 0 to High(KEYS) do
      Fields:= Fields + '    ' + KEYS[I] + ': TabcToggleBtn;'#13#10;
    for var K: string in ['btn2', 'btnOdd', 'btnPng', 'btnDef', 'btnNone'] do
      Fields:= Fields + '    ' + K + ': TabcToggleBtn;'#13#10;
    var PasText: string:= 'unit GlyphForm;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Classes, Abcbtn;'#13#10#13#10'type'#13#10'  TGlyphForm = class(TDataModule)'#13#10 + Fields +
      '  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'procedure Touch(F: TGlyphForm);'#13#10'begin'#13#10'  F.btn4.Picture:= nil;'#13#10'end;'#13#10#13#10'end.'#13#10;
    Fx.Put('app\GlyphForm.pas', PasText);

    var Rules: string:= WriteBook(Fx, 'g.rules', '#convert Abcbtn.TabcToggleBtn -> LibB.TGlyphDstBtn, LibB'#13#10'#link Caption <- Caption'#13#10 +
      '#link OptionsImage.Glyph <- Picture ' + EXPR + ' : AssignGraphic'#13#10'#link OptionsImage.NumGlyphs <- Picture G[count]'#13#10);
    var RulesPlain: string:= WriteBook(Fx, 'plain.rules', '#convert Abcbtn.TabcToggleBtn -> LibB.TGlyphDstBtn, LibB'#13#10'#link Caption <- Caption'#13#10 +
      '#link OptionsImage.Glyph <- Picture : AssignGraphic'#13#10'#link OptionsImage.NumGlyphs <- NumGlyphs'#13#10);
    G.DbA:= Fx.P('dbA.sqlite');
    G.DbB:= Fx.P('dbB.sqlite');
    var DbApp: string:= Fx.P('dbApp.sqlite');
    G.Engine(Fx.Work, ['index', LibA, '--db', G.DbA]);
    G.Engine(Fx.Work, ['index', LibB, '--db', G.DbB]);
    G.Engine(Fx.Work, ['index', App, '--db', DbApp]);
    pRec.Add('V1 the three fixture indexes were built', TFile.Exists(G.DbA) and TFile.Exists(G.DbB) and TFile.Exists(DbApp), '');

    // ---- O / I: OFF by default ----
    var Off: TGRun:= G.Run(App, DbApp, Rules, ['--castlib', Cast]);
    pRec.Add('O1 without the switch a G-link book is still REFUSED (exit 1, not yet realised)', (Off.Code = 1) and Off.Raw.Contains('not yet realised'), Off.Raw);
    var Info: string:= G.Engine(Fx.Work, ['info', '--json', '--db', DbApp]).Both;
    pRec.Add('I1 info --json advertises glyph_stitch (1.56 GLYPH promotion; the switch stays OFF by default per run)',
      Info.Contains('lazy_validate') and TRegEx.IsMatch(Info, '"glyph_stitch"\s*:\s*true'), Info);

    // ---- A: the ruled 3.4 table on glyphs[] ----
    var Dry: TGRun:= G.Run(App, DbApp, Rules, ['--glyph-stitch', '--castlib', Cast, '--format', 'json']);
    pRec.Add('A0 dry run exits 0 with a parsed apply/1', (Dry.Code = 0) and (Dry.J <> nil), Dry.Raw);
    var O4: TJSONValue:= GlyphOf(Dry.J, 'btn4');
    var O5: TJSONValue:= GlyphOf(Dry.J, 'btn5');
    var O2: TJSONValue:= GlyphOf(Dry.J, 'btn2');
    var OOdd: TJSONValue:= GlyphOf(Dry.J, 'btnOdd');
    var OPng: TJSONValue:= GlyphOf(Dry.J, 'btnPng');
    var ODef: TJSONValue:= GlyphOf(Dry.J, 'btnDef');
    pRec.Add('A1 N=4: glyph-stitched, identity, no dropped slot, rule line 3',
      (GStr(O4, 'kind') = 'glyph-stitched') and (GInt(O4, 'source_n') = 4) and (GStr(O4, 'alternative') = 'G[*/4]') and (GCnt(O4, 'dropped_slots') = 0) and (GInt(O4, 'rule_line') = 3), GJson(O4));  // dl:ok magic-literal@768f -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var Dropped: string:= '';
    if (O5 is TJSONObject) and (GArr(TJSONObject(O5), 'dropped_slots') <> nil) then
      for var E: TJSONValue in GArr(TJSONObject(O5), 'dropped_slots') do
        Dropped:= Dropped + (if Dropped = '' then '' else ',') + E.Value;
    pRec.Add('A2 N=5: glyph-stitched, slots 1-4, dropped_slots [5], named to the rule line',
      (GStr(O5, 'kind') = 'glyph-stitched') and (GInt(O5, 'source_n') = 5) and (GStr(O5, 'alternative') = 'G[1/5]G[2/5]G[3/5]G[4/5]') and (Dropped = '5') and  // dl:ok magic-literal@0c22 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
      TRegEx.IsMatch(GStr(O5, 'message'), 'slot 5 dropped by rule line 3'), GJson(O5));
    pRec.Add('A3 N=2: glyph-no-alternative with source_n', (GStr(O2, 'kind') = 'glyph-no-alternative') and (GInt(O2, 'source_n') = 2), GJson(O2));
    pRec.Add('A4 N=3 on a 64 wide bitmap: glyph-not-a-strip', GStr(OOdd, 'kind') = 'glyph-not-a-strip', GJson(OOdd));
    pRec.Add('A5 a PNG payload: glyph-format-unsupported', GStr(OPng, 'kind') = 'glyph-format-unsupported', GJson(OPng));
    pRec.Add('A6 count property ABSENT = the declared default 1: no N=1 alternative here, so glyph-no-alternative with source_n 1',
      (GStr(ODef, 'kind') = 'glyph-no-alternative') and (GInt(ODef, 'source_n') = 1), GJson(ODef));
    pRec.Add('A7 an EMPTY source glyph is not an error: no outcome at all', GlyphOf(Dry.J, 'btnNone') = nil, '');
    pRec.Add('A8 a count link produces no outcome of its own (one per instance with a glyph)', GCnt(Dry.J, 'glyphs') = 12, IntToStr(GCnt(Dry.J, 'glyphs')));  // dl:ok magic-literal@ce44 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var Sum: Integer:= GCnt(Dry.J, 'converted') + GCnt(Dry.J, 'access_sites') + GCnt(Dry.J, 'creator_sites') + GCnt(Dry.J, 'todos') + GCnt(Dry.J, 'reemit_notes') + GCnt(Dry.J, 'warnings');
    pRec.Add('A9 invariant 1 holds: items[] = the sum of the six arrays', (Dry.J <> nil) and (GCnt(Dry.J, 'items') = Sum), Format('%d vs %d', [GCnt(Dry.J, 'items'), Sum]));
    pRec.Add('A10 converted[] still counts INSTANCES (13), not outcomes', GCnt(Dry.J, 'converted') = 13, IntToStr(GCnt(Dry.J, 'converted')));  // dl:ok magic-literal@0993 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var GlyphTodos: Integer:= 0;
    var GlyphItems: string:= '';
    if GArr(Dry.J, 'items') <> nil then
      for var E: TJSONValue in GArr(Dry.J, 'items') do
        if GStr(E, 'kind').StartsWith('glyph-') then
        begin
          GlyphItems:= GlyphItems + E.ToJSON;  // dl:ok concat-in-loop@2b99 -- REVIEWED 2026-12-06 DTEST4D: a few items of a failure detail string
          if GStr(E, 'field') = 'todos' then
            Inc(GlyphTodos);
        end;
    pRec.Add('A11 three TODO kinds are items with field todos', GlyphTodos = 4, GlyphItems);  // dl:ok magic-literal@857d -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var AllNotes: string:= StringsJoined(Dry.J, ['reemit_notes', 'warnings'], ' || ');
    pRec.Add('A12 the source count property is not reported dropped: G[count] replaced it', not TRegEx.IsMatch(AllNotes, 'dropped NumGlyphs'), AllNotes);
    pRec.Add('A13 Picture.Data is not reported dropped or mismatched', not TRegEx.IsMatch(AllNotes, '(dropped|mismatched) Picture'), AllNotes);

    // ---- W: the write path, on a COPY ----
    var AppW: string:= Fx.P('appw');
    Fx.Put('appw\GlyphForm.pas', PasText);
    Fx.Put('appw\GlyphForm.dfm', Dfm);
    var DbW: string:= Fx.P('dbW.sqlite');
    G.Engine(Fx.Work, ['index', AppW, '--db', DbW]);
    var W: TGRun:= G.Run(AppW, DbW, Rules, ['--glyph-stitch', '--castlib', Cast, '--apply']);
    var WDfm: string:= TPath.Combine(AppW, 'GlyphForm.dfm');
    var Written: string:= TFile.ReadAllText(WDfm, TEncoding.ASCII);
    var WrittenPas: string:= TFile.ReadAllText(TPath.Combine(AppW, 'GlyphForm.pas'), TEncoding.ASCII);
    pRec.Add('W0 --apply exits 0 and wrote the target type', (W.Code = 0) and Written.Contains('TGlyphDstBtn'), W.Raw);
    var LoadFail: string:= DfmLoadFailure(WDfm);
    pRec.Add('W1 the converted .dfm parses (DfmLoadCheck)', LoadFail = '', LoadFail);
    for var I: Integer:= 0 to High(KEYS) do
    begin
      var R: string:= TGlyphKit.ComparePixels(GlyphBytes(Written, KEYS[I]), Files[I], NOF[I], SlotsOf(I));
      pRec.Add(IdW2(I), R = '', R);
    end;
    // POSITIVE CONTROL for the comparer: the identity bytes against the WRONG slots.
    var Ctl: string:= TGlyphKit.ComparePixels(GlyphBytes(Written, 'btn4'), Files[0], 4, [2, 1, 3, 4]);  // dl:ok magic-literal@f09a -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    pRec.Add('W3 POSITIVE CONTROL the pixel compare FAILS on the wrong slot order', Ctl <> '', 'the comparer cannot fail');
    for var I: Integer:= 0 to High(TODO_KEYS) do
    begin
      var B: string:= BlockOf(Written, TODO_KEYS[I]);
      pRec.Add(IdW4(I), not TRegEx.IsMatch(B, 'OptionsImage\.Glyph') and not TRegEx.IsMatch(B, 'OptionsImage\.NumGlyphs'), B);
    end;
    var Bn: string:= BlockOf(Written, 'btnNone');
    pRec.Add('W5 btnNone: no source glyph, no target leaf', not TRegEx.IsMatch(Bn, 'OptionsImage'), Bn);

    // ---- C: the count leaf and its order ----
    for var I: Integer:= 0 to High(CNT_KEYS) do
    begin
      var B: string:= BlockOf(Written, CNT_KEYS[I]);
      var MC: TMatch:= TRegEx.Match(B, 'OptionsImage\.NumGlyphs = (\d+)');
      pRec.Add(IdC1(I), MC.Success and (StrToIntDef(MC.Groups[1].Value, -1) = CNT_WANT[I]), MC.Value);
      var PosG: Integer:= B.IndexOf('OptionsImage.Glyph.Data');
      pRec.Add(IdC2(I), (PosG < B.IndexOf('OptionsImage.NumGlyphs')) and (PosG >= 0), '');
    end;

    // ---- T: the TODO line and the prominent message ----
    var ImplAt: Integer:= WrittenPas.IndexOf('implementation');
    var TodoLines: TArray<string>:= nil;
    for var L: string in Lines(WrittenPas) do
      if TRegEx.IsMatch(L, '^\{ TODO\(converter\): drag-lint glyph: ') then
        TodoLines:= TodoLines + [L];
    var TodoText: string:= string.Join(#10, TodoLines);
    pRec.Add('T1 one TODO line per TODO outcome, in the unit', Length(TodoLines) = 4, TodoText);  // dl:ok magic-literal@43d7 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    var AfterImpl: TArray<string>:= Lines(WrittenPas.Substring(ImplAt));
    var Head: string:= '';
    for var I: Integer:= 0 to 5 do  // dl:ok magic-literal@c816 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
      if I <= High(AfterImpl) then
        Head:= Head + (if Head = '' then '' else #10) + AfterImpl[I];
    pRec.Add('T2 the TODOs sit at the TOP of the implementation section',
      ((Length(AfterImpl) > 1) and TRegEx.IsMatch(AfterImpl[1], '^\{ TODO\(converter\)')) or ((Length(AfterImpl) > 2) and TRegEx.IsMatch(AfterImpl[2], '^\{ TODO\(converter\)')), Head);
    var T3N: Integer:= 0;
    for var L: string in TodoLines do
      if TRegEx.IsMatch(L, 'btn2\.Picture .*rule line 3') then
        Inc(T3N);
    pRec.Add('T3 each TODO names instance, source path and rule line', T3N = 1, TodoText);
    var Tx: TGRun:= G.Run(App, DbApp, Rules, ['--glyph-stitch', '--castlib', Cast]);
    pRec.Add('T4 text mode prints a prominent GLYPH TODO line per TODO outcome', TRegEx.Matches(Tx.Raw, '(?m)^\*\*\* GLYPH TODO: ').Count = 4, Tx.Raw);  // dl:ok magic-literal@ad5e -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)
    pRec.Add('T5 text mode prints the ruled glyph-stitched sentence',
      TRegEx.IsMatch(Tx.Raw, 'glyph-stitched: Picture N=5 -> OptionsImage\.Glyph G\[1/5\]G\[2/5\]G\[3/5\]G\[4/5\] \(slot 5 dropped by rule line 3\)'), Tx.Raw);

    // ---- P: POSITIVE CONTROL, the same unit with no G-link ----
    var Pl: TGRun:= G.Run(App, DbApp, RulesPlain, ['--glyph-stitch', '--castlib', Cast, '--format', 'json']);
    var PlGlyphTodo: Integer:= 0;
    if GArr(Pl.J, 'todos') <> nil then
      for var E: TJSONValue in GArr(Pl.J, 'todos') do
        if E.Value.Contains('glyph') then
          Inc(PlGlyphTodo);
    pRec.Add('P1 a book with no G-link has no glyph outcome and no glyph TODO', (Pl.Code = 0) and (GCnt(Pl.J, 'glyphs') = 0) and (PlGlyphTodo = 0), Pl.Raw);
    var PlOff: TGRun:= G.Run(App, DbApp, RulesPlain, ['--castlib', Cast, '--format', 'json']);
    pRec.Add('P2 glyphs[] is present and empty with the switch off too (additive)', PlOff.Raw.Contains('"glyphs":[]'), '');

    // ---- K: no cast library ----
    var Kr: TGRun:= G.Run(App, DbApp, Rules, ['--glyph-stitch', '--format', 'json']);
    pRec.Add('K1 no --castlib: nothing is stitched, every glyph is a TODO naming the cast library',
      (Kr.Code = 0) and (GlyphCountOf(Kr.J, 'glyph-stitched', '') = 0) and (GlyphCountOf(Kr.J, 'glyph-format-unsupported', 'cast library') >= 8), Kr.Raw);  // dl:ok magic-literal@6bd2 -- REVIEWED 2026-12-06 DTEST4D: literal copied from the runner check (BMP field offset, strip size, expected count or rule line)

    // ---- V: N4, a G-link on a class with no N reader ----
    var VOut: TDLProcResult:= G.Engine(Fx.Work, ['convert-validate', '--glyph-stitch', '--rules', Rules, '--castlib', Cast, '--from', 'Abcbtn.TabcToggleBtn', '--to', 'LibB.TGlyphDstBtn', '--db', G.DbA, '--db', G.DbB]);
    pRec.Add('V2 a descendant of a table class validates under the switch', VOut.ExitCode = 0, VOut.Both);
    var Nb: string:= WriteBook(Fx, 'n.rules', '#convert Abcbtn.TNoReaderBtn -> LibB.TGlyphDstBtn, LibB'#13#10'#link OptionsImage.Glyph <- Picture G[*/4] : AssignGraphic'#13#10);
    VOut:= G.Engine(Fx.Work, ['convert-validate', '--glyph-stitch', '--rules', Nb, '--castlib', Cast, '--from', 'Abcbtn.TNoReaderBtn', '--to', 'LibB.TGlyphDstBtn', '--db', G.DbA, '--db', G.DbB]);
    pRec.Add('V3 a class outside the table is a validate ERROR under the switch, naming the class',
      (VOut.ExitCode = 1) and TRegEx.IsMatch(VOut.Both, 'line 2: link OptionsImage\.Glyph <- Picture: no glyph-count reader for Abcbtn\.TNoReaderBtn'), VOut.Both);
    VOut:= G.Engine(Fx.Work, ['convert-validate', '--rules', Nb, '--castlib', Cast, '--from', 'Abcbtn.TNoReaderBtn', '--to', 'LibB.TGlyphDstBtn', '--db', G.DbA, '--db', G.DbB]);
    pRec.Add('V4 POSITIVE CONTROL without the switch the same book is not refused for its reader', not VOut.Both.Contains('no glyph-count reader'), VOut.Both);
    VOut:= G.Engine(Fx.Work, ['convert-validate', '--glyph-stitch', '--rules', Nb]);
    pRec.Add('V5 parse-only stays silent: nothing to resolve', (VOut.ExitCode = 0) and not VOut.Both.Contains('no glyph-count reader'), VOut.Both);

    // ---- S: a .pas site of a G-linked member ----
    var Sb: string:= WriteBook(Fx, 's.rules', '#convert Abcbtn.TabcToggleBtn -> LibB.TGlyphDstBtn, LibB'#13#10'#link FlatGlyph <- Picture G[*/4]'#13#10'#link FlatNum <- Picture G[count]'#13#10);
    var AppS: string:= Fx.P('apps');
    Fx.Put('apps\GlyphForm.pas', PasText);
    Fx.Put('apps\GlyphForm.dfm', Dfm);
    var DbS: string:= Fx.P('dbS.sqlite');
    G.Engine(Fx.Work, ['index', AppS, '--db', DbS]);
    var Sr: TGRun:= G.Run(AppS, DbS, Sb, ['--glyph-stitch', '--apply', '--format', 'json']);
    var SPas: string:= TFile.ReadAllText(TPath.Combine(AppS, 'GlyphForm.pas'), TEncoding.ASCII);
    pRec.Add('S1 a plain-path G-link does NOT rename its .pas access site', TRegEx.IsMatch(SPas, 'btn4\.Picture') and not TRegEx.IsMatch(SPas, 'btn4\.FlatGlyph'), SPas);
    pRec.Add('S2 the site is reported, never silent', TRegEx.IsMatch(StringsJoined(Sr.J, ['warnings', 'todos'], ' '), 'glyph[^|]*(GlyphForm\.pas|access|site)'), Sr.Raw);
    pRec.Add('S3 a no-cast G-link across different leaf types writes nothing (no identity to keep the framing by)', GStr(GlyphOf(Sr.J, 'btn4'), 'kind') = 'glyph-format-unsupported', Sr.Raw);

    // ---- D: the real reader (the cached DevExpress checker; never built here) ----
    var Checker: string:= DecodeChecker;
    if Checker = '' then
    begin
      var Skip: string:= 'SKIP: GlyphDecodeCheck.exe is not built on this machine (the runner builds it with dcc64 + the DevExpress dcus; handed to 4E/4F: dcc)';
      pRec.Add('D0 the decode checker builds (RAD Studio + DevExpress dcus)', True, Skip);
      pRec.Add('D1 POSITIVE CONTROL the hand-built source payloads decode in the VCL', True, Skip);
      for var I: Integer:= 0 to High(DEC_WANT) do
        pRec.Add(IdD2(I), True, Skip);
      pRec.Add('D3 no glyph on the converted form fails to decode', True, Skip);
    end
    else
    begin
      pRec.Add('D0 the decode checker builds (RAD Studio + DevExpress dcus)', True, Checker);
      var SrcCtl: string:= WriteBook(Fx, 'srcctl.dfm', Dfm.Replace('TabcToggleBtn', 'TGlyphSrcBtn'));
      var Orig: TArray<string>:= Lines(TDLProcess.Run(Checker, [SrcCtl], Fx.Work).Both);
      pRec.Add('D1 POSITIVE CONTROL the hand-built source payloads decode in the VCL', HasLine(Orig, 'PIC srcctl.dfm btn4 w=128 h=32'), string.Join(#10, Orig));
      var Dec: TArray<string>:= Lines(TDLProcess.Run(Checker, [WDfm], Fx.Work).Both);
      var DecText: string:= string.Join(#10, Dec);
      for var I: Integer:= 0 to High(DEC_WANT) do
        pRec.Add(IdD2(I), HasLine(Dec, 'GLYPH GlyphForm.dfm ' + DEC_WANT[I]), DecText);
      pRec.Add('D3 no glyph on the converted form fails to decode', not TRegEx.IsMatch(DecText, '(?m)^(GLYPHFAIL|FATAL|ERR) '), DecText);
    end;
    RealArms(pRec, Fx, G, Cast, Checker);
  finally
    G.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1bConvertGlyphStripTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1bConvertGlyphStripTest.T1ConvertGlyphStripCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConvertGlyphStripCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4ds1bConvertGlyphStripTest);

end.

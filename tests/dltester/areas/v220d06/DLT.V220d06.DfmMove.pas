unit DLT.V220d06.DfmMove;

/// <summary>2.2 D06: DFM writer hardening -- subtree move (ExtractObject / InsertObjectText), inherited and inline
/// blocks, binary DFMs edited through text, and a round trip over a real-form corpus.</summary>
/// <remarks>White-box: links src\sql\DRagLint.FieldRepo.DfmWrite.pas. Every written text is loaded by the RTL
/// (ObjectTextToBinary, then ObjectBinaryToText) and compared, never only planned. The corpus test reads the folder
/// named by the environment variable DLT_V220D06_CORPUS (copies of real .dfm files; never the originals) and is
/// skipped without it. Category v220d06.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The D06 writer cases. Category v220d06.</summary>
  [TestFixture]
  [Category('v220d06')]
  TDLV220d06DfmMoveTest = class
  public
    /// <summary>A block moved inside its document keeps every byte (collection, binary data, continued string, a
    /// byte above 127) and the form still loads with the same objects.</summary>
    [Test] procedure MoveKeepsEveryByte;
    /// <summary>ExtractObject alone is one removal: the block's lines go, nothing else.</summary>
    [Test] procedure ExtractAloneRemovesTheBlock;
    /// <summary>A block moved into another document at another depth changes only its indentation.</summary>
    [Test] procedure CrossDocumentReindents;
    /// <summary>An inherited block is refused (inherited-object) and nothing is recorded; an `object` block of the
    /// same inherited form moves, its `[n]` order index kept.</summary>
    [Test] procedure InheritedObjectRefused;
    /// <summary>An inline frame moves with its keyword and its inherited contents; its contents are not names of the
    /// form.</summary>
    [Test] procedure InlineFrameMoves;
    /// <summary>The root is refused (root-object).</summary>
    [Test] procedure RootRefused;
    /// <summary>A block cannot go into itself (move-into-self).</summary>
    [Test] procedure MoveIntoSelfRefused;
    /// <summary>A name the form has already is refused (name-taken), a nested one too.</summary>
    [Test] procedure NameTakenRefused;
    /// <summary>Bytes above 127 between a UTF-8 and an ANSI document are refused (encoding-mismatch); an ASCII block
    /// moves.</summary>
    [Test] procedure EncodingMismatchRefused;
    /// <summary>A binary DFM (bare and behind a resource header) opens as text, writes back binary: unchanged =
    /// byte-equal, a moved-back block = byte-equal, an edit = the RTL reads the new value, the header size follows.</summary>
    [Test] procedure BinaryRoundTrip;
    /// <summary>A binary stream whose RTL text does not convert back to the same bytes is refused (binary-roundtrip);
    /// the same stream written as TWriter writes it opens.</summary>
    [Test] procedure BinaryRoundTripRefused;
    /// <summary>A resource header whose size is not the stream's is refused (binary-header).</summary>
    [Test] procedure BinaryHeaderRefused;
    /// <summary>Every .dfm of the corpus folder: each root child moved out and back = byte-equal; the same through
    /// binary; the last child moved first loads with the same objects. Positive control: a one-byte change is seen.</summary>
    [Test] procedure RealCorpusRoundTrip;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.FieldRepo.DfmWrite;

const
  CRLF = #13#10;
  ENV_CORPUS = 'DLT_V220D06_CORPUS';
  BYTE_LIMIT = 255;
  WRITER_BUFFER = 4096;
  RESOURCE_MARK = $FF; // first byte of a resource-format binary DFM
  SMALL_TAG = 5;       // an integer that fits vaInt8

{ ---- helpers ---- }

{ One byte per character, as the writer's buffer sees a file. }
function B(const pText: string): TBytes;
var
  VI: Integer;
begin
  SetLength(Result, Length(pText));
  for VI := 1 to Length(pText) do
    Result[VI - 1] := Ord(pText[VI]) and BYTE_LIMIT;
end;

function S(const pBytes: TBytes): string;
var
  VI: Integer;
begin
  SetLength(Result, Length(pBytes));
  for VI := 0 to High(pBytes) do
    Result[VI + 1] := Char(pBytes[VI]);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function Lines(const pLines: array of string; const pIndent: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pLines do
    Result := Result + pIndent + VLine + CRLF;
end;

{ The RTL's binary form of a text DFM. }
function RtlBinary(const pText: TBytes): TBytes;
var
  VIn, VOut: TBytesStream;
begin
  VIn := TBytesStream.Create(pText);
  VOut := TBytesStream.Create;
  try
    ObjectTextToBinary(VIn, VOut);
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

{ The RTL's resource-format binary of a text DFM (FF 0A 00 header). }
function RtlResource(const pText: TBytes): TBytes;
var
  VIn, VOut: TBytesStream;
begin
  VIn := TBytesStream.Create(pText);
  VOut := TBytesStream.Create;
  try
    ObjectTextToResource(VIn, VOut);
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

function RtlText(const pBinary: TBytes): string;
var
  VIn, VOut: TBytesStream;
  VAt: Integer;
begin
  VAt := Pos('TPF0', S(pBinary)) - 1;
  VIn := TBytesStream.Create(pBinary);
  VOut := TBytesStream.Create;
  try
    VIn.Position := VAt;
    ObjectBinaryToText(VIn, VOut);
    Result := TEncoding.UTF8.GetString(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

{ What the form reader sees: the RTL text of the file, its lines trimmed and sorted (a move at one depth changes the
  order of the blocks and nothing else). The text is loaded by the RTL first: a form it cannot read raises. }
function LoadedLines(const pText: TBytes): string;
var
  VList: TStringList;
  VI: Integer;
begin
  VList := TStringList.Create;
  try
    VList.Text := RtlText(RtlBinary(pText));
    for VI := 0 to VList.Count - 1 do
      VList[VI] := Trim(VList[VI]);
    VList.CaseSensitive := True;
    VList.Sort;
    Result := VList.Text;
  finally
    VList.Free;
  end;
end;

{ Where two texts part: the offset and a few characters of each, for a failure message. }
function FirstDifference(const pA, pB: string): string;
const
  SHOWN = 60;
var
  VI: Integer;
begin
  VI := 1;
  while (VI <= Length(pA)) and (VI <= Length(pB)) and (pA[VI] = pB[VI]) do
    Inc(VI);
  Result := Format('at %d: [%s] vs [%s]', [VI, Copy(pA, VI, SHOWN), Copy(pB, VI, SHOWN)]).Replace(#13, '\r').Replace(#10, '\n');
end;

function RefusalOf(const pProc: TProc): string;
begin
  Result := '';
  try
    pProc;
  except
    on E: EDfmWriteRefusal do
      Result := E.Code;
  end;
end;

{ ---- fixtures ---- }

function QryA(const pIndent: string): string;
begin
  Result := Lines(['object qryA: TFDQuery',
    '  Connection = Conn',
    '  SQL.Strings = (',
    '    ''select * from T''',
    '    ''where X = 1'')',
    '  Params = <',
    '    item',
    '      Name = ''P1''',
    '      DataType = ftInteger',
    '    end>',
    '  Hint = ''Gr'#$F6'n''',
    '  Caption = ''Gr''#246#223''e'' +',
    '    '' und mehr''',
    '  Picture.Data = {',
    '    0A544269746D6170',
    '    FFEE}',
    '  Left = 40',
    '  object qryAID: TIntegerField',
    '    FieldName = ''ID''',
    '  end',
    'end'], pIndent);
end;

function QryB: string;
begin
  Result := Lines(['object qryB: TFDQuery', '  Connection = Conn', '  Left = 120', 'end'], '  ');
end;

function ConnBlock: string;
begin
  Result := Lines(['object Conn: TFDConnection', '  Left = 200', 'end'], '  ');
end;

function DmHead: string;
begin
  Result := Lines(['object DM: TDM', '  OldCreateOrder = False', '  Height = 300'], '');
end;

function DmText: string;
begin
  Result := DmHead + QryA('  ') + QryB + ConnBlock + 'end' + CRLF;
end;

function FormText(const pInside: string): string;
begin
  Result := Lines(['object Form1: TForm1', '  Caption = ''F''', '  object Panel1: TPanel', '    Left = 0'], '') + pInside +
    Lines(['  end', 'end'], '');
end;

function Dm2Text(const pInside: string): string;
begin
  Result := Lines(['object DM2: TDM2', '  Height = 100'], '') + pInside + 'end' + CRLF;
end;

function Doc(const pText: string): TDfmDocument;
begin
  Result := TDfmDocument.Create(B(pText), 'test.dfm');
end;

{ ---- tests ---- }

procedure TDLV220d06DfmMoveTest.MoveKeepsEveryByte;
var
  VDoc: TDfmDocument;
  VSub: TDfmwSubtree;
  VOut: TBytes;
begin
  VDoc := Doc(DmText);
  try
    VSub := VDoc.ExtractObject(VDoc.FindObject('qryA', ''));
    Assert.AreEqual(QryA('  '), VSub.Text, 'the block is every byte of its lines');
    Assert.AreEqual('object', VSub.Kind);
    VDoc.InsertObjectText(0, VSub, ['Conn']);
    VOut := VDoc.Output;
    Assert.AreEqual(DmHead + QryB + ConnBlock + QryA('  ') + 'end' + CRLF, S(VOut));
    Assert.AreEqual(LoadedLines(B(DmText)), LoadedLines(VOut), 'the form loads with the same objects');
  finally
    VDoc.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.ExtractAloneRemovesTheBlock;
var
  VDoc: TDfmDocument;
  VOut: TBytes;
begin
  VDoc := Doc(DmText);
  try
    VDoc.ExtractObject(VDoc.FindObject('qryB', ''));
    VOut := VDoc.Output;
    Assert.AreEqual(DmHead + QryA('  ') + ConnBlock + 'end' + CRLF, S(VOut));
    Assert.IsFalse(SameBytes(VOut, B(DmText)), 'positive control: the output differs');
    Assert.IsTrue(Length(RtlBinary(VOut)) > 0, 'the RTL loads it');
  finally
    VDoc.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.CrossDocumentReindents;
var
  VSource, VTarget: TDfmDocument;
  VSub: TDfmwSubtree;
begin
  VSource := Doc(FormText(QryA('    ')));
  VTarget := Doc(Dm2Text(''));
  try
    VSub := VSource.ExtractObject(VSource.FindObject('qryA', ''));
    Assert.AreEqual('    ', VSub.Indent);
    Assert.AreEqual<Integer>(2, Length(VSub.Names), 'qryA and qryAID');
    VTarget.InsertObjectText(0, VSub, []);
    Assert.AreEqual(Dm2Text(QryA('  ')), S(VTarget.Output), 'only the indentation changed');
    Assert.AreEqual(FormText(''), S(VSource.Output));
    Assert.IsTrue(Length(RtlBinary(VTarget.Output)) > 0, 'the target loads');
    Assert.IsTrue(Length(RtlBinary(VSource.Output)) > 0, 'the source loads');
  finally
    VTarget.Free;
    VSource.Free;
  end;
end;

function InheritedText: string;
begin
  Result := Lines(['inherited Form2: TForm2', '  Caption = ''X''', '  inherited Panel1: TPanel', '    Left = 8',
    '  end', '  object Button9: TButton [3]', '    Left = 1', '  end', 'end'], '');
end;

procedure TDLV220d06DfmMoveTest.InheritedObjectRefused;
var
  VDoc: TDfmDocument;
  VSub: TDfmwSubtree;
begin
  VDoc := Doc(InheritedText);
  try
    Assert.AreEqual('inherited', VDoc.Objects[0].Kind);
    Assert.AreEqual('inherited', VDoc.Objects[1].Kind);
    Assert.AreEqual('object', VDoc.Objects[2].Kind);
    Assert.AreEqual('inherited-object', RefusalOf(
      procedure
      begin
        VDoc.ExtractObject(1);
      end));
    Assert.AreEqual(InheritedText, S(VDoc.Output), 'nothing recorded');
    VSub := VDoc.ExtractObject(2);
    Assert.AreEqual(Lines(['object Button9: TButton [3]', '  Left = 1', 'end'], '  '), VSub.Text, 'positive control');
  finally
    VDoc.Free;
  end;
end;

function FrameForm: string;
begin
  Result := Lines(['object Form3: TForm3', '  object Panel1: TPanel', '    Left = 0', '  end', '  inline Frame11: TFrame1',
    '    Left = 8', '    inherited Label1: TLabel', '      Caption = ''L''', '    end', '  end', 'end'], '');
end;

procedure TDLV220d06DfmMoveTest.InlineFrameMoves;
var
  VDoc: TDfmDocument;
  VSub: TDfmwSubtree;
  VOut: string;
begin
  VDoc := Doc(FrameForm);
  try
    Assert.AreEqual('inline', VDoc.Objects[2].Kind);
    Assert.AreEqual('inherited', VDoc.Objects[3].Kind);
    VSub := VDoc.ExtractObject(VDoc.FindObject('Frame11', ''));
    Assert.AreEqual('inline', VSub.Kind);
    Assert.AreEqual<Integer>(1, Length(VSub.Names), 'Label1 belongs to the frame');
    VDoc.InsertObjectText(VDoc.FindObject('Panel1', ''), VSub, []);
    VOut := S(VDoc.Output);
    Assert.AreEqual(Lines(['object Form3: TForm3', '  object Panel1: TPanel', '    Left = 0', '    inline Frame11: TFrame1',
      '      Left = 8', '      inherited Label1: TLabel', '        Caption = ''L''', '      end', '    end', '  end', 'end'],
      ''), VOut);
    Assert.AreEqual(LoadedLines(B(FrameForm)), LoadedLines(B(VOut)), 'loads with the same objects');
  finally
    VDoc.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.RootRefused;
var
  VDoc: TDfmDocument;
begin
  VDoc := Doc(DmText);
  try
    Assert.AreEqual('root-object', RefusalOf(
      procedure
      begin
        VDoc.ExtractObject(0);
      end));
    Assert.AreEqual(DmText, S(VDoc.Output));
  finally
    VDoc.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.MoveIntoSelfRefused;
var
  VDoc: TDfmDocument;
  VSub: TDfmwSubtree;
begin
  VDoc := Doc(FormText(QryA('    ')));
  try
    VSub := VDoc.ExtractObject(VDoc.FindObject('Panel1', ''));
    Assert.AreEqual('move-into-self', RefusalOf(
      procedure
      begin
        VDoc.InsertObjectText(VDoc.FindObject('qryA', ''), VSub, []);
      end));
    Assert.AreEqual('move-into-self', RefusalOf(
      procedure
      begin
        VDoc.InsertObjectText(VDoc.FindObject('Panel1', ''), VSub, []);
      end));
    Assert.AreEqual('', RefusalOf(
      procedure
      begin
        VDoc.InsertObjectText(0, VSub, []);
      end), 'positive control: back into the root');
  finally
    VDoc.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.NameTakenRefused;
var
  VSource, VTarget, VNested: TDfmDocument;
  VSub: TDfmwSubtree;
begin
  VSource := Doc(DmText);
  VTarget := Doc(Dm2Text(QryA('  ').Replace('qryAID', 'fldX')));
  VNested := Doc(Dm2Text(Lines(['object qryZ: TFDQuery', '  object qryAID: TIntegerField', '  end', 'end'], '  ')));
  try
    VSub := VSource.ExtractObject(VSource.FindObject('qryA', ''));
    Assert.AreEqual('name-taken', RefusalOf(
      procedure
      begin
        VTarget.InsertObjectText(0, VSub, []);
      end));
    Assert.AreEqual('name-taken', RefusalOf(
      procedure
      begin
        VNested.InsertObjectText(0, VSub, []);
      end), 'a nested name');
    Assert.AreEqual(Dm2Text(QryA('  ').Replace('qryAID', 'fldX')), S(VTarget.Output), 'nothing recorded');
  finally
    VNested.Free;
    VTarget.Free;
    VSource.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.EncodingMismatchRefused;
const
  BOM = #$EF#$BB#$BF;
var
  VUtf8, VAnsi: TDfmDocument;
  VSub, VAscii: TDfmwSubtree;
begin
  VUtf8 := Doc(BOM + Lines(['object DM: TDM', '  object qryU: TFDQuery', '    Hint = ''Gr'#$C3#$B6'n''', '  end',
    '  object qryV: TFDQuery', '    Hint = ''plain''', '  end', 'end'], ''));
  VAnsi := Doc(Dm2Text(''));
  try
    VSub := VUtf8.ExtractObject(VUtf8.FindObject('qryU', ''));
    Assert.IsTrue(VSub.Utf8);
    Assert.AreEqual('encoding-mismatch', RefusalOf(
      procedure
      begin
        VAnsi.InsertObjectText(0, VSub, []);
      end));
    VAscii := VUtf8.ExtractObject(VUtf8.FindObject('qryV', ''));
    VAnsi.InsertObjectText(0, VAscii, []);
    Assert.AreEqual(Dm2Text(Lines(['object qryV: TFDQuery', '  Hint = ''plain''', 'end'], '  ')), S(VAnsi.Output),
      'positive control: an ASCII block moves');
  finally
    VAnsi.Free;
    VUtf8.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.BinaryRoundTrip;
var
  VForm: TBytes;
  VDoc: TDfmDocument;
  VSub: TDfmwSubtree;
  VOut: TBytes;
  VSize: Cardinal;
  VForms: TArray<TBytes>;
begin
  VForms := [RtlBinary(B(DmText)), RtlResource(B(DmText))];
  for VForm in VForms do
  begin
    VDoc := TDfmDocument.CreateAny(VForm, 'bin.dfm');
    try
      Assert.IsTrue(VDoc.IsBinary);
      Assert.IsTrue(SameBytes(VForm, VDoc.FileBytes), 'unchanged = byte-equal');
      VSub := VDoc.ExtractObject(VDoc.FindObject('qryB', ''));
      VDoc.InsertObjectText(0, VSub, ['qryA']);
      Assert.IsTrue(SameBytes(VForm, VDoc.FileBytes), 'moved out and back through text = byte-equal');
      VDoc.ClearEdits;
      VDoc.SetProp(VDoc.FindObject('qryB', ''), 'Left', '777', []);
      VOut := VDoc.FileBytes;
      Assert.IsFalse(SameBytes(VForm, VOut), 'positive control: the edit shows');
      Assert.IsTrue(VOut[0] = VForm[0], 'same kind of file');
      Assert.IsTrue(RtlText(VOut).Contains('Left = 777'), 'the RTL reads the new value');
      if VForm[0] = RESOURCE_MARK then
      begin
        Move(VOut[Pos('TPF0', S(VOut)) - 1 - SizeOf(VSize)], VSize, SizeOf(VSize));
        Assert.AreEqual(Cardinal(Length(VOut) - Pos('TPF0', S(VOut)) + 1), VSize, 'header size follows the stream');
      end;
    finally
      VDoc.Free;
    end;
  end;
  VDoc := TDfmDocument.CreateAny(B(DmText), 'text.dfm');
  try
    Assert.IsFalse(VDoc.IsBinary, 'a text DFM stays text');
  finally
    VDoc.Free;
  end;
end;

type
  TWriterAccess = class(TWriter);

{ A one-property stream; pWide = the integer as vaInt32 although it fits a byte (an old or foreign writer). }
function TinyStream(pWide: Boolean): TBytes;
var
  VOut: TBytesStream;
  VW: TWriterAccess;
  VValue: Integer;
begin
  VOut := TBytesStream.Create;
  try
    VW := TWriterAccess.Create(VOut, WRITER_BUFFER);
    try
      VW.WriteSignature;
      VW.WritePrefix([], 0);
      VW.WriteUTF8Str('TX');
      VW.WriteUTF8Str('X');
      VW.WriteUTF8Str('Tag');
      if pWide then
      begin
        VW.WriteValue(vaInt32);
        VValue := SMALL_TAG;
        VW.Write(VValue, SizeOf(VValue));
      end
      else
        VW.WriteInteger(SMALL_TAG);
      VW.WriteListEnd;
      VW.WriteListEnd;
    finally
      VW.Free;
    end;
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
  end;
end;

procedure TDLV220d06DfmMoveTest.BinaryRoundTripRefused;
begin
  Assert.AreEqual('binary-roundtrip', RefusalOf(
    procedure
    begin
      TDfmDocument.CreateAny(TinyStream(True), 'wide.dfm').Free;
    end));
  Assert.AreEqual('', RefusalOf(
    procedure
    begin
      TDfmDocument.CreateAny(TinyStream(False), 'tiny.dfm').Free;
    end), 'positive control: the stream TWriter writes opens');
end;

procedure TDLV220d06DfmMoveTest.BinaryHeaderRefused;
var
  VRes: TBytes;
begin
  VRes := RtlResource(B(DmText));
  Inc(VRes[Pos('TPF0', S(VRes)) - 1 - SizeOf(Cardinal)]);
  Assert.AreEqual('binary-header', RefusalOf(
    procedure
    begin
      TDfmDocument.CreateAny(VRes, 'res.dfm').Free;
    end));
end;

{ ---- corpus ---- }

type
  TCorpusRun = record
    Files, Moves, Binary, LastFirst: Integer;
    Refusals, Failures: TList<string>;
  end;

procedure CorpusFile(const pFile: string; var pRun: TCorpusRun);
var
  VOrig, VBin: TBytes;
  VDoc: TDfmDocument;
  VI, VPrev, VFirst, VLast: Integer;
  VSub: TDfmwSubtree;
  VName: string;
  VAfter, VFirstAfter: TArray<string>;
begin
  VName := ExtractFileName(pFile);
  VOrig := TFile.ReadAllBytes(pFile);
  try
    VDoc := TDfmDocument.Create(VOrig, VName);
  except
    on E: EDfmWriteError do
    begin
      pRun.Refusals.Add(VName + ' open: ' + E.Message);
      Exit;
    end;
  end;
  try
    Inc(pRun.Files);
    VPrev := -1;
    VFirst := -1;
    VLast := -1;
    for VI := 1 to High(VDoc.Objects) do
    begin
      if VDoc.Objects[VI].Parent <> 0 then
        Continue;
      try
        VSub := VDoc.ExtractObject(VI);
        VAfter := nil;
        if VPrev >= 0 then
          VAfter := [VDoc.Objects[VPrev].Name];
        VDoc.InsertObjectText(0, VSub, VAfter);
        if not SameBytes(VOrig, VDoc.Output) then
          pRun.Failures.Add(VName + ': ' + VDoc.Objects[VI].Name + ' out and back is not byte-equal');
        Inc(pRun.Moves);
        if VFirst < 0 then
        begin
          VFirst := VI;
          VFirstAfter := VAfter;
        end;
        VLast := VI;
      except
        on E: EDfmWriteError do
          pRun.Refusals.Add(VName + ' ' + VDoc.Objects[VI].Name + ': ' + E.Message);
      end;
      VDoc.ClearEdits;
      VPrev := VI;
    end;
    if (VFirst >= 0) and (VLast <> VFirst) and (VDoc.Objects[VFirst].Name <> '') then
    begin
      VSub := VDoc.ExtractObject(VLast);
      VDoc.InsertObjectText(0, VSub, []);
      if LoadedLines(VOrig) <> LoadedLines(VDoc.Output) then
        pRun.Failures.Add(VName + ': the last child moved first does not load with the same objects: ' +
          FirstDifference(LoadedLines(VOrig), LoadedLines(VDoc.Output)))
      else
        Inc(pRun.LastFirst);
      VDoc.ClearEdits;
    end;
  finally
    VDoc.Free;
  end;
  VBin := RtlResource(VOrig);
  try
    VDoc := TDfmDocument.CreateAny(VBin, VName + ' (binary)');
    try
      if not SameBytes(VBin, VDoc.FileBytes) then
        pRun.Failures.Add(VName + ': binary unchanged is not byte-equal');
      if VFirst >= 0 then
      begin
        VSub := VDoc.ExtractObject(VFirst);
        VDoc.InsertObjectText(0, VSub, VFirstAfter);
        if not SameBytes(VBin, VDoc.FileBytes) then
          pRun.Failures.Add(VName + ': binary out and back is not byte-equal: ' + VSub.Name + ' ' +
            FirstDifference(S(VBin), S(VDoc.FileBytes)));
      end;
      Inc(pRun.Binary);
    finally
      VDoc.Free;
    end;
  except
    on E: EDfmWriteRefusal do
      pRun.Refusals.Add(VName + ' binary: ' + E.Message);
  end;
end;

procedure TDLV220d06DfmMoveTest.RealCorpusRoundTrip;
var
  VDir, VFile, VReport: string;
  VRun: TCorpusRun;
  VFlip: TBytes;
  VReportLines: TStringList;
begin
  VDir := GetEnvironmentVariable(ENV_CORPUS);
  if (VDir = '') or not TDirectory.Exists(VDir) then
  begin
    Assert.Pass('SKIP: no corpus: set ' + ENV_CORPUS + ' to a folder of COPIED .dfm files');
    Exit;
  end;
  VRun := Default(TCorpusRun);
  VRun.Refusals := TList<string>.Create;
  VRun.Failures := TList<string>.Create;
  VReportLines := TStringList.Create;
  try
    for VFile in TDirectory.GetFiles(VDir, '*.dfm') do
      CorpusFile(VFile, VRun);
    VReportLines.Add(Format('files=%d moves=%d binary=%d last-first=%d refusals=%d failures=%d',
      [VRun.Files, VRun.Moves, VRun.Binary, VRun.LastFirst, VRun.Refusals.Count, VRun.Failures.Count]));
    for VFile in VRun.Refusals do
      VReportLines.Add('REFUSED ' + VFile);
    for VFile in VRun.Failures do
      VReportLines.Add('FAILED ' + VFile);
    VReport := TPath.Combine(TPath.GetDirectoryName(ExcludeTrailingPathDelimiter(VDir)), 'corpus-report.txt');
    VReportLines.SaveToFile(VReport, TEncoding.ASCII);
    VFlip := B(DmText);
    VFlip[10] := VFlip[10] xor 1;
    Assert.IsFalse(SameBytes(B(DmText), VFlip), 'positive control: a one-byte change is detected');
    Assert.IsTrue(VRun.Files > 0, 'the corpus has files');
    Assert.AreEqual<Integer>(0, VRun.Failures.Count, VReportLines.Text);
  finally
    VReportLines.Free;
    VRun.Failures.Free;
    VRun.Refusals.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d06DfmMoveTest);

end.

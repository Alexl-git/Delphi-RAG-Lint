unit DLT.V220d11.GhostDfm;

/// <summary>GHOST-1 core (DragLint.Plugin.GhostDfm): the ghost-check overlay manifest built from unsaved
/// unit buffers and modified forms, and the binary-to-text form stream conversion.</summary>
/// <remarks>Pure code, no IDE: each open form is a fake IGhostFormSource. Scratch files only.
/// Category v220d11.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DragLint.Plugin.GhostDfm;

type
  /// <summary>The manifest builder and the stream conversion.</summary>
  [TestFixture]
  [Category('v220d11')]
  TDLV220d11GhostDfmTest = class
  strict private
    FDir: string;
    FDfm: string;
    FPas: string;
    function Form(pModified: Boolean): IGhostFormSource;
  public
    /// <summary>Makes the scratch folder with one form (.pas + .dfm) on disk.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A modified form adds two entries: its .dfm text and its owning .pas (disk bytes, synthetic).</summary>
    [Test] procedure ModifiedFormAddsDfmAndOwningPas;
    /// <summary>An unmodified open form adds nothing (control: the modified case above adds two).</summary>
    [Test] procedure UnmodifiedFormAddsNothing;
    /// <summary>A form whose text cannot be read adds nothing; the unsaved .pas already listed stays alone.</summary>
    [Test] procedure FailingDfmTextKeepsPasOnly;
    /// <summary>A form whose modified flag raises adds nothing and counts one failure.</summary>
    [Test] procedure FailingModifiedFlagAddsNothing;
    /// <summary>An unsaved .pas buffer beats the synthetic disk copy, in either order; still one entry per path.</summary>
    [Test] procedure BufferPasBeatsSyntheticPas;
    /// <summary>A form never saved (no .dfm on disk) adds nothing.</summary>
    [Test] procedure FormNotOnDiskAddsNothing;
    /// <summary>Stage writes one temp per entry and a manifest of 'real TAB temp' lines with the same bytes.</summary>
    [Test] procedure StageWritesTempsAndManifest;
    /// <summary>A binary form stream converts to text, also behind a resource header; garbage gives ''.</summary>
    [Test] procedure BinaryStreamConvertsToText;
    /// <summary>A form resource that is text already, as RAD Studio 13 gives a form kept as text, comes back as it is.</summary>
    [Test] procedure TextStreamIsTakenAsItIs;
    /// <summary>The switch is off unless DRAGLINT_GHOST_DFM=1.</summary>
    [Test] procedure SwitchIsOffByDefault;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Winapi.Windows,
  DLT.Temp;

const
  DFM_TEXT = 'object Form1: TForm1'#13#10'  Caption = ''Form1'''#13#10 +
    '  object Edit1: TEdit'#13#10'    Left = 8'#13#10'  end'#13#10'end'#13#10;
  DFM_EDITED = 'object Form1: TForm1'#13#10'  Caption = ''Form1'''#13#10'end'#13#10;
  PAS_DISK = 'unit Unit1;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  PAS_BUFFER = 'unit Unit1;'#13#10'interface'#13#10'implementation'#13#10'{ edited }'#13#10'end.'#13#10;
  HEADER_BYTES = 32;
  HEADER_FILL = $FF;

type
  TFakeForm = class(TInterfacedObject, IGhostFormSource)
  public
    FDfm, FPas, FText: string;
    FModified, FRaiseText, FRaiseFlag: Boolean;
    function DfmPath: string;
    function PasPath: string;
    function IsModified: Boolean;
    function DfmText: string;
    function PasBytes: TBytes;
  end;

function TFakeForm.DfmPath: string;
begin
  Result:= FDfm;
end;

function TFakeForm.PasPath: string;
begin
  Result:= FPas;
end;

function TFakeForm.IsModified: Boolean;
begin
  if FRaiseFlag then raise EAccessViolation.Create('designer gone');
  Result:= FModified;
end;

function TFakeForm.DfmText: string;
begin
  if FRaiseText then raise EStreamError.Create('form resource unreadable');
  Result:= FText;
end;

function TFakeForm.PasBytes: TBytes;
begin
  Result:= TFile.ReadAllBytes(FPas);
end;

function Ansi(const pText: string): TBytes;
begin
  Result:= TEncoding.ANSI.GetBytes(pText);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLV220d11GhostDfmTest.Setup;
begin
  FDir:= TDLTemp.NewTestDir('v220d11', 'ghostdfm');
  FDfm:= TPath.Combine(FDir, 'Unit1.dfm');
  FPas:= TPath.Combine(FDir, 'Unit1.pas');
  TFile.WriteAllText(FDfm, DFM_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(FPas, PAS_DISK, TEncoding.ASCII);
end;

procedure TDLV220d11GhostDfmTest.TearDown;
begin
  try TDirectory.Delete(FDir, True); except end; // dl:ok empty-except@2204, try-except-swallowed@2204 -- scratch cleanup; the run-end sweep catches a held folder
end;

function TDLV220d11GhostDfmTest.Form(pModified: Boolean): IGhostFormSource;
var
  F: TFakeForm;
begin
  F:= TFakeForm.Create;
  F.FDfm:= FDfm;
  F.FPas:= FPas;
  F.FText:= DFM_EDITED;
  F.FModified:= pModified;
  Result:= F;
end;

procedure TDLV220d11GhostDfmTest.ModifiedFormAddsDfmAndOwningPas;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    Assert.AreEqual(2, M.AddForm(Form(True)), 'entries added');
    Assert.AreEqual(2, M.Count, 'count');
    Assert.AreEqual(1, M.DfmCount, 'dfm count');
    Assert.AreEqual(FDfm, M[0].RealPath, 'first = dfm');
    Assert.IsTrue(SameBytes(Ansi(DFM_EDITED), M[0].Content), 'dfm bytes = designer text');
    Assert.IsFalse(M[0].Synthetic, 'dfm not synthetic');
    Assert.AreEqual(FPas, M[1].RealPath, 'second = owning pas');
    Assert.IsTrue(SameBytes(Ansi(PAS_DISK), M[1].Content), 'pas bytes = disk');
    Assert.IsTrue(M[1].Synthetic, 'pas synthetic');
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.UnmodifiedFormAddsNothing;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    Assert.AreEqual(0, M.AddForm(Form(False)), 'entries added');
    Assert.AreEqual(0, M.Count, 'count');
    Assert.AreEqual(0, M.FormFailures, 'no failure');
    Assert.AreEqual(0, M.AddForm(nil), 'nil form');
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.FailingDfmTextKeepsPasOnly;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    M.AddPas(FPas, Ansi(PAS_BUFFER));
    var F: IGhostFormSource:= Form(True);
    (F as TFakeForm).FRaiseText:= True;
    Assert.AreEqual(0, M.AddForm(F), 'raising text adds nothing');
    var G: IGhostFormSource:= Form(True);
    (G as TFakeForm).FText:= '';
    Assert.AreEqual(0, M.AddForm(G), 'empty text adds nothing');
    Assert.AreEqual(1, M.Count, 'pas only');
    Assert.AreEqual(FPas, M[0].RealPath, 'the pas');
    Assert.IsTrue(SameBytes(Ansi(PAS_BUFFER), M[0].Content), 'buffer bytes kept');
    Assert.AreEqual(2, M.FormFailures, 'two failures');
    Assert.AreEqual(0, M.DfmCount, 'no dfm');
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.FailingModifiedFlagAddsNothing;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    var F: IGhostFormSource:= Form(True);
    (F as TFakeForm).FRaiseFlag:= True;
    Assert.AreEqual(0, M.AddForm(F), 'entries added');
    Assert.AreEqual(0, M.Count, 'count');
    Assert.AreEqual(1, M.FormFailures, 'one failure');
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.BufferPasBeatsSyntheticPas;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    { form first (synthetic disk copy), then the real buffer }
    M.AddForm(Form(True));
    M.AddPas(FPas, Ansi(PAS_BUFFER));
    Assert.AreEqual(2, M.Count, 'form then buffer: count');
    Assert.IsTrue(SameBytes(Ansi(PAS_BUFFER), M[1].Content), 'form then buffer: buffer wins');
    Assert.IsFalse(M[1].Synthetic, 'form then buffer: not synthetic');
  finally
    M.Free;
  end;
  M:= TGhostOverlayManifest.Create;
  try
    { buffer first, then the form: the form adds its .dfm only }
    M.AddPas(FPas, Ansi(PAS_BUFFER));
    Assert.AreEqual(1, M.AddForm(Form(True)), 'buffer then form: dfm only');
    Assert.AreEqual(2, M.Count, 'buffer then form: count');
    Assert.IsTrue(SameBytes(Ansi(PAS_BUFFER), M[0].Content), 'buffer then form: buffer kept');
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.FormNotOnDiskAddsNothing;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    var F: IGhostFormSource:= Form(True);
    (F as TFakeForm).FDfm:= TPath.Combine(FDir, 'Unit2.dfm');
    Assert.AreEqual(0, M.AddForm(F), 'entries added');
    Assert.AreEqual(0, M.Count, 'count');
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.StageWritesTempsAndManifest;
var
  Manifest: string;
  Temps: TArray<string>;
begin
  var M:= TGhostOverlayManifest.Create;
  try
    M.AddForm(Form(True));
    var StageDir: string:= TPath.Combine(FDir, 'stage');
    TDirectory.CreateDirectory(StageDir);
    Assert.AreEqual(2, M.Stage(StageDir, '7', Manifest, Temps), 'staged');
    Assert.AreEqual(3, Integer(Length(Temps)), 'two temps + manifest');
    Assert.AreEqual(TPath.Combine(StageDir, 'draglint-ov-manifest-7.txt'), Manifest, 'manifest path');
    var Lines: TArray<string>:= TFile.ReadAllLines(Manifest);
    Assert.AreEqual(2, Integer(Length(Lines)), 'manifest lines');
    for var i:= 0 to 1 do
    begin
      var Parts: TArray<string>:= Lines[i].Split([#9]);
      Assert.AreEqual(2, Integer(Length(Parts)), 'tab-separated');
      Assert.AreEqual(M[i].RealPath, Parts[0], 'real path');
      Assert.AreEqual(ExtractFileExt(M[i].RealPath), ExtractFileExt(Parts[1]), 'temp keeps the extension');
      Assert.IsTrue(SameBytes(M[i].Content, TFile.ReadAllBytes(Parts[1])), 'temp bytes');
    end;
    var Empty:= TGhostOverlayManifest.Create;
    try
      Assert.AreEqual(0, Empty.Stage(StageDir, '8', Manifest, Temps), 'empty: nothing staged');
      Assert.AreEqual('', Manifest, 'empty: no manifest');
      Assert.AreEqual(0, Integer(Length(Temps)), 'empty: no temps');
    finally
      Empty.Free;
    end;
  finally
    M.Free;
  end;
end;

procedure TDLV220d11GhostDfmTest.BinaryStreamConvertsToText;
var
  Txt, Bin: TMemoryStream;
  B, WithHeader: TBytes;
begin
  Txt:= TMemoryStream.Create;
  Bin:= TMemoryStream.Create;
  try
    var Src: TBytes:= Ansi(DFM_TEXT);
    Txt.WriteBuffer(Src[0], Length(Src));
    Txt.Position:= 0;
    ObjectTextToBinary(Txt, Bin);
    SetLength(B, Bin.Size);
    Bin.Position:= 0;
    Bin.ReadBuffer(B[0], Bin.Size);
  finally
    Bin.Free;
    Txt.Free;
  end;
  var Text: string:= BinaryDfmToText(B);
  Assert.IsTrue(Text.Contains('object Form1: TForm1'), 'root object: ' + Text);
  Assert.IsTrue(Text.Contains('object Edit1: TEdit'), 'child object');
  SetLength(WithHeader, HEADER_BYTES + Length(B));
  FillChar(WithHeader[0], HEADER_BYTES, HEADER_FILL);
  Move(B[0], WithHeader[HEADER_BYTES], Length(B));
  Assert.AreEqual(Text, BinaryDfmToText(WithHeader), 'resource header skipped');
  Assert.AreEqual('', BinaryDfmToText(Ansi('not a form at all')), 'no signature');
  Assert.AreEqual('', BinaryDfmToText(Ansi('TPF0garbage')), 'broken stream');
  Assert.AreEqual('', BinaryDfmToText(nil), 'empty');
end;

procedure TDLV220d11GhostDfmTest.TextStreamIsTakenAsItIs;
const
  INHERITED_TEXT = 'inherited Form2: TForm2'#13#10'end'#13#10;
begin
  Assert.AreEqual(DFM_TEXT, BinaryDfmToText(Ansi(DFM_TEXT)), 'object');
  Assert.AreEqual(INHERITED_TEXT, BinaryDfmToText(Ansi(INHERITED_TEXT)), 'inherited');
  Assert.AreEqual('', BinaryDfmToText(Ansi('objection: no form')), 'control: another word at the start');
end;

procedure TDLV220d11GhostDfmTest.SwitchIsOffByDefault;
begin
  var Old: string:= GetEnvironmentVariable('DRAGLINT_GHOST_DFM');
  try
    SetEnvironmentVariable('DRAGLINT_GHOST_DFM', nil);
    Assert.IsFalse(GhostDfmEnabled, 'unset');
    SetEnvironmentVariable('DRAGLINT_GHOST_DFM', '0');
    Assert.IsFalse(GhostDfmEnabled, '0');
    SetEnvironmentVariable('DRAGLINT_GHOST_DFM', '1');
    Assert.IsTrue(GhostDfmEnabled, '1');
  finally
    if Old = '' then SetEnvironmentVariable('DRAGLINT_GHOST_DFM', nil)
    else SetEnvironmentVariable('DRAGLINT_GHOST_DFM', PChar(Old));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d11GhostDfmTest);

end.

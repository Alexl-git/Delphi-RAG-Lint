unit DragLint.Plugin.GhostDfm;

/// <summary>GHOST-1 core: builds the ghost-check overlay manifest from unsaved unit buffers and
/// MODIFIED form designers. No ToolsAPI in this unit -- the IDE side hands each open form in as an
/// IGhostFormSource (DragLint.Plugin.GhostDfmOta), so the whole decision logic runs on a plain host.</summary>
/// <remarks>Rules (docs\wiki\ghost-check.md, "Unsaved form changes"): a form adds overlays only when
/// the designer says it is modified; a modified form adds its .dfm AND its owning .pas (the engine only
/// recompiles .pas entries); any failure while reading a form adds nothing for that form, so the
/// result degrades to the proven .pas-only overlay. Off unless DRAGLINT_GHOST_DFM=1 (GhostDfmEnabled).
/// Not thread-safe; the plugin calls it on the IDE main thread.</remarks>

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>One open form as the IDE sees it. Every method may raise; the manifest catches.</summary>
  IGhostFormSource = interface
    ['{6E0B6C2D-6A55-4D8E-9C3B-2F7D4A1E9B10}']
    /// <summary>Full path of the form file (.dfm) on disk.</summary>
    /// <returns>The path; '' when the module has no form file.</returns>
    function DfmPath: string;
    /// <summary>Full path of the unit (.pas) that owns the form.</summary>
    /// <returns>The path; '' when unknown.</returns>
    function PasPath: string;
    /// <summary>The designer's own modified flag (IOTAEditor.Modified on the form editor).</summary>
    /// <returns>True when the form has unsaved designer changes.</returns>
    function IsModified: Boolean;
    /// <summary>The in-memory form as TEXT .dfm.</summary>
    /// <returns>The text; '' when it could not be streamed.</returns>
    function DfmText: string;
    /// <summary>The owning unit's bytes to overlay when no unsaved buffer of it is in the manifest.</summary>
    /// <returns>The bytes (normally the file on disk).</returns>
    function PasBytes: TBytes;
  end;

  /// <summary>One manifest line: the real file and the bytes the compile must see instead.</summary>
  TGhostOverlayEntry = record
    /// <summary>Full path of the real file the overlay stands for.</summary>
    RealPath: string;
    /// <summary>The bytes staged for it.</summary>
    Content: TBytes;
    /// <summary>True for an owning .pas added only because its form changed.</summary>
    Synthetic: Boolean;
  end;

  /// <summary>Collects overlay entries (one per real path, case-insensitive) and stages them to temp
  /// files plus a ghost-check manifest ('realpath'TAB'temppath' per line, ASCII).</summary>
  /// <remarks>The caller owns the instance and deletes the staged files afterwards.</remarks>
  TGhostOverlayManifest = class
  strict private
    FEntries: TList<TGhostOverlayEntry>;
    FDfmCount: Integer;
    FFormFailures: Integer;
    function IndexOf(const pRealPath: string): Integer;
    function GetEntries(pIndex: Integer): TGhostOverlayEntry;
  public
    /// <summary>Constructor: creates an empty manifest.</summary>
    constructor Create;
    /// <summary>Frees the entries.</summary>
    destructor Destroy; override;
    /// <summary>Adds an unsaved unit buffer. An entry for the same path is replaced (a real buffer
    /// beats a synthetic one).</summary>
    /// <param name="pRealPath">Full path of the unit on disk.</param>
    /// <param name="pContent">The buffer bytes (ANSI).</param>
    procedure AddPas(const pRealPath: string; const pContent: TBytes);
    /// <summary>Adds the overlays of one open form: nothing when unmodified; the .dfm text plus the owning
    /// .pas when modified (the .pas only when the manifest has no entry for it yet).</summary>
    /// <param name="pForm">The form; nil adds nothing.</param>
    /// <returns>Number of entries added (0, 1 or 2).</returns>
    /// <remarks>Never raises: an exception from pForm, an empty text or a file missing on disk adds
    /// nothing for this form; an exception or empty text also counts in FormFailures.</remarks>
    function AddForm(const pForm: IGhostFormSource): Integer;
    /// <summary>Writes every entry to a temp file and the manifest beside them.</summary>
    /// <param name="pTempDir">Existing folder for the temp files.</param>
    /// <param name="pStamp">Unique part of the temp names (e.g. a tick count).</param>
    /// <param name="pManifestPath">The manifest written; '' when no entry could be staged.</param>
    /// <param name="pTempFiles">Every file written (temps and manifest), for the caller to delete.</param>
    /// <returns>Number of entries staged.</returns>
    function Stage(const pTempDir, pStamp: string; out pManifestPath: string;
      out pTempFiles: TArray<string>): Integer;
    /// <summary>Number of entries.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>Entry by index.</summary>
    property Entries[pIndex: Integer]: TGhostOverlayEntry read GetEntries; default;
    /// <summary>Number of .dfm entries added.</summary>
    property DfmCount: Integer read FDfmCount;
    /// <summary>Number of modified forms that could not be read (degraded to .pas-only).</summary>
    property FormFailures: Integer read FFormFailures;
  end;

/// <summary>Converts a form stream, as IOTAFormEditor.GetFormResource writes it, to text .dfm.</summary>
/// <param name="pBin">The bytes: a binary form (a resource header before the 'TPF0' signature is skipped), or a form that is
/// text already, which RAD Studio 13 gives for a form kept as text.</param>
/// <returns>The text form; '' when the bytes are neither or the stream does not convert.</returns>
function BinaryDfmToText(const pBin: TBytes): string;

/// <summary>True when the unsaved-form overlay is switched on (environment DRAGLINT_GHOST_DFM=1).</summary>
/// <returns>The switch.</returns>
/// <remarks>Off by default: designer edits that break a compile (a deleted or renamed component) also
/// change the owning .pas buffer, which the .pas overlay already carries; see the wiki page.</remarks>
function GhostDfmEnabled: Boolean;

const
  /// <summary>The file in the _D-RAG folder with what ghost-recover said last about files it left alone.</summary>
  GHOST_RECOVER_NOTE = 'ghost-recover.txt';

/// <summary>What the user must see of a ghost-recover run: the lines about files it kept or could not restore.</summary>
/// <param name="pOutput">The output of the verb.</param>
/// <param name="pFolder">The _D-RAG folder of the project.</param>
/// <param name="pAlways">True = the user asked: the lines also when they were shown before. False = the start of the IDE: each state once.</param>
/// <returns>The lines; nil = nothing to show.</returns>
/// <remarks>Keeps the lines in GHOST_RECOVER_NOTE of the folder, so that they can be read again, and deletes that file when there
/// are none any more. When it cannot be written a last line says why, and the lines come again at the next start.</remarks>
function GhostRecoverLines(const pOutput, pFolder: string; pAlways: Boolean): TArray<string>;

implementation

uses
  DRagLint.Core.Encoding,
  System.Classes,
  System.IOUtils;

const
  DFM_SIGNATURE: array[0..3] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'));
  SIGNATURE_SCAN_LIMIT = 4096;

function GhostRecoverLines(const pOutput, pFolder: string; pAlways: Boolean): TArray<string>;
const
  SHOWN: array[0..2] of string = ('ghost-recover: KEPT ', 'FAILED to recover ', 'ghost-recover: WARNING: ');
begin
  Result:= nil;
  for var Line: string in pOutput.Replace(#13, '').Split([#10]) do
    for var Start: string in SHOWN do
      if Line.StartsWith(Start) then
        Result:= Result + [Line];
  var NoteFile: string:= TPath.Combine(pFolder, GHOST_RECOVER_NOTE);
  try
    if Result = nil then
    begin
      if TFile.Exists(NoteFile) then
        TFile.Delete(NoteFile);
      Exit;
    end;
    var Text: string:= string.Join(sLineBreak, Result) + sLineBreak;
    if TFile.Exists(NoteFile) and (TSourceFile.ReadAllText(NoteFile, TEncoding.UTF8) = Text) then
    begin
      if not pAlways then
        Result:= nil;
      Exit;
    end;
    TFile.WriteAllText(NoteFile, Text, TEncoding.UTF8);
  except
    on E: EInOutError do
      Result:= Result + [NoteFile + ': ' + E.Message]; // shown again next time
    on E: EStreamError do
      Result:= Result + [NoteFile + ': ' + E.Message];
  end;
end;

constructor TGhostOverlayManifest.Create;
begin
  inherited Create;
  FEntries:= TList<TGhostOverlayEntry>.Create;
end;

destructor TGhostOverlayManifest.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

function TGhostOverlayManifest.IndexOf(const pRealPath: string): Integer;
begin
  for var i:= 0 to FEntries.Count - 1 do
    if SameText(FEntries[i].RealPath, pRealPath) then Exit(i);
  Result:= -1;
end;

function TGhostOverlayManifest.GetEntries(pIndex: Integer): TGhostOverlayEntry;
begin
  Result:= FEntries[pIndex];
end;

function TGhostOverlayManifest.Count: Integer;
begin
  Result:= FEntries.Count;
end;

procedure TGhostOverlayManifest.AddPas(const pRealPath: string; const pContent: TBytes);
var
  E: TGhostOverlayEntry;
begin
  E.RealPath:= pRealPath;
  E.Content:= pContent;
  E.Synthetic:= False;
  var Idx: Integer:= IndexOf(pRealPath);
  if Idx >= 0 then FEntries[Idx]:= E else FEntries.Add(E);
end;

function TGhostOverlayManifest.AddForm(const pForm: IGhostFormSource): Integer;
var
  Dfm, Pas: TGhostOverlayEntry;
  Form: IGhostFormSource;
  NeedPas: Boolean;
begin
  Result:= 0;
  { a reference of its own: a source created in the call itself is freed only when somebody held it }
  Form:= pForm;
  if Form = nil then Exit;
  try
    if not Form.IsModified then Exit;
    Dfm.RealPath:= Form.DfmPath;
    Pas.RealPath:= Form.PasPath;
    { a form never saved has no file to stand in for (FileExists('') is False) }
    if not (FileExists(Dfm.RealPath) and FileExists(Pas.RealPath)) then Exit;
    var Text: string:= Form.DfmText;
    if Text = '' then
    begin
      Inc(FFormFailures);
      Exit;
    end;
    Dfm.Content:= TSourcePage.Machine.GetBytes(Text);
    Dfm.Synthetic:= False;
    NeedPas:= IndexOf(Pas.RealPath) < 0;
    if NeedPas then
    begin
      Pas.Content:= Form.PasBytes;
      Pas.Synthetic:= True;
    end;
  except  // dl:ok try-except-swallowed@f990 -- GHOST-1 rule: a form that cannot be read adds nothing and is counted in FormFailures; the .pas-only overlay stands
    on Exception do
    begin
      Inc(FFormFailures);
      Exit;
    end;
  end;
  var Idx: Integer:= IndexOf(Dfm.RealPath);
  if Idx >= 0 then FEntries[Idx]:= Dfm else FEntries.Add(Dfm);
  Inc(FDfmCount);
  Result:= 1;
  if NeedPas then
  begin
    FEntries.Add(Pas);
    Inc(Result);
  end;
end;

function TGhostOverlayManifest.Stage(const pTempDir, pStamp: string; out pManifestPath: string;
  out pTempFiles: TArray<string>): Integer;
var
  Temps: TList<string>;
  Text: TStringBuilder;
begin
  Result:= 0;
  pManifestPath:= '';
  Temps:= TList<string>.Create;
  Text:= TStringBuilder.Create;
  try
    for var i:= 0 to FEntries.Count - 1 do
    begin
      var Tmp: string:= TPath.Combine(pTempDir, Format('draglint-ov-%s-%d%s',
        [pStamp, i, ExtractFileExt(FEntries[i].RealPath)]));
      try
        TFile.WriteAllBytes(Tmp, FEntries[i].Content);
      except  // dl:ok try-except-swallowed@59fd -- an entry that cannot be staged is left out, as the .pas path always did; the count returned says so
        on Exception do Continue;
      end;
      Temps.Add(Tmp);
      Text.Append(FEntries[i].RealPath).Append(#9).Append(Tmp).Append(sLineBreak);
      Inc(Result);
    end;
    if Result > 0 then
    begin
      pManifestPath:= TPath.Combine(pTempDir, Format('draglint-ov-manifest-%s.txt', [pStamp]));
      try
        TFile.WriteAllText(pManifestPath, Text.ToString, TEncoding.ASCII);
        Temps.Add(pManifestPath);
      except
        on Exception do pManifestPath:= '';
      end;
    end;
    pTempFiles:= Temps.ToArray;
  finally
    Text.Free;
    Temps.Free;
  end;
end;

function FindSignature(const pBin: TBytes): Integer;
begin
  var Last: Integer:= Length(pBin) - Length(DFM_SIGNATURE);
  if Last > SIGNATURE_SCAN_LIMIT then Last:= SIGNATURE_SCAN_LIMIT;
  for var i:= 0 to Last do
    if CompareMem(@pBin[i], @DFM_SIGNATURE[0], Length(DFM_SIGNATURE)) then Exit(i);
  Result:= -1;
end;

function IsFormText(const pBin: TBytes): Boolean;
const
  ROOT_WORDS: array[0..2] of string = ('object ', 'inherited ', 'inline ');
begin
  for var Word in ROOT_WORDS do
    if (Length(pBin) >= Length(Word)) and SameText(TSourcePage.ByteText(pBin, 0, Length(Word)), Word) then Exit(True);
  Result:= False;
end;

function BinaryDfmToText(const pBin: TBytes): string;
var
  Bin, Txt: TMemoryStream;
  B: TBytes;
begin
  if IsFormText(pBin) then Exit(TSourcePage.ByteText(pBin));
  Result:= '';
  var Start: Integer:= FindSignature(pBin);
  if Start < 0 then Exit;
  Bin:= TMemoryStream.Create;
  Txt:= TMemoryStream.Create;
  try
    try
      Bin.WriteBuffer(pBin[Start], Length(pBin) - Start);
      Bin.Position:= 0;
      ObjectBinaryToText(Bin, Txt);
      SetLength(B, Txt.Size);
      if Txt.Size > 0 then
      begin
        Txt.Position:= 0;
        Txt.ReadBuffer(B[0], Txt.Size);
      end;
      Result:= TSourcePage.ByteText(B);
    except
      on Exception do Result:= '';  { a stream that does not convert degrades to .pas-only }
    end;
  finally
    Txt.Free;
    Bin.Free;
  end;
end;

function GhostDfmEnabled: Boolean;
begin
  Result:= GetEnvironmentVariable('DRAGLINT_GHOST_DFM') = '1';
end;

end.

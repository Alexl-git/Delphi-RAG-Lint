unit DRagLint.Core.JsonFile;

{ Writing a JSON file that a HUMAN maintains.

  WHY THIS UNIT EXISTS AT ALL
  ---------------------------
  drag-lint.json is hand-edited, lives in a git repository, and is read by other
  tools. Three properties therefore matter beyond "the keys are correct":

    * PRETTY-PRINTED. Minifying it destroys its readability and every future
      diff of it. Nothing gains from the smaller bytes.
    * NO BYTE-ORDER MARK. jq and strict JSON parsers choke on one;
      TFile.ReadAllText silently SKIPS it, so a tool that writes a BOM can never
      see its own damage.
    * ATOMIC. A plain write truncates the target before writing a byte, so an
      interruption leaves the file empty -- losing every section, not just the
      one being saved.

  Getting any of the three wrong fails silently. That is what happened: the
  correct implementation lived inside TManifestIO.Save, three copies in the IDE
  plugin's options pages did TFile.WriteAllText(Path, Root.ToJSON,
  TEncoding.UTF8) instead, and one of them carried a comment claiming it matched
  Save "byte-for-byte" -- the reverse of the truth. Pressing OK in Tools >
  Options collapsed a 313-line manifest to a single 5 KB line with a BOM on
  2026-08-27. No data was lost, which is exactly why nobody noticed.

  WHY src\core AND NOT src\index
  ------------------------------
  Two reasons, both learned the hard way in one battery run:

    * src\index is inside the extraction surface that
      DLT.T4fs1.ExtractorVersionGuard hashes, so a helper living there makes
      every future edit to it argue about DRAGLINT_EXTRACTOR_VERSION -- for code
      that cannot affect a parse.
    * the IDE plugin's design-time package compiles against src\delphi-plugin,
      src\lint and src\core only (DLTester DLT.V260ps2610a.LegacyCompiled, fixture T64).
      A plugin unit that reached into src\index simply did not build.

  So the shared helper belongs where both halves already look. }

interface

uses
  System.JSON,
  System.SysUtils;

/// <summary>Writes ARoot over APath: pretty-printed, UTF-8 with NO byte-order
/// mark, swapped into place with one atomic filesystem operation.</summary>
/// <param name="APath">The file to replace. It need not already exist.</param>
/// <param name="ARoot">The document to write. The CALLER keeps ownership and
/// must free it; nil is a no-op.</param>
/// <exception cref="EOSError">Raised when the atomic swap fails -- loudly, so a
/// caller cannot mistake a failed save for a successful one. The original file
/// is left completely untouched in that case.</exception>
/// <remarks>
/// Safe for parallel savers of one path (see WriteFileAtomic): the last one wins.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [dclDragLintWizard,drag-lint]DRagLint.Core.ContextDefaults.MergeLibraryDefault (DRagLint.Core.ContextDefaults.pas), [drag-lint]DRagLint.Core.ContextDefaults.MigrateLegacyLibraryDefaults (DRagLint.Core.ContextDefaults.pas), [drag-lint]DRagLint.FieldRepo.BackupManifest.WriteManifest (DRagLint.FieldRepo.BackupManifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Save (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.SaveEdits (DRagLint.Index.Manifest.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeleteNamingPreset (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.WriteNamingPreset (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.WriteMaxReturnCases (DragLint.Plugin.OptionsFrames.pas),
/// [drag-lint]DRagLint.Project.ContextFile.SaveProjectContext (DRagLint.Project.ContextFile.pas)</para>
/// <para>Calls: MoveFileEx, PChar, System.JSON.TJSONAncestor.Format/1, System.SysUtils.RaiseLastOSError/0, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.JSON.TJSONAncestor.Format"/>
/// <seealso cref="System.SysUtils.RaiseLastOSError"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteJsonFileAtomic(const APath: string; ARoot: TJSONObject);

/// <summary>A pretty-printed JSON document that every JSON parser reads (2.6 KNOWN26).</summary>
/// <param name="AValue">The object or array; the caller keeps ownership.</param>
/// <param name="AIndent">Spaces per level.</param>
/// <returns>TJSONAncestor.Format's text, except that a control character inside a string is written as a \uXXXX escape.</returns>
/// <remarks>Use it instead of Format for every document that leaves the program. RFC 8259 forbids a raw character below
/// U+0020 in a string; the RTL's Format and ToString escape only backspace, tab, line feed, form feed and carriage
/// return and write the others raw, so one literal such as #31 in the indexed source made the whole answer unreadable
/// for a strict parser. ToJSON is safe, but it is one line.</remarks>
function JsonDocText(const AValue: TJSONAncestor; AIndent: Integer = 2): string;  // dl:ok default-parameter@c527 -- REVIEWED 2026-12-24 SELFLZ26: two spaces is what every writer uses; the parameter exists for the rare other indent, an overload would be the same call

/// <summary>Replaces APath with ABytes so that two savers at the same moment cannot take each other's file.</summary>
/// <param name="APath">The file to replace. It need not already exist; its folder must.</param>
/// <param name="ABytes">The whole new content.</param>
/// <exception cref="EOSError">The swap failed (read-only target, or another program held it for more than 5 s); APath is
/// untouched and no temporary file stays.</exception>
/// <remarks>The content goes into a temporary file of its own beside APath (name with process id and a counter), then one
/// MoveFileEx replaces APath, so APath is never missing and never partly written. Of parallel savers the last one wins.
/// Thread-safe.</remarks>
procedure WriteFileAtomic(const APath: string; const ABytes: TBytes);

implementation

uses
  System.IOUtils
  , Winapi.Windows   { MoveFileEx / MOVEFILE_REPLACE_EXISTING -- the atomic swap }
  ;

function JsonDocText(const AValue: TJSONAncestor; AIndent: Integer): string;
const
  HEX_DIGITS = 4;
begin
  Result:= AValue.Format(AIndent);
  { The document's own line breaks are the only control characters Format writes outside a string. }
  var Raw: Integer:= 0;
  for var C: Char in Result do
    if (C < #32) and (C <> #13) and (C <> #10) then Inc(Raw);
  if Raw = 0 then Exit;
  var Text: TStringBuilder:= TStringBuilder.Create(Length(Result) + Raw * HEX_DIGITS);
  try
    for var C: Char in Result do
      if (C < #32) and (C <> #13) and (C <> #10) then Text.Append('\u').Append(IntToHex(Ord(C), HEX_DIGITS).ToLower)
      else Text.Append(C);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

var
  GTempCounter: Integer;

{ not in Winapi.Windows; the class is an enumeration of four bytes }
function SetFileInformationByHandle(pFile: THandle; pClass: Integer; pInfo: Pointer; pSize: DWORD): BOOL; stdcall; external kernel32;

/// Renames pFrom over pTo in one step: a reader finds the old file or the new one at every moment. MoveFileEx takes the old name
/// away first and gives the new file that name after it: on a busy machine the file was missing for a moment (2 of 25 runs of the
/// save race test). False with the last error set when it did not work; where the file system has no such rename, MoveFileEx does it.
function SwapIn(const pFrom, pTo: string): Boolean;
type
  { FILE_RENAME_INFO of the Windows SDK, with the flags of FileRenameInfoEx }
  TRenameInfo = record
    Flags     : DWORD  ;
    Root      : THandle;
    NameLength: DWORD  ;
    Name      : array[0..0] of Char;
  end;
  PRenameInfo = ^TRenameInfo;
const
  RENAME_INFO_EX    = 22; { FileRenameInfoEx of FILE_INFO_BY_HANDLE_CLASS }
  REPLACE_IF_EXISTS = 1;
  POSIX_SEMANTICS   = 2;
begin
  var Err: DWORD:= ERROR_NOT_SUPPORTED;
  var Source: THandle:= CreateFile(PChar(pFrom), GENERIC_WRITE or _DELETE, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  if Source <> INVALID_HANDLE_VALUE then
  try
    FlushFileBuffers(Source);
    var Target: string:= ExpandFileName(pTo);
    var Buffer: TBytes;
    SetLength(Buffer, SizeOf(TRenameInfo) + Length(Target) * SizeOf(Char)); { zeroed: the name ends with #0 }
    var Info: PRenameInfo:= PRenameInfo(Buffer);
    Info.Flags:= REPLACE_IF_EXISTS or POSIX_SEMANTICS;
    Info.NameLength:= Length(Target) * SizeOf(Char);
    Move(PChar(Target)^, Info.Name, Info.NameLength);
    if SetFileInformationByHandle(Source, RENAME_INFO_EX, Info, Length(Buffer)) then Exit(True);
    Err:= GetLastError;
  finally
    CloseHandle(Source);
  end;
  if (Err = ERROR_ACCESS_DENIED) or (Err = ERROR_SHARING_VIOLATION) then
  begin
    SetLastError(Err);
    Exit(False);
  end;
  Result:= MoveFileEx(PChar(pFrom), PChar(pTo), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH);
end;

procedure WriteFileAtomic(const APath: string; const ABytes: TBytes);
const
  WAIT_MS  = 5000; { another saver's rename or a reader holds the target for milliseconds }
  RETRY_MS = 2;
begin
  var Tmp: string:= Format('%s.%x.%x.tmp', [APath, GetCurrentProcessId, AtomicIncrement(GTempCounter)]);
  try
    TFile.WriteAllBytes(Tmp, ABytes);
    var Start: UInt64:= GetTickCount64;
    while not SwapIn(Tmp, APath) do
    begin
      var Err: Cardinal:= GetLastError;
      var Attr: Cardinal:= GetFileAttributes(PChar(APath));
      var ReadOnly: Boolean:= (Attr <> INVALID_FILE_ATTRIBUTES) and ((Attr and FILE_ATTRIBUTE_READONLY) <> 0);
      if ReadOnly or ((Err <> ERROR_ACCESS_DENIED) and (Err <> ERROR_SHARING_VIOLATION)) or (GetTickCount64 - Start > WAIT_MS) then
        RaiseLastOSError(Integer(Err));
      Sleep(RETRY_MS);
    end;
  except
    System.SysUtils.DeleteFile(Tmp);
    raise;
  end; // try
end;

procedure WriteJsonFileAtomic(const APath: string; ARoot: TJSONObject);
var
  JsonText: string;
begin
  if ARoot = nil then Exit;

  { Format(2), NOT ToJSON -- see this unit's header for why the shape of the
    file is part of the contract rather than decoration. }
  JsonText:= JsonDocText(ARoot);

  { Atomic write. migrate-dbs calls this once per section moved -- up to 27
    times in one unattended run -- against the user's real, hand-maintained
    manifest. A plain TFile.WriteAllText TRUNCATES APath before writing a byte
    of the new content, so an interruption mid-write (a crash, a kill, a power
    loss) would leave drag-lint.json truncated or empty, losing every section's
    mapping and not just the one being saved right now. Write the full new
    content to a sibling temp file first (nothing yet depends on it), then swap
    it into place with ONE atomic filesystem operation: a MoveFileEx rename with
    MOVEFILE_REPLACE_EXISTING, which either fully succeeds or leaves the
    ORIGINAL file completely untouched -- there is no observable half-written
    state either way, whether or not APath already exists (the same call handles
    the very first save too).

    NOT TFile.Replace: its Delphi wrapper unconditionally runs its
    backup-filename parameter through TPath.GetFullPath, which raises
    EInOutArgumentException on an empty string -- there is no way to ask it for
    "no backup" even though the underlying Win32 ReplaceFile supports that
    directly (a NULL backup pointer), so the wrapper cannot be used without
    leaving a stray .bak file behind on every single save. MoveFileEx needs no
    backup at all. }

  { GetBytes, not WriteAllText(..., TEncoding.UTF8). TEncoding.UTF8 carries a
    PREAMBLE and WriteAllText emits it, so a hand-maintained drag-lint.json --
    which a real user edits, and which other, non-Delphi tooling (jq, a strict
    JSON parser) reads -- would open with EF BB BF at byte 0. TFile.ReadAllText
    silently skips a BOM on the way back in, which is exactly why this went
    unnoticed from inside drag-lint itself. GetBytes returns the same UTF-8
    WITHOUT the preamble: a manifest that needs a non-ASCII character (an
    accented path) still round-trips as UTF-8, while the ordinary all-ASCII
    manifest stays byte-for-byte plain ASCII, matching the file the user
    started with. }
  WriteFileAtomic(APath, TEncoding.UTF8.GetBytes(JsonText));
end;

end.

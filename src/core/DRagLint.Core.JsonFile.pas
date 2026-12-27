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

type
  /// <summary>Another program changes the file and was not ready in time. Nothing was written; the message names the file.</summary>
  EFileBusy = class(Exception);

  /// <summary>The file holds no JSON object, so it is not written over. The message names the file.</summary>
  EFileNotJson = class(Exception);

  /// <summary>Reads the text of a file.</summary>
  TFileReader = reference to function(const APath: string): string;

/// <summary>Takes the lock of one file for a read, a change and a write that belong together.</summary>
/// <param name="APath">The file; it need not exist. One file has one lock under all its spellings: a SUBST or mapped drive, a UNC
/// path, a junction and 8.3 names lead to the same folder. A folder that cannot be opened counts by its path.</param>
/// <returns>The held lock. It is given back when the last reference goes, in the thread that took it.</returns>
/// <exception cref="EFileBusy">Another program held the lock for 30 s, or for 2 s in the main thread of a program with windows.</exception>
/// <remarks>Named mutexes, for all sessions of the machine; the same thread may take them again (WriteFileAtomic does). A 2.9 program that
/// uses the same spelling of the path is held off too. Read the file
/// AFTER taking it: what was read before may be old. Show no dialog while it is held. A holder that dies gives it back.</remarks>
function LockForUpdate(const APath: string): IInterface;

/// <summary>Is the file there? A file that is just being replaced counts as there.</summary>
/// <param name="APath">The file; '' = False.</param>
/// <returns>False when no program is replacing it and it is not there; a file this process has seen before gets one second to come back.</returns>
/// <remarks>Windows shows a replaced file as missing for a moment (86 ms measured). Use it in place of FileExists wherever "missing" means
/// "take the defaults". Thread-safe.</remarks>
function SettledFileExists(const APath: string): Boolean;

/// <summary>Reads a file that other programs replace.</summary>
/// <param name="APath">The file; '' = False.</param>
/// <param name="ARead">Reads it, normally TSourceFile.ReadSettings; its exceptions go through.</param>
/// <param name="AText">The text; '' when the file is not there.</param>
/// <returns>False when the file is not there (see SettledFileExists).</returns>
/// <remarks>Reads under the lock of the file; when that is not free in time it reads without it.</remarks>
function ReadSettled(const APath: string; const ARead: TFileReader; out AText: string): Boolean;

/// <summary>Parses the text of a file that is about to be changed.</summary>
/// <param name="APath">The file, for the message.</param>
/// <param name="AText">Its text.</param>
/// <returns>The object; the caller frees it.</returns>
/// <exception cref="EFileNotJson">The text is no JSON object: the file must not be written over.</exception>
function ParseForUpdate(const APath, AText: string): TJSONObject;  // dl:ok unused-public-symbol@62f0 -- REVIEWED 2026-12-26 W5-7: called by the config writer and the options pages of the IDE plugin, which is another project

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
/// <exception cref="EFileBusy">The lock of the file was not free in time; APath is untouched.</exception>
/// <remarks>The content goes into a temporary file of its own beside APath (name with process id and a counter), then one
/// MoveFileEx replaces APath, so APath is never partly written. Windows can show it as missing for a moment: readers ask
/// SettledFileExists. Of parallel savers the last one wins; a saver that changes a part of the file holds LockForUpdate from
/// its read to its write. Thread-safe.</remarks>
procedure WriteFileAtomic(const APath: string; const ABytes: TBytes);

implementation

uses
  System.IOUtils
  , System.Generics.Collections
  , System.Hash
  , System.SyncObjs
  , Winapi.Windows   { MoveFileEx / MOVEFILE_REPLACE_EXISTING -- the atomic swap }
  ;

const
  CONSOLE_WAIT_MS = 30000;
  WINDOW_WAIT_MS  = 2000; { the main thread of the IDE paints nothing meanwhile }
  AWAY_MS         = 1000;
  LOOK_MS         = 10;
  MS_PER_SECOND   = 1000;
  { Signed-in users may wait for a lock and give it back, no more: an engine started as administrator and the IDE share a file }
  LOCK_RIGHTS     = SYNCHRONIZE or MUTEX_MODIFY_STATE;
  LOCK_ACCESS     = 'D:(A;;0x100001;;;AU)';
  SDDL_REVISION   = 1;

{ Not in Winapi.Windows; its CreateMutexEx imports a name that kernel32 does not export, and the program does not start }
function ConvertStringSecurityDescriptorToSecurityDescriptorW(StringSecurityDescriptor: LPCWSTR; StringSDRevision: DWORD;
  var SecurityDescriptor: Pointer; SecurityDescriptorSize: PULONG): BOOL; stdcall; external advapi32;
function CreateMutexExW(lpMutexAttributes: PSecurityAttributes; lpName: LPCWSTR; dwFlags, dwDesiredAccess: DWORD): THandle; stdcall; external kernel32;

type
  { The held mutexes of one file, in the order they were taken }
  TUpdateLock = class(TInterfacedObject)
  strict private
    FHeld: TArray<THandle>;
    procedure Take(const APath, AName: string; AAttributes: PSecurityAttributes);
  public
    constructor Create(const APath: string);
    destructor Destroy; override;
  end;

var
  GSeen    : TDictionary<string, Boolean>; { full lower-case paths of files that were there }
  GSeenLock: TCriticalSection;

function PathKey(const APath: string): string;
begin
  Result:= ExpandFileName(APath).ToLowerInvariant;
end;

{ The folder itself, not a way to it: serial number of the volume and number of the folder on it, which Windows gives for every path that
  leads there, also over the network. '' when the folder cannot be opened. }
function FolderKey(const AFolder: string): string;
const
  SHARE_ALL = FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE;
begin
  Result:= '';
  var Handle: THandle:= CreateFile(PChar(AFolder), 0, SHARE_ALL, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if Handle = INVALID_HANDLE_VALUE then Exit;
  try
    var Info: TByHandleFileInformation;
    if GetFileInformationByHandle(Handle, Info) then
      Result:= Format('%.8x|%.8x%.8x', [Info.dwVolumeSerialNumber, Info.nFileIndexHigh, Info.nFileIndexLow]);
  finally
    CloseHandle(Handle);
  end;
end;

{ The name of the file as its folder holds it, for an 8.3 name; a file that is not there keeps the name as written. }
function LongName(const APath: string): string;
begin
  Result:= ExtractFileName(APath);
  if not Result.Contains('~') then Exit;
  var Found: TWin32FindData;
  var Handle: THandle:= FindFirstFile(PChar(APath), Found);
  if Handle = INVALID_HANDLE_VALUE then Exit;
  Winapi.Windows.FindClose(Handle);
  Result:= Found.cFileName;
end;

{ What names the lock of the file: the same for every spelling of its path. }
function LockKey(const APath: string): string;
begin
  var Full: string:= ExpandFileName(APath);
  Result:= FolderKey(ExtractFilePath(Full));
  Result:= if Result = '' then PathKey(APath) else Result + '|' + LongName(Full).ToLowerInvariant;
end;

{ The mutexes of the file. The first is made of the path as it is written and is the only one that 2.9 knows: a 2.9 program and this one
  hold each other off when both use one spelling. The second is the one of all spellings. This order matters: a folder that is not there
  yet has no key, so a program that makes it holds only the first one and asks for the second one later, in WriteFileAtomic. In the other
  order somebody could hold the second one by then and wait for the first. A backslash is not allowed in the name and MAX_PATH is its
  limit: hence the hash. }
function MutexNames(const APath: string): TArray<string>;
const
  PREFIX = 'Global\drag-lint-file-';
begin
  var LFolder: string:= LockKey(APath);
  var LWritten: string:= PathKey(APath);
  Result:= [PREFIX + THashSHA2.GetHashString(LWritten)];
  if LFolder <> LWritten then Result:= Result + [PREFIX + THashSHA2.GetHashString(LFolder)];
end;

function WaitLimitMs: Cardinal;
begin
  Result:= if not IsConsole and (GetCurrentThreadId = MainThreadID) then WINDOW_WAIT_MS else CONSOLE_WAIT_MS;
end;

{ True = this thread holds it now; an abandoned one (its holder died) counts: the file itself is whole at every moment. }
function TakeMutex(AMutex: THandle): Boolean;
begin
  var Answer: DWORD:= WaitForSingleObject(AMutex, WaitLimitMs);
  Result:= (Answer = WAIT_OBJECT_0) or (Answer = WAIT_ABANDONED);
end;

procedure TUpdateLock.Take(const APath, AName: string; AAttributes: PSecurityAttributes);
begin
  var LMutex: THandle:= CreateMutexExW(AAttributes, PChar(AName), 0, LOCK_RIGHTS);
  if LMutex = 0 then
    raise EFileBusy.CreateFmt('%s was not changed: it cannot be locked against other programs (%s)', [APath, SysErrorMessage(GetLastError)]);
  if not TakeMutex(LMutex) then
  begin
    CloseHandle(LMutex);
    raise EFileBusy.CreateFmt('%s was not changed: another drag-lint program is changing it and was not ready after %d s. Try again',
      [APath, WaitLimitMs div MS_PER_SECOND]);
  end;
  FHeld:= FHeld + [LMutex];
end;

constructor TUpdateLock.Create(const APath: string);
begin
  inherited Create;
  var Attributes: TSecurityAttributes:= Default(TSecurityAttributes);
  Attributes.nLength:= SizeOf(Attributes);
  if not ConvertStringSecurityDescriptorToSecurityDescriptorW(LOCK_ACCESS, SDDL_REVISION, Attributes.lpSecurityDescriptor, nil) then RaiseLastOSError;
  try
    for var LName: string in MutexNames(APath) do Take(APath, LName, @Attributes);
  finally
    LocalFree(HLOCAL(Attributes.lpSecurityDescriptor));
  end;
end;

destructor TUpdateLock.Destroy;
begin
  for var I: Integer:= High(FHeld) downto 0 do
  begin
    ReleaseMutex(FHeld[I]);
    CloseHandle(FHeld[I]);
  end;
  inherited Destroy;
end;

function LockForUpdate(const APath: string): IInterface;
begin
  Result:= TUpdateLock.Create(APath);
end;

function WasSeen(const APath: string): Boolean;
begin
  GSeenLock.Enter;
  try
    Result:= GSeen.ContainsKey(PathKey(APath));
  finally
    GSeenLock.Leave;
  end;
end;

procedure NoteSeen(const APath: string; AThere: Boolean);
begin
  GSeenLock.Enter;
  try
    if AThere then GSeen.AddOrSetValue(PathKey(APath), True) else GSeen.Remove(PathKey(APath));
  finally
    GSeenLock.Leave;
  end;
end;

function SettledFileExists(const APath: string): Boolean;
begin
  if APath = '' then Exit(False);
  Result:= FileExists(APath);
  if not Result then
  begin
    { a saver at work holds a mutex; without one there is none to open }
    for var LName: string in MutexNames(APath) do
    begin
      var Mutex: THandle:= OpenMutex(LOCK_RIGHTS, False, PChar(LName));
      if Mutex = 0 then Continue;
      try
        if TakeMutex(Mutex) then ReleaseMutex(Mutex);
      finally
        CloseHandle(Mutex);
      end;
    end;
    Result:= FileExists(APath);
    var Start: UInt64:= GetTickCount64;
    var Seen: Boolean:= not Result and WasSeen(APath);
    while Seen and not Result and (GetTickCount64 - Start < AWAY_MS) do
    begin
      Sleep(LOOK_MS);
      Result:= FileExists(APath);
    end;
  end;
  NoteSeen(APath, Result);
end;

function ReadSettled(const APath: string; const ARead: TFileReader; out AText: string): Boolean;
begin
  AText:= '';
  if APath = '' then Exit(False);
  var Held: IInterface:= nil;  // dl:ok write-only-local@7f8f -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  try
    Held:= LockForUpdate(APath);
  except
    on EFileBusy do Held:= nil; { a reader changes nothing: it goes on without the lock }
  end;
  Result:= SettledFileExists(APath);
  if Result then AText:= ARead(APath);
end;

function ParseForUpdate(const APath, AText: string): TJSONObject;
begin
  var Value: TJSONValue:= TJSONObject.ParseJSONValue(AText);
  if Value is TJSONObject then Exit(TJSONObject(Value));
  Value.Free;
  raise EFileNotJson.CreateFmt('%s was not changed: it is not a JSON object. Repair the file, then save again', [APath]);
end;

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

procedure WriteFileAtomic(const APath: string; const ABytes: TBytes);
const
  WAIT_MS  = 5000; { another saver's rename or a reader holds the target for milliseconds }
  RETRY_MS = 2;
begin
  var Held: IInterface:= LockForUpdate(APath);  // dl:ok write-only-local@9784 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  var Tmp: string:= Format('%s.%x.%x.tmp', [APath, GetCurrentProcessId, AtomicIncrement(GTempCounter)]);
  try
    TFile.WriteAllBytes(Tmp, ABytes);
    var Start: UInt64:= GetTickCount64;
    while not MoveFileEx(PChar(Tmp), PChar(APath), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) do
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
  NoteSeen(APath, True);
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

initialization
  GSeenLock:= TCriticalSection.Create;
  GSeen:= TDictionary<string, Boolean>.Create;

finalization
  GSeen.Free;
  GSeenLock.Free;

end.

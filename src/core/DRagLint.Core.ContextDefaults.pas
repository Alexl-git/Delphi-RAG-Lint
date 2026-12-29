unit DRagLint.Core.ContextDefaults;

// The central per-user settings folder %LOCALAPPDATA%\drag-lint and the WRITER side of its
// context-defaults.json (schema 1). The reader and the record types live in
// DRagLint.Project.ContextFile (LSP owns the format); this unit carries no dependency beyond
// the RTL and DRagLint.Core.JsonFile, so the IDE plugin BPL can link it.

interface

const
  /// <summary>Environment variable that overrides the central defaults file path (tests).</summary>
  CORE_CONTEXT_DEFAULTS_ENV = 'DRAGLINT_CONTEXT_DEFAULTS';

/// <summary>The per-user settings folder %LOCALAPPDATA%\drag-lint (no trailing separator).</summary>
/// <returns>The folder path; '' when LOCALAPPDATA is not set. Does not create it.</returns>
/// <remarks>
/// The ONE definition; DRagLint.Project.ContextFile.DragLintLocalDataDir forwards here.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoBackup.ManifestFile (DRagLint.CLI.RepoBackup.pas), DRagLint.Core.ContextDefaults.ContextDefaultsFile (DRagLint.Core.ContextDefaults.pas), DRagLint.Lint.IndexRuleTrust.AnswerFile (DRagLint.Lint.IndexRuleTrust.pas), DRagLint.Project.ContextFile.DragLintLocalDataDir (DRagLint.Project.ContextFile.pas), DRagLint.Refactor.LastChange.StoreFolder (DRagLint.Refactor.LastChange.pas)</para>
/// <para>Calls: System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.GetEnvironmentVariable</para>
/// <para>Returns: ExcludeTrailingPathDelimiter(Base) + PathDelim + 'drag-lint'</para>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DragLintLocalDataDir: string;  // dl:ok duplicate-global-decl@87c8 -- v167 LOOPZERO-DL: DRagLint.Core.ContextFile re-exports this routine for its older callers; one implementation, two entry points by design

/// <summary>Path of the central defaults file.</summary>
/// <returns>The env DRAGLINT_CONTEXT_DEFAULTS when set (explicit override, for tests),
/// else DragLintLocalDataDir\context-defaults.json; '' when neither resolves.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [drag-lint]DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas), [dclDragLintWizard]DragLint.Plugin.DbResolver.PublishLibraryDefaults (DragLint.Plugin.DbResolver.pas), [drag-lint]DRagLint.Project.ContextFile.ContextDefaultsFile (DRagLint.Project.ContextFile.pas)</para>
/// <para>Calls: DRagLint.Core.ContextDefaults.DragLintLocalDataDir, System.SysUtils.GetEnvironmentVariable</para>
/// <para>Returns: GetEnvironmentVariable(CORE_CONTEXT_DEFAULTS_ENV); Dir + PathDelim + DEFAULTS_FILE_NAME</para>
/// <seealso cref="DRagLint.Core.ContextDefaults.DragLintLocalDataDir"/>
/// <seealso cref="System.SysUtils.GetEnvironmentVariable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ContextDefaultsFile: string;  // dl:ok duplicate-global-decl@b555 -- v167 LOOPZERO-DL: DRagLint.Core.ContextFile re-exports this routine for its older callers; one implementation, two entry points by design

/// <summary>Records one platform's library DB in the central defaults file, keeping every
/// other key (platform, config, targetCompiler, other platforms, this platform's
/// libraryRoots) exactly as it was.</summary>
/// <param name="AFile">The defaults file (normally ContextDefaultsFile); its folder is created.</param>
/// <param name="APlatform">Platform key under "libraries", e.g. 'Win64'; must not be empty.</param>
/// <param name="ALibraryDb">Absolute path of that platform's library index; must not be empty.</param>
/// <returns>True when the file was written; False when the value was already there, when an
/// argument is empty, or when an existing file is not a JSON object (it is never overwritten:
/// a user's hand edit beats a regenerated default).</returns>
/// <remarks>
/// I/O errors from the atomic write (WriteJsonFileAtomic) propagate to the caller.
/// A new file gets "schema": 1. Writes atomically (temp + rename), UTF-8 without BOM.
/// Not thread-safe across processes beyond the atomic rename; last writer wins.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DbResolver.PublishLibraryDefaults (DragLint.Plugin.DbResolver.pas)</para>
/// <para>Calls: DRagLint.Core.ContextDefaults.ChildObject, DRagLint.Core.ContextDefaults.LoadOrNewRoot, DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Core.JsonFile.LockForUpdate, DRagLint.Core.JsonFile.WriteJsonFileAtomic, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.RemovePair, System.JSON.TJSONValue.TryGetValue/2, System.SysUtils.ExtractFileDir, System.SysUtils.SameText/2</para>
/// <para>Returns: False; True</para>
/// <seealso cref="DRagLint.Core.ContextDefaults.ChildObject"/>
/// <seealso cref="DRagLint.Core.ContextDefaults.LoadOrNewRoot"/>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.Core.JsonFile.LockForUpdate"/>
/// <seealso cref="DRagLint.Core.JsonFile.WriteJsonFileAtomic"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MergeLibraryDefault(const AFile, APlatform, ALibraryDb: string): Boolean;

/// <summary>Expands every %NAME% part of a path from the environment.</summary>
/// <param name="AText">The text as written in a settings file.</param>
/// <returns>AText with each set variable replaced; an unset %NAME% stays as written.</returns>
function ExpandEnvVars(const AText: string): string;

/// <summary>Moves every libraries.&lt;platform&gt;.libraryDb of the central defaults file that
/// names a missing pre-rename library to its -D13 successor (SuccessorLibraryDb), keeping
/// every other key. The shared fallback of the CLI and the LSP (owner ruling 1.68 LIBMIGRATE).</summary>
/// <param name="AFile">The defaults file (normally ContextDefaultsFile).</param>
/// <param name="ANotices">Receives one line per moved entry (old path, new path, file, .bak), or
/// one line naming a write failure; empty when nothing was due.</param>
/// <returns>True when the file was rewritten.</returns>
/// <remarks>
/// Before the rewrite the original bytes are kept beside it (DRagLint.Core.BackupFile); an older backup stays.
/// The rewritten file names the successor, so a second call finds nothing to do: the
/// migration runs once. An absent, unreadable or non-object file is left alone (False, no
/// notice). A %NAME% prefix of the stored path is kept. Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Support.ResolveLibraryDbs (DRagLint.CLI.Support.pas), DRagLint.Project.ContextFile.TryLoadContextDefaults/2 (DRagLint.Project.ContextFile.pas)</para>
/// <para>Calls: Copy, DRagLint.Core.BackupFile.KeepBackupOf, DRagLint.Core.ContextDefaults.ExpandEnvVars, DRagLint.Core.ContextDefaults.SuccessorLibraryDb, DRagLint.Core.Encoding.TSourceFile.ReadUserText, DRagLint.Core.JsonFile.LockForUpdate, DRagLint.Core.JsonFile.WriteJsonFileAtomic, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.GetCount, System.JSON.TJSONObject.GetPair (+8 more)</para>
/// <para>Returns: False; True</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 50 lines (full implementation)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: ANotices (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.BackupFile.KeepBackupOf"/>
/// <seealso cref="DRagLint.Core.ContextDefaults.ExpandEnvVars"/>
/// <seealso cref="DRagLint.Core.ContextDefaults.SuccessorLibraryDb"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadUserText"/>
/// <seealso cref="DRagLint.Core.JsonFile.LockForUpdate"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MigrateLegacyLibraryDefaults(const AFile: string; out ANotices: TArray<string>): Boolean;

implementation

uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.BackupFile,
  DRagLint.Core.Encoding, { TSourceFile }
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.JsonFile;

const
  DEFAULTS_FILE_NAME = 'context-defaults.json';
  DEFAULTS_SCHEMA = 1;

function DragLintLocalDataDir: string;
var
  Base: string;
begin
  Base := GetEnvironmentVariable('LOCALAPPDATA');
  if Base = '' then Exit('');
  Result := ExcludeTrailingPathDelimiter(Base) + PathDelim + 'drag-lint';
end;

function ContextDefaultsFile: string;
var
  Dir: string;
begin
  Result := GetEnvironmentVariable(CORE_CONTEXT_DEFAULTS_ENV);
  if Result <> '' then Exit;
  Dir := DragLintLocalDataDir;
  if Dir <> '' then Result := Dir + PathDelim + DEFAULTS_FILE_NAME;
end;

function LoadOrNewRoot(const AFile: string; out ARoot: TJSONObject): Boolean;
var
  V: TJSONValue;
  Text: string;
begin
  ARoot := nil;
  if not ReadSettled(AFile, TSourceFile.ReadUserText, Text) then
  begin
    ARoot := TJSONObject.Create;
    ARoot.AddPair('schema', TJSONNumber.Create(DEFAULTS_SCHEMA));
    Exit(True);
  end;
  V := TJSONObject.ParseJSONValue(Text);
  if V is TJSONObject then
    ARoot := TJSONObject(V)
  else
    V.Free;
  Result := ARoot <> nil;
end;

function ChildObject(AParent: TJSONObject; const AName: string): TJSONObject;
var
  V: TJSONValue;
begin
  V := AParent.GetValue(AName);
  if V is TJSONObject then Exit(TJSONObject(V));
  if V <> nil then AParent.RemovePair(AName).Free;
  Result := TJSONObject.Create;
  AParent.AddPair(AName, Result);
end;

function MergeLibraryDefault(const AFile, APlatform, ALibraryDb: string): Boolean;
var
  Root, Libs, Entry: TJSONObject;
  Old: string;
begin
  Result := False;
  if (AFile = '') or (APlatform = '') or (ALibraryDb = '') then Exit;
  var Held: IInterface := LockForUpdate(AFile);  // dl:ok write-only-local@e0e8 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  if not LoadOrNewRoot(AFile, Root) then Exit;
  try
    Libs := ChildObject(Root, 'libraries');
    Entry := ChildObject(Libs, APlatform);
    if not Entry.TryGetValue<string>('libraryDb', Old) then Old := '';
    if SameText(Old, ALibraryDb) then Exit;
    Entry.RemovePair('libraryDb').Free;
    Entry.AddPair('libraryDb', ALibraryDb);
    CreateFolderIfMissing(ExtractFileDir(AFile));
    WriteJsonFileAtomic(AFile, Root);
    Result := True;
  finally
    Root.Free;
  end;
end;

function ExpandEnvVars(const AText: string): string;
var
  P, Q: Integer;
  VarName, VarValue: string;
begin
  Result := AText;
  P := Pos('%', Result);
  while P > 0 do
  begin
    Q := Pos('%', Result, P + 1);
    if Q = 0 then Break;
    VarName := Copy(Result, P + 1, Q - P - 1);
    VarValue := GetEnvironmentVariable(VarName);
    if VarValue <> '' then
    begin
      Result := Copy(Result, 1, P - 1) + VarValue + Copy(Result, Q + 1, MaxInt);
      P := Pos('%', Result, P + Length(VarValue));
    end
    else
      P := Pos('%', Result, Q + 1);
  end;
end;

const
  LEGACY_LIBRARY_PREFIX = 'library-';
  LEGACY_LIBRARY_EXT = '.sqlite';
  LIBRARY_EDITION_SUFFIX = '-D13';

/// <summary>The -D13 successor of a missing pre-rename platform library DB (1.68 LIBMIGRATE):
/// library-Win64.sqlite -> library-Win64-D13.sqlite in the same folder.</summary>
/// <param name="ALibraryDb">An expanded library DB path as configured.</param>
/// <returns>The successor path when ALibraryDb is missing, its file name is
/// library-&lt;platform&gt;.sqlite (no edition suffix) and the successor exists; else ''.</returns>
/// <remarks>
/// Touches the file system (two existence checks). Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Core.ContextDefaults.MigrateLegacyLibraryDefaults (DRagLint.Core.ContextDefaults.pas)</para>
/// <para>Calls: Copy, System.StrUtils.EndsText, System.StrUtils.StartsText, System.SysUtils.ExtractFileName, System.SysUtils.ExtractFilePath, System.SysUtils.FileExists, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: ''; Name</para>
/// <seealso cref="System.StrUtils.EndsText"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <seealso cref="System.SysUtils.FileExists"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SuccessorLibraryDb(const ALibraryDb: string): string;
var
  Name, Plat: string;
begin
  Result := '';
  if (ALibraryDb = '') or FileExists(ALibraryDb) then Exit;
  Name := ExtractFileName(ALibraryDb);
  if not (StartsText(LEGACY_LIBRARY_PREFIX, Name) and EndsText(LEGACY_LIBRARY_EXT, Name)) then Exit;
  Plat := Copy(Name, Length(LEGACY_LIBRARY_PREFIX) + 1, Length(Name) - Length(LEGACY_LIBRARY_PREFIX) - Length(LEGACY_LIBRARY_EXT));
  if (Plat = '') or Plat.Contains('-') then Exit;
  Name := ExtractFilePath(ALibraryDb) + LEGACY_LIBRARY_PREFIX + Plat + LIBRARY_EDITION_SUFFIX + LEGACY_LIBRARY_EXT;
  if FileExists(Name) then Result := Name;
end;

function MigrateLegacyLibraryDefaults(const AFile: string; out ANotices: TArray<string>): Boolean;
var
  Root, Libs, Entry: TJSONObject;
  V: TJSONValue;
  Raw, Old, New: string;
  Moved: TArray<string>;
begin
  Result := False;
  ANotices := nil;
  Moved := nil;
  if (AFile = '') or not TFile.Exists(AFile) then Exit;
  try
    var Held: IInterface := LockForUpdate(AFile);  // dl:ok write-only-local@e0e8 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
    V := TJSONObject.ParseJSONValue(TSourceFile.ReadUserText(AFile));
    if V is not TJSONObject then
    begin
      V.Free;
      Exit;
    end;
    Root := TJSONObject(V);
    try
      if Root.GetValue('libraries') is not TJSONObject then Exit;
      Libs := TJSONObject(Root.GetValue('libraries'));
      for var I := 0 to Libs.Count - 1 do
      begin
        if Libs.Pairs[I].JsonValue is not TJSONObject then Continue;
        Entry := TJSONObject(Libs.Pairs[I].JsonValue);
        if not Entry.TryGetValue<string>('libraryDb', Raw) then Continue;
        Old := ExpandEnvVars(Raw);
        New := SuccessorLibraryDb(Old);
        if New = '' then Continue;
        Entry.RemovePair('libraryDb').Free;
        Entry.AddPair('libraryDb', Copy(Raw, 1, Length(Raw) - Length(ExtractFileName(Raw))) + ExtractFileName(New));
        Moved := Moved + [Old + '|' + New];
      end;
      if Moved = nil then Exit;
      var Backup: string := KeepBackupOf(AFile);
      WriteJsonFileAtomic(AFile, Root);
      Result := True;
      for var M: string in Moved do
        ANotices := ANotices + [Format('drag-lint: libraryDb %s not found; using %s (platform library renamed). '
          + 'Updated %s once; the old file is kept as %s',
          [M.Split(['|'])[0], M.Split(['|'])[1], AFile, Backup])];
    finally
      Root.Free;
    end;
  except
    on E: Exception do
      ANotices := [Format('drag-lint: could not update the libraryDb in %s: %s', [AFile, E.Message])];
  end;
end;

end.

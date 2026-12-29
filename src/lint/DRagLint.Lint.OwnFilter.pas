unit DRagLint.Lint.OwnFilter;

/// <summary>The ownership filter of a project lint-all: which files the project compiles are
/// third-party, why, and how many findings that kept out of the report.</summary>
/// <remarks>Built ON TOwnRoots (the project's declaration), not beside it: ownRoots / excludeRoots
/// decide first, and this unit adds the two INFERRED signals -- a vendored folder name, a library
/// path -- plus the lint-config keys own_paths and vendored_folders. An explicit exclusion beats an
/// explicit ownership, which beats an inferred signal; with no signal a file is OWN, so a shared
/// folder beside the project is never hidden because nobody declared it (a project that has only a .dpr is
/// the exception, TOwnFilterSetup.LoneProgram). TOwnRoots.IsOurs is
/// unchanged and stays the WRITE scope (document, --fix). Design:
/// docs\superpowers\specs\2026-11-24-ownfilter-design.md; guard: DLT.T2i1.OwnFilter (tests\dltester\areas\t2i1).
///
/// All .pas source: strict 7-bit ASCII, CRLF line endings, no BOM.</remarks>

interface

uses
  System.Generics.Collections,
  System.JSON,
  System.SysUtils,
  DRagLint.Project.OwnRoots,
  DRagLint.Lint.Config;

const
  /// <summary>Rule id of the note row a --json report ends with when something was skipped.</summary>
  THIRD_PARTY_SKIPPED_ROW = 'third-party-skipped';

  /// <summary>Rule id of the note row a --json report carries when the project's declaration is malformed.</summary>
  OWN_ROOTS_MALFORMED_ROW = 'own-roots-malformed';

type
  /// <summary>Why a file is left out of a project lint run.</summary>
  /// <remarks>
  /// srOwn = it is not left out. srExcludePaths is decided by the caller
  /// (TLintConfig.IsPathExcluded) and only counted here.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.OwnFilter.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.Lint.OwnFilter.OutsideFixScope (DRagLint.Lint.OwnFilter.pas), DRagLint.Lint.OwnFilter.TOwnFilter.Classify (DRagLint.Lint.OwnFilter.pas), DRagLint.Lint.OwnFilter.TOwnFilter.Create (DRagLint.Lint.OwnFilter.pas) (+7 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TSkipReason = (srOwn, srExcludePaths, srExcludeRoots, srOutsideOwnRoots, srVendoredFolder, srLibraryPath, srOutsideFixScope,
    srOutsideProgramFolder);

  /// <summary>The library folders the run knows, split by how sure they are.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.LintRun.pas) ?, declaration (DRagLint.Lint.OwnFilter.pas) ?, DRagLint.CLI.LintRun.OwnFilterLibraryScope (DRagLint.CLI.LintRun.pas) ?, DRagLint.CLI.LintRun.SetOwnFilterCallbacks (DRagLint.CLI.LintRun.pas) ?, DRagLint.Lint.OwnFilter.MakeLibraryScope (DRagLint.Lint.OwnFilter.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.Lint.OwnFilter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLibraryScope = record
    /// <summary>Folders the index manifest declares as a library ("include" of its Library section).</summary>
    Declared: TArray<string>;
    /// <summary>The IDE's library paths (registry). Inferred: a unit the project file LISTS stays own.</summary>
    Registry: TArray<string>;
    /// <summary>The .pas and .inc file names the project file lists, lower case, without a folder.</summary>
    Listed: TArray<string>;
    /// <summary>The folders of those files, with a trailing delimiter: an include file there is as own as
    /// the unit beside it. A folder spelled with a macro is not known.</summary>
    ListedDirs: TArray<string>;
  end;

  /// <summary>Judges files of one lint run and counts what the judgement dropped.</summary>
  /// <remarks>
  /// Not thread-safe; one instance per run. Reference-counted, so it needs no Free.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.LintRun.pas), declaration (DRagLint.Lint.OwnFilter.pas), DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas), DRagLint.Lint.OwnFilter.MakeOwnFilter (DRagLint.Lint.OwnFilter.pas)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.Lint.OwnFilter</para>
  /// <para>Implemented by: TOwnFilter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  IOwnFilter = interface
    ['{B8B0B9A0-5B6C-4C0B-9D64-2F6E0B7C1A54}']
    /// <summary>The reason AFilePath is left out, or srOwn.</summary>
    /// <param name="AFilePath">Absolute source path; '' (a run-level finding) is srOwn.</param>
    /// <returns>srOwn for every file when the project has no anchor or the run shows third-party code.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedRow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Judge(const AFilePath: string): TSkipReason;
    /// <summary>Whether an INFERRED signal marks AFilePath vendored, with or without a project anchor.</summary>
    /// <param name="AFilePath">Absolute source path; '' (a run-level finding) is srOwn.</param>
    /// <returns>srVendoredFolder (a vendored folder name on its way), srLibraryPath (a library path or a
    /// conditional copy), or srOwn when none holds or own_paths / the own roots claim it.</returns>
    /// <remarks>Unlike Judge this answers on a folder index, where the run has no project and Judge says srOwn
    /// for every file; it ignores --lint-third-party (the caller decides). Used by the rules that skip vendor
    /// code on their own (god-class). Same signals and order as Judge's inferred step, not a second notion.</remarks>
    function VendoredReason(const AFilePath: string): TSkipReason;
    /// <summary>Counts a file the scan left out, or (AReason srOwn) one it admitted.</summary>
    /// <param name="AFilePath">The file.</param>
    /// <param name="AReason">srExcludePaths, or what Judge answered.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NoteFile(const AFilePath: string; AReason: TSkipReason);
    /// <summary>Counts a project-wide finding that was dropped.</summary>
    /// <param name="AFilePath">Where the finding is located.</param>
    /// <param name="ARuleId">Its rule; counted only when TOwnFilterSetup.Counts says the run would report it.</param>
    /// <param name="AReason">srExcludePaths, or what Judge answered.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NoteFinding(const AFilePath, ARuleId: string; AReason: TSkipReason);
    /// <summary>The skip block: totals, one line per reason, the rules of the dropped findings.</summary>
    /// <returns>nil when nothing was skipped.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SummaryLines: TArray<string>;
    /// <summary>The tail of the one-line summary, e.g. '; 3 third-party file(s) skipped'.</summary>
    /// <returns>'' when no third-party file was skipped.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SummarySuffix: string;
    /// <summary>The note row for a --json report.</summary>
    /// <returns>A new object the caller owns, or nil when no third-party file or finding was skipped.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedRow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function JsonRow: TJSONObject;
    /// <summary>Files outside the project folder that were admitted because nothing marks them third-party.</summary>
    /// <returns>0 when the own roots are declared.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedRow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function KeptOutside: Integer;
    /// <summary>The folders whose files the run reports only because LoneProgram names a unit in them with a path.</summary>
    /// <returns>Folder (trailing delimiter) and the number of its files NoteFile admitted, sorted by folder.</returns>
    function KeptByName: TArray<TPair<string, Integer>>;
    /// <summary>The sentence for a drag-lint-project.json that exists but does not parse as a JSON object.</summary>
    /// <returns>'' when the file is absent, readable, or the roots are declared: a malformed file silently defaults to the project folder, which widens the report.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedRow"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MalformedNote: string;
    /// <summary>The note row for a --json report saying the declaration was malformed.</summary>
    /// <returns>A new object the caller owns, or nil when MalformedNote is ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas)</para>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.JsonRow"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.Judge"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptByName"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.KeptOutside"/>
    /// <seealso cref="DRagLint.Lint.OwnFilter.IOwnFilter.MalformedNote"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MalformedRow: TJSONObject;
  end;

  /// <summary>What a lint run hands to the filter.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.CLI.OldPrograms.pas) ?, declaration (DRagLint.Lint.OwnFilter.pas) ?, DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas), DRagLint.CLI.LintRun.SetOwnFilterCallbacks (DRagLint.CLI.LintRun.pas) ?, DRagLint.CLI.OldPrograms.ScopeOldProgram (DRagLint.CLI.OldPrograms.pas) ? (+2 more)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.CLI.OldPrograms, DRagLint.Lint.OwnFilter</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOwnFilterSetup = record
    /// <summary>The project's declaration (or its default).</summary>
    Own: TOwnRoots;
    /// <summary>The run's lint config (own_paths, vendored_folders).</summary>
    Cfg: TLintConfig;
    /// <summary>True = --lint-third-party: nothing is third-party (reported); a FixRun still judges the write scope.</summary>
    ShowAll: Boolean;
    /// <summary>True = a --fix run: an undeclared file outside the project folder is left out, because
    /// keeping it in a report is harmless and rewriting it is not.</summary>
    FixRun: Boolean;
    /// <summary>The library folders, asked for once and only when a file outside the project needs them.</summary>
    Libraries: TFunc<TLibraryScope>;
    /// <summary>True when the run reports this rule; nil = every rule counts.</summary>
    Counts: TFunc<string, Boolean>;
    /// <summary>1.67 COND-SEL: the library units the project index holds as conditional
    /// copies (project_copies paths). Judged srLibraryPath whatever folder they lie in --
    /// a copy is vendor code indexed with the project's defines, never the project's own.</summary>
    Copies: TArray<string>;
    /// <summary>2.10: the program file of a project that has no .dproj, '' for every other project. A file outside
    /// the own roots and NamedFolders is then third-party (srOutsideProgramFolder), whether a signal marks it or not: such
    /// a project names no search path the run could tell a library by.</summary>
    LoneProgram: string;
    /// <summary>2.10: the folders of the units LoneProgram names with a path (ProgramNamedFolders). A file directly in one
    /// of them is the project's own wherever the folder lies, also under a vendored folder name or a library path.</summary>
    NamedFolders: TArray<string>;
  end;

/// <summary>The folders of the units a program names with a path: uCommon in '..\Common\uCommon.pas' gives the full path of ..\Common.</summary>
/// <param name="AProgram">The .dpr or .dpk; '' gives nil.</param>
/// <returns>Each folder once, with a trailing delimiter, in the order of the file. A unit in a comment, one named without a
/// folder, and a path with a macro give none; nil when the file cannot be read.</returns>
function ProgramNamedFolders(const AProgram: string): TArray<string>;

/// <summary>Creates the filter of one lint run.</summary>
/// <param name="ASetup">The run's inputs, copied.</param>
/// <returns>A fresh filter with zero counts.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.DoLintAll (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: DRagLint.Lint.OwnFilter.TOwnFilter.Create</para>
/// <para>Returns: TOwnFilter.Create(ASetup)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.Lint.OwnFilter.TOwnFilter.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MakeOwnFilter(const ASetup: TOwnFilterSetup): IOwnFilter;

/// <summary>The library folders of a project, split into declared and registry ones.</summary>
/// <param name="AAll">Every library root of the project's Delphi plus the manifest ones.</param>
/// <param name="ADeclared">The manifest Library section's "include" folders.</param>
/// <param name="AProjectFile">The .dproj / .dpr / .dpk; its listed units are read from it and its
/// sibling program file. When one cannot be read, the registry roots are dropped.</param>
/// <returns>The scope for TOwnFilterSetup.Libraries.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.LintRun.OwnFilterLibraryScope (DRagLint.CLI.LintRun.pas)</para>
/// <para>Calls: Default, DRagLint.Core.DelphiName.TNameRegEx.Matches/3, DRagLint.Lint.OwnFilter.AddListedDir, DRagLint.Lint.OwnFilter.TryReadText, System.StrUtils.MatchText, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFilePath, System.SysUtils.LowerCase/1, System.SysUtils.SameText/2</para>
/// <para>Returns: Default(TLibraryScope)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Matches"/>
/// <seealso cref="DRagLint.Lint.OwnFilter.AddListedDir"/>
/// <seealso cref="DRagLint.Lint.OwnFilter.TryReadText"/>
/// <seealso cref="System.StrUtils.MatchText"/>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function MakeLibraryScope(const AAll, ADeclared: TArray<string>; const AProjectFile: string): TLibraryScope;

implementation

uses
  System.Classes,
  System.Generics.Defaults,
  System.IOUtils,
  System.RegularExpressions, DRagLint.Core.NameRegEx,
  System.StrUtils,
  Winapi.Windows,
  DRagLint.Core.Encoding,
  DRagLint.Lint.DeclBody,
  DRagLint.Core.Model;  // dl:ok uses-global-census@1abd -- REVIEWED 2026-11-24 INT-W2: DRAG_HOME_DIR is the one spelling of the project home folder

const
  VENDORED_DEFAULTS: array [0..6] of string =
    ('third_party', 'third-party', 'thirdparty', '3rdparty', '3rd_party', '3rd-party', 'vendored');
  REASON_CODES: array [TSkipReason] of string =
    ('own', 'exclude-paths', 'exclude-roots', 'outside-own-roots', 'vendored-folder', 'library-path', 'outside-fix-scope',
     'outside-program-folder');
  MAX_RULES_NAMED = 10;

type
  TSkipCount = record
    Reason  : TSkipReason;
    Files   : Integer    ;
    Findings: Integer    ;
  end;

  TOwnFilter = class(TInterfacedObject, IOwnFilter)
  strict private
    FSetup      : TOwnFilterSetup                ;
    FNames      : TArray<string>                 ;
    FMemo       : TDictionary<string, TSkipReason>;
    FWhere      : TDictionary<string, string>    ; { file -> its group text }
    FGroups     : TDictionary<string, TSkipCount>; { group text -> counts }
    FRules      : TDictionary<string, Integer>   ;
    FFiles      : Integer;                         { third-party only, no exclude_paths }
    FFindings   : Integer;
    FKeptOutside: Integer;
    FNamed      : TDictionary<string, string>;     { file -> the named folder that keeps it }
    FNamedFiles : TDictionary<string, Integer>;    { named folder -> files reported }
    FLib        : TLibraryScope;
    FLibLoaded  : Boolean;
    FFault      : string;
    FFaultDone  : Boolean;
    function Fault: string;
    function ConfigFile: string;
    function Classify(const APath: string; out AWhere: string): TSkipReason;
    function NamedFolder(const APath: string): string;
    function ClassifyInferred(const APath: string; out AWhere: string): TSkipReason;
    function VendoredName(const APath: string): string;
    function ListedByProject(const APath: string): Boolean;
    function LibraryRoot(const APath: string): string;
    function GroupText(const AFilePath: string; AReason: TSkipReason): string;
    procedure Bump(const AGroup: string; AReason: TSkipReason; AFiles, AFindings: Integer);
    function SortedGroups: TArray<string>;
    function SortedRules: TArray<string>;
  public
    constructor Create(const ASetup: TOwnFilterSetup);
    destructor Destroy; override;
    function Judge(const AFilePath: string): TSkipReason;
    function VendoredReason(const AFilePath: string): TSkipReason;
    procedure NoteFile(const AFilePath: string; AReason: TSkipReason);
    procedure NoteFinding(const AFilePath, ARuleId: string; AReason: TSkipReason);
    function SummaryLines: TArray<string>;
    function SummarySuffix: string;
    function JsonRow: TJSONObject;
    function KeptOutside: Integer;
    function KeptByName: TArray<TPair<string, Integer>>;
    function MalformedNote: string;
    function MalformedRow: TJSONObject;
  end;

function FullPath(const APath: string): string;
begin
  Result:= ExpandFileName(StringReplace(APath, '/', '\', [rfReplaceAll]));
end;

{ The longest entry of ADirs that holds APath ('' = none), with a trailing delimiter, so
  "vendor" never holds "vendorX". }
function HoldingDir(const APath: string; const ADirs: TArray<string>): string;
begin
  Result:= '';
  for var D: string in ADirs do
  begin
    if D = '' then Continue;
    var Dir: string:= IncludeTrailingPathDelimiter(FullPath(D));
    if StartsText(Dir, APath) and (Length(Dir) > Length(Result)) then Result:= Dir;
  end;
end;

{ The folder names treated as vendored: the built-in ones plus "vendored_folders" ("-name" takes one out), lower case.
  "vendor" is deliberately not built in: in business code a vendor is a supplier. }
function VendoredFolderNames(const AConfigured: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var D: string in VENDORED_DEFAULTS do
    if not MatchText('-' + D, AConfigured) then Result:= Result + [D];
  for var C: string in AConfigured do
    if (Trim(C) <> '') and not C.StartsWith('-') then Result:= Result + [LowerCase(Trim(C))];
end;

{ The file's text, decoded as the indexer decodes a source (BOM, UTF-8, else ANSI), or False when it cannot be
  opened (a locked project file is no lint failure). }
function TryReadText(const AFile: string; out AText: string): Boolean;
var
  Handle: THandle;
  Bytes : TBytes ;
begin
  AText := '';
  Handle:= FileOpen(AFile, fmOpenRead or fmShareDenyNone);
  Result:= Handle <> INVALID_HANDLE_VALUE;
  if not Result then Exit;
  try
    SetLength(Bytes, FileSeek(Handle, 0, Ord(soEnd)));
    FileSeek(Handle, 0, Ord(soBeginning));
    { Bytes[0], never Bytes: the untyped buffer parameter takes the VARIABLE, so the file text would overwrite the array pointer }
    if Length(Bytes) > 0 then FileRead(Handle, Bytes[0], Length(Bytes));
    AText:= TEncoding.UTF8.GetString(EnsureUtf8Bytes(Bytes, AFile));
  finally
    FileClose(Handle);
  end;
end;

{ ADirs plus ADir, the folder a file is listed with ('' = the project folder AProjectDir itself). }
function AddListedDir(const ADirs: TArray<string>; const AProjectDir, ADir: string): TArray<string>;
begin
  Result:= ADirs;
  if ADir.Contains('$(') then Exit;
  var Rooted: Boolean:= (ExtractFileDrive(ADir) <> '') or ADir.StartsWith('\');
  var Dir: string:= FullPath(if Rooted then ADir else AProjectDir + ADir);
  if not MatchText(Dir, Result) then Result:= Result + [Dir];
end;

function MakeLibraryScope(const AAll, ADeclared: TArray<string>; const AProjectFile: string): TLibraryScope;
const
  NAME_GROUP = 2;
begin
  Result:= Default(TLibraryScope);
  Result.Declared:= ADeclared;
  for var R: string in AAll do
    if not MatchText(R, ADeclared) then Result.Registry:= Result.Registry + [R];
  if AProjectFile = '' then Exit;
  var Files: TArray<string>:= [AProjectFile];
  for var Ext: string in ['.dpr', '.dpk', '.dproj'] do
    if not SameText(ExtractFileExt(AProjectFile), Ext) then Files:= Files + [ChangeFileExt(AProjectFile, Ext)];
  for var F: string in Files do
  begin
    if not TFile.Exists(F) then Continue;
    var Text: string;
    { unreadable: what the project lists is unknown, so the inferred roots are no signal }
    if not TryReadText(F, Text) then Result.Registry:= nil;
    { `X in '..\a\X.pas'` in the program file, Include="..\a\X.pas" in the .dproj }
    for var M: TMatch in TRegEx.Matches(Text, '([^''"<>|\r\n]*[\\/])?([^\\/''"<>|\r\n]+\.(?:pas|inc))[''"]', [roIgnoreCase]) do
    begin
      Result.Listed    := Result.Listed + [LowerCase(M.Groups[NAME_GROUP].Value)];
      Result.ListedDirs:= AddListedDir(Result.ListedDirs, ExtractFilePath(F), M.Groups[1].Value);
    end;
  end;
end;

function ProgramNamedFolders(const AProgram: string): TArray<string>;
begin
  Result:= nil;
  var Text: string;
  if (AProgram = '') or not TryReadText(AProgram, Text) then Exit;
  for var M: TMatch in TRegEx.Matches(WithoutComments(Text), '\bin\s*''([^''\r\n]*[\\/])[^\\/''\r\n]+''', [roIgnoreCase]) do
    Result:= AddListedDir(Result, ExtractFilePath(AProgram), M.Groups[1].Value);
end;

function MakeOwnFilter(const ASetup: TOwnFilterSetup): IOwnFilter;
begin
  Result:= TOwnFilter.Create(ASetup);
end;

constructor TOwnFilter.Create(const ASetup: TOwnFilterSetup);
begin
  inherited Create;
  FSetup := ASetup;
  FNames := VendoredFolderNames(ASetup.Cfg.VendoredFolders);
  FMemo  := TDictionary<string, TSkipReason>.Create(TIStringComparer.Ordinal);
  FWhere := TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  FGroups:= TDictionary<string, TSkipCount>.Create;
  FRules := TDictionary<string, Integer>.Create;
  FNamed := TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  FNamedFiles:= TDictionary<string, Integer>.Create(TIStringComparer.Ordinal);
end;

destructor TOwnFilter.Destroy;
begin
  FNamedFiles.Free;
  FNamed.Free;
  FRules.Free;
  FGroups.Free;
  FWhere.Free;
  FMemo.Free;
  inherited;
end;

{ The vendored folder name on APath's way, or ''. A folder that holds the project itself says nothing
  (the project is developed there), nor does one at or above an own root that holds the file (the
  declaration is more specific than the name). }
function TOwnFilter.VendoredName(const APath: string): string;
begin
  Result:= '';
  var Anchor: string:= if FSetup.Own.Anchor = '' then '' else IncludeTrailingPathDelimiter(FullPath(FSetup.Own.Anchor));
  var Root  : string:= HoldingDir(APath, FSetup.Own.Roots);
  var Dir   : string:= ExtractFileDir(APath);
  while ExtractFileName(Dir) <> '' do
  begin
    if MatchText(ExtractFileName(Dir), FNames) and not StartsText(Dir + '\', Anchor) and not StartsText(Dir + '\', Root) then
      Exit(LowerCase(ExtractFileName(Dir)));
    Dir:= ExtractFileDir(Dir);
  end;
end;

{ True when the project file lists APath, or APath is an include file in the folder of a file it lists. }
function TOwnFilter.ListedByProject(const APath: string): Boolean;
begin
  Result:= MatchText(ExtractFileName(APath), FLib.Listed)
    or (SameText(ExtractFileExt(APath), '.inc') and MatchText(ExtractFilePath(APath), FLib.ListedDirs));
end;

{ The library root that holds APath, or ''. A root that also holds the project is no signal; a registry
  root yields to the project file listing the unit (COMMON on the IDE library path is still own). }
function TOwnFilter.LibraryRoot(const APath: string): string;
begin
  if not FLibLoaded then
  begin
    FLibLoaded:= True;
    if Assigned(FSetup.Libraries) then FLib:= FSetup.Libraries();
  end;
  var Anchor: string:= if FSetup.Own.Anchor = '' then '' else IncludeTrailingPathDelimiter(FullPath(FSetup.Own.Anchor));
  Result:= HoldingDir(APath, FLib.Declared);
  if (Result = '') and not ListedByProject(APath) then Result:= HoldingDir(APath, FLib.Registry);
  if (Result <> '') and StartsText(Result, Anchor) then Result:= '';
end;

{ The answer for a file a --fix run must not rewrite. }
function OutsideFixScope(out AWhere: string): TSkipReason;
begin
  AWhere:= 'outside the own roots (a --fix run writes only inside them)';
  Result:= srOutsideFixScope;
end;

{ The order is the contract (wiki page): explicit exclusion, explicit ownership, inferred signals, own. }
function TOwnFilter.Classify(const APath: string; out AWhere: string): TSkipReason;
var
  Excluded: string;
begin
  AWhere:= '';
  Excluded:= HoldingDir(APath, FSetup.Own.ExcludeRoots);
  if Excluded <> '' then
  begin
    AWhere:= 'excludeRoots ' + ExcludeTrailingPathDelimiter(Excluded);
    Exit(srExcludeRoots);
  end;
  { own_paths widens the REPORT only: the write scope stays the own roots (design decision 1) }
  if TLintConfig.MatchesAnyGlob(APath, FSetup.Cfg.OwnPaths) then
    Exit(if FSetup.FixRun and (HoldingDir(APath, FSetup.Own.Roots) = '') then OutsideFixScope(AWhere) else srOwn);
  Result:= ClassifyInferred(APath, AWhere);
  if Result = srOwn then Exit;
  { 2.10: a unit the program names with a path is its own, and so is the rest of that folder; --fix still writes only in the own roots }
  var Named: string:= NamedFolder(APath);
  if Named = '' then Exit;
  if FSetup.FixRun then Exit(OutsideFixScope(AWhere));
  FNamed.AddOrSetValue(APath, Named);
  AWhere:= '';
  Result:= srOwn;
end;

{ The entry of NamedFolders that is the folder of APath, '' when the program names no unit there or the project declares its ownRoots. }
function TOwnFilter.NamedFolder(const APath: string): string;
begin
  Result:= '';
  if FSetup.Own.Declared then Exit;
  var Dir: string:= ExtractFilePath(APath);
  if MatchText(Dir, FSetup.NamedFolders) then Result:= Dir;
end;

{ What the signals say about a file that nothing excludes or claims explicitly. }
function TOwnFilter.ClassifyInferred(const APath: string; out AWhere: string): TSkipReason;
var
  Vendored: string;
  Lib     : string;
begin
  AWhere:= '';
  Result:= srOwn;
  Vendored:= VendoredName(APath);
  if Vendored <> '' then
  begin
    AWhere:= Format('vendored folder ''%s''', [Vendored]);
    Exit(srVendoredFolder);
  end;
  if HoldingDir(APath, FSetup.Own.Roots) <> '' then Exit;
  Lib:= if FSetup.Own.Declared then '' else LibraryRoot(APath);
  if FSetup.Own.Declared then
  begin
    AWhere:= 'outside the declared ownRoots';
    Result:= srOutsideOwnRoots;
  end
  else if Lib <> '' then
  begin
    AWhere:= 'library path ' + ExcludeTrailingPathDelimiter(Lib);
    Result:= srLibraryPath;
  end
  else if FSetup.LoneProgram <> '' then
  begin
    AWhere:= Format('found over a search path only: %s has no .dproj and names no unit of this folder', [ExtractFileName(FSetup.LoneProgram)]);
    Result:= srOutsideProgramFolder;
  end
  else if FSetup.FixRun then Result:= OutsideFixScope(AWhere);
end;

function TOwnFilter.Judge(const AFilePath: string): TSkipReason;
begin
  Result:= srOwn;
  if AFilePath = '' then Exit;
  { --lint-third-party widens the REPORT only: a --fix run still never writes outside the own roots }
  if FSetup.ShowAll and not FSetup.FixRun then Exit;
  if FMemo.TryGetValue(AFilePath, Result) then Exit;
  { 1.67 COND-SEL: a conditional copy is library code with or without an anchor, wherever it lies. }
  if (Length(FSetup.Copies) > 0) and (MatchText(FullPath(AFilePath), FSetup.Copies) or MatchText(AFilePath, FSetup.Copies)) then
  begin
    FWhere.AddOrSetValue(AFilePath, 'conditional copy of a library unit (project_copies)');
    FMemo.Add(AFilePath, srLibraryPath);
    Exit(srLibraryPath);
  end;
  if not FSetup.Own.Active then Exit;
  var Where: string;
  if FSetup.ShowAll then
  begin
    Result:= srOwn;
    if HoldingDir(FullPath(AFilePath), FSetup.Own.Roots) = '' then Result:= OutsideFixScope(Where);
  end
  else Result:= Classify(FullPath(AFilePath), Where);
  FMemo.Add(AFilePath, Result);
  if Where <> '' then FWhere.AddOrSetValue(AFilePath, Where);
end;

function TOwnFilter.VendoredReason(const AFilePath: string): TSkipReason;
begin
  Result:= srOwn;
  if AFilePath = '' then Exit;
  var Full: string:= FullPath(AFilePath);
  { the inferred signals of Judge / Classify, in their order, but with no Own.Active gate: a folder index has no project }
  if (Length(FSetup.Copies) > 0) and (MatchText(Full, FSetup.Copies) or MatchText(AFilePath, FSetup.Copies)) then Exit(srLibraryPath);
  if TLintConfig.MatchesAnyGlob(Full, FSetup.Cfg.OwnPaths) then Exit;
  if NamedFolder(Full) <> '' then Exit;
  if VendoredName(Full) <> '' then Exit(srVendoredFolder);
  if HoldingDir(Full, FSetup.Own.Roots) <> '' then Exit;
  if not FSetup.Own.Declared and (LibraryRoot(Full) <> '') then Result:= srLibraryPath;
end;

function TOwnFilter.GroupText(const AFilePath: string; AReason: TSkipReason): string;
begin
  if not FWhere.TryGetValue(AFilePath, Result) then
    Result:= if AReason = srExcludePaths then 'exclude_paths' else REASON_CODES[AReason];
end;

procedure TOwnFilter.Bump(const AGroup: string; AReason: TSkipReason; AFiles, AFindings: Integer);
var
  C: TSkipCount;
begin
  if not FGroups.TryGetValue(AGroup, C) then C:= Default(TSkipCount);
  C.Reason:= AReason;
  Inc(C.Files, AFiles);
  Inc(C.Findings, AFindings);
  FGroups.AddOrSetValue(AGroup, C);
  if AReason = srExcludePaths then Exit;
  Inc(FFiles, AFiles);
  Inc(FFindings, AFindings);
end;

procedure TOwnFilter.NoteFile(const AFilePath: string; AReason: TSkipReason);
begin
  var Named: string;
  if AReason <> srOwn then Bump(GroupText(AFilePath, AReason), AReason, 1, 0)
  else if FNamed.TryGetValue(FullPath(AFilePath), Named) then
  begin
    var Files: Integer;
    if not FNamedFiles.TryGetValue(Named, Files) then Files:= 0;
    FNamedFiles.AddOrSetValue(Named, Files + 1);
  end
  else if FSetup.Own.Active and not FSetup.ShowAll and not FSetup.Own.Declared and (HoldingDir(FullPath(AFilePath), FSetup.Own.Roots) = '') then
    Inc(FKeptOutside);
end;

procedure TOwnFilter.NoteFinding(const AFilePath, ARuleId: string; AReason: TSkipReason);
var
  N: Integer;
begin
  if (AReason = srOwn) or (Assigned(FSetup.Counts) and not FSetup.Counts(ARuleId)) then Exit;
  Bump(GroupText(AFilePath, AReason), AReason, 0, 1);
  if AReason = srExcludePaths then Exit;
  if not FRules.TryGetValue(ARuleId, N) then N:= 0;
  FRules.AddOrSetValue(ARuleId, N + 1);
end;

function TOwnFilter.ConfigFile: string;
begin
  Result:= TPath.Combine(TPath.Combine(FSetup.Own.Anchor, DRAG_HOME_DIR), 'drag-lint-project.json');
end;

function TOwnFilter.Fault: string;
var
  Cfg : string;
  Text: string;
  JVal: TJSONValue;
begin
  if FFaultDone then Exit(FFault);
  FFaultDone:= True;
  FFault    := '';
  if (not FSetup.Own.Active) or FSetup.Own.Declared or (FSetup.Own.Error <> '') then Exit(FFault);
  Cfg:= ConfigFile;
  if not (TFile.Exists(Cfg) and TryReadText(Cfg, Text)) then Exit(FFault);
  JVal:= TJSONObject.ParseJSONValue(Text);
  try
    if JVal = nil then FFault:= 'is not valid JSON'
    else if JVal is not TJSONObject then FFault:= 'has a root that is not a JSON object';
  finally
    JVal.Free;
  end;
  Result:= FFault;
end;

function TOwnFilter.MalformedNote: string;
begin
  Result:= Fault;
  if Result <> '' then
    Result:= Format('lint-all: NOTE: %s is malformed (%s), so ownRoots defaulted to the project folder %s -- ' +
      'the report may be wider than the declaration you meant', [ConfigFile, Result, FSetup.Own.Anchor]);
end;

function TOwnFilter.MalformedRow: TJSONObject;
begin
  Result:= nil;
  if Fault = '' then Exit;
  Result:= TJSONObject.Create;
  Result.AddPair('rule', OWN_ROOTS_MALFORMED_ROW);
  Result.AddPair('severity', 'info');
  Result.AddPair('file_path', ConfigFile);
  for var Pos: string in ['start_line', 'start_col', 'end_line', 'end_col'] do Result.AddPair(Pos, TJSONNumber.Create(0));
  Result.AddPair('message', 'drag-lint-project.json is malformed (' + Fault + '); ownRoots defaulted to the project folder');
end;

function TOwnFilter.KeptOutside: Integer;
begin
  Result:= FKeptOutside;
end;

function TOwnFilter.KeptByName: TArray<TPair<string, Integer>>;
begin
  Result:= FNamedFiles.ToArray;
  TArray.Sort<TPair<string, Integer>>(Result, TComparer<TPair<string, Integer>>.Construct(
    function(const ALeft, ARight: TPair<string, Integer>): Integer
    begin
      Result:= CompareText(ALeft.Key, ARight.Key);
    end));
end;

function TOwnFilter.SortedGroups: TArray<string>;
begin
  Result:= FGroups.Keys.ToArray;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const L, R: string): Integer
    begin
      Result:= FGroups[R].Files - FGroups[L].Files;
      if Result = 0 then Result:= CompareText(L, R);
    end));
end;

function TOwnFilter.SortedRules: TArray<string>;
begin
  Result:= FRules.Keys.ToArray;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const L, R: string): Integer
    begin
      Result:= FRules[R] - FRules[L];
      if Result = 0 then Result:= CompareText(L, R);
    end));
end;

function TOwnFilter.SummaryLines: TArray<string>;
begin
  Result:= nil;
  if (FFiles > 0) or (FFindings > 0) then
    Result:= [Format('lint-all: third-party: %d file(s) not scanned, %d project-wide finding(s) dropped (per-file rules did not run there); ' +
      '--lint-third-party shows them', [FFiles, FFindings])];
  for var G: string in SortedGroups do
    Result:= Result + [Format('          %s: %d file(s), %d finding(s)', [G, FGroups[G].Files, FGroups[G].Findings])];
  if FRules.Count = 0 then Exit;
  var Named: string:= '';
  var Ids: TArray<string>:= SortedRules;
  for var I: Integer:= 0 to High(Ids) do
    if I < MAX_RULES_NAMED then
      Named:= Named + (if I = 0 then '' else ', ') + Format('%s %d', [Ids[I], FRules[Ids[I]]]);
  if Length(Ids) > MAX_RULES_NAMED then Named:= Named + Format(', + %d more rule(s)', [Length(Ids) - MAX_RULES_NAMED]);
  Result:= Result + ['          dropped by rule: ' + Named];
end;

function TOwnFilter.SummarySuffix: string;
begin
  Result:= if FFiles = 0 then '' else Format('; %d third-party file(s) skipped', [FFiles]);
end;

function TOwnFilter.JsonRow: TJSONObject;
begin
  Result:= nil;
  if (FFiles = 0) and (FFindings = 0) then Exit;
  Result:= TJSONObject.Create;
  Result.AddPair('rule', THIRD_PARTY_SKIPPED_ROW);
  Result.AddPair('severity', 'info');
  Result.AddPair('file_path', FSetup.Own.Anchor);
  for var Pos: string in ['start_line', 'start_col', 'end_line', 'end_col'] do Result.AddPair(Pos, TJSONNumber.Create(0));
  Result.AddPair('message', Format('%d third-party file(s) not scanned, %d project-wide finding(s) dropped; --lint-third-party shows them',
    [FFiles, FFindings]));
  Result.AddPair('files_skipped', TJSONNumber.Create(FFiles));
  Result.AddPair('findings_dropped', TJSONNumber.Create(FFindings));
  Result.AddPair('show_with', '--lint-third-party');
  var Reasons: TJSONArray:= TJSONArray.Create;
  Result.AddPair('reasons', Reasons);
  for var G: string in SortedGroups do
  begin
    var O: TJSONObject:= TJSONObject.Create;
    Reasons.AddElement(O);
    O.AddPair('reason', REASON_CODES[FGroups[G].Reason]);
    O.AddPair('where', G);
    O.AddPair('files', TJSONNumber.Create(FGroups[G].Files));
    O.AddPair('findings', TJSONNumber.Create(FGroups[G].Findings));
  end;
  var Rules: TJSONObject:= TJSONObject.Create;
  Result.AddPair('rules', Rules);
  for var R: string in SortedRules do Rules.AddPair(R, TJSONNumber.Create(FRules[R]));
end;

end.
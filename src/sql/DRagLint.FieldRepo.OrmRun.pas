unit DRagLint.FieldRepo.OrmRun;

(* drag-lint 1.66 -- lane ORMT2-B (ORM redo T10): the run manifest of the ORM generator verbs and repo restore --run.

  Every --apply of gen-orm, update-orm, gen-dataservice, upgrade-orm-headers and adopt-regions that writes at least one
  file records a RUN: <run dir>\<run id>\manifest.json plus files\<n>.before, the exact bytes of each file it is about
  to overwrite. The manifest is written BEFORE the first file, with the sha256 of the bytes each file will hold after
  the run (ApplyOrmChanges writes TEncoding.ASCII bytes of NewText, so they are known in advance).

  restore --run puts one run back: a file whose bytes are still the run's after-bytes gets its before-bytes back (or is
  deleted when the run created it); a file already back at its before-bytes is unchanged; a file changed since the run
  is REFUSED and left alone. The run folder is never deleted: restoring twice is harmless.

  The snapshots end in .before, never .pas, so no project and no *.pas glob picks them up (ORM redo rule 12). *)

interface

uses
  System.Classes,
  System.SysUtils,
  System.JSON,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.OrmPreserve;

const
  /// <summary>Default run folder name, beside the repository file.</summary>
  ORM_RUN_FOLDER = 'dl-orm-runs';
  /// <summary>File name of a run's manifest inside its run folder.</summary>
  ORM_RUN_MANIFEST = 'manifest.json';

type
  /// <summary>Raised when a run manifest cannot be found or read.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoPreserve.RunRepoPreserveVerb (DRagLint.CLI.RepoPreserve.pas) ?, DRagLint.FieldRepo.OrmRun.OrmRunPreserveInputs (DRagLint.FieldRepo.OrmRun.pas), DRagLint.FieldRepo.OrmRun.ReadRun (DRagLint.FieldRepo.OrmRun.pas), DRagLint.FieldRepo.OrmRun.ResolveOrmRunManifest (DRagLint.FieldRepo.OrmRun.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoPreserve, DRagLint.FieldRepo.OrmRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EOrmRunError = class(Exception);

  /// <summary>The run one ApplyOrmChangesRun recorded.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmRun.pas) ?, DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmRun.AddOrmRunLine (DRagLint.FieldRepo.OrmRun.pas) ?, DRagLint.FieldRepo.OrmRun.ApplyOrmChangesRun (DRagLint.FieldRepo.OrmRun.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DataServiceGen, DRagLint.FieldRepo.OrmAdopt, DRagLint.FieldRepo.OrmRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmRunInfo = record
    /// <summary>Run id (yyyymmdd-hhnnss-zzz-&lt;verb&gt;); '' when no run was recorded.</summary>
    Id: string;
    /// <summary>Full path of the manifest; '' when no run was recorded.</summary>
    Manifest: string;
    /// <summary>Files the run recorded.</summary>
    Files: Integer;
  end;

/// <summary>The default run folder of a repository: &lt;repository folder&gt;\dl-orm-runs.</summary>
/// <param name="pRepoPath">The repository file.</param>
/// <returns>The folder (not created).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.Repo.RepoOrmVerb (DRagLint.CLI.Repo.pas), DRagLint.CLI.Repo.RunRepoVerb (DRagLint.CLI.Repo.pas)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath</para>
/// <para>Returns: TPath.Combine(ExtractFilePath(ExpandFileName(pRepoPath)), ORM_RUN_FOLDER)</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRunDefaultDir(const pRepoPath: string): string;

/// <summary>Writes a plan like ApplyOrmChanges, first recording a run in pRunDir.</summary>
/// <param name="pChanges">The plan.</param>
/// <param name="pBackup">Passed to ApplyOrmChanges (.BCKn copies).</param>
/// <param name="pRunDir">Folder that receives the run folder; '' = record nothing (plain ApplyOrmChanges).</param>
/// <param name="pVerb">The sub-verb, recorded in the manifest and the run id.</param>
/// <param name="pRun">Receives the run; Id = '' when nothing was recorded (pRunDir '' or no file to write).</param>
/// <returns>Number of files written.</returns>
/// <remarks>
/// The manifest and every snapshot are on disk before the first unit is written.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: DateToISO8601, Default, DRagLint.Core.DirWalk.CreateFolderIfMissing, DRagLint.Core.Encoding.TSourceFile.ReadAllBytes, DRagLint.FieldRepo.OrmGen.ApplyOrmChanges, DRagLint.FieldRepo.OrmRun.NewRunId, DRagLint.FieldRepo.OrmRun.Sha256Hex, System.JSON.TJSONAncestor.Format/1, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0 (+9 more)</para>
/// <para>Returns: ApplyOrmChanges(pChanges, pBackup)</para>
/// <para>Mutates: pRun (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DirWalk.CreateFolderIfMissing"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllBytes"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.ApplyOrmChanges"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.NewRunId"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.Sha256Hex"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ApplyOrmChangesRun(const pChanges: TArray<TOrmFileChange>; pBackup: Boolean; const pRunDir, pVerb: string;
  out pRun: TOrmRunInfo): Integer;

/// <summary>Adds the line 'run &lt;id&gt;: manifest &lt;path&gt;' when a run was recorded.</summary>
/// <param name="pRun">The run ApplyOrmChangesRun returned.</param>
/// <param name="pOut">Receives the line; nothing when pRun.Id is ''.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: System.Classes.TStrings.Add, System.SysUtils.Format/2</para>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddOrmRunLine(const pRun: TOrmRunInfo; pOut: TStrings);

/// <summary>Adds "run": {"id", "manifest", "files"} to a JSON plan document when a run was recorded.</summary>
/// <param name="pRoot">The plan document (OrmPlanJson); owned by the caller.</param>
/// <param name="pRun">The run ApplyOrmChangesRun returned; nothing is added when its Id is ''.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.ReportPlan (DRagLint.FieldRepo.DataServiceGen.pas), DRagLint.FieldRepo.OrmAdopt.ReportAdoptPlan (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <seealso cref="System.JSON.TJSONNumber.Create"/>
/// <seealso cref="System.JSON.TJSONObject.AddPair"/>
/// <seealso cref="System.JSON.TJSONObject.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure AddOrmRunJson(pRoot: TJSONObject; const pRun: TOrmRunInfo);

/// <param name="pRun"><!-- drag-lint:auto type -->const string</param>
/// <param name="pRunDir">The run folder a bare id is looked up in; may be ''.</param>
/// <returns>The manifest path.</returns>
/// <exception cref="EOrmRunError">No manifest is found.</exception>
/// <summary>Finds the manifest of a run.</summary>/// <param name="pRun">A manifest file, a run folder, or a run id under pRunDir.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPreserve.RunManifest (DRagLint.CLI.RepoPreserve.pas)</para>
/// <para>Calls: System.SysUtils.Exception.Create/1, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExpandFileName</para>
/// <para>Returns: ExpandFileName(pRun); TPath.Combine(pRun, ORM_RUN_MANIFEST); ExpandFileName(Result); TPath.Combine(TPath.Combine(pRunDir, pRun), ORM_RUN_MANIFEST)</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveOrmRunManifest(const pRun, pRunDir: string): string;

/// <summary>The verify-preserve inputs of a run: each recorded file's snapshot against its current text.</summary>
/// <param name="pManifest">The manifest path.</param>
/// <returns>One input per recorded file (Name = its full path); a file the run created has no before.</returns>
/// <exception cref="EOrmRunError">The manifest cannot be read.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPreserve.Verify (DRagLint.CLI.RepoPreserve.pas)</para>
/// <para>Calls: Default, DRagLint.Core.Encoding.TSourceFile.ReadAllText/2, DRagLint.FieldRepo.OrmRun.LostFolder, DRagLint.FieldRepo.OrmRun.ReadRun, System.SysUtils.Exception.Create/1, System.SysUtils.TEncoding.GetANSI</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.LostFolder"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.ReadRun"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.TEncoding.GetANSI"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmRunPreserveInputs(const pManifest: string): TArray<TOrmPreserveInput>;

/// <summary>Plans (and with pApply performs) the restore of one run.</summary>
/// <param name="pManifest">The manifest path.</param>
/// <param name="pApply">True writes the before-bytes back and deletes the files the run created.</param>
/// <param name="pJson">True prints one JSON document: verb, run, apply, files[] (file, action, reason), summary.</param>
/// <param name="pOut">Receives the output; not cleared.</param>
/// <returns>0 done (a dry run lists REFUSED files and still returns 0); 1 = pApply and a file was REFUSED (the
/// others are restored).</returns>
/// <exception cref="EOrmRunError">The manifest cannot be read.</exception>
/// <remarks>
/// Text: one 'restore|delete|unchanged &lt;file&gt;' or 'REFUSED &lt;file&gt;: &lt;why&gt;' line per file,
/// then 'repo restore --run &lt;id&gt;: &lt;r&gt; restore, &lt;d&gt; delete, &lt;u&gt; unchanged, &lt;f&gt; refused;
/// dry run' (or '; applied').
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPreserve.RunRepoPreserveVerb (DRagLint.CLI.RepoPreserve.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmRun.PlanEntry, DRagLint.FieldRepo.OrmRun.ReadRun, FillChar, System.Classes.TStrings.Add, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONBool.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.Format/2</para>
/// <para>Returns: if pApply and (VCounts[raRefused] &gt; 0) then EXIT_REFUSED</para>
/// <para>Complexity: 11 (cyclomatic, outer body), 59 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.PlanEntry"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.ReadRun"/>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RestoreOrmRun(const pManifest: string; pApply, pJson: Boolean; pOut: TStrings): Integer;

implementation

uses
  DRagLint.Core.BackupFile,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.OrmFile,
  System.IOUtils,
  System.Hash,
  System.DateUtils,
  DRagLint.Core.DirWalk;

const
  FILES_FOLDER = 'files';
  SNAPSHOT_EXT = '.before';
  ID_STAMP = 'yyyymmdd"-"hhnnss"-"zzz';
  KEY_MANIFEST = 'manifest'; { 2.20: where the manifest was written }
  EXIT_DONE = 0;
  EXIT_REFUSED = 1;

type
  { one recorded file }
  TRunEntry = record
    FileName: string;
    Existed: Boolean;
    BeforeSha: string;
    AfterSha: string;
    Snapshot: string;
  end;

  TRestoreAction = (raRestore, raDelete, raUnchanged, raRefused);

function Sha256Hex(const pBytes: TBytes): string;
var
  VHash: THashSHA2;
begin
  VHash := THashSHA2.Create;
  VHash.Update(pBytes);
  Result := VHash.HashAsString.ToLower;
end;

function OrmRunDefaultDir(const pRepoPath: string): string;
begin
  Result := TPath.Combine(ExtractFilePath(ExpandFileName(pRepoPath)), ORM_RUN_FOLDER);
end;

{ a run folder name not yet used under pRunDir }
function NewRunId(const pRunDir, pVerb: string): string;
var
  VBase: string;
  N: Integer;
begin
  VBase := FormatDateTime(ID_STAMP, Now) + '-' + pVerb;
  Result := VBase;
  N := 1;
  while TDirectory.Exists(TPath.Combine(pRunDir, Result)) do
  begin
    Inc(N);
    Result := Format('%s-%d', [VBase, N]);
  end;
end;

function ApplyOrmChangesRun(const pChanges: TArray<TOrmFileChange>; pBackup: Boolean; const pRunDir, pVerb: string;
  out pRun: TOrmRunInfo): Integer;
var
  C: TOrmFileChange;
  VFolder: string;
  VFiles: TJSONArray;
  VRoot: TJSONObject;
  N: Integer;
begin
  pRun := Default(TOrmRunInfo);
  N := 0;
  for C in pChanges do
    if C.Kind <> ockUnchanged then
    begin
      { before the record of the run exists }
      CheckOrmFileName(C.FileName);
      Inc(N);
    end;
  if (pRunDir = '') or (N = 0) then
    Exit(ApplyOrmChanges(pChanges, pBackup));
  pRun.Id := NewRunId(pRunDir, pVerb);
  VFolder := TPath.Combine(pRunDir, pRun.Id);
  CreateFolderIfMissing(TPath.Combine(VFolder, FILES_FOLDER));
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('run', pRun.Id);
    VRoot.AddPair('verb', pVerb);
    VRoot.AddPair(KEY_MANIFEST, ExpandFileName(TPath.Combine(VFolder, ORM_RUN_MANIFEST)));
    VRoot.AddPair('created_utc', DateToISO8601(TTimeZone.Local.ToUniversalTime(Now)));
    VFiles := TJSONArray.Create;
    VRoot.AddPair('files', VFiles);
    N := 0;
    for C in pChanges do
    begin
      if C.Kind = ockUnchanged then
        Continue;
      Inc(N);
      var VEntry: TJSONObject := TJSONObject.Create;
      VFiles.AddElement(VEntry);
      var VExisted: Boolean := TFile.Exists(C.FileName);
      VEntry.AddPair('file', ExpandFileName(C.FileName));
      VEntry.AddPair('existed', TJSONBool.Create(VExisted));
      if VExisted then
      begin
        var VBytes: TBytes := TSourceFile.ReadAllBytes(C.FileName);
        var VSnap: string := TPath.Combine(FILES_FOLDER, IntToStr(N) + SNAPSHOT_EXT);
        TFile.WriteAllBytes(TPath.Combine(VFolder, VSnap), VBytes);
        VEntry.AddPair('before_sha256', Sha256Hex(VBytes));
        VEntry.AddPair('snapshot', VSnap);
      end
      else
      begin
        VEntry.AddPair('before_sha256', '');
        VEntry.AddPair('snapshot', '');
      end;
      VEntry.AddPair('after_sha256', Sha256Hex(TEncoding.ASCII.GetBytes(C.NewText)));
    end;
    pRun.Manifest := TPath.Combine(VFolder, ORM_RUN_MANIFEST);
    pRun.Files := N;
    TFile.WriteAllBytes(pRun.Manifest, TEncoding.UTF8.GetBytes(VRoot.Format)); { 2.10: UTF-8 without a mark; ASCII lost letters of a path }
  finally
    VRoot.Free;
  end;
  Result := ApplyOrmChanges(pChanges, pBackup);
end;

procedure AddOrmRunLine(const pRun: TOrmRunInfo; pOut: TStrings);
begin
  if pRun.Id <> '' then
    pOut.Add(Format('run %s: manifest %s', [pRun.Id, pRun.Manifest]));
end;

procedure AddOrmRunJson(pRoot: TJSONObject; const pRun: TOrmRunInfo);
begin
  if pRun.Id = '' then
    Exit;
  var VRun: TJSONObject := TJSONObject.Create;
  pRoot.AddPair('run', VRun);
  VRun.AddPair('id', pRun.Id);
  VRun.AddPair('manifest', pRun.Manifest);
  VRun.AddPair('files', TJSONNumber.Create(pRun.Files));
end;

function ResolveOrmRunManifest(const pRun, pRunDir: string): string;
begin  if pRun = '' then
    raise EOrmRunError.Create('give --run <run id | run folder | manifest file>');
  if TFile.Exists(pRun) then
    Exit(ExpandFileName(pRun));
  Result := TPath.Combine(pRun, ORM_RUN_MANIFEST);
  if TFile.Exists(Result) then
    Exit(ExpandFileName(Result));
  if pRunDir <> '' then
  begin
    Result := TPath.Combine(TPath.Combine(pRunDir, pRun), ORM_RUN_MANIFEST);
    if TFile.Exists(Result) then
      Exit(ExpandFileName(Result));
  end;
  raise EOrmRunError.CreateFmt('no run manifest for "%s" (looked in %s)', [pRun, if pRunDir = '' then '(no run folder)' else pRunDir]);
end;

{ the entries of a manifest, and its run id }
function ReadRun(const pManifest: string; out pId, pWrittenAs: string): TArray<TRunEntry>;
var
  VValue: TJSONValue;
  VFiles: TJSONArray;
  VItem: TJSONValue;
  VEntry: TRunEntry;
begin
  Result := [];
  VValue := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(TFile.ReadAllBytes(pManifest)));
  try
    if (VValue is not TJSONObject) or not TJSONObject(VValue).TryGetValue<TJSONArray>('files', VFiles) then
      raise EOrmRunError.CreateFmt('%s is not a run manifest', [pManifest]);
    pId := TJSONObject(VValue).GetValue<string>('run', '');
    pWrittenAs := TJSONObject(VValue).GetValue<string>(KEY_MANIFEST, '');
    for VItem in VFiles do
    begin
      VEntry.FileName := VItem.GetValue<string>('file', '');
      VEntry.Existed := VItem.GetValue<Boolean>('existed', False);
      VEntry.BeforeSha := VItem.GetValue<string>('before_sha256', '');
      VEntry.AfterSha := VItem.GetValue<string>('after_sha256', '');
      VEntry.Snapshot := VItem.GetValue<string>('snapshot', '');
      if VEntry.Snapshot <> '' then
        VEntry.Snapshot := TPath.Combine(ExtractFilePath(pManifest), VEntry.Snapshot);
      Result := Result + [VEntry];
    end;
  finally
    VValue.Free;
  end;
end;

const
  E_LOST_LETTERS = 'the manifest names a folder that does not exist (moved, deleted, or its name has letters outside ASCII: ' +
    'drag-lint 2.9 or older wrote ? or a similar letter for them)';

{ '' = the folder of the entry exists; else why its file cannot be found }
function LostFolder(const pEntry: TRunEntry): string;
begin
  Result := if TDirectory.Exists(ExtractFileDir(pEntry.FileName)) then '' else E_LOST_LETTERS;
end;

function OrmRunPreserveInputs(const pManifest: string): TArray<TOrmPreserveInput>;
var
  VEntry: TRunEntry;
  VItem: TOrmPreserveInput;
  VId, VWrittenAs: string;
begin
  Result := [];
  for VEntry in ReadRun(pManifest, VId, VWrittenAs) do
  begin
    if LostFolder(VEntry) <> '' then
      raise EOrmRunError.Create(VEntry.FileName + ': ' + LostFolder(VEntry));
    VItem := Default(TOrmPreserveInput);
    VItem.Name := VEntry.FileName;
    VItem.HasBefore := VEntry.Existed and TFile.Exists(VEntry.Snapshot);
    VItem.HasAfter := TFile.Exists(VEntry.FileName);
    if VItem.HasBefore then
      VItem.Before := TFile.ReadAllText(VEntry.Snapshot, TSourcePage.Machine);
    if VItem.HasAfter then
      VItem.After := TSourceFile.ReadAllText(VEntry.FileName, TSourcePage.Machine);
    Result := Result + [VItem];
  end;
end;

{ 2.20: the manifest holds full paths. In a copied or moved folder they lead to the files of the first one: refused as a whole. }
procedure CheckPlace(const pManifest, pWrittenAs: string; const pEntries: TArray<TRunEntry>);
var
  VFiles: TArray<TRecordedFile>;
  VFile: TRecordedFile;
  VEntry: TRunEntry;
  VHome, VBefore: string;
begin
  VFiles := [];
  for VEntry in pEntries do
  begin
    VFile.Path := VEntry.FileName;
    VFile.Sha256 := VEntry.AfterSha;
    VFiles := VFiles + [VFile];
  end;
  { <home>\dl-orm-runs\<run id>\manifest.json }
  VHome := ExtractFileDir(ExtractFileDir(ExpandFileName(pManifest)));
  if SameText(ExtractFileName(VHome), ORM_RUN_FOLDER) then
    VHome := ExtractFileDir(VHome);
  if (VFiles <> nil) and not RecordInPlace(pManifest, pWrittenAs, VHome, VFiles, VBefore) then
    raise EOrmRunError.CreateFmt('%s is a copy, or its folder was moved%s. It names the files of the first place, for example %s: take the run back there. ' +
      'The old content of each file is in the folder %s beside it. Nothing was written', [pManifest, if pWrittenAs <> '' then ' (it was written as ' + pWrittenAs + ')'
      else if VBefore <> '' then ' from ' + VBefore else '', VFiles[0].Path, FILES_FOLDER]);
end;

{ what restore does with one entry, and why when it refuses }
function PlanEntry(const pEntry: TRunEntry; out pReason: string): TRestoreAction;
var
  VCurrent, VBack: string;
begin
  pReason := LostFolder(pEntry);
  if pReason <> '' then
    Exit(raRefused);
  VCurrent := if TFile.Exists(pEntry.FileName) then Sha256Hex(TSourceFile.ReadAllBytes(pEntry.FileName)) else '';
  { the bytes the file has once restored: the before-bytes, or none for a file the run created }
  VBack := if pEntry.Existed then pEntry.BeforeSha else '';
  if VCurrent = VBack then
    Result := raUnchanged
  else if VCurrent <> pEntry.AfterSha then
  begin
    Result := raRefused;
    pReason := if VCurrent = '' then 'deleted since the run'
      else if pEntry.Existed then 'changed since the run' else 'changed since the run (the run created it)';
  end
  else if not pEntry.Existed then
    Result := raDelete
  else if TFile.Exists(pEntry.Snapshot) and (Sha256Hex(TFile.ReadAllBytes(pEntry.Snapshot)) = pEntry.BeforeSha) then
    Result := raRestore
  else
  begin
    Result := raRefused;
    pReason := 'the snapshot is missing or damaged';
  end;
end;

function RestoreOrmRun(const pManifest: string; pApply, pJson: Boolean; pOut: TStrings): Integer;
const
  ACTION_WORD: array [TRestoreAction] of string = ('restore', 'delete', 'unchanged', 'refused');
var
  VEntries: TArray<TRunEntry>;
  VEntry: TRunEntry;
  VId, VReason, VWrittenAs: string;
  VAction: TRestoreAction;
  VCounts: array [TRestoreAction] of Integer;
  VJsonFiles: TJSONArray;
  VRoot: TJSONObject;
begin
  VEntries := ReadRun(pManifest, VId, VWrittenAs);
  CheckPlace(pManifest, VWrittenAs, VEntries);
  FillChar(VCounts, SizeOf(VCounts), 0);
  VRoot := TJSONObject.Create;
  try
    VJsonFiles := TJSONArray.Create;
    for VEntry in VEntries do
    begin
      VAction := PlanEntry(VEntry, VReason);
      Inc(VCounts[VAction]);
      if pApply then
        case VAction of
          raRestore:
            TFile.WriteAllBytes(VEntry.FileName, TFile.ReadAllBytes(VEntry.Snapshot));
          raDelete:
            TFile.Delete(VEntry.FileName);
        end;
      if not pJson then
        pOut.Add(if VAction = raRefused then Format('REFUSED %s: %s', [VEntry.FileName, VReason])
          else ACTION_WORD[VAction] + ' ' + VEntry.FileName);
      var VFile: TJSONObject := TJSONObject.Create;
      VJsonFiles.AddElement(VFile);
      VFile.AddPair('file', VEntry.FileName);
      VFile.AddPair('action', ACTION_WORD[VAction]);
      VFile.AddPair('reason', VReason);
    end;
    Result := if pApply and (VCounts[raRefused] > 0) then EXIT_REFUSED else EXIT_DONE;
    if pJson then
    begin
      VRoot.AddPair('verb', 'restore');
      VRoot.AddPair('run', VId);
      VRoot.AddPair('apply', TJSONBool.Create(pApply));
      VRoot.AddPair('files', VJsonFiles);
      VJsonFiles := nil;
      var VSummary: TJSONObject := TJSONObject.Create;
      VRoot.AddPair('summary', VSummary);
      for VAction := Low(TRestoreAction) to High(TRestoreAction) do
        VSummary.AddPair(ACTION_WORD[VAction], TJSONNumber.Create(VCounts[VAction]));
      pOut.Add(VRoot.ToJSON);
    end
    else
      pOut.Add(Format('repo restore --run %s: %d restore, %d delete, %d unchanged, %d refused; %s',
        [VId, VCounts[raRestore], VCounts[raDelete], VCounts[raUnchanged], VCounts[raRefused],
         if pApply then 'applied' else 'dry run']));
    VJsonFiles.Free;
  finally
    VRoot.Free;
  end;
end;

end.

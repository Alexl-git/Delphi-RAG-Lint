unit DRagLint.Charts.Snapshot;

{ The snapshot folder of Compare (spec F1, F2, S3b): where saved answers live, what
  they are called, and the retention of the 'auto' subfolder. Pure file-system work;
  no VCL. The folder comes from the project's own declaration so it follows the
  ownRoots convention (one anchor, one _D-RAG\drag-lint-project.json). }

interface

const
  /// <summary>The extension of a report snapshot.</summary>
  SNAPSHOT_EXT_REPORT = '.txt';
  /// <summary>The extension of a forms-CSV snapshot, so DetectFormat sees a forms CSV.</summary>
  SNAPSHOT_EXT_FORMS = '.csv';
  /// <summary>The extension of a chart snapshot (its DOT text), so DetectFormat sees a chart (R18).</summary>
  SNAPSHOT_EXT_GRAPH = '.dot';

/// <summary>Where a project's snapshots are kept (F1).</summary>
/// <param name="pProjectFile">The .dproj; its folder is the anchor when pDbPath says
/// none.</param>
/// <param name="pDbPath">The project's index database, or ''. A DB inside a _D-RAG
/// folder names the anchor (DRagLint.Project.OwnRoots.AnchorDirForDb).</param>
/// <returns>The folder, no trailing separator: the "reportsDir" key of
/// &lt;anchor&gt;\_D-RAG\drag-lint-project.json (absolute, or relative to that _D-RAG
/// folder, like ownRoots), else &lt;anchor&gt;\drag-lint-reports.</returns>
/// <remarks>
/// A missing, malformed or empty declaration falls back to the default; it
/// never raises. Does not create the folder. Pure apart from reading the JSON.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Compare.SnapshotDirFor (DRagLint.Charts.Compare.pas), DRagLint.CLI.Compare.CompareIsSnapshotOnly (DRagLint.CLI.Compare.pas), DRagLint.CLI.Compare.CompareTakeSnapshot (DRagLint.CLI.Compare.pas), DRagLint.CLI.MigrateReports.ParseOptions (DRagLint.CLI.MigrateReports.pas)</para>
/// <para>Calls: DRagLint.Charts.Snapshot.ReadReportsDirKey, DRagLint.Project.OwnRoots.AnchorDirForDb, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFileDir, System.SysUtils.StringReplace</para>
/// <para>Returns: TPath.Combine(Anchor, DEFAULT_DIR)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Snapshot.ReadReportsDirKey"/>
/// <seealso cref="DRagLint.Project.OwnRoots.AnchorDirForDb"/>
/// <seealso cref="System.SysUtils.ExcludeTrailingPathDelimiter"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.ExtractFileDir"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveSnapshotDir(const pProjectFile, pDbPath: string): string;

/// <summary>Makes a report target safe for a file name.</summary>
/// <param name="pTarget">The target, e.g. 'OPERAT.NAME' or 'A -> B'.</param>
/// <returns>pTarget with every character outside [A-Za-z0-9_.-] replaced by '_'
/// ('A -> B' gives 'A_-__B').</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Snapshot.NamePrefix (DRagLint.Charts.Snapshot.pas), DRagLint.CLI.Compare.CompareHtmlPath (DRagLint.CLI.Compare.pas), DRagLint.CLI.Compare.CompareShowPage (DRagLint.CLI.Compare.pas)</para>
/// <para>Calls: System.SysUtils.CharInSet/2, System.SysUtils.TStringHelper.ToCharArray/0</para>
/// <para>Returns: string.Create(Chars)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="System.SysUtils.CharInSet"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToCharArray"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SanitiseTargetForFileName(const pTarget: string): string;

/// <summary>The F2 name of a snapshot.</summary>
/// <param name="pQuestion">Question id, e.g. 'who-writes'.</param>
/// <param name="pTarget">The target (sanitised here).</param>
/// <param name="pWhen">When the question was asked.</param>
/// <param name="pExt">The extension, dot included: SNAPSHOT_EXT_REPORT for a report,
/// SNAPSHOT_EXT_FORMS for a forms CSV, SNAPSHOT_EXT_GRAPH for a chart's DOT text.</param>
/// <returns>'&lt;question&gt;--&lt;target&gt;--&lt;yyyymmdd-hhmm&gt;&lt;pExt&gt;', with a
/// 24-hour clock whatever the regional settings.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Snapshot.SaveSnapshot (DRagLint.Charts.Snapshot.pas)</para>
/// <para>Calls: DRagLint.Charts.Snapshot.NamePrefix, System.SysUtils.FormatDateTime/2</para>
/// <para>Returns: NamePrefix(pQuestion, pTarget) + FormatDateTime(STAMP_FORMAT, pWhen) + pExt</para>
/// <seealso cref="DRagLint.Charts.Snapshot.NamePrefix"/>
/// <seealso cref="System.SysUtils.FormatDateTime"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SnapshotFileName(const pQuestion, pTarget: string; pWhen: TDateTime;
  const pExt: string = SNAPSHOT_EXT_REPORT): string;

/// <summary>Saves an answer as a snapshot file.</summary>
/// <param name="pDir">The snapshot folder (ResolveSnapshotDir).</param>
/// <param name="pAuto">True saves under &lt;pDir&gt;\auto and prunes that routine's
/// snapshots to 20.</param>
/// <param name="pQuestion">Question id.</param>
/// <param name="pTarget">Target.</param>
/// <param name="pPlainText">The answer in plain form, full header included.</param>
/// <param name="pWhen">When the question was asked.</param>
/// <param name="pPath">The file written; '' when the result is False.</param>
/// <param name="pExt">The file extension (SnapshotFileName); retention for pAuto only
/// counts files with this extension.</param>
/// <returns>False when the folder or file cannot be written.</returns>
/// <remarks>
/// Written as UTF-8 without BOM with CRLF line ends. A second snapshot of the
/// same question and target in the same minute replaces the first. Creates the folder. For pAuto, returns False (pPath '') when the 20-snapshot retention immediately removed the new file because 20 newer ones exist; the file is then gone.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Compare.ApplySideEffects (DRagLint.Charts.Compare.pas), DRagLint.CLI.Compare.CompareTakeSnapshot (DRagLint.CLI.Compare.pas)</para>
/// <para>Calls: DRagLint.Charts.Snapshot.PruneAutoSnapshots, DRagLint.Charts.Snapshot.SnapshotFileName, System.SysUtils.ForceDirectories, System.SysUtils.StringReplace, System.SysUtils.TUTF8Encoding.Create/1</para>
/// <para>Returns: False; True</para>
/// <para>Catches: Exception (swallowed)</para>
/// <para>Mutates: pPath (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Snapshot.PruneAutoSnapshots"/>
/// <seealso cref="DRagLint.Charts.Snapshot.SnapshotFileName"/>
/// <seealso cref="System.SysUtils.ForceDirectories"/>
/// <seealso cref="System.SysUtils.StringReplace"/>
/// <seealso cref="System.SysUtils.TUTF8Encoding.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SaveSnapshot(const pDir: string; pAuto: Boolean; const pQuestion, pTarget, pPlainText: string;
  pWhen: TDateTime; out pPath: string; const pExt: string = SNAPSHOT_EXT_REPORT): Boolean;

/// <summary>Keeps the newest snapshots of one routine and deletes the rest (S3b).</summary>
/// <param name="pAutoDir">The auto folder itself.</param>
/// <param name="pQuestion">Question id.</param>
/// <param name="pTarget">Target (sanitised here).</param>
/// <param name="pKeep">How many to keep; default 20. 0 removes every snapshot of the routine; a negative value is treated as 0 and never raises.</param>
/// <param name="pExt">Only files with this extension count.</param>
/// <remarks>
/// Only files named exactly '&lt;question&gt;--&lt;target&gt;--&lt;stamp&gt;&lt;pExt&gt;'
/// with a digit stamp count, so another target that merely shares the prefix is never
/// touched. Ordered by the stamp in the name, never by file time; oldest removed first.
/// A file that cannot be deleted is skipped.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Snapshot.SaveSnapshot (DRagLint.Charts.Snapshot.pas)</para>
/// <para>Calls: DRagLint.Charts.Snapshot.StampedFiles, System.Math.Max/2, System.SysUtils.DeleteFile</para>
/// <seealso cref="DRagLint.Charts.Snapshot.StampedFiles"/>
/// <seealso cref="System.Math.Max"/>
/// <seealso cref="System.SysUtils.DeleteFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PruneAutoSnapshots(const pAutoDir, pQuestion, pTarget: string; pKeep: Integer = 20;
  const pExt: string = SNAPSHOT_EXT_REPORT);

/// <summary>The newest auto snapshot of one routine, whatever its format.</summary>
/// <param name="pAutoDir">The auto folder itself.</param>
/// <param name="pQuestion">Question id.</param>
/// <param name="pTarget">Target (sanitised here).</param>
/// <returns>Full path of the snapshot with the greatest stamp across SNAPSHOT_EXT_REPORT,
/// SNAPSHOT_EXT_GRAPH and SNAPSHOT_EXT_FORMS files, or '' when none. On equal stamps the
/// report wins, then the graph, then the forms CSV.</returns>
/// <remarks>
/// Compare saves an auto snapshot with the extension its format is detected by
/// (R18), so the auto lookup must see all three.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.Compare.LoadAutoSnapshotSide (DRagLint.Charts.Compare.pas), DRagLint.CLI.Compare.CompareIsSnapshotOnly (DRagLint.CLI.Compare.pas)</para>
/// <para>Calls: DRagLint.Charts.Snapshot.StampedFiles, System.SysUtils.CompareStr/2</para>
/// <para>Returns: ''; Files[0].Value</para>
/// <seealso cref="DRagLint.Charts.Snapshot.StampedFiles"/>
/// <seealso cref="System.SysUtils.CompareStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LatestAutoSnapshotAnyFormat(const pAutoDir, pQuestion, pTarget: string): string;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Generics.Collections,
  System.Generics.Defaults, System.Math, DRagLint.Core.Model, DRagLint.Project.OwnRoots; // dl:unit DRagLint.Core.Model accepted -- DRAG_HOME_DIR: the _D-RAG folder name travels with the model that defines the index layout

const
  DEFAULT_DIR = 'drag-lint-reports';
  AUTO_DIR = 'auto';
  PROJECT_JSON = 'drag-lint-project.json';
  KEY_REPORTS_DIR = 'reportsDir';
  PART_SEPARATOR = '--';
  STAMP_FORMAT = 'yyyymmdd-hhnn';
  STAMP_LEN = 13;
  STAMP_DASH = 9;
  REPLACEMENT = '_';

function ReadReportsDirKey(const pJsonPath: string): string;
begin
  Result:= '';
  if not TFile.Exists(pJsonPath) then
    Exit;
  try
    var Val:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pJsonPath));
    try
      if Val is TJSONObject then
      begin
        // PS trap handled: a missing JSON property reads $null there; GetValue is nil here.
        var V:= TJSONObject(Val).GetValue(KEY_REPORTS_DIR);
        if V is TJSONString then
          Result:= V.Value.Trim;
      end;
    finally
      Val.Free;
    end;
  except
    on Exception do Result:= '';
  end;
end;

function ResolveSnapshotDir(const pProjectFile, pDbPath: string): string;
begin
  var Anchor:= AnchorDirForDb(pDbPath);
  if Anchor = '' then
    Anchor:= ExtractFileDir(ExpandFileName(pProjectFile));
  var HomeDir:= TPath.Combine(Anchor, DRAG_HOME_DIR);
  var Key:= ReadReportsDirKey(TPath.Combine(HomeDir, PROJECT_JSON));
  if Key = '' then
    Exit(TPath.Combine(Anchor, DEFAULT_DIR));
  Key:= StringReplace(Key, '/', '\', [rfReplaceAll]);
  Result:= ExcludeTrailingPathDelimiter(
    TPath.GetFullPath(if TPath.IsRelativePath(Key) then TPath.Combine(HomeDir, Key) else Key));
end;

function SanitiseTargetForFileName(const pTarget: string): string;
begin
  var Chars:= pTarget.ToCharArray;
  for var I:= 0 to High(Chars) do
    if not CharInSet(Chars[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '-']) then
      Chars[I]:= REPLACEMENT;
  Result:= string.Create(Chars);
end;

function NamePrefix(const pQuestion, pTarget: string): string;
begin
  Result:= SanitiseTargetForFileName(pQuestion) + PART_SEPARATOR
    + SanitiseTargetForFileName(pTarget) + PART_SEPARATOR;
end;

function SnapshotFileName(const pQuestion, pTarget: string; pWhen: TDateTime; const pExt: string): string;
begin
  Result:= NamePrefix(pQuestion, pTarget) + FormatDateTime(STAMP_FORMAT, pWhen) + pExt;
end;

function StampOf(const pFileName, pPrefix, pExt: string): string;
begin
  Result:= '';
  if not pFileName.StartsWith(pPrefix, True) or not pFileName.EndsWith(pExt, True) then
    Exit;
  var Stamp:= Copy(pFileName, Length(pPrefix) + 1, Length(pFileName) - Length(pPrefix) - Length(pExt));
  if Length(Stamp) <> STAMP_LEN then
    Exit;
  for var I:= 1 to STAMP_LEN do
    if (I = STAMP_DASH) and (Stamp[I] <> '-') then
      Exit
    else if (I <> STAMP_DASH) and not CharInSet(Stamp[I], ['0'..'9']) then
      Exit;
  Result:= Stamp;
end;

{ The routine's snapshots as stamp/path pairs, newest first. }
function StampedFiles(const pAutoDir, pQuestion, pTarget, pExt: string): TArray<TPair<string, string>>;
begin
  var List:= TList<TPair<string, string>>.Create;
  try
    if TDirectory.Exists(pAutoDir) then
    begin
      var Prefix:= NamePrefix(pQuestion, pTarget);
      for var Path in TDirectory.GetFiles(pAutoDir, '*' + pExt) do
      begin
        var Stamp:= StampOf(ExtractFileName(Path), Prefix, pExt);
        if Stamp <> '' then
          List.Add(TPair<string, string>.Create(Stamp, Path));
      end;
    end;
    // The stamp is digits and one dash: ordinal order is chronological order.
    List.Sort(TComparer<TPair<string, string>>.Construct(
      function(const pA, pB: TPair<string, string>): Integer
      begin
        Result:= CompareStr(pB.Key, pA.Key);
      end));
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end;

procedure PruneAutoSnapshots(const pAutoDir, pQuestion, pTarget: string; pKeep: Integer; const pExt: string);
begin
  var Files:= StampedFiles(pAutoDir, pQuestion, pTarget, pExt);
  for var I:= Max(0, pKeep) to High(Files) do
    DeleteFile(Files[I].Value); // False (locked file) is fine: the next prune retries it  // dl:ok ignored-must-use-result@fae6 -- REVIEWED SLZ-S11 2026-11-22: best-effort: a failed ForceDirectories surfaces at the next file write with the path; a failed DeleteFile of a temp/pruned file is retried or harmless
end;

function LatestAutoSnapshotAnyFormat(const pAutoDir, pQuestion, pTarget: string): string;
begin
  Result:= '';
  var BestStamp:= '';
  for var Ext in [SNAPSHOT_EXT_REPORT, SNAPSHOT_EXT_GRAPH, SNAPSHOT_EXT_FORMS] do
  begin
    var Files:= StampedFiles(pAutoDir, pQuestion, pTarget, Ext);
    // Strictly greater: on a tie the extension listed first keeps it.
    if (Length(Files) > 0) and (CompareStr(Files[0].Key, BestStamp) > 0) then
    begin
      BestStamp:= Files[0].Key;
      Result:= Files[0].Value;
    end;
  end;
end;

function SaveSnapshot(const pDir: string; pAuto: Boolean; const pQuestion, pTarget, pPlainText: string; // dl:ok too-many-parameters@d880 -- the 8th is pExt, a defaulted extension added for R18 so every existing caller keeps its call; a record would break them all
  pWhen: TDateTime; out pPath: string; const pExt: string): Boolean;
const
  AUTO_KEEP = 20;
begin
  pPath:= '';
  Result:= False;
  var Dir:= if pAuto then TPath.Combine(pDir, AUTO_DIR) else pDir;
  try
    ForceDirectories(Dir);  // dl:ok ignored-must-use-result@d24c -- REVIEWED SLZ-S11 2026-11-22: best-effort: a failed ForceDirectories surfaces at the next file write with the path; a failed DeleteFile of a temp/pruned file is retried or harmless
    var Text:= StringReplace(pPlainText, #13#10, #10, [rfReplaceAll]);
    Text:= StringReplace(Text, #13, #10, [rfReplaceAll]);
    Text:= StringReplace(Text, #10, #13#10, [rfReplaceAll]);
    var Path:= TPath.Combine(Dir, SnapshotFileName(pQuestion, pTarget, pWhen, pExt));
    var Enc:= TUTF8Encoding.Create(False);
    try
      TFile.WriteAllText(Path, Text, Enc);
    finally
      Enc.Free;
    end;
    pPath:= Path;
    if pAuto then
    begin
      PruneAutoSnapshots(Dir, pQuestion, pTarget, AUTO_KEEP, pExt);
      // pWhen older than the newest 20: retention removed the file just written.
      if not TFile.Exists(Path) then
      begin
        pPath:= '';
        Exit;
      end;
    end;
    Result:= True;
  except
    on Exception do
    begin
      pPath:= '';
      Result:= False;
    end;
  end;
end;

end.

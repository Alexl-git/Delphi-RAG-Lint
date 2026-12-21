unit DRagLint.Lint.Baseline;

interface

uses
  System.SysUtils, System.JSON, System.IOUtils, System.Hash,
  System.Generics.Collections, DRagLint.Core.Model;

const
  /// <summary>The baseline file version TBaseline.Write writes: portable fingerprints (path relative to the root).</summary>
  BASELINE_VERSION = 2;

type
  /// <summary>What TBaseline.Load read from a baseline file beside the fingerprints.</summary>
  TBaselineInfo = record
    /// <summary>The file's version; 1 when the file names none.</summary>
    Version: Integer;
    /// <summary>Version 2: the full path of the root the fingerprints were made against; '' in version 1.</summary>
    Root: string;
  end;

  /// <summary>Line-shift-stable baseline: fingerprints findings by rule id +
  /// normalized path + a hash of the finding's (trimmed) source-line CONTENT, so
  /// inserting or removing unrelated lines does not invalidate a baselined
  /// finding. Used to report only NEW findings on a legacy codebase.</summary>
  /// <remarks>
  /// Two fingerprint versions. Version 1 (written before 1.72) hashes the FULL path, so it holds for one folder
  /// on one machine. Version 2 hashes the path relative to a root (RootFor: the repository, else the project
  /// folder), so every checkout agrees. Version 2 is written; both are read.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: [drag-lint]DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas), [drag-lint]DRagLint.CLI.FingerprintRoot (DRagLint.CLI.pas) ?, [drag-lint]DRagLint.CLI.TeamExport.BundleFindings (DRagLint.CLI.TeamExport.pas), [drag-lint]DRagLint.CLI.TeamExport.FingerprintTexts (DRagLint.CLI.TeamExport.pas)</para>
  /// <para>Used in units: [drag-lint]DRagLint.CLI, [drag-lint]DRagLint.CLI.TeamExport</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TBaseline = class
  strict private
    /// <summary>Canonical file path: backslash-normalized, expanded against the current directory, lowercased.
    /// The spelling typed (relative or full) does not change the fingerprint; a path that is already absolute
    /// is unchanged, so every baseline written before 1.59 keeps matching; one written with a RELATIVE path
    /// is matched through LegacyNormPath (Filter).</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: if APath = '' then ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintOf (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.FingerprintsWith (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.PortablePath (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.LowerCase/1, System.SysUtils.StringReplace</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.ExpandFileName"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NormPath(const APath: string): string; static;
    /// <summary>The path spelling of a baseline written before 1.59: backslash-normalized and lowercased,
    /// NOT expanded -- a relative path stays relative (REV-159 S5).</summary>
    /// <param name="APath">The finding's file path as the engine reports it.</param>
    /// <returns>The lowercased path as typed.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintsWith (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.StringReplace</para>
    /// <para>Returns: LowerCase(StringReplace(APath, '/', '\', [rfReplaceAll]))</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="System.SysUtils.StringReplace"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function LegacyNormPath(const APath: string): string; static;
    /// <summary>FingerprintsOf with the path spelling chosen: ALegacy = True hashes LegacyNormPath (the
    /// pre-1.59 recipe), False hashes NormPath.</summary>
    /// <param name="AFindings">The findings to fingerprint, in output order.</param>
    /// <param name="ALineTexts">The trimmed source line of each finding.</param>
    /// <param name="ALegacy">True for the pre-1.59 path spelling.</param>
    /// <returns>One fingerprint per finding, in the same order.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.KeptIndexes/5 (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.LegacyNormPath, DRagLint.Lint.Baseline.TBaseline.NormPath, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.LegacyNormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FingerprintsWith(const AFindings: TArray<TLintFinding>; const ALineTexts: TArray<string>;
      ALegacy: Boolean): TArray<string>; static;
    /// <summary>Reads (and caches in ACache) the trimmed text of line ALine
    /// (1-based) from AFile; '' if the file/line is unavailable.</summary>
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACache"><!-- drag-lint:auto type -->const TDictionary&lt;string, TArray&lt;string&gt;&gt;</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Trim(Lines[ALine - 1]).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.LineTextsOf (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TEncoding.GetUTF8, System.SysUtils.Trim</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
    /// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SourceLineText(const AFile: string; ALine: Integer;
      const ACache: TDictionary<string, TArray<string>>): string; static;
  public
    /// <summary>The trimmed source line of every finding, read from disk.</summary>
    /// <param name="AFindings">The findings.</param>
    /// <returns>One text per finding, in the same order; '' for a line that cannot be read.</returns>
    class function LineTextsOf(const AFindings: TArray<TLintFinding>): TArray<string>; static;
    /// <summary>PortableFingerprintsOf with the line texts given.</summary>
    /// <param name="AFindings">All findings of the run, in output order.</param>
    /// <param name="ALineTexts">One trimmed line text per finding, in the same order.</param>
    /// <param name="ARoot">The root (RootFor).</param>
    /// <returns>One fingerprint per finding, in the same order; no two are equal.</returns>
    class function PortableWith(const AFindings: TArray<TLintFinding>; const ALineTexts: TArray<string>;
      const ARoot: string): TArray<string>; static;
    /// <summary>The nearest folder, AFolder included, that holds a .git folder, a .git file (a worktree) or a .hg folder.</summary>
    /// <param name="AFolder">A full folder path; it need not exist.</param>
    /// <returns>The folder without a trailing backslash; '' when AFolder is under no version control.</returns>
    class function RepositoryRootOf(const AFolder: string): string; static;
    /// <summary>The root that version 2 fingerprints of a run are relative to.</summary>
    /// <param name="AAnchor">The project file; without one the index, the baseline file or a linted path (file or folder).</param>
    /// <returns>The repository that holds AAnchor, else AAnchor's folder (the parent of a _D-RAG folder); '' for ''.</returns>
    class function RootFor(const AAnchor: string): string; static;
    /// <summary>The path as a version 2 fingerprint hashes it: relative to ARoot, forward slashes, lower case.</summary>
    /// <param name="AFilePath">The file as typed or stored, relative or full; '' stays ''.</param>
    /// <param name="ARoot">A full folder path (RootFor); '' keeps the full path.</param>
    /// <returns>For example src/a.pas or ../common/b.pas. A file on another drive keeps its full path, so two
    /// different files never get one answer.</returns>
    class function PortablePath(const AFilePath, ARoot: string): string; static;
    /// <summary>The version 2 fingerprints of a run: SHA-256 hex of v2 | lowercase(rule) | PortablePath | trimmed line
    /// text, plus #0 and an ordinal for the second and later findings with an equal key.</summary>
    /// <param name="AFindings">All findings of the run, in output order (the ordinals count over them).</param>
    /// <param name="ARoot">The root (RootFor).</param>
    /// <returns>One fingerprint per finding, in the same order; no two are equal.</returns>
    /// <remarks>
    /// Reads the source files. Equal for the same project in two folders.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas), DRagLint.Lint.Baseline.TBaseline.Write (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.LineTextsOf, DRagLint.Lint.Baseline.TBaseline.PortableWith</para>
    /// <para>Returns: PortableWith(AFindings, LineTextsOf(AFindings), ARoot)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.LineTextsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.PortableWith"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintOf"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function PortableFingerprintsOf(const AFindings: TArray<TLintFinding>; const ARoot: string): TArray<string>; static;
    /// <summary>Reads a baseline file of either version.</summary>
    /// <param name="APath">The baseline file.</param>
    /// <param name="AInfo">Its version and root.</param>
    /// <returns>The fingerprints it holds, owned by the caller; nil when the file is missing or is not a baseline.</returns>
    class function Load(const APath: string; out AInfo: TBaselineInfo): TDictionary<string, Boolean>; static;
    /// <summary>The findings that a loaded baseline does not hold.</summary>
    /// <param name="AKnown">Load's result; nil keeps every finding.</param>
    /// <param name="AInfo">Load's AInfo.</param>
    /// <param name="AFindings">All findings of the run, in output order.</param>
    /// <param name="ALineTexts">The trimmed source line of each finding (an editor buffer's text, or the file's).</param>
    /// <param name="ARoot">The root of this run; '' for none.</param>
    /// <returns>Indexes into AFindings, ascending.</returns>
    /// <remarks>
    /// Version 2: a finding is held when its fingerprint is in the file, relative to ARoot or to the root the file
    /// names (so a run that cannot tell its project still agrees in the folder the file was written for). Version 1: the
    /// full path, or the path as typed that a file from before 1.59 may hold.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.KeptIndexes/3 (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsWith, DRagLint.Lint.Baseline.TBaseline.PortableWith, System.Generics.Collections.TDictionary.ContainsKey, System.SysUtils.SameText/2</para>
    /// <para>Overload 1 of 2</para>
    /// <para>Directives: overload; static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsWith"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.PortableWith"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function KeptIndexes(const AKnown: TDictionary<string, Boolean>; const AInfo: TBaselineInfo;
      const AFindings: TArray<TLintFinding>; const ALineTexts: TArray<string>; const ARoot: string): TArray<Integer>; overload; static;
    /// <summary>The findings that the baseline file APath does not hold, with the line texts read from disk.</summary>
    /// <param name="APath">The baseline file; missing or unreadable keeps every finding.</param>
    /// <param name="AFindings">All findings of the run, in output order.</param>
    /// <param name="ARoot">The root of this run; '' takes RootFor(APath).</param>
    /// <returns>Indexes into AFindings, ascending.</returns>
    class function KeptIndexes(const APath: string; const AFindings: TArray<TLintFinding>;
      const ARoot: string): TArray<Integer>; overload; static;
    /// <summary>The ONE recipe of a VERSION 1 baseline fingerprint: SHA-256 hex of
    /// lowercase(rule) + '|' + canonical path + '|' + line text (+ #0 + ordinal when AOccurrence &gt; 0).
    /// The canonical path is expanded against the current directory, backslashes, lowercase, so a relative
    /// and a full spelling of one file agree.</summary>
    /// <param name="ARuleId">Rule id; case-insensitive.</param>
    /// <param name="AFilePath">The file as typed or stored, relative or full; '' stays ''.</param>
    /// <param name="ALineText">The finding's source line, already trimmed.</param>
    /// <param name="AOccurrence">0 for the first finding with this rule, path and line text; n for the
    /// n-th repeat in the same run (0-based).</param>
    /// <returns>The fingerprint as stored in a baseline file.</returns>
    /// <remarks>
    /// Pure apart from reading the current directory. Callers that fingerprint text they hold in
    /// memory (the IDE new-only filter) call this instead of copying the recipe.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.NormPath, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
    /// <para>Returns: THashSHA2.GetHashString(LowerCase(ARuleId) + '|' + NormPath(AFilePath) + '|' + ALineText + Ord)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FingerprintOf(const ARuleId, AFilePath, ALineText: string; AOccurrence: Integer): string; static;
    /// <summary>Version 1 fingerprints with an occurrence ordinal appended pre-hash, so two
    /// findings on identical-text lines in the same (rule,file) disambiguate.</summary>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
    /// FingerprintsWith(AFindings, LineTextsOf(AFindings), False).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.Fingerprint (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsWith, DRagLint.Lint.Baseline.TBaseline.LineTextsOf</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsWith"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.KeptIndexes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FingerprintsOf(const AFindings: TArray<TLintFinding>): TArray<string>; static;
    /// <summary>Version 1 fingerprint for one finding (occurrence ordinal 0). Stable across
    /// line-number shifts; changes only when rule, file, or the line text change.</summary>
    /// <param name="AFinding"><!-- drag-lint:auto type -->const TLintFinding</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Fps[0].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Fingerprint(const AFinding: TLintFinding): string; static;
    /// <summary>Writes the findings' fingerprints to APath as
    /// { "version":2, "root":"..", "fingerprints":[...] }; root is relative to APath's folder (forward
    /// slashes), or a full path when it is on another drive.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <param name="ARoot">The root of this run; '' takes RootFor(APath).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.Common.WriteStdoutDocument/1 (DRagLint.CLI.Common.pas) ?, DRagLint.CLI.Compare.CompareEmit (DRagLint.CLI.Compare.pas) ?, DRagLint.CLI.Explorer.Execute (DRagLint.CLI.Explorer.pas) ?, DRagLint.CLI.Export.DoExportEnums (DRagLint.CLI.Export.pas) ?, DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas) (+18 more)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.PortableFingerprintsOf, DRagLint.Lint.Baseline.TBaseline.RootFor, System.JSON.TJSONAncestor.Format/1, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.ExcludeTrailingPathDelimiter, System.SysUtils.ExpandFileName, System.SysUtils.ExtractFilePath, System.SysUtils.ExtractRelativePath, System.SysUtils.IncludeTrailingPathDelimiter, System.SysUtils.StringReplace, System.SysUtils.TEncoding.GetUTF8</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Format"/>
    /// <seealso cref="System.JSON.TJSONArray.Add"/>
    /// <seealso cref="System.JSON.TJSONArray.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Write(const APath: string; const AFindings: TArray<TLintFinding>; const ARoot: string = ''); static;
    /// <summary>Returns only findings whose fingerprint is absent from the
    /// baseline at APath. If APath is missing/unreadable, returns AFindings
    /// unchanged. A finding also counts as baselined when its pre-1.59 fingerprint
    /// (path as typed, not expanded) is in the file, so a 1.58 baseline written
    /// with a relative path keeps matching (REV-159 S5, run_v159_LINTCLI BACKCOMPAT).</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <param name="ARoot">The root of this run; '' takes RootFor(APath).</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLintFinding&gt;</returns>
    /// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf, DRagLint.Lint.Baseline.TBaseline.FingerprintsWith, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.TEncoding.GetUTF8</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.PortableFingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.RootFor"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsWith"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Filter(const APath: string; const AFindings: TArray<TLintFinding>;
      const ARoot: string = ''): TArray<TLintFinding>; static;
  end;

implementation

const
  INDEX_FOLDER = '_D-RAG';
  KEY_VERSION = 'version';
  KEY_ROOT = 'root';
  KEY_FINGERPRINTS = 'fingerprints';

class function TBaseline.NormPath(const APath: string): string;
begin
  Result:= if APath = '' then '' else LowerCase(ExpandFileName(StringReplace(APath, '/', '\', [rfReplaceAll])));
end;

class function TBaseline.LegacyNormPath(const APath: string): string;
begin
  Result:= LowerCase(StringReplace(APath, '/', '\', [rfReplaceAll]));
end;

class function TBaseline.SourceLineText(const AFile: string; ALine: Integer;
  const ACache: TDictionary<string, TArray<string>>): string;
var
  Lines: TArray<string>;
begin
  Result:= '';
  if ALine < 1 then Exit;
  if not ACache.TryGetValue(AFile, Lines) then
  begin
    if TFile.Exists(AFile) then
      Lines:= TFile.ReadAllLines(AFile, TEncoding.UTF8)
    else
      Lines:= [];
    ACache.Add(AFile, Lines);
  end;
  if (ALine - 1) <= High(Lines) then Result:= Trim(Lines[ALine - 1]);
end;

class function TBaseline.FingerprintOf(const ARuleId, AFilePath, ALineText: string; AOccurrence: Integer): string;
begin
  var Ord: string:= if AOccurrence <= 0 then '' else #0 + IntToStr(AOccurrence);
  Result:= THashSHA2.GetHashString(LowerCase(ARuleId) + '|' + NormPath(AFilePath) + '|' + ALineText + Ord);
end;

class function TBaseline.FingerprintsOf(const AFindings: TArray<TLintFinding>): TArray<string>;
begin
  Result:= FingerprintsWith(AFindings, LineTextsOf(AFindings), False);
end;

class function TBaseline.FingerprintsWith(const AFindings: TArray<TLintFinding>; const ALineTexts: TArray<string>;
  ALegacy: Boolean): TArray<string>;
begin
  SetLength(Result, Length(AFindings));
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var Index: Integer:= 0 to High(AFindings) do  // dl:ok index-possibly-out-of-range@4f6e -- both arrays hold one entry per finding (contract of the callers: LineTextsOf, FingerprintsWith, PortableWith)
    begin
      var FileName: string:= AFindings[Index].FilePath;
      var Key: string:= LowerCase(AFindings[Index].RuleId) + '|' + (if ALegacy then LegacyNormPath(FileName) else NormPath(FileName)) +
        '|' + ALineTexts[Index];
      var Seen: Integer;
      if not Counts.TryGetValue(Key, Seen) then Seen:= 0;
      Counts.AddOrSetValue(Key, Seen + 1);
      Result[Index]:= THashSHA2.GetHashString(Key + (if Seen = 0 then '' else #0 + IntToStr(Seen)));
    end;
  finally
    Counts.Free;
  end;
end;
class function TBaseline.Fingerprint(const AFinding: TLintFinding): string;
var
  Fps: TArray<string>;
begin
  Fps:= FingerprintsOf([AFinding]);
  Result:= Fps[0];
end;

class function TBaseline.RepositoryRootOf(const AFolder: string): string;
begin
  var Folder: string:= ExcludeTrailingPathDelimiter(AFolder);
  while Folder <> '' do
  begin
    { IncludeTrailingPathDelimiter, not TPath.Combine: 'C:' + '.git' would be relative to the current folder of C: }
    var Git: string:= IncludeTrailingPathDelimiter(Folder) + '.git';
    if TDirectory.Exists(Git) or TFile.Exists(Git) or TDirectory.Exists(IncludeTrailingPathDelimiter(Folder) + '.hg') then Exit(Folder);
    var Parent: string:= ExtractFileDir(Folder);
    if SameText(Parent, Folder) then Break;
    Folder:= Parent;
  end;
  Result:= '';
end;

class function TBaseline.RootFor(const AAnchor: string): string;
begin
  if AAnchor = '' then Exit('');
  var Folder: string:= ExpandFileName(StringReplace(AAnchor, '/', '\', [rfReplaceAll]));
  Folder:= ExtractFileDir(if TDirectory.Exists(Folder) then IncludeTrailingPathDelimiter(Folder) else Folder);
  if SameText(ExtractFileName(Folder), INDEX_FOLDER) then Folder:= ExtractFileDir(Folder);
  Result:= RepositoryRootOf(Folder);
  if Result = '' then Result:= Folder;
end;

class function TBaseline.PortablePath(const AFilePath, ARoot: string): string;
begin
  Result:= NormPath(AFilePath);
  if (Result <> '') and (ARoot <> '') then
    Result:= ExtractRelativePath(IncludeTrailingPathDelimiter(NormPath(ARoot)), Result);
  Result:= StringReplace(Result, '\', '/', [rfReplaceAll]);
end;

class function TBaseline.LineTextsOf(const AFindings: TArray<TLintFinding>): TArray<string>;
begin
  SetLength(Result, Length(AFindings));
  var Cache: TDictionary<string, TArray<string>>:= TDictionary<string, TArray<string>>.Create;
  try
    for var Index: Integer:= 0 to High(AFindings) do
      Result[Index]:= SourceLineText(AFindings[Index].FilePath, AFindings[Index].StartLine, Cache);
  finally
    Cache.Free;
  end;
end;

class function TBaseline.PortableWith(const AFindings: TArray<TLintFinding>; const ALineTexts: TArray<string>;
  const ARoot: string): TArray<string>;
begin
  SetLength(Result, Length(AFindings));
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var Index: Integer:= 0 to High(AFindings) do  // dl:ok index-possibly-out-of-range@4f6e -- both arrays hold one entry per finding (contract of the callers: LineTextsOf, FingerprintsWith, PortableWith)
    begin
      var Key: string:= 'v2|' + LowerCase(AFindings[Index].RuleId) + '|' + PortablePath(AFindings[Index].FilePath, ARoot) +
        '|' + ALineTexts[Index];
      var Seen: Integer;
      if not Counts.TryGetValue(Key, Seen) then Seen:= 0;
      Counts.AddOrSetValue(Key, Seen + 1);
      Result[Index]:= THashSHA2.GetHashString(Key + (if Seen = 0 then '' else #0 + IntToStr(Seen)));
    end;
  finally
    Counts.Free;
  end;
end;

class function TBaseline.PortableFingerprintsOf(const AFindings: TArray<TLintFinding>; const ARoot: string): TArray<string>;
begin
  Result:= PortableWith(AFindings, LineTextsOf(AFindings), ARoot);
end;

class procedure TBaseline.Write(const APath: string; const AFindings: TArray<TLintFinding>; const ARoot: string);
begin
  var RunRoot: string:= if ARoot = '' then RootFor(APath) else ARoot;
  var Recorded: string:= ExtractRelativePath(ExtractFilePath(ExpandFileName(APath)), IncludeTrailingPathDelimiter(RunRoot));
  Recorded:= StringReplace(ExcludeTrailingPathDelimiter(Recorded), '\', '/', [rfReplaceAll]);
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair(KEY_VERSION, TJSONNumber.Create(BASELINE_VERSION));
    Root.AddPair(KEY_ROOT, if Recorded = '' then '.' else Recorded);
    var Arr: TJSONArray:= TJSONArray.Create;
    Root.AddPair(KEY_FINGERPRINTS, Arr);
    for var Fp: string in PortableFingerprintsOf(AFindings, RunRoot) do
      Arr.Add(Fp);
    TFile.WriteAllText(APath, Root.Format(2), TEncoding.UTF8);
  finally
    Root.Free;
  end;
end;

class function TBaseline.Load(const APath: string; out AInfo: TBaselineInfo): TDictionary<string, Boolean>;
begin
  AInfo:= Default(TBaselineInfo);
  if not TFile.Exists(APath) then Exit(nil);
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(APath, TEncoding.UTF8));
  try
    if Root is not TJSONObject then Exit(nil);
    AInfo.Version:= Root.GetValue<Integer>(KEY_VERSION, 1);
    var Recorded: string:= Root.GetValue<string>(KEY_ROOT, '');
    if Recorded <> '' then
      AInfo.Root:= ExpandFileName(TPath.Combine(ExtractFilePath(ExpandFileName(APath)), StringReplace(Recorded, '/', '\', [rfReplaceAll])));
    Result:= TDictionary<string, Boolean>.Create;
    var Prints: TJSONValue:= TJSONObject(Root).GetValue(KEY_FINGERPRINTS);
    if Prints is TJSONArray then
      for var Print: TJSONValue in TJSONArray(Prints) do Result.AddOrSetValue(Print.Value, True);
  finally
    Root.Free;
  end;
end;

class function TBaseline.KeptIndexes(const AKnown: TDictionary<string, Boolean>; const AInfo: TBaselineInfo;
  const AFindings: TArray<TLintFinding>; const ALineTexts: TArray<string>; const ARoot: string): TArray<Integer>;
var
  First, Second: TArray<string>;
begin
  Result:= nil;
  if AInfo.Version >= BASELINE_VERSION then
  begin
    First:= PortableWith(AFindings, ALineTexts, ARoot);
    Second:= if SameText(ARoot, AInfo.Root) then First else PortableWith(AFindings, ALineTexts, AInfo.Root);
  end
  else
  begin
    First:= FingerprintsWith(AFindings, ALineTexts, False);
    Second:= FingerprintsWith(AFindings, ALineTexts, True);
  end;
  for var Index: Integer:= 0 to High(AFindings) do  // dl:ok index-possibly-out-of-range@4f6e -- both arrays hold one entry per finding (contract of the callers: LineTextsOf, FingerprintsWith, PortableWith)
    if (AKnown = nil) or not (AKnown.ContainsKey(First[Index]) or AKnown.ContainsKey(Second[Index])) then
      Result:= Result + [Index];
end;

class function TBaseline.KeptIndexes(const APath: string; const AFindings: TArray<TLintFinding>;
  const ARoot: string): TArray<Integer>;
begin
  var Info: TBaselineInfo;
  var Known: TDictionary<string, Boolean>:= Load(APath, Info);
  try
    Result:= KeptIndexes(Known, Info, AFindings, LineTextsOf(AFindings), if ARoot = '' then RootFor(APath) else ARoot);
  finally
    Known.Free;
  end;
end;

class function TBaseline.Filter(const APath: string; const AFindings: TArray<TLintFinding>;
  const ARoot: string): TArray<TLintFinding>;
begin
  Result:= nil;
  for var Index: Integer in KeptIndexes(APath, AFindings, ARoot) do
    Result:= Result + [AFindings[Index]];
end;

end.
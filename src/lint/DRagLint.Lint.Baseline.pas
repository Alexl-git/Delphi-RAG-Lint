unit DRagLint.Lint.Baseline;

interface

uses
  System.SysUtils, System.JSON, System.IOUtils, System.Hash,
  System.Generics.Collections, DRagLint.Core.Model;

type
  /// <summary>Line-shift-stable baseline: fingerprints findings by rule id +
  /// normalized path + a hash of the finding's (trimmed) source-line CONTENT, so
  /// inserting or removing unrelated lines does not invalidate a baselined
  /// finding. Used to report only NEW findings on a legacy codebase.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
  /// <para>Used in units: DRagLint.CLI</para>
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
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintOf (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.FingerprintsWith (DRagLint.Lint.Baseline.pas)</para>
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
    /// <param name="ALegacy">True for the pre-1.59 path spelling.</param>
    /// <returns>One fingerprint per finding, in the same order.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.Filter (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.FingerprintsOf (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.LegacyNormPath, DRagLint.Lint.Baseline.TBaseline.NormPath, DRagLint.Lint.Baseline.TBaseline.SourceLineText, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.IntToStr/1, System.SysUtils.LowerCase/1</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.LegacyNormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.SourceLineText"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FingerprintsWith(const AFindings: TArray<TLintFinding>; ALegacy: Boolean): TArray<string>; static;
    /// <summary>Reads (and caches in ACache) the trimmed text of line ALine
    /// (1-based) from AFile; '' if the file/line is unavailable.</summary>
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACache"><!-- drag-lint:auto type -->const TDictionary&lt;string, TArray&lt;string&gt;&gt;</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Trim(Lines[ALine - 1]).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintsWith (DRagLint.Lint.Baseline.pas)</para>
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
    /// <summary>The ONE recipe of a baseline fingerprint: SHA-256 hex of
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
    /// <summary>Fingerprints with an occurrence ordinal appended pre-hash, so two
    /// findings on identical-text lines in the same (rule,file) disambiguate.</summary>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
    /// FingerprintsWith(AFindings, False).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.Filter (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.Fingerprint (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.Write (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsWith</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsWith"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.LegacyNormPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function FingerprintsOf(const AFindings: TArray<TLintFinding>): TArray<string>; static;
    /// <summary>Fingerprint for one finding (occurrence ordinal 0). Stable across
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
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.LegacyNormPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Fingerprint(const AFinding: TLintFinding): string; static;
    /// <summary>Writes the findings' fingerprints to APath as
    /// { "version":1, "fingerprints":[...] }.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoCycles (DRagLint.CLI.pas) ?, DRagLint.CLI.DoHealthReport (DRagLint.CLI.pas) ?, DRagLint.CLI.DoSelfTestSchema (DRagLint.CLI.pas) ?, DRagLint.CLI.DoTypeAt (DRagLint.CLI.pas) ?, DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf, System.JSON.TJSONAncestor.Format/1, System.JSON.TJSONArray.Add/1, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.TEncoding.GetUTF8</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="System.JSON.TJSONAncestor.Format"/>
    /// <seealso cref="System.JSON.TJSONArray.Add"/>
    /// <seealso cref="System.JSON.TJSONArray.Create"/>
    /// <seealso cref="System.JSON.TJSONNumber.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Write(const APath: string; const AFindings: TArray<TLintFinding>); static;
    /// <summary>Returns only findings whose fingerprint is absent from the
    /// baseline at APath. If APath is missing/unreadable, returns AFindings
    /// unchanged. A finding also counts as baselined when its pre-1.59 fingerprint
    /// (path as typed, not expanded) is in the file, so a 1.58 baseline written
    /// with a relative path keeps matching (REV-159 S5, run_v159_LINTCLI BACKCOMPAT).</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLintFinding&gt;</returns>
    /// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf, DRagLint.Lint.Baseline.TBaseline.FingerprintsWith, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.JSON.TJSONAncestor.Value, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.ParseJSONValue/3, System.SysUtils.TEncoding.GetUTF8</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsWith"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Filter(const APath: string; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>; static;
  end;

implementation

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
    if TFile.Exists(AFile) then  // dl:ok ifthen-to-if-expression@5551 -- REVIEWED 2026-11-21 SLZ-S05: the autofix declined this shape (or its result would exceed dcc 1023-char line limit); branches are kept as statements, behaviour identical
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
  Result:= FingerprintsWith(AFindings, False);
end;

class function TBaseline.FingerprintsWith(const AFindings: TArray<TLintFinding>; ALegacy: Boolean): TArray<string>;
var
  Cache  : TDictionary<string, TArray<string>>;
  Counts : TDictionary<string, Integer>;
  F      : TLintFinding;
  LineTxt, BaseKey, P: string;
  N      : Integer;
begin
  Result:= nil;
  Cache := TDictionary<string, TArray<string>>.Create;
  Counts:= TDictionary<string, Integer>.Create;
  try
    for F in AFindings do
    begin
      LineTxt:= SourceLineText(F.FilePath, F.StartLine, Cache);
      P:= if ALegacy then LegacyNormPath(F.FilePath) else NormPath(F.FilePath);
      BaseKey:= LowerCase(F.RuleId) + '|' + P + '|' + LineTxt;
      if not Counts.TryGetValue(BaseKey, N) then N:= 0;
      Counts.AddOrSetValue(BaseKey, N + 1);
      Result:= Result + [THashSHA2.GetHashString(BaseKey + (if N <= 0 then '' else #0 + IntToStr(N)))];
    end;
  finally
    Counts.Free;
    Cache.Free;
  end;
end;

class function TBaseline.Fingerprint(const AFinding: TLintFinding): string;
var
  Fps: TArray<string>;
begin
  Fps:= FingerprintsOf([AFinding]);
  Result:= Fps[0];
end;

class procedure TBaseline.Write(const APath: string; const AFindings: TArray<TLintFinding>);
var
  Root: TJSONObject;
  Arr : TJSONArray ;
  Fp  : string     ;
begin
  Root:= TJSONObject.Create;
  try
    Root.AddPair('version', TJSONNumber.Create(1));
    Arr:= TJSONArray.Create;
    Root.AddPair('fingerprints', Arr);
    for Fp in FingerprintsOf(AFindings) do
      Arr.Add(Fp);
    TFile.WriteAllText(APath, Root.Format(2), TEncoding.UTF8);
  finally
    Root.Free;
  end;
end;

class function TBaseline.Filter(const APath: string; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>;
var
  RootVal: TJSONValue;
  Arr    : TJSONArray;
  Known  : TDictionary<string, Boolean>;
  V      : TJSONValue;
  Fps    : TArray<string>;
  Legacy : TArray<string>;
  i      : Integer;
begin
  if not TFile.Exists(APath) then Exit(AFindings);

  RootVal:= TJSONObject.ParseJSONValue(TFile.ReadAllText(APath, TEncoding.UTF8));
  if (RootVal is not TJSONObject) then
  begin
    RootVal.Free;
    Exit(AFindings);
  end;

  Known:= TDictionary<string, Boolean>.Create;
  try
    if (RootVal as TJSONObject).GetValue('fingerprints') is TJSONArray then
    begin
      Arr:= (RootVal as TJSONObject).GetValue('fingerprints') as TJSONArray;
      for V in Arr do Known.AddOrSetValue(V.Value, True);
    end;

    Result:= nil;
    Fps:= FingerprintsOf(AFindings);
    Legacy:= FingerprintsWith(AFindings, True);
    for i:= 0 to High(AFindings) do  // dl:ok index-possibly-out-of-range@666c -- REVIEWED 2026-11-27 (W1-2): FingerprintsOf appends exactly one hash per finding, so Length(Fps) = Length(AFindings)
      if not Known.ContainsKey(Fps[i]) and not Known.ContainsKey(Legacy[i]) then
        Result:= Result + [AFindings[i]];
  finally
    RootVal.Free;
    Known.Free;
  end;
end;

end.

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
    /// <summary>Lowercased, backslash-normalized file path.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: LowerCase(StringReplace(APath,
    /// '/', '\', [rfReplaceAll])).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: LowerCase, StringReplace</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.SourceLineText"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Write"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function NormPath(const APath: string): string; static;
    /// <summary>Reads (and caches in ACache) the trimmed text of line ALine
    /// (1-based) from AFile; '' if the file/line is unavailable.</summary>
    /// <param name="AFile"><!-- drag-lint:auto type -->const string</param>
    /// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="ACache"><!-- drag-lint:auto type -->const TDictionary&lt;string, TArray&lt;string&gt;&gt;</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Trim(Lines[ALine - 1]).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: Trim</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Write"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function SourceLineText(const AFile: string; ALine: Integer;
      const ACache: TDictionary<string, TArray<string>>): string; static;
  public
    /// <summary>Fingerprints with an occurrence ordinal appended pre-hash, so two
    /// findings on identical-text lines in the same (rule,file) disambiguate.</summary>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Lint.Baseline.TBaseline.Filter (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.Fingerprint (DRagLint.Lint.Baseline.pas), DRagLint.Lint.Baseline.TBaseline.Write (DRagLint.Lint.Baseline.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.NormPath, DRagLint.Lint.Baseline.TBaseline.SourceLineText, IntToStr, LowerCase</para>
    /// <para>Pure</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.SourceLineText"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Write"/>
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
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.SourceLineText"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Write"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Fingerprint(const AFinding: TLintFinding): string; static;
    /// <summary>Writes the findings' fingerprints to APath as
    /// { "version":1, "fingerprints":[...] }.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.DoSelfTestSchema (DRagLint.CLI.pas) ?, DRagLint.CLI.DoTypeAt (DRagLint.CLI.pas) ?, DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Filter"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.SourceLineText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Write(const APath: string; const AFindings: TArray<TLintFinding>); static;
    /// <summary>Returns only findings whose fingerprint is absent from the
    /// baseline at APath. If APath is missing/unreadable, returns AFindings
    /// unchanged.</summary>
    /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AFindings"><!-- drag-lint:auto type -->const TArray&lt;TLintFinding&gt;</param>
    /// <returns><!-- drag-lint:auto type -->TArray&lt;TLintFinding&gt;</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.FinalizeAndOutput (DRagLint.CLI.pas)</para>
    /// <para>Calls: DRagLint.Lint.Baseline.TBaseline.FingerprintsOf</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.FingerprintsOf"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Fingerprint"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.NormPath"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.SourceLineText"/>
    /// <seealso cref="DRagLint.Lint.Baseline.TBaseline.Write"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Filter(const APath: string; const AFindings: TArray<TLintFinding>): TArray<TLintFinding>; static;
  end;

implementation

class function TBaseline.NormPath(const APath: string): string;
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

class function TBaseline.FingerprintsOf(const AFindings: TArray<TLintFinding>): TArray<string>;
var
  Cache  : TDictionary<string, TArray<string>>;
  Counts : TDictionary<string, Integer>;
  F      : TLintFinding;
  LineTxt, BaseKey, Ord, Raw: string;
  N      : Integer;
begin
  Result:= nil;
  Cache := TDictionary<string, TArray<string>>.Create;
  Counts:= TDictionary<string, Integer>.Create;
  try
    for F in AFindings do
    begin
      LineTxt:= SourceLineText(F.FilePath, F.StartLine, Cache);
      BaseKey:= LowerCase(F.RuleId) + '|' + NormPath(F.FilePath) + '|' + LineTxt;
      if not Counts.TryGetValue(BaseKey, N) then N:= 0;
      Counts.AddOrSetValue(BaseKey, N + 1);
      Ord:= if N = 0 then '' else #0 + IntToStr(N);
      Raw:= BaseKey + Ord;
      Result:= Result + [THashSHA2.GetHashString(Raw)];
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
    for i:= 0 to High(AFindings) do  // dl:ok index-possibly-out-of-range@666c -- REVIEWED 2026-11-27 (W1-2): FingerprintsOf appends exactly one hash per finding, so Length(Fps) = Length(AFindings)
      if not Known.ContainsKey(Fps[i]) then
        Result:= Result + [AFindings[i]];
  finally
    RootVal.Free;
    Known.Free;
  end;
end;

end.

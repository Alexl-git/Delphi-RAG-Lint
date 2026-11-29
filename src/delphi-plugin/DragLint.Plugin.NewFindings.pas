unit DragLint.Plugin.NewFindings;

{ drag-lint 1.56 -- lane PLUG, gap G-55: the Structure panel's "new only" filter.
  The panel keeps the findings that are NOT in the saved lint baseline. The baseline is the
  file `lint-all --write-baseline <file>` writes, and the decision is the CLI's own:
  DRagLint.Lint.Baseline.TBaseline.Filter (rule id + normalised path + trimmed line text,
  occurrence ordinal). There is no second format and no second fingerprint here; this unit
  only turns panel rows into TLintFinding records and back into row indices. No VCL. }

interface

uses
  DragLint.Plugin.DiagnosticCache;

const
  /// <summary>File name of the default baseline, in the project's _D-RAG folder.</summary>
  NEW_FINDINGS_BASELINE_FILE = 'lint-baseline.json';

type
  /// <summary>What the "new only" filter could do for one file.</summary>
  TNewFindingsState = (
    /// <summary>The baseline file does not exist: every row is kept.</summary>
    nfsNoBaseline,
    /// <summary>The baseline was read and applied.</summary>
    nfsApplied);

  /// <summary>The answer of FilterNewFindings.</summary>
  TNewFindingsResult = record
    /// <summary>Indices into the diagnostics passed in, ascending, of the rows kept.</summary>
    Kept: TArray<Integer>;
    /// <summary>Whether the baseline existed and was applied.</summary>
    State: TNewFindingsState;
  end;

/// <summary>The baseline file the panel reads.</summary>
/// <param name="pSetting">The NewFindingsBaseline setting; used as is when not empty.</param>
/// <param name="pProjectFile">The active project file (.dproj); '' when there is none.</param>
/// <returns>pSetting when set; else &lt;project folder&gt;\_D-RAG\lint-baseline.json; '' when
/// neither is known.</returns>
/// <remarks>Pure; touches no file.</remarks>
function NewFindingsBaselinePath(const pSetting, pProjectFile: string): string;

/// <summary>Keeps the rows of one file that the saved baseline does not hold.</summary>
/// <param name="pBaselinePath">A file written by `lint-all --write-baseline`. Missing or '':
/// every row is kept and State is nfsNoBaseline.</param>
/// <param name="pFilePath">Absolute path of the file the rows belong to, as the IDE names it.</param>
/// <param name="pDiags">The panel rows (0-based Line, Code = rule id).</param>
/// <returns>The kept row indices and the state.</returns>
/// <remarks>The parsed baseline is cached by file path + last-write time (one entry; main thread only), so a rebuilt tree
/// does not re-read it; a rewritten baseline (new mtime) is re-read. Reads pFilePath from disk (the line text is the SAVED text, as the
/// CLI reads it): a row on an edited, unsaved line can read as new until the file is saved.
/// An unreadable baseline is treated as TBaseline.Filter treats it: every row is kept.</remarks>
function FilterNewFindings(const pBaselinePath, pFilePath: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;

/// <summary>FilterNewFindings, with the line text taken from an editor buffer instead of the saved file.</summary>
/// <param name="pBaselinePath">As FilterNewFindings.</param>
/// <param name="pFilePath">Absolute path of the file the rows belong to, as the IDE names it (part of the fingerprint).</param>
/// <param name="pBufferText">The editor buffer's full text (the UNSAVED text); lines may end CRLF, LF or CR.</param>
/// <param name="pDiags">The panel rows (0-based Line, Code = rule id); they were linted from the buffer.</param>
/// <returns>The kept row indices and the state.</returns>
/// <remarks>Same decision as TBaseline.Filter (rule id + normalised path + trimmed line text, occurrence ordinal),
/// but the trimmed line text is that of pBufferText, so an edited, unsaved line is judged by what it says now.
/// The hash recipe is a copy of TBaseline.FingerprintsOf (its text reader is private and reads a file); the
/// PlugPanelTests parity cases fail if the two ever differ. The baseline cache and the unreadable-baseline
/// behaviour are those of FilterNewFindings.</remarks>
function FilterNewFindingsBuffer(const pBaselinePath, pFilePath, pBufferText: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;

/// <summary>The rows of a display order that the filter kept.</summary>
/// <param name="pOrder">Row indices in display order (DiagDisplayOrder).</param>
/// <param name="pKept">TNewFindingsResult.Kept of the same rows.</param>
/// <returns>pOrder without the indices pKept does not hold, in pOrder's order.</returns>
function KeepRows(const pOrder, pKept: TArray<Integer>): TArray<Integer>;

/// <summary>The Diagnostics root caption with the filter on.</summary>
/// <param name="pKept">Rows shown.</param>
/// <param name="pTotal">Rows in the file.</param>
/// <param name="pState">The filter's state.</param>
/// <returns>'Diagnostics (2 new of 9)', or 'Diagnostics (9, no baseline)' when there is none.</returns>
function NewFindingsCaption(pKept, pTotal: Integer; pState: TNewFindingsState): string;

implementation

uses
  System.SysUtils, System.IOUtils, System.DateUtils, System.JSON, System.Hash, System.Math, System.Generics.Collections, DRagLint.Core.Model, DRagLint.Lint.Baseline;

function NewFindingsBaselinePath(const pSetting, pProjectFile: string): string;
begin
  if Trim(pSetting) <> '' then Exit(Trim(pSetting));
  if pProjectFile = '' then Exit('');
  Result:= TPath.Combine(TPath.Combine(ExtractFileDir(pProjectFile), '_D-RAG'), NEW_FINDINGS_BASELINE_FILE);
end;

var
  GCachePath : string;
  GCacheStamp: TDateTime;
  GCacheKnown: TDictionary<string, Boolean>;

/// <summary>The parsed fingerprint set of a baseline file, cached by path + last-write time.</summary>
/// <returns>The cached set (owned by this unit; do not free), or nil when the file is not a baseline object.</returns>
function KnownFingerprints(const pBaselinePath: string): TDictionary<string, Boolean>;
var
  LStamp  : TDateTime;
  LRoot   : TJSONValue;
  LPrints : TJSONValue;
  LValue  : TJSONValue;
begin
  LStamp:= TFile.GetLastWriteTime(pBaselinePath);
  if (GCacheKnown <> nil) and SameText(GCachePath, pBaselinePath) and (CompareDateTime(GCacheStamp, LStamp) = 0) then
    Exit(GCacheKnown);
  FreeAndNil(GCacheKnown);
  LRoot:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pBaselinePath, TEncoding.UTF8));
  try
    if LRoot is not TJSONObject then Exit(nil);
    GCacheKnown:= TDictionary<string, Boolean>.Create;
    GCachePath:= pBaselinePath;
    GCacheStamp:= LStamp;
    LPrints:= TJSONObject(LRoot).GetValue('fingerprints');
    if LPrints is TJSONArray then
      for LValue in TJSONArray(LPrints) do GCacheKnown.AddOrSetValue(LValue.Value, True);
    Result:= GCacheKnown;
  finally
    LRoot.Free;
  end;
end;

function FilterNewFindings(const pBaselinePath, pFilePath: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;
var
  LFindings: TArray<TLintFinding>;
  LFinding : TLintFinding;
  LPrints  : TArray<string>;
  LKnown   : TDictionary<string, Boolean>;
  LIndex   : Integer;
begin
  Result:= Default(TNewFindingsResult);
  if (pBaselinePath = '') or not TFile.Exists(pBaselinePath) then
  begin
    Result.State:= nfsNoBaseline;
    for LIndex:= 0 to High(pDiags) do
      Result.Kept:= Result.Kept + [LIndex];
    Exit;
  end;
  Result.State:= nfsApplied;
  LKnown:= KnownFingerprints(pBaselinePath);
  SetLength(LFindings, Length(pDiags));
  for LIndex:= 0 to High(pDiags) do
  begin
    LFinding:= Default(TLintFinding);
    LFinding.Id:= LIndex;
    LFinding.RuleId:= pDiags[LIndex].Code;
    LFinding.FilePath:= pFilePath;
    LFinding.StartLine:= pDiags[LIndex].Line + 1;
    LFinding.EndLine:= LFinding.StartLine;
    LFindings[LIndex]:= LFinding;
  end;
  LPrints:= TBaseline.FingerprintsOf(LFindings);
  for LIndex:= 0 to High(LPrints) do
    if (LKnown = nil) or not LKnown.ContainsKey(LPrints[LIndex]) then
      Result.Kept:= Result.Kept + [LIndex];
end;
function FilterNewFindingsBuffer(const pBaselinePath, pFilePath, pBufferText: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;
var
  LLines : TArray<string>;
  LKnown : TDictionary<string, Boolean>;
  LCounts: TDictionary<string, Integer>;
  LIndex : Integer;
  LLine  : Integer;
  LText  : string;
  LKey   : string;
  LSeen  : Integer;
  LRaw   : string;
begin
  Result:= Default(TNewFindingsResult);
  if (pBaselinePath = '') or not TFile.Exists(pBaselinePath) then
  begin
    Result.State:= nfsNoBaseline;
    for LIndex:= 0 to High(pDiags) do
      Result.Kept:= Result.Kept + [LIndex];
    Exit;
  end;
  Result.State:= nfsApplied;
  LKnown:= KnownFingerprints(pBaselinePath);
  LLines:= pBufferText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  LCounts:= TDictionary<string, Integer>.Create;
  try
    for LIndex:= 0 to High(pDiags) do
    begin
      LLine:= pDiags[LIndex].Line;
      LText:= '';
      if InRange(LLine, 0, High(LLines)) then LText:= Trim(LLines[LLine]);
      LKey:= LowerCase(pDiags[LIndex].Code) + '|' + LowerCase(StringReplace(pFilePath, '/', '\', [rfReplaceAll])) + '|' + LText;
      if not LCounts.TryGetValue(LKey, LSeen) then LSeen:= 0;
      LCounts.AddOrSetValue(LKey, LSeen + 1);
      LRaw:= LKey;
      if LSeen > 0 then LRaw:= LKey + #0 + IntToStr(LSeen);
      if (LKnown = nil) or not LKnown.ContainsKey(THashSHA2.GetHashString(LRaw)) then
        Result.Kept:= Result.Kept + [LIndex];
    end;
  finally
    LCounts.Free;
  end;
end;

function KeepRows(const pOrder, pKept: TArray<Integer>): TArray<Integer>;
var
  LKept: TDictionary<Integer, Boolean>;
begin
  Result:= nil;
  LKept:= TDictionary<Integer, Boolean>.Create;
  try
    for var LIndex: Integer in pKept do LKept.AddOrSetValue(LIndex, True);
    for var LIndex: Integer in pOrder do
      if LKept.ContainsKey(LIndex) then Result:= Result + [LIndex];
  finally
    LKept.Free;
  end;
end;

function NewFindingsCaption(pKept, pTotal: Integer; pState: TNewFindingsState): string;
begin
  Result:= if pState = nfsApplied then Format('Diagnostics (%d new of %d)', [pKept, pTotal])
           else Format('Diagnostics (%d, no baseline)', [pTotal]);
end;

initialization
  GCacheKnown:= nil;

finalization
  FreeAndNil(GCacheKnown);

end.

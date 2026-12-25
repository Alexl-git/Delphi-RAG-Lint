unit DragLint.Plugin.NewFindings;

{ drag-lint 1.56 -- lane PLUG, gap G-55: the Structure panel's "new only" filter.
  The panel keeps the findings that are NOT in the saved lint baseline. The baseline is the
  file `lint-all --write-baseline <file>` writes, and the decision is the CLI's own:
  DRagLint.Lint.Baseline.TBaseline.KeptIndexes (rule id + path + trimmed line text,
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
/// Both versions of the baseline file are read (TBaseline.KeptIndexes decides); the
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
  DRagLint.Core.Encoding,
  System.SysUtils, System.IOUtils, System.DateUtils, System.Math, System.Generics.Collections, DRagLint.Core.Model, DRagLint.Lint.Baseline;

function NewFindingsBaselinePath(const pSetting, pProjectFile: string): string;
begin
  if Trim(pSetting) <> '' then Exit(Trim(pSetting));
  if pProjectFile = '' then Exit('');
  Result:= TPath.Combine(TPath.Combine(ExtractFileDir(pProjectFile), '_D-RAG'), NEW_FINDINGS_BASELINE_FILE);
end;

var
  GCachePath : string;
  GCacheStamp: TDateTime;
  GCacheInfo : TBaselineInfo;
  GCacheKnown: TDictionary<string, Boolean>;

/// <summary>The parsed fingerprint set of a baseline file, cached by path + last-write time.</summary>
/// <returns>The cached set (owned by this unit; do not free), or nil when the file is not a baseline object.</returns>
function KnownFingerprints(const pBaselinePath: string): TDictionary<string, Boolean>;
begin
  var LStamp: TDateTime:= TFile.GetLastWriteTime(pBaselinePath);
  if (GCacheKnown <> nil) and SameText(GCachePath, pBaselinePath) and (CompareDateTime(GCacheStamp, LStamp) = 0) then
    Exit(GCacheKnown);
  FreeAndNil(GCacheKnown);
  GCacheKnown:= TBaseline.Load(pBaselinePath, GCacheInfo);
  GCachePath:= pBaselinePath;
  GCacheStamp:= LStamp;
  Result:= GCacheKnown;
end;

{ The trimmed text of the 0-based lines of pDiags. }
function LineTextsOf(const pLines: TArray<string>; const pDiags: TArray<TDragLintDiagnostic>): TArray<string>;
begin
  SetLength(Result, Length(pDiags));
  for var LIndex: Integer:= 0 to High(pDiags) do
    Result[LIndex]:= if InRange(pDiags[LIndex].Line, 0, High(pLines)) then Trim(pLines[pDiags[LIndex].Line]) else '';
end;

{ The decision of both public filters; pLines is the whole text, line by line. }
function FilterByLines(const pBaselinePath, pFilePath: string; const pLines: TArray<string>;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;
begin
  Result.State:= nfsApplied;
  var LKnown: TDictionary<string, Boolean>:= KnownFingerprints(pBaselinePath);
  var LFindings: TArray<TLintFinding>;
  SetLength(LFindings, Length(pDiags));
  for var LIndex: Integer:= 0 to High(pDiags) do
  begin
    LFindings[LIndex]:= Default(TLintFinding);
    LFindings[LIndex].RuleId:= pDiags[LIndex].Code;
    LFindings[LIndex].FilePath:= pFilePath;
  end;
  Result.Kept:= TBaseline.KeptIndexes(LKnown, GCacheInfo, LFindings, LineTextsOf(pLines, pDiags), TBaseline.RootFor(pBaselinePath));
end;

{ Every row kept, for a baseline that is not there. }
function NoBaseline(pCount: Integer): TNewFindingsResult;
begin
  Result.State:= nfsNoBaseline;
  SetLength(Result.Kept, pCount);
  for var LIndex: Integer:= 0 to pCount - 1 do
    Result.Kept[LIndex]:= LIndex;
end;

function FilterNewFindings(const pBaselinePath, pFilePath: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;
begin
  if not TFile.Exists(pBaselinePath) then Exit(NoBaseline(Length(pDiags)));
  var LLines: TArray<string>:= if TFile.Exists(pFilePath) then TSourceFile.ReadAllLines(pFilePath, TEncoding.UTF8) else nil;
  Result:= FilterByLines(pBaselinePath, pFilePath, LLines, pDiags);
end;

function FilterNewFindingsBuffer(const pBaselinePath, pFilePath, pBufferText: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;
begin
  if not TFile.Exists(pBaselinePath) then Exit(NoBaseline(Length(pDiags)));
  Result:= FilterByLines(pBaselinePath, pFilePath, pBufferText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]), pDiags);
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

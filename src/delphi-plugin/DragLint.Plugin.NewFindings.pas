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
/// <remarks>Reads the baseline and pFilePath from disk (the line text is the SAVED text, as the
/// CLI reads it): a row on an edited, unsaved line can read as new until the file is saved.
/// An unreadable baseline is treated as TBaseline.Filter treats it: every row is kept.</remarks>
function FilterNewFindings(const pBaselinePath, pFilePath: string;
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
  System.SysUtils, System.IOUtils, System.Generics.Collections, DRagLint.Core.Model, DRagLint.Lint.Baseline;

function NewFindingsBaselinePath(const pSetting, pProjectFile: string): string;
begin
  if Trim(pSetting) <> '' then Exit(Trim(pSetting));
  if pProjectFile = '' then Exit('');
  Result:= TPath.Combine(TPath.Combine(ExtractFileDir(pProjectFile), '_D-RAG'), NEW_FINDINGS_BASELINE_FILE);
end;

function FilterNewFindings(const pBaselinePath, pFilePath: string;
  const pDiags: TArray<TDragLintDiagnostic>): TNewFindingsResult;
var
  LFindings: TArray<TLintFinding>;
  LFinding : TLintFinding;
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
  for LFinding in TBaseline.Filter(pBaselinePath, LFindings) do
    Result.Kept:= Result.Kept + [Integer(LFinding.Id)];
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

end.

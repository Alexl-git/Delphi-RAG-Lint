unit DRagLint.FieldRepo.GridEventRegion;

{ drag-lint 1.69 -- lane TT-DFM-EVENTS (owner ruling 2026-12-15; design 2026-11-16-tabletools-into-dl-design.md section
  13.1): the update of a generated grid event handler that exists already. Its DLFR region is volatile: `repo gen-events`
  and `repo write-grid` rewrite it from the repository, hand edits inside are lost (and announced), code outside stays. The
  text edit and its checks are those of `repo gen-calc` (DRagLint.FieldRepo.Handlers.ApplyHandlerJob). A handler without the
  region is the user's own and is never touched. No file is read or written here.

  Tests: tests\dltester\areas\v169ttdfmevents. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.Handlers;

type
  /// <summary>Raised when an update that was planned cannot be made in the unit any more.</summary>
  EGridEventRegionError = class(Exception);

  /// <summary>What the repository wants of one assigned grid event.</summary>
  /// <remarks>gesOwn = the handler holds no DLFR region of this event: the user's own code, only reported. gesCurrent = the
  /// region holds the stored code. gesUpdate = the region is rewritten. gesBlocked = the region is there and cannot be
  /// rewritten.</remarks>
  TFrGridEventState = (gesOwn, gesCurrent, gesUpdate, gesBlocked);

/// <summary>The region job of one grid event handler.</summary>
/// <param name="pFormClass">Class of the form, e.g. TfrmOrders.</param>
/// <param name="pHandler">Method the DFM assigns to the event.</param>
/// <param name="pComponent">Component name of the column or view; the region id is `pComponent.pEvent`.</param>
/// <param name="pEvent">Event name, e.g. OnCustomDrawCell.</param>
/// <param name="pParams">Parameter list of the event type without parentheses; the stored code uses its names.</param>
/// <param name="pFields">Persistent fields of the dataset: a local name of the handler must not hide one the code uses.</param>
/// <returns>A volatile job without content (Content is the caller's, see EventRegionContent).</returns>
function GridEventJob(const pFormClass, pHandler, pComponent, pEvent, pParams: string;
  const pFields: TArray<TFrhField>): TFrhJob;

/// <summary>The parameter names of an event's parameter list.</summary>
/// <param name="pParams">The list without parentheses, e.g. `Sender: TObject; var AText: string`.</param>
/// <returns>The names in order.</returns>
function EventParamNames(const pParams: string): TArray<string>;

/// <summary>Compares the region of a job with the stored code; nothing is changed.</summary>
/// <param name="pUnitBytes">The form unit.</param>
/// <param name="pUnitFile">Its path (what the preprocessor sees).</param>
/// <param name="pJob">A job of GridEventJob with its Content.</param>
/// <param name="pNote">gesUpdate: what the rewrite does (hand edits overwritten, hashed region converted, code around the
/// region to look at); gesBlocked: the reason; else ''.</param>
/// <returns>The state; gesOwn also when the unit has no such method.</returns>
function GridEventState(const pUnitBytes: TBytes; const pUnitFile: string; const pJob: TFrhJob;
  out pNote: string): TFrGridEventState;

/// <summary>The unit with the regions of the jobs rewritten.</summary>
/// <param name="pUnitBytes">The bytes GridEventState was asked about.</param>
/// <param name="pUnitFile">The unit's path.</param>
/// <param name="pJobs">Jobs in state gesUpdate.</param>
/// <returns>The new bytes; every byte outside the regions is the old one.</returns>
/// <exception cref="EGridEventRegionError">A job cannot be applied (the message names its region and the reason).</exception>
function ApplyGridEventJobs(const pUnitBytes: TBytes; const pUnitFile: string; const pJobs: TArray<TFrhJob>): TBytes;

implementation

uses
  System.RegularExpressions;

const
  PAT_PARAM_MODE = '^\s*(?:const|var|out)\s+';
  NOTE_SEPARATOR = '; ';

{ One character per byte: the region editor refuses a unit with a byte above 127, so nothing is ever recoded. }
function BytesText(const pBytes: TBytes): string;
var
  VI: Integer;
begin
  SetLength(Result, Length(pBytes));
  for VI := 0 to High(pBytes) do
    Result[VI + 1] := Char(pBytes[VI]);
end;

function EventParamNames(const pParams: string): TArray<string>;
var
  VGroup, VName: string;
begin
  Result := nil;
  for VGroup in pParams.Split([';']) do
    for VName in TRegEx.Replace(VGroup.Split([':'])[0], PAT_PARAM_MODE, '', [roIgnoreCase]).Split([',']) do
      Result := Result + [Trim(VName)];
end;

function GridEventJob(const pFormClass, pHandler, pComponent, pEvent, pParams: string;
  const pFields: TArray<TFrhField>): TFrhJob;
var
  VField: TFrhField;
begin
  Result := Default(TFrhJob);
  Result.RegionId := pComponent + '.' + pEvent;
  Result.Method := pFormClass + '.' + pHandler;
  Result.StdParams := EventParamNames(pParams);
  Result.Volatile := True;
  for VField in pFields do
    Result.Components := Result.Components + [VField.CompName];
end;

function GridEventState(const pUnitBytes: TBytes; const pUnitFile: string; const pJob: TFrhJob;
  out pNote: string): TFrGridEventState;
var
  VText: string;
  VItem: TFrhItem;
begin
  pNote := '';
  VText := BytesText(pUnitBytes);
  if not HandlerHasRegion(VText, pUnitFile, pJob) then
    Exit(gesOwn);
  ApplyHandlerJob(VText, pUnitFile, pJob, VItem);
  case VItem.State of
    fhsUnchanged:
      Result := gesCurrent;
    fhsUpdated:
      begin
        Result := gesUpdate;
        pNote := string.Join(NOTE_SEPARATOR, VItem.Notes);
      end;
  else
    Result := gesBlocked;
    pNote := VItem.Reason;
  end;
end;

function ApplyGridEventJobs(const pUnitBytes: TBytes; const pUnitFile: string; const pJobs: TArray<TFrhJob>): TBytes;
var
  VText: string;
  VJob: TFrhJob;
  VItem: TFrhItem;
begin
  if Length(pJobs) = 0 then
    Exit(pUnitBytes);
  VText := BytesText(pUnitBytes);
  for VJob in pJobs do
  begin
    VText := ApplyHandlerJob(VText, pUnitFile, VJob, VItem);
    if VItem.State <> fhsUpdated then
      raise EGridEventRegionError.Create(pUnitFile + ': region ' + VJob.RegionId + ' cannot be updated: ' + VItem.Reason);
  end;
  Result := TEncoding.ASCII.GetBytes(VText);
end;

end.

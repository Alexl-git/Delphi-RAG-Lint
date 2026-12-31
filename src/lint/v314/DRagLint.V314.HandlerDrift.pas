unit DRagLint.V314.HandlerDrift;

{ drag-lint 2.14, repository rule repo-handler-drift: a form has another code in the handler of a field event than the field repository
  stores for it. The comparison is the one repo gen-handlers plans with, so what that command would leave alone is no finding. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>A handler whose code is not the stored one.</summary>
  RULE_HANDLER_DRIFT = 'repo-handler-drift';

/// <summary>The handlers of the unit's form that differ from the stored code.</summary>
/// <param name="ACtx">The unit of the form.</param>
/// <returns>One finding per region or handler; nil when there is no repository, no form, or it cannot be read.</returns>
/// <remarks>Compared are OnCalcFields, OnGetText, OnSetText, OnValidate and OnChange of persistent fields, and the generated regions of the
/// events of a dataset. In a handler written by hand the assignments are compared, see MissingAssignments. A dataset event a person wrote is not
/// compared: it belongs to the form. A handler that several events share, and one the
/// planner cannot read, are left out.</remarks>
function CheckHandlerDrift(const ACtx: TV151FileCtx): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , FireDAC.Comp.Client
  , DRagLint.Core.Encoding
  , DRagLint.Core.NameRegEx
  , DRagLint.FieldRepo.DfmRead
  , DRagLint.FieldRepo.Handlers
  , DRagLint.FieldRepo.HandlersRegions
  , DRagLint.FieldRepo.Schema
  , DRagLint.FieldRepo.SchemaFactsEx
  , DRagLint.Lint.SchemaRules
  , DRagLint.V314.HandlerCode
  , DRagLint.V154.SCHEMA.Support
  ;

const
  FIELD_EVENTS: array[0..4] of string = ('OnCalcFields', 'OnGetText', 'OnSetText', 'OnValidate', 'OnChange');
  MSG_OLD = '%s: the generated code of %s is not the one the field repository stores now -- repo gen-handlers brings it up to date';
  MSG_EDITED = '%s: the generated code of %s was changed by hand, and the field repository stores another one -- read it into the repository or ' +
    'restore it';
  MSG_OTHER = '%s does not do what the field repository stores for %s: %s -- repo gen-handlers adds the stored code, repo read-dfm stores that of the ' +
    'form';
  MOST_SHOWN = 5;
  METHOD_HEAD = '^[ \t]*(?:procedure|function)\s+%s\b';

type
  TDriftKind = (dkNone, dkOld, dkEdited, dkOther);

{ Is there a handler in the form this rule can compare? A binary form holds the names of its events as plain text too. }
function HasEvents(const ADfm: string): Boolean;
begin
  var LText: string:= TEncoding.ANSI.GetString(TSourceFile.ReadAllBytes(ADfm));
  Result:= False;
  for var LEvent: string in FIELD_EVENTS do Result:= Result or ContainsText(LText, LEvent);
end;

function IsSameByHand(const AItem: TFrhItem): Boolean;
begin
  Result:= False;
  for var LNote: string in AItem.Notes do Result:= Result or LNote.EndsWith(SAME_BY_HAND);
end;

function KindOf(const AItem: TFrhItem; const AText: string): TDriftKind;
begin
  Result:= dkNone;
  case AItem.State of
    fhsUpdated: Result:= dkOld;
    fhsInserted:
      if MatchText(AItem.RegionId.Substring(AItem.RegionId.LastIndexOf('.') + 1), FIELD_EVENTS) then Result:= dkOther;
    fhsRefused:
      begin
        var LRegion: TDlfrRegion;
        var LReason: string;
        if (FindDlfrRegion(AText, AItem.RegionId, LRegion, LReason) = drsEdited) and (not LRegion.Volatile) and not IsSameByHand(AItem) then
          Result:= dkEdited;
      end;
  end;
end;

{ The dataset the item belongs to: itself for OnCalcFields, else the one of the field. }
function DatasetOf(const AForm: TDfmrForm; const AOwner: string): TDfmrDataset;
begin
  Result:= Default(TDfmrDataset);
  for var LDataset: TDfmrDataset in AForm.Datasets do
  begin
    if SameText(LDataset.Name, AOwner) then Exit(LDataset);
    for var LField: TDfmrField in LDataset.Fields do
    begin
      if SameText(LField.CompName, AOwner) then Exit(LDataset);
    end;
  end;
end;

{ SEVERITY, LONGNAME; '' when the handler does everything the stored code does. }
function MissingText(const AForm: TDfmrForm; const APlan: TFrhPlan; const AItem: TFrhItem; const AOwner: string): string;
begin
  Result:= '';
  var LRegion: TDlfrRegion;
  var LReason: string;
  if FindDlfrRegion(APlan.NewText, AItem.RegionId, LRegion, LReason) = drsAbsent then Exit;
  var LNames: TArray<string>:= MissingAssignments(LRegion.Content(APlan.NewText), APlan.OldText, AItem.Target, DatasetOf(AForm, AOwner));
  if Length(LNames) > MOST_SHOWN then LNames:= Copy(LNames, 0, MOST_SHOWN) + [Format('%d more', [Length(LNames) - MOST_SHOWN])];
  Result:= string.Join(', ', LNames);
end;

{ 1-based line of the method in the implementation; 1 when it is not found. }
function LineOfMethod(const AText, AMethod: string): Integer;
begin
  var LMatch: TMatch:= TRegEx.Match(AText, Format(METHOD_HEAD, [TRegEx.Escape(AMethod)]), [roIgnoreCase, roMultiLine]);
  Result:= 1;
  if not LMatch.Success then Exit;
  for var I: Integer:= 1 to LMatch.Index - 1 do
  begin
    if AText[I] = #10 then Inc(Result);
  end;
end;

function FindingsOf(const ACtx: TV151FileCtx; const APlan: TFrhPlan): TArray<TLintFinding>;
begin
  Result:= nil;
  var LFacts: ISchemaFacts:= nil;
  var LForm: TDfmrForm:= LoadDfmForm(ACtx.DfmPath);
  for var LItem: TFrhItem in APlan.Items do
  begin
    var LKind: TDriftKind:= KindOf(LItem, APlan.OldText);
    if LKind = dkNone then Continue;
    var LOwner: string:= LItem.RegionId.Substring(0, LItem.RegionId.LastIndexOf('.'));
    var LMessage: string:= '';
    case LKind of
      dkOld: LMessage:= Format(MSG_OLD, [LItem.Target, LItem.RegionId]);
      dkEdited: LMessage:= Format(MSG_EDITED, [LItem.Target, LItem.RegionId]);
      dkOther:
        begin
          var LMissing: string:= MissingText(LForm, APlan, LItem, LOwner);
          if LMissing = '' then Continue;
          LMessage:= Format(MSG_OTHER, [LItem.Target, LItem.RegionId, LMissing]);
        end;
    end;
    if LFacts = nil then LFacts:= FactsOf(ACtx);
    if (LFacts <> nil) and Excepted(LFacts, RULE_HANDLER_DRIFT, ChangeFileExt(ExtractFileName(ACtx.Path), '') + '.' + LOwner, '', '') then Continue;
    Result:= Result + [FindingAt(RULE_HANDLER_DRIFT, LMessage, ACtx.Path, LineOfMethod(APlan.OldText, LItem.Target), 1, 1)];
  end;
end;

function CheckHandlerDrift(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  if (ACtx.DfmPath = '') or not HasEvents(ACtx.DfmPath) then Exit;
  var LNote: string;
  var LRepo: TFDConnection:= OpenSchemaRepository(SchemaRepositoryOf(ACtx.Store), LNote);
  if LRepo = nil then Exit;
  try
    try
      Result:= FindingsOf(ACtx, PlanHandlers(LRepo, ACtx.DfmPath, ''));
    except
      { a form or unit the planner cannot read, or a repository that is too old: nothing is known about its handlers }
      on EDfmReadError do Result:= nil;
      on EDlfrError do Result:= nil;
      on ERepoError do Result:= nil;
    end;
  finally
    LRepo.Free;
  end;
end;

end.
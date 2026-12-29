unit DRagLint.V290.NewaActiveData;

{ dataset-active-in-form: a dataset saved as open, or a database connection saved as connected. Creating the form opens the database, with
  the settings of the developer, and an error there stops the form before any code of it runs.

  THE CLASS DECIDES, not the name of the property: many components have an Active that opens nothing (a printer link, a page, a timer). The
  class is followed to TDataSet or TCustomConnection in the project and in the library index. Only when that way is not known the name of
  the class decides (IsDbAccessClass), as in the default policy of disallowed-dfm-property. That policy leaves the property to this rule
  while this rule is on.

  SILENT for a dataset that keeps its rows in memory, unless it fetches them from a provider, and for a component whose stored-usage
  property says that the setting is not for the running program. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a form file opens a dataset or a connection.</summary>
  RULE_ACTIVE_DATA = 'dataset-active-in-form';

/// <summary>Whether the run reports the rule.</summary>
/// <param name="ACtx">The file being linted.</param>
/// <returns>True when it is enabled, or the one rule of the run.</returns>
function WantsActiveData(const ACtx: TV151FileCtx): Boolean;

/// <summary>Finds datasets and connections that a form file opens.</summary>
/// <param name="ACtx">The file being linted; DfmPath names the form file.</param>
/// <returns>One finding per component, on the property in the form file.</returns>
function CheckActiveData(const ACtx: TV151FileCtx): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.Encoding,
  System.SysUtils
  , System.StrUtils
  , DRagLint.Core.FormText
  , DRagLint.Lint.RefTypeRules
  , DRagLint.V151.Dfm.Common
  , DRagLint.V151.DFMB.Support
  , DRagLint.V154.DFM.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- names of severities and categories
  ;

const
  PROP_ACTIVE = 'Active';
  PROP_CONNECTED = 'Connected';
  STORED_USAGE = 'StoredUsage';
  AT_RUN_TIME = 'auRunTime';
  PROP_PROVIDER = 'ProviderName';
  BASE_DATASET = 'TDataSet';
  BASE_CONNECTION = 'TCustomConnection';
  MEMORY_BASES: array[0..4] of string = ('TFDCustomMemTable', 'TCustomClientDataSet', 'TdxCustomMemData', 'TkbmCustomMemTable', 'TVirtualTable');
  MSG_DATASET = '%s (%s) is saved with Active = True: creating %s opens the database and reads the data before any code of the form runs. ' +
    'Set it to False in the form file and open the dataset in code';
  MSG_CONNECTION = '%s (%s) is saved with Connected = True: creating %s connects to the database, with the settings saved in the form file, before any ' +
    'code of the form runs. Set it to False in the form file and connect in code';

function WantsActiveData(const ACtx: TV151FileCtx): Boolean;
begin
  Result:= (SameText(ACtx.NarrowRule, RULE_ACTIVE_DATA) or ACtx.Cfg.IsEnabled(RULE_ACTIVE_DATA)) and ACtx.Wants(RULE_ACTIVE_DATA);
end;

{ The answer of the two indexes; when they do not know the class, AByName. }
function IsA(const ACtx: TV151FileCtx; const AClass, ABase: string; AByName: Boolean): Boolean;
begin
  if SameText(AClass, ABase) then Exit(True);
  var LAnswer: TDescent:= if ACtx.Store = nil then tdUnknown else TypeDescendsFrom(ACtx.Store, ACtx.LibStore, AClass, ABase);
  Result:= (LAnswer = tdYes) or (LAnswer = tdUnknown) and AByName;
end;

function KeepsRowsInMemory(const ACtx: TV151FileCtx; const AObject: TDfmObj): Boolean;
begin
  var LClass: string:= ClassLeaf(AObject.ClsName);
  Result:= IsStoredDataClass(LClass);
  for var LBase: string in MEMORY_BASES do Result:= Result or IsA(ACtx, LClass, LBase, False);
  Result:= Result and not AObject.Has(PROP_PROVIDER);
end;

{ FireDAC: ActiveStoredUsage / ConnectedStoredUsage without auRunTime keeps the setting for the designer. }
function IsForDesignerOnly(const AObject: TDfmObj; const AProperty: string): Boolean;
begin
  Result:= AObject.Has(AProperty + STORED_USAGE) and not ContainsText(AObject.Val(AProperty + STORED_USAGE), AT_RUN_TIME);
end;

{ The property that opens the database when the form is created; '' when none does. }
function OpeningProperty(const ACtx: TV151FileCtx; const AObject: TDfmObj): string;
begin
  Result:= '';
  var LClass: string:= ClassLeaf(AObject.ClsName);
  var LIsConnectionName: Boolean:= ContainsText(LClass, 'Connection') or ContainsText(LClass, 'Database');
  if BoolPropIs(AObject, PROP_CONNECTED, True) and not IsForDesignerOnly(AObject, PROP_CONNECTED) and
    IsA(ACtx, LClass, BASE_CONNECTION, IsDbAccessClass(LClass) and LIsConnectionName) then Exit(PROP_CONNECTED);
  if BoolPropIs(AObject, PROP_ACTIVE, True) and not IsForDesignerOnly(AObject, PROP_ACTIVE) and
    IsA(ACtx, LClass, BASE_DATASET, IsDbAccessClass(LClass) and not LIsConnectionName) and not KeepsRowsInMemory(ACtx, AObject) then Exit(PROP_ACTIVE);
end;

function FindingOf(const ACtx: TV151FileCtx; const AObject: TDfmObj; const AProperty, AForm: string): TLintFinding;
begin
  var LProperty: TDfmProp:= AObject.Props[AObject.IndexOfProp(AProperty)];
  Result:= Default(TLintFinding);
  Result.RuleId:= RULE_ACTIVE_DATA;
  Result.Severity:= ACtx.Cfg.ApplySeverity(RULE_ACTIVE_DATA, V210_WARNING);
  Result.FilePath:= ACtx.DfmPath;
  Result.StartLine:= LProperty.Line;
  Result.StartCol:= LProperty.Col;
  Result.EndLine:= LProperty.Line;
  Result.EndCol:= LProperty.Col + Length(AProperty);
  Result.SymbolName:= AObject.ObjName;
  Result.Message:= Format(if AProperty = PROP_ACTIVE then MSG_DATASET else MSG_CONNECTION, [AObject.ObjName, AObject.ClsName, AForm]);
end;

function CheckActiveData(const ACtx: TV151FileCtx): TArray<TLintFinding>;
var
  LModel: TDfmModel;
begin
  Result:= nil;
  if (ACtx.DfmPath = '') or not WantsActiveData(ACtx) then Exit;
  try
    LModel:= TDfmModel.Parse(TSourcePage.ByteText(ReadFormBytes(ACtx.DfmPath)));
  except  // dl:ok bare-except@8f3b, try-except-swallowed@8f3b -- REVIEWED 2026-12-26 NEWRULE29-A: an unreadable form file keeps the rule silent: no finding beats a false finding
    Exit;
  end;
  try
    for var LObject: TDfmObj in LModel.All do
    begin
      var LProperty: string:= OpeningProperty(ACtx, LObject);
      if LProperty <> '' then Result:= Result + [FindingOf(ACtx, LObject, LProperty, LModel.All[0].ClsName)];
    end;
  finally
    LModel.Free;
  end;
end;

end.
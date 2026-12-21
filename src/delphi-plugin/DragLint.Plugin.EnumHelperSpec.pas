unit DragLint.Plugin.EnumHelperSpec;

{ Enum Record Helper dialog fields (2.1 row F04): the pure part of DragLint.Plugin.Cmd.EnumHelper, kept free of
  ToolsAPI so DLTester can check the command line the dialog builds (area v210f04). }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb.</summary>
  ENUM_HELPER_VERB = 'create-enum-helper';

/// <summary>The dialog fields of Enum Record Helper: enum name, method checklist, ToString style.</summary>
/// <param name="pQName">The qualified enum name to pre-fill ('' when unknown).</param>
/// <returns>Three fields: --qname (required edit), --methods (checklist, all checked), --tostring (combo, rtti).</returns>
/// <remarks>Field order is the command-line order: `create-enum-helper --db D --qname Q --methods a,b --tostring rtti`.</remarks>
function EnumHelperFields(const pQName: string): TArray<TRefactorField>;

implementation

uses
  System.SysUtils;

const
  TOSTRING_RTTI = 'rtti';
  TOSTRING_CASE = 'case';

{ The methods the engine can generate (create-enum-helper --methods), in the engine's order. }
function EnumHelperMethodNames: TArray<string>;
begin
  Result:= ['tobyte', 'frombyte', 'tointeger', 'frominteger', 'tostring', 'fromstring'];
end;

function EnumHelperFields(const pQName: string): TArray<TRefactorField>;
begin
  var Q: TRefactorField:= TRefactorField.Edit('Enum type (qualified name)', '--qname', pQName, True);
  var M: TRefactorField:= Default(TRefactorField);
  M.Caption:= 'Methods';
  M.Flag:= '--methods';
  M.Kind:= rfkChecklist;
  M.Items:= EnumHelperMethodNames;
  M.Value:= string.Join(',', M.Items);
  var S: TRefactorField:= Default(TRefactorField);
  S.Caption:= 'ToString via';
  S.Flag:= '--tostring';
  S.Kind:= rfkCombo;
  S.Items:= [TOSTRING_RTTI, TOSTRING_CASE];
  S.Value:= TOSTRING_RTTI;
  Result:= [Q, M, S];
end;

end.

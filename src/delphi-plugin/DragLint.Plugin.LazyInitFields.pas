unit DragLint.Plugin.LazyInitFields;

{ Fields of the Lazy Initialization dialog (2.1 row F09), pure: no ToolsAPI, no VCL, so DLTester links it.
  The shared dialog (DragLint.Plugin.RefactorDialogModel) has no check box kind, so the two switches are combos
  whose value is the flag itself, sent as a positional argument (Flag ''): the scope combo sends '--unit' or
  '--all' and the unit edit after it supplies the name, giving `lazy-init --unit Foo` or `lazy-init --all`. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The scope combo value for one unit (the unit edit then names it).</summary>
  LAZY_SCOPE_UNIT = '--unit';
  /// <summary>The scope combo value for every unit with an initialization section.</summary>
  LAZY_SCOPE_ALL = '--all';
  /// <summary>The defer combo value that moves the call to the first use (one unit only).</summary>
  LAZY_DEFER_ON = '--defer';

/// <summary>The input fields of the Lazy Initialization dialog, top to bottom.</summary>
/// <param name="pUnitName">The unit of the active editor ('' = none: the scope starts at --all).</param>
/// <returns>Scope combo (--unit | --all), unit name edit, routine name edit (--name, optional), defer combo ('' | --defer).</returns>
/// <remarks>Arguments follow in this order, so a unit scope reads `--unit <name>`. A blank defer value adds nothing;
/// --defer with --all is refused by the engine and shown in the dialog banner.</remarks>
function LazyInitFields(const pUnitName: string): TArray<TRefactorField>;

/// <summary>The unit name of a source file: the file name without directory and extension.</summary>
/// <param name="pFileName">The active editor file ('' = none).</param>
/// <returns>The unit name, '' when pFileName is empty or not a .pas file.</returns>
function UnitNameOfFile(const pFileName: string): string;

implementation

uses
  System.SysUtils;

function LazyInitFields(const pUnitName: string): TArray<TRefactorField>;
begin
  var Scope: TRefactorField:= Default(TRefactorField);
  Scope.Caption:= 'Scope (--unit = the unit below, --all = every unit)';
  Scope.Kind:= rfkCombo;
  Scope.Items:= [LAZY_SCOPE_UNIT, LAZY_SCOPE_ALL];
  Scope.Value:= if pUnitName = '' then LAZY_SCOPE_ALL else LAZY_SCOPE_UNIT;
  var Defer: TRefactorField:= Default(TRefactorField);
  Defer.Caption:= 'Defer: move the call to first use (--defer, one unit)';
  Defer.Kind:= rfkCombo;
  Defer.Items:= ['', LAZY_DEFER_ON];
  Result:= [
    Scope,
    TRefactorField.Edit('Unit', '', pUnitName, False),
    TRefactorField.Edit('Routine name (blank = engine default)', '--name', '', False),
    Defer];
end;

function UnitNameOfFile(const pFileName: string): string;
begin
  Result:= '';
  if SameText(ExtractFileExt(pFileName), '.pas') then Result:= ChangeFileExt(ExtractFileName(pFileName), '');
end;

end.

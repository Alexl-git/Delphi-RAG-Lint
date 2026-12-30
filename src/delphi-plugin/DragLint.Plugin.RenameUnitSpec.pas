unit DragLint.Plugin.RenameUnitSpec;

{ Pure part of the Rename Unit command (2.13): the dialog fields, their command line and the path the unit gets. No ToolsAPI and no VCL, so DLTester
  links it; the command unit DragLint.Plugin.Cmd.RenameUnit holds the IDE glue. }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The engine verb of Rename Unit; --kind unit is a fixed argument.</summary>
  RENAME_UNIT_VERB = 'rename';
  /// <summary>The command as the user knows it.</summary>
  RENAME_UNIT_WHAT = 'Rename Unit';

/// <summary>The fields of the Rename Unit dialog: the new name, and which other projects of the open group change too.</summary>
/// <param name="pUnitFile">The unit in the editor; its name is the start value.</param>
/// <param name="pOtherProjects">The other .dproj files of the open project group; none = no second field.</param>
/// <returns>The field list for TRefactorDialogSpec.Fields.</returns>
/// <remarks>No project is checked at first: the preview names each one that compiles the unit too and would keep the old name.</remarks>
function RenameUnitFields(const pUnitFile: string; const pOtherProjects: TArray<string>): TArray<TRefactorField>;

/// <summary>The command line of the values.</summary>
/// <param name="pValues">The current values, one per field.</param>
/// <param name="pArgs">--to and one --also-project per checked project.</param>
/// <returns>'' or why Preview cannot run.</returns>
function RenameUnitArgs(const pValues: TArray<string>; out pArgs: TArray<string>): string;

/// <summary>The path of the unit after the rename.</summary>
/// <param name="pUnitFile">Its present path.</param>
/// <param name="pNewName">The new name.</param>
/// <returns>The path in the same folder.</returns>
function RenamedUnitFile(const pUnitFile, pNewName: string): string;

/// <summary>Whether the unit has its new name on disk, so that the editor has to follow it.</summary>
/// <param name="pUnitFile">Its path before the rename.</param>
/// <param name="pNewFile">Its path after it.</param>
/// <returns>True also when only upper and lower case changed; False when the rename was not written.</returns>
/// <remarks>An editor that keeps the old spelling gives the file its old name back when it saves.</remarks>
function IsRenamedOnDisk(const pUnitFile, pNewFile: string): Boolean;

/// <summary>The line in Messages after a rename: what to do when the Project Manager is behind, and how to take the rename back.</summary>
/// <param name="pNewFile">The path of the unit under its new name.</param>
/// <returns>One line of text.</returns>
/// <remarks>RAD Studio still has the project in memory when the undo runs on disk: it asks for each open file, and the tab of the new name stays.</remarks>
function RenamedNote(const pNewFile: string): string;

implementation

uses
  System.SysUtils;

const
  FIELD_NAME = 0;
  FIELD_PROJECTS = 1;
  AFTER_RENAME = 'drag-lint: the unit is %s now. If the Project Manager still shows the old name, reopen the project: File > Reopen. ' +
    'To take the rename back, close the project first, then run: drag-lint undo-change --in "%s"';

function RenameUnitFields(const pUnitFile: string; const pOtherProjects: TArray<string>): TArray<TRefactorField>;
begin
  Result:= [TRefactorField.Edit('New name', '--to', ChangeFileExt(ExtractFileName(pUnitFile), ''), True)];
  if pOtherProjects = nil then Exit;
  var Others:= Default(TRefactorField);
  Others.Caption:= 'Change also in';
  Others.Flag:= '--also-project';
  Others.Kind:= rfkChecklist;
  Others.Items:= pOtherProjects;
  Result:= Result + [Others];
end;

function RenameUnitArgs(const pValues: TArray<string>; out pArgs: TArray<string>): string;
begin
  pArgs:= nil;
  if (pValues = nil) or (pValues[FIELD_NAME].Trim = '') then Exit('Enter the new name of the unit.');
  pArgs:= ['--to', pValues[FIELD_NAME].Trim];
  Result:= '';
  if Length(pValues) <= FIELD_PROJECTS then Exit;
  for var Project in pValues[FIELD_PROJECTS].Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    pArgs:= pArgs + ['--also-project', Project];
end;

function RenamedUnitFile(const pUnitFile, pNewName: string): string;
begin
  Result:= ExtractFilePath(pUnitFile) + pNewName.Trim + ExtractFileExt(pUnitFile);
end;

function IsRenamedOnDisk(const pUnitFile, pNewFile: string): Boolean;
var
  Found: TSearchRec;
begin
  if not SameText(pUnitFile, pNewFile) and FileExists(pUnitFile) then Exit(False);
  Result:= FindFirst(pNewFile, faAnyFile, Found) = 0;
  if not Result then Exit;
  Result:= CompareStr(Found.Name, ExtractFileName(pNewFile)) = 0; { as it is spelled on disk }
  FindClose(Found);
end;

function RenamedNote(const pNewFile: string): string;
begin
  Result:= Format(AFTER_RENAME, [ChangeFileExt(ExtractFileName(pNewFile), ''), pNewFile]);
end;

end.

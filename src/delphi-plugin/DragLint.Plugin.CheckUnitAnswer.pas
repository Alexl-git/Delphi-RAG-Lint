unit DragLint.Plugin.CheckUnitAnswer;

{ What a `check-unit --format json` answer says about ANOTHER file (1.69).

  Since 1.69 check-unit reports a compile that stopped in a unit the checked one
  uses: exit 1 and the errors under their own file. The plugin asks about the
  unit in the editor, so such an error must name the file it is in and must never
  be shown as an error of the checked unit.

  No VCL and no ToolsAPI here, so DLTester area v169checkunit pins it. }

interface

uses
  System.JSON;

/// <summary>Says which other file stopped the compile of a checked unit.</summary>
/// <param name="pAnswer">The parsed JSON array of check-unit; nil or another value gives ''.</param>
/// <param name="pUnitPath">The unit check-unit was asked about; compared by file name.</param>
/// <returns>'' when no error lies outside the unit; else one sentence with the file, line, code and message of the
/// first one, saying that the unit itself was not fully checked. An unreadable compiler message (file '') is said so.</returns>
/// <remarks>Pure; thread-safe.</remarks>
function CompileStoppedElsewhere(const pAnswer: TJSONValue; const pUnitPath: string): string;

/// <summary>True when one answer row is about a file other than the checked unit.</summary>
/// <param name="pRow">One object of the answer.</param>
/// <param name="pUnitPath">The checked unit; compared by file name.</param>
/// <returns>False for a row without a "file" value (an engine before 1.69).</returns>
/// <remarks>Pure; thread-safe.</remarks>
function IsOtherFileRow(const pRow: TJSONObject; const pUnitPath: string): Boolean;

implementation

uses
  System.SysUtils;

function IsOtherFileRow(const pRow: TJSONObject; const pUnitPath: string): Boolean;
begin
  var Path: string;
  Result:= pRow.TryGetValue<string>('file', Path) and not SameText(ExtractFileName(Path), ExtractFileName(pUnitPath));
end;

function CompileStoppedElsewhere(const pAnswer: TJSONValue; const pUnitPath: string): string;
begin
  Result:= '';
  if pAnswer is not TJSONArray then Exit;
  for var Item: TJSONValue in TJSONArray(pAnswer) do
  begin
    if Item is not TJSONObject then Continue;
    var Row: TJSONObject:= TJSONObject(Item);
    if not (IsOtherFileRow(Row, pUnitPath) and SameText(Row.GetValue<string>('severity', ''), 'Error')) then Continue;
    var Path: string:= Row.GetValue<string>('file', '');
    var What: string:= Row.GetValue<string>('code', '') + ' ' + Row.GetValue<string>('message', '');
    Result:= if Path = '' then 'The compile failed and the compiler did not say where: ' + What
             else Format('The compile stopped in another file, %s(%d): %s', [ExtractFileName(Path), Row.GetValue<Integer>('line', 0), What]);
    Exit(Result + '. ' + ExtractFileName(pUnitPath) + ' itself was not fully checked.');
  end;
end;

end.
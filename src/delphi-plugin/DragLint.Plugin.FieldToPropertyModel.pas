unit DragLint.Plugin.FieldToPropertyModel;

{ 2.1 row F07: the pure part of Convert Public Field to Property at Cursor (no ToolsAPI, no VCL), so the text, the
  in-buffer preview document and the apply sentinel are DLTester-testable. The edit itself stays IDE-only (owner Q4:
  no engine verb); the shared refactor dialog shows the preview and its runner writes the editor buffer. }

interface

const
  /// <summary>The apply_cmd of an in-buffer preview; the IDE runner recognises it and writes the editor buffer instead of
  /// starting a process.</summary>
  FIELD_TO_PROPERTY_APPLY_CMD = 'drag-lint:in-buffer field-to-property';

/// <summary>The two lines that replace a field line.</summary>
/// <param name="pIndent">The field line's leading white space.</param>
/// <param name="pName">The field name.</param>
/// <param name="pType">The field type text.</param>
/// <returns>'FName: TType;' CRLF 'property Name: TType read FName write FName;', both indented as the field.</returns>
function FieldToPropertyText(const pIndent, pName, pType: string): string;

/// <summary>The refactor-preview/1 document of the in-buffer edit: one file, one hunk, apply_cmd the sentinel.</summary>
/// <param name="pFile">The edited file (shown in the file list).</param>
/// <param name="pRow">1-based row of the field line.</param>
/// <param name="pOldLine">The field line as it is now.</param>
/// <param name="pNewText">FieldToPropertyText of it.</param>
/// <returns>The JSON text, parseable by ParseRefactorPreview.</returns>
function FieldToPropertyPreviewJson(const pFile: string; pRow: Integer; const pOldLine, pNewText: string): string;

implementation

uses
  System.SysUtils,
  System.JSON;

const
  NEW_LINES = 2;

function FieldToPropertyText(const pIndent, pName, pType: string): string;
begin
  Result:= Format('%sF%s: %s;', [pIndent, pName, pType]) + sLineBreak +
    Format('%sproperty %s: %s read F%s write F%s;', [pIndent, pName, pType, pName, pName]);
end;

function FieldToPropertyPreviewJson(const pFile: string; pRow: Integer; const pOldLine, pNewText: string): string;
begin
  var Hunk: TJSONObject:= TJSONObject.Create;
  Hunk.AddPair('old_start', TJSONNumber.Create(pRow));
  Hunk.AddPair('old_lines', TJSONNumber.Create(1));
  Hunk.AddPair('new_start', TJSONNumber.Create(pRow));
  Hunk.AddPair('new_lines', TJSONNumber.Create(NEW_LINES));
  Hunk.AddPair('text', '-' + pOldLine + #10 + '+' + pNewText.Replace(#13#10, #10 + '+'));
  var Hunks: TJSONArray:= TJSONArray.Create;
  Hunks.AddElement(Hunk);
  var FileObj: TJSONObject:= TJSONObject.Create;
  FileObj.AddPair('path', pFile);
  FileObj.AddPair('encoding', 'ansi');
  FileObj.AddPair('line_break', 'crlf');
  FileObj.AddPair('hunks', Hunks);
  var Files: TJSONArray:= TJSONArray.Create;
  Files.AddElement(FileObj);
  var Root: TJSONObject:= TJSONObject.Create;
  try
    Root.AddPair('schema', 'refactor-preview/1');
    Root.AddPair('verb', 'field-to-property');
    Root.AddPair('target', pFile + ':' + IntToStr(pRow));
    Root.AddPair('files', Files);
    Root.AddPair('apply_cmd', FIELD_TO_PROPERTY_APPLY_CMD);
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

end.

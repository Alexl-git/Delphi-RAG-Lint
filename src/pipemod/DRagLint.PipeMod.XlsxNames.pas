unit DRagLint.PipeMod.XlsxNames;

{ drag-lint 2.4 lane XLSXW24 (spec 2026-12-22-field-import-excel-write-design.md 6.1 / 6.3 / 6.4): the Excel limits
  and the sheet-name rule, shared by the Excel module's writer (dl-data-excel.exe) and the host (`data export --to
  excel` prints the sheet names and refuses what cannot fit before anything is written). Pure: no file, no Excel. }

interface

const
  /// <summary>Data rows per sheet (row 1 is the header): Excel's 1 048 576 rows minus one.</summary>
  XLSX_MAX_DATA_ROWS = 1_048_575;
  /// <summary>Columns per sheet (A .. XFD).</summary>
  XLSX_MAX_COLUMNS = 16384;
  /// <summary>Characters in a sheet name.</summary>
  XLSX_MAX_SHEET_NAME = 31;

/// <summary>The sheet name of a table (6.3).</summary>
/// <param name="pTable">The table name.</param>
/// <param name="pIndex">1-based table order (an empty name becomes Sheet&lt;N&gt;).</param>
/// <param name="pEarlier">Sheet names already given in this workbook.</param>
/// <returns>Every [ ] : * ? / \ and control character becomes _, so does a leading / trailing apostrophe; cut to 31
/// characters; empty -> Sheet&lt;N&gt;; a name equal (case-insensitive) to an earlier one or to History gets ~2, ~3 ...
/// with the base cut so the result stays within 31 characters.</returns>
function XlsxSheetName(const pTable: string; pIndex: Integer; const pEarlier: TArray<string>): string;

/// <summary>The sheet names of tables written in this order (XlsxSheetName applied one after another).</summary>
/// <param name="pTables">The tables.</param>
/// <returns>One sheet name per table.</returns>
function XlsxSheetNames(const pTables: TArray<string>): TArray<string>;

/// <summary>The workbook a `data export --to excel` writes: &lt;output&gt;\&lt;leaf of output&gt;.xlsx (6.1).</summary>
/// <param name="pOutDir">The output folder (full path, no trailing delimiter).</param>
/// <returns>The workbook path.</returns>
function XlsxWorkbookOf(const pOutDir: string): string;

implementation

uses
  System.SysUtils;

const
  BAD_CHARS: string = '[]:*?/\';
  RESERVED = 'History';
  XLSX_EXT = '.xlsx';

function XlsxSheetName(const pTable: string; pIndex: Integer; const pEarlier: TArray<string>): string;
var
  VBase: string;
  VSuffix: string;
  VNumber: Integer;

  function Taken(const pName: string): Boolean;
  begin
    Result := SameText(pName, RESERVED);
    for var VName in pEarlier do
      if SameText(VName, pName) then
        Exit(True);
  end;

begin
  VBase := pTable;
  for var i := 1 to Length(VBase) do
    if BAD_CHARS.Contains(VBase[i]) or (VBase[i] < ' ') then
      VBase[i] := '_';
  VBase := Copy(VBase, 1, XLSX_MAX_SHEET_NAME);
  if (VBase <> '') and (VBase[1] = '''') then
    VBase[1] := '_';
  if (VBase <> '') and (VBase[Length(VBase)] = '''') then
    VBase[Length(VBase)] := '_';
  if VBase = '' then
    VBase := 'Sheet' + IntToStr(pIndex);
  Result := VBase;
  VNumber := 1;
  while Taken(Result) do
  begin
    Inc(VNumber);
    VSuffix := '~' + IntToStr(VNumber);
    Result := Copy(VBase, 1, XLSX_MAX_SHEET_NAME - Length(VSuffix)) + VSuffix;
  end;
end;

function XlsxSheetNames(const pTables: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var i := 0 to High(pTables) do
    Result := Result + [XlsxSheetName(pTables[i], i + 1, Result)];
end;

function XlsxWorkbookOf(const pOutDir: string): string;
begin
  Result := IncludeTrailingPathDelimiter(pOutDir) + ExtractFileName(ExcludeTrailingPathDelimiter(pOutDir)) + XLSX_EXT;
end;

end.

unit DLT.T3s6.Common;

/// <summary>Shared helpers of the t3s6 twins (DTEST3 slice 6, 1.67): a small CSV reader for the forms-csv runners (run_formsmap, run_formsmap_dfm_nav_facts), the engine count lines of `schema`, and a pwsh child runner.</summary>
/// <remarks>Every engine call of the t3s6 twins is a SPAWNED engine (DLT.T3s1.Common TT3.Go: the lane engine exactly as the runners get it with -Exe), because the runners they replace call the exe as a process and their assertions depend on fresh-process state (index, caches, rule loading, DRAGLINT_* environment). Scratch folders come from TC4Fx (run root, hygiene rule). Nothing here runs dcc or msbuild.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>The v6 forms-csv table: header names and data rows, read the way the runners' ConvertFrom-Csv -Header does.</summary>
  TFormsCsv = record
    /// <summary>Non-empty CRLF-separated lines of the file (header first, provenance footer last).</summary>
    Lines: TArray<string>;
    /// <summary>Cells of every line between the header and the footer.</summary>
    Rows: TArray<TArray<string>>;
    /// <summary>Whether the table has the given column and a row of that form (case-sensitive form name, like -ceq).</summary>
    /// <param name="pForm">Form name.</param>
    /// <returns>True when a row exists.</returns>
    function HasRow(const pForm: string): Boolean;
    /// <summary>One cell of the FIRST row of a form (the runners' Select-Object -First 1).</summary>
    /// <param name="pForm">Form name (case-sensitive).</param>
    /// <param name="pCol">Column name of the v6 header.</param>
    /// <returns>The cell text; empty for a missing row or column (PowerShell reads $null, and $null -eq 'x' is false).</returns>
    function Cell(const pForm, pCol: string): string;
    /// <summary>Number of rows of a form (case-sensitive).</summary>
    /// <param name="pForm">Form name.</param>
    /// <returns>The row count.</returns>
    function CountOf(const pForm: string): Integer;
  end;

  /// <summary>Static helpers shared by the t3s6 twins.</summary>
  TT3s6 = class
  public
    /// <summary>The v6 forms-csv header line.</summary>
    /// <returns>The header text, comma separated.</returns>
    class function V6Header: string;
    /// <summary>Splits a CSV line into cells (quoted cells, doubled quotes).</summary>
    /// <param name="pLine">One line.</param>
    /// <returns>The cells.</returns>
    class function SplitLine(const pLine: string): TArray<string>;
    /// <summary>Parses forms-csv text: lines split on CRLF, the header, the data rows and the footer.</summary>
    /// <param name="pText">The file text.</param>
    /// <param name="pFooterRows">Number of trailing lines that are not data rows (the footer: 1; nav_facts keeps it: 0).</param>
    /// <returns>The table.</returns>
    class function ParseFormsCsv(const pText: string; pFooterRows: Integer): TFormsCsv;
    /// <summary>Reads the count of one table from `schema` text: the runners' (?m)^\s*name \((\d+) rows\).</summary>
    /// <param name="pSchemaText">The text printed by `schema --db`.</param>
    /// <param name="pTable">Table name.</param>
    /// <returns>The row count; -1 when the table line is absent.</returns>
    class function SchemaRows(const pSchemaText, pTable: string): Integer;
  end;

implementation

uses
  System.Classes,
  System.RegularExpressions;

function TFormsCsv.HasRow(const pForm: string): Boolean;
begin
  Result:= CountOf(pForm) > 0;
end;

function TFormsCsv.CountOf(const pForm: string): Integer;
begin
  Result:= 0;
  for var R: TArray<string> in Rows do
    if (Length(R) > 1) and (R[1] = pForm) then
      Inc(Result);
end;

function TFormsCsv.Cell(const pForm, pCol: string): string;
begin
  Result:= '';
  var Cols: TArray<string>:= TT3s6.V6Header.Split([',']);
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(Cols) do
    if SameText(Cols[I], pCol) then
      Idx:= I;
  if Idx < 0 then
    Exit;
  for var R: TArray<string> in Rows do
    if (Length(R) > 1) and (R[1] = pForm) then
    begin
      if Idx <= High(R) then
        Result:= R[Idx];
      Exit;
    end;
end;

class function TT3s6.V6Header: string;
begin
  Result:= '#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes,Launch proof,Proved launch path,Unproved reason';
end;

class function TT3s6.SplitLine(const pLine: string): TArray<string>;
begin
  Result:= nil;
  var Cell: TStringBuilder:= TStringBuilder.Create;
  try
    var InQ: Boolean:= False;
    var I: Integer:= 1;
    while I <= Length(pLine) do
    begin
      var C: Char:= pLine[I];
      if InQ then
      begin
        if C <> '"' then
          Cell.Append(C)
        else if (I < Length(pLine)) and (pLine[I + 1] = '"') then
        begin
          Cell.Append('"');
          Inc(I);
        end
        else
          InQ:= False;
      end
      else if C = '"' then
        InQ:= True
      else if C = ',' then
      begin
        Result:= Result + [Cell.ToString];
        Cell.Clear;
      end
      else
        Cell.Append(C);
      Inc(I);
    end;
    Result:= Result + [Cell.ToString];
  finally
    Cell.Free;
  end;
end;

class function TT3s6.ParseFormsCsv(const pText: string; pFooterRows: Integer): TFormsCsv;
begin
  Result.Lines:= nil;
  Result.Rows:= nil;
  for var L: string in pText.Split([#13#10]) do
    if L <> '' then
      Result.Lines:= Result.Lines + [L];
  for var I: Integer:= 1 to High(Result.Lines) - pFooterRows do
    Result.Rows:= Result.Rows + [SplitLine(Result.Lines[I])];
end;

class function TT3s6.SchemaRows(const pSchemaText, pTable: string): Integer;
begin
  Result:= -1;
  var M: TMatch:= TRegEx.Match(pSchemaText, '(?m)^\s*' + TRegEx.Escape(pTable) + ' \((\d+) rows\)');
  if M.Success then
    Result:= StrToInt(M.Groups[1].Value);
end;

end.

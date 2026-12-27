unit DRagLint.Sql.WideBind;

/// <summary>The one way to give a FireDAC query a text value: as UTF-16, so letters outside the ANSI code page of the machine survive.</summary>
/// <remarks>TFDParam.AsString, TFDParam.Value and the Open / ExecSQL / ExecSQLScalar overloads with an array of values make an untyped
/// parameter ftString, which holds an AnsiString: on a Western European Windows every Cyrillic or Greek letter and every emoji becomes '?',
/// in what is stored and in what is looked up. No connection option repairs that: the text is converted when it is assigned.
/// DLTester DLT.V311ansipar.Guard refuses a new bind of that kind anywhere under src. Thread-safety is that of the query passed in.</remarks>

interface

uses
  FireDAC.Comp.Client,
  FireDAC.Stan.Param;

/// <summary>Gives a parameter a text.</summary>
/// <param name="pParam">The parameter; must not be nil.</param>
/// <param name="pText">The text; '' is stored as an empty text, not as NULL.</param>
/// <remarks>A parameter declared wide (ftWideString, ftWideMemo) keeps its type, so a prepared statement stays valid; every other one becomes
/// ftWideString.</remarks>
procedure BindText(const pParam: TFDParam; const pText: string);

/// <summary>Gives a parameter a value of any type; a text goes through BindText.</summary>
/// <param name="pParam">The parameter; must not be nil.</param>
/// <param name="pValue">The value.</param>
procedure BindParam(const pParam: TFDParam; const pValue: Variant);

/// <summary>TFDQuery.Open with values, its texts wide.</summary>
/// <param name="pQuery">The query; it is closed first.</param>
/// <param name="pSql">One statement.</param>
/// <param name="pArgs">The values in the order in which the parameters appear.</param>
/// <exception cref="EFDException">What FireDAC raises on prepare or open.</exception>
procedure OpenWide(const pQuery: TFDQuery; const pSql: string; const pArgs: array of Variant);

/// <summary>TFDConnection.ExecSQL with values, its texts wide.</summary>
/// <param name="pConn">The connection.</param>
/// <param name="pSql">One statement.</param>
/// <param name="pArgs">The values in the order in which the parameters appear.</param>
/// <returns>Rows affected.</returns>
/// <exception cref="EFDException">What FireDAC raises on prepare or execute.</exception>
function ExecWide(const pConn: TFDCustomConnection; const pSql: string; const pArgs: array of Variant): Integer; overload;

/// <summary>TFDQuery.ExecSQL with values, its texts wide.</summary>
/// <param name="pQuery">The query; its statement is replaced.</param>
/// <param name="pSql">One statement.</param>
/// <param name="pArgs">The values in the order in which the parameters appear.</param>
/// <returns>Rows affected.</returns>
/// <exception cref="EFDException">What FireDAC raises on prepare or execute.</exception>
function ExecWide(const pQuery: TFDQuery; const pSql: string; const pArgs: array of Variant): Integer; overload;

/// <summary>TFDConnection.ExecSQLScalar with values, its texts wide.</summary>
/// <param name="pConn">The connection.</param>
/// <param name="pSql">One SELECT.</param>
/// <param name="pArgs">The values in the order in which the parameters appear.</param>
/// <returns>The first column of the first row; Unassigned when there is no row.</returns>
/// <exception cref="EFDException">What FireDAC raises on prepare or execute.</exception>
function ScalarWide(const pConn: TFDCustomConnection; const pSql: string; const pArgs: array of Variant): Variant;

implementation

uses
  System.Variants,
  Data.DB;

{ ftUnknown leaves a value that is no text to FireDAC's own mapping. }
function WideTypes(const pArgs: array of Variant): TArray<TFieldType>;
begin
  SetLength(Result, Length(pArgs));
  for var I: Integer:= 0 to High(pArgs) do
    Result[I]:= if VarIsStr(pArgs[I]) then ftWideString else ftUnknown;
end;

procedure BindText(const pParam: TFDParam; const pText: string);
begin
  if not (pParam.DataType in [ftWideString, ftWideMemo, ftFixedWideChar, ftFmtMemo]) then pParam.DataType:= ftWideString;
  pParam.Value:= pText;
end;

procedure BindParam(const pParam: TFDParam; const pValue: Variant);
begin
  if VarIsStr(pValue) then BindText(pParam, VarToStr(pValue)) else pParam.Value:= pValue;
end;

procedure OpenWide(const pQuery: TFDQuery; const pSql: string; const pArgs: array of Variant);
begin
  pQuery.Open(pSql, pArgs, WideTypes(pArgs));
end;

function ExecWide(const pConn: TFDCustomConnection; const pSql: string; const pArgs: array of Variant): Integer;
begin
  Result:= pConn.ExecSQL(pSql, pArgs, WideTypes(pArgs));
end;

function ExecWide(const pQuery: TFDQuery; const pSql: string; const pArgs: array of Variant): Integer;
begin
  Result:= pQuery.ExecSQL(pSql, pArgs, WideTypes(pArgs));
end;

function ScalarWide(const pConn: TFDCustomConnection; const pSql: string; const pArgs: array of Variant): Variant;
begin
  Result:= pConn.ExecSQLScalar(pSql, pArgs, WideTypes(pArgs));
end;

end.

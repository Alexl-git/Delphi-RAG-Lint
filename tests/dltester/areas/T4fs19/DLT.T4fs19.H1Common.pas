unit DLT.T4fs19.H1Common;

/// <summary>Shared helpers of the helper-h1 twins of DTEST4F slice S19: JSON path reads, array membership and a case-insensitive regex match that mirror what the PowerShell runners do with ConvertFrom-Json objects and the -match operator.</summary>
/// <remarks>Pure functions, no state, no process or file access. Category T4fs19 (no tests here).</remarks>

interface

uses
  System.JSON;

/// <summary>The text of a JSON value at a dotted path.</summary>
/// <param name="pJ">The document; may be nil.</param>
/// <param name="pPath">Dotted path, e.g. a.event.</param>
/// <returns>The value's text; empty when pJ is nil or the path is missing.</returns>
function JText(pJ: TJSONValue; const pPath: string): string;

/// <summary>Whether the JSON array at a path holds a string item.</summary>
/// <param name="pJ">The document; may be nil.</param>
/// <param name="pPath">Dotted path of the array.</param>
/// <param name="pItem">The item text.</param>
/// <returns>True when the array has an item with that text (PowerShell's -contains).</returns>
function ArrHas(pJ: TJSONValue; const pPath, pItem: string): Boolean;

/// <summary>Number of items of the JSON array at a path.</summary>
/// <param name="pJ">The document; may be nil.</param>
/// <param name="pPath">Dotted path of the array.</param>
/// <returns>The item count; 0 when missing.</returns>
function ArrLen(pJ: TJSONValue; const pPath: string): Integer;

/// <summary>Number of "judged" entries whose "why" matches a pattern.</summary>
/// <param name="pJ">A happens-before answer; may be nil.</param>
/// <param name="pPattern">Regular expression.</param>
/// <returns>The count of matching entries.</returns>
function JudgedWhy(pJ: TJSONValue; const pPattern: string): Integer;

/// <summary>PowerShell's -match: a case-insensitive regular expression match anywhere in the text.</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">Regular expression.</param>
/// <returns>True when the pattern matches.</returns>
function Rx(const pText, pPattern: string): Boolean;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

function JText(pJ: TJSONValue; const pPath: string): string;
begin
  Result:= '';
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V <> nil then
    Result:= V.Value;
end;

function ArrHas(pJ: TJSONValue; const pPath, pItem: string): Boolean;
begin
  Result:= False;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if E.Value = pItem then
        Exit(True);
end;

function ArrLen(pJ: TJSONValue; const pPath: string): Integer;
begin
  Result:= 0;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pPath);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

function JudgedWhy(pJ: TJSONValue; const pPattern: string): Integer;
begin
  Result:= 0;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue('judged');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if TRegEx.IsMatch(JText(E, 'why'), pPattern) then
        Inc(Result);
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

end.

unit DRagLint.Refactor.UnitDirectives;

/// <summary>What the compiler directives of a unit mean for a refactoring: object files it links, symbols it defines for itself,
/// and scoped enumerations.</summary>

interface

/// <summary>Whether the unit links an object file with `{$L x.obj}` or `{$LINK x.obj}`.</summary>
/// <param name="AText">The text of the unit.</param>
/// <returns>True when it does: the object file reaches routines of the unit by their names, and only from there.</returns>
function LinksObjectFile(const AText: string): Boolean;

/// <summary>Whether a declaration is one that an object file can name: `cdecl`, `stdcall` or `external`.</summary>
/// <param name="ADeclaration">The heading with its directives.</param>
/// <returns>True for such a heading.</returns>
function IsLinkedDeclaration(const ADeclaration: string): Boolean;

/// <summary>Why a piece of a unit means something else in another unit; '' when nothing speaks against the move.</summary>
/// <param name="AMoved">The text to move.</param>
/// <param name="ASource">The whole text of the unit it stands in.</param>
/// <param name="ATarget">The whole text of the unit it goes to.</param>
/// <returns>The reason, for the user.</returns>
/// <remarks>Two causes: an `{$IFDEF X}` whose X only the source unit defines (itself or through an include file that the target does
/// not name), and an `external` routine that the object files of the source unit hold.</remarks>
function MoveChangesMeaning(const AMoved, ASource, ATarget: string): string;

/// <summary>Whether `{$SCOPEDENUMS ON}` holds at a line, so that `TKind.One` is the only way to write a member.</summary>
/// <param name="ALines">The lines of the unit.</param>
/// <param name="ALine">1-based line.</param>
/// <returns>The state of the last such directive above the line; False when there is none.</returns>
function ScopedEnumsAt(const ALines: TArray<string>; ALine: Integer): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  DRagLint.Core.DelphiName;

function LinksObjectFile(const AText: string): Boolean;
begin
  Result:= TNameRegEx.IsMatch(AText, '\{\$L(INK)?\s', [roIgnoreCase]);
end;

function IsLinkedDeclaration(const ADeclaration: string): Boolean;
begin
  Result:= TNameRegEx.IsMatch(ADeclaration, ';[^;]*\b(cdecl|stdcall|external)\b', [roIgnoreCase]);
end;

function MoveChangesMeaning(const AMoved, ASource, ATarget: string): string;
const
  INCLUDES = '\{\$(?:I|INCLUDE)\s+([^}]+)\}';
begin
  if LinksObjectFile(ASource) and TNameRegEx.IsMatch(AMoved, ';[^;]*\bexternal\b', [roIgnoreCase]) then
    Exit('it is external and the unit links object files with {$L ..}: only that unit can hold it');
  Result:= '';
  var Included: string:= '';
  for var Inc: TMatch in TNameRegEx.Matches(ASource, INCLUDES, [roIgnoreCase]) do
    if not ContainsText(ATarget, Inc.Groups[1].Value.Trim) then Included:= Inc.Groups[1].Value.Trim;
  for var Test: TMatch in TNameRegEx.Matches(AMoved, '\{\$(?:IFDEF|IFNDEF|IF|ELSEIF)\s+([^}]*)\}', [roIgnoreCase]) do
  begin
    for var Word: TMatch in TNameRegEx.Matches(Test.Groups[1].Value, '\w+') do
      if TNameRegEx.IsMatch(ASource, '\{\$(?:DEFINE|UNDEF)\s+' + Word.Value + '\b', [roIgnoreCase]) then
        Exit(Format('it has %s, and the unit defines %s for itself', [Test.Value, Word.Value]));
    if Included <> '' then Exit(Format('it has %s, and the unit includes %s, which the target does not', [Test.Value, Included]));
  end;
end;

function ScopedEnumsAt(const ALines: TArray<string>; ALine: Integer): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to Min(ALine, Length(ALines)) - 1 do
    for var Hit: TMatch in TNameRegEx.Matches(ALines[I], '\{\$SCOPEDENUMS\s+(ON|OFF)\s*\}', [roIgnoreCase]) do
      Result:= SameText(Hit.Groups[1].Value, 'ON');
end;

end.

unit DRagLint.Refactor.UnitDirectives;

/// <summary>What the compiler directives of a unit mean for a refactoring: object files it links, symbols it defines for itself,
/// and scoped enumerations.</summary>

interface

uses
  DRagLint.Core.Interfaces;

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

/// <summary>How many conditionals (`{$IFDEF X}` and the like) are open at the end of a text.</summary>
/// <param name="AText">The text from the start of the routine or the unit.</param>
/// <returns>0 when each one is closed.</returns>
function OpenConditionals(const AText: string): Integer;

/// <summary>Why a heading in the interface section cannot name a type; '' when nothing is known against it.</summary>
/// <param name="AStore">The index that tells which unit declares a type; nil when there is none.</param>
/// <param name="ASource">The whole text of the unit.</param>
/// <param name="ATypes">The text of the types: names, also with type arguments.</param>
/// <returns>The reason, for the user.</returns>
/// <remarks>A type of the implementation section is found from the text alone. A type of a unit that only the implementation section
/// uses is found when the index has it; one of a library that the index does not cover stays unknown and gives ''.</remarks>
function HiddenInInterface(const AStore: ISymbolStore; const ASource: string; const ATypes: TArray<string>): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  DRagLint.Core.Model,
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

function OpenConditionals(const AText: string): Integer;
begin
  Result:= 0;
  for var Hit: TMatch in TNameRegEx.Matches(AText, '(?:\{|\(\*)\$(IF|IFDEF|IFNDEF|IFOPT|ENDIF|IFEND)\b', [roIgnoreCase]) do
    if MatchText(Hit.Groups[1].Value, ['ENDIF', 'IFEND']) then Dec(Result) else Inc(Result);
end;

{ The units of the first uses clause of a section, without comments and `in '..'`. }
function UsedUnits(const ASection: string): TArray<string>;
begin
  Result:= nil;
  var Clause: TMatch:= TNameRegEx.Match(ASection, '^\s*uses\b([^;]*);', [roIgnoreCase]);
  if not Clause.Success then Exit;
  for var Item: string in Clause.Groups[1].Value.Split([',']) do
    Result:= Result + [TNameRegEx.Replace(Item, '\bin\s*$', '', [roIgnoreCase]).Trim];
end;

function UsesOneOf(const AUnits: TArray<string>; const AName: string): Boolean;
begin
  Result:= False;
  for var UnitName: string in AUnits do Result:= Result or SameLibraryUnit(UnitName, AName);
end;

function HiddenInInterface(const AStore: ISymbolStore; const ASource: string; const ATypes: TArray<string>): string;
const
  TYPE_KINDS = [skClass, skInterface, skRecord, skTypeAlias, skEnum];
begin
  Result:= '';
  var Code: string:= BlankedCode(ASource);
  var Heads: TMatch:= TNameRegEx.Match(Code, '^\s*interface\b', [roIgnoreCase, roMultiLine]);
  var Bodies: TMatch:= TNameRegEx.Match(Code, '^\s*implementation\b', [roIgnoreCase, roMultiLine]);
  if not (Heads.Success and Bodies.Success) then Exit;
  var Above: string:= Copy(Code, Heads.Index + Heads.Length, Bodies.Index - Heads.Index - Heads.Length);
  var Below: string:= Copy(Code, Bodies.Index + Bodies.Length);
  for var TypeText: string in ATypes do
    for var Word: TMatch in TNameRegEx.Matches(TypeText, '\w+') do
    begin
      if TNameRegEx.IsMatch(Above, '(?<!\w)' + Word.Value + '(?!\w)', [roIgnoreCase]) then Continue;
      if TNameRegEx.IsMatch(Below, '^\s*(?:type\s+)?' + Word.Value + '\s*(?:<[^=]*>\s*)?=', [roIgnoreCase, roMultiLine]) then
        Exit(Format('the type %s is declared in the implementation section, and the heading of the new method stands above it', [Word.Value]));
      if AStore = nil then Continue;
      var Hidden: string:= '';
      for var Declared: TSymbol in AStore.FindSymbolsByNameOfKinds(Word.Value, TYPE_KINDS) do
      begin
        var Home: string:= ChangeFileExt(ExtractFileName(AStore.GetFilePath(Declared.FileId)), '');
        if UsesOneOf(UsedUnits(Above), Home) then Hidden:= '' else if UsesOneOf(UsedUnits(Below), Home) then Hidden:= Home;
        if Hidden = '' then Break;
      end;
      if Hidden <> '' then
        Exit(Format('the type %s comes from %s, which only the implementation section uses; the heading of the new method stands above it', [Word.Value, Hidden]));
    end;
end;

end.

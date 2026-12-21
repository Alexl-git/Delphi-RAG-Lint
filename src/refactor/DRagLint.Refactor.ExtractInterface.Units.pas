unit DRagLint.Refactor.ExtractInterface.Units;

// ---------------------------------------------------------------------------
// extract-interface --own-unit (2.1, lane F26): the text pieces of putting an interface in a NEW unit -- the unit's
// text, the uses entry the source unit gains, the .dpr / .dproj registration and the identifiers in type position the
// uses are computed from. Pure: text in, text out; no index, no file system.
// ---------------------------------------------------------------------------

interface

type
  /// <summary>One contiguous change of a text, in whole lines.</summary>
  /// <remarks>Line is 1-based, in the text BEFORE the change. Before = '' is an insertion in front of Line.</remarks>
  TLineChange = record
    /// <summary>The first line of the change in the text before it (1-based).</summary>
    Line: Integer;
    /// <summary>The replaced lines, joined by the text's line break; '' for an insertion.</summary>
    Before: string;
    /// <summary>The new lines, joined by the text's line break; '' for a deletion.</summary>
    After: string;
  end;

/// <summary>The identifiers that stand in a type position of declaration text: after `:`, after `=` (a default value),
/// after `of`, and inside generic angle brackets.</summary>
/// <param name="pMasked">The declaration text with comments and strings blanked (TMaskedSource.Masked).</param>
/// <returns>Each identifier once (case-insensitive), dotted names whole (`System.Classes.TStrings`), in first-seen order.
/// Pascal words that are not names (array, of, const, set, ...) are not returned.</returns>
function TypePositionNames(const pMasked: string): TArray<string>;

/// <summary>The unit names of a source's interface-section uses clause (a program: its uses clause).</summary>
/// <param name="pMasked">The whole source, comments and strings blanked.</param>
/// <returns>The names in clause order, `in '...'` dropped; empty when there is no such clause.</returns>
function InterfaceUsesUnits(const pMasked: string): TArray<string>;

/// <summary>The units of every uses clause of a source (interface, implementation, program).</summary>
/// <param name="pMasked">The whole source, comments and strings blanked.</param>
/// <returns>The names in source order, each once (case-insensitive).</returns>
function AllUsesUnits(const pMasked: string): TArray<string>;

/// <summary>The full text of the new unit that holds the interface.</summary>
/// <param name="pUnit">The unit's name.</param>
/// <param name="pUses">Its interface uses; empty = no uses clause.</param>
/// <param name="pDecl">The interface's declaration as extract-interface builds it (indented, ending in a blank line).</param>
/// <param name="pEol">The line break to write.</param>
/// <returns>`unit X; interface [uses ...;] type &lt;pDecl&gt; implementation end.`, ending in pEol.</returns>
function OwnUnitText(const pUnit: string; const pUses: TArray<string>; const pDecl, pEol: string): string;

/// <summary>Adds `pUnit in 'pRelPath'` to the first uses clause of a .dpr, in front of its LAST entry (the clause order is
/// the initialization order; the main unit stays last).</summary>
/// <param name="pText">The .dpr's text.</param>
/// <param name="pUnit">The unit to add.</param>
/// <param name="pRelPath">Its path relative to the .dpr's folder.</param>
/// <param name="pEol">The line break to write.</param>
/// <param name="pNew">Receives the edited text (pText when the unit is listed already).</param>
/// <returns>False when the .dpr has no uses clause ending in `;`.</returns>
function AddToDprUses(const pText, pUnit, pRelPath, pEol: string; out pNew: string): Boolean;

/// <summary>Adds `&lt;DCCReference Include="pRelPath"/&gt;` after the last DCCReference of a .dproj (no DCCReference:
/// a new ItemGroup in front of `&lt;/Project&gt;`).</summary>
/// <param name="pText">The .dproj's text.</param>
/// <param name="pRelPath">The unit's path relative to the .dproj's folder.</param>
/// <param name="pEol">The line break to write.</param>
/// <param name="pNew">Receives the edited text (pText when the reference is there already).</param>
/// <returns>False when the .dproj has neither a DCCReference nor `&lt;/Project&gt;`.</returns>
function AddDprojReference(const pText, pRelPath, pEol: string; out pNew: string): Boolean;

/// <summary>Adds pUnit to the uses clause of the section that holds line pLine (CompileGate.AddToUses: first entry; a
/// unit section without a clause gets one).</summary>
/// <param name="pText">The unit's text.</param>
/// <param name="pEol">Its line break.</param>
/// <param name="pLine">A line of the section (1-based), e.g. the class's declaration line.</param>
/// <param name="pUnit">The unit to add.</param>
/// <param name="pNew">Receives the edited text; pText on False.</param>
/// <returns>False when the section has no place for it (a program without a uses clause) or lists it already (the
/// caller adds a unit that is new, so that does not happen).</returns>
function AddToSectionUses(const pText, pEol: string; pLine: Integer; const pUnit: string; out pNew: string): Boolean;

/// <summary>The one contiguous whole-line change that turns pBefore into pAfter (common leading and trailing lines
/// dropped).</summary>
/// <param name="pBefore">The text before.</param>
/// <param name="pAfter">The text after.</param>
/// <param name="pEol">The texts' line break.</param>
/// <returns>The change; Before = After = '' when the texts are equal.</returns>
function ChangeOf(const pBefore, pAfter, pEol: string): TLineChange;

/// <summary>True for a unit name: an identifier, or dotted identifiers (`My.Unit.Name`).</summary>
/// <param name="pName">The name.</param>
/// <returns>Whether it is one.</returns>
function IsUnitName(const pName: string): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.Refactor.CompileGate, DRagLint.Refactor.RedundantCast;

const
  CNotNames: array[0..15] of string = ('array', 'of', 'const', 'var', 'out', 'set', 'file', 'packed', 'record', 'procedure',
    'function', 'reference', 'to', 'class', 'nil', 'not');
  CIdent = '[A-Za-z_]\w*(?:\s*\.\s*[A-Za-z_]\w*)*';

procedure AddOnce(var pList: TArray<string>; const pName: string);
begin
  if (pName <> '') and not MatchText(pName, pList) then pList:= pList + [pName];
end;

function TypePositionNames(const pMasked: string): TArray<string>;
begin
  Result:= nil;
  var IdentRx:= TRegEx.Create('^' + CIdent);
  var SpaceRx:= TRegEx.Create('\s+');
  var Angle:= 0;
  var PrevWord:= '';
  var PrevChar:= #0;
  var I:= 1;
  while I <= Length(pMasked) do
  begin
    var C:= pMasked[I];
    if CharInSet(C, ['A'..'Z', 'a'..'z', '_']) then
    begin
      var M:= IdentRx.Match(Copy(pMasked, I, MaxInt));
      var Name:= SpaceRx.Replace(M.Value, '');
      var Typed:= CharInSet(PrevChar, [':', '=', '<']) or ((PrevChar = ',') and (Angle > 0)) or SameText(PrevWord, 'of');
      if Typed and not MatchText(Name, CNotNames) then AddOnce(Result, Name);
      PrevWord:= Name;
      PrevChar:= #0;
      Inc(I, M.Length);
      Continue;
    end;
    if C = '<' then Inc(Angle)
    else if (C = '>') and (Angle > 0) then Dec(Angle);
    if not CharInSet(C, [' ', #9, #10, #13]) then
    begin
      PrevChar:= C;
      PrevWord:= '';
    end;
    Inc(I);
  end;
end;

// The names of the uses clause starting at offset pFrom of pMasked (just after the `uses` keyword).
function ClauseUnits(const pMasked: string; pFrom: Integer): TArray<string>;
begin
  Result:= nil;
  var Semi:= PosEx(';', pMasked, pFrom);
  if Semi = 0 then Exit;
  var InRx:= TRegEx.Create('\s+in\s+.*$', [roIgnoreCase, roSingleLine]);
  var SpaceRx:= TRegEx.Create('\s+');
  for var E in Copy(pMasked, pFrom, Semi - pFrom).Split([',']) do
    AddOnce(Result, Trim(SpaceRx.Replace(InRx.Replace(E, ''), '')));
end;

function InterfaceUsesUnits(const pMasked: string): TArray<string>;
begin
  Result:= nil;
  var Intf:= TRegEx.Match(pMasked, '\binterface\b', [roIgnoreCase]);
  var From:= 1;
  var Upto:= Length(pMasked) + 1;
  if Intf.Success then
  begin
    From:= Intf.Index + Intf.Length;
    var Impl:= TRegEx.Match(pMasked, '\bimplementation\b', [roIgnoreCase]);
    if Impl.Success then Upto:= Impl.Index;
  end;
  var U:= TRegEx.Match(Copy(pMasked, From, Upto - From), '\buses\b', [roIgnoreCase]);
  if U.Success then Result:= ClauseUnits(pMasked, From + U.Index - 1 + U.Length);
end;

function AllUsesUnits(const pMasked: string): TArray<string>;
begin
  Result:= nil;
  for var U in TRegEx.Matches(pMasked, '\buses\b', [roIgnoreCase]) do
    for var N in ClauseUnits(pMasked, U.Index + U.Length) do AddOnce(Result, N);
end;

function OwnUnitText(const pUnit: string; const pUses: TArray<string>; const pDecl, pEol: string): string;
begin
  Result:= 'unit ' + pUnit + ';' + pEol + pEol + 'interface' + pEol + pEol;
  if Length(pUses) > 0 then Result:= Result + 'uses' + pEol + '  ' + String.Join(', ', pUses) + ';' + pEol + pEol;
  Result:= Result + 'type' + pEol + pDecl + 'implementation' + pEol + pEol + 'end.' + pEol;
end;

function AddToDprUses(const pText, pUnit, pRelPath, pEol: string; out pNew: string): Boolean;
begin
  pNew:= pText;
  var Src:= TMaskedSource.CreateFromText(pText);
  try
    var U:= TRegEx.Match(Src.Masked, '\buses\b', [roIgnoreCase]);
    if not U.Success then Exit(False);
    var From:= U.Index + U.Length;
    var Semi:= PosEx(';', Src.Masked, From);
    if Semi = 0 then Exit(False);
    Result:= True;
    if MatchText(pUnit, ClauseUnits(Src.Masked, From)) then Exit;
    var LastComma:= 0;
    for var K:= Semi - 1 downto From do
      if Src.Masked[K] = ',' then
      begin
        LastComma:= K;
        Break;
      end;
    var Entry:= ',' + pEol + '  ' + pUnit + ' in ''' + pRelPath + '''';
    var At:= if LastComma > 0 then LastComma else Semi;
    pNew:= Copy(pText, 1, At - 1) + Entry + Copy(pText, At, MaxInt);
  finally
    Src.Free;
  end;
end;

function AddDprojReference(const pText, pRelPath, pEol: string; out pNew: string): Boolean;
begin
  pNew:= pText;
  Result:= True;
  if TRegEx.IsMatch(pText, '<DCCReference\s+Include="' + TRegEx.Escape(pRelPath) + '"', [roIgnoreCase]) then Exit;
  var Refs:= TRegEx.Matches(pText, '^([ \t]*)<DCCReference\b[^>]*?(/>|>[\s\S]*?</DCCReference>)', [roIgnoreCase, roMultiLine]);
  if Refs.Count > 0 then
  begin
    var Last:= Refs[Refs.Count - 1];
    var At:= Last.Index + Last.Length;
    pNew:= Copy(pText, 1, At - 1) + pEol + Last.Groups[1].Value + '<DCCReference Include="' + pRelPath + '"/>' + Copy(pText, At, MaxInt);
    Exit;
  end;
  var Close_:= TRegEx.Match(pText, '^([ \t]*)</Project>', [roIgnoreCase, roMultiLine]);
  if not Close_.Success then Exit(False);
  pNew:= Copy(pText, 1, Close_.Index - 1) + '    <ItemGroup>' + pEol + '        <DCCReference Include="' + pRelPath + '"/>' + pEol +
    '    </ItemGroup>' + pEol + Copy(pText, Close_.Index, MaxInt);
end;

function AddToSectionUses(const pText, pEol: string; pLine: Integer; const pUnit: string; out pNew: string): Boolean;
begin
  pNew:= pText;
  var L:= TStringList.Create;
  try
    L.LineBreak:= pEol;
    L.Text:= pText;
    L.TrailingLineBreak:= EndsStr(pEol, pText);
    { the unit is new, so it is listed nowhere: False is a program without a uses clause }
    Result:= AddToUses(L, SectionNameOf(L, pLine - 1), pUnit);
    if Result then pNew:= L.Text;
  finally
    L.Free;
  end;
end;

function ChangeOf(const pBefore, pAfter, pEol: string): TLineChange;
begin
  Result:= Default(TLineChange);
  var A:= pBefore.Split([pEol]);
  var B:= pAfter.Split([pEol]);
  var Head:= 0;
  while (Head < Length(A)) and (Head < Length(B)) and (A[Head] = B[Head]) do Inc(Head);
  var Tail:= 0;
  while (Tail < Length(A) - Head) and (Tail < Length(B) - Head) and (A[High(A) - Tail] = B[High(B) - Tail]) do Inc(Tail);
  Result.Line:= Head + 1;
  Result.Before:= String.Join(pEol, Copy(A, Head, Length(A) - Head - Tail));
  Result.After:= String.Join(pEol, Copy(B, Head, Length(B) - Head - Tail));
end;

function IsUnitName(const pName: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pName, '^[A-Za-z_]\w*(\.[A-Za-z_]\w*)*$');
end;

end.

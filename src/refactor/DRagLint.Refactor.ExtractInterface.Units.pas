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
/// <param name="pForm">2.2 D07: the form / data module the unit's .dfm holds (its variable name), written as the IDE
/// does: `pUnit in 'pRelPath' {pForm}`; '' = a plain unit.</param>
/// <returns>False when the .dpr has no uses clause ending in `;`.</returns>
function AddToDprUses(const pText, pUnit, pRelPath, pEol: string; out pNew: string; const pForm: string = ''): Boolean;

/// <summary>Adds `&lt;DCCReference Include="pRelPath"/&gt;` after the last DCCReference of a .dproj (no DCCReference:
/// a new ItemGroup in front of `&lt;/Project&gt;`).</summary>
/// <param name="pText">The .dproj's text.</param>
/// <param name="pRelPath">The unit's path relative to the .dproj's folder.</param>
/// <param name="pEol">The line break to write.</param>
/// <param name="pNew">Receives the edited text (pText when the reference is there already).</param>
/// <param name="pForm">2.2 D07: the form / data module of the unit's .dfm; '' = a plain unit (a self-closed element).
/// Non-empty: the element holds `&lt;Form&gt;pForm&lt;/Form&gt;`, `&lt;FormType&gt;dfm&lt;/FormType&gt;` and, when
/// pDesignClass is given, `&lt;DesignClass&gt;pDesignClass&lt;/DesignClass&gt;` (TDataModule for a data module).</param>
/// <param name="pDesignClass">The design class; '' = none (a form).</param>
/// <returns>False when the .dproj has neither a DCCReference nor `&lt;/Project&gt;`.</returns>
function AddDprojReference(const pText, pRelPath, pEol: string; out pNew: string; const pForm: string = '';
  const pDesignClass: string = ''): Boolean;

/// <summary>2.2 D07/D09: adds `Application.CreateForm(pClass, pVar);` to a .dpr's auto-create list right after EVERY
/// statement that creates pAfterVar (the split module is created right after the original, PLAN-220 Q4): on a line of its
/// own, same indent, after a statement that holds its line alone; inline, after a statement that shares its line (a
/// start-up branch may create the module a second time, inline). With pAfterVar '' or never created, after the last
/// line-start CreateForm.</summary>
/// <param name="pText">The .dpr's text.</param>
/// <param name="pClass">The class to create, e.g. TDmOrders.</param>
/// <param name="pVar">Its global variable, e.g. DmOrders.</param>
/// <param name="pAfterVar">The variable whose CreateForm statements it follows; '' = the last line-start one.</param>
/// <param name="pEol">The line break to write.</param>
/// <param name="pNew">Receives the edited text (pText when pVar is created already, or when nothing could be added).</param>
/// <param name="pWhy">Receives why nothing was added; '' when the result is True.</param>
/// <returns>False when the .dpr has no Application.CreateForm to follow, or a statement of pAfterVar has no `;` after it
/// (no place for a new statement there: add it by hand); pWhy says which.</returns>
/// <remarks>Pure. Comments and strings are masked. Used by the 5-argument form and by `datamodule split --apply`.</remarks>
function AddDprCreateForm(const pText, pClass, pVar, pAfterVar, pEol: string; out pNew, pWhy: string): Boolean; overload;

/// <summary>AddDprCreateForm without the reason.</summary>
/// <param name="pText">The .dpr's text.</param>
/// <param name="pClass">The class to create, e.g. TDmOrders.</param>
/// <param name="pVar">Its global variable, e.g. DmOrders.</param>
/// <param name="pAfterVar">The variable whose CreateForm statements it follows; '' = the last line-start one.</param>
/// <param name="pEol">The line break to write.</param>
/// <param name="pNew">Receives the edited text.</param>
/// <returns>False when nothing could be added (see the other form).</returns>
function AddDprCreateForm(const pText, pClass, pVar, pAfterVar, pEol: string; out pNew: string): Boolean; overload;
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
  System.SysUtils, System.Classes, System.StrUtils, System.RegularExpressions, DRagLint.Core.DelphiName,
  System.Generics.Collections,
  DRagLint.Core.Encoding, DRagLint.Refactor.CompileGate, DRagLint.Refactor.RedundantCast;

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
  var IdentRx:= TRegEx.Create(NamePattern('^' + CIdent));
  var SpaceRx:= TNameRegEx.Create('\s+');
  var Angle:= 0;
  var PrevWord:= '';
  var PrevChar:= #0;
  var I:= 1;
  while I <= Length(pMasked) do
  begin
    var C:= pMasked[I];
    if IsNameStart(C) then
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
  var InRx:= TNameRegEx.Create('\s+in\s+.*$', [roIgnoreCase, roSingleLine]);
  var SpaceRx:= TNameRegEx.Create('\s+');
  for var E in Copy(pMasked, pFrom, Semi - pFrom).Split([',']) do
    AddOnce(Result, Trim(SpaceRx.Replace(InRx.Replace(E, ''), '')));
end;

function InterfaceUsesUnits(const pMasked: string): TArray<string>;
begin
  Result:= nil;
  var Intf:= TRegEx.Match(pMasked, NamePattern('\binterface\b'), [roIgnoreCase]);
  var From:= 1;
  var Upto:= Length(pMasked) + 1;
  if Intf.Success then
  begin
    From:= Intf.Index + Intf.Length;
    var Impl:= TRegEx.Match(pMasked, NamePattern('\bimplementation\b'), [roIgnoreCase]);
    if Impl.Success then Upto:= Impl.Index;
  end;
  var U:= TRegEx.Match(Copy(pMasked, From, Upto - From), NamePattern('\buses\b'), [roIgnoreCase]);
  if U.Success then Result:= ClauseUnits(pMasked, From + U.Index - 1 + U.Length);
end;

function AllUsesUnits(const pMasked: string): TArray<string>;
begin
  Result:= nil;
  for var U in TRegEx.Matches(pMasked, NamePattern('\buses\b'), [roIgnoreCase]) do
    for var N in ClauseUnits(pMasked, U.Index + U.Length) do AddOnce(Result, N);
end;

function OwnUnitText(const pUnit: string; const pUses: TArray<string>; const pDecl, pEol: string): string;
begin
  Result:= 'unit ' + pUnit + ';' + pEol + pEol + 'interface' + pEol + pEol;
  if Length(pUses) > 0 then Result:= Result + 'uses' + pEol + '  ' + String.Join(', ', pUses) + ';' + pEol + pEol;
  Result:= Result + 'type' + pEol + pDecl + 'implementation' + pEol + pEol + 'end.' + pEol;
end;

function AddToDprUses(const pText, pUnit, pRelPath, pEol: string; out pNew: string; const pForm: string): Boolean;
begin
  pNew:= pText;
  var Src:= TMaskedSource.CreateFromText(pText);
  try
    var U:= TRegEx.Match(Src.Masked, NamePattern('\buses\b'), [roIgnoreCase]);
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
    var Entry:= ',' + pEol + '  ' + pUnit + ' in ''' + pRelPath + '''' + (if pForm <> '' then ' {' + pForm + '}' else '');
    var At:= if LastComma > 0 then LastComma else Semi;
    pNew:= Copy(pText, 1, At - 1) + Entry + Copy(pText, At, MaxInt);
  finally
    Src.Free;
  end;
end;

function AddDprojReference(const pText, pRelPath, pEol: string; out pNew: string; const pForm, pDesignClass: string): Boolean;

  { the element at indent pIndent: self-closed for a plain unit, with Form / FormType / DesignClass for a .dfm unit }
  function Element(const pIndent: string): string;
  const
    CHILD_INDENT = '    ';
  begin
    if pForm = '' then Exit(pIndent + '<DCCReference Include="' + pRelPath + '"/>');
    Result:= pIndent + '<DCCReference Include="' + pRelPath + '">' + pEol +
      pIndent + CHILD_INDENT + '<Form>' + pForm + '</Form>' + pEol +
      pIndent + CHILD_INDENT + '<FormType>dfm</FormType>' + pEol;
    if pDesignClass <> '' then Result:= Result + pIndent + CHILD_INDENT + '<DesignClass>' + pDesignClass + '</DesignClass>' + pEol;
    Result:= Result + pIndent + '</DCCReference>';
  end;

begin
  pNew:= pText;
  Result:= True;
  if TNameRegEx.IsMatch(pText, '<DCCReference\s+Include="' + TNameRegEx.Escape(pRelPath) + '"', [roIgnoreCase]) then Exit;
  var Refs:= TRegEx.Matches(pText, NamePattern('^([ \t]*)<DCCReference\b[^>]*?(/>|>[\s\S]*?</DCCReference>)'), [roIgnoreCase, roMultiLine]);
  if Refs.Count > 0 then
  begin
    var Last:= Refs[Refs.Count - 1];
    var At:= Last.Index + Last.Length;
    pNew:= Copy(pText, 1, At - 1) + pEol + Element(Last.Groups[1].Value) + Copy(pText, At, MaxInt);
    Exit;
  end;
  var Close_:= TNameRegEx.Match(pText, '^([ \t]*)</Project>', [roIgnoreCase, roMultiLine]);
  if not Close_.Success then Exit(False);
  pNew:= Copy(pText, 1, Close_.Index - 1) + '    <ItemGroup>' + pEol + Element('        ') + pEol +
    '    </ItemGroup>' + pEol + Copy(pText, Close_.Index, MaxInt);
end;

function AddDprCreateForm(const pText, pClass, pVar, pAfterVar, pEol: string; out pNew, pWhy: string): Boolean;
const
  LINE_START_RX = '^[ \t]*Application\s*\.\s*CreateForm\s*\(\s*\w+\s*,\s*(\w+)\s*\)\s*;[^\r\n]*';
begin
  pNew:= pText;
  pWhy:= 'no Application.CreateForm in the project file to follow';
  var Stmt:= 'Application.CreateForm(' + pClass + ', ' + pVar + ');';
  var Src:= TMaskedSource.CreateFromText(pText);
  var Edits:= TList<TPair<Integer, string>>.Create;
  try
    var M:= Src.Masked;
    { a comment before a statement is blank in M: a new line gets the blanks of the line, not the width of the comment }
    var IndentOf: TFunc<Integer, string>:= function(pLine: Integer): string
      begin
        var Line:= Copy(pText, Src.Starts[pLine], Src.LineEnd(pLine) - Src.Starts[pLine]);
        Result:= Copy(Line, 1, Length(Line) - Length(TrimLeft(Line)));
      end;
    if TRegEx.IsMatch(M, NamePattern('\bCreateForm\s*\(\s*\w+\s*,\s*' + pVar + '\s*\)'), [roIgnoreCase]) then
    begin
      pWhy:= '';
      Exit(True);
    end;
    if pAfterVar <> '' then
    begin
      var RxTerm:= TNameRegEx.Create('^[ \t]*;');
      for var C in TRegEx.Matches(M, NamePattern('\bApplication\s*\.\s*CreateForm\s*\(\s*\w+\s*,\s*' + pAfterVar + '\s*\)'), [roIgnoreCase]) do
      begin
        var LineNo:= Src.LineOf(C.Index);
        var Term:= RxTerm.Match(Copy(M, C.Index + C.Length, MaxInt));
        if not Term.Success then
        begin
          pWhy:= Format('line %d creates %s with no ; after it: add %s by hand', [LineNo, pAfterVar, pVar]);
          Exit(False);
        end;
        var At:= C.Index + C.Length + Term.Length;
        var Before:= Copy(M, Src.Starts[LineNo], C.Index - Src.Starts[LineNo]);
        if (Trim(Before) = '') and (Trim(Copy(M, At, Src.LineEnd(LineNo) - At)) = '') then
          Edits.Add(TPair<Integer, string>.Create(Src.LineEnd(LineNo), pEol + IndentOf(LineNo) + Stmt))
        else Edits.Add(TPair<Integer, string>.Create(At, ' ' + Stmt));
      end;
    end;
    if Edits.Count = 0 then
    begin
      var Lines:= TRegEx.Matches(M, NamePattern(LINE_START_RX), [roIgnoreCase, roMultiLine]);
      if Lines.Count = 0 then Exit(False);
      var Last:= Lines[Lines.Count - 1];
      Edits.Add(TPair<Integer, string>.Create(Last.Index + Last.Length, pEol + IndentOf(Src.LineOf(Last.Index)) + Stmt));
    end;
    pWhy:= '';
    Result:= True;
    for var K:= Edits.Count - 1 downto 0 do
      pNew:= Copy(pNew, 1, Edits[K].Key - 1) + Edits[K].Value + Copy(pNew, Edits[K].Key, MaxInt);
  finally
    Edits.Free;
    Src.Free;
  end;
end;

function AddDprCreateForm(const pText, pClass, pVar, pAfterVar, pEol: string; out pNew: string): Boolean;
begin
  var Why: string;
  Result:= AddDprCreateForm(pText, pClass, pVar, pAfterVar, pEol, pNew, Why);
end;

// The start offset (1-based) of every line of pText and, last, the offset behind it. The lines are those of a TStringList whose
// LineBreak is pEol: #13#10, #10 and #13 each end one when pEol is #13#10, else only pEol does.
function LineStarts(const pText, pEol: string): TArray<Integer>;
begin
  var Starts:= TList<Integer>.Create;
  try
    var At:= 1;
    while At <= Length(pText) do
    begin
      Starts.Add(At);
      while (At <= Length(pText)) and (pText[At] <> #10) and ((pText[At] <> #13) or (pEol <> sLineBreak)) do Inc(At);
      if (At < Length(pText)) and (pText[At] = #13) and (pText[At + 1] = #10) then Inc(At);
      Inc(At);
    end;
    Starts.Add(Length(pText) + 1);
    Result:= Starts.ToArray;
  finally
    Starts.Free;
  end;
end;

// pOld with the lines that differ from pLines replaced; every other line keeps the line end it has.
function WithChangedLines(const pOld, pEol: string; const pOldLines: TArray<string>; pLines: TStringList): string;
begin
  var Head:= 0;
  while (Head < Length(pOldLines)) and (Head < pLines.Count) and (pOldLines[Head] = pLines[Head]) do Inc(Head);
  var Tail:= 0;
  while (Tail < Length(pOldLines) - Head) and (Tail < pLines.Count - Head)
    and (pOldLines[High(pOldLines) - Tail] = pLines[pLines.Count - 1 - Tail]) do Inc(Tail);
  var Starts:= LineStarts(pOld, pEol);
  Result:= Copy(pOld, 1, Starts[Head] - 1);
  for var I:= Head to pLines.Count - 1 - Tail do Result:= Result + pLines[I] + pEol;  // dl:ok concat-in-loop@f4e2 -- the changed lines of one edit, a few
  Result:= Result + Copy(pOld, Starts[Length(pOldLines) - Tail], MaxInt);
end;

function AddToSectionUses(const pText, pEol: string; pLine: Integer; const pUnit: string; out pNew: string): Boolean;
begin
  pNew:= pText;
  var L:= TStringList.Create;
  try
    L.LineBreak:= pEol;
    L.Text:= pText;
    var Old:= L.ToStringArray;
    { the unit is new, so it is listed nowhere: False is a program without a uses clause }
    Result:= AddToUses(L, SectionNameOf(L, pLine - 1), pUnit);
    if Result then pNew:= WithChangedLines(pText, pEol, Old, L);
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
  { a text with both line ends: a piece between two #13#10 can hold lines that end with #10 }
  for var I:= 0 to Head - 1 do Inc(Result.Line, A[I].CountChar(#10));
  Result.Before:= String.Join(pEol, Copy(A, Head, Length(A) - Head - Tail));
  Result.After:= String.Join(pEol, Copy(B, Head, Length(B) - Head - Tail));
end;

function IsUnitName(const pName: string): Boolean;
begin
  Result:= IsDelphiName(pName, True);
end;

end.

unit DRagLint.Refactor.TextScan;

// ---------------------------------------------------------------------------
// The small text scans the planned refactorings (change-signature, create-overload) share: they read a masked source
// (DRagLint.Refactor.RedundantCast.TMaskedSource: comments blanked, string literal characters marked) by offset.
// Moved here from the two planners where they were byte-identical (2.1 F15); nothing in this unit reads a file or an index.
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.Refactor.RedundantCast;

type
  /// <summary>One piece of a source: offsets of its first and last character (1-based, inclusive).</summary>
  TTextSpan = record
    /// <summary>Offset of the first character.</summary>
    First: Integer;
    /// <summary>Offset of the last character; First - 1 for an empty piece.</summary>
    Last: Integer;
  end;

/// <summary>Whether a character can be part of an identifier.</summary>
/// <param name="pC">The character.</param>
/// <returns>True for A-Z, a-z, 0-9 and underscore.</returns>
function IsIdentChar(pC: Char): Boolean;

/// <summary>Whether a character is a blank.</summary>
/// <param name="pC">The character.</param>
/// <returns>True for space, tab, LF and CR.</returns>
function IsBlank(pC: Char): Boolean;

/// <summary>The first non-blank offset at or after pAt in the masked text.</summary>
/// <param name="pSrc">The masked source.</param>
/// <param name="pAt">The offset to start at.</param>
/// <returns>The offset; Length(pSrc.Masked) + 1 when only blanks follow.</returns>
function SkipBlanks(pSrc: TMaskedSource; pAt: Integer): Integer;

/// <summary>The offset of the ')' matching the '(' at pOpen, nesting () and [].</summary>
/// <param name="pSrc">The masked source.</param>
/// <param name="pOpen">The offset of the '('.</param>
/// <returns>The offset of the ')'; 0 when there is none (or the nesting closes with a ']').</returns>
function MatchParen(pSrc: TMaskedSource; pOpen: Integer): Integer;

/// <summary>pFirst..pLast with comments dropped and every run of blanks outside a string literal folded into one space.</summary>
/// <param name="pSrc">The masked source.</param>
/// <param name="pFirst">First offset.</param>
/// <param name="pLast">Last offset.</param>
/// <returns>The cleaned text; string literal characters are the ORIGINAL characters.</returns>
function CleanSlice(pSrc: TMaskedSource; pFirst, pLast: Integer): string;

/// <summary>The pieces of pFirst..pLast between the top-level separators pSep (outside () and []).</summary>
/// <param name="pSrc">The masked source.</param>
/// <param name="pFirst">First offset.</param>
/// <param name="pLast">Last offset.</param>
/// <param name="pSep">The separator character.</param>
/// <returns>The pieces as spans, empty pieces kept; at least one.</returns>
function SplitTop(pSrc: TMaskedSource; pFirst, pLast: Integer; pSep: Char): TArray<TTextSpan>;

/// <summary>The offset of the first top-level pChar in pFirst..pLast.</summary>
/// <param name="pSrc">The masked source.</param>
/// <param name="pFirst">First offset.</param>
/// <param name="pLast">Last offset.</param>
/// <param name="pChar">The character to find.</param>
/// <returns>The offset, or 0; a ':' never matches the ':' of ':='.</returns>
function FindTop(pSrc: TMaskedSource; pFirst, pLast: Integer; pChar: Char): Integer;

/// <summary>Whether a list of words separated by blanks, ';' or ',' holds a word, case-insensitively on the list side.</summary>
/// <param name="pText">The list (lower-cased here).</param>
/// <param name="pWord">The word, already lower case.</param>
/// <returns>True when pWord is one of the words.</returns>
function HasWord(const pText, pWord: string): Boolean;

implementation

uses
  System.SysUtils;

const
  /// <summary>TMaskedSource's mark for a string literal character (RedundantCast's CMaskString).</summary>
  CMaskString = #1;
function IsIdentChar(pC: Char): Boolean;
begin
  Result:= CharInSet(pC, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

function IsBlank(pC: Char): Boolean;
begin
  Result:= CharInSet(pC, [' ', #9, #10, #13]);
end;

function SkipBlanks(pSrc: TMaskedSource; pAt: Integer): Integer;
begin
  Result:= pAt;
  while (Result <= Length(pSrc.Masked)) and IsBlank(pSrc.Masked[Result]) do Inc(Result);
end;

{ The offset of the ')' matching the '(' at pOpen, nesting () and []; 0 when there is none. }
function MatchParen(pSrc: TMaskedSource; pOpen: Integer): Integer;
begin
  var Depth:= 0;
  for var I:= pOpen to Length(pSrc.Masked) do
    case pSrc.Masked[I] of
      '(', '[': Inc(Depth);
      ')', ']':
        begin
          Dec(Depth);
          if Depth = 0 then Exit(if pSrc.Masked[I] = ')' then I else 0);
        end;
    end;
  Result:= 0;
end;

{ pFirst..pLast with comments dropped and every run of blanks outside a string literal folded into one space. }
function CleanSlice(pSrc: TMaskedSource; pFirst, pLast: Integer): string;
begin
  var SB:= TStringBuilder.Create;
  try
    var Pending:= False;
    for var I:= pFirst to pLast do
    begin
      var M:= pSrc.Masked[I];
      if M = CMaskString then
        SB.Append(pSrc.Text[I])
      else if IsBlank(M) then
        Pending:= SB.Length > 0
      else
      begin
        if Pending then SB.Append(' ');
        Pending:= False;
        SB.Append(M);
      end;
    end;
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

{ Top-level separators pSep in pFirst..pLast (outside () and []); returns the pieces as spans, empty pieces kept. }
function SplitTop(pSrc: TMaskedSource; pFirst, pLast: Integer; pSep: Char): TArray<TTextSpan>;
begin
  Result:= nil;
  var Depth:= 0;
  var Start:= pFirst;
  for var I:= pFirst to pLast do
  begin
    var C:= pSrc.Masked[I];
    if CharInSet(C, ['(', '[']) then Inc(Depth)
    else if CharInSet(C, [')', ']']) then Dec(Depth)
    else if (C = pSep) and (Depth = 0) then
    begin
      var S: TTextSpan;
      S.First:= Start;
      S.Last:= I - 1;
      Result:= Result + [S];
      Start:= I + 1;
    end;
  end;
  var S: TTextSpan;
  S.First:= Start;
  S.Last:= pLast;
  Result:= Result + [S];
end;

{ The offset of the first top-level pChar in pFirst..pLast, or 0; ':' never matches the ':' of ':='. }
function FindTop(pSrc: TMaskedSource; pFirst, pLast: Integer; pChar: Char): Integer;
begin
  var Depth:= 0;
  for var I:= pFirst to pLast do
  begin
    var C:= pSrc.Masked[I];
    if CharInSet(C, ['(', '[']) then Inc(Depth)
    else if CharInSet(C, [')', ']']) then Dec(Depth)
    else if (C = pChar) and (Depth = 0) and not ((C = ':') and (I < pLast) and (pSrc.Masked[I + 1] = '=')) then
      Exit(I);
  end;
  Result:= 0;
end;

function HasWord(const pText, pWord: string): Boolean;
begin
  Result:= False;
  for var W in LowerCase(pText).Split([' ', ';', ',', #9]) do
    if W = pWord then Exit(True);
end;

end.

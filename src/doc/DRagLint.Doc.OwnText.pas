unit DRagLint.Doc.OwnText;

{ What of a doc comment is a person's text and what the documenter (`document`) wrote. The documenter marks its text: a
  block of facts between BEGIN and END, a param / returns / exception element that starts with its mark. A summary or a
  remark that carries the mark was taken over from a comment in the source: those are a person's words. Pure text. }

interface

type
  /// <summary>What stands above a declaration.</summary>
  /// <remarks>dsOwn = words of a person, or inheritdoc; dsGenerated = only facts the documenter wrote, or the untouched
  /// template; dsNone = no comment.</remarks>
  TDocState = (dsNone, dsGenerated, dsOwn);

/// <summary>What a doc comment holds.</summary>
/// <param name="ARawBlock">The block as the index stores it; '' = no comment.</param>
/// <returns>The state.</returns>
function DocStateOf(const ARawBlock: string): TDocState;

/// <summary>Whether a doc comment asks for the text of the base declaration.</summary>
/// <param name="ARawBlock">The block as the index stores it.</param>
/// <returns>True for an inheritdoc element, whatever stands beside it.</returns>
function AsksForInherited(const ARawBlock: string): Boolean;

/// <summary>The summary, remarks or example without the facts block, marks and inheritdoc.</summary>
/// <param name="AText">The text of the element.</param>
/// <returns>A person's text, trimmed; '' when there is none.</returns>
function OwnProse(const AText: string): string;

/// <summary>The text of a param, returns or exception element.</summary>
/// <param name="AText">The text of the element.</param>
/// <returns>The text, trimmed; '' when the documenter wrote it.</returns>
function OwnItemText(const AText: string): string;

/// <summary>The facts block of a remarks element, with its marks.</summary>
/// <param name="AText">The text of the element.</param>
/// <returns>The block; '' when there is none.</returns>
function FactsBlock(const AText: string): string;

implementation

uses
  System.SysUtils
  , System.RegularExpressions
  ;

const
  RE_FENCE = '<!-- drag-lint:auto BEGIN -->.*?(?:<!-- drag-lint:auto END -->|$)';
  RE_AUTO_ELEMENT = '<(param|returns|exception|value|typeparam)\b[^>]*>\s*<!-- drag-lint:auto(?: \w+)? -->.*?</\1>';
  RE_COMMENT = '<!--.*?-->';
  RE_TAG = '<[^>]*>';
  RE_TEMPLATE = '^\s*summary here\b';
  RE_INHERIT = '<inheritdoc\b';
  RE_INHERIT_ELEMENT = '<inheritdoc\b[^>]*>(\s*</inheritdoc>)?';
  AUTO_START = '<!-- drag-lint:auto';

function AsksForInherited(const ARawBlock: string): Boolean;
begin
  Result:= TRegEx.IsMatch(ARawBlock, RE_INHERIT, [roIgnoreCase]);
end;

function DocStateOf(const ARawBlock: string): TDocState;
begin
  if ARawBlock.Trim = '' then Exit(dsNone);
  if AsksForInherited(ARawBlock) then Exit(dsOwn);
  var LText: string:= ARawBlock;
  for var LPattern: string in [RE_FENCE, RE_AUTO_ELEMENT, RE_COMMENT, RE_TAG] do
    LText:= TRegEx.Replace(LText, LPattern, ' ', [roIgnoreCase, roSingleLine]);
  var LOwn: Boolean:= TRegEx.IsMatch(LText, '\w') and not TRegEx.IsMatch(LText, RE_TEMPLATE, [roIgnoreCase]);
  Result:= if LOwn then dsOwn else dsGenerated;
end;

function OwnProse(const AText: string): string;
begin
  Result:= TRegEx.Replace(AText, RE_FENCE, '', [roIgnoreCase, roSingleLine]);
  Result:= TRegEx.Replace(Result, RE_COMMENT, '', [roSingleLine]);
  Result:= TRegEx.Replace(Result, RE_INHERIT_ELEMENT, '', [roIgnoreCase]).Trim;
  if TRegEx.IsMatch(Result, RE_TEMPLATE, [roIgnoreCase]) then Result:= '';
end;

function OwnItemText(const AText: string): string;
begin
  Result:= if AText.Trim.StartsWith(AUTO_START) then '' else OwnProse(AText);
end;

function FactsBlock(const AText: string): string;
begin
  Result:= TRegEx.Match(AText, RE_FENCE, [roIgnoreCase, roSingleLine]).Value;
end;

end.

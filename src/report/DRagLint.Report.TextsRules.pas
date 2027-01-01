unit DRagLint.Report.TextsRules;

{ drag-lint 2.18, translation helper, step two (lane TRANSSTEP2): can this translation stand for this source text? A translation that would
  raise an error in Format, cut a text or give a caption two keys is refused; what only looks strange is a warning. }

interface

type
  /// <summary>One translation with what is known about its text.</summary>
  TTranslationToJudge = record
    /// <summary>The source text.</summary>
    Source: string;
    /// <summary>The translation.</summary>
    Translation: string;
    /// <summary>True = the text stands on a control that takes `&amp;` for its key.</summary>
    IsCaption: Boolean;
    /// <summary>True = the file does not say how its letters are stored, so a `?` can be a lost letter.</summary>
    CanLoseLetters: Boolean;
    /// <summary>The longest text its origin can hold; 0 = no limit.</summary>
    MaxLength: Integer;
  end;

  /// <summary>The answer.</summary>
  TTranslationVerdict = record
    /// <summary>'' = it can be taken; else why not, with a hint where there is one.</summary>
    Refusal: string;
    /// <summary>What the translator should look at.</summary>
    Warnings: TArray<string>;
  end;

/// <summary>Judges one translation.</summary>
/// <param name="pText">The translation; not empty.</param>
/// <returns>The refusal and the warnings.</returns>
/// <remarks>Pure. Placeholders are compared by the argument they take and its type, so their order is free when they are numbered.</remarks>
function JudgeTranslation(const pText: TTranslationToJudge): TTranslationVerdict;

/// <summary>Is a percent sign the one of a percentage that a word follows without a blank: `50%discount`, `50%-discount`?</summary>
/// <param name="pText">The text.</param>
/// <param name="pStart">0-based position of the sign.</param>
/// <returns>True = a digit stands before it and a word of three letters or more behind it, also behind a hyphen. Format would read a placeholder there, so this
/// counts only in a text without any other placeholder and without `%%`.</returns>
/// <remarks>Pure.</remarks>
function IsPercentBeforeWord(const pText: string; pStart: Integer): Boolean;

implementation

uses
  System.Character,
  System.Generics.Collections,
  System.RegularExpressions,
  System.SysUtils,
  DRagLint.Core.NameRegEx;

type
  { What Format puts in for one placeholder. }
  TPlaceholder = record
    Arg: Integer;    { which value, from 0 }
    Kind: string;    { the type letter, lower case }
    Look: string;    { width, sign and precision }
    Sign: string;    { as it is written }
    Start: Integer;
  end;

  { A text as Format reads it. }
  TFormatText = record
    Marks: TArray<TPlaceholder>;
    Doubled: Integer; { %% }
    Alone: Integer;   { a % that is neither }
  end;

const
  PERCENT = '%';
  TYPE_LETTERS = 'deufgnmpsx';
  STAR = '*';
  MINUS = '-';

function IsBehindDigit(const pText: string; pStart: Integer): Boolean;
begin
  Result:= (pStart > 0) and CharInSet(pText.Chars[pStart - 1], ['0'..'9']);
end;

function HasLettersAt(const pText: string; pStart, pCount: Integer): Boolean;
begin
  Result:= pStart + pCount <= pText.Length;
  for var I:= pStart to pStart + pCount - 1 do
    Result:= Result and pText.Chars[I].IsLetter;
end;

function IsPercentBeforeWord(const pText: string; pStart: Integer): Boolean;
const
  SHORTEST_WORD = 3;
begin
  Result:= IsBehindDigit(pText, pStart) and HasLettersAt(pText, pStart + (if pText.Substring(pStart + 1, 1) = MINUS then 2 else 1), SHORTEST_WORD);
end;

{ `5%-Schritte` for `5% steps`, `%-Nutzung` for `% used`, `20%er-Scheine` for `20% notes`: only for a text whose own % is no placeholder, so
  Format does not read it. }
function IsPercentInWord(const pText: string; pStart: Integer): Boolean;
const
  SHORTEST_WORD = 3;
  SHORTEST_END = 2;
begin
  Result:= (pText.Substring(pStart + 1, 1) = MINUS) and HasLettersAt(pText, pStart + 2, SHORTEST_WORD) or
    IsBehindDigit(pText, pStart) and HasLettersAt(pText, pStart + 1, SHORTEST_END);
end;
{ Reads digits from pPos on, or a star. }
function NumberAt(const pText: string; var pPos: Integer): string;
begin
  var Start:= pPos;
  if pText.Substring(pPos, 1) = STAR then
    Inc(pPos)
  else
    while (pPos < pText.Length) and CharInSet(pText.Chars[pPos], ['0'..'9']) do
      Inc(pPos);
  Result:= pText.Substring(Start, pPos - Start);
end;

{ %[index:][-][width][.precision]type behind the % at pStart. False = no placeholder. A star takes a value of its own. }
function ReadPlaceholder(const pText: string; pStart: Integer; var pNextArg: Integer; out pMarks: TArray<TPlaceholder>): Boolean;
begin
  pMarks:= nil;
  var Mark:= Default(TPlaceholder);
  Mark.Start:= pStart;
  var Arg:= pNextArg;
  var At:= pStart + 1;
  var Width:= NumberAt(pText, At);
  if (Width <> '') and (Width <> STAR) and (pText.Substring(At, 1) = ':') then
  begin
    Arg:= StrToIntDef(Width, 0);
    Inc(At);
    Width:= NumberAt(pText, At);
  end;
  var Sign:= '';
  if (Width = '') and (pText.Substring(At, 1) = MINUS) then
  begin
    Sign:= MINUS;
    Inc(At);
    Width:= NumberAt(pText, At);
  end;
  var Precision:= '';
  if pText.Substring(At, 1) = '.' then
  begin
    Inc(At);
    Precision:= NumberAt(pText, At);
  end;
  Mark.Kind:= pText.Substring(At, 1).ToLower;
  Result:= (Mark.Kind <> '') and TYPE_LETTERS.Contains(Mark.Kind);
  if not Result then
    Exit;
  Mark.Look:= Sign + Width + '.' + Precision;
  Mark.Sign:= pText.Substring(pStart, At - pStart + 1);
  for var Part in [Width, Precision] do
    if Part = STAR then
    begin
      var Extra:= Mark;
      Extra.Kind:= STAR;
      Extra.Arg:= Arg;
      Inc(Arg);
      pMarks:= pMarks + [Extra];
    end;
  Mark.Arg:= Arg;
  pMarks:= pMarks + [Mark];
  pNextArg:= Arg + 1;
end;

function ReadFormat(const pText: string): TFormatText;
var
  Marks: TArray<TPlaceholder>;
begin
  Result:= Default(TFormatText);
  var NextArg:= 0;
  var I:= pText.IndexOf(PERCENT);
  while I >= 0 do
  begin
    var Behind:= I + 1;
    if pText.Substring(Behind, 1) = PERCENT then
    begin
      Inc(Result.Doubled);
      Inc(Behind);
    end
    else if ReadPlaceholder(pText, I, NextArg, Marks) then
    begin
      Result.Marks:= Result.Marks + Marks;
      Behind:= I + Marks[High(Marks)].Sign.Length;
    end
    else
      Inc(Result.Alone);
    I:= pText.IndexOf(PERCENT, Behind);
  end;
end;

{ The placeholder of this value and type; -1 = none. }
function Find(const pMarks: TArray<TPlaceholder>; const pWanted: TPlaceholder): Integer;
begin
  for var I:= 0 to High(pMarks) do
    if (pMarks[I].Arg = pWanted.Arg) and (pMarks[I].Kind = pWanted.Kind) then
      Exit(I);
  Result:= -1;
end;

function KindsOf(const pMarks: TArray<TPlaceholder>): string;
begin
  var Kinds:= TList<string>.Create;
  try
    for var Mark in pMarks do
      Kinds.Add(Mark.Kind);
    Kinds.Sort;
    Result:= string.Join('', Kinds.ToArray);
  finally
    Kinds.Free;
  end;
end;

{ `%d von %s` for `%s of %d`: `%1:d von %0:s`. '' = the types are others, or a star makes it unclear. }
function Numbered(const pTranslation: string; const pFrom, pTo: TArray<TPlaceholder>): string;
begin
  Result:= '';
  if (KindsOf(pFrom) <> KindsOf(pTo)) or KindsOf(pTo).Contains(STAR) then
    Exit;
  var Left:= TList<TPlaceholder>.Create;
  try
    Left.AddRange(pFrom);
    var Text:= pTranslation;
    var Shift:= 0;
    for var Mark in pTo do
      for var I:= 0 to Left.Count - 1 do
        if Left[I].Kind = Mark.Kind then
        begin
          var Bare:= Mark.Sign.Substring(if Mark.Sign.Contains(':') then Mark.Sign.IndexOf(':') + 1 else 1);
          var Sign:= Format('%%%d:%s', [Left[I].Arg, Bare]);
          Text:= Text.Remove(Mark.Start + Shift, Mark.Sign.Length).Insert(Mark.Start + Shift, Sign);
          Inc(Shift, Sign.Length - Mark.Sign.Length);
          Left.Delete(I);
          Break;
        end;
    Result:= Text;
  finally
    Left.Free;
  end;
end;

{ The placeholders of a text without those of `50%discount`. }
function WithoutPercentages(const pText: string; const pMarks: TArray<TPlaceholder>): TArray<TPlaceholder>;
begin
  Result:= nil;
  for var Mark in pMarks do
    if not IsPercentBeforeWord(pText, Mark.Start) then
      Result:= Result + [Mark];
end;

{ `50%discount` alone: nothing says that Format reads this text. The translator is told when the sign does not come back. }
procedure DropPercentages(const pText: TTranslationToJudge; var pFrom, pInto: TFormatText; var pWarnings: TArray<string>);
begin
  if (pFrom.Marks = nil) and (pFrom.Alone > 0) and (pFrom.Doubled = 0) then
  begin
    var Left: TArray<TPlaceholder>:= nil;
    for var Mark in pInto.Marks do
      if not IsPercentInWord(pText.Translation, Mark.Start) then
        Left:= Left + [Mark];
    pInto.Marks:= Left;
    Exit;
  end;
  if (pFrom.Marks = nil) or (pFrom.Doubled > 0) or (WithoutPercentages(pText.Source, pFrom.Marks) <> nil) then
    Exit;
  if KindsOf(pFrom.Marks) <> KindsOf(pInto.Marks) then
    pWarnings:= pWarnings + [Format('%s is taken for a percentage before a word; when the program puts a value there, it must stay', [pFrom.Marks[0].Sign])];
  pFrom.Marks:= nil;
  pInto.Marks:= WithoutPercentages(pText.Translation, pInto.Marks);
end;

{ The values Format puts in must be the same ones; pWarnings gets another width or precision. }
function FormatProblem(const pText: TTranslationToJudge; var pWarnings: TArray<string>): string;
begin
  Result:= '';
  var From:= ReadFormat(pText.Source);
  var Into:= ReadFormat(pText.Translation);
  DropPercentages(pText, From, Into, pWarnings);
  if (From.Marks = nil) and (Into.Marks <> nil) then
    Exit(Format('%s would be a placeholder, and the text has none: put a blank behind %%', [Into.Marks[0].Sign]));
  var Missing:= '';
  for var Mark in From.Marks do
  begin
    var At:= Find(Into.Marks, Mark);
    if At < 0 then
      Missing:= Mark.Sign
    else if Into.Marks[At].Look <> Mark.Look then
      pWarnings:= pWarnings + [Format('%s became %s', [Mark.Sign, Into.Marks[At].Sign])];
  end;
  var Extra:= '';
  for var Mark in Into.Marks do
    if Find(From.Marks, Mark) < 0 then
      Extra:= Mark.Sign;
  if (Missing <> '') or (Extra <> '') then
  begin
    var Better:= Numbered(pText.Translation, From.Marks, Into.Marks);
    if Better <> '' then
      Exit('the placeholders stand in another order: write ' + Better);
    Exit(if Missing <> '' then 'the placeholder ' + Missing + ' is missing' else 'the placeholder ' + Extra + ' is not in the text');
  end;
  if (Into.Alone > 0) and (From.Alone = 0) and ((From.Marks <> nil) or (From.Doubled > 0)) then
    Result:= 'a single % cuts the text: write %%';
end;

{ A number in braces stands for a part the program puts in; each must be there as often as in the text. }
function PartsProblem(const pText: TTranslationToJudge): string;

  function Times(const pIn, pPart: string): Integer;
  begin
    Result:= (pIn.Length - pIn.Replace(pPart, '').Length) div pPart.Length;
  end;

begin
  Result:= '';
  for var Match in TRegEx.Matches(pText.Source + pText.Translation, '\{\d+\}') do
    if Times(pText.Source, Match.Value) <> Times(pText.Translation, Match.Value) then
      Exit(Format('%s must be there as often as in the text: %d time(s), not %d', [Match.Value, Times(pText.Source, Match.Value),
        Times(pText.Translation, Match.Value)]));
end;

{ What a spreadsheet or a code page made of the words. }
function DamageProblem(const pText: TTranslationToJudge): string;
const
  ERROR_VALUE = '^#([A-Z/]+[0-9]*[!?]|N/A|NV)$';
  DATE_OR_NUMBER = '^(\d{1,2}-[A-Z][a-z]{2}|[A-Z][a-z]{2}-\d{2}|\d(\.\d+)?E\+\d+)$';

  function Became(const pPattern: string): Boolean;
  begin
    Result:= TRegEx.IsMatch(pText.Translation, pPattern) and not TRegEx.IsMatch(pText.Source, pPattern);
  end;

begin
  if Became(ERROR_VALUE) then
    Result:= 'the spreadsheet read it as a formula: type an apostrophe in front'
  else if Became(DATE_OR_NUMBER) then
    Result:= 'the spreadsheet made a date or number of it: type an apostrophe in front'
  else if pText.CanLoseLetters and pText.Translation.Contains('?') and not pText.Source.Contains('?') then
    Result:= 'a ? can be a lost letter: save the table as "CSV UTF-8"'
  else
    Result:= '';
end;

{ How many letters of a caption are a key: && is a sign on the screen. }
function KeysIn(const pCaption: string): Integer;
begin
  Result:= TRegEx.Matches(pCaption.Replace('&&', ''), '&(?=[^\s])').Count;
end;

function CaptionProblem(const pText: TTranslationToJudge; var pWarnings: TArray<string>): string;
begin
  Result:= '';
  var Before:= KeysIn(pText.Source);
  if not pText.IsCaption and (Before <> 1) then
    Exit;
  var After:= KeysIn(pText.Translation);
  if (After > 1) and (Before <= 1) then
    Result:= 'two keys: only one & can stand before a letter; && is the sign itself'
  else if pText.Translation.Replace('&&', '').EndsWith('&') then
    Result:= 'the & at the end belongs to no letter'
  else if (Before = 1) and (After = 0) then
    pWarnings:= pWarnings + ['the & for the key is missing']
  else if (Before = 0) and (After = 1) then
    pWarnings:= pWarnings + ['the & makes the next letter a key; && is the sign itself'];
end;

function JudgeTranslation(const pText: TTranslationToJudge): TTranslationVerdict;

  function LinesOf(const pWords: string): Integer;
  begin
    Result:= Length(pWords.Replace(#13#10, #10).Replace(#13, #10).Split([#10]));
  end;

  function EndsOf(const pWords: string): string;
  begin
    Result:= Format('%d %d', [pWords.Length - pWords.TrimLeft.Length, pWords.Length - pWords.TrimRight.Length]);
  end;

begin
  Result:= Default(TTranslationVerdict);
  Result.Refusal:= DamageProblem(pText);
  if Result.Refusal = '' then
    Result.Refusal:= FormatProblem(pText, Result.Warnings);
  if Result.Refusal = '' then
    Result.Refusal:= PartsProblem(pText);
  if Result.Refusal = '' then
    Result.Refusal:= CaptionProblem(pText, Result.Warnings);
  if (pText.MaxLength > 0) and (pText.Translation.Length > pText.MaxLength) then
    Result.Warnings:= Result.Warnings + [Format('%d letters, %d fit into the place the text comes from', [pText.Translation.Length, pText.MaxLength])];
  if LinesOf(pText.Source) <> LinesOf(pText.Translation) then
    Result.Warnings:= Result.Warnings + [Format('%d lines, the text has %d', [LinesOf(pText.Translation), LinesOf(pText.Source)])]
  else if EndsOf(pText.Source.Replace(#13, '')) <> EndsOf(pText.Translation.Replace(#13, '')) then
    Result.Warnings:= Result.Warnings + ['other blanks at the ends: the text can be a part of a longer one'];
end;

end.

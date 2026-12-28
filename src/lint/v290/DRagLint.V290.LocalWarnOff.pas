unit DRagLint.V290.LocalWarnOff;

{ warning-message-off-not-restored: $WARN SYMBOL_DEPRECATED OFF in the middle of the implementation was written for one routine, and
  without $WARN SYMBOL_DEPRECATED ON (or DEFAULT) after it the message stays off for every routine below. A directive above the first
  routine is meant for the whole unit and is silent. The words WARNINGS and HINTS belong to warnings-off-not-restored, the other
  switches to directive-not-restored. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: one compiler message is switched off in the middle of a unit and stays off.</summary>
  RULE_WARN_LEFT_OFF = 'warning-message-off-not-restored';

/// <summary>Finds `{$WARN X OFF}` below the first routine of the unit that no later `{$WARN X ON}`, `DEFAULT` or `ERROR` ends.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per message id, on its first directive. Silent when no further routine follows the one it was written for, and in
/// a unit that saves and restores its options with $POPOPT.</returns>
function CheckWarnLeftOff(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.Diagnostics.ParseCache
  ;

const
  DIRECTIVE = '(?i)^(?:\{|\(\*)\$WARN\s+([A-Z_0-9]+)\s+(ON|OFF|ERROR|DEFAULT)\b';
  WORD_OFF  = 'OFF';
  WORD_POP  = '$POPOPT';
  N_ROUTINE = 'defProc';
  GROUP_ID    = 1;
  GROUP_STATE = 2;
  MSG_OFF = '{$WARN %0:s OFF} is not switched back on: %0:s stays off for the %1:s below it. Put {$WARN %0:s DEFAULT} behind the code that needs it, ' +
    'or put the directive at the top of the unit when all of it is meant';

type
  { One comment of the source: its text and the line and column of its first character, both from 1. }
  TNote = record
    Text: string;
    Line, Col: Integer;
  end;

{ The comments of a source, directives included; what looks like one inside a text is none. }
function NotesOf(const ASource: string): TArray<TNote>;
begin
  var LNotes: TList<TNote>:= TList<TNote>.Create;
  try
    var LLine: Integer:= 1;
    var LLineStart: Integer:= 0;
    var I: Integer:= 1;
    while I <= Length(ASource) do
    begin
      var LEnd: Integer:= I;  // the last character of what starts at I
      var LIsNote: Boolean:= True;
      if ASource[I] = '{' then LEnd:= Pos('}', ASource, I)
      else if (ASource[I] = '(') and (Copy(ASource, I + 1, 1) = '*') then
      begin
        LEnd:= Pos('*)', ASource, I + 2);
        if LEnd > 0 then Inc(LEnd);
      end
      else
      begin
        LIsNote:= False;
        if (ASource[I] = '/') and (Copy(ASource, I + 1, 1) = '/') then LEnd:= Pos(#10, ASource, I) - 1
        else if ASource[I] = '''' then
        begin
          LEnd:= I + 1;
          while (LEnd <= Length(ASource)) and not CharInSet(ASource[LEnd], ['''', #10]) do Inc(LEnd);
        end;
      end;
      if LEnd < I then LEnd:= Length(ASource);  // not closed
      if LIsNote then
      begin
        var LNote: TNote;
        LNote.Text:= Copy(ASource, I, LEnd - I + 1);
        LNote.Line:= LLine;
        LNote.Col:= I - LLineStart;
        LNotes.Add(LNote);
      end;
      for var LAt: Integer:= I to LEnd do
        if (LAt <= Length(ASource)) and (ASource[LAt] = #10) then
        begin
          Inc(LLine);
          LLineStart:= LAt;
        end;
      I:= LEnd + 1;
    end;
    Result:= LNotes.ToArray;
  finally
    LNotes.Free;
  end;
end;

{ How many routines stand below ALine beside the one the directive was written for: the routine that holds the line, else the next one. 0
  also when no routine stands above, because the directive is meant for the whole unit then. }
function RoutinesLeft(AUnit: TBugShapeUnit; ALine: Integer): Integer;
begin
  var LAbove: Boolean:= False;
  var LInside: Boolean:= False;
  Result:= 0;
  for var LRoutine: TTSNode in AUnit.Nodes(N_ROUTINE) do
  begin
    if not TBugShapeUnit.Routine(LRoutine).IsNull then Continue;
    if TBugShapeUnit.LineOf(LRoutine) > ALine then Inc(Result)
    else
    begin
      LAbove:= True;
      LInside:= Integer(LRoutine.EndPoint.row) + 1 >= ALine;
    end;
  end;
  if not LAbove then Exit(0);
  if not LInside and (Result > 0) then Dec(Result);
end;

function CheckWarnLeftOff(AUnit: TBugShapeUnit): TArray<TLintFinding>;
var
  LPlace: TNote;
begin
  Result:= nil;
  var LSource: string:= TEncoding.UTF8.GetString(TAstParseCache.Get(AUnit.Ctx.Path).RawSrc);
  if not LSource.ToUpper.Contains('$WARN ') or LSource.ToUpper.Contains(WORD_POP) then Exit;
  var LDirective: TRegEx:= TRegEx.Create(DIRECTIVE);
  var LOff: TDictionary<string, TNote>:= TDictionary<string, TNote>.Create;
  var LOrder: TList<string>:= TList<string>.Create;
  try
    for var LNote: TNote in NotesOf(LSource) do
    begin
      var LMatch: TMatch:= LDirective.Match(LNote.Text);
      if not LMatch.Success then Continue;
      var LId: string:= LMatch.Groups[GROUP_ID].Value.ToUpper;
      if not SameText(LMatch.Groups[GROUP_STATE].Value, WORD_OFF) then LOff.Remove(LId)
      else if LOff.TryAdd(LId, LNote) and not LOrder.Contains(LId) then LOrder.Add(LId);
    end;
    for var LId: string in LOrder do
    begin
      if not LOff.TryGetValue(LId, LPlace) then Continue;
      var LLeft: Integer:= RoutinesLeft(AUnit, LPlace.Line);
      if LLeft = 0 then Continue;
      var LFinding: TLintFinding:= Default(TLintFinding);
      LFinding.RuleId:= RULE_WARN_LEFT_OFF;
      LFinding.FileId:= AUnit.Ctx.FileId;
      LFinding.FilePath:= AUnit.Ctx.Path;
      LFinding.StartLine:= LPlace.Line;
      LFinding.EndLine:= LPlace.Line;
      LFinding.StartCol:= LPlace.Col;
      LFinding.EndCol:= LPlace.Col + Length(LPlace.Text);
      LFinding.Message:= Format(MSG_OFF, [LId, if LLeft = 1 then 'routine' else IntToStr(LLeft) + ' routines']);
      Result:= Result + [LFinding];
    end;
  finally
    LOrder.Free;
    LOff.Free;
  end;
end;

end.

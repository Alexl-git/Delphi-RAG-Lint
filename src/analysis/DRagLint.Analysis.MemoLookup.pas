unit DRagLint.Analysis.MemoLookup;

{ 2.9 RESOLVE29: does a function keep its answers in a dictionary of its own object? The fill of such a dictionary was
  scored as "writes its own fields", and every caller of the function inherited that. Text only: no database, no file. }

interface

/// <summary>Whether a function remembers its answers in the dictionary <c>AContainer</c>: it looks a key up, answers the
/// value found, and on a miss stores the answer it returns under the SAME key.</summary>
/// <param name="ALines">The lines of the unit.</param>
/// <param name="AImplStart">1-based line of the implementation heading.</param>
/// <param name="AImplEnd">1-based last line of the implementation.</param>
/// <param name="AContainer">The bare name of the dictionary, any case.</param>
/// <returns>True when ALL hold: the routine is a function; it calls <c>AContainer.TryGetValue(K, V)</c> exactly once, as
/// <c>if .. TryGetValue(K, V) then Exit</c> / <c>then Exit(V)</c> or as <c>if not .. then</c> with a block; every
/// <c>Add(K, W)</c>, <c>AddOrSetValue(K, W)</c> and <c>AContainer[K]:= W</c>, at least one, runs on the miss only, stores
/// under the text of the same key, no name of which is assigned in between, and <c>W</c> is what the function returns;
/// otherwise the container is only created, tested for nil, counted or cleared. 2.9 W56: the lookup may also be one
/// <c>AContainer.ContainsKey(K)</c> as <c>if .. then Exit(C[K])</c>, <c>if not .. then</c> or <c>if .. then .. else</c>;
/// then every <c>C[K]</c> that is read is the answer (<c>Result:= C[K]</c>, <c>Exit(C[K])</c>), one of them on the hit, and
/// a stored value that is read back that way may be any expression. False for every other shape, such as a
/// counter (the fill runs after a hit too) or a registration (the answer says whether the key was there).</returns>
/// <remarks>Such a routine still changes an object: the purity stage answers "not proven" for it, never effect-free,
/// because the comparer and the notifications of a dictionary are virtual.</remarks>
function IsMemoLookup(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AContainer: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  DRagLint.Analysis.Purity;

const
  RESULT_NAME = 'Result';

type
  { The body as one line: Code with comments and literals blanked, Raw as written; one position in both. }
  TBodyText = record
    Code: string;
    Raw : string;
  end;

  { One stored value: where the statement starts, the key as written, the value. }
  TMemoFill = record
    At   : Integer;
    Key  : string;
    Value: string;
  end;

  { The lookup and the fills of one container. }
  TMemoUse = record
    Lookups : Integer;
    LookAt  : Integer;   { position of the container in the lookup }
    LookEnd : Integer;   { position behind its closing parenthesis }
    Key     : string;
    Value   : string;
    Fills   : TArray<TMemoFill>;
    IsContains: Boolean;            { the lookup is ContainsKey }
    Reads   : TArray<TMemoFill>;    { `C[K]` or `C.Items[K]` as the answer; no Value }
  end;

function Matches(const AText, APattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(AText, APattern, [roIgnoreCase]);
end;

function ReadBody(const ALines: TArray<string>; AFrom, ATo: Integer): TBodyText;
begin
  Result:= Default(TBodyText);
  var InBrace: Boolean:= False;
  var InParen: Boolean:= False;
  for var I: Integer:= AFrom to ATo do
  begin
    Result.Code:= Result.Code + MaskLineKeepingColumns(ALines[I - 1], InBrace, InParen) + ' ';
    Result.Raw:= Result.Raw + ALines[I - 1] + ' ';
  end;
  { a mask that lost a column would compare the wrong texts }
  if Length(Result.Code) <> Length(Result.Raw) then Result.Code:= '';
end;

{ The position of the bracket that closes the one at AOpen, 0 when it does not close. ACommas: the top-level commas. }
function CloseAt(const ACode: string; AOpen: Integer; out ACommas: TArray<Integer>): Integer;
begin
  Result:= 0;
  ACommas:= nil;
  var Depth: Integer:= 0;
  for var I: Integer:= AOpen to Length(ACode) do
  begin
    if CharInSet(ACode[I], ['(', '[']) then Inc(Depth)
    else if CharInSet(ACode[I], [')', ']']) then Dec(Depth)
    else if (ACode[I] = ',') and (Depth = 1) then ACommas:= ACommas + [I];
    if Depth = 0 then Exit(I);
  end;
end;

{ The text AFrom..ATo - 1 as written, blanks removed. }
function Squeezed(const ARaw: string; AFrom, ATo: Integer): string;
begin
  Result:= Trim(Copy(ARaw, AFrom, ATo - AFrom)).Replace(' ', '').Replace(#9, '');
end;

{ Pascal names ignore case, literals do not. }
function SameKey(const A, B: string): Boolean;
begin
  Result:= if A.Contains('''') then A = B else SameText(A, B);
end;

{ `C[K]:= W;` at the bracket AOpen. }
function ReadIndexedFill(const ABody: TBodyText; AAt, AOpen: Integer; out AFill: TMemoFill): Boolean;
begin
  var Commas: TArray<Integer>;
  var Close: Integer:= CloseAt(ABody.Code, AOpen, Commas);
  if Close = 0 then Exit(False);
  var M: TMatch:= TRegEx.Match(Copy(ABody.Code, Close + 1, MaxInt), '^\s*:=\s*([^;]*?)\s*(;|end\b|else\b)', [roIgnoreCase]);
  Result:= M.Success;
  AFill.At:= AAt;
  AFill.Key:= Squeezed(ABody.Raw, AOpen + 1, Close);
  AFill.Value:= if M.Success then M.Groups[1].Value else '';
end;

{ The answer `Result:= C[K]` or `Exit(C[K])`: the bracket at AOpen, the container at AAt. }
function ReadAnswer(const ABody: TBodyText; AAt, AOpen: Integer; out ARead: TMemoFill): Boolean;
begin
  ARead:= Default(TMemoFill);
  var Commas: TArray<Integer>;
  var Close: Integer:= CloseAt(ABody.Code, AOpen, Commas);
  if Close = 0 then Exit(False);
  ARead.At:= AAt;
  ARead.Key:= Squeezed(ABody.Raw, AOpen + 1, Close);
  var Before: string:= Copy(ABody.Code, 1, AAt - 1);
  var After: string:= Copy(ABody.Code, Close + 1, MaxInt);
  Result:= Matches(Before, '\bExit\s*\(\s*(Self\s*\.\s*)?$') and Matches(After, '^\s*\)\s*(;|end\b|else\b)') or
    Matches(Before, '\bResult\s*:=\s*(Self\s*\.\s*)?$') and Matches(After, '^\s*(;|end\b|else\b)');
end;

{ Files the use of the container at AAt (its name ends before AEnd). False: a use that is no part of a memo. }
function ReadUse(const ABody: TBodyText; AAt, AEnd: Integer; var AUse: TMemoUse): Boolean;
begin
  var Rest: string:= Copy(ABody.Code, AEnd, MaxInt);
  var Fill: TMemoFill:= Default(TMemoFill);
  var M: TMatch:= TRegEx.Match(Rest, '^\s*\.\s*(TryGetValue|Add|AddOrSetValue)\s*\(', [roIgnoreCase]);
  if M.Success then
  begin
    var Commas: TArray<Integer>;
    var Open: Integer:= AEnd + M.Length - 1;
    var Close: Integer:= CloseAt(ABody.Code, Open, Commas);
    if (Close = 0) or (Length(Commas) <> 1) then Exit(False);
    Fill.At:= AAt;
    Fill.Key:= Squeezed(ABody.Raw, Open + 1, Commas[0]);
    Fill.Value:= Squeezed(ABody.Raw, Commas[0] + 1, Close);
    if SameText(M.Groups[1].Value, 'TryGetValue') then
    begin
      Inc(AUse.Lookups);
      AUse.LookAt:= AAt;
      AUse.LookEnd:= Close + 1;
      AUse.Key:= Fill.Key;
      AUse.Value:= Fill.Value;
    end
    else
      AUse.Fills:= AUse.Fills + [Fill];
    Exit(True);
  end;
  M:= TRegEx.Match(Rest, '^\s*\.\s*ContainsKey\s*\(', [roIgnoreCase]);
  if M.Success then
  begin
    var Commas: TArray<Integer>;
    var Close: Integer:= CloseAt(ABody.Code, AEnd + M.Length - 1, Commas);
    if (Close = 0) or (Length(Commas) > 0) then Exit(False);
    Inc(AUse.Lookups);
    AUse.IsContains:= True;
    AUse.LookAt:= AAt;
    AUse.LookEnd:= Close + 1;
    AUse.Key:= Squeezed(ABody.Raw, AEnd + M.Length, Close);
    Exit(True);
  end;
  if Matches(Rest, '^\s*(\.\s*Items\s*)?\[') then
  begin
    var Open: Integer:= AEnd + Pos('[', Rest) - 1;
    Result:= ReadIndexedFill(ABody, AAt, Open, Fill);
    if Result then
      AUse.Fills:= AUse.Fills + [Fill]
    else
    begin
      Result:= ReadAnswer(ABody, AAt, Open, Fill);
      if Result then AUse.Reads:= AUse.Reads + [Fill];
    end;
    Exit;
  end;
  Result:= Matches(Rest, '^\s*(\.\s*(Count|Clear)\b|:=|=\s*nil\b|<>\s*nil\b)') or
    (Matches(Rest, '^\s*\)') and Matches(Copy(ABody.Code, 1, AAt - 1), '\bAssigned\s*\(\s*$'));
end;

{ The function returns the variable AName. }
function IsReturned(const ACode, AName: string): Boolean;
begin
  Result:= Matches(AName, '^\w+$') and (SameText(AName, RESULT_NAME) or
    Matches(ACode, '\bExit\s*\(\s*' + AName + '\s*\)|\bResult\s*:=\s*' + AName + '\s*(;|end\b|else\b)'));
end;

{ Position behind the statement that starts at AFrom: a begin..end block, or up to its semicolon. }
function StatementEnd(const ACode: string; AFrom: Integer): Integer;
begin
  if not Matches(Copy(ACode, AFrom, MaxInt), '^\s*begin\b') then
  begin
    var Semi: Integer:= PosEx(';', ACode, AFrom);
    Exit(if Semi = 0 then AFrom else Semi);
  end;
  var Depth: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(Copy(ACode, AFrom, MaxInt), '\b(begin|case|try|asm|end)\b', [roIgnoreCase]) do
  begin
    if SameText(M.Value, 'end') then Dec(Depth) else Inc(Depth);
    if Depth = 0 then Exit(AFrom + M.Index);
  end;
  Result:= AFrom;
end;

{ The part of the code that runs only when the key was not found: AFrom..ATo - 1. }
function MissRange(const ACode: string; const AUse: TMemoUse; out AFrom, ATo: Integer): Boolean;
begin
  AFrom:= AUse.LookEnd;
  ATo:= Length(ACode) + 1;
  var Before: string:= Copy(ACode, 1, AUse.LookAt - 1);
  var After: string:= Copy(ACode, AUse.LookEnd, MaxInt);
  if Matches(Before, '\bif\s+not\s+(Self\s*\.\s*)?$') then
  begin
    var M: TMatch:= TRegEx.Match(After, '^\s*then\b', [roIgnoreCase]);
    if not M.Success then Exit(False);
    Inc(AFrom, M.Length);
    ATo:= StatementEnd(ACode, AFrom);
    Exit(True);
  end;
  { `if C.TryGetValue(..) then Exit` and `if Assigned(C) and C.TryGetValue(..) then Exit(V)` }
  Result:= Matches(Before, '\bif\s+(\(?\s*(Assigned\s*\(\s*\w+\s*\)|\w+\s*<>\s*nil)\s*\)?\s+and\s+)?(Self\s*\.\s*)?$') and
    (Matches(After, '^\s*then\s+Exit\s*\(\s*' + AUse.Value + '\s*\)\s*;') or
     (SameText(AUse.Value, RESULT_NAME) and Matches(After, '^\s*then\s+Exit\s*;')));
end;

{ A name of the key is assigned in ASpan: the value would be stored under another key. }
function KeyChanges(const ASpan, AKey: string): Boolean;
begin
  Result:= False;
  for var M: TMatch in TRegEx.Matches(AKey, '[A-Za-z_]\w*') do
    { C[K]:= W assigns no part of K; K[0]:= W and K.Part[0]:= W do }
    if Matches(ASpan, '\b' + M.Value + '\b([\w.^\s]*\[[^;:\]]*\])*[^;:\]]*:=|\b(Inc|Dec|SetLength|Delete|Insert)\s*\([^;)]*\b' + M.Value + '\b') then Exit(True);
end;

{ 2.9 W56: the part of the code that runs only when ContainsKey said no: AFrom..ATo - 1. }
function ContainsMiss(const ACode: string; const AUse: TMemoUse; out AFrom, ATo: Integer): Boolean;
begin
  AFrom:= AUse.LookEnd;
  ATo:= Length(ACode) + 1;
  var Before: string:= Copy(ACode, 1, AUse.LookAt - 1);
  var M: TMatch:= TRegEx.Match(Copy(ACode, AUse.LookEnd, MaxInt), '^\s*then\b', [roIgnoreCase]);
  if not M.Success then Exit(False);
  Inc(AFrom, M.Length);
  if Matches(Before, '\bif\s+not\s+(Self\s*\.\s*)?$') then
  begin
    ATo:= StatementEnd(ACode, AFrom);
    Exit(True);
  end;
  if not Matches(Before, '\bif\s+(Self\s*\.\s*)?$') then Exit(False);
  { `then Exit(C[K]);` or `then Result:= C[K] else ..`: the answer itself is checked as a read }
  var Hit: TMatch:= TRegEx.Match(Copy(ACode, AFrom, MaxInt), '^\s*(Exit\s*\([^;]*?\)\s*;|Result\s*:=[^;]*?\belse\b)', [roIgnoreCase]);
  if not Hit.Success then Exit(False);
  Inc(AFrom, Hit.Length);
  if not Hit.Value.EndsWith(';') then ATo:= StatementEnd(ACode, AFrom);
  Result:= True;
end;

{ 2.9 W56: the ContainsKey shape. The answer is the value under the key, on a hit and on a miss. }
function IsContainsMemo(const ABody: TBodyText; const AUse: TMemoUse): Boolean;
begin
  Result:= False;
  var MissFrom, MissTo: Integer;
  if not ContainsMiss(ABody.Code, AUse, MissFrom, MissTo) then Exit;
  var IsHitRead: Boolean:= False;
  for var R: TMemoFill in AUse.Reads do
  begin
    if (R.At < AUse.LookEnd) or not SameKey(R.Key, AUse.Key) or
       KeyChanges(Copy(ABody.Code, AUse.LookEnd, R.At - AUse.LookEnd), AUse.Key) then Exit;
    IsHitRead:= IsHitRead or (R.At < MissFrom) or (R.At >= MissTo);
  end;
  if not IsHitRead then Exit;
  for var F: TMemoFill in AUse.Fills do
  begin
    if (F.At < MissFrom) or (F.At >= MissTo) or not SameKey(F.Key, AUse.Key) or
       KeyChanges(Copy(ABody.Code, MissFrom, F.At - MissFrom), AUse.Key) then Exit;
    var IsReadBack: Boolean:= False;
    for var R: TMemoFill in AUse.Reads do IsReadBack:= IsReadBack or (R.At > F.At);
    if not IsReadBack and (not IsReturned(ABody.Code, F.Value) or
       Matches(Copy(ABody.Code, F.At, MaxInt), ';.*\b' + F.Value + '\s*:=')) then Exit;
  end;
  Result:= True;
end;

function IsMemoLookup(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AContainer: string): Boolean;
begin
  Result:= False;
  if not InRange(AImplStart, 1, AImplEnd) or (AImplEnd > Length(ALines)) or not Matches(AContainer, '^\w+$') then Exit;
  var Body: TBodyText:= ReadBody(ALines, AImplStart, AImplEnd);
  if not Matches(Body.Code, '^\s*(class\s+)?function\b') then Exit;
  var Use: TMemoUse:= Default(TMemoUse);
  for var M: TMatch in TRegEx.Matches(Body.Code, '(?<![\w.])(Self\s*\.\s*)?(' + AContainer + ')\b', [roIgnoreCase]) do
    if not ReadUse(Body, M.Groups[2].Index, M.Groups[2].Index + M.Groups[2].Length, Use) then Exit;
  Result:= Use.IsContains and (Use.Lookups = 1) and (Length(Use.Fills) > 0) and IsContainsMemo(Body, Use);
  var MissFrom, MissTo: Integer;
  var IsOtherShape: Boolean:= Use.IsContains or (Length(Use.Reads) > 0);
  if IsOtherShape or (Use.Lookups <> 1) or (Length(Use.Fills) = 0) or not IsReturned(Body.Code, Use.Value)
     or not MissRange(Body.Code, Use, MissFrom, MissTo) then Exit;
  for var F: TMemoFill in Use.Fills do
  begin
    var IsMemo: Boolean:= (F.At >= MissFrom) and (F.At < MissTo) and SameKey(F.Key, Use.Key) and IsReturned(Body.Code, F.Value);
    if IsMemo then
      IsMemo:= not KeyChanges(Copy(Body.Code, MissFrom, F.At - MissFrom), Use.Key) and
        not Matches(Copy(Body.Code, F.At, MaxInt), ';.*\b' + F.Value + '\s*:=\s*(?!' + Use.Value + '\s*;)');
    if not IsMemo then Exit;
  end;
  Result:= True;
end;

end.
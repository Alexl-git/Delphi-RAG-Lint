unit DRagLint.LSP.HeldFindings;

/// <summary>2.15 LSPEND315: what the editor shows of a unit from a save until the new findings are there.</summary>
/// <remarks>
/// The full check of a saved unit takes seconds. Until 2.14 `lsp --full-rules` took its findings away for that time, and
/// `lsp --proxy --merge-diagnostics --full-rules` left them at the line numbers of the text before the save. The decision:
/// <para>Edit: nothing is sent. The editor moves what it shows with the text. When something has to be sent while the text in the editor is newer
/// than the one that was checked, each finding is moved to its line in the newer text.</para>
/// <para>Save: the findings of the last full check stay, moved to their lines in the saved text. A finding whose first or last line was changed or
/// deleted goes at once. What the quick check of the server can judge is judged anew at once. When the full check has answered, its set is all
/// there is.</para>
/// <para>A newer save while the check runs: that check is ended, its answer is not shown.</para>
/// <para>Close: everything goes, a running check is ended.</para>
/// <para>Failed check: nothing newer will come, so the old findings go; the quick check stays, with the notice full-check-missing.</para>
/// <para>A message that names another line in its text may name the old line until the new findings are there.</para>
/// Pure functions on values: no state, any thread.
/// </remarks>

interface

uses
  System.JSON;

type
  /// <summary>Where the lines of one text are in another one.</summary>
  /// <remarks>Lines count from 0, as in the language server protocol. A line has a place only when it is the same line, character by character.</remarks>
  TLineMap = record
  strict private
    FTo  : TArray<Integer>; { old line -> new line, -1 = changed or gone; empty when FSame }
    FSame: Boolean;
    procedure Match(const AOld, ANew: TArray<string>; AOldFrom, AOldTo, ANewFrom, ANewTo: Integer);
  public
    /// <summary>Compares two texts.</summary>
    /// <param name="AOld">Lines of the text the positions belong to.</param>
    /// <param name="ANew">Lines of the text the positions are wanted in.</param>
    /// <returns>The map from AOld to ANew.</returns>
    /// <remarks>Equal lines at both ends first, then lines that occur once in both texts, in the longest order they share.</remarks>
    class function Between(const AOld, ANew: TArray<string>): TLineMap; static;
    /// <summary>The place of one line.</summary>
    /// <param name="ALine">Line of the old text, from 0.</param>
    /// <returns>Its line in the new text; -1 when it was changed or deleted.</returns>
    function LineOf(ALine: Integer): Integer;
    /// <summary>True when both texts are equal: every position stays.</summary>
    property Same: Boolean read FSame;
  end;

  /// <summary>The answer of the last full check of one unit, kept until the next one.</summary>
  /// <remarks>Default(THeldFindings) holds nothing.</remarks>
  THeldFindings = record
    /// <summary>What was shown: an LSP Diagnostic array as JSON; '' = nothing is held.</summary>
    Shown: string;
    /// <summary>What the quick check had found in the same text, as JSON: these findings are judged anew at once.</summary>
    Own: string;
    /// <summary>The lines of the text both belong to.</summary>
    Text: TArray<string>;
    /// <summary>What the findings depend on besides the text (project, compiler); another value makes them useless.</summary>
    Context: string;
    /// <summary>The findings to show until the next full check has answered.</summary>
    /// <param name="AOwn">The quick check of the text as it is now; not changed, not kept. nil = none.</param>
    /// <param name="ANow">The lines of that text.</param>
    /// <returns>A new array for the caller: the held findings at their lines in ANow without those that are known to be gone, then the new ones of AOwn.</returns>
    /// <remarks>For an unchanged text and unchanged quick findings it is Shown again, in the same order. A finding of the quick check that the full
    /// check had left out stays left out.</remarks>
    function Meanwhile(const AOwn: TJSONArray; const ANow: TArray<string>): TJSONArray;
  end;

/// <summary>The lines of a text, split as TLiveDocuments.ReadLines splits an editor text.</summary>
/// <param name="AText">Whole text; CR LF, LF and CR all end a line.</param>
/// <returns>The lines without their ends.</returns>
function TextLines(const AText: string): TArray<string>;

/// <summary>The lines of a file as it is on disk now.</summary>
/// <param name="APath">The source file.</param>
/// <returns>Its lines; nil when it is not there or cannot be read.</returns>
function SavedLines(const APath: string): TArray<string>;

/// <summary>One finding at its line in another text.</summary>
/// <param name="AFinding">LSP Diagnostic; not changed.</param>
/// <param name="AMap">The way from its text to the other one.</param>
/// <returns>A new object for the caller; nil when its first or last line was changed or deleted, or it has no range.</returns>
function MovedFinding(const AFinding: TJSONObject; const AMap: TLineMap): TJSONObject;

/// <summary>A set of findings, each at its line in another text.</summary>
/// <param name="AFindings">LSP Diagnostic array as JSON; '' = none.</param>
/// <param name="AMap">The way from their text to the other one.</param>
/// <returns>The array as JSON without the findings whose lines were changed; AFindings itself when the texts are equal.</returns>
function MovedFindings(const AFindings: string; const AMap: TLineMap): string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  DRagLint.Core.Encoding;

function TextLines(const AText: string): TArray<string>;
begin
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= AText;
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end;
end;

function SavedLines(const APath: string): TArray<string>;
begin
  Result:= nil;
  if not FileExists(APath) then Exit;
  try
    Result:= ReadSourceFileLines(APath);
  except
    on E: EStreamError do Result:= nil; { another program holds it: the check says so itself }
    on E: EInOutError do Result:= nil;
  end;
end;

{ ---- TLineMap ---- }

class function TLineMap.Between(const AOld, ANew: TArray<string>): TLineMap;
begin
  Result:= Default(TLineMap);
  Result.FSame:= Length(AOld) = Length(ANew);
  for var I: Integer:= 0 to High(AOld) do
  begin
    if not Result.FSame then Break;
    Result.FSame:= AOld[I] = ANew[I];
  end;
  if Result.FSame then Exit;
  SetLength(Result.FTo, Length(AOld));
  for var I: Integer:= 0 to High(AOld) do Result.FTo[I]:= -1;
  Result.Match(AOld, ANew, 0, Length(AOld), 0, Length(ANew));
end;

function TLineMap.LineOf(ALine: Integer): Integer;
begin
  if FSame then Exit(ALine);
  Result:= if (ALine >= 0) and (ALine < Length(FTo)) then FTo[ALine] else -1;
end;

{ AOldTo and ANewTo are behind the last line. }
procedure TLineMap.Match(const AOld, ANew: TArray<string>; AOldFrom, AOldTo, ANewFrom, ANewTo: Integer);
type
  TOnce = record
    OldLine, NewLine: Integer; { -1 = none, -2 = more than one }
  end;
const
  NONE = -1;
  MANY = -2;
begin
  while (AOldFrom < AOldTo) and (ANewFrom < ANewTo) and (AOld[AOldFrom] = ANew[ANewFrom]) do
  begin
    FTo[AOldFrom]:= ANewFrom;
    Inc(AOldFrom);
    Inc(ANewFrom);
  end;
  while (AOldFrom < AOldTo) and (ANewFrom < ANewTo) and (AOld[AOldTo - 1] = ANew[ANewTo - 1]) do
  begin
    Dec(AOldTo);
    Dec(ANewTo);
    FTo[AOldTo]:= ANewTo;
  end;
  if (AOldFrom >= AOldTo) or (ANewFrom >= ANewTo) then Exit;

  { the lines that occur once on each side, in the order of the old text }
  var OldLines, NewLines: TArray<Integer>;
  SetLength(OldLines, AOldTo - AOldFrom);
  SetLength(NewLines, AOldTo - AOldFrom);
  var Count: Integer:= 0;
  var Once: TDictionary<string, TOnce>:= TDictionary<string, TOnce>.Create;
  try
    var One: TOnce;
    for var I: Integer:= AOldFrom to AOldTo - 1 do
    begin
      if Once.TryGetValue(AOld[I], One) then One.OldLine:= MANY
      else
      begin
        One.OldLine:= I;
        One.NewLine:= NONE;
      end;
      Once.AddOrSetValue(AOld[I], One);
    end;
    for var I: Integer:= ANewFrom to ANewTo - 1 do
      if Once.TryGetValue(ANew[I], One) then
      begin
        One.NewLine:= if One.NewLine = NONE then I else MANY;
        Once.AddOrSetValue(ANew[I], One);
      end;
    for var I: Integer:= AOldFrom to AOldTo - 1 do
      if Once.TryGetValue(AOld[I], One) and (One.OldLine >= 0) and (One.NewLine >= 0) then
      begin
        OldLines[Count]:= I;
        NewLines[Count]:= One.NewLine;
        Inc(Count);
      end;
  finally
    Once.Free;
  end;
  if Count = 0 then Exit;
  SetLength(OldLines, Count);
  SetLength(NewLines, Count);

  { the longest rising row of NewLines: Tails[K] = index of the smallest end of a row of K + 1 lines }
  var Tails: TArray<Integer>:= nil;
  var Before: TArray<Integer>;
  SetLength(Before, Length(NewLines));
  for var I: Integer:= 0 to High(NewLines) do
  begin
    var Low_: Integer:= 0;
    var High_: Integer:= Length(Tails);
    while Low_ < High_ do
    begin
      var Middle: Integer:= (Low_ + High_) div 2;
      if NewLines[Tails[Middle]] < NewLines[I] then Low_:= Middle + 1 else High_:= Middle;
    end;
    Before[I]:= if Low_ = 0 then NONE else Tails[Low_ - 1];
    if Low_ = Length(Tails) then Tails:= Tails + [I] else Tails[Low_]:= I;
  end;
  var Row: TArray<Integer>;
  SetLength(Row, Length(Tails));
  var At: Integer:= Tails[High(Tails)];
  for var K: Integer:= High(Row) downto 0 do
  begin
    Row[K]:= At;
    At:= Before[At];
  end;

  { each of them is a fixed point; what lies between two of them is compared for itself }
  for var K: Integer in Row do
  begin
    Match(AOld, ANew, AOldFrom, OldLines[K], ANewFrom, NewLines[K]);
    FTo[OldLines[K]]:= NewLines[K];
    AOldFrom:= OldLines[K] + 1;
    ANewFrom:= NewLines[K] + 1;
  end;
  Match(AOld, ANew, AOldFrom, AOldTo, ANewFrom, ANewTo);
end;

{ ---- findings ---- }

function ParsedArray(const AJson: string): TJSONArray;
begin
  Result:= nil;
  if AJson = '' then Exit;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(AJson);
  if Doc is TJSONArray then Exit(TJSONArray(Doc));
  Doc.Free;
end;

{ Rule and place: two findings with the same key are the same finding. }
function KeyOf(const AFinding: TJSONObject): string;
begin
  Result:= Format('%s|%d|%d', [LowerCase(AFinding.GetValue<string>('code', '')), AFinding.GetValue<Integer>('range.start.line', -1),
    AFinding.GetValue<Integer>('range.start.character', -1)]);
end;

function MovedFinding(const AFinding: TJSONObject; const AMap: TLineMap): TJSONObject;

  function Position(ALine: Integer; const AEnd: string): TJSONObject;
  begin
    Result:= TJSONObject.Create;
    Result.AddPair('line', TJSONNumber.Create(ALine));
    Result.AddPair('character', TJSONNumber.Create(AFinding.GetValue<Integer>('range.' + AEnd + '.character', 0)));
  end;

begin
  if AMap.Same then Exit(AFinding.Clone as TJSONObject);
  var First: Integer:= AMap.LineOf(AFinding.GetValue<Integer>('range.start.line', -1));
  var Last: Integer:= AMap.LineOf(AFinding.GetValue<Integer>('range.end.line', -1));
  if (First < 0) or (Last < First) then Exit(nil);
  Result:= AFinding.Clone as TJSONObject;
  var Range: TJSONObject:= Result.GetValue('range') as TJSONObject;
  Range.RemovePair('start').Free;
  Range.RemovePair('end').Free;
  Range.AddPair('start', Position(First, 'start'));
  Range.AddPair('end', Position(Last, 'end'));
end;

function MovedFindings(const AFindings: string; const AMap: TLineMap): string;
begin
  if (AFindings = '') or AMap.Same then Exit(AFindings);
  var All: TJSONArray:= ParsedArray(AFindings);
  if All = nil then Exit('');
  var Moved: TJSONArray:= TJSONArray.Create;
  try
    for var Item: TJSONValue in All do
    begin
      var One: TJSONObject:= MovedFinding(Item as TJSONObject, AMap);
      if One <> nil then Moved.AddElement(One);
    end;
    Result:= Moved.ToJSON;
  finally
    Moved.Free;
    All.Free;
  end;
end;

{ ---- THeldFindings ---- }

function THeldFindings.Meanwhile(const AOwn: TJSONArray; const ANow: TArray<string>): TJSONArray;
begin
  Result:= TJSONArray.Create;
  var Map: TLineMap:= TLineMap.Between(Text, ANow);
  var Fresh   : TDictionary<string, TJSONObject>:= TDictionary<string, TJSONObject>.Create; { the quick check now }
  var Quick   : TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;         { the quick check then, old lines }
  var Known   : TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;         { shown, or left out on purpose; new lines }
  var OldOwn  : TJSONArray:= ParsedArray(Own);
  var OldShown: TJSONArray:= ParsedArray(Shown);
  try
    if AOwn <> nil then
      for var Item: TJSONValue in AOwn do Fresh.AddOrSetValue(KeyOf(Item as TJSONObject), Item as TJSONObject);
    if OldOwn <> nil then
      for var Item: TJSONValue in OldOwn do
      begin
        Quick.AddOrSetValue(KeyOf(Item as TJSONObject), True);
        var Moved: TJSONObject:= MovedFinding(Item as TJSONObject, Map);
        if Moved <> nil then Known.AddOrSetValue(KeyOf(Moved), True);
        Moved.Free;
      end;
    if OldShown <> nil then
      for var Item: TJSONValue in OldShown do
      begin
        var Moved: TJSONObject:= MovedFinding(Item as TJSONObject, Map);
        if Moved = nil then Continue;
        var Now_: TJSONObject:= nil;
        if Quick.ContainsKey(KeyOf(Item as TJSONObject)) and not Fresh.TryGetValue(KeyOf(Moved), Now_) then
        begin
          Moved.Free; { the quick check judges it, and it is gone }
          Continue;
        end;
        if (Now_ <> nil) and (Now_.GetValue<string>('message', '') <> Moved.GetValue<string>('message', '')) then
        begin
          Moved.Free;
          Moved:= Now_.Clone as TJSONObject;
        end;
        Known.AddOrSetValue(KeyOf(Moved), True);
        Result.AddElement(Moved);
      end;
    if AOwn <> nil then
      for var Item: TJSONValue in AOwn do
        if not Known.ContainsKey(KeyOf(Item as TJSONObject)) then Result.AddElement(Item.Clone as TJSONValue);
  finally
    OldShown.Free;
    OldOwn.Free;
    Known.Free;
    Quick.Free;
    Fresh.Free;
  end;
end;

end.

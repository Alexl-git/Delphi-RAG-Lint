unit DRagLint.Report.TextsMatch;

{ drag-lint 2.18, translation helper, step two (lane TRANSSTEP2): compares the texts of the program of today with the kept translations: what
  is valid, out of date, moved, new or gone. A text without a name has its hash in its key, so a changed one looks like one text gone and one
  new: the old translation is offered for it, never taken. }

interface

uses
  DRagLint.Report.Texts,
  DRagLint.Report.TextsStore;

type
  /// <summary>What is known about a text of today.</summary>
  TTranslationState = (
    /// <summary>No translation, and none to offer.</summary>
    tsNew,
    /// <summary>Its translation was made for this very text.</summary>
    tsValid,
    /// <summary>It has a translation, but the text was changed since, or somebody marked it.</summary>
    tsOutdated,
    /// <summary>The text that had this translation is gone, and this is the one new text with the same words, or the only one of them whose key
    /// differs in one name: a component, a routine or a unit was renamed.</summary>
    tsMoved,
    /// <summary>No translation of its own; the one of a changed text at the same place, or of the same words elsewhere, may fit.</summary>
    tsOffered);

  /// <summary>One text of today.</summary>
  TTextMatch = record
    /// <summary>Its state.</summary>
    State: TTranslationState;
    /// <summary>The index of the translation it has or is offered; -1 = none.</summary>
    Known: Integer;
  end;

  /// <summary>What the run could see. A text that was not looked for is not gone.</summary>
  TTextScope = record
    /// <summary>True = the texts of the field repository were read.</summary>
    HasRepo: Boolean;
    /// <summary>Units with a file that was not read, or not to its end.</summary>
    UnreadUnits: TArray<string>;
  end;

  /// <summary>The comparison.</summary>
  TTextMatches = record
    /// <summary>One for each text of today, in the same order.</summary>
    Texts: TArray<TTextMatch>;
    /// <summary>Translations whose text is not in the program of today.</summary>
    Gone: TArray<Integer>;
    /// <summary>Translations whose text this run could not see.</summary>
    NotSeen: TArray<Integer>;
  end;

const
  /// <summary>The word of each state in the table.</summary>
  TRANSLATION_STATES: array[TTranslationState] of string = ('new', 'ok', 'outdated', 'ok', 'offered');

/// <summary>The place of a text without a name: its key up to the hash.</summary>
/// <param name="pKey">The key.</param>
/// <returns>'' for a text with a name.</returns>
/// <remarks>Pure.</remarks>
function PlaceOfKey(const pKey: string): string;

/// <summary>Compares the texts of today with the kept translations.</summary>
/// <param name="pTexts">The texts of today.</param>
/// <param name="pKnown">The kept translations.</param>
/// <param name="pScope">What the run could see.</param>
/// <returns>The comparison.</returns>
/// <remarks>Pure. Keys are compared without case, as Delphi compares names.</remarks>
function MatchTexts(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pScope: TTextScope): TTextMatches;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  DRagLint.Core.NameRegEx;

const
  NONE = -1;
  REPO_PREFIX = 'repo:';

type
  { The indexes of all texts, or of all translations, that have something in common. }
  TIndexLists = TObjectDictionary<string, TList<Integer>>;

  { A lost and a new text at one place. }
  TAlikePair = record
    Gone: Integer;
    New: Integer;
    Share: Double;
  end;

  { One comparison. }
  TTextMatcher = class
  strict private
    FTexts: TArray<TUserText>;
    FKnown: TArray<TTranslation>;
    FScope: TTextScope;
    FResult: TTextMatches;
    FIsUsed: TArray<Boolean>; { the translations whose key is there today, or that are offered at their old place }
    FNewUnits: TDictionary<string, string>; { a unit that is gone, and its name of today; both in small letters }
    function TodayKey(pKnown: Integer): string;
    procedure TakeMoved(const pTextOf: TDictionary<Integer, Integer>);
    procedure LearnUnits;
    procedure FollowUnits;
    procedure FindAlmostSameKey(const pSigns: TArray<string>);
    procedure ByKey;
    procedure SortOutLost;
    procedure FindMoved;
    procedure OfferMostAlike(const pGone, pNew: TList<Integer>);
    procedure OfferSamePlace;
    procedure OfferSameWords;
  public
    constructor Create(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pScope: TTextScope);
    destructor Destroy; override;
    function Run: TTextMatches;
  end;

function PlaceOfKey(const pKey: string): string;
begin
  var Match:= TRegEx.Match(pKey, '#h[0-9a-f]{12}(~\d+)?$');
  Result:= if Match.Success then pKey.Substring(0, Match.Index - 1) else '';
end;

{ `form:uMain/Button1/Caption` -> `uMain` }
function UnitOfKey(const pKey: string): string;
begin
  var Start:= pKey.IndexOf(':') + 1;
  Result:= pKey.Substring(Start, pKey.IndexOf('/', Start) - Start);
end;

{ `form:uMain/Button1/Caption` -> `form:/Button1/Caption`; '' for a text of the repository, which has no unit. }
function KeyWithoutUnit(const pKey: string): string;
begin
  Result:= if StartsText(REPO_PREFIX, pKey) then '' else LowerCase(pKey.Substring(0, pKey.IndexOf(':') + 1) + pKey.Substring(pKey.IndexOf('/')));
end;

{ One name of the two keys is another one, and nothing else. pSigns: what stands between two names. }
function DifferInOneName(const pOne, pOther: string; const pSigns: TArray<string>): Boolean;
begin
  var Left:= LowerCase(pOne).Split(pSigns);
  var Right:= LowerCase(pOther).Split(pSigns);
  if (Left = nil) or (Length(Left) <> Length(Right)) or (Copy(Left[0], 1, Pos(':', Left[0])) <> Copy(Right[0], 1, Pos(':', Right[0]))) then
    Exit(False);
  var Others:= 0;
  for var I:= 0 to High(Left) do
    if Left[I] <> Right[I] then
      Inc(Others);
  Result:= Others = 1;
end;

procedure AddTo(const pLists: TIndexLists; const pName: string; pIndex: Integer);
var
  List: TList<Integer>;
begin
  if not pLists.TryGetValue(pName, List) then
  begin
    List:= TList<Integer>.Create;
    pLists.Add(pName, List);
  end;
  List.Add(pIndex);
end;

{ The pairs of neighbouring letters of a text, each as often as it is there. }
function PairsOf(const pText: string): TArray<string>;
begin
  var Text:= pText.ToLower;
  var Pairs:= TList<string>.Create;
  try
    for var I:= 0 to Text.Length - 2 do
      Pairs.Add(Text.Substring(I, 2));
    Pairs.Sort;
    Result:= Pairs.ToArray;
  finally
    Pairs.Free;
  end;
end;

{ How much two texts are alike, from 0 to 1: the share of common pairs (Dice). }
function Alike(const pOne, pOther: TArray<string>): Double;
begin
  var I:= 0;
  var J:= 0;
  var Common:= 0;
  while (I < Length(pOne)) and (J < Length(pOther)) do
  begin
    var Order:= CompareStr(pOne[I], pOther[J]);
    if Order = 0 then
      Inc(Common);
    if Order <= 0 then
      Inc(I);
    if Order >= 0 then
      Inc(J);
  end;
  var All:= Length(pOne) + Length(pOther);
  Result:= if All = 0 then 0 else 2 * Common / All;
end;

{ ---------- TTextMatcher ---------- }

constructor TTextMatcher.Create(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pScope: TTextScope);
begin
  inherited Create;
  FTexts:= pTexts;
  FKnown:= pKnown;
  FScope:= pScope;
  FResult:= Default(TTextMatches);
  SetLength(FResult.Texts, Length(pTexts));
  SetLength(FIsUsed, Length(pKnown));
  FNewUnits:= TDictionary<string, string>.Create;
end;

destructor TTextMatcher.Destroy;
begin
  FNewUnits.Free;
  inherited;
end;

procedure TTextMatcher.ByKey;
begin
  var Keys:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to High(FKnown) do
      Keys.AddOrSetValue(LowerCase(FKnown[I].Key), I);
    for var I:= 0 to High(FTexts) do
    begin
      var At: Integer;
      if not Keys.TryGetValue(LowerCase(FTexts[I].Key), At) then
      begin
        FResult.Texts[I].State:= tsNew;
        FResult.Texts[I].Known:= NONE;
        Continue;
      end;
      FIsUsed[At]:= True;
      FResult.Texts[I].Known:= At;
      var IsSame:= TextHash(FTexts[I].Text) = TextHash(FKnown[At].Source);
      FResult.Texts[I].State:= if IsSame and not FKnown[At].IsUnsure then tsValid else tsOutdated;
    end;
  finally
    Keys.Free;
  end;
end;

procedure TTextMatcher.SortOutLost;
begin
  for var I:= 0 to High(FKnown) do
    if not FIsUsed[I] then
      if not FScope.HasRepo and StartsText(REPO_PREFIX, FKnown[I].Key) or MatchText(UnitOfKey(FKnown[I].Key), FScope.UnreadUnits) then
        FResult.NotSeen:= FResult.NotSeen + [I]
      else
        FResult.Gone:= FResult.Gone + [I];
end;

{ The key a lost text would have today when only its unit was renamed. }
function TTextMatcher.TodayKey(pKnown: Integer): string;
begin
  Result:= LowerCase(FKnown[pKnown].Key);
  var Name: string;
  if not StartsText(REPO_PREFIX, Result) and FNewUnits.TryGetValue(UnitOfKey(Result), Name) then
    Result:= Result.Substring(0, Result.IndexOf(':') + 1) + Name + Result.Substring(Result.IndexOf('/'));
end;

{ pTextOf: the text of today each of these translations goes to. }
procedure TTextMatcher.TakeMoved(const pTextOf: TDictionary<Integer, Integer>);
begin
  var StillGone: TArray<Integer>:= nil;
  for var Gone in FResult.Gone do
  begin
    var Text: Integer;
    if pTextOf.TryGetValue(Gone, Text) then
    begin
      FResult.Texts[Text].State:= tsMoved;
      FResult.Texts[Text].Known:= Gone;
    end
    else
      StillGone:= StillGone + [Gone];
  end;
  FResult.Gone:= StillGone;
end;

{ A unit without a text of today was renamed when a unit nobody knew has its texts: at least two with the same words at the same place, and more of
  them than any other new unit. }
procedure TTextMatcher.LearnUnits;
const
  LEAST_VOTES = 2;
  SIGN = '>';
var
  Count: Integer;
begin
  var Today:= TDictionary<string, Boolean>.Create;
  var Before:= TDictionary<string, Boolean>.Create;
  var NewAt:= TIndexLists.Create([doOwnsValues]);
  var Votes:= TDictionary<string, Integer>.Create;
  var Best:= TDictionary<string, Integer>.Create;
  try
    for var Text in FTexts do
      Today.AddOrSetValue(LowerCase(UnitOfKey(Text.Key)), True);
    for var Known in FKnown do
      Before.AddOrSetValue(LowerCase(UnitOfKey(Known.Key)), True);
    for var I:= 0 to High(FTexts) do
      if (KeyWithoutUnit(FTexts[I].Key) <> '') and not Before.ContainsKey(LowerCase(UnitOfKey(FTexts[I].Key))) then
        AddTo(NewAt, KeyWithoutUnit(FTexts[I].Key) + TextHash(FTexts[I].Text), I);
    for var Gone in FResult.Gone do
    begin
      var Old:= LowerCase(UnitOfKey(FKnown[Gone].Key));
      var News: TList<Integer>;
      if (KeyWithoutUnit(FKnown[Gone].Key) = '') or Today.ContainsKey(Old) or
        not NewAt.TryGetValue(KeyWithoutUnit(FKnown[Gone].Key) + TextHash(FKnown[Gone].Source), News) then
        Continue;
      for var I in News do
      begin
        var Vote:= Old + SIGN + LowerCase(UnitOfKey(FTexts[I].Key));
        Votes.TryGetValue(Vote, Count);
        Votes.AddOrSetValue(Vote, Count + 1);
      end;
    end;
    for var Vote in Votes do
    begin
      var Names:= Vote.Key.Split([SIGN]);
      if not Best.TryGetValue(Names[0], Count) then
        Count:= LEAST_VOTES - 1;
      if Vote.Value > Count then
        FNewUnits.AddOrSetValue(Names[0], Names[1])
      else if Vote.Value = Count then
        FNewUnits.Remove(Names[0]); { two units have as many }
      Best.AddOrSetValue(Names[0], Max(Count, Vote.Value));
    end;
  finally
    Best.Free;
    Votes.Free;
    NewAt.Free;
    Before.Free;
    Today.Free;
  end;
end;

{ In a renamed unit each text has its old key but for the unit. One with other words is offered its old translation. }
procedure TTextMatcher.FollowUnits;
begin
  if FNewUnits.Count = 0 then
    Exit;
  var Keys:= TDictionary<string, Integer>.Create;
  var Taken:= TDictionary<Integer, Integer>.Create;
  try
    for var I:= 0 to High(FTexts) do
      if FResult.Texts[I].State = tsNew then
        Keys.AddOrSetValue(LowerCase(FTexts[I].Key), I);
    for var Gone in FResult.Gone do
    begin
      var Text: Integer;
      if not Keys.TryGetValue(TodayKey(Gone), Text) then
        Continue;
      Keys.Remove(TodayKey(Gone)); { two units can have become one }
      if TextHash(FTexts[Text].Text) = TextHash(FKnown[Gone].Source) then
        Taken.Add(Gone, Text)
      else
      begin
        FResult.Texts[Text].State:= tsOffered;
        FResult.Texts[Text].Known:= Gone;
        FIsUsed[Gone]:= True;
      end;
    end;
    TakeMoved(Taken);
  finally
    Taken.Free;
    Keys.Free;
  end;
end;

{ `Cancel` stands on many forms. The one whose key differs in one name only is the renamed one, when there is no second. }
procedure TTextMatcher.FindAlmostSameKey(const pSigns: TArray<string>);
var
  News: TList<Integer>;
begin
  var NewBy:= TIndexLists.Create([doOwnsValues]);
  var TextOf:= TDictionary<Integer, Integer>.Create;
  var Claims:= TDictionary<Integer, Integer>.Create; { how many lost texts want this new one }
  try
    for var I:= 0 to High(FTexts) do
      if FResult.Texts[I].State = tsNew then
        AddTo(NewBy, TextHash(FTexts[I].Text), I);
    for var Gone in FResult.Gone do
    begin
      if FIsUsed[Gone] or not NewBy.TryGetValue(TextHash(FKnown[Gone].Source), News) then
        Continue;
      var Found:= NONE;
      var Count:= 0;
      for var I in News do
        if DifferInOneName(TodayKey(Gone), FTexts[I].Key, pSigns) then
        begin
          Found:= I;
          Inc(Count);
          var Before: Integer;
          Claims.TryGetValue(I, Before);
          Claims.AddOrSetValue(I, Before + 1);
        end;
      if Count = 1 then
        TextOf.Add(Gone, Found);
    end;
    for var Pair in TextOf.ToArray do
      if Claims[Pair.Value] > 1 then
        TextOf.Remove(Pair.Key);
    TakeMoved(TextOf);
  finally
    Claims.Free;
    TextOf.Free;
    NewBy.Free;
  end;
end;

{ Exactly one text is gone and exactly one is new with the same words: a component, unit or field was renamed. }
procedure TTextMatcher.FindMoved;
var
  Olds, News: TList<Integer>;
begin
  var GoneBy:= TIndexLists.Create([doOwnsValues]);
  var NewBy:= TIndexLists.Create([doOwnsValues]);
  var TextOf:= TDictionary<Integer, Integer>.Create;
  try
    for var I in FResult.Gone do
      AddTo(GoneBy, TextHash(FKnown[I].Source), I);
    for var I:= 0 to High(FTexts) do
      if FResult.Texts[I].State = tsNew then
        AddTo(NewBy, TextHash(FTexts[I].Text), I);
    for var I in FResult.Gone do
    begin
      var Hash:= TextHash(FKnown[I].Source);
      if not FIsUsed[I] and GoneBy.TryGetValue(Hash, Olds) and (Olds.Count = 1) and NewBy.TryGetValue(Hash, News) and (News.Count = 1) then
        TextOf.Add(I, News[0]);
    end;
    TakeMoved(TextOf);
  finally
    TextOf.Free;
    NewBy.Free;
    GoneBy.Free;
  end;
end;

{ The two most alike belong together, then the next two. When only one is gone and only one is new, they do whatever they say. }
procedure TTextMatcher.OfferMostAlike(const pGone, pNew: TList<Integer>);
const
  LEAST_ALIKE = 0.5;
begin
  var Pairs:= TList<TAlikePair>.Create;
  try
    var NewPairs: TArray<TArray<string>>:= nil;
    for var I in pNew do
      NewPairs:= NewPairs + [PairsOf(FTexts[I].Text)];
    var IsOnly:= (pGone.Count = 1) and (pNew.Count = 1);
    for var Gone in pGone do
    begin
      var OldPairs:= PairsOf(FKnown[Gone].Source);
      for var I:= 0 to pNew.Count - 1 do
      begin
        var Pair: TAlikePair;
        Pair.Gone:= Gone;
        Pair.New:= pNew[I];
        Pair.Share:= Alike(OldPairs, NewPairs[I]);
        if IsOnly or (Pair.Share > LEAST_ALIKE) then
          Pairs.Add(Pair);
      end;
    end;
    Pairs.Sort(TComparer<TAlikePair>.Construct(
      function(const pOne, pOther: TAlikePair): Integer
      begin
        Result:= CompareValue(pOther.Share, pOne.Share);
        if Result = 0 then
          Result:= if pOne.Gone <> pOther.Gone then pOne.Gone - pOther.Gone else pOne.New - pOther.New;
      end));
    for var Pair in Pairs do
      if not FIsUsed[Pair.Gone] and (FResult.Texts[Pair.New].State = tsNew) then
      begin
        FResult.Texts[Pair.New].State:= tsOffered;
        FResult.Texts[Pair.New].Known:= Pair.Gone;
        FIsUsed[Pair.Gone]:= True;
      end;
  finally
    Pairs.Free;
  end;
end;

{ A text without a name was changed: its old one is gone, and the new one stands at the same place. }
procedure TTextMatcher.OfferSamePlace;
var
  News: TList<Integer>;
begin
  var GoneAt:= TIndexLists.Create([doOwnsValues]);
  var NewAt:= TIndexLists.Create([doOwnsValues]);
  try
    for var I in FResult.Gone do
      if PlaceOfKey(FKnown[I].Key) <> '' then
        AddTo(GoneAt, PlaceOfKey(TodayKey(I)), I);
    for var I:= 0 to High(FTexts) do
      if FResult.Texts[I].State = tsNew then
        AddTo(NewAt, LowerCase(PlaceOfKey(FTexts[I].Key)), I);
    for var Place in GoneAt do
    begin
      if not NewAt.TryGetValue(Place.Key, News) then
        Continue;
      OfferMostAlike(Place.Value, News);
    end;
  finally
    NewAt.Free;
    GoneAt.Free;
  end;
end;

{ `Save` on another form was translated already. }
procedure TTextMatcher.OfferSameWords;
begin
  var Sources:= TDictionary<string, Integer>.Create;
  try
    for var I:= 0 to High(FKnown) do
      if FKnown[I].Text <> '' then
        Sources.TryAdd(TextHash(FKnown[I].Source), I);
    for var I:= 0 to High(FTexts) do
    begin
      var At: Integer;
      if (FResult.Texts[I].State = tsNew) and Sources.TryGetValue(TextHash(FTexts[I].Text), At) then
      begin
        FResult.Texts[I].State:= tsOffered;
        FResult.Texts[I].Known:= At;
      end;
    end;
  finally
    Sources.Free;
  end;
end;

function TTextMatcher.Run: TTextMatches;
begin
  ByKey;
  SortOutLost;
  LearnUnits;
  FollowUnits;
  FindMoved;
  FindAlmostSameKey(['/', '.']); { TOld.Go and TNew.Go rather than TNew.Run }
  FindAlmostSameKey(['/']);
  OfferSamePlace;
  OfferSameWords;
  Result:= FResult;
end;

function MatchTexts(const pTexts: TArray<TUserText>; const pKnown: TArray<TTranslation>; const pScope: TTextScope): TTextMatches;
begin
  var Matcher:= TTextMatcher.Create(pTexts, pKnown, pScope);
  try
    Result:= Matcher.Run;
  finally
    Matcher.Free;
  end;
end;

end.

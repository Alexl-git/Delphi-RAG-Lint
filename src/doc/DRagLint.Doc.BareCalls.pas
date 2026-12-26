unit DRagLint.Doc.BareCalls;

/// <summary>2.8 CTORCALL28: the check for a stale doc block and the library calls without parentheses in 'Calls:'.
/// `T:= Now;` is on that line since 2.8, and only for an index built with the platform library. Neither a block written by
/// an older engine nor a block read through an index without the library is out of date for that.</summary>

interface

uses
  DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Doc.Facts
  ;

/// <summary>Makes the callees of fresh facts agree with a stored block where only library calls without parentheses
/// differ.</summary>
/// <param name="AStore">The project index.</param>
/// <param name="ASym">The routine.</param>
/// <param name="AStored">The body of the stored block.</param>
/// <param name="AFacts">The fresh facts; CallNames, Calls and CallsTotal can change.</param>
/// <remarks>A call the stored block does not name is left out, and a name it has is put in when the routine still reads
/// that name and the index does not know of what. Every other difference stays, so it is drift as before. A stored list
/// that was cut ('+3 more') names not all: then the totals decide.</remarks>
procedure AlignBareLibraryCalls(const AStore: ISymbolStore; const ASym: TSymbol; const AStored: string; var AFacts: TDocFacts);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.RegularExpressions
  ;

const
  { the names; how many more there are }
  CALLS_PATTERN = '<para>Calls: ([^<(]*)(?:\(\+(\d+) more\))?</para>';
  KIND_READ = 'read';
  G_NAMES = 1;
  G_MORE = 2;

{ Does the routine read a name the index bound to nothing, neither to the project nor to a library? }
function ReadsUnboundName(const AStore: ISymbolStore; const ASym: TSymbol; const AName: string): Boolean;
begin
  Result:= False;
  var LFile: Int64:= if ASym.ImplFileId > 0 then ASym.ImplFileId else ASym.FileId;
  for var LRef: TReference in AStore.FindRefsNamingInFiles([LFile], [AName.ToLower]) do
    if (LRef.EnclosingSymbolId = ASym.Id) and SameText(LRef.Kind, KIND_READ) and SameText(LRef.NameText, AName) and
      (LRef.SymbolId <= 0) and (LRef.ExternalTarget = '') then Exit(True);
end;

procedure AlignBareLibraryCalls(const AStore: ISymbolStore; const ASym: TSymbol; const AStored: string; var AFacts: TDocFacts);  // dl:ok data-clump@4b6c -- REVIEWED 2026-12-25 store, symbol and facts are the three parties of every doc step; the unit adds one step
begin
  var LLine: TMatch:= TRegEx.Match(AStored, CALLS_PATTERN);
  var LStored: TArray<string>:= nil;
  if LLine.Success then
    for var LPart: string in LLine.Groups[G_NAMES].Value.Split([',']) do
      LStored:= LStored + [Trim(LPart)];
  var LCut: Boolean:= LLine.Success and (LLine.Groups.Count > G_MORE);
  if LCut and (Length(LStored) + StrToInt(LLine.Groups[G_MORE].Value) = AFacts.CallsTotal) then Exit;
  var LNames: TStringList:= TStringList.Create(dupIgnore, True, False);
  try
    for var LName: string in AFacts.CallNames do
      if not MatchText(LName, AFacts.BareLibraryCalls) or (not LCut and MatchText(LName, LStored)) then
        LNames.Add(LName);
    for var LName: string in LStored do
      if (LName <> '') and not LName.Contains('.') and (LNames.IndexOf(LName) < 0) and ReadsUnboundName(AStore, ASym, LName) then
        LNames.Add(LName);
    SetCallNames(AFacts, LNames.ToStringArray);
  finally
    LNames.Free;
  end;
end;

end.
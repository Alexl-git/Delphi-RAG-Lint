unit DRagLint.Query.Fuzzy;

interface

uses
  System.Generics.Collections
  ;

// Classic O(|a|*|b|) Levenshtein distance with two rolling rows.
// Case-insensitive (lowercases both inputs first) - Pascal identifiers are
// case-insensitive at the language level.
/// <summary><!-- drag-lint:auto sum -->Classic O(|a|*|b|) Levenshtein distance with two
/// rolling rows. Case-insensitive (lowercases both inputs first) - Pascal identifiers are
/// case-insensitive at the language level.</summary>
/// <param name="A"><!-- drag-lint:auto type -->const string</param>
/// <param name="B"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: RowPrev[Lb].</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsFuzzy (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, System.SysUtils.LowerCase/1</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LevenshteinDistance(const A, B: string): Integer;

// Acceptable distance threshold for a fuzzy match against APattern.
// Tighter for short patterns to keep precision; looser for long patterns.
/// <summary><!-- drag-lint:auto sum -->Acceptable distance threshold for a fuzzy match
/// against APattern. Tighter for short patterns to keep precision; looser for long
/// patterns.</summary>
/// <param name="APattern"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->Integer -- Observed: 1; 2; 3.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsFuzzy (DRagLint.Storage.SQLite.pas)</para>
/// <para>Pure</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FuzzyMaxDistanceFor(const APattern: string): Integer;

// Extracts the case-insensitive 3-gram set of a string. Patterns shorter
// than 3 chars return an empty array (caller should fall back to full scan).
/// <summary><!-- drag-lint:auto sum -->Extracts the case-insensitive 3-gram set of a
/// string. Patterns shorter than 3 chars return an empty array (caller should fall back
/// to full scan).</summary>
/// <param name="S"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: List.ToArray.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Storage.SQLite.TSQLiteSymbolStore.EnsureTrigramTablePopulated (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindByNameLike (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FindSymbolsFuzzy (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.FinishDeferredTrigrams (DRagLint.Storage.SQLite.pas), DRagLint.Storage.SQLite.TSQLiteSymbolStore.UpsertSymbol (DRagLint.Storage.SQLite.pas)</para>
/// <para>Calls: Copy, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.LowerCase/1</para>
/// <para>Pure</para>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function Trigrams(const S: string): TArray<string>;

implementation

uses
  System.SysUtils;

function LevenshteinDistance(const A, B: string): Integer;
var
  La              : Integer         ;
  Lb              : Integer         ;
  i               : Integer         ;
  j               : Integer         ;
  Cost            : Integer         ;
  Above           : Integer         ;
  Left            : Integer         ;
  Diag            : Integer         ;
  Tmp             : Integer         ;
  RowPrev, RowCurr: array of Integer;
  LowA            : string          ;
  LowB            : string          ;
begin
  LowA:= LowerCase(A   );
  LowB:= LowerCase(B   );
  La  := Length   (LowA);
  Lb  := Length   (LowB);
  if La = 0 then Exit(Lb);
  if Lb = 0 then Exit(La);

  SetLength(RowPrev, Lb + 1);
  SetLength(RowCurr, Lb + 1);
  for j:= 0 to Lb do RowPrev[j]:= j;

  for i:= 1 to La do
  begin
    RowCurr[0]:= i;
    for j:= 1 to Lb do
    begin
      Cost:= if LowA[i] = LowB[j] then 0 else 1;
      Above:= RowPrev[j] + 1;
      Left:= RowCurr[j - 1] + 1;
      Diag:= RowPrev[j - 1] + Cost;
      Tmp:= Above;
      if Left < Tmp then Tmp:= Left;
      if Diag < Tmp then Tmp:= Diag;
      RowCurr[j]:= Tmp;
    end;
    RowPrev:= Copy(RowCurr);
  end; // for
  Result:= RowPrev[Lb];
end; // function

function FuzzyMaxDistanceFor(const APattern: string): Integer;
var
  L: Integer;
begin
  L:= Length(APattern);
  if L <= 4 then Result:= 1  // dl:ok magic-literal@4db9 -- measured literal is a local bound/weight used once, documented by its line -- SLZ-S10 2026-11-22
  else if L <= 8 then Result:= 2  // dl:ok magic-literal@976f -- measured literal is a local bound/weight used once, documented by its line -- SLZ-S10 2026-11-22
  else Result:= 3;  // dl:ok magic-literal@6307 -- measured literal is a local bound/weight used once, documented by its line -- SLZ-S10 2026-11-22
end;

function Trigrams(const S: string): TArray<string>;
var
  Low : string                      ;
  i   : Integer                     ;
  N   : Integer                     ;
  Seen: TDictionary<string, Boolean>;
  G   : string                      ;
  List: TList<string>               ;
begin
  Low:= LowerCase(S  );
  N  := Length   (Low);
  if N < 3 then Exit(nil);  // dl:ok magic-literal@550f -- measured literal is a local bound/weight used once, documented by its line -- SLZ-S10 2026-11-22
  Seen:= TDictionary<string, Boolean>.Create;
  List:= TList<string>.Create;
  try
    for i:= 1 to N - 2 do
    begin
      G:= Copy(Low, i, 3);  // dl:ok magic-literal@4139 -- measured literal is a local bound/weight used once, documented by its line -- SLZ-S10 2026-11-22
      if not Seen.ContainsKey(G) then
      begin
        Seen.Add(G, True);
        List.Add(G);
      end;
    end;
    Result:= List.ToArray;
  finally
    List.Free;
    Seen.Free;
  end;
end; // function

end.

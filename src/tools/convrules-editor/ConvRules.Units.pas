unit ConvRules.Units;

{ Pure, headless "no doubles" brain for unit-replacement rules.

  Computes the normalized ADD/REMOVE unit sets from a rule book (dedup +
  ADD-wins conflicts), and the auto-derive from #convert type pairs via a
  resolver callback. No UI, no engine, no I/O -- the console-runner spec target.

  Normalization rule (single source of truth, shared with the future apply path):
    ADD    = every #use + every #useswap New + every #convert trailing unit.
    REMOVE = every #unuse + every #useswap Old.
    A unit in BOTH -> ADD wins: it lands in Conflicts and is dropped from Removes. }

interface

uses
  System.SysUtils
  , System.Classes
  , ConvRules.Model
  ;

type
  /// <summary>Normalized unit sets for a rule book. Adds/Removes are deduped
  /// (case-insensitive); Conflicts lists units that appeared in both (ADD won,
  /// so they are in Adds, NOT Removes).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoCheckUnits (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshUnitList (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SaveBook (ConvRules.MainForm.pas), declaration (ConvRules.Units.pas) (+1 more)</para>
  /// <para>Used in units: ConvRules.MainForm, ConvRules.Units</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnitSets = record
    Adds     : TArray<string>;
    Removes  : TArray<string>;
    Conflicts: TArray<string>;
  end;

  /// <summary>One From/To type pair fed to auto-derive (a #convert header).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules (ConvRules.MainForm.pas), ConvRules.Units.DeriveUnits (ConvRules.Units.pas), declaration (ConvRules.Units.pas)</para>
  /// <para>Used in units: ConvRules.MainForm, ConvRules.Units</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConvPair = record
    FromType: string;
    ToType  : string;
  end;

  /// <summary>Resolve a type name to its declaring unit ('' when unresolved).</summary>
  /// <param name="ATypeName"><!-- drag-lint:auto type -->const string</param>
  /// <returns><!-- drag-lint:auto type -->string</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (ConvRules.Units.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnitResolver = reference to function(const ATypeName: string): string;

  /// <summary>Normalized ADD/REMOVE unit sets for a whole rule book (see the unit
  /// header for the rule). Pure; case-insensitive dedup; ADD wins on conflict.</summary>
  /// <param name="ABook"><!-- drag-lint:auto type -->TRuleBook</param>
  /// <returns><!-- drag-lint:auto type -->TUnitSets</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoCheckUnits (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshUnitList (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SaveBook (ConvRules.MainForm.pas)</para>
  /// <para>Calls: ConvRules.Units.AddUniq, ConvRules.Units.ToArr, Trim</para>
  /// <seealso cref="ConvRules.Units.AddUniq"/>
  /// <seealso cref="ConvRules.Units.ToArr"/>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
function NormalizeUnitSets(ABook: TRuleBook): TUnitSets;

/// <summary>Auto-derive: Adds = each ToType's resolved unit; Removes = each
/// FromType's resolved unit that is not in Adds (ADD wins). An empty resolver result (unresolved type) is
/// skipped. Each list deduped case-insensitively. Conflicts is left empty --
/// the caller runs NormalizeUnitSets once the derived nodes are in the book.</summary>
/// <param name="APairs"><!-- drag-lint:auto type -->const TArray&lt;TConvPair&gt;</param>
/// <param name="AResolve"><!-- drag-lint:auto type -->const TUnitResolver</param>
/// <returns><!-- drag-lint:auto type -->TUnitSets</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules (ConvRules.MainForm.pas)</para>
/// <para>Calls: AResolve, ConvRules.Units.AddUniq, ConvRules.Units.ToArr</para>
/// <seealso cref="ConvRules.Units.AddUniq"/>
/// <seealso cref="ConvRules.Units.ToArr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DeriveUnits(const APairs: TArray<TConvPair>; const AResolve: TUnitResolver): TUnitSets;

/// <summary>The part of ASets the book does not already say: each Add with no
/// #use for it, each Remove with no #unuse for it (case-insensitive). This is
/// what auto-derive inserts, so deriving twice adds nothing the second time.</summary>
/// <param name="ABook">The rule book whose #use / #unuse nodes are consulted;
/// not modified.</param>
/// <param name="ASets">Candidate units, typically DeriveUnits' result.</param>
/// <returns>Adds and Removes filtered to the missing ones, input order kept;
/// Conflicts empty.</returns>
/// <remarks>Only plain #use / #unuse count as "already said" -- a #useswap is
/// a different rule, and the engine reconciles the overlap when it applies
/// them.</remarks>
function MissingUnitNodes(ABook: TRuleBook; const ASets: TUnitSets): TUnitSets;

implementation

{ Add AUnit to AList unless blank or already present (case-insensitive). }
procedure AddUniq(AList: TStringList; const AUnit: string);
begin
  if Trim(AUnit) = '' then
    Exit;
  if AList.IndexOf(AUnit) < 0 then
    AList.Add(AUnit);
end;

function ToArr(AList: TStringList): TArray<string>;
var
  i: Integer;
begin
  SetLength(Result, AList.Count);
  for i:= 0 to AList.Count - 1 do
    Result[i]:= AList[i];
end;

function NormalizeUnitSets(ABook: TRuleBook): TUnitSets;
var
  Adds     : TStringList   ;
  Removes  : TStringList   ;
  Conflicts: TStringList   ;
  N        : TRuleNode     ;
  U        : string        ;
  Parts    : TArray<string>;
  P        : string        ;
begin
  Adds:= TStringList.Create; Removes:= TStringList.Create; Conflicts:= TStringList.Create;
  try
    Adds.CaseSensitive:= False; Removes.CaseSensitive:= False; Conflicts.CaseSensitive:= False;
    for N in ABook.Nodes do
    case N.Kind of
      rnkUse    : AddUniq(Adds, N.UseUnit)     ;
      rnkUnuse  : AddUniq(Removes, N.UnuseUnit);
      rnkUseSwap:
      begin
        AddUniq(Removes, N.SwapOld);
        for U in N.SwapNew do
          AddUniq(Adds, U);
      end;
      rnkConvert:
      begin
        Parts:= N.Units.Split([',']);
        for P in Parts do
          AddUniq(Adds, Trim(P));
      end;
    end; // case
    // ADD wins: any unit present in both -> Conflicts, removed from Removes.
    for U in ToArr(Adds) do
      if Removes.IndexOf(U) >= 0 then
      begin
        AddUniq(Conflicts, U);
        Removes.Delete(Removes.IndexOf(U));
      end;
    Result.Adds     := ToArr(Adds     );
    Result.Removes  := ToArr(Removes  );
    Result.Conflicts:= ToArr(Conflicts);
  finally
    Adds.Free; Removes.Free; Conflicts.Free;
  end; // try
end; // function

function DeriveUnits(const APairs: TArray<TConvPair>; const AResolve: TUnitResolver): TUnitSets;
var
  Adds   : TStringList;
  Removes: TStringList;
  Pair   : TConvPair  ;
begin
  Adds:= TStringList.Create; Removes:= TStringList.Create;
  try
    Adds.CaseSensitive:= False; Removes.CaseSensitive:= False;
    for Pair in APairs do
    begin
      AddUniq(Adds   , AResolve(Pair.ToType  ));
      AddUniq(Removes, AResolve(Pair.FromType));
    end;
    for var Added: string in Adds do
      if Removes.IndexOf(Added) >= 0 then Removes.Delete(Removes.IndexOf(Added));
    Result.Adds   := ToArr(Adds   );
    Result.Removes:= ToArr(Removes);
    Result.Conflicts:= nil;
  finally
    Adds.Free; Removes.Free;
  end; // try
end; // function

function MissingUnitNodes(ABook: TRuleBook; const ASets: TUnitSets): TUnitSets;
var
  Used  : TStringList;
  Unused: TStringList;
  N     : TRuleNode  ;
  U     : string     ;
begin
  Result:= Default(TUnitSets);
  Used:= TStringList.Create;
  Unused:= TStringList.Create;
  try
    Used.CaseSensitive:= False;
    Unused.CaseSensitive:= False;
    for N in ABook.Nodes do
      if N.Kind = rnkUse then
        Used.Add(N.UseUnit)
      else if N.Kind = rnkUnuse then
        Unused.Add(N.UnuseUnit);
    for U in ASets.Adds do
      if Used.IndexOf(U) < 0 then
        Result.Adds:= Result.Adds + [U];
    for U in ASets.Removes do
      if Unused.IndexOf(U) < 0 then
        Result.Removes:= Result.Removes + [U];
  finally
    Used.Free;
    Unused.Free;
  end; // try
end; // function

end.

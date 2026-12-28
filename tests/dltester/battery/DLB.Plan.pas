unit DLB.Plan;

/// <summary>Reads battery\shard-plan.tsv: which category runs as several processes, how long each one takes, and which one runs alone.</summary>
/// <remarks>The file only orders and splits. A category it does not name runs whole, in the middle of the queue; none is left out for a missing row. Pure functions.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>A row of shard-plan.tsv cannot be read.</summary>
  EDLBPlan = class(Exception);

  /// <summary>How the driver starts one category.</summary>
  TDLBShardPlan = record
    /// <summary>Number of processes, 1 = whole.</summary>
    Parts: Integer;
    /// <summary>Tests of one fixture may go to different parts.</summary>
    ByTest: Boolean;
    /// <summary>Nothing else of this run beside it: its tests measure time.</summary>
    Alone: Boolean;
    /// <summary>Measured seconds of the whole category; the long ones start first.</summary>
    Seconds: Integer;
    /// <summary>Expected seconds of one process of it.</summary>
    /// <returns>Seconds divided by Parts.</returns>
    function PartSeconds: Double;
  end;

  /// <summary>The parser.</summary>
  TDLBPlan = class
  public
    /// <summary>The row of a category.</summary>
    /// <param name="pText">The file text.</param>
    /// <param name="pCategory">The category.</param>
    /// <returns>Its row; one part, DLB_PLAN_SECONDS and not alone when the file has none.</returns>
    /// <exception cref="EDLBPlan">The row of this category cannot be read: a plan that is misread would silently run whole.</exception>
    class function ForCategory(const pText, pCategory: string): TDLBShardPlan; static;
    /// <summary>The categories the file names.</summary>
    /// <param name="pText">The file text.</param>
    /// <returns>In file order.</returns>
    class function Names(const pText: string): TArray<string>; static;
  end;

const
  /// <summary>What a category without a row is taken to need.</summary>
  DLB_PLAN_SECONDS = 60;

implementation

uses
  System.RegularExpressions;

const
  COLUMNS = 3;
  BY_TEST = 'test';
  ALONE_WORD = 'alone';

function TDLBShardPlan.PartSeconds: Double;
begin
  Result:= Seconds / Parts;
end;

{ The rows of the file, without comments. }
function Rows(const pText: string): TArray<TArray<string>>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13, '').Split([#10]) do
    if (L.Trim <> '') and not L.StartsWith('#') then Result:= Result + [L.Split([#9])];
end;

class function TDLBPlan.ForCategory(const pText, pCategory: string): TDLBShardPlan;
begin
  Result:= Default(TDLBShardPlan);
  Result.Parts:= 1;
  Result.Seconds:= DLB_PLAN_SECONDS;
  for var R: TArray<string> in Rows(pText) do
  begin
    if not SameText(R[0].Trim, pCategory) then Continue;
    var How: string:= if Length(R) >= COLUMNS then R[1].Trim.ToLower else '';
    var M: TMatch:= TRegEx.Match(How, '^([1-9]\d?)( ' + BY_TEST + ')?$');
    if not (M.Success or (How = ALONE_WORD)) or not TryStrToInt(R[2].Trim, Result.Seconds) or (Result.Seconds < 1) then
      raise EDLBPlan.CreateFmt('shard-plan.tsv: cannot read the row of %s: want category TAB parts (a number, "3 test" or "alone") TAB seconds', [pCategory]);
    Result.Alone:= How = ALONE_WORD;
    if not Result.Alone then Result.Parts:= M.Groups[1].Value.ToInteger;
    Result.ByTest:= How.EndsWith(BY_TEST);
    Exit;
  end;
end;

class function TDLBPlan.Names(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var R: TArray<string> in Rows(pText) do Result:= Result + [R[0].Trim];
end;

end.

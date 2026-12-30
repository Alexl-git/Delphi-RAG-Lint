unit DRagLint.FieldRepo.CalcLoop;

{ 2.14 FIELDCLASS314: the loops between the calculated fields of one table. Read-dfm warns when a form it reads closes one;
  repo check reports the same loops of a stored repository as calc-cycle. }

interface

type
  /// <summary>A calculated field and its code.</summary>
  TFrCalcBody = record
    /// <summary>Field name.</summary>
    FieldName: string;
    /// <summary>CALC_BODY: code with {{FIELD}} macros; '' = none.</summary>
    Body: string;
  end;

/// <summary>The loops between calculated fields: A reads B, and B reads A, over any number of fields.</summary>
/// <param name="pFields">The calculated fields of one table.</param>
/// <returns>One text per loop, `A -> B -> A`, from its first name in alphabetical order. A field that reads itself is no
/// loop.</returns>
/// <remarks>Code that CalcDependencies cannot read counts as code without inputs. Every loop is found that a depth-first walk
/// closes, so each set of fields that need each other gives at least one text.</remarks>
function CalcLoops(const pFields: TArray<TFrCalcBody>): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  DRagLint.FieldRepo.Kinds;

const
  ARROW = ' -> ';

type
  TLoopFinder = class
  strict private
    FFields: TArray<TFrCalcBody>;
    FInputs: TArray<TArray<string>>;
    FDone: TArray<Boolean>;
    FPath: TList<Integer>;
    FLoops: TArray<string>;
    function IndexOf(const pName: string): Integer;
    function TextOf(pFirst: Integer): string;
    procedure Visit(pIndex: Integer);
  public
    constructor Create(const pFields: TArray<TFrCalcBody>);
    destructor Destroy; override;
    function Execute: TArray<string>;
  end;

function InputsOf(const pField: TFrCalcBody): TArray<string>;
begin
  try
    Result := CalcDependencies(pField.Body, pField.FieldName);
  except
    on EFrKindError do
      Result := nil;
  end;
end;

constructor TLoopFinder.Create(const pFields: TArray<TFrCalcBody>);
var
  VI: Integer;
begin
  inherited Create;
  FFields := pFields;
  FPath := TList<Integer>.Create;
  SetLength(FInputs, Length(pFields));
  SetLength(FDone, Length(pFields));
  for VI := 0 to High(pFields) do
    FInputs[VI] := InputsOf(pFields[VI]);
end;

destructor TLoopFinder.Destroy;
begin
  FPath.Free;
  inherited;
end;

function TLoopFinder.IndexOf(const pName: string): Integer;
begin
  Result := High(FFields);
  while (Result >= 0) and not SameText(FFields[Result].FieldName, pName) do
    Dec(Result);
end;

{ The loop that starts at place pFirst of the path, turned so that its smallest name comes first. }
function TLoopFinder.TextOf(pFirst: Integer): string;
var
  VStart, VI, VCount: Integer;
  VNames: TArray<string>;
begin
  VStart := pFirst;
  for VI := pFirst + 1 to FPath.Count - 1 do
    if CompareText(FFields[FPath[VI]].FieldName, FFields[FPath[VStart]].FieldName) < 0 then
      VStart := VI;
  VCount := FPath.Count - pFirst;
  SetLength(VNames, VCount + 1);
  for VI := 0 to VCount - 1 do
    VNames[VI] := FFields[FPath[pFirst + (VStart - pFirst + VI) mod VCount]].FieldName;
  VNames[VCount] := VNames[0];
  Result := string.Join(ARROW, VNames);
end;

procedure TLoopFinder.Visit(pIndex: Integer);
var
  VInput, VText: string;
  VNext, VPlace: Integer;
begin
  FPath.Add(pIndex);
  for VInput in FInputs[pIndex] do
  begin
    VNext := IndexOf(VInput);
    if (VNext < 0) or (VNext = pIndex) then
      Continue;
    VPlace := FPath.IndexOf(VNext);
    if VPlace >= 0 then
    begin
      VText := TextOf(VPlace);
      if not MatchStr(VText, FLoops) then
        FLoops := FLoops + [VText];
    end
    else if not FDone[VNext] then
      Visit(VNext);
  end;
  FPath.Delete(FPath.Count - 1);
  FDone[pIndex] := True;
end;

function TLoopFinder.Execute: TArray<string>;
var
  VI: Integer;
begin
  for VI := 0 to High(FFields) do
    if not FDone[VI] then
      Visit(VI);
  Result := FLoops;
end;

function CalcLoops(const pFields: TArray<TFrCalcBody>): TArray<string>;
var
  VFinder: TLoopFinder;
begin
  VFinder := TLoopFinder.Create(pFields);
  try
    Result := VFinder.Execute;
  finally
    VFinder.Free;
  end;
end;

end.

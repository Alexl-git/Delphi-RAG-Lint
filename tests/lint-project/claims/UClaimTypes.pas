unit UClaimTypes;

interface

type
  TClaimAnimal = class
  private
    FMeals: Integer;
  public
    procedure Eat;
  end;

  TClaimApe = class(TClaimAnimal)
  private
    FHeight: Integer;
  public
    procedure Climb;
  end;

  TClaimFruit = class
  private
    FPeels: Integer;
  public
    procedure Peel;
  end;

  TClaimProc = procedure(pValue: Integer);

threadvar
  TvText: string; // HIT bad-thread-variable threadvar-managed
  TvList: TArray<Integer>; // HIT bad-thread-variable threadvar-managed
  TvIntf: IInterface; // HIT bad-thread-variable threadvar-managed
  TvPointer: Pointer; // SILENT bad-thread-variable threadvar-managed
  TvProc: TClaimProc; // SILENT bad-thread-variable threadvar-managed
  TvCount: Integer; // OK bad-thread-variable

procedure Casts(pAnimal: TClaimAnimal; pFruit: TClaimFruit; pSmall: Byte; pWhole: Integer; pBig: Int64);
procedure Narrowing(pWhole: Integer; pBig: Int64; pUnsigned: Cardinal; pNative: NativeInt);
procedure Floats(pLeft, pRight: Double; const pSingle: Single; pCount: Integer);
procedure SameTypeCasts(pWhole: Integer; const pText: string; pObject: TClaimAnimal);

implementation

uses
  System.SysUtils;

var
  GSink: Integer = 0;

procedure Keep(pValue: Integer);
begin
  GSink := GSink + pValue;
end;

procedure KeepBig(pValue: Int64);
begin
  GSink := GSink + Integer(pValue and 1);
end;

procedure KeepText(const pText: string);
begin
  GSink := GSink + Length(pText);
end;

{ TClaimAnimal }

procedure TClaimAnimal.Eat;
begin
  Inc(FMeals);
  Keep(FMeals);
end;

{ TClaimApe }

procedure TClaimApe.Climb;
begin
  Inc(FHeight);
  Keep(FHeight);
end;

{ TClaimFruit }

procedure TClaimFruit.Peel;
begin
  Inc(FPeels);
  Keep(FPeels);
end;

procedure Casts(pAnimal: TClaimAnimal; pFruit: TClaimFruit; pSmall: Byte; pWhole: Integer; pBig: Int64);
var
  P: Pointer;
  Letter: Char;
begin
  TClaimApe(pAnimal).Climb; // HIT risky-cast unsafe-typecast-without-is
  TClaimAnimal(pFruit).Eat; // HIT risky-cast unrelated-class-cast
  P := Pointer(pWhole); // SILENT risky-cast win64-pointer-cast
  Keep(Integer(P)); // HIT risky-cast win64-pointer-cast
  Keep(Integer(pAnimal)); // HITX risky-cast win64-pointer-cast
  P := Pointer(pSmall); // SILENT risky-cast win64-pointer-cast
  Keep(Byte(pWhole)); // SILENT risky-cast nativeint-truncation
  Keep(Integer(pBig)); // SILENT risky-cast nativeint-truncation
  Letter := Char(pWhole); // SILENT risky-cast nativeint-truncation
  KeepText(Letter);
  P := Pointer(NativeInt(pBig)); // OK risky-cast
  Keep(Integer(P <> nil));
end;

procedure GuardedCasts(pAnimal: TClaimAnimal);
begin
  if pAnimal is TClaimApe then
    TClaimApe(pAnimal).Climb; // OK risky-cast
  (pAnimal as TClaimApe).Climb; // OK risky-cast
end;

procedure Narrowing(pWhole: Integer; pBig: Int64; pUnsigned: Cardinal; pNative: NativeInt);
var
  Small: Byte;
  Short: SmallInt;
  Whole: Integer;
  Big: Int64;
  Count: Cardinal;
begin
  Small := pWhole; // HITX bigger-into-smaller assignment-narrows
  Short := pWhole; // HITX bigger-into-smaller assignment-narrows
  Whole := pBig; // HITX bigger-into-smaller assignment-narrows
  Keep(Small + Short + Whole);
  Whole := pUnsigned; // SILENT bigger-into-smaller assignment-narrows
  Count := pWhole; // SILENT bigger-into-smaller assignment-narrows
  Keep(Whole + Integer(Count));
  Big := pWhole; // OK bigger-into-smaller
  KeepBig(Big);

  Keep(pBig); // HITX width-32-64 argument-narrows
  Keep(pNative); // HITX width-32-64 argument-narrows
  Whole := pNative; // HITX width-32-64 assignment-narrows
  Whole := Integer(pNative); // HIT width-32-64 nativeint-truncation
  Keep(Whole);
  KeepBig(pWhole); // OK width-32-64
end;

procedure Floats(pLeft, pRight: Double; const pSingle: Single; pCount: Integer);
begin
  if pLeft = pRight then // HIT float-equals float-equality-comparison
    Keep(1);
  if pLeft <> 0.1 then // HIT float-equals float-equality-comparison
    Keep(2);
  if pSingle = pRight then // HIT float-equals float-equality-comparison
    Keep(3);
  if pCount / 3 = pLeft then // HIT float-equals float-equality-comparison
    Keep(4);
  if pLeft > pRight then // OK float-equals
    Keep(5);
  if pCount = 3 then // OK float-equals
    Keep(6);
end;

procedure SameTypeCasts(pWhole: Integer; const pText: string; pObject: TClaimAnimal);
begin
  Keep(Integer(pWhole)); // SILENT cast-to-own-type redundant-cast
  KeepText(string(pText)); // SILENT cast-to-own-type redundant-cast
  TClaimAnimal(pObject).Eat; // HIT cast-to-own-type redundant-cast
  KeepText(IntToStr(Int64(pWhole))); // OK cast-to-own-type
end;

initialization
  KeepText(TvText);
  Keep(Length(TvList) + TvCount);
  if (TvIntf <> nil) or (TvPointer <> nil) or Assigned(TvProc) then
    Keep(1);

end.

unit CovSample;

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  TBox<T> = class
  private
    FItem: T;
  public
    constructor Create(const pItem: T);
    function Get: T;
    function NeverGet: T;
  end;

  TCalc = class
  public
    function Full(pN: Integer): Integer;
    function Part(pN: Integer): string;
    function Never(pN: Integer): Integer;
    function OneLine(pN: Integer): Integer;
    function Guarded(const pText: string): Integer;
    function UseAnon(pN: Integer): Integer;
    function UseNested(pN: Integer): Integer;
    function Work(pCount: Integer): Int64;
  end;

function AddInline(pA, pB: Integer): Integer; inline;

implementation

function AddInline(pA, pB: Integer): Integer;
begin
  Result := pA + pB;
end;

constructor TBox<T>.Create(const pItem: T);
begin
  inherited Create;
  FItem := pItem;
end;

function TBox<T>.Get: T;
begin
  Result := FItem;
end;

function TBox<T>.NeverGet: T;
begin
  Result := Default(T);
end;

function TCalc.Full(pN: Integer): Integer;
begin
  Result := 0;
  for var i := 1 to pN do
    Result := Result + i;
end;

function TCalc.Part(pN: Integer): string;
begin
  if pN > 10 then
  begin
    Result := 'big';
    Result := Result + IntToStr(pN);
  end
  else
    Result := 'small';
end;

function TCalc.Never(pN: Integer): Integer;
begin
  Result := pN * 2;
  if Result > 5 then
    Result := 5;
end;

function TCalc.OneLine(pN: Integer): Integer;
begin
  if pN > 10 then Result := 1 else Result := 2;
end;

function TCalc.Guarded(const pText: string): Integer;
begin
  try
    Result := StrToInt(pText);
    Result := Result + 1;
  except
    on E: EConvertError do
      Result := -1;
  end;
end;

function TCalc.UseAnon(pN: Integer): Integer;
var
  lRun, lSkip: TFunc<Integer, Integer>;
begin
  lRun := function(pX: Integer): Integer
    begin
      Result := pX + 1;
    end;
  lSkip := function(pX: Integer): Integer
    begin
      Result := pX + 2;
    end;
  Result := lRun(pN);
  if pN < 0 then
    Result := lSkip(pN);
end;

function TCalc.UseNested(pN: Integer): Integer;

  function Inner(pX: Integer): Integer;
  begin
    Result := pX * 3;
  end;

begin
  Result := Inner(pN);
end;

function TCalc.Work(pCount: Integer): Int64;
begin
  Result := 0;
  for var i := 1 to pCount do
    Result := Result + (i mod 7);
end;

end.
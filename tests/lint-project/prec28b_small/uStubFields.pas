unit uStubFields;

{ unused-parameter: a routine that only refuses keeps the signature it must have. referenced-never-set: a with block on an
  element of the field writes into the field (PREC28-B). }

interface

uses
  System.SysUtils;

type
  TSlot = record
    Calls: Integer;
  end;

  TCounter = class
  private
    FSlots: array[0..9] of TSlot;
    FFrozen: array[0..9] of TSlot; // HIT
    procedure RaiseReadOnly;
    function GetName: string;
    procedure SetName(const AValue: string);
    procedure SetCount(AValue: Integer);
    procedure Note(AValue: Integer);
  public
    procedure Hit(AIndex: Integer);
    function Total(AIndex: Integer): Integer;
    property Name: string read GetName write SetName;
    property Count: Integer write SetCount;
  end;

implementation

procedure TCounter.RaiseReadOnly;
begin
  raise EInvalidOpException.Create('read only');
end;

function TCounter.GetName: string;
begin
  Result := ClassName;
end;

procedure TCounter.SetName(const AValue: string);
begin
  RaiseReadOnly;
end;

procedure TCounter.SetCount(AValue: Integer);
begin
  raise EInvalidOpException.Create('Count is counted');
end;

procedure TCounter.Note(AValue: Integer);
begin
  Hit(1);
end;

procedure TCounter.Hit(AIndex: Integer);
begin
  with FSlots[AIndex] do
    Calls := Calls + 1;
end;

function TCounter.Total(AIndex: Integer): Integer;
begin
  Result := FSlots[AIndex].Calls;
  with FFrozen[AIndex] do
    Inc(Result, Calls);
end;

end.
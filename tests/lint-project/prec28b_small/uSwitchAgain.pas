unit uSwitchAgain;

{ overwrite-before-read: a property switched off and on again runs its setter twice (PREC28-B). }

interface

uses
  Data.DB;

type
  TState = record
    Filtered: Boolean;
    Limit: Integer;
  end;
  TView = class
  private
    FState: TState;
    FDone: Boolean;
  public
    procedure Refilter(ATable: TDataSet);
    procedure Reset(AOther: TView);
    function Fill(ACount: Integer): Integer;
  end;

implementation

procedure TView.Refilter(ATable: TDataSet);
begin
  ATable.Filtered:= False;
  ATable.Filtered:= True;
end;

procedure TView.Reset(AOther: TView);
begin
  AOther.FDone:= False; // HIT
  AOther.FDone:= True;
  FState.Limit:= 1; // HIT
  FState.Limit:= 2;
end;

function TView.Fill(ACount: Integer): Integer;
var
  Bits: TArray<Byte>;
  Size: Integer;
begin
  SetLength(Bits, ACount);
  Size:= Length(Bits);
  Result:= Size;
  Bits:= nil;
  Size:= 0; // HIT
end;

end.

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

end.

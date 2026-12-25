unit uDriver;

interface

uses
  uRig;

type
  TDriver = class
  private
    FLast: TRig;
  public
    procedure Make;
    procedure MakeInline;
    procedure UseGiven(const pRig: TRig); // HIT
    procedure UseFound(const pRigs: TArray<TRig>); // HIT
  end;

implementation

{ the routine makes the object, fills it and keeps it: it is the creator }
procedure TDriver.Make;
var
  R: TRig;
begin
  R:= TRig.Create;
  R.Load('a');
  R.Turn;
  R.Turn;
  R.Turn;
  R.Turn;
  R.Stop;
  FLast:= R;
end;

procedure TDriver.MakeInline;
begin
  var R: TRig:= TRig.Create;
  R.Load('a');
  R.Turn;
  R.Turn;
  R.Turn;
  R.Turn;
  R.Stop;
  FLast:= R;
end;

procedure TDriver.UseGiven(const pRig: TRig);
begin
  pRig.Load('a');
  pRig.Turn;
  pRig.Turn;
  pRig.Stop;
end;

{ another object of the class is made here too, but R is not it }
procedure TDriver.UseFound(const pRigs: TArray<TRig>);
var
  R: TRig;
begin
  FLast:= TRig.Create;
  R:= pRigs[0];
  R.Load('a');
  R.Turn;
  R.Turn;
  R.Turn;
  R.Turn;
  R.Stop;
end;

end.

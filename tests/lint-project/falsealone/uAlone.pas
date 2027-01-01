unit uAlone;

{ 2.18, unsafe-typecast-without-is in a file that no index holds: what a type is, its declaration says, not its name. }

interface

uses
  uFarAway, Vcl.StdCtrls;

type
  TNear = class
    Id: Integer;
  end;

  TNearMore = class(TNear)
    More: Integer;
  end;

  TFromFar = class(TFarBase)
    Id: Integer;
  end;

procedure Known(ANear: TNear; AObject: TObject; AEdit: TEdit);
procedure Unknown(AFar: TFarThing; AFromFar: TFromFar; AHandle: TFarHandle);

implementation

var
  GCount: Integer;
  GFar  : TFarBase;

procedure Known(ANear: TNear; AObject: TObject; AEdit: TEdit);
begin
  GCount:= TNearMore(ANear).More; // HIT unsafe-typecast-without-is
  GCount:= TNear(AObject).Id; // HIT unsafe-typecast-without-is
  GCount:= TFarThing(AObject).Count; // HIT unsafe-typecast-without-is
  TButton(AEdit).Tag:= 1; // HIT unsafe-typecast-without-is
end;

{ whether the one is above the other only uFarAway can say, and TFarHandle may be a number }
procedure Unknown(AFar: TFarThing; AFromFar: TFromFar; AHandle: TFarHandle);
begin
  GCount:= TFarBase(AFar).Count;
  GFar:= TFarRoot(AFromFar);
  GCount:= TNear(AHandle).Id;
end;

end.
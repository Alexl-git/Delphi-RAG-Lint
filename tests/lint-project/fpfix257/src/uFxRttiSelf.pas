unit uFxRttiSelf;

{ rtti-unavailable: the class streams itself through its own Writer / Reader pair (an ORM3 data component), so TWriter never
  sees the published record property. }

interface

uses
  System.Classes;

type
  TFxStamp = record
    Year: Integer;
  end;

  TFxSelfStreamed = class(TComponent)
  private
    FStamp: TFxStamp;
  public
    function Writer(AStream: TStream): Boolean;
    function Reader(AStream: TStream): Boolean;
  published
    property Stamp: TFxStamp read FStamp write FStamp;
  end;

implementation

function TFxSelfStreamed.Writer(AStream: TStream): Boolean;
begin
  Result:= True;
end;

function TFxSelfStreamed.Reader(AStream: TStream): Boolean;
begin
  Result:= True;
end;

end.

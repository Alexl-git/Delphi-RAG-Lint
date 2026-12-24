unit uRdNone;

{ rtti-unavailable: the class has its own Writer / Reader pair AND no .dfm instantiates it (FPFIX25-7 control: silent). }

interface

uses
  System.Classes;

type
  TFxNoneStamp = record
    Year: Integer;
  end;

  TFxNoneBase = class(TComponent)
  private
    FStamp: TFxNoneStamp;
  public
    function Writer(AStream: TStream): Boolean;
    function Reader(AStream: TStream): Boolean;
  published
    property Stamp: TFxNoneStamp read FStamp write FStamp;
  end;

implementation

function TFxNoneBase.Writer(AStream: TStream): Boolean;
begin
  Result:= True;
end;

function TFxNoneBase.Reader(AStream: TStream): Boolean;
begin
  Result:= True;
end;

end.
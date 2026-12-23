unit uRdDirect;

{ rtti-unavailable: the class has its own Writer / Reader pair AND a .dfm instantiates it directly. }

interface

uses
  System.Classes;

type
  TFxDirectStamp = record
    Year: Integer;
  end;

  TFxDirectBase = class(TComponent)
  private
    FStamp: TFxDirectStamp;
  public
    function Writer(AStream: TStream): Boolean;
    function Reader(AStream: TStream): Boolean;
  published
    property Stamp: TFxDirectStamp read FStamp write FStamp;
  end;

implementation

function TFxDirectBase.Writer(AStream: TStream): Boolean;
begin
  Result:= True;
end;

function TFxDirectBase.Reader(AStream: TStream): Boolean;
begin
  Result:= True;
end;

end.
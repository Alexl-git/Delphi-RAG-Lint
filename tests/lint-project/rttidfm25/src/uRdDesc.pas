unit uRdDesc;

{ rtti-unavailable: the class has its own Writer / Reader pair AND a .dfm instantiates a descendant. }

interface

uses
  System.Classes;

type
  TFxDescStamp = record
    Year: Integer;
  end;

  TFxDescBase = class(TComponent)
  private
    FStamp: TFxDescStamp;
  public
    function Writer(AStream: TStream): Boolean;
    function Reader(AStream: TStream): Boolean;
  published
    property Stamp: TFxDescStamp read FStamp write FStamp;
  end;

  TFxDescLeaf = class(TFxDescBase)
  end;

implementation

function TFxDescBase.Writer(AStream: TStream): Boolean;
begin
  Result:= True;
end;

function TFxDescBase.Reader(AStream: TStream): Boolean;
begin
  Result:= True;
end;

end.
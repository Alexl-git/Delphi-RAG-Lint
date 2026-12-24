unit uFxRttiPlain;

{ rtti-unavailable: a published record property on a class that only declares Writer, no Reader, still loses its value to TWriter
  (positive control). }

interface

uses
  System.Classes;

type
  TFxStamp2 = record
    Year: Integer;
  end;

  TFxHalfStreamed = class(TComponent)
  private
    FStamp: TFxStamp2;
  public
    function Writer(AStream: TStream): Boolean;
  published
    property Stamp: TFxStamp2 read FStamp write FStamp;
  end;

implementation

function TFxHalfStreamed.Writer(AStream: TStream): Boolean;
begin
  Result:= True;
end;

end.

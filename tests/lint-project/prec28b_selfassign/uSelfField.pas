unit uSelfField;

{ self-assignment: a field without the prefix F (PREC28-B). }

interface

type
  TPart = class
    Title, Note: string;
    Weight: Integer;
  private
    FCode: Integer;
    procedure SetCode(ACode: Integer);
  public
    procedure Normalize;
    procedure CopyFrom(ASource: TPart);
    property Code: Integer read FCode write SetCode;
  end;
  TOther = class
    procedure Normalize;
  end;

implementation

procedure TPart.SetCode(ACode: Integer);
begin
  FCode:= ACode;
end;

procedure TPart.Normalize;
begin
  Title:= Title; // HIT
  Note:= Note; // HIT
  Code:= Code;
end;

procedure TPart.CopyFrom(ASource: TPart);
begin
  with ASource do
    Weight:= Weight;
end;

procedure TOther.Normalize;
begin
  Weight:= Weight;
end;

end.

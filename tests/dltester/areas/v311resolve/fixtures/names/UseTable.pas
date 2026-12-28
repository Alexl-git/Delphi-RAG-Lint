unit UseTable;

interface

type
  TConv = function(const A: Integer; var B: Integer): Boolean;
  TPair = record
    Name: string;
    Run: TConv;
  end;

implementation

function ConvFail(const A: Integer; var B: Integer): Boolean;
begin
  Result:= False;
end;

function Conv2(const A: Integer; var B: Integer): Boolean; forward;

const
  One: TConv = ConvFail;
  Table: array[0..1] of TConv = (ConvFail, Conv2);
  Two: array[0..1, 0..1] of TConv = ((ConvFail, Conv2), (nil, ConvFail));
  Recs: array[0..0] of TPair = ((Name: 'a'; Run: ConvFail));
  AtP: Pointer = @ConvFail;

function Conv2(const A: Integer; var B: Integer): Boolean;
begin
  Result:= True;
end;

end.

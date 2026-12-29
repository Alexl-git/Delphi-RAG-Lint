unit uSale;

interface

type
  TSale = class
  private
    FAmount: Double; // HIT money-as-float
    FAccount: string;
  public
    property Account: string read FAccount write FAccount;
    property Amount: Double read FAmount write FAmount; // HIT money-as-float
  end;

implementation

end.

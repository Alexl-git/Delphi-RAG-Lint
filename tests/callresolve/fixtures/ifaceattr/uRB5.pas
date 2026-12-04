unit uRB5;
interface
type
  ICopy = interface
    ['{11111111-2222-3333-4444-555555555555}']
    function TransferFile(const S: string): Boolean;
  end;
  ISub = interface(ICopy)
    ['{11111111-2222-3333-4444-555555555556}']
    procedure Extra;
  end;
  TAlpha = class(TInterfacedObject, ICopy)
  public
    function TransferFile(const S: string): Boolean;
  end;
  TBeta = class(TInterfacedObject, ICopy)
  public
    function TransferFile(const S: string): Boolean;
  end;
  THost = class
  private
    FCopy: ICopy;
    FSub: ISub;
  public
    procedure Run(const AM: ICopy);
    function Get: ICopy;
  end;
implementation
function TAlpha.TransferFile(const S: string): Boolean; begin Result:= True; end;
function TBeta.TransferFile(const S: string): Boolean; begin Result:= False; end;
function THost.Get: ICopy; begin Result:= FCopy; end;
procedure THost.Run(const AM: ICopy);
var
  M: ICopy;
  A: TAlpha;
begin
  M:= AM;
  M.TransferFile('local');
  AM.TransferFile('param');
  FCopy.TransferFile('field');
  FSub.TransferFile('derived-intf');
  Get.TransferFile('result');
  A.TransferFile('class');
  with M do
    TransferFile('with');
end;
end.

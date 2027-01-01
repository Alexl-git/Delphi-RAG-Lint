unit uInjected;

{ 2.18, read-never-assigned: a container that reads the attribute sets the field; an attribute of the compiler sets nothing. }

interface

type
  InjectAttribute = class(TCustomAttribute)
  private
    FName: string;
  public
    constructor Create(const pName: string = '');
    property Name: string read FName;
  end;

  TOrder = class
  private
    [Inject]
    FStore: IInterface;
    [Inject('mail')]
    FMail: IInterface;
    [Weak] // HIT read-never-assigned
    FOwner: IInterface;
    FPrinter: IInterface; // HIT read-never-assigned
  public
    function IsReady: Boolean;
  end;

implementation

constructor InjectAttribute.Create(const pName: string);
begin
  inherited Create;
  FName:= pName;
end;

function TOrder.IsReady: Boolean;
begin
  Result:= (FStore <> nil) and (FMail <> nil) and (FOwner <> nil) and (FPrinter <> nil);
end;

end.
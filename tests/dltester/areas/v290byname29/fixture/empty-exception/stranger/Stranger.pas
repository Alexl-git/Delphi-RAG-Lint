unit Stranger;

interface

uses
  System.SysUtils;

type
  EOrder = class(Exception)
    constructor Create(const pText: string);
  end;

implementation

constructor EOrder.Create(const pText: string);
begin
  inherited Create('Order: ' + pText);
end;

end.

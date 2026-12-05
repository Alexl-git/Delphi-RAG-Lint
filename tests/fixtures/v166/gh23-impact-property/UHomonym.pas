unit UHomonym;
interface
type
  TOther = class
  private
    FQ: string;
  public
    Pwd: string;
    property UserPassword: string read FQ write FQ;
  end;
implementation
end.
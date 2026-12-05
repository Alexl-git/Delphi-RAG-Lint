unit UTarget;
interface
type
  TTarget = class
  private
    FP: string;
  public
    Pwd: string;
    property UserPassword: string read FP write FP;
  end;
implementation
end.
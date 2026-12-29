unit uCol;
interface
uses uBox;
type
  TCol = class
  private
    fLen: TBox<Integer>;
    fPlain: TPlain;
  public
    property Len: TBox<Integer> read fLen write fLen;
    property Plain: TPlain read fPlain;
  end;
implementation
end.

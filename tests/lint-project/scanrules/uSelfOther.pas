unit uSelfOther;

interface

type
  TPicker = class
  private
    FText: string;
  protected
    FSize: Integer;
  public
    property Text: string read FText write FText;
    property Size: Integer read FSize write FSize;
  end;

implementation

end.

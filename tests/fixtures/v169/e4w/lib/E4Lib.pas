unit E4Lib;

interface

type
  TLibBase = class
  private
    FTag: Integer;
  protected
    FLibField: Integer;
    procedure LibProc;
  public
    property Tag: Integer read FTag write FTag;
  end;

implementation

procedure TLibBase.LibProc;
begin
end;

end.
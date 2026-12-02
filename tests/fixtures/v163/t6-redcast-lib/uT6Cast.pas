unit uT6Cast;

interface

uses
  LibT6;

type
  THost = class(TLibComp)
  private
    FMemo: TLibMemo;
  public
    procedure Go(S: TLibStrings);
  end;

implementation

procedure THost.Go(S: TLibStrings);
begin
  TLibStrings(S).Clear;
  TLibStrings(FMemo.Lines).Clear;
  TLibComp(Owner).Tag := 1;
  TLibStringList(FMemo.Lines).Clear;
  TLibMemo(FMemo.Owner).Tag := 2;
  TLibStrings(FMemo).Clear;
end;

end.
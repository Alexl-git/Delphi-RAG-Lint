unit PvMore;

interface

type
  TPmNotify = procedure(Sender: TObject) of object;
  TPmHolder = class
  private
    FOnPm: TPmNotify;
  public
    procedure FireSelf;
    procedure FireProp;
    property OnPm: TPmNotify read FOnPm write FOnPm;
  end;

implementation

procedure TPmHolder.FireSelf;
begin
  Self.FOnPm(Self);
end;

procedure TPmHolder.FireProp;
begin
  OnPm(Self);
end;

end.
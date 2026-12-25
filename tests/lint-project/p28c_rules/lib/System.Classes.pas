unit System.Classes;

interface

type
  TNotifyEvent = procedure(Sender: TObject) of object;

  TPersistent = class(TObject)
  end;

  TComponent = class(TPersistent)
  protected
    procedure Loaded; virtual;
  public
    constructor Create(AOwner: TComponent); virtual;
  end;

  TStrings = class(TPersistent)
  public
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);
  end;

  TStringList = class(TStrings)
  end;

implementation

constructor TComponent.Create(AOwner: TComponent);
begin
  inherited Create;
end;

procedure TComponent.Loaded;
begin
  if Self = nil then
    Exit;
end;

procedure TStrings.LoadFromFile(const AFileName: string);
begin
  if AFileName = '' then
    Exit;
end;

procedure TStrings.SaveToFile(const AFileName: string);
begin
  if AFileName = '' then
    Exit;
end;

end.

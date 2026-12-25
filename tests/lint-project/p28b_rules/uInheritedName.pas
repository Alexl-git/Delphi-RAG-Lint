unit uInheritedName;

interface

type
  TBaseEdit = class
  private
    FText: string;
  protected
    procedure Change; virtual;
    procedure Reset; virtual;
  public
    property Text: string read FText write FText;
  end;

  TNumEdit = class(TBaseEdit)
  protected
    procedure Change; override;
    procedure Reset; override;
  end;

implementation

procedure TBaseEdit.Change;
begin
  FText := FText + '.';
end;

procedure TBaseEdit.Reset;
begin
  FText := '';
end;

procedure TNumEdit.Change;
begin
  inherited Text := '0';
  inherited Change;
end;

procedure TNumEdit.Reset;
begin
  inherited Change; // HIT
end;

end.

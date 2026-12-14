unit uIhNoop;

{ INHERIT-FIX fixture (1.69): a bare inherited; in a handler whose ancestor chain has no such
  method (a no-op) beside one whose ancestor declares it. }

interface

type
  TIhBase = class
  public
    procedure BaseClick(Sender: TObject);
  end;

  TIhForm = class(TIhBase)
  published
    procedure BaseClick(Sender: TObject);
    procedure HangClick(Sender: TObject);
    procedure DeadClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TIhBase.BaseClick(Sender: TObject);
begin
end;

procedure TIhForm.BaseClick(Sender: TObject);
begin
  inherited; { ih-bound }
end;

procedure TIhForm.HangClick(Sender: TObject);
begin
  inherited; { ih-noop }
end;

procedure TIhForm.DeadClick(Sender: TObject);
begin
end;

end.

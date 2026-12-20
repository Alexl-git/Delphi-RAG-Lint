unit HandlerForm;

{ Fixture of privileged-action-without-check: a handler bound in the form file is an entry routine. }

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Handlers;

type
  TfrmHandlers = class(TForm)
    btnWipe: TButton;
    btnSafe: TButton;
    procedure btnWipeClick(Sender: TObject);
    procedure btnSafeClick(Sender: TObject);
  private
    FStore: TStore;
    FIsAdmin: Boolean;
  end;

implementation

{$R *.dfm}

procedure TfrmHandlers.btnWipeClick(Sender: TObject);
begin
  FStore.DeleteAll; // FIRE privileged-action-without-check
end;

procedure TfrmHandlers.btnSafeClick(Sender: TObject);
begin
  if FIsAdmin then FStore.DeleteAll; // NEAR-MISS the flag is read first
end;

end.
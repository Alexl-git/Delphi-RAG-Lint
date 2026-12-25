unit uAsk;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, System.Classes, uKeep;

type
  TAskForm = class(TForm) // NOT own-unit TAskForm
    btnGo: TButton;
    btnStop: TButton;
    edtName: TEdit;
    procedure btnGoClick(Sender: TObject);
  public
    procedure Checked(Sender: TObject; var AAccept: Boolean); // NOT var-params TAskForm.Checked
    procedure Answer(var AAnswer: Boolean); // LIST var-params TAskForm.Answer
  private
    FBuffer: TBuffer;
  end;

procedure Twice; // LIST duplicate-names Twice ;; LIST own-unit Twice

var
  AskForm: TAskForm; // NOT own-unit AskForm

implementation

{$R *.dfm}

procedure Twice;
begin
  Writeln(SharedHelper(SHARED_LIMIT), Ord(ssOpen));
end;

procedure TAskForm.Checked(Sender: TObject; var AAccept: Boolean);
begin
  AAccept := btnGo.Enabled;
end;

procedure TAskForm.Answer(var AAnswer: Boolean);
begin
  AAnswer := btnStop.Enabled;
end;

procedure TAskForm.btnGoClick(Sender: TObject);
begin
  Twice;
  {$IFDEF FROMPROJECT} // LIST conditionals FROMPROJECT
  Caption := '';
  {$ENDIF}
  FBuffer[0] := 1;
  btnStop.HelpContext := 40;
  AskForm := Self;
end;

end.
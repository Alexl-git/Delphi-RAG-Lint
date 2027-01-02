unit AForm;

interface

uses
  ZBase;

type
  TfrmA = class(TZForm)
    btnGo: TZButton;
    procedure btnGoClick(Sender: TObject);
  private
    procedure Fill;
  end;

implementation

procedure TfrmA.btnGoClick(Sender: TObject);
begin
  Fill;
  FTitle:= 'clicked';
  Redraw;
end;

procedure TfrmA.Fill;
var
  B: TZButton;
begin
  B:= btnGo;
  B.Redraw;
end;

end.

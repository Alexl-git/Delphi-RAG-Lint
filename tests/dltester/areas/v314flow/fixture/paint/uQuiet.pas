unit uQuiet;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSocketLike = class(TComponent)
  end;

  TfrmQuiet = class(TForm)
    socMain: TSocketLike;
    procedure socMainMessage(Sender: TObject; const AText: string);
  public
    procedure Redraw;
  end;

var
  frmQuiet: TfrmQuiet;

implementation

{$R *.dfm}

procedure TfrmQuiet.socMainMessage(Sender: TObject; const AText: string);
begin
end;

procedure TfrmQuiet.Redraw;
begin
  Invalidate;
end;

end.

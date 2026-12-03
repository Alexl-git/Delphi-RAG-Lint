unit uMainN;

interface

uses
  System.Classes, System.Generics.Collections, Vcl.Forms, Vcl.Menus, Vcl.ExtCtrls, Vcl.ComCtrls,
  Vcl.StdCtrls, Vcl.Controls, Spring.Container,
  uMenuChildN, uSliderN, uContainerN, uTimerN, uTypeOnlyN;

type
  TfrmMainN = class(TForm)
    MainMenu1: TMainMenu;
    mnuChild: TMenuItem;
    Timer1: TTimer;
    TrackBar1: TTrackBar;
    btnByName: TButton;
    btnContainer: TButton;
    procedure mnuChildClick(Sender: TObject);
    procedure Timer1Timer(Sender: TObject);
    procedure TrackBar1Change(Sender: TObject);
    procedure btnByNameClick(Sender: TObject);
    procedure btnContainerClick(Sender: TObject);
  private
    FKept: TObjectList<TfrmTypeOnlyN>;
    procedure Inspect(AForm: TfrmTypeOnlyN);
    function IsTypeOnly(Sender: TObject): Boolean;
  end;

var
  frmMainN: TfrmMainN;

implementation

{$R *.dfm}

const
  SLIDER_FORMS: array[0..1] of TFormClass = (TfrmSliderN, TfrmMenuChildN);

procedure TfrmMainN.mnuChildClick(Sender: TObject);
begin
  TfrmMenuChildN.Create(Self).ShowModal;
end;

procedure TfrmMainN.Timer1Timer(Sender: TObject);
begin
  TfrmTimerN.Create(Self).Show;
end;

procedure TfrmMainN.TrackBar1Change(Sender: TObject);
begin
  SLIDER_FORMS[TrackBar1.Position].Create(Self).Show;
end;

procedure TfrmMainN.btnByNameClick(Sender: TObject);
begin
  TFormClass(FindClass('TfrmByNameN')).Create(Self).Show;
end;

procedure TfrmMainN.btnContainerClick(Sender: TObject);
begin
  GlobalContainer.Resolve<TfrmContainerN>.Show;
end;

procedure TfrmMainN.Inspect(AForm: TfrmTypeOnlyN);
begin
  FKept.Add(AForm);
end;

function TfrmMainN.IsTypeOnly(Sender: TObject): Boolean;
begin
  Result:= Sender is TfrmTypeOnlyN;
end;

initialization
  GlobalContainer.RegisterType<TfrmContainerN>;

end.

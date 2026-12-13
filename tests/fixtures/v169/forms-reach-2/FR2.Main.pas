unit FR2.Main;

{ FORMS-REACH-2 fixture: five polymorphic launch shapes from one main form.
  btnSole  -> FSole.OpenSole       interface, sole implementation          PROVED
  btnMulti -> FMulti.OpenMulti     interface, two implementations           UNPROVED
  btnAbs   -> FLauncher.Launch     abstract virtual, sole override          PROVED
  btnMeta  -> OpenChild(TfrmMeta2) metaclass hand-over of a class literal   PROVED
  btnVar   -> OpenChild(LCls)      class literal through a local            PROVED
  btnCond  -> OpenChild(LCls)      local assigned under a condition         UNPROVED
  btnField -> OpenChild(FCls)      class held in a field                    UNPROVED }

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, FR2.Openers;

type
  TFormClass = class of TForm;

  TfrmMain = class(TForm)
    btnSole: TButton;
    btnMulti: TButton;
    btnAbs: TButton;
    btnMeta: TButton;
    btnVar: TButton;
    btnCond: TButton;
    btnField: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnSoleClick(Sender: TObject);
    procedure btnMultiClick(Sender: TObject);
    procedure btnAbsClick(Sender: TObject);
    procedure btnMetaClick(Sender: TObject);
    procedure btnVarClick(Sender: TObject);
    procedure btnCondClick(Sender: TObject);
    procedure btnFieldClick(Sender: TObject);
  private
    FSole: ISoleOpener;
    FMulti: IMultiOpener;
    FLauncher: TLauncherBase;
    FCls: TFormClass;
    procedure OpenChild(AClass: TFormClass);
  end;

var
  frmMain: TfrmMain;

implementation

{$R *.dfm}

uses
  FR2.Meta, FR2.Var, FR2.Cond, FR2.Field;

procedure TfrmMain.FormCreate(Sender: TObject);
begin
  FSole:= TSoleOpener.Create;
  FMulti:= TMultiA.Create;
  FLauncher:= TLauncherImpl.Create;
  FCls:= TfrmField;
end;

procedure TfrmMain.OpenChild(AClass: TFormClass);
begin
  AClass.Create(Self).ShowModal;
end;

procedure TfrmMain.btnSoleClick(Sender: TObject);
begin
  FSole.OpenSole;
end;

procedure TfrmMain.btnMultiClick(Sender: TObject);
begin
  FMulti.OpenMulti;
end;

procedure TfrmMain.btnAbsClick(Sender: TObject);
begin
  FLauncher.Launch;
end;

procedure TfrmMain.btnMetaClick(Sender: TObject);
begin
  OpenChild(TfrmMeta2);
end;

procedure TfrmMain.btnVarClick(Sender: TObject);
var
  LCls: TFormClass;
begin
  LCls:= TfrmVar;
  OpenChild(LCls);
end;

procedure TfrmMain.btnCondClick(Sender: TObject);
var
  LCls: TFormClass;
begin
  LCls:= nil;
  if Tag = 1 then
    LCls:= TfrmCond;
  OpenChild(LCls);
end;

procedure TfrmMain.btnFieldClick(Sender: TObject);
begin
  OpenChild(FCls);
end;

end.
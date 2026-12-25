unit UClaimForm;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Menus, Vcl.ExtCtrls;

type
  TClaimForm = class(TForm)
    ButtonGo: TButton;
    ButtonGone: TButton;
    ButtonWired: TButton;
    ButtonClose: TButton;
    LabelName: TLabel;
    LabelTown: TLabel;
    LabelStreet: TLabel;
    LabelFree: TLabel;
    LabelLinked: TLabel;
    EditName: TEdit;
    EditOver: TEdit;
    EditApart: TEdit;
    MemoOver: TMemo;
    PanelLeft: TPanel;
    PanelRight: TPanel;
    EditHint: TEdit;
    ButtonHint: TButton;
    CheckHint: TCheckBox;
    EditHintShown: TEdit;
    MainMenu1: TMainMenu;
    MenuFile: TMenuItem;
    MenuOpen: TMenuItem;
    MenuPrint: TMenuItem;
    MenuCopy: TMenuItem;
    MenuPaste: TMenuItem;
    MenuNothing: TMenuItem;
    procedure ButtonWiredClick(Sender: TObject); // OK handler-not-wired
    procedure ButtonOrphanClick(Sender: TObject);
    procedure EditOrphanKeyPress(Sender: TObject; var Key: Char);
    procedure FormOrphanClose(Sender: TObject; var Action: TCloseAction);
  end;

implementation

{$R *.dfm}

procedure TClaimForm.ButtonWiredClick(Sender: TObject);
begin
  Close;
end;

procedure TClaimForm.ButtonOrphanClick(Sender: TObject); // HIT handler-not-wired hanging-handler
begin
  Close;
end;

procedure TClaimForm.EditOrphanKeyPress(Sender: TObject; var Key: Char); // HIT handler-not-wired hanging-handler
begin
  Key := #0;
end;

procedure TClaimForm.FormOrphanClose(Sender: TObject; var Action: TCloseAction); // HIT handler-not-wired hanging-handler
begin
  Action := caFree;
end;

end.

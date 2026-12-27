unit uLetters;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TLetterForm = class(TForm)
    HitPanelA: TPanel;
    HitSaveFirst: TButton;
    HitPanelB: TPanel;
    HitSaveSecond: TButton;
    OkSiblingA: TButton;
    OkSiblingB: TButton;
    OkBox: TGroupBox;
    OkNoFocus: TLabel;
    OkAmpersand: TButton;
    OkCodeCaption: TButton;
    OkApply: TButton;
    OkTurnA: TPanel;
    OkTurnNext: TButton;
    OkTurnB: TPanel;
    OkTurnNo: TButton;
    OkStackA: TPanel;
    OkStackMore: TButton;
    OkStackB: TPanel;
    OkStackMove: TButton;
    HitEdit: TEdit;
    HitLabelBox: TGroupBox;
    HitLabel: TLabel;
    HitZoomBox: TGroupBox;
    HitZoom: TButton;
    OkHiddenBox: TPanel;
    OkHidden: TButton;
    OkPages: TPageControl;
    OkSheetA: TTabSheet;
    OkOpen: TButton;
    OkSheetB: TTabSheet;
    OkOther: TButton;
    OkNotebook: TOldNotebook;
    OkPageBack: TButton;
    OkPageBrowse: TButton;
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TLetterForm.FormShow(Sender: TObject);
begin
  OkCodeCaption.Caption:= 'Store';
  OkTurnA.Visible:= False;
end;

end.

unit uLabelForm;

interface

uses
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TLabelForm = class(TForm)
    HitLength: TLabel;
    EditLength: TEdit;
    HitFont: TLabel;
    EditFont: TEdit;
    HitPlace: TLabel;
    EditPlace: TEdit;
    HitFixed: TLabel;
    EditFixed: TEdit;
    OkCutBefore: TLabel;
    EditCutBefore: TEdit;
    OkEmptyPart: TLabel;
    EditEmptyPart: TEdit;
    OkBelowLetters: TLabel;
    EditBelowLetters: TEdit;
    HitOnText: TLabel;
    OtherText: TLabel;
    OkHiddenOther: TLabel;
    EditHidden: TEdit;
    OkSwitchedOther: TLabel;
    EditSwitched: TEdit;
    OkMoved: TLabel;
    EditMoved: TEdit;
    OkPlaceHolderText: TLabel;
    EditPlaceHolder: TEdit;
    HitOnBevel: TLabel;
    Bevel: TBevel;
    OkWhollyUnder: TLabel;
    EditWholly: TEdit;
    Pages: TPageControl;
    SheetOne: TTabSheet;
    OkOtherPage: TLabel;
    SheetTwo: TTabSheet;
    EditOtherPage: TEdit;
    procedure Arrange;
  end;

implementation

{$R *.dfm}

procedure TLabelForm.Arrange;
begin
  EditSwitched.Visible:= False;
  OkMoved.Left:= 300;
  (FindComponent(Name) as TLabel).Caption:= Name; { so any label can have any text }
end;

end.

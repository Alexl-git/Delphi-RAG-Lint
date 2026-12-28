unit Vcl.Forms;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes, Vcl.Controls, Vcl.Menus;

type
  TFormBorderStyle = (bsNone, bsSingle, bsSizeable, bsDialog, bsToolWindow, bsSizeToolWin);
  TPosition = (poDesigned, poDefault, poDefaultPosOnly, poDefaultSizeOnly, poScreenCenter, poDesktopCenter, poMainFormCenter, poOwnerFormCenter);

  TCustomForm = class(TWinControl)
  private
    FBorderStyle: TFormBorderStyle;
    FClientHeight: Integer;
    FClientWidth: Integer;
    FMenu: TMainMenu;
    FOnCreate: TNotifyEvent;
    FPosition: TPosition;
  public
    procedure Close;
    function ShowModal: Integer; virtual;
  published
    property BorderStyle: TFormBorderStyle read FBorderStyle write FBorderStyle default bsSizeable;
    property ClientHeight: Integer read FClientHeight write FClientHeight;
    property ClientWidth: Integer read FClientWidth write FClientWidth;
    property Menu: TMainMenu read FMenu write FMenu;
    property OnCreate: TNotifyEvent read FOnCreate write FOnCreate;
    property Position: TPosition read FPosition write FPosition default poDesigned;
  end;

  TForm = class(TCustomForm)
  end;

  TApplication = class(TComponent)
  public
    procedure ProcessMessages;
  end;

var
  Application: TApplication;

implementation

procedure TCustomForm.Close;
begin
end;

function TCustomForm.ShowModal: Integer;
begin
  Result := 0;
end;

procedure TApplication.ProcessMessages;
begin
end;

end.

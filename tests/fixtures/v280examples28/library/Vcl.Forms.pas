unit Vcl.Forms;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes, Vcl.Controls;

type
  TPosition = (poDesigned, poDefault, poDefaultPosOnly, poDefaultSizeOnly, poScreenCenter, poDesktopCenter, poMainFormCenter, poOwnerFormCenter);

  TCustomForm = class(TWinControl)
  private
    FClientHeight: Integer;
    FClientWidth: Integer;
    FOnCreate: TNotifyEvent;
    FPosition: TPosition;
  public
    procedure Close;
    function ShowModal: Integer; virtual;
  published
    property ClientHeight: Integer read FClientHeight write FClientHeight;
    property ClientWidth: Integer read FClientWidth write FClientWidth;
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

unit Vcl.Forms;

{ Stand-in for the VCL unit: just the declarations the rule examples need. }

interface

uses
  System.Classes, Vcl.Controls;

type
  TCustomForm = class(TWinControl)
  private
    FClientHeight: Integer;
    FClientWidth: Integer;
    FOnCreate: TNotifyEvent;
  public
    procedure Close;
  published
    property ClientHeight: Integer read FClientHeight write FClientHeight;
    property ClientWidth: Integer read FClientWidth write FClientWidth;
    property OnCreate: TNotifyEvent read FOnCreate write FOnCreate;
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

procedure TApplication.ProcessMessages;
begin
end;

end.

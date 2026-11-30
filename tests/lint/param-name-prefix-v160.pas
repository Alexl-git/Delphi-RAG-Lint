unit pnp160;

interface

uses Classes, Controls, Forms;

type
  TPnpForm = class(TForm)
    procedure FormKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    procedure Work(Count: Integer);
  protected
    procedure AssignTo(Dest: TPersistent); override;
  end;

function PrintWindow(hWnd: THandle; hdcBlt: THandle; nFlags: Cardinal): LongBool; stdcall; external 'user32.dll' name 'PrintWindow';

implementation

procedure TPnpForm.FormKeyUp(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
end;

procedure TPnpForm.Work(Count: Integer);
begin
end;

procedure TPnpForm.AssignTo(Dest: TPersistent);
begin
  inherited AssignTo(Dest);
end;

end.
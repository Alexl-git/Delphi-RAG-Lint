unit XrgCases;

{ 2.3 XRES23G fixture: members inside `with <library-typed chain> do`. Lines are pinned by the test. }

interface

uses
  Winapi.Windows, System.Classes, Vcl.Graphics, Vcl.Printers, Vcl.Forms;

type
  TXrgItem = class
  public
    procedure Touch;
  end;

  TXrgHost = class
  private
    FList: TStringList;
  public
    procedure Run(const pForm: TForm);
  end;

procedure RunCases;

implementation

procedure TXrgItem.Touch;
begin
end;

procedure TXrgHost.Run(const pForm: TForm);
var
  R     : TRect;
  It    : TXrgItem;
  Info  : PBitmapInfo;
  Handle: Integer;
begin
  It:= TXrgItem.Create;
  Info:= nil;
  with pForm.Canvas.Font do Size:= 2;
  with pForm.Font do Name:= 'Arial';
  with FList do Add('x');
  with pForm do Canvas.Lock;
  with pForm do with Canvas.Pen do Width:= 4;
  with Printer do with Canvas do R.Left:= Handle;
  with pForm do with Printer.Canvas do It.Touch;
  with pForm.NoSuchProp do Caption:= '';
  with pForm.Canvas.Font do NoSuchMember:= 3;
  with Info^.bmiHeader do R.Top:= biWidth;
  with pForm do It.Touch;
  Handle:= 0;
end;

procedure RunCases;
begin
end;

end.

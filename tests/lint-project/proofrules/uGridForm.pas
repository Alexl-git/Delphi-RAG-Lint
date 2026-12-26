unit uGridForm;

interface

uses
  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms, Data.DB, Vcl.DBGrids, FireDAC.Comp.Client;

type
  TGridForm = class(TForm)
    Orders: TFDQuery;
    OrdersSource: TDataSource;
    OrdersGrid: TDBGrid;
    Hidden: TFDQuery;
    HiddenSource: TDataSource;
    Loose: TFDQuery;
    procedure FormCreate(Sender: TObject);
  private
    procedure Off;
    procedure WalkQuietly;
  public
    procedure WalkAll;
    procedure WalkRepeat;
    procedure WalkOff;
    procedure WalkOffBelow;
    procedure WalkFromQuiet;
    procedure WalkUnlinked;
    procedure WalkHidden;
    procedure WalkLoose;
    procedure NoStep;
  end;

var
  GridForm: TGridForm;

implementation

{$R *.dfm}

procedure TGridForm.FormCreate(Sender: TObject);
begin
  while not Orders.Eof do Orders.Next;
end;

procedure TGridForm.WalkAll;
begin
  Orders.First;
  while not Orders.Eof do // HIT
  begin
    OutputDebugString('x');
    Orders.Next;
  end;
end;

procedure TGridForm.WalkRepeat;
begin
  repeat // HIT
    Self.Orders.Next;
  until Self.Orders.Eof;
end;

procedure TGridForm.WalkOff;
begin
  Orders.DisableControls;
  try
    while not Orders.Eof do Orders.Next;
  finally
    Orders.EnableControls;
  end;
end;

procedure TGridForm.Off;
begin
  Orders.DisableControls;
end;

procedure TGridForm.WalkOffBelow;
begin
  Off;
  while not Orders.Eof do Orders.Next;
  Orders.EnableControls;
end;

procedure TGridForm.WalkQuietly;
begin
  Orders.DisableControls;
  WalkFromQuiet;
  Orders.EnableControls;
end;

procedure TGridForm.WalkFromQuiet;
begin
  while not Orders.Eof do Orders.Next;
end;

procedure TGridForm.WalkUnlinked;
begin
  OrdersSource.DataSet := nil;
  while not Orders.Eof do Orders.Next;
  OrdersSource.DataSet := Orders;
end;

procedure TGridForm.WalkHidden;
begin
  while not Hidden.Eof do Hidden.Next;
end;

procedure TGridForm.WalkLoose;
begin
  while not Loose.Eof do Loose.Next;
  WalkQuietly;
end;

procedure TGridForm.NoStep;
begin
  while not Orders.Eof do Orders.Delete;
end;

end.

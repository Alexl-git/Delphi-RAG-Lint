unit DataMod;

// EXT-DFMEV fixture: a data module root (TDM) with a child component handler; THelper repeats both names.

interface

uses
  System.Classes, Vcl.ExtCtrls;

type
  TDM = class(TDataModule)
    Timer1: TTimer;
    procedure DataModuleCreate(Sender: TObject);
    procedure Timer1Timer(Sender: TObject);
  end;

  THelper = class
    procedure DataModuleCreate(Sender: TObject);
    procedure Timer1Timer(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TDM.DataModuleCreate(Sender: TObject);
begin
end;

procedure TDM.Timer1Timer(Sender: TObject);
begin
end;

procedure THelper.DataModuleCreate(Sender: TObject);
begin
end;

procedure THelper.Timer1Timer(Sender: TObject);
begin
end;

end.

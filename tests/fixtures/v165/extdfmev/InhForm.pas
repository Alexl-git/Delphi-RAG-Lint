unit InhForm;

// EXT-DFMEV fixture: an INHERITED DFM root (TfrmInh) whose OnCreate handler is declared on a same-unit
// ancestor (TBaseLocal) and whose OnShow handler is redeclared on the root itself (most-derived wins).

interface

uses
  System.Classes, Vcl.Forms;

type
  TBaseLocal = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

  TfrmInh = class(TBaseLocal)
    procedure FormShow(Sender: TObject);
  end;

  TUnrelated = class
    procedure FormCreate(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TBaseLocal.FormCreate(Sender: TObject);
begin
end;

procedure TBaseLocal.FormShow(Sender: TObject);
begin
end;

procedure TfrmInh.FormShow(Sender: TObject);
begin
end;

procedure TUnrelated.FormCreate(Sender: TObject);
begin
end;

end.

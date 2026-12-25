unit uStats;

interface

uses
  Classes, Controls, Forms;

type
  TfrmStats = class(TForm)
    procedure FormShow(Sender: TObject);
  end;

implementation

uses
  uWork;

{$R *.DFM}

procedure TfrmStats.FormShow(Sender: TObject);
begin
  LogLine('stats');
end;

end.

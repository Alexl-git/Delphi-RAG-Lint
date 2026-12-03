unit v166_fp166_unused_param_dfm;
{ FP166 family B (unused-parameter). Shapes from ORM3 CLIENT CompGroup2.pas:600
  (tblCompTreeAfterScroll(DataSet: TDataSet); begin end;) and GAGEFRM2.PAS:2479
  (GagePortErrorEvent(CP: TObject; E: Integer)): a method in the default
  (published) section of a form / data module is wired from the .dfm, so the
  event type fixes its parameter list exactly as an override does. }

interface

type
  TfrmCompGroupSetup2 = class(TForm)
    procedure tblCompTreeAfterScroll(DataSet: TDataSet);
    procedure GagePortErrorEvent(CP: TObject; E: Integer);
  private
    procedure Helper(A, B: Integer);
  end;

  TdmMain = class(TDataModule)
    procedure qryAfterOpen(DataSet: TDataSet);
  end;

  TPlain = class(TObject)
    procedure NotAHandler(A, B: Integer);
  end;

implementation

procedure TfrmCompGroupSetup2.tblCompTreeAfterScroll(DataSet: TDataSet);
begin
end;

procedure TfrmCompGroupSetup2.GagePortErrorEvent(CP: TObject; E: Integer);
begin
  Beep;
end;

{ TP control: a PRIVATE helper of the form is not DFM-wired -- B still fires. }
procedure TfrmCompGroupSetup2.Helper(A, B: Integer);
begin
  WriteLn(A);
end;

procedure TdmMain.qryAfterOpen(DataSet: TDataSet);
begin
end;

{ TP control: the default section of a NON-form class -- B still fires. }
procedure TPlain.NotAHandler(A, B: Integer);
begin
  WriteLn(A);
end;

end.
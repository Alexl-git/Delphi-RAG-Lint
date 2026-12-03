unit HotForm;

{ Fixture v165 D3b: handlers that run per row / per paint (FIRE) beside the
  ones that run once (silent). The handlers of the form are named like their
  event or bound in HotForm.dfm. }

interface

type
  TGrid = class
    procedure Draw;
  end;

  TFrmHot = class
  private
    procedure FormCreate(Sender: TObject);
    procedure Query1CalcFields(DataSet: TDataSet);
    procedure Field1GetText(Sender: TField; var Text: string; DisplayText: Boolean);
    procedure GridDrawCell(Sender: TObject);
    procedure ViewCustomDrawCell(Sender: TObject);
    procedure Timer1Timer(Sender: TObject);
    procedure FormPaint(Sender: TObject);
    procedure ShowDetail(Sender: TObject);
    procedure OnRowCheck(Sender: TObject);
    procedure RefreshTimerCaption;
    procedure CalcAll;
    procedure LoadOnce;
  public
    procedure Paint; override;
  end;

implementation

uses
  HotIntf;

procedure TFrmHot.FormCreate(Sender: TObject);
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

procedure TFrmHot.Query1CalcFields(DataSet: TDataSet);
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;  // FIRE di-resolve-in-hot-handler
end;

procedure TFrmHot.Field1GetText(Sender: TField; var Text: string; DisplayText: Boolean);
var
  F: IFormatter;
begin
  F := GlobalContainer.Resolve<IFormatter>;  // FIRE di-resolve-in-hot-handler
  F.Fmt;
end;

procedure TFrmHot.GridDrawCell(Sender: TObject);
begin
  GlobalContainer.TryResolve<IFormatter>.Fmt;  // FIRE di-resolve-in-hot-handler
end;

procedure TFrmHot.ViewCustomDrawCell(Sender: TObject);
begin
  GlobalContainer.Resolve<IFormatter>('cell').Fmt;  // FIRE di-resolve-in-hot-handler
end;

procedure TFrmHot.Timer1Timer(Sender: TObject);
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;  // FIRE di-resolve-in-hot-handler
end;

procedure TFrmHot.FormPaint(Sender: TObject);
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;  // FIRE di-resolve-in-hot-handler
end;

procedure TFrmHot.Paint;
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;  // FIRE di-resolve-in-hot-handler
end;

{ bound to OnDrawCell in HotForm.dfm: the DFM binding makes it hot whatever its name }
procedure TFrmHot.OnRowCheck(Sender: TObject);
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;  // FIRE di-resolve-in-hot-handler
end;

{ bound to OnClick in HotForm.dfm: a click is not per row }
procedure TFrmHot.ShowDetail(Sender: TObject);
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

{ ends in Timer but is no event handler of that name: a plain method }
procedure TFrmHot.RefreshTimerCaption;
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

procedure TFrmHot.CalcAll;
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

procedure TFrmHot.LoadOnce;
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

procedure TGrid.Draw;
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

procedure DrawCell;
begin
  GlobalContainer.Resolve<IFormatter>.Fmt;
end;

end.
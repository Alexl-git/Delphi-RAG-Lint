unit uCanvas;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls, Data.DB, uGauge;

type
  TfrmCanvas = class(TForm)
    pbView: TPaintBox;
    pbPlain: TPaintBox;
    pnlSide: TPanel;
    pbSide: TPaintBox;
    gauMain: TGauge;
    memLog: TMemo;
    plaMain: TPlate;
    qryItems: TDataSet;
    procedure FormPaint(Sender: TObject);
    procedure pbViewPaint(Sender: TObject);
    procedure pbSidePaint(Sender: TObject);
    procedure plaMainPaint(Sender: TObject);
  private
    pbCode: TPaintBox;
    procedure CodePaint(Sender: TObject);
  public
    procedure MakeCode;
    procedure BoxInvalidate;
    procedure BoxRepaint;
    procedure BoxRefresh;
    procedure BoxUpdate;
    procedure BoxInvalidateUpdate;
    procedure BoxWith;
    procedure BoxPlain;
    procedure BoxCode;
    procedure BoxLocal;
    procedure FormInvalidate;
    procedure FormRepaint;
    procedure SideInvalidate;
    procedure GaugeInvalidate;
    procedure GaugeAny(AGauge: TGauge);
    procedure BaseAny(ADial: TDial);
    procedure MemoInvalidate;
    procedure DataRefresh;
    procedure AnyInvalidate(AControl: TControl);
    procedure AnyUpdate(AControl: TWinControl);
    procedure ByIndex(AIndex: Integer);
    procedure Unclear(const AThing);
  end;

var
  frmCanvas: TfrmCanvas;

implementation

{$R *.dfm}

procedure TfrmCanvas.FormPaint(Sender: TObject);
begin
end;

procedure TfrmCanvas.pbViewPaint(Sender: TObject);
begin
end;

procedure TfrmCanvas.pbSidePaint(Sender: TObject);
begin
end;

procedure TfrmCanvas.CodePaint(Sender: TObject);
begin
end;

procedure TfrmCanvas.MakeCode;
begin
  pbCode:= TPaintBox.Create(Self);
  pbCode.OnPaint:= CodePaint;
end;

procedure TfrmCanvas.BoxInvalidate;
begin
  pbView.Invalidate;
end;

procedure TfrmCanvas.BoxRepaint;
begin
  pbView.Repaint;
end;

procedure TfrmCanvas.BoxRefresh;
begin
  pbView.Refresh;
end;

procedure TfrmCanvas.BoxUpdate;
begin
  pbView.Update;
end;

procedure TfrmCanvas.BoxInvalidateUpdate;
begin
  pbView.Invalidate;
  pbView.Update;
end;

procedure TfrmCanvas.BoxWith;
begin
  with pbView do Invalidate;
end;

procedure TfrmCanvas.BoxPlain;
begin
  pbPlain.Invalidate;
end;

procedure TfrmCanvas.BoxCode;
begin
  pbCode.Invalidate;
end;

procedure TfrmCanvas.BoxLocal;
var
  LBox: TPaintBox;
begin
  LBox:= pbView;
  LBox.Invalidate;
end;

procedure TfrmCanvas.FormInvalidate;
begin
  Invalidate;
end;

procedure TfrmCanvas.FormRepaint;
begin
  Self.Repaint;
end;

procedure TfrmCanvas.SideInvalidate;
begin
  pnlSide.Invalidate;
end;

procedure TfrmCanvas.GaugeInvalidate;
begin
  gauMain.Invalidate;
end;

procedure TfrmCanvas.GaugeAny(AGauge: TGauge);
begin
  AGauge.Repaint;
end;

procedure TfrmCanvas.plaMainPaint(Sender: TObject);
begin
end;

procedure TfrmCanvas.BaseAny(ADial: TDial);
begin
  ADial.Invalidate;
end;

procedure TfrmCanvas.MemoInvalidate;
begin
  memLog.Invalidate;
end;

procedure TfrmCanvas.DataRefresh;
begin
  qryItems.Refresh;
end;

procedure TfrmCanvas.AnyInvalidate(AControl: TControl);
begin
  AControl.Invalidate;
end;

procedure TfrmCanvas.AnyUpdate(AControl: TWinControl);
begin
  AControl.Update;
end;

procedure TfrmCanvas.ByIndex(AIndex: Integer);
begin
  Controls[AIndex].Repaint;
end;

procedure TfrmCanvas.Unclear(const AThing);
begin
  Missing(AThing).Refresh;
end;

end.

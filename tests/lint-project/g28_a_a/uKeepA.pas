unit uKeepA;

{ The harmless shapes behind the exemptions: each must stay silent. }

interface

uses
  System.SysUtils, FireDAC.Comp.Client, Vcl.Forms;

resourcestring
  SNoImage = 'The picture cannot be shown';

type
  TReader = class;
  TPanelForm = class(TForm)
  private
    FError: string;
    FInner: TObject;
    procedure Error(const AText: string);
    procedure RaiseLoadError;
    procedure ShowErrorText(const AText: string);
  public
    procedure A;
    procedure B;
    procedure C;
    procedure D;
    procedure E1;
    procedure F1;
    property LastError: string read FError;
  end;
  TReader = class
  private
    FError: string;
  public
    procedure Read;
    property ErrorText: string read FError;
  end;
  TGetText = function: string of object;
  TParser = class
    OnGetText: TGetText;
  end;
  TView = class
  private
    FParser: TParser;
    FQuery: TFDQuery;
    FRate, FLast: Double;
  public
    constructor Create(const Title: string);
    function GetText: string; virtual;
    procedure Title; virtual;
    procedure Take;
    procedure Pass(AView: TView);
    procedure SetData(AQuery: TFDQuery);
    procedure SetRate(Value: Double);
    procedure SetLast(Value: Double);
    function Moved(AStep: Double): Boolean;
    function Scaled(AOld, ANew: Double): Boolean;
    function Best(const AList: TArray<Double>): Boolean;
    function IsDefaultRate(const DefaultValue: Double): Boolean;
  end;

implementation

procedure Work; begin end;

procedure TPanelForm.Error(const AText: string); begin raise Exception.Create(AText); end;
procedure TPanelForm.RaiseLoadError; begin raise Exception.Create('load'); end;
procedure TPanelForm.ShowErrorText(const AText: string); begin Hint := AText; end;

procedure TPanelForm.A;
begin
  try
    Work;
  except // OK try-except-swallowed
    RaiseLoadError;
  end;
end;

procedure TPanelForm.B;
begin
  try
    Work;
  except // OK try-except-swallowed
    if Visible then Self.RaiseLoadError;
  end;
end;

procedure TPanelForm.C;
begin
  try
    Work;
  except // OK try-except-swallowed
    on EConvertError do Error('no number');
  end;
end;

procedure TPanelForm.D;
begin
  try
    Work;
  except // OK try-except-swallowed
    ShowErrorText('no number');
  end;
end;

procedure TPanelForm.E1;
begin
  try
    Work;
  except // OK try-except-swallowed
    Caption := SNoImage;
  end;
  try
    Work;
  except // OK try-except-swallowed
    on E: Exception do FError := E.Message;
  end;
end;

procedure TPanelForm.F1;
begin
  try
    Work;
  except // OK try-except-swallowed
    FInner := AcquireExceptionObject;
  end;
end;

procedure TReader.Read;
begin
  try
    Work;
  except // OK try-except-swallowed
    on E: Exception do FError := E.Message;
  end;
end;

constructor TView.Create(const Title: string);
begin
  FParser := TParser.Create;
  FParser.OnGetText := GetText; // OK virtual-method-in-constructor
  if Title = '' then Exit; // OK virtual-method-in-constructor
end;

function TView.GetText: string; begin Result := ''; end;
procedure TView.Title; begin end;

procedure TView.Take;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  Q.Open; // OK dataset-open-without-close
  FQuery := Q;
end;

procedure TView.Pass(AView: TView);
var
  Q, Same, P: TFDQuery;
begin
  P := TFDQuery.Create(nil);
  P.Open; // OK dataset-open-without-close
  AView.SetData(P);
  Q := TFDQuery.Create(nil);
  Q.Open; // OK dataset-open-without-close
  Same := Q;
  try
    Same.First;
  finally
    Same.Close;
  end;
end;

procedure TView.SetData(AQuery: TFDQuery); begin FQuery := AQuery; end;

procedure TView.SetRate(Value: Double);
begin
  Value := Value * 100;
  if FRate <> Value then // OK float-equality-comparison
    FRate := Value;
end;

procedure TView.SetLast(Value: Double);
begin
  Value := Value * 100;
  if FLast = Value then Exit; // OK float-equality-comparison
  FLast := Value;
end;

function TView.Moved(AStep: Double): Boolean;
var
  Before: Double;
begin
  Before := FRate;
  FRate := FRate + AStep;
  Result := FRate <> Before; // OK float-equality-comparison
end;

function TView.Scaled(AOld, ANew: Double): Boolean;
var
  By: Double;
begin
  if AOld > 0 then By := ANew / AOld else By := 1;
  Result := By <> 1; // OK float-equality-comparison
end;

function TView.Best(const AList: TArray<Double>): Boolean;
var
  Found: Double;
  I: Integer;
begin
  Found := -1;
  for I := 0 to High(AList) do
    if AList[I] > 1.5 then Found := AList[I];
  Result := Found = -1; // OK float-equality-comparison
end;

function TView.IsDefaultRate(const DefaultValue: Double): Boolean;
begin
  Result := FRate = DefaultValue; // OK float-equality-comparison
end;

end.

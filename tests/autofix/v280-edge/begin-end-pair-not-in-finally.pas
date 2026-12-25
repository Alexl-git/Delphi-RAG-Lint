unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants, System.Math;

type
  TView = class
  private
    FDepth: Integer;
    FTitle: string;
    FBig  : Boolean;
    procedure SetTitle(const AValue: string);
  public
    procedure BeginUpdate;
    procedure EndUpdate;
    property Title: string read FTitle write SetTitle;
  end;
  TForm9 = class
  private
    FView : TView;
    FOther: TView;
    FText : string;
    FFlag : Boolean;
  public
    procedure FixPlainStores(const AText: string);
    procedure KeepSetter(const AText: string);
    procedure KeepNilOther;
    procedure KeepConversion(const AText: string);
    procedure KeepLoop(ACount: Integer);
    procedure KeepExit(AStop: Boolean);
    procedure KeepAnotherEndFirst(ACount: Integer);
    procedure KeepVariant(const AValue: Variant);
    procedure KeepVariantCompared(const AValue: Variant);
    procedure KeepNegation(AValue: Integer);
    procedure KeepNotANumber(AValue: Double);
  end;

procedure TView.BeginUpdate;
begin
  Inc(FDepth);
end;

procedure TView.EndUpdate;
begin
  Dec(FDepth);
end;

procedure TView.SetTitle(const AValue: string);
begin
  if AValue = '' then raise Exception.Create('empty');
  FTitle:= AValue;
end;

procedure TForm9.FixPlainStores(const AText: string);
begin
  FView.BeginUpdate;
  FText:= AText;
  FFlag:= AText <> '';
  FView.EndUpdate;
end;

procedure TForm9.KeepSetter(const AText: string);
begin
  FView.BeginUpdate;
  FView.Title:= AText;
  FView.EndUpdate;
end;

procedure TForm9.KeepNilOther;
begin
  FView.BeginUpdate;
  FOther.FBig:= True;
  FView.EndUpdate;
end;

procedure TForm9.KeepConversion(const AText: string);
begin
  FView.BeginUpdate;
  FFlag:= StrToInt(AText) > 3;
  FView.EndUpdate;
end;

procedure TForm9.KeepLoop(ACount: Integer);
begin
  FView.BeginUpdate;
  while ACount > 0 do ACount:= ACount - 100 div ACount;
  FView.EndUpdate;
end;

procedure TForm9.KeepExit(AStop: Boolean);
begin
  FView.BeginUpdate;
  if AStop then Exit;
  FText:= 'on';
  FView.EndUpdate;
end;

procedure TForm9.KeepAnotherEndFirst(ACount: Integer);
begin
  FOther:= TView.Create;
  FOther.BeginUpdate;
  FView.BeginUpdate;
  FOther.EndUpdate;
  FFlag:= 5 div ACount > 1;
  FView.EndUpdate;
end;

procedure TForm9.KeepVariant(const AValue: Variant);
begin
  FView.BeginUpdate;
  FText:= AValue;
  FView.EndUpdate;
end;

procedure TForm9.KeepVariantCompared(const AValue: Variant);
begin
  FView.BeginUpdate;
  if AValue > 3 then
    FText:= 'big';
  FView.EndUpdate;
end;

{$Q+}
procedure TForm9.KeepNegation(AValue: Integer);
begin
  FView.BeginUpdate;
  if -AValue > 3 then
    FText:= 'negative';
  FView.EndUpdate;
end;
{$Q-}

procedure TForm9.KeepNotANumber(AValue: Double);
begin
  FView.BeginUpdate;
  if AValue > 3 then
    FText:= 'float';
  FView.EndUpdate;
end;

procedure Try1(F: TForm9; const AName: string; const AProc: TProc);
var
  Msg: string;
begin
  Msg:= 'ok';
  F.FView.FDepth:= 0;
  try
    AProc();
  except
    on E: Exception do Msg:= E.ClassName;
  end;
  Writeln(AName, ' ', Msg, ' depth=', F.FView.FDepth, ' text=', F.FText, ' flag=', F.FFlag);
end;

procedure Run;
var
  F: TForm9;
begin
  F:= TForm9.Create;
  F.FView:= TView.Create;
  try
    Try1(F, 'plain', procedure begin F.FixPlainStores('a'); end);
    Try1(F, 'setter', procedure begin F.KeepSetter(''); end);
    Try1(F, 'nil', procedure begin F.KeepNilOther; end);
    Try1(F, 'conv', procedure begin F.KeepConversion('q'); end);
    Try1(F, 'loop', procedure begin F.KeepLoop(100); end);
    Try1(F, 'exit', procedure begin F.KeepExit(True); end);
    Try1(F, 'other', procedure begin F.KeepAnotherEndFirst(0); end);
    Try1(F, 'variant', procedure begin F.KeepVariant(VarArrayOf([1, 2])); end);
    Try1(F, 'variant compared', procedure begin F.KeepVariantCompared(VarArrayOf([1, 2])); end);
    Try1(F, 'negation', procedure begin F.KeepNegation(Low(Integer)); end);
    Try1(F, 'nan', procedure begin F.KeepNotANumber(NaN); end);
  finally
    F.FOther.Free;
    F.FView.Free;
    F.Free;
  end;
end;

end.
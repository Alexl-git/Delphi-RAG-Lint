unit uAfter;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ComCtrls, Vcl.Forms, System.SysUtils;

type
  TFindForm = class(TForm)
  private
    FListView: TListView;
    procedure SetListView(Value: TListView);
  public
    property ListView: TListView read FListView write SetListView;
  end;

  TLinked = class(TComponent)
  private
    FListView: TListView;
    procedure SetListView(Value: TListView);
  published
    property ListView: TListView read FListView write SetListView;
  end;

function OnlyRaises(ACount: Integer): Integer;
function LosesWork(ACount: Integer): Integer;

implementation

procedure TFindForm.SetListView(Value: TListView);
begin
  FListView := Value; // OK component-missing-free-notification
end;

procedure TLinked.SetListView(Value: TListView);
begin
  FListView := Value; // HIT component-missing-free-notification
end;

function OnlyRaises(ACount: Integer): Integer;
begin
  if ACount < 0 then
  begin
    raise Exception.Create('negative');
    Exit; // OK code-after-exit
  end;
  raise Exception.Create('not written');
  Result := 0; // OK code-after-exit
end;

function LosesWork(ACount: Integer): Integer;
begin
  Result := ACount;
  if ACount < 0 then
  begin
    raise Exception.Create('negative');
    Inc(Result); // HIT code-after-exit
    Exit;
  end;
end;

end.

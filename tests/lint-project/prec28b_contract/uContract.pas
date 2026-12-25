unit uContract;

{ unused-parameter: a signature that something else dictates (PREC28-B). }

interface

uses
  System.SysUtils;

type
  RaiseHelper = record
    class procedure NotSupported; static;
  end;

  TPlugin = class
  private
    FCount: Integer;
  public
    procedure Started(AModule: Cardinal); safecall;
    procedure Stopped(AModule: Cardinal);
    procedure WorkBegin(ASender: TObject; AMax: Int64);
    procedure Resize(AMax: Int64; ASender: Integer);
    procedure SetCount(AValue: Integer);
    procedure SetSize(AValue: Integer);
    procedure Log(const AText, ATail: string);
  end;

implementation

class procedure RaiseHelper.NotSupported;
begin
  raise ENotSupportedException.Create('no');
end;

{ silent: safecall belongs to an interface another module calls }
procedure TPlugin.{ IRunner }Started(AModule: Cardinal);
begin
  Inc(FCount);
end;

procedure TPlugin.Stopped(AModule: Cardinal);  // HIT
begin
  Dec(FCount);
end;

{ silent: the handler of an event }
procedure TPlugin.WorkBegin(ASender: TObject; AMax: Int64);
begin
  Inc(FCount);
end;

procedure TPlugin.Resize(AMax: Int64; ASender: Integer);  // HIT
begin
  FCount := AMax;
end;

{ silent: the body only refuses }
procedure TPlugin.SetCount(AValue: Integer);
begin
  RaiseHelper.NotSupported;
end;

procedure TPlugin.SetSize(AValue: Integer);  // HIT
begin
  FCount := 0;
end;

{ ATail is read when the other build is made: silent. A name in a comment of that branch is no use: AText is not in it. }
procedure TPlugin.Log(const AText, ATail: string);  // HIT
begin
  Inc(FCount);
  {$IFDEF OTHER_BUILD}
  Writeln(ATail); // AText
  {$ENDIF}
end;

end.

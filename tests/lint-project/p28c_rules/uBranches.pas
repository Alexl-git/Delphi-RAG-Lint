unit uBranches;

interface

type
  TKind = (kiText, kiWide, kiDate, kiTime, kiBlob, kiNone);

function NameOf(AKind: TKind): string;
procedure Visit(AKind: TKind; var ACount: Integer);

implementation

function NameOf(AKind: TKind): string;
begin
  case AKind of
    kiText: Result := 'text';
    {$IFDEF UNICODE}
    kiWide: Result := 'text';
    {$ENDIF}
    kiDate: Result := 'moment';
    kiTime: Result := 'moment'; // HIT
  else
    Result := '';
  end;
end;

procedure Visit(AKind: TKind; var ACount: Integer);
begin
  case AKind of
    kiText: Inc(ACount);
    kiBlob: begin end;
    kiNone: begin end;
  end;
end;

end.
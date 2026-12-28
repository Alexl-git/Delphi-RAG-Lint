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
    kiText: begin Result := 'text'; Exit; end;
    {$IFDEF UNICODE}
    kiWide: begin Result := 'text'; Exit; end;
    {$ENDIF}
    kiDate: begin Result := 'moment'; Exit; end;
    kiTime: begin Result := 'moment'; Exit; end; // HIT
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
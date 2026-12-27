unit uIntfOk;

interface

type
  IPart = interface
    procedure Go;
    function Ready: Boolean;
  end;

  TPart = class(TInterfacedObject, IPart)
    procedure Go;
    function Ready: Boolean;
  end;

procedure Guarded(AFlag: Boolean);
procedure EveryWay(AFlag: Boolean);
procedure OneOfTwo(AOn, ADeep: Boolean);
procedure Negated(AFlag: Boolean);

implementation

procedure TPart.Go;
begin
  Writeln('go');
end;

function TPart.Ready: Boolean;
begin
  Result := True;
end;

function Find(AKind: Integer): IPart;
begin
  if AKind > 0 then Result := TPart.Create else Result := nil;
end;

procedure Guarded(AFlag: Boolean);
var
  S: IPart;
begin
  if Random(2) = 0 then S := TPart.Create;
  if AFlag and (S <> nil) and S.Ready then // OK not-assigned-interface
    S.Go; // OK not-assigned-interface
  if S = nil then
    Writeln('none')
  else
    S.Go; // OK not-assigned-interface
end;

procedure EveryWay(AFlag: Boolean);
var
  S: IPart;
begin
  if Random(2) = 0 then S := TPart.Create;
  if not Assigned(S) then
  begin
    if AFlag then
      S := TPart.Create
    else
      raise TObject.Create;
  end;
  S.Go; // OK not-assigned-interface
end;

procedure OneOfTwo(AOn, ADeep: Boolean);
var
  S: IPart;
begin
  if AOn then S := TPart.Create;
  if AOn then
    if ADeep then
      S.Go; // OK not-assigned-interface
end;

procedure Negated(AFlag: Boolean);
var
  S: IPart;
begin
  if Random(2) = 0 then S := TPart.Create;
  if (S = nil) or not AFlag then Exit;
  S.Go; // OK not-assigned-interface
end;

end.

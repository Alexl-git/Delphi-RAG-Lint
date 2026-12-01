unit uDeclHost;

interface

{$I Decl.inc}

function AfterDecl: Integer;

implementation

function AfterDecl: Integer;
begin
  Result := DeclConst;
end;

end.

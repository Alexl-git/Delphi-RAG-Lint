unit uBranch;

interface

type
  TMapReader = class
  private
    FBugName: string; // OK read-never-assigned
    FNoName: string; // HIT read-never-assigned
  public
    procedure Run(const ALine: string);
    function Names: string;
  end;

implementation

procedure TMapReader.Run(const ALine: string);
begin
  {$IFDEF P312_OLD_COMPILER}
  FBugName := ALine;
  {$ENDIF}
  Writeln(ALine);
end;

function TMapReader.Names: string;
begin
  Result := FBugName + FNoName;
end;

end.

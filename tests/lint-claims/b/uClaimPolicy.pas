unit uClaimPolicy;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes;

type
  TPolicy = class
  private
    FLegacyMode: Boolean;
    FKind: TSeekOrigin;
    FNames: TStringList;
  public
    procedure Run(pList: TList);
    property LegacyMode: Boolean read FLegacyMode write FLegacyMode;
  end;

const
  OLD_LIMIT = 5;
  NEW_LIMIT = 6;

implementation

uses
  Winapi.Windows,
  System.SysUtils;

procedure TPolicy.Run(pList: TList); //~N:forbidden-type
var
  Items: TThreadList; //~T:forbidden-type
  Total: Integer;
begin
  Items:= System.Classes.TThreadList.Create; //~V:forbidden-type
  Items.Free;
  Total:= OLD_LIMIT; //~T:forbidden-constant
  if Total > old_limit * 2 then //~V:forbidden-constant
    Inc(Total);
  Total:= Total + NEW_LIMIT; //~N:forbidden-constant
  FKind:= soEnd; //~T:forbidden-enum
  if FKind = TSeekOrigin.soEnd then //~G:forbidden-enum
    FKind:= soBeginning; //~N:forbidden-enum
  FLegacyMode:= True; //~T:forbidden-field
  Self.FLegacyMode:= Total > 1; //~V:forbidden-field
  FNames:= nil; //~N:forbidden-field
  LegacyMode:= False; //~T:forbidden-property
  Self.LegacyMode:= True; //~V:forbidden-property
  Sleep(10); //~T:forbidden-routine
  Winapi.Windows.Sleep(20); //~V:forbidden-routine
  System.SysUtils.Sleep(30); //~V:forbidden-routine
  FreeAndNil(FNames); //~N:forbidden-routine
end;

end.

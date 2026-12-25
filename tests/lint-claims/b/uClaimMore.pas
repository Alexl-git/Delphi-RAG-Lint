unit uClaimMore;

/// <summary>Claim fixtures: a second everyday variant for the cases of the other units. Marks: see README.md.</summary>

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  ITree<TNode: class> = interface //~V:generic-guid
    ['{0B6B1C0E-55D3-4B6E-9A51-0F0C6D6E7A11}']
    procedure Walk(pNode: TNode);
  end;

  Required = class(TCustomAttribute) //~V:attribute-name
  end;

  TStreamExtension = class helper for TStream //~V:helper-name
    function IsEmpty: Boolean;
  end;

  APICODES = (acFirst, acLast); //~N:enum-name

  TOldPoint = packed object //~V:object-type
    X, Y: Integer;
  end;

  TMore = class
  private
    FFirst: Integer;
  private //~V:double-visibility
    FLegacyMode: Boolean;
    FQueue: TThreadList; //~V:forbidden-type
  public
    procedure Run(pSize: NativeInt; pList: TStringList);
    procedure CreateGroup;
    procedure run_twice; //~V:routine-name
    property Last: Integer read FFirst;
    property LegacyMode: Boolean read FLegacyMode;
  end;

const
  FILE_LIMIT = 2147483647; //~V:digit-separator

procedure ManyDefaults(pA: string = ''; pB: Boolean = False; pC: Integer = 0; pD: Integer = 1; pE: Integer = 2); //~V:many-defaults
function MoreParams(const pA, pB, pC, pD, pE, pF, pG, pH, pI, pJ: string): string;

implementation

function TStreamExtension.IsEmpty: Boolean;
begin
  Result:= Size = 0;
end;

procedure ManyDefaults(pA: string; pB: Boolean; pC, pD, pE: Integer);
begin
  if pB then
    Writeln(pA, pC + pD + pE);
end;

function MoreParams(const pA, pB, pC, pD, pE, pF, pG, pH, pI, pJ: string): string; //~V:many-params
begin
  Result:= pA + pB + pC + pD + pE + pF + pG + pH + pI + pJ;
end;

procedure TMore.CreateGroup;
begin
  Inc(FFirst);
end;

procedure TMore.run_twice;
begin
  Inc(FFirst, Self.Last); //~N:forbidden-property
end;

procedure TMore.Run(pSize: NativeInt; pList: TStringList);
var
  itemIndex: Integer; //~V:local-name
  Jobs: TList<TProc>;
  Small: Integer; //~N:local-name
  EMSAPI: TMore;
begin
  FQueue:= nil;
  EMSAPI:= Self;
  EMSAPI.CreateGroup; //~N:missing-raise
  FLegacyMode:= not FLegacyMode; //~V:forbidden-field
  if Self.LegacyMode then //~V:forbidden-property
    Inc(FFirst, FILE_LIMIT); //~N:forbidden-constant
  itemIndex:= Integer(pSize) + 1; //~V:native-cast
  Small:= Integer(FFirst > 1); //~N:native-cast
  FFirst:= itemIndex + Small; 	//~V:trailing-space
	 FFirst:= FFirst + 1; //~V:tab-char
  Jobs:= TList<TProc>.Create;
  try
    for var Row: Integer:= 0 to pList.Count - 1 do
    begin
      var Total: Integer:= Row * 2; //~V:captured-inline
      Jobs.Add(procedure begin Inc(FFirst, Total); end);
    end;
  finally
    Jobs.Free;
  end;
end;

end.
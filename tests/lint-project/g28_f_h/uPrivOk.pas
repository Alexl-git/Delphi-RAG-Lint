unit uPrivOk;

interface

uses
  System.Classes;

type
  TSite = class(TInterfacedObject, IElsewhere)
  private
    procedure SaveObject; // OK unused-private-member
  end;

  TNamesOnly = class
  private
    FOwner: TObject; // OK unused-private-member
  public
    Count: Integer;
  end;

  TReader = class
  private
    FOther: TSite;
    FHandle: Integer;
    function GetSite: Integer;
    function GetHandle: Integer;
    procedure Needed;
    procedure Make;
    function Info(ACreate: Boolean): Integer;
    function ErrorOf: Integer;
    function GetFailed: Boolean;
  public
    property Site: Integer read GetSite; // OK property-getter-with-effect
    property Handle: Integer read GetHandle; // OK property-getter-with-effect
    property Failed: Boolean read GetFailed; // OK property-getter-with-effect
  end;

procedure Show(AItem: TObject);

implementation

procedure TSite.SaveObject;
begin
  Writeln('saved');
end;

function TReader.GetSite: Integer;
begin
  Result := FOther.RefCount;
end;

function TReader.Info(ACreate: Boolean): Integer;
begin
  Result := FHandle;
  if ACreate then FHandle := 1;
end;

function TReader.ErrorOf: Integer;
begin
  Result := Info(False);
end;

function TReader.GetFailed: Boolean;
begin
  Result := ErrorOf <> 0;
end;

procedure TReader.Make;
begin
  FHandle := Random(9);
end;

procedure TReader.Needed;
begin
  if FHandle = 0 then Make;
end;

function TReader.GetHandle: Integer;
begin
  Needed;
  Result := FHandle;
end;

procedure Show(AItem: TObject);
begin
  Writeln(TNamesOnly(AItem).Count);
end;

end.

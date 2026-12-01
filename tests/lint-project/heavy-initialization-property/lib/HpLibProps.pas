unit HpLibProps;

{ Library fixture for heavy-initialization (1.62 INITLIB): a library class whose property SETTER reaches the
  registry. A project that assigns the property calls the setter, but the index keeps a property access as a
  member-access ref bound to the PROPERTY (refs.external_target), with no call edge to the accessor. }

interface

type
  THpSettings = class
  private
    FName: string;
    FMode: Integer;
    function GetName: string;
    procedure SetName(const AValue: string);
    procedure SetQuiet(const AValue: string);
    procedure SetMode(AValue: Integer);
  public
    { A method of this class named like the RTL file routine Reset: not file I/O. }
    procedure Reset;
    { Setter reaches the registry; getter is quiet. }
    property Name: string read GetName write SetName;
    { Setter is quiet. }
    property Quiet: string read FName write SetQuiet;
    { Field accessors: no routine runs. }
    property Direct: string read FName write FName;
    { Setter calls the class's own Reset. }
    property Mode: Integer read FMode write SetMode;
  end;

implementation

uses
  HpLibUnit;

function THpSettings.GetName: string;
begin
  Result:= FName;
end;

procedure THpSettings.SetName(const AValue: string);
begin
  HpLibSaveSettings;
  FName:= AValue;
end;

procedure THpSettings.SetQuiet(const AValue: string);
begin
  FName:= AValue;
end;

procedure THpSettings.Reset;
begin
  FMode:= 0;
end;

procedure THpSettings.SetMode(AValue: Integer);
begin
  Reset;
  FMode:= AValue;
end;

end.

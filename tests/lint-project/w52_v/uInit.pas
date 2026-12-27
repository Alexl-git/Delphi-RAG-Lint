unit uInit;

interface

uses
  System.Classes;

type
  { the only way to make it is Init }
  TBase = class
  protected
    FList: TStringList;
  public
    constructor Init;
    destructor Destroy; override;
  end;

  THeir = class(TBase)
  public
    constructor Create;
  end;

  { Create and Open: two ways, Create is enough }
  TFile2 = class
  protected
    FName: string;
    FOpen: Boolean;
  public
    constructor Create;
    constructor Open(const AName: string);
  end;

  TFile3 = class(TFile2)
  public
    constructor Make;
  end;

  TPlain = class
  public
    Name: string;
  end;

  TOfPlain = class(TPlain)
  public
    constructor Create;
  end;

  { Attach puts the object around a handle somebody has }
  THolder = class
  protected
    FHandle: THandle;
  public
    constructor Attach(AHandle: THandle);
  end;

  TMaker = class(THolder)
  public
    constructor Create;
  end;

implementation

constructor TBase.Init;
begin
  inherited Create;
  FList:= TStringList.Create;
end;

destructor TBase.Destroy;
begin
  FList.Free;
  inherited;
end;

constructor THeir.Create; // HIT missing-inherited-ctor
begin
  FList.Add('a');
end;

constructor TFile2.Create;
begin
end;

constructor TFile2.Open(const AName: string);
begin
  inherited Create;
  FName:= AName;
  FOpen:= True;
end;

constructor TFile3.Make; // OK missing-inherited-ctor
begin
  FName:= 'x';
end;

constructor TOfPlain.Create; // OK missing-inherited-ctor
begin
  Name:= 'x';
end;

constructor THolder.Attach(AHandle: THandle);
begin
  inherited Create;
  FHandle:= AHandle;
end;

constructor TMaker.Create; // OK missing-inherited-ctor
begin
  FHandle:= 5;
end;

end.

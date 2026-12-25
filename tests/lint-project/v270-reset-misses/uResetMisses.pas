unit uResetMisses;

{ reset-misses-field: // HIT marks the body headers the rule must report; every other reset is a control. }

interface

uses
  System.Classes;

type
  TKind = (kdNone, kdOne);

  { FName is set by its property and stays after Initialize }
  TMissesOne = class
  private
    FId: Integer;
    FName: string;
    FStart: TDateTime;
    FEnd: TDateTime;
    procedure SetName(const AValue: string);
  public
    procedure Initialize;
    property Id: Integer read FId write FId;
    property Name: string read FName write SetName;
  end;

  { the property writes the field itself }
  TMissesByProperty = class
  private
    FA, FB, FC: Integer;
    FD: TKind;
  public
    procedure Clear;
    property D: TKind read FD write FD;
  end;

  TMissesRecord = record
    A, B, C, D: Integer;
    procedure Reset;
    procedure Change;
  end;

  TComplete = class
  private
    FA, FB, FC, FD: Integer;
  public
    procedure Clear;
    procedure Change;
  end;

  { FD is set by a routine the reset calls, FE by the override of the virtual one the ancestor calls }
  TBaseReset = class
  protected
    procedure DoClear; virtual;
  public
    procedure Clear; virtual;
  end;

  TByCallee = class(TBaseReset)
  private
    FA, FB, FC, FD, FE: Integer;
    procedure ClearRest;
  protected
    procedure DoClear; override;
  public
    procedure Clear; override;
    procedure Change;
  end;

  { FList, FCallback, FOwner, FRefCount, FUpdateCount are not state a reset empties }
  TKeepsServices = class
  private
    FA, FB, FC: Integer;
    FList: TStringList;
    FHolder: IInterface;
    FCallback: TNotifyEvent;
    FRefCount: Integer;
    FUpdateCount: Integer;
  public
    procedure Clear;
    procedure Attach(AList: TStringList; const AHolder: IInterface; ACallback: TNotifyEvent);
  end;

  { FCapacity is fixed by the constructor }
  TFixedAtBirth = class
  private
    FA, FB, FC, FCapacity: Integer;
  public
    constructor Create(ACapacity: Integer);
    procedure Clear;
    property Capacity: Integer read FCapacity;
  end;

  { the comment in Clear answers for FD }
  TSaysSo = class
  private
    FA, FB, FC, FD: Integer;
  public
    procedure Clear;
    procedure Change;
  end;

  { this Initialize loads data and calls routines: it is no reset }
  TLoads = class
  private
    FA, FB, FC, FD: Integer;
  public
    procedure Initialize;
    procedure Change;
  end;

  { sets the whole record }
  TWhole = record
    A, B, C, D: Integer;
    procedure Reset;
    procedure Change;
  end;

  { only the constructor calls it: a new object has no old value }
  TAtBirth = class
  private
    FA, FB, FC, FD: Integer;
  public
    constructor Create;
    procedure Initialize;
    procedure Change;
  end;

  { the caller sees the interface; Clear runs on used objects }
  IClearing = interface
    ['{5B8A3E0C-0B75-4C39-8C4D-6A0F7C1B9E21}']
    procedure Clear;
  end;

  TThroughInterface = class(TInterfacedObject, IClearing)
  private
    FA, FB, FC, FD: Integer;
  public
    procedure Clear;
    procedure Change;
  end;

  { two of six: not "most" }
  TFew = class
  private
    FA, FB, FC, FD, FE, FF: Integer;
  public
    procedure Clear;
    procedure Change;
  end;

procedure RunAll(AOne: TMissesOne; ATwo: TMissesByProperty; var AThree: TMissesRecord; AFour: TByCallee; AFive: TKeepsServices;
  ASix: TFixedAtBirth; ASeven: TSaysSo; AEight: TLoads; var ANine: TWhole; ATen: TFew; const AEleven: IClearing; ATwelve: TComplete);

implementation

procedure RunAll(AOne: TMissesOne; ATwo: TMissesByProperty; var AThree: TMissesRecord; AFour: TByCallee; AFive: TKeepsServices;
  ASix: TFixedAtBirth; ASeven: TSaysSo; AEight: TLoads; var ANine: TWhole; ATen: TFew; const AEleven: IClearing; ATwelve: TComplete);
begin
  AOne.Initialize;
  ATwo.Clear;
  AThree.Reset;
  AFour.Clear;
  AFive.Clear;
  ASix.Clear;
  ASeven.Clear;
  AEight.Initialize;
  ANine.Reset;
  ATen.Clear;
  AEleven.Clear;
  ATwelve.Clear;
end;

constructor TAtBirth.Create;
begin
  inherited Create;
  Initialize;
end;

procedure TAtBirth.Initialize;
begin
  FA:= 1;
  FB:= 1;
  FC:= 1;
end;

procedure TAtBirth.Change;
begin
  FD:= 1;
end;

procedure TThroughInterface.Clear;  // HIT
begin
  FA:= 0;
  FB:= 0;
  FC:= 0;
end;

procedure TThroughInterface.Change;
begin
  FD:= 1;
end;

procedure TMissesOne.SetName(const AValue: string);
begin
  FName:= AValue;
end;

procedure TMissesOne.Initialize;    // HIT
begin
  FId:= 0;
  FStart:= 0;
  FEnd:= 0;
end;

procedure TMissesByProperty.Clear;  // HIT
begin
  FA:= 0;
  FB:= -1;
  FC:= MaxInt;
end;

procedure TMissesRecord.Reset;      // HIT
begin
  A:= 0;
  B:= 0;
  C:= 0;
end;

procedure TMissesRecord.Change;
begin
  D:= 1;
end;

procedure TComplete.Clear;
begin
  FA:= 0;
  FB:= 0;
  FC:= 0;
  FD:= 0;
end;

procedure TComplete.Change;
begin
  FD:= 1;
end;

procedure TBaseReset.DoClear;
begin
end;

procedure TBaseReset.Clear;
begin
  DoClear;
end;

procedure TByCallee.ClearRest;
begin
  FD:= 0;
end;

procedure TByCallee.DoClear;
begin
  FE:= 0;
end;

procedure TByCallee.Clear;
begin
  inherited Clear;
  FA:= 0;
  FB:= 0;
  FC:= 0;
  FA:= 0;
  ClearRest;
end;

procedure TByCallee.Change;
begin
  FD:= 1;
  FE:= 1;
end;

procedure TKeepsServices.Clear;
begin
  FA:= 0;
  FB:= 0;
  FC:= 0;
end;

procedure TKeepsServices.Attach(AList: TStringList; const AHolder: IInterface; ACallback: TNotifyEvent);
begin
  FList:= AList;
  FHolder:= AHolder;
  FCallback:= ACallback;
  Inc(FRefCount);
  Inc(FUpdateCount);
end;

constructor TFixedAtBirth.Create(ACapacity: Integer);
begin
  inherited Create;
  FCapacity:= ACapacity;
end;

procedure TFixedAtBirth.Clear;
begin
  FA:= 0;
  FB:= 0;
  FC:= 0;
end;

procedure TSaysSo.Clear;
begin
  FA:= 0;
  FB:= 0;
  FC:= 0;
  { FD stays: it is the setting, not the content }
end;

procedure TSaysSo.Change;
begin
  FD:= 1;
end;

procedure TLoads.Initialize;
begin
  FA:= ParamCount;
  FB:= Length(ParamStr(1));
  FC:= Random(10);
  Writeln(FA);
end;

procedure TLoads.Change;
begin
  FD:= 1;
end;

procedure TWhole.Reset;
begin
  Self:= Default(TWhole);
  A:= 1;
  B:= 1;
  C:= 1;
end;

procedure TWhole.Change;
begin
  D:= 1;
end;

procedure TFew.Clear;
begin
  FA:= 0;
  FB:= 0;
end;

procedure TFew.Change;
begin
  FC:= 1;
  FD:= 1;
  FE:= 1;
  FF:= 1;
end;

end.

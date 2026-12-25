unit uClaimObjects;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  System.SysUtils;

type
  IWorker = interface
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E31}']
    procedure Work;
  end;

  INoGuid = interface //~T:interface-guid
    procedure Work;
  end;

  INoGuidChild = interface(IWorker) //~V:interface-guid
    procedure More;
  end;

  INoGuidEmpty = interface(IInterface) end; //~V:interface-guid

  IWithGuid = interface //~N:interface-guid
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E32}']
    procedure Work;
  end;

  IStore<T> = interface //~T:generic-guid
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E33}'] 
    function Get: T;
  end;

  IPair<TKey, TItem> = interface(IWorker) //~V:generic-guid
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E34}'] 
    function Find(const pKey: TKey): TItem;
  end;

  IPlainStore<T> = interface //~N:generic-guid
    function Get: T;
  end;

  ITwinOne = interface
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E40}']
    procedure One;
  end;

  ITwinTwo = interface
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E40}'] //~T:twin-guid
    procedure Two;
  end;

  ITwinLower = interface
    ['{0b0f3c52-6b9c-4c3e-9d5f-0a5b7c1d2e40}'] //~V:twin-guid
    procedure Three;
  end;

  ITwinOther = interface
    ['{0B0F3C52-6B9C-4C3E-9D5F-0A5B7C1D2E41}'] //~N:twin-guid
    procedure Four;
  end;

  TWorker = class(TInterfacedObject, IWorker)
  public
    procedure Work;
    procedure Stop;
  end;

  TBase = class
  public
    procedure Go; virtual;
  end;

  TLeft = class(TBase)
  private
    FLeft: Integer;
  public
    procedure Left;
  end;

  TRight = class(TBase)
  private
    FRight: string;
  public
    procedure Right;
  end;

  THost = class
  private
    FWorker: TWorker;
    FStream: TStream;
  public
    procedure Use(const pWorker: IWorker);
    procedure Pass(pWorker: TWorker);
    procedure Fresh;
    procedure Frees(pList: TStringList; pItem: TObject);
    procedure CastFrees(pItem: TObject; pData: Pointer);
    procedure InTry(const pFile: string);
    procedure InTryTwo;
    procedure BeforeTry;
    procedure Withs(pList: TStringList; pComp: TComponent);
    procedure Unrelated(pLeft: TLeft; pBase: TBase; pList: TStringList);
    procedure Raises(pCount: Integer);
    procedure Nested(pCount: Integer);
    procedure Lonely;
    procedure Loops(pList: TStringList);
  end;

  TNoParent = class
  public
    procedure Alone;
    procedure AloneNamed;
    procedure Fine; virtual;
  end;

  TParented = class(TNoParent)
  public
    procedure Other;
    procedure Fine; override;
  end;

procedure UseWorker(const pWorker: IWorker);

implementation

uses
  Winapi.Windows,
  System.Threading;

procedure UseWorker(const pWorker: IWorker);
begin
  pWorker.Work;
end;

procedure TWorker.Work;
begin
  Stop;
end;

procedure TWorker.Stop;
begin
  Sleep(1);
end;

procedure TBase.Go;
begin
  Sleep(1);
end;

procedure TLeft.Left;
begin
  Inc(FLeft);
  Go;
end;

procedure TRight.Right;
begin
  FRight:= 'r';
  Go;
end;

procedure THost.Use(const pWorker: IWorker);
begin
  pWorker.Work;
end;

procedure THost.Pass(pWorker: TWorker);
var
  Local: TWorker;
  Safe: IWorker;
begin
  Local:= TWorker.Create;
  UseWorker(Local); //~T*:object-as-interface
  Local.Stop;
  Use(pWorker); //~V*:object-as-interface
  pWorker.Stop;
  Self.Use(FWorker); //~G:object-as-interface
  Safe:= TWorker.Create;
  UseWorker(Safe); //~N:object-as-interface
end;

procedure THost.Fresh;
var
  Safe: IWorker;
begin
  UseWorker(TWorker.Create); //~T*:fresh-argument
  Use(TWorker.Create); //~V*:fresh-argument
  Self.Use(TWorker.Create()); //~V*:fresh-argument
  Safe:= TWorker.Create;
  UseWorker(Safe); //~N:fresh-argument
end;

procedure THost.Frees(pList: TStringList; pItem: TObject);
begin
  if Assigned(pList) then //~T:assigned-free
    pList.Free;
  if Assigned(FStream) then //~V:assigned-free
    FreeAndNil(FStream);
  if pItem <> nil then //~V:assigned-free
    pItem.Free;
  if Assigned(FWorker) then //~V:assigned-free
  begin
    FWorker.Free;
  end;
  if Assigned(pList) then //~N:assigned-free
    pItem.Free;
end;

procedure THost.CastFrees(pItem: TObject; pData: Pointer);
begin
  TStringList(pItem).Free; //~T:cast-free
  (pItem as TStringList).Free; //~V:cast-free
  TWorker(FWorker).Free; //~V*:cast-free
  FreeAndNil(TStringList(FStream)); //~V*:cast-free
  pItem.Free; //~N:cast-free
  TObject(pData).Free; //~N:cast-free
end;

procedure THost.InTry(const pFile: string);
var
  List: TStringList;
begin
  try
    List:= TStringList.Create; //~T:create-in-try
    List.LoadFromFile(pFile);
  finally
    List.Free;
  end;
  try
    Sleep(1);
    List:= TStringList.Create; //~G:create-in-try
    List.LoadFromFile(pFile);
  finally
    List.Free;
  end;
end;

procedure THost.InTryTwo;
var
  First, Second: TStringList;
begin
  First:= TStringList.Create;
  try
    Second:= TStringList.Create; //~V:create-in-try
    Second.Add('x');
    First.Assign(Second);
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure THost.BeforeTry;
var
  List, Later: TStringList;
begin
  List:= TStringList.Create; //~N:create-in-try
  try
    List.Add('x');
  finally
    List.Free;
  end;
  Later:= nil;
  try
    Later:= TStringList.Create; //~N:create-in-try
    Later.Add('x');
  finally
    Later.Free;
  end;
end;

procedure THost.Withs(pList: TStringList; pComp: TComponent);
begin
  with pList do //~T:nested-with
    with pComp do
      Add(Name);
  with pList, pComp do //~G:nested-with
    Add(Name);
  with pList do
  begin
    Clear;
    if Count = 0 then
      with pComp do //~V:nested-with
        Tag:= 1;
  end;
  with pList do //~N:nested-with
    Add('x');
end;

procedure THost.Unrelated(pLeft: TLeft; pBase: TBase; pList: TStringList);
var
  Other: TRight;
begin
  Other:= TRight(pLeft); //~T:unrelated-cast
  Other.Right;
  TLeft(pList).Left; //~V#:unrelated-cast
  TStringList(FWorker).Clear; //~V#:unrelated-cast
  TRight(pBase).Right; //~N:unrelated-cast
  TBase(pLeft).Go; //~N:unrelated-cast
end;

procedure THost.Raises(pCount: Integer);
begin
  if pCount = 1 then
    raise Exception.Create('one'); //~T:raise-raw
  if pCount = 2 then
    raise Exception.CreateFmt('no %d', [pCount]); //~V:raise-raw
  if pCount = 3 then
    raise System.SysUtils.Exception.Create('three'); //~V:raise-raw
  raise EArgumentException.Create('four'); //~N:raise-raw
end;

function GlobalCallback(pHandle: HWND; pParam: LPARAM): BOOL; stdcall;
begin
  Result:= pHandle <> 0;
end;

procedure THost.Nested(pCount: Integer);

  function Callback(pHandle: HWND; pParam: LPARAM): BOOL; stdcall;
  begin
    Result:= pCount > 0;
  end;

var
  Address: Pointer;
begin
  EnumWindows(@Callback, 0); //~T:nested-address
  Address:= @Callback; //~V:nested-address
  Address:= Addr(Callback); //~V:nested-address
  EnumChildWindows(HWND(Address), @Callback, LPARAM(Self)); //~V:nested-address
  EnumWindows(@GlobalCallback, 0); //~N:nested-address
end;

procedure THost.Lonely;
begin
  asm //~T:inline-asm
    nop
  end;
end;

procedure AsmBody;
asm //~V:inline-asm
  nop
end;

procedure NoAsm; //~N:inline-asm
begin
  Sleep(1);
end;

procedure THost.Loops(pList: TStringList);
begin
  for var I: Integer:= 0 to pList.Count - 1 do
  begin
    var Line: string:= pList[I]; //~T:captured-inline
    TTask.Run(procedure
      begin
        OutputDebugString(PChar(Line));
      end);
  end;
  for var Item: string in pList do
  begin
    var Copy: string:= Item; //~V:captured-inline
    TThread.Queue(nil, procedure begin OutputDebugString(PChar(Copy)); end);
  end;
  for var Item: string in pList do
  begin
    var Plain: string:= Item; //~N:captured-inline
    OutputDebugString(PChar(Plain));
  end;
end;

procedure TNoParent.Alone;
begin
  inherited; //~T:inherited-nothing
  Sleep(1);
end;

procedure TNoParent.AloneNamed;
begin
  Sleep(1);
  if GetTickCount > 5 then
    inherited; //~G:inherited-nothing
end;

procedure TNoParent.Fine;
begin
  Sleep(2);
end;

procedure TParented.Other;
begin
  Sleep(1);
  inherited; //~V:inherited-nothing
end;

procedure TParented.Fine;
begin
  inherited; //~N:inherited-nothing
  Sleep(2);
end;

initialization
  AsmBody;
  NoAsm;

end.

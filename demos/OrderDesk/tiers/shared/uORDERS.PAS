unit uORDERS;

interface

uses
  System.Classes,
  uMicObjectBase,
  iORDERS,
  uMicBinaryStream;

{$M+}

type
  /// <summary>One row of table ORDERS: the stored columns and their stream form.</summary>
 [ComponentPlatformsAttribute(pidWin32 or pidWin64)]
  TmcORDERS = class(TMicObjectBase<ImcORDERS>, ImcORDERS)
  private
{$REGION 'DB-RAD 1 hash=06c1cb6a0bbfed51'}
    fCUSTOMER_ID              : integer   ;
    fORDER_DATE               : TDateTime ;
    fORDER_ID                 : integer   ;
    fPAID                     : Boolean   ;
{$ENDREGION 'DB-RAD 1'}
{$REGION 'DB-RAD 1A hash=3dcb76e2a23ce5c2'}
    function GetCUSTOMER_ID              : integer;
    procedure SetCUSTOMER_ID(const Value: integer);
    function GetORDER_DATE               : TDateTime;
    procedure SetORDER_DATE(const Value: TDateTime);
    function GetORDER_ID                 : integer;
    procedure SetORDER_ID(const Value: integer);
    function GetPAID                     : Boolean;
    procedure SetPAID(const Value: Boolean);
{$ENDREGION 'DB-RAD 1A'}
  protected

     procedure AssignTo(pDest: TPersistent); override;
{$REGION 'DB-RAD 18 hash=fc6bf2c66e1fd308'}
     procedure BinWrite(AWriter: TMicBinaryWriter); override;
     procedure BinRead(AReader: TMicBinaryReader); override;
{$ENDREGION 'DB-RAD 18'}
  public
     constructor Create(Owner: TComponent); override;
  published
{$REGION 'DB-RAD 12 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 12'}
     destructor Destroy; override;
    /// <summary>Copies every column when the argument is a row of the same class; any other argument goes to the inherited Assign.</summary>
    /// <param name="pSource">The object to copy from.</param>
     procedure Assign(pSource: TPersistent); overload; override;
     procedure Initialize; override;
    /// <summary>Class name of this row object.</summary>
    /// <returns>The name.</returns>
     function __GetClassName:string;
  public
    /// <summary>Copies every column of the given row into this one; an owned list or stream is copied by content.</summary>
    /// <param name="Value">The row to copy from; must not be nil.</param>
     procedure Assign(const Value: ImcORDERS); reintroduce; overload;
  published

{$REGION 'DB-RAD 2 hash=4d0b5b14aea15491'}
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.CUSTOMER_ID.
/// </summary>
{$ENDREGION}
    property CUSTOMER_ID              : integer read GetCUSTOMER_ID write SetCUSTOMER_ID;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.ORDER_DATE.
/// </summary>
{$ENDREGION}
    property ORDER_DATE               : TDateTime read GetORDER_DATE write SetORDER_DATE;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.ORDER_ID, part of the primary key.
/// </summary>
{$ENDREGION}
    property ORDER_ID                 : integer read GetORDER_ID write SetORDER_ID;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.PAID.
/// </summary>
{$ENDREGION}
    property PAID                     : Boolean read GetPAID write SetPAID;
{$ENDREGION 'DB-RAD 2'}
  end;

implementation

uses
  System.SysUtils;




{$REGION 'DB-RAD 7 hash=9f955fb4ee7f4a18'}
function TmcORDERS.GetCUSTOMER_ID: integer;
begin
  result:= fCUSTOMER_ID;
end;

procedure TmcORDERS.SetCUSTOMER_ID(const Value: integer);
begin
  fCUSTOMER_ID:= Value;
  FModified:= True;
end;

function TmcORDERS.GetORDER_DATE: TDateTime;
begin
  result:= fORDER_DATE;
end;

procedure TmcORDERS.SetORDER_DATE(const Value: TDateTime);
begin
  fORDER_DATE:= Value;
  FModified:= True;
end;

function TmcORDERS.GetORDER_ID: integer;
begin
  result:= fORDER_ID;
end;

procedure TmcORDERS.SetORDER_ID(const Value: integer);
begin
  fORDER_ID:= Value;
  FModified:= True;
end;

function TmcORDERS.GetPAID: Boolean;
begin
  result:= fPAID;
end;

procedure TmcORDERS.SetPAID(const Value: Boolean);
begin
  fPAID:= Value;
  FModified:= True;
end;

{$ENDREGION 'DB-RAD 7'}

procedure TmcORDERS.AssignTo(pDest: TPersistent);
begin
  if pDest is not TmcORDERS then
    inherited
  else
  begin
{$REGION 'DB-RAD 6 hash=d2b03d03e8a388c2'}
      var LDest: TmcORDERS:= TmcORDERS(pDest);
      LDest.CUSTOMER_ID              := Self.fCUSTOMER_ID              ;
      LDest.ORDER_DATE               := Self.fORDER_DATE               ;
      LDest.ORDER_ID                 := Self.fORDER_ID                 ;
      LDest.PAID                     := Self.fPAID                     ;
{$ENDREGION 'DB-RAD 6'}
    end;

end;

{$REGION 'DB-RAD 19 hash=b10dbe9a850bcff1'}
procedure TmcORDERS.BinWrite(AWriter: TMicBinaryWriter);
begin
  AWriter.Write(fCUSTOMER_ID);
  AWriter.Write(Double(fORDER_DATE));
  AWriter.Write(fORDER_ID);
  AWriter.Write(fPAID);
end;

procedure TmcORDERS.BinRead(AReader: TMicBinaryReader);
begin
  fCUSTOMER_ID:= AReader.ReadInt32;
  fORDER_DATE := AReader.ReadDouble;
  fORDER_ID   := AReader.ReadInt32;
  fPAID       := AReader.ReadBoolean;
end;
{$ENDREGION 'DB-RAD 19'}

constructor TmcORDERS.Create(Owner: TComponent);
begin
  inherited Create(Owner);
{$REGION 'DB-RAD 14 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 14'}
end;

destructor TmcORDERS.Destroy;
begin
{$REGION 'DB-RAD 15 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 15'}
  inherited Destroy;
end;

procedure TmcORDERS.Assign(pSource: TPersistent);
begin
  if pSource is not TmcORDERS then
    inherited
  else
  begin
{$REGION 'DB-RAD 4 hash=cacb3fd264dbf38a'}
      var LSource: TmcORDERS:= TmcORDERS(pSource);
      Self.fCUSTOMER_ID              := LSource.CUSTOMER_ID              ;
      Self.fORDER_DATE               := LSource.ORDER_DATE               ;
      Self.fORDER_ID                 := LSource.ORDER_ID                 ;
      Self.fPAID                     := LSource.PAID                     ;
{$ENDREGION 'DB-RAD 4'}
    end;

end;

procedure TmcORDERS.Initialize;
begin
{$REGION 'DB-RAD 3 hash=baecc9e73c4136aa'}
    fCUSTOMER_ID              := 0;
    fORDER_DATE               := 0;
    fORDER_ID                 := 0;
    fPAID                     := FALSE;
{$ENDREGION 'DB-RAD 3'}

end;

function TmcORDERS.__GetClassName: string;
begin
  result:= 'TmcORDERS';
end;




procedure TmcORDERS.Assign(const Value: ImcORDERS);
begin
{$REGION 'DB-RAD 5 hash=6186ef94c9aedcaf'}
    if not Assigned(Value) then
      raise EConvertError.Create('TmcORDERS.Assign: the source row is nil');
    fCUSTOMER_ID              := Value.CUSTOMER_ID              ;
    fORDER_DATE               := Value.ORDER_DATE               ;
    fORDER_ID                 := Value.ORDER_ID                 ;
    fPAID                     := Value.PAID                     ;
{$ENDREGION 'DB-RAD 5'}

end;

end.

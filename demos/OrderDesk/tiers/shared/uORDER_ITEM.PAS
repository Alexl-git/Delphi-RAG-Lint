unit uORDER_ITEM;

interface

uses
  System.Classes,
  uMicObjectBase,
  iORDER_ITEM,
  Data.FmtBcd,
  uMicBinaryStream;

{$M+}

type
  /// <summary>One row of table ORDER_ITEM: the stored columns and their stream form.</summary>
 [ComponentPlatformsAttribute(pidWin32 or pidWin64)]
  TmcORDER_ITEM = class(TMicObjectBase<ImcORDER_ITEM>, ImcORDER_ITEM)
  private
{$REGION 'DB-RAD 1 hash=b9bb86a168e05a54'}
    fITEM_NO                  : integer   ;
    fORDER_ID                 : integer   ;
    fPRICE                    : TBCD      ;
    fPRODUCT                  : string    ;
    fQUANTITY                 : integer   ;
{$ENDREGION 'DB-RAD 1'}
{$REGION 'DB-RAD 1A hash=35c8577a39386a56'}
    function GetITEM_NO                  : integer;
    procedure SetITEM_NO(const Value: integer);
    function GetORDER_ID                 : integer;
    procedure SetORDER_ID(const Value: integer);
    function GetPRICE                    : TBCD;
    procedure SetPRICE(const Value: TBCD);
    function GetPRODUCT                  : string;
    procedure SetPRODUCT(const Value: string);
    function GetQUANTITY                 : integer;
    procedure SetQUANTITY(const Value: integer);
{$ENDREGION 'DB-RAD 1A'}
  protected

     procedure AssignTo(pDest: TPersistent); override;
{$REGION 'DB-RAD 16 hash=8169bd1726a8861e'}
     procedure DefineProperties(pFiler: TFiler); override;
     procedure ReadPRICEData(pStream: TStream);
     procedure WritePRICEData(pStream: TStream);
{$ENDREGION 'DB-RAD 16'}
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
     procedure Assign(const Value: ImcORDER_ITEM); reintroduce; overload;
  published

{$REGION 'DB-RAD 2 hash=16c25c7aedf4a86e'}
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.ITEM_NO, part of the primary key.
/// </summary>
{$ENDREGION}
    property ITEM_NO                  : integer read GetITEM_NO write SetITEM_NO;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.ORDER_ID, part of the primary key.
/// </summary>
{$ENDREGION}
    property ORDER_ID                 : integer read GetORDER_ID write SetORDER_ID;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.PRICE.
/// </summary>
{$ENDREGION}
    property PRICE                    : TBCD read GetPRICE write SetPRICE;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.PRODUCT.
/// </summary>
{$ENDREGION}
    property PRODUCT                  : string read GetPRODUCT write SetPRODUCT;
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.QUANTITY.
/// </summary>
{$ENDREGION}
    property QUANTITY                 : integer read GetQUANTITY write SetQUANTITY;
{$ENDREGION 'DB-RAD 2'}
  end;

implementation

uses
  System.SysUtils;




{$REGION 'DB-RAD 7 hash=2cc3e2594b2fd3de'}
function TmcORDER_ITEM.GetITEM_NO: integer;
begin
  result:= fITEM_NO;
end;

procedure TmcORDER_ITEM.SetITEM_NO(const Value: integer);
begin
  fITEM_NO:= Value;
  FModified:= True;
end;

function TmcORDER_ITEM.GetORDER_ID: integer;
begin
  result:= fORDER_ID;
end;

procedure TmcORDER_ITEM.SetORDER_ID(const Value: integer);
begin
  fORDER_ID:= Value;
  FModified:= True;
end;

function TmcORDER_ITEM.GetPRICE: TBCD;
begin
  result:= fPRICE;
end;

procedure TmcORDER_ITEM.SetPRICE(const Value: TBCD);
begin
  fPRICE:= Value;
  FModified:= True;
end;

function TmcORDER_ITEM.GetPRODUCT: string;
begin
  result:= fPRODUCT;
end;

procedure TmcORDER_ITEM.SetPRODUCT(const Value: string);
begin
  fPRODUCT:= Value;
  FModified:= True;
end;

function TmcORDER_ITEM.GetQUANTITY: integer;
begin
  result:= fQUANTITY;
end;

procedure TmcORDER_ITEM.SetQUANTITY(const Value: integer);
begin
  fQUANTITY:= Value;
  FModified:= True;
end;

{$ENDREGION 'DB-RAD 7'}

procedure TmcORDER_ITEM.AssignTo(pDest: TPersistent);
begin
  if pDest is not TmcORDER_ITEM then
    inherited
  else
  begin
{$REGION 'DB-RAD 6 hash=22de2b2973c55312'}
      var LDest: TmcORDER_ITEM:= TmcORDER_ITEM(pDest);
      LDest.ITEM_NO                  := Self.fITEM_NO                  ;
      LDest.ORDER_ID                 := Self.fORDER_ID                 ;
      LDest.PRICE                    := Self.fPRICE                    ;
      LDest.PRODUCT                  := Self.fPRODUCT                  ;
      LDest.QUANTITY                 := Self.fQUANTITY                 ;
{$ENDREGION 'DB-RAD 6'}
    end;

end;

{$REGION 'DB-RAD 17 hash=684a33c0988195c1'}
procedure TmcORDER_ITEM.DefineProperties(pFiler: TFiler);
begin
  inherited DefineProperties(pFiler);
  pFiler.DefineBinaryProperty('PRICEData', ReadPRICEData, WritePRICEData, True);
end;

procedure TmcORDER_ITEM.ReadPRICEData(pStream: TStream);
begin
  pStream.ReadBuffer(fPRICE, SizeOf(fPRICE));
end;

procedure TmcORDER_ITEM.WritePRICEData(pStream: TStream);
begin
  pStream.WriteBuffer(fPRICE, SizeOf(fPRICE));
end;
{$ENDREGION 'DB-RAD 17'}

{$REGION 'DB-RAD 19 hash=087e72e14970cab4'}
procedure TmcORDER_ITEM.BinWrite(AWriter: TMicBinaryWriter);
begin
  AWriter.Write(fITEM_NO);
  AWriter.Write(fORDER_ID);
  AWriter.WriteBcd(fPRICE);
  AWriter.WriteUStr(fPRODUCT);
  AWriter.Write(fQUANTITY);
end;

procedure TmcORDER_ITEM.BinRead(AReader: TMicBinaryReader);
begin
  fITEM_NO := AReader.ReadInt32;
  fORDER_ID:= AReader.ReadInt32;
  fPRICE   := AReader.ReadBcd;
  fPRODUCT := AReader.ReadUStr('PRODUCT');
  fQUANTITY:= AReader.ReadInt32;
end;
{$ENDREGION 'DB-RAD 19'}

constructor TmcORDER_ITEM.Create(Owner: TComponent);
begin
  inherited Create(Owner);
{$REGION 'DB-RAD 14 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 14'}
end;

destructor TmcORDER_ITEM.Destroy;
begin
{$REGION 'DB-RAD 15 hash=e3b0c44298fc1c14'}
{$ENDREGION 'DB-RAD 15'}
  inherited Destroy;
end;

procedure TmcORDER_ITEM.Assign(pSource: TPersistent);
begin
  if pSource is not TmcORDER_ITEM then
    inherited
  else
  begin
{$REGION 'DB-RAD 4 hash=6dad95fc00c8142c'}
      var LSource: TmcORDER_ITEM:= TmcORDER_ITEM(pSource);
      Self.fITEM_NO                  := LSource.ITEM_NO                  ;
      Self.fORDER_ID                 := LSource.ORDER_ID                 ;
      Self.fPRICE                    := LSource.PRICE                    ;
      Self.fPRODUCT                  := LSource.PRODUCT                  ;
      Self.fQUANTITY                 := LSource.QUANTITY                 ;
{$ENDREGION 'DB-RAD 4'}
    end;

end;

procedure TmcORDER_ITEM.Initialize;
begin
{$REGION 'DB-RAD 3 hash=49462124539b52e2'}
    fITEM_NO                  := 0;
    fORDER_ID                 := 0;
    fPRICE                    := NullBcd;
    fPRODUCT                  := '';
    fQUANTITY                 := 0;
{$ENDREGION 'DB-RAD 3'}

end;

function TmcORDER_ITEM.__GetClassName: string;
begin
  result:= 'TmcORDER_ITEM';
end;




procedure TmcORDER_ITEM.Assign(const Value: ImcORDER_ITEM);
begin
{$REGION 'DB-RAD 5 hash=15028b3681723c0e'}
    if not Assigned(Value) then
      raise EConvertError.Create('TmcORDER_ITEM.Assign: the source row is nil');
    fITEM_NO                  := Value.ITEM_NO                  ;
    fORDER_ID                 := Value.ORDER_ID                 ;
    fPRICE                    := Value.PRICE                    ;
    fPRODUCT                  := Value.PRODUCT                  ;
    fQUANTITY                 := Value.QUANTITY                 ;
{$ENDREGION 'DB-RAD 5'}

end;

end.

unit iORDER_ITEM;

interface

uses
  IuMicObject,
  Data.FmtBcd;

type

  /// <summary>One row of table ORDER_ITEM.</summary>
  ImcORDER_ITEM = interface(IMicObject)
    ['{7B1CF1FB-0345-4059-9F3F-1CCDF9A652D5}']
    /// <summary>Copies every column of the given row into this one; an owned list or stream is copied by content.</summary>
    /// <param name="pValue">The row to copy from; must not be nil.</param>
    procedure Assign(const pValue: ImcORDER_ITEM);
{$REGION 'DB-RAD 2 hash=fafb73953c1303d1'}
    function GetITEM_NO                  : integer;
    procedure SetITEM_NO(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.ITEM_NO, part of the primary key.
/// </summary>
{$ENDREGION}
    property ITEM_NO                  : integer                   read GetITEM_NO                   write SetITEM_NO                  ;
    function GetORDER_ID                 : integer;
    procedure SetORDER_ID(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.ORDER_ID, part of the primary key.
/// </summary>
{$ENDREGION}
    property ORDER_ID                 : integer                   read GetORDER_ID                  write SetORDER_ID                 ;
    function GetPRICE                    : TBCD;
    procedure SetPRICE(const Value: TBCD);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.PRICE.
/// </summary>
{$ENDREGION}
    property PRICE                    : TBCD                      read GetPRICE                     write SetPRICE                    ;
    function GetPRODUCT                  : string;
    procedure SetPRODUCT(const Value: string);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.PRODUCT.
/// </summary>
{$ENDREGION}
    property PRODUCT                  : string                    read GetPRODUCT                   write SetPRODUCT                  ;
    function GetQUANTITY                 : integer;
    procedure SetQUANTITY(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDER_ITEM.QUANTITY.
/// </summary>
{$ENDREGION}
    property QUANTITY                 : integer                   read GetQUANTITY                  write SetQUANTITY                 ;
{$ENDREGION 'DB-RAD 2'}
end;

implementation

end.

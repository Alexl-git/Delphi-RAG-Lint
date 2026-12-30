unit iORDERS;

interface

uses
  IuMicObject;

type

  /// <summary>One row of table ORDERS.</summary>
  ImcORDERS = interface(IMicObject)
    ['{DF84DC2B-778E-401C-B669-DA03B72D9774}']
    /// <summary>Copies every column of the given row into this one; an owned list or stream is copied by content.</summary>
    /// <param name="pValue">The row to copy from; must not be nil.</param>
    procedure Assign(const pValue: ImcORDERS);
{$REGION 'DB-RAD 2 hash=b056d391e8e9a7c4'}
    function GetCUSTOMER_ID              : integer;
    procedure SetCUSTOMER_ID(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.CUSTOMER_ID.
/// </summary>
{$ENDREGION}
    property CUSTOMER_ID              : integer                   read GetCUSTOMER_ID               write SetCUSTOMER_ID              ;
    function GetORDER_DATE               : TDateTime;
    procedure SetORDER_DATE(const Value: TDateTime);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.ORDER_DATE.
/// </summary>
{$ENDREGION}
    property ORDER_DATE               : TDateTime                 read GetORDER_DATE                write SetORDER_DATE               ;
    function GetORDER_ID                 : integer;
    procedure SetORDER_ID(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.ORDER_ID, part of the primary key.
/// </summary>
{$ENDREGION}
    property ORDER_ID                 : integer                   read GetORDER_ID                  write SetORDER_ID                 ;
    function GetPAID                     : Boolean;
    procedure SetPAID(const Value: Boolean);
{$REGION 'Documentation'}
/// <summary>
/// Column ORDERS.PAID.
/// </summary>
{$ENDREGION}
    property PAID                     : Boolean                   read GetPAID                      write SetPAID                     ;
{$ENDREGION 'DB-RAD 2'}
end;

implementation

end.

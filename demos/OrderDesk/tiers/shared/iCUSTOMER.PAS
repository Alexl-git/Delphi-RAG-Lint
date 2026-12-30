unit iCUSTOMER;

interface

uses
  IuMicObject,
  Data.FmtBcd;

type

  /// <summary>One row of table CUSTOMER.</summary>
  ImcCUSTOMER = interface(IMicObject)
    ['{3A99B545-009E-46A5-9775-BD512110AE04}']
    /// <summary>Copies every column of the given row into this one; an owned list or stream is copied by content.</summary>
    /// <param name="pValue">The row to copy from; must not be nil.</param>
    procedure Assign(const pValue: ImcCUSTOMER);
{$REGION 'DB-RAD 2 hash=ffae10eb0615c8db'}
    function GetCITY                     : string;
    procedure SetCITY(const Value: string);
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.CITY.
/// </summary>
{$ENDREGION}
    property CITY                     : string                    read GetCITY                      write SetCITY                     ;
    function GetCREDIT_LIMIT             : TBCD;
    procedure SetCREDIT_LIMIT(const Value: TBCD);
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.CREDIT_LIMIT.
/// </summary>
{$ENDREGION}
    property CREDIT_LIMIT             : TBCD                      read GetCREDIT_LIMIT              write SetCREDIT_LIMIT             ;
    function GetCUSTOMER_ID              : integer;
    procedure SetCUSTOMER_ID(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.CUSTOMER_ID, part of the primary key.
/// </summary>
{$ENDREGION}
    property CUSTOMER_ID              : integer                   read GetCUSTOMER_ID               write SetCUSTOMER_ID              ;
    function GetEMAIL                    : string;
    procedure SetEMAIL(const Value: string);
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.EMAIL.
/// </summary>
{$ENDREGION}
    property EMAIL                    : string                    read GetEMAIL                     write SetEMAIL                    ;
    function GetGRADE                    : integer;
    procedure SetGRADE(const Value: integer);
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.GRADE.
/// </summary>
{$ENDREGION}
    property GRADE                    : integer                   read GetGRADE                     write SetGRADE                    ;
    function GetNAME                     : string;
    procedure SetNAME(const Value: string);
{$REGION 'Documentation'}
/// <summary>
/// Column CUSTOMER.NAME.
/// </summary>
{$ENDREGION}
    property NAME                     : string                    read GetNAME                      write SetNAME                     ;
{$ENDREGION 'DB-RAD 2'}
end;

implementation

end.

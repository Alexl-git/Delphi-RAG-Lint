unit iORMGEN24;

interface

uses
  System.Classes
  , System.SysUtils
  , VCL.Graphics
  , Data.SqlTimSt
  , Data.FmtBcd
  , MSCTYPES
  , IUMicObject
  ;

type

  ImcORMGEN24 = interface(IMicObject)
    ['{FC001307-00F5-4D43-BB04-2FD8EA4E0BE8}']
    procedure AssignI(const IValue: ImcORMGEN24);
    {$REGION 'DB-RAD 2'}
    function GetAREA : string;
    procedure SetAREA(const Value: string);
    {$REGION 'Documentation'}
    {$ENDREGION}
    property AREA : string read GetAREA write SetAREA ;
    function GetKIND : string                                                   ;
    procedure SetKIND(const Value: string);
    {$REGION 'Documentation'}
    {$ENDREGION}
    property KIND : string read GetKIND write SetKIND ;
    function GetEXTRA : integer                                      ;
    procedure SetEXTRA(const Value: integer);
    {$REGION 'Documentation'}
    {$ENDREGION}
    property EXTRA : integer read GetEXTRA write SetEXTRA ;
    function GetNAME : string                                     ;
    procedure SetNAME(const Value: string);
    {$REGION 'Documentation'}
    {$ENDREGION}
    property NAME : string read GetNAME write SetNAME ;
    {$ENDREGION 'DB-RAD 2'}
  end;

implementation

end.

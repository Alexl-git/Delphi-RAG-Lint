unit MoneyAsFloatDbRad;

interface

type
  TmcSTATS = class
  private
{$REGION 'DB-RAD 1 hash=0000000000000000'}
    fAMOUNT                   : double    ;
    fPRICE_AVG                : double    ;
{$ENDREGION 'DB-RAD 1'}
    FHandAmount: Double;
{$REGION 'hand-written, not a generated region'}
    FHandPrice: Double;
{$ENDREGION}
  published
{$REGION 'DB-RAD 2 hash=0000000000000000'}
{$REGION 'Documentation'}
/// <summary>Column STATS.AMOUNT.</summary>
{$ENDREGION}
    property AMOUNT: double read fAMOUNT write fAMOUNT;
{$ENDREGION 'DB-RAD 2'}
  end;

implementation

end.

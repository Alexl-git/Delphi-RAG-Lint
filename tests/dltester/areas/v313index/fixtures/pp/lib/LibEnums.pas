unit LibEnums;
interface
type
  TLibPlain = (lpOne, lpTwo);
{$SCOPEDENUMS ON}
  TLibScoped = (lsOne, lsTwo);
{$SCOPEDENUMS OFF}
  TLibHolder = class
  public const
    INNER = 1;
  end;
implementation
end.

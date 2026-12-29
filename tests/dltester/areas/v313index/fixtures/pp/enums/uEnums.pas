unit uEnums;
interface
{$SCOPEDENUMS ON}
type
  TScoped = (sOne, sTwo);
  TSetOf = set of (soOne, soTwo);
{$SCOPEDENUMS OFF}
  TPlain = (pOne, pTwo);
implementation
end.

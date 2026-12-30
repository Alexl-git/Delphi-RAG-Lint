unit CommonExceptions;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  The exception a generated data service raises itself. }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised by a data service when a key column of the object has no value.</summary>
  EUndefinedKeyValue = class(Exception);

implementation

end.

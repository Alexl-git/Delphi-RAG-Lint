unit DRagLint.Core.NameRegEx;

/// <summary>TRegEx for the units that look for names in Delphi source: \w, \b, A-Za-z_ and A-Za-z0-9_ know the letters of every alphabet.</summary>
/// <remarks>List this unit after System.RegularExpressions in the same uses clause. Then TRegEx means TNameRegEx in the whole unit.</remarks>

interface

uses
  DRagLint.Core.DelphiName;

type
  /// <summary>TNameRegEx under the name of the RTL type. On plain ASCII text both answer the same.</summary>
  TRegEx = TNameRegEx;

implementation

end.

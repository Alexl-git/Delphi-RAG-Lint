unit DLT.Area.V210autofixb;

/// <summary>Area manifest "v210autofixb": autofix defects F2 (is-not-operator on a class-reference variable), F6
/// (field-by-name-in-loop cache names in one routine), F7 (method-could-be-static and a [Weak] field) and F8
/// (collapsible-if and the outer line's trailing comment).</summary>

interface

implementation

uses
  DLT.V210autofixb.Common,
  DLT.V210autofixb.Fixes;

end.

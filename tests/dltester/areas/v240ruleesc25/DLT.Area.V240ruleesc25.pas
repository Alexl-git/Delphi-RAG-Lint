unit DLT.Area.V240ruleesc25;

/// <summary>Area manifest "v240ruleesc25": the .scm rules loader warns on a string escape tree-sitter swallows (a regex written `\w` instead of `\\w`) and on a predicate regex that does not compile; every shipped rule is clean, and the two rules that were affected fire.</summary>

interface

implementation

uses
  DLT.V240ruleesc25.Escapes;

end.

unit DLT.Area.V169rulestail;

/// <summary>Area manifest "v169rulestail": DLTester tests of the 1.69 lane RULES-TAIL (G-50: `lint-all
/// --changed-since` in a repository that holds another repository; E-LANE-BUILD-STAGE: the build bats write into
/// their own checkout; P1026-E15: rule parameters of the IDE options page are saved;
/// P1026-E16: convert-apply keeps the indentation of a multi-line .dfm value).</summary>
/// <remarks>No PowerShell runner: Delphi-only.</remarks>

interface

implementation

uses
  DLT.V169rulestail.BuildBats,
  DLT.V169rulestail.NestedRepo,
  DLT.V169rulestail.ReemitIndent,
  DLT.V169rulestail.OptionsParams,
  DLT.V169rulestail.RuleParams;

end.
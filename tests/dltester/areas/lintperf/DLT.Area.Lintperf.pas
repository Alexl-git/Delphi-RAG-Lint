unit DLT.Area.Lintperf;

/// <summary>Area manifest "lintperf": lint-all's measured hot spots (1.68 LINTPERF / LINTPERF2) stay fixed.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.Lintperf.HotSpots,
  DLT.Lintperf.ProjectPhase,
  DLT.Lintperf.TaintFanOut;

end.

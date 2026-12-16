unit DLT.Area.V169chartstail;

/// <summary>Area manifest "v169chartstail": 1.69 CHARTS-TAIL -- `ask sent-not-handled` shares the lint rule's definition
/// (G-71) and the data-flow view of the round-trip report, `ask round-trip --mode data-flow` (ARCH-2).</summary>
/// <remarks>New tests, not twins of a PowerShell runner.</remarks>

interface

implementation

uses
  DLT.V169chartstail.SentParity,
  DLT.V169chartstail.DataFlow,
  DLT.V169chartstail.Mode;

end.
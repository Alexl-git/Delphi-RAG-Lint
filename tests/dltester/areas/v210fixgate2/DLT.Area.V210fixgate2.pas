unit DLT.Area.V210fixgate2;

/// <summary>Area manifest "v210fixgate2": the multi-file fix compile gate retries once without the one file that does not
/// compile, and the Format-in-a-sink shape of the locale-sensitive-conversion fixer (2.1 N32).</summary>

interface

implementation

uses
  DLT.V210fixgate2.RetryWithoutBadFile,
  DLT.V210fixgate2.LocaleSinkFix;

end.

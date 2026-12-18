unit FixpointDemoted;

{ 1.70 SMALLROWS fixture: an engine-written AUTO_SUM summary whose source // comment now names a
  symbol declared only in another unit (ILoggerCore, FixpointOther.pas), so the harvest DEMOTES it
  to remarks. Pass 1 must write the demoted prose; pass 2 must then change nothing. }

interface

type
  // Compatibility alias - was originally exposed by an older unit
  // (TKind + ILoggerCore). Kept here because many call sites pass these
  // values through the legacy signature.
  /// <summary><!-- drag-lint:auto sum -->Compatibility alias - was originally exposed by
  /// an older unit (TKind + ILoggerCore). Kept here because many call sites pass these
  /// values through the legacy signature.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (FixpointDemoted.pas), FixpointDemoted.KindName (FixpointDemoted.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TKind = (kOne, kTwo, kNone);

function KindName(AKind: TKind): string;

implementation

function KindName(AKind: TKind): string;
begin
  if AKind = kOne then Result:= 'one' else Result:= 'two';
end;

end.
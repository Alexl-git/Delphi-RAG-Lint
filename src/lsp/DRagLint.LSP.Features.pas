unit DRagLint.LSP.Features;

{ The aggregator: its `uses` names every LSP feature unit, so that linking this
  one unit runs every feature's `initialization` (RegisterLspFeature) before the
  server builds its method table. DRagLint.LSP.Server uses this unit; a feature
  that is not listed here is never registered.

  ADDING A FEATURE: create DRagLint.LSP.Feature.<Name>.pas, register it from its
  initialization, add it below AND to drag-lint.dpr / drag-lint.dproj. }

interface

implementation


end.

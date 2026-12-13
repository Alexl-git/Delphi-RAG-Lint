program FwApp;

{ v169 EXT169-STORE FWREC fixture: a VCL form unit (+ .dfm), an FMX form unit (+ .fmx) and a plain unit.
  The sibling FwApp.dproj declares <FrameworkType>VCL</FrameworkType>. }

uses
  uFwVcl in 'uFwVcl.pas' {FwVclForm},
  uFwFmx in 'uFwFmx.pas' {FwFmxForm},
  uFwPlain in 'uFwPlain.pas';

begin
end.
unit DRagLint.CLI.Site;

{ drag-lint 1.60 -- verb `site` (API reference site MVP, PLAN-160 item 3; owner default Q160-7 A). Owned by lane SITE;
  lane FRAME wrote this scaffold. The verb parses its own flags (like metrics / sbom): DRagLint.CLI.ParseArgs returns
  before its flag loop for it and DRagLint.CLI.RunCommand dispatches here in ONE line. The generator itself lives in
  src\site\DRagLint.Site.*.pas. Contract: C:\TEMP\claude\lanes\v160\CONTRACTS.md section 3. }

interface

/// <summary>Runs `drag-lint site ...` from the process command line (ParamStr(2) onwards).</summary>
/// <returns>1 in this build: the verb is the FRAME scaffold and writes one line,
/// `site: not implemented in this build`, to stderr and nothing to stdout.</returns>
/// <remarks>Lane SITE replaces the body and this comment with the real flags and exit codes. Not thread-safe;
/// reads ParamStr.</remarks>
function RunSiteVerb: Integer;

implementation

const
  EXIT_NOT_IMPLEMENTED = 1;

function RunSiteVerb: Integer;
begin
  Writeln(ErrOutput, 'site: not implemented in this build');
  Result := EXIT_NOT_IMPLEMENTED;
end;

end.

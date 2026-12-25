unit DRagLint.Core.ReparseEstimate;

/// <summary>How long a re-parse of an index takes: the one estimate of `info`, the Diagnose page and the plugin.</summary>

interface

/// <summary>How long it takes to read every file of an index again.</summary>
/// <param name="pFiles">Files in the index; 0 = not known.</param>
/// <param name="pIsLibrary">True for a platform library.</param>
/// <returns>For example `7 files, a few seconds`.</returns>
/// <remarks>An estimate: about four files a second, measured with projects of 7 to 200 files.</remarks>
function ReparseEstimate(pFiles: Integer; pIsLibrary: Boolean): string;

implementation

uses
  System.SysUtils;

const
  { how many files are read again in a second; up to QUICK_FILES the answer is "a few seconds" }
  FILES_PER_SECOND = 4;
  QUICK_FILES      = 40;
  SECONDS_A_MINUTE = 60;

function ReparseEstimate(pFiles: Integer; pIsLibrary: Boolean): string;
begin
  if pIsLibrary then Exit('up to an hour');
  if pFiles <= 0 then Exit('seconds for a small project, minutes for a large one');
  var Minutes: Integer:= (pFiles + FILES_PER_SECOND * SECONDS_A_MINUTE - 1) div (FILES_PER_SECOND * SECONDS_A_MINUTE);
  Result:= Format('%d file%s, ', [pFiles, if pFiles = 1 then '' else 's']) +
    (if pFiles <= QUICK_FILES then 'a few seconds' else if Minutes = 1 then 'about a minute' else Format('about %d minutes', [Minutes]));
end;

end.

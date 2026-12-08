unit ConvRules.StatusLine;

{ Pure sizing decision for the main form's status line (the status / red error text
  at the top of the window): how many text rows it gets. No VCL here; MainForm
  measures the word-wrapped text and asks StatusRows. }

interface

const
  /// <summary>Most text rows the status line grows to. Longer text is clipped there;
  /// the whole message stays in the line's hint and in the bottom status bar.</summary>
  STATUS_MAX_ROWS = 4;

/// <summary>The text rows the status line needs for a message that measured
/// ATextHeight pixels when word-wrapped at the line's width.</summary>
/// <param name="ATextHeight">The word-wrapped text's height in pixels
/// (DrawText DT_CALCRECT or DT_WORDBREAK); 0 for empty text.</param>
/// <param name="ARowHeight">One text row's height in pixels.</param>
/// <param name="AMaxRows">The cap (STATUS_MAX_ROWS in the editor).</param>
/// <returns>ceil(ATextHeight / ARowHeight) clamped to 1..AMaxRows; 1 when ARowHeight
/// is not positive (nothing measurable).</returns>
function StatusRows(ATextHeight, ARowHeight, AMaxRows: Integer): Integer;

implementation

function StatusRows(ATextHeight, ARowHeight, AMaxRows: Integer): Integer;
begin
  if ARowHeight <= 0 then
    Exit(1);
  Result:= (ATextHeight + ARowHeight - 1) div ARowHeight;
  if Result < 1 then
    Result:= 1;
  if Result > AMaxRows then
    Result:= AMaxRows;
end; // function

end.

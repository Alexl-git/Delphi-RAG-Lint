unit DLT.V170bplugin.HoldNote;

/// <summary>1.70 PLUGIN170B item 3 (row b): the engine-released note no longer stays after the hold ended when it was
/// written while the drag-lint panel was closed. The editor (EnsureLspClient) writes the note into the shared note
/// without a strip that owns it; a strip created later never cleared it, because it clears only what it wrote.</summary>
/// <remarks>The text test is DRagLint.Core.EngineHold.IsEngineHoldNote (pure); the strip's use of it is read from
/// DragLint.Plugin.StatusBar. Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A stale hold note is recognised and cleared.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bHoldNoteTest = class
  public
    /// <summary>Every EngineHoldNote text is a hold note; other notes and '' are not.</summary>
    [Test] procedure TheHoldNoteIsRecognised;
    /// <summary>With no hold live, the strip clears a hold note whoever wrote it, and still leaves other notes alone.</summary>
    [Test] procedure TheStripClearsAnyStaleHoldNote;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Core.EngineHold,
  DLT.Paths;

procedure TDLV170bHoldNoteTest.TheHoldNoteIsRecognised;
begin
  Assert.IsTrue(IsEngineHoldNote(EngineHoldNote(57)));
  Assert.IsTrue(IsEngineHoldNote(EngineHoldNote(0)));
  Assert.IsFalse(IsEngineHoldNote(''));
  Assert.IsFalse(IsEngineHoldNote('drag-lint: hover WindowState'));
  Assert.IsFalse(IsEngineHoldNote('drag-lint: engine was stuck -- restarted'));
end;

procedure TDLV170bHoldNoteTest.TheStripClearsAnyStaleHoldNote;
begin
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.StatusBar.pas'), TEncoding.ANSI).Replace(#13#10, #10);
  var Body: string:= '';
  for var M in TRegEx.Matches(Src, '(?ms)^procedure TDragLintStatusBar\.PollEngineHold\b.*?^end;') do Body:= M.Value;
  Assert.IsTrue(Body <> '', 'PollEngineHold not found');
  Assert.IsTrue(TRegEx.IsMatch(Body, '(?s)else\b.*IsEngineHoldNote\(GNote\).*SetDragLintNote\(''''\)'),
    'the no-hold branch clears a hold note it did not write');
  Assert.IsTrue(Body.Contains('GNote = FHoldText'), 'its own note is still cleared');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bHoldNoteTest);

end.

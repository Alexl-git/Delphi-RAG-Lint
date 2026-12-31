unit DLT.V315reporest.Dialogs;

/// <summary>The texts of two RAD Studio dialogs: the Note column of a plan window, and the folder questions of Generate
/// DataService Units.</summary>
/// <remarks>Pure functions, no IDE. Category v315reporest.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One fixture: no setup, no file.</summary>
  [TestFixture]
  [Category('v315reporest')]
  TDLV315DialogTexts = class
  public
    /// <summary>A change carries the note and the needed changes its row has in the engine's output; one without a row has an
    /// empty Note, a blocked one says why first.</summary>
    [Test] procedure PlanRowsFillTheNoteColumn;
    /// <summary>Without the folder of the _SERVER units the run stops and says so; without the one of the _CLIENT units it runs.</summary>
    [Test] procedure DataServiceNeedsTheServerFolder;
    /// <summary>The question for a required folder does not offer to leave it out.</summary>
    [Test] procedure RequiredFolderIsNotOfferedToLeaveOut;
  end;

implementation

uses
  DragLint.Plugin.Cmd.FieldRepo,
  DragLint.Plugin.FieldSelectModel;

procedure TDLV315DialogTexts.PlanRowsFillTheNoteColumn;
const
  OUTPUT = '{"changeSet":{"changes":[' +
    '{"id":1,"op":"update","target":"a","prop":"p","old":"","new":"x","checked":true,"blocked":""},' +
    '{"id":2,"op":"insert","target":"b","prop":"","old":"","new":"y","checked":true,"blocked":""},' +
    '{"id":3,"op":"insert","target":"c","prop":"","old":"","new":"z","checked":false,"blocked":"no such column"}]},' +
    '"rows":[{"id":2,"part":"column","note":"taken from the source","needs":[1,3]},{"id":3,"part":"column","note":"","needs":[1]}]}';
var
  Plan: TFsPlan;
  Error: string;
begin
  Assert.IsTrue(ParsePlan(OUTPUT, Plan, Error), Error);
  Assert.AreEqual('', Plan.Changes[0].NoteText);
  Assert.AreEqual('taken from the source; needs change 1; needs change 3', Plan.Changes[1].NoteText);
  Assert.AreEqual('BLOCKED: no such column; needs change 1', Plan.Changes[2].NoteText);
end;

procedure TDLV315DialogTexts.DataServiceNeedsTheServerFolder;
var
  Note: string;
begin
  Assert.IsFalse(DataServiceScope('', 'c', Note), 'a run without the server folder');
  Assert.StartsWith('stopped: ', Note);
  Assert.IsTrue(DataServiceScope('s', '', Note));
  Assert.AreEqual('_SERVER units only: no folder chosen for the _CLIENT units', Note);
  Assert.IsTrue(DataServiceScope('s', 'c', Note));
  Assert.AreEqual('', Note);
end;

procedure TDLV315DialogTexts.RequiredFolderIsNotOfferedToLeaveOut;
begin
  Assert.AreEqual('Folder of the _SERVER units (needed)', TwinFolderCaption('_SERVER', True));
  Assert.AreEqual('Folder of the _CLIENT units (Cancel: leave them out)', TwinFolderCaption('_CLIENT', False));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315DialogTexts);

end.

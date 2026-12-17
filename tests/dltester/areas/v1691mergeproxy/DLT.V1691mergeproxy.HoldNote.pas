unit DLT.V1691mergeproxy.HoldNote;

/// <summary>1.69.1 HOLDS-2: the plugin shows ONE text while an engine hold is active. The status strip said
/// "engine held for a rebuild (Ns)", the editor note and the wiki "engine released for a rebuild (Ns left)".</summary>
/// <remarks>The two plugin units need a live IDE, so their source is read: each must call EngineHoldNote and neither may
/// format a text of its own. Category v1691mergeproxy.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The hold note and its two callers.</summary>
  [TestFixture]
  [Category('v1691mergeproxy')]
  TDLV1691HoldNoteTest = class
  public
    /// <summary>The text is the one the wiki page ide-release documents.</summary>
    [Test] procedure H1_TextIsTheDocumentedOne;
    /// <summary>The status strip and the editor both show EngineHoldNote.</summary>
    [Test] procedure H2_BothPlacesUseIt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.EngineHold,
  DLT.Paths;

procedure TDLV1691HoldNoteTest.H1_TextIsTheDocumentedOne;
const
  SECS = 284;
begin
  Assert.AreEqual('drag-lint: engine released for a rebuild (284s left)', EngineHoldNote(SECS));
  Assert.Contains(TFile.ReadAllText(TDLPaths.Repo('docs\wiki\ide-release.md')), EngineHoldNote(SECS).Replace('284', 'N'));
end;

procedure TDLV1691HoldNoteTest.H2_BothPlacesUseIt;
begin
  for var Name in ['StatusBar', 'Editor'] do
  begin
    var Text: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.' + Name + '.pas'));
    Assert.Contains(Text, 'EngineHoldNote(', Name);
    Assert.DoesNotContain(Text, 'engine held for a rebuild', Name);
    Assert.DoesNotContain(Text, '''drag-lint: engine released', Name);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV1691HoldNoteTest);

end.

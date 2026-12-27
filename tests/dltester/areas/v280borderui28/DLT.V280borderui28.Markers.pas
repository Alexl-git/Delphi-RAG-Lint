unit DLT.V280borderui28.Markers;

/// <summary>`lint-all` with an engine that has no taint catalogue: it says nothing about dl:ok markers of the taint rules.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One marker, two engines: one with its rules folder, and a copy of the exe without it.</summary>
  [TestFixture]
  [Category('v280borderui28')]
  TDLTV280BorderUi28MarkersTest = class
  public
    /// <summary>The complete engine calls a taint marker that matches nothing unused; the copy cannot know that and is silent. Both judge the
    /// marker of another rule.</summary>
    [Test] procedure NoCatalogue_MarkerIsNotJudged;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e2.Common,
  DLT.T4fs1.Common;

const
  UNIT_TEXT = '''
    unit uMark;
    interface
    procedure Step;
    implementation
    procedure Step;
    var
      Total: Integer;
    begin
      Total:= 1;  // dl:ok taint-sql-injection@1234 -- REVIEWED 2026-12-25 T: a marker of a rule with a catalogue
      Total:= Total + 1;  // dl:ok nil-check-after-dereference@1234 -- REVIEWED 2026-12-25 T: a marker of a rule without one
      if Total > 1 then
        Exit;
    end;
    end.
    ''';
  { a marker is judged only when its rule runs; both rules are OFF by default since 2.9 }
  ENABLED = 'review-marker-unused,taint-sql-injection,nil-check-after-dereference';
  TAINT_UNUSED = 'dl:ok marker for "taint-sql-injection" no longer matches';
  OTHER_UNUSED = 'dl:ok marker for "nil-check-after-dereference" no longer matches';

procedure TDLTV280BorderUi28MarkersTest.NoCatalogue_MarkerIsNotJudged;
begin
  var Fx:= TC4Fx.Create('v280-markers');
  try
    Fx.Put('App.dpr', 'program App;'#10'uses uMark in ''uMark.pas'';'#10'begin'#10'  Step;'#10'end.'#10);
    Fx.Put('uMark.pas', UNIT_TEXT);
    Assert.AreEqual(0, Fx.Run(['index', '--project', Fx.P('App.dpr'), '--db', Fx.P('App.sqlite')]).Code, 'index');
    var Bare:= TT4s1.EngineCopy(Fx.P('bare'));
    if TDirectory.Exists(Fx.P('bare\rules')) then
      TDirectory.Delete(Fx.P('bare\rules'), True);
    var Full:= TT4e2.RunExe(TDLPaths.EngineExe, ['lint-all', '--db', Fx.P('App.sqlite'), '--enable', ENABLED], Fx.Work).StdOut;
    Assert.Contains(Full, TAINT_UNUSED, 'control');
    Assert.Contains(Full, OTHER_UNUSED, 'control');
    var Without:= TT4e2.RunExe(Bare, ['lint-all', '--db', Fx.P('App.sqlite'), '--enable', ENABLED], Fx.Work).StdOut;
    Assert.Contains(Without, 'taint: catalogue file(s) not found');
    Assert.Contains(Without, OTHER_UNUSED);
    Assert.DoesNotContain(Without, TAINT_UNUSED);
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280BorderUi28MarkersTest);

end.
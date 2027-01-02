unit DLT.V320faults.SharedUnit;

/// <summary>2.20: `shared-unit --add-project` takes the path of a project file and writes the name of the project.</summary>
/// <remarks>The marker lists names; a path in it was never found again. Spec: docs\wiki\shared-unit.md. Category v320faults.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One unit and one project file in a private folder.</summary>
  [TestFixture]
  [Category('v320faults')]
  TDLV320SharedUnit = class
  strict private
    FFx: TC4Fx;
    procedure Add(const pProject, pUnitLine, pExpected: string);
  public
    /// <summary>A private work folder per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Every spelling of the project file gives the name; a name stays as it is typed.</summary>
    /// <param name="pProject">The word behind --add-project; `*` stands for the folder.</param>
    /// <param name="pExpected">The name in the marker.</param>
    [Test]
    [TestCase('dot slash', './App.dproj,App')]
    [TestCase('dot backslash', '.\App.dproj,App')]
    [TestCase('file name', 'App.dproj,App')]
    [TestCase('whole path', '*\App.dproj,App')]
    [TestCase('whole path with slashes', '*/App.dproj,App')]
    [TestCase('program', './App.dpr,App')]
    [TestCase('not there', '..\Else\Other.dproj,Other')]
    [TestCase('name', 'App,App')]
    [TestCase('name with a dot', 'App.Core,App.Core')]
    procedure WritesTheName(const pProject, pExpected: string);
    /// <summary>A project that the marker has, as a name or as the path an older version wrote, is not added again.</summary>
    /// <param name="pMarker">The list in the marker.</param>
    [Test]
    [TestCase('name', 'App')]
    [TestCase('path of 2.19', '.\App.dproj')]
    procedure ListedAlready(const pMarker: string);
  end;

implementation

uses
  System.SysUtils;

const
  EOL = #13#10;
  SOURCE = 'uS.pas';
  UNIT_LINE = 'unit uS;';
  REST = EOL + 'interface' + EOL + 'implementation' + EOL + 'end.' + EOL;
  MARK = '   // dl:shared ';

procedure TDLV320SharedUnit.Setup;
begin
  FFx := TC4Fx.Create('v320shared');
end;

procedure TDLV320SharedUnit.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV320SharedUnit.Add(const pProject, pUnitLine, pExpected: string);
begin
  FFx.Put(SOURCE, pUnitLine + REST);
  FFx.Put('App.dproj', '<Project/>');
  FFx.Put('App.dpr', 'program App;' + EOL + 'begin' + EOL + 'end.' + EOL);
  var R: TC4Res := FFx.Run(['shared-unit', '--in', SOURCE, '--add-project', pProject.Replace('*', FFx.P('')), '--apply']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(pExpected + REST, FFx.Text(SOURCE), R.Out);
end;

procedure TDLV320SharedUnit.WritesTheName(const pProject, pExpected: string);
begin
  Add(pProject, UNIT_LINE, UNIT_LINE + MARK + pExpected);
end;

procedure TDLV320SharedUnit.ListedAlready(const pMarker: string);
begin
  Add('./App.dproj', UNIT_LINE + MARK + pMarker, UNIT_LINE + MARK + pMarker);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320SharedUnit);

end.

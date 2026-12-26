unit DLT.V290w36.Framework;

/// <summary>2.9 W3-6: proptree in a project that has both Vcl.Knobs.TKnob and FMX.Knobs.TKnob. A unit that writes
/// `uses Knobs` gets the class of its own form's or project's framework, which the index stores per file.</summary>
/// <remarks>Category v290w36.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v290w36')]
  TDLV290w36FrameworkTest = class
  strict private
    FW: TD4Fx;
    function Tree(const pQName: string): string;
  public
    /// <summary>A VCL form unit and an FMX form unit, both with the bare uses entry, and one that names FMX.Knobs in full.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The unit of a .dfm form: the VCL knob, never the FMX one.</summary>
    [Test]
    procedure VclFormTakesTheVclClass;
    /// <summary>The unit of an .fmx form: the FMX knob.</summary>
    [Test]
    procedure FmxFormTakesTheFmxClass;
    /// <summary>A full name in uses outranks the framework of the form.</summary>
    [Test]
    procedure FullNameWins;
  end;

implementation

uses
  DLT.WorkDir;

procedure TDLV290w36FrameworkTest.SetupFixture;
begin
  FW:= TD4.NewFx('w36fw');
  TD4.Put(FW, 'Vcl.Knobs.pas', ['unit Vcl.Knobs;', 'interface', 'type', '  TKnob = class', '  private', '    FTurn: Integer;', '  published',
    '    property VclOnly: Integer read FTurn write FTurn;', '  end;', 'implementation', 'end.']);
  TD4.Put(FW, 'FMX.Knobs.pas', ['unit FMX.Knobs;', 'interface', 'type', '  TKnob = class', '  private', '    FTurn: Integer;', '  published',
    '    property FmxOnly: Integer read FTurn write FTurn;', '  end;', '  TLone = class', '  private', '    FTurn: Integer;', '  published',
    '    property FmxLone: Integer read FTurn write FTurn;', '  end;', 'implementation', 'end.']);
  TD4.Put(FW, 'uPanel.pas', ['unit uPanel;', 'interface', 'uses Knobs;', 'type', '  TMyKnob = class(TKnob)', '  private', '    FInner: TKnob;',
    '  published', '    property Inner: TKnob read FInner write FInner;', '  end;', '  TMyLone = class(TLone)', '  end;', '  TPanelForm = class', '  end;',
    'implementation', '{$R *.dfm}', 'end.']);
  TD4.Put(FW, 'uPanel.dfm', ['object PanelForm: TPanelForm', 'end']);
  TD4.Put(FW, 'uTouch.pas', ['unit uTouch;', 'interface', 'uses Knobs;', 'type', '  TTouchKnob = class(TKnob)', '  private', '    FInner: TKnob;',
    '  published', '    property Inner: TKnob read FInner write FInner;', '  end;', '  TTouchForm = class', '  end;', 'implementation', '{$R *.fmx}', 'end.']);
  TD4.Put(FW, 'uTouch.fmx', ['object TouchForm: TTouchForm', 'end']);
  TD4.Put(FW, 'uMixed.pas', ['unit uMixed;', 'interface', 'uses FMX.Knobs;', 'type', '  TMixedKnob = class(TKnob)', '  end;', '  TMixedForm = class',
    '  end;', 'implementation', '{$R *.dfm}', 'end.']);
  TD4.Put(FW, 'uMixed.dfm', ['object MixedForm: TMixedForm', 'end']);
  TD4.Reindex(FW);
end;

procedure TDLV290w36FrameworkTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

function TDLV290w36FrameworkTest.Tree(const pQName: string): string;
begin
  var Code: Integer;
  Result:= TD4.Run(FW, ['proptree', '--qname', pQName, '--db', FW.Db, '--library-db', 'none'], Code);
end;

procedure TDLV290w36FrameworkTest.VclFormTakesTheVclClass;
begin
  var Text: string:= Tree('uPanel.TMyKnob');
  Assert.Contains(Text, 'VclOnly');
  Assert.DoesNotContain(Text, 'FmxOnly');
end;

procedure TDLV290w36FrameworkTest.FmxFormTakesTheFmxClass;
begin
  var Text: string:= Tree('uTouch.TTouchKnob');
  Assert.Contains(Text, 'FmxOnly');
  Assert.DoesNotContain(Text, 'VclOnly');
end;

procedure TDLV290w36FrameworkTest.FullNameWins;
begin
  var Text: string:= Tree('uMixed.TMixedKnob');
  Assert.Contains(Text, 'FmxOnly');
  Assert.DoesNotContain(Text, 'VclOnly');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290w36FrameworkTest);

end.

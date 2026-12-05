unit DLT.D2b4.DocUnitNameExtensionSegment;

/// <summary>Stale "Used in units" entries whose unit name ends in a file-extension-like segment (.DFM) are reaped like any other, while a non-member of the closure is preserved (run_doc_unit_name_extension_segment.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_unit_name_extension_segment.ps1 (7 checks -> 7 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Unit names with a dotted extension-like segment (twin of run_doc_unit_name_extension_segment.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocUnitNameExtensionSegmentTest = class
  strict private
    FFx: TD4Fx;
    FIndexExit: Integer;
    FUnits: TArray<string>;
  public
    /// <summary>Stages the project and applies document --unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure VIndexBuilt;
    /// <summary>V the unit still holds both blocks.</summary>
    [Test] procedure VTwoBlocks;
    /// <summary>T1 the stale entry Fx.Parser.DFM is reaped.</summary>
    [Test] procedure T1DfmReaped;
    /// <summary>T2 the unshared block does not enter the project-tag regime.</summary>
    [Test] procedure T2NoProjectTags;
    /// <summary>P1 POSITIVE CONTROL: the stale ordinary entry Fx.Parser.Plain is reaped.</summary>
    [Test] procedure P1PlainReaped;
    /// <summary>P3 the live entry Fx.Other is kept.</summary>
    [Test] procedure P3LiveKept;
    /// <summary>P2 NEGATIVE CONTROL: a .DFM-named unit NOT in this closure is still preserved.</summary>
    [Test] procedure P2NonMemberPreserved;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.SetupFixture;
begin
  FFx:= TD4.NewFx('extseg');
  TD4.Put(FFx, 'Fx.Core.pas', [
    'unit Fx.Core;', 'interface', 'type',
    '  /// <summary>A thing.</summary>', '  /// <remarks>',
    '  /// <!-- drag-lint:auto BEGIN -->',
    '  /// <para>Used by: declaration (Fx.Other.pas)</para>',
    '  /// <para>Used in units: Fx.Other, Fx.Parser.DFM, Fx.Parser.Plain</para>',
    '  /// <!-- drag-lint:auto END -->', '  /// </remarks>',
    '  TThing = class', '  public', '    procedure Go;', '  end;',
    '  /// <summary>Another thing.</summary>', '  /// <remarks>',
    '  /// <!-- drag-lint:auto BEGIN -->',
    '  /// <para>Used by: declaration (Fx.Other.pas)</para>',
    '  /// <para>Used in units: Fx.Elsewhere.DFM, Fx.Other</para>',
    '  /// <!-- drag-lint:auto END -->', '  /// </remarks>',
    '  TOther = class', '  end;', 'implementation', 'procedure TThing.Go;', 'begin', 'end;', 'end.']);
  TD4.Put(FFx, 'Fx.Parser.DFM.pas', ['unit Fx.Parser.DFM;', 'interface', 'procedure P;', 'implementation',
    'procedure P;', 'begin', 'end;', 'end.']);
  TD4.Put(FFx, 'Fx.Parser.Plain.pas', ['unit Fx.Parser.Plain;', 'interface', 'procedure P2;', 'implementation',
    'procedure P2;', 'begin', 'end;', 'end.']);
  TD4.Put(FFx, 'Fx.Other.pas', ['unit Fx.Other;', 'interface', 'uses Fx.Core;',
    'procedure Q(const AThing: TThing; const AOther: TOther);', 'implementation',
    'procedure Q(const AThing: TThing; const AOther: TOther);', 'begin', '  AThing.Go;', 'end;', 'end.']);
  TD4.Put(FFx, 'FxApp.dpr', ['program FxApp;', 'uses', '  Fx.Core in ''Fx.Core.pas'',',
    '  Fx.Parser.DFM in ''Fx.Parser.DFM.pas'',', '  Fx.Parser.Plain in ''Fx.Parser.Plain.pas'',',
    '  Fx.Other in ''Fx.Other.pas'';', 'begin', 'end.']);
  FIndexExit:= TD4.IndexProject(FFx, 'FxApp.dpr');
  var Core: string:= FFx.Dir + '\Fx.Core.pas';
  var Ec: Integer;
  TD4.Run(FFx, ['document', '--unit', Core, '--db', FFx.Db, '--apply', '--no-backup'], Ec);
  var Text: string:= TD1.Get(Core);
  for var M: TMatch in TRegEx.Matches(Text, 'Used in units: ([^<]*)</para>') do
    FUnits:= FUnits + [M.Groups[1].Value.Trim];
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.VIndexBuilt;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit');
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.VTwoBlocks;
begin
  Assert.AreEqual(2, Integer(Length(FUnits)), string.Join(' | ', FUnits));
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.T1DfmReaped;
begin
  var S: string:= (if Length(FUnits) >= 1 then FUnits[0] else '');
  Assert.IsFalse(TD1.M(S, 'Fx\.Parser\.DFM'), S);
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.T2NoProjectTags;
begin
  var S: string:= (if Length(FUnits) >= 1 then FUnits[0] else '');
  Assert.IsFalse(S.Contains('['), S);
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.P1PlainReaped;
begin
  var S: string:= (if Length(FUnits) >= 1 then FUnits[0] else '');
  Assert.IsFalse(TD1.M(S, 'Fx\.Parser\.Plain'), S);
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.P3LiveKept;
begin
  var S: string:= (if Length(FUnits) >= 1 then FUnits[0] else '');
  Assert.IsTrue(TD1.M(S, 'Fx\.Other'), S);
end;

procedure TDLD2b4DocUnitNameExtensionSegmentTest.P2NonMemberPreserved;
begin
  var S: string:= (if Length(FUnits) >= 2 then FUnits[1] else '');
  Assert.IsTrue(TD1.M(S, 'Fx\.Elsewhere\.DFM'), S);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocUnitNameExtensionSegmentTest);

end.

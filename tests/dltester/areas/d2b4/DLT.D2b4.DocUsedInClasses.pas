unit DLT.D2b4.DocUsedInClasses;

/// <summary>Class names in "Used in units:" are moved to a "Used in classes:" line by doc-engine-refresh; a stored classes line is not drift (run_doc_used_in_classes.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_used_in_classes.ps1 (21 checks -> 21 tests). The scenario is sequential (each step edits the file the next reads), so SetupFixture runs it all and records one named verdict per check; every test reports its own. Category d2b4.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Used in units / Used in classes split (twin of run_doc_used_in_classes.ps1).</summary>
  [TestFixture]  // dl:ok high-response@5a39 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('d2b4')]
  TDLD2b4DocUsedInClassesTest = class
  strict private
    FFx: TD4Fx;
    FOk: TDictionary<string, Boolean>;
    FDetail: TDictionary<string, string>;
    FUThing: string;
    FDb: string;
    function Eng(const pArgs: array of string; out pExit: Integer): string;
    function Block: string;
    procedure Rec(const pName: string; pOk: Boolean; const pDetail: string);
    procedure Verify(const pName: string);
    procedure Refresh;
    procedure Reindex;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: index built.</summary>
    [Test] procedure SetupIndexBuilt;
    /// <summary>setup: fact blocks engine-written.</summary>
    [Test] procedure SetupFactsWritten;
    /// <summary>setup: IThing has a Used in units line naming uImpl.</summary>
    [Test] procedure SetupUsedInUnitsNamesImpl;
    /// <summary>setup: and an Implemented by line naming TThingImpl.</summary>
    [Test] procedure SetupImplementedBy;
    /// <summary>setup: the aged entries landed.</summary>
    [Test] procedure SetupAged;
    /// <summary>M1 the class name in Used in units makes the block stale.</summary>
    [Test] procedure M1Stale;
    /// <summary>M1 and the move is offered as FIXABLE.</summary>
    [Test] procedure M1Fixable;
    /// <summary>M2 TThingImpl is gone from Used in units.</summary>
    [Test] procedure M2GoneFromUnits;
    /// <summary>M2 TThingImpl is in Used in classes.</summary>
    [Test] procedure M2InClasses;
    /// <summary>M2 POSITIVE CONTROL the real unit uImpl stays in Used in units.</summary>
    [Test] procedure M2UnitStays;
    /// <summary>M2 NEGATIVE CONTROL the foreign unit Far.Away stays in Used in units.</summary>
    [Test] procedure M2ForeignStays;
    /// <summary>M2 Used in classes sits directly after Used in units.</summary>
    [Test] procedure M2Adjacent;
    /// <summary>M2 the file is still 7-bit ASCII with CRLF.</summary>
    [Test] procedure M2Ascii;
    /// <summary>M3 checker: the moved block is current.</summary>
    [Test] procedure M3Current;
    /// <summary>M3 fixer: document --apply and a second --fix are byte-identical.</summary>
    [Test] procedure M3Idempotent;
    /// <summary>setup: Used in classes injected.</summary>
    [Test] procedure SetupInjected;
    /// <summary>K1 a stored Used in classes line is not drift.</summary>
    [Test] procedure K1NotDrift;
    /// <summary>K2 document --apply leaves the block byte-identical.</summary>
    [Test] procedure K2Identical;
    /// <summary>K3 CONTROL the stale uThing entry makes the block stale.</summary>
    [Test] procedure K3Stale;
    /// <summary>K3 the fix RAN: uThing is reaped from Used in units.</summary>
    [Test] procedure K3Reaped;
    /// <summary>K3 Used in classes: TForeign survives the regeneration.</summary>
    [Test] procedure K3ClassesSurvive;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  MAX_ASCII = 127;

function TDLD2b4DocUsedInClassesTest.Eng(const pArgs: array of string; out pExit: Integer): string;
begin
  Result:= TD4.Run(FFx, pArgs, pExit);
end;

function TDLD2b4DocUsedInClassesTest.Block: string;
begin
  Result:= TD1.BlockAbove(TD1.Lines(TD1.Get(FUThing)), 'IThing = interface');
end;

/// <summary>The text of a fact line after its label, '' when the label is absent.</summary>
function FactLine(const pBlock, pLabel: string): string;
begin
  var M: TMatch:= TRegEx.Match(pBlock, TRegEx.Escape(pLabel) + '([^<]*)</para>');
  Result:= (if M.Success then M.Groups[1].Value.Trim else '');
end;

procedure TDLD2b4DocUsedInClassesTest.Rec(const pName: string; pOk: Boolean; const pDetail: string);
begin
  FOk.AddOrSetValue(pName, pOk);
  FDetail.AddOrSetValue(pName, pDetail);
end;

procedure TDLD2b4DocUsedInClassesTest.Verify(const pName: string);
begin
  var Ok: Boolean;
  Assert.IsTrue(FOk.TryGetValue(pName, Ok), 'check not recorded: ' + pName);
  var Detail: string;
  FDetail.TryGetValue(pName, Detail);
  Assert.IsTrue(Ok, Detail);
end;

procedure TDLD2b4DocUsedInClassesTest.Refresh;
begin
  var Ec: Integer;
  Eng(['lint', FUThing, '--db', FDb, '--project-rules', '--rule', 'doc-engine-refresh', '--fix', '--apply', '--no-compile-gate'], Ec);
end;

procedure TDLD2b4DocUsedInClassesTest.Reindex;
begin
  TD4.IndexProject(FFx, 'Thing.dpr');
end;

procedure TDLD2b4DocUsedInClassesTest.SetupFixture;
begin
  FOk:= TDictionary<string, Boolean>.Create;
  FDetail:= TDictionary<string, string>.Create;
  FFx:= TD4.NewFx('usedinclasses');
  FDb:= FFx.Db;
  FUThing:= TPath.Combine(FFx.Dir, 'uThing.pas');
  TD4.Put(FFx, 'uThing.pas', ['unit uThing;', '', 'interface', '', 'type', '  IThing = interface', '    procedure Go;',
    '  end;', '', 'implementation', '', 'end.']);
  TD4.Put(FFx, 'uImpl.pas', ['unit uImpl;', '', 'interface', '', 'uses uThing;', '', 'type',
    '  TThingImpl = class(TInterfacedObject, IThing)', '  public', '    procedure Go;', '  end;', '',
    'procedure UseIt(const A: IThing);', '', 'implementation', '', 'procedure TThingImpl.Go;', 'begin', 'end;', '',
    'procedure UseIt(const A: IThing);', 'begin', '  A.Go;', 'end;', '', 'end.']);
  TD4.Put(FFx, 'Thing.dpr', ['program Thing;', 'uses', '  uThing in ''uThing.pas'',', '  uImpl in ''uImpl.pas'';',
    'begin', 'end.']);
  var Ec: Integer;
  Eng(['index', '--project', TPath.Combine(FFx.Dir, 'Thing.dpr'), '--db', FDb], Ec);
  Rec('setup index', Ec = 0, 'exit ' + IntToStr(Ec));
  Eng(['document', '--unit', FUThing, '--db', FDb, '--apply'], Ec);
  Rec('setup facts', Ec = 0, 'exit ' + IntToStr(Ec));
  var Blk: string:= Block;
  var Units0: string:= FactLine(Blk, 'Used in units:');
  Rec('setup units impl', TD1.M(Units0, '\buImpl\b'), Blk);
  Rec('setup implemented by', TD1.M(FactLine(Blk, 'Implemented by:'), 'TThingImpl'), Blk);
  Reindex;
  TFile.Copy(FUThing, FUThing + '.clean', True);
  var Src: string:= TD1.Get(FUThing);
  Src:= Src.Replace('Used in units: ' + Units0 + '</para>', 'Used in units: ' + Units0 + ', TThingImpl, Far.Away</para>');
  TD1.Put(FUThing, Src);
  Rec('setup aged', TD1.M(FactLine(Block, 'Used in units:'), 'TThingImpl'), 'aged');
  Reindex;
  var D: string:= Eng(['doc-drift', '--qname', 'uThing.IThing', '--db', FDb], Ec);
  Rec('M1 stale', D.Contains('ddFactsBlockStale'), D.Trim);
  Rec('M1 fixable', D.Contains('[FIXABLE]'), D.Trim);
  Refresh;
  Blk:= Block;
  var Units: string:= FactLine(Blk, 'Used in units:');
  var Classes: string:= FactLine(Blk, 'Used in classes:');
  Rec('M2 gone', not TD1.M(Units, 'TThingImpl'), Blk);
  Rec('M2 in classes', Classes = 'TThingImpl', 'classes=[' + Classes + ']');
  Rec('M2 unit stays', TD1.M(Units, '\buImpl\b'), 'units=[' + Units + ']');
  Rec('M2 foreign stays', TD1.M(Units, 'Far\.Away'), 'units=[' + Units + ']');
  Rec('M2 adjacent', TD1.M(Blk, 'Used in units:[^\n]*</para>\n\s*/// <para>Used in classes:'), Blk);
  var Bytes: TBytes:= TFile.ReadAllBytes(FUThing);
  var High7: Boolean:= False;
  for var B: Byte in Bytes do
    if B > MAX_ASCII then High7:= True;
  Rec('M2 ascii', (not High7) and not TRegEx.IsMatch(TD1.Get(FUThing), '(?<!\r)\n'), 'bytes');
  Reindex;
  D:= Eng(['doc-drift', '--qname', 'uThing.IThing', '--db', FDb], Ec);
  Rec('M3 current', not D.Contains('ddFactsBlockStale'), D.Trim);
  var H0: string:= TD1.Md5(FUThing);
  Eng(['document', '--unit', FUThing, '--db', FDb, '--apply'], Ec);
  Refresh;
  var H1: string:= TD1.Md5(FUThing);
  Rec('M3 idempotent', H0 = H1, H0 + ' vs ' + H1);
  TFile.Copy(FUThing + '.clean', FUThing, True);
  Src:= TD1.Get(FUThing);
  Src:= Src.Replace('Used in units: ' + Units0 + '</para>',
    'Used in units: ' + Units0 + '</para>' + #13#10 + '  /// <para>Used in classes: TForeign</para>');
  TD1.Put(FUThing, Src);
  Rec('setup injected', FactLine(Block, 'Used in classes:') = 'TForeign', 'injected');
  Reindex;
  D:= Eng(['doc-drift', '--qname', 'uThing.IThing', '--db', FDb], Ec);
  Rec('K1 not drift', not D.Contains('ddFactsBlockStale'), D.Trim);
  H0:= TD1.Md5(FUThing);
  Eng(['document', '--unit', FUThing, '--db', FDb, '--apply'], Ec);
  H1:= TD1.Md5(FUThing);
  Rec('K2 identical', H0 = H1, H0 + ' vs ' + H1);
  Src:= TD1.Get(FUThing);
  Src:= Src.Replace('Used in units: ' + Units0 + '</para>', 'Used in units: ' + Units0 + ', uThing</para>');
  TD1.Put(FUThing, Src);
  Reindex;
  D:= Eng(['doc-drift', '--qname', 'uThing.IThing', '--db', FDb], Ec);
  Rec('K3 stale', D.Contains('ddFactsBlockStale'), D.Trim);
  Refresh;
  Blk:= Block;
  Rec('K3 reaped', not TD1.M(FactLine(Blk, 'Used in units:'), '\buThing\b'), Blk);
  Rec('K3 classes survive', FactLine(Blk, 'Used in classes:') = 'TForeign', Blk);
end;

procedure TDLD2b4DocUsedInClassesTest.TearDownFixture;
begin
  FOk.Free;
  FDetail.Free;
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocUsedInClassesTest.SetupIndexBuilt;
begin
  Verify('setup index');
end;

procedure TDLD2b4DocUsedInClassesTest.SetupFactsWritten;
begin
  Verify('setup facts');
end;

procedure TDLD2b4DocUsedInClassesTest.SetupUsedInUnitsNamesImpl;
begin
  Verify('setup units impl');
end;

procedure TDLD2b4DocUsedInClassesTest.SetupImplementedBy;
begin
  Verify('setup implemented by');
end;

procedure TDLD2b4DocUsedInClassesTest.SetupAged;
begin
  Verify('setup aged');
end;

procedure TDLD2b4DocUsedInClassesTest.M1Stale;
begin
  Verify('M1 stale');
end;

procedure TDLD2b4DocUsedInClassesTest.M1Fixable;
begin
  Verify('M1 fixable');
end;

procedure TDLD2b4DocUsedInClassesTest.M2GoneFromUnits;
begin
  Verify('M2 gone');
end;

procedure TDLD2b4DocUsedInClassesTest.M2InClasses;
begin
  Verify('M2 in classes');
end;

procedure TDLD2b4DocUsedInClassesTest.M2UnitStays;
begin
  Verify('M2 unit stays');
end;

procedure TDLD2b4DocUsedInClassesTest.M2ForeignStays;
begin
  Verify('M2 foreign stays');
end;

procedure TDLD2b4DocUsedInClassesTest.M2Adjacent;
begin
  Verify('M2 adjacent');
end;

procedure TDLD2b4DocUsedInClassesTest.M2Ascii;
begin
  Verify('M2 ascii');
end;

procedure TDLD2b4DocUsedInClassesTest.M3Current;
begin
  Verify('M3 current');
end;

procedure TDLD2b4DocUsedInClassesTest.M3Idempotent;
begin
  Verify('M3 idempotent');
end;

procedure TDLD2b4DocUsedInClassesTest.SetupInjected;
begin
  Verify('setup injected');
end;

procedure TDLD2b4DocUsedInClassesTest.K1NotDrift;
begin
  Verify('K1 not drift');
end;

procedure TDLD2b4DocUsedInClassesTest.K2Identical;
begin
  Verify('K2 identical');
end;

procedure TDLD2b4DocUsedInClassesTest.K3Stale;
begin
  Verify('K3 stale');
end;

procedure TDLD2b4DocUsedInClassesTest.K3Reaped;
begin
  Verify('K3 reaped');
end;

procedure TDLD2b4DocUsedInClassesTest.K3ClassesSurvive;
begin
  Verify('K3 classes survive');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocUsedInClassesTest);

end.

unit DLT.T4gs2.TypePrefixExceptionAncestor;

/// <summary>Twin of run_type_prefix_exception_ancestor.ps1: type-name-prefix must not ask for "T" on an exception class whose ancestry leaves the index. Store-less lint (X), store-backed with a nil library (Y), the split library/project fixture via lint --library-db (B) and lint-all --db app --db lib (BA), the --fix --fix-naming rewrite on a copy (C) and a stale project index (S).</summary>
/// <remarks>Same 48 checks as the runner (one test per Check line). The engine is SPAWNED (DLT.T3s1.Common); DRAGLINT_RENAME_TEST_UNGATED=1 is set for the whole fixture, as the runner does (the naming fix's rename proof has no library here). The split fixture tests\lint-project\typeprefix-split is indexed in place (read only). Category t4gs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_type_prefix_exception_ancestor.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs2')]
  TDLT4gs2TypePrefixExceptionAncestorTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1TypePrefixExceptionAncestorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4gs1.Common,
  DLT.T4gs2.Common;

const
  CRule = 'type-name-prefix';
  CPrefixT = 'should start with the "T" prefix';

type
  /// <summary>Line numbers of the split fixture's declarations by name.</summary>
  TDeclLines = record
    Names: TArray<string>;
    Lines: TArray<Integer>;
    function Get(const pName: string): Integer;
  end;

function TDeclLines.Get(const pName: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(Names) do
    if SameText(Names[I], pName) and (I < Length(Lines)) then
      Exit(Lines[I]);
end;

function ProjFindings(pFx: TC4Fx; const pArgs: array of string): TArray<TT4sFind>;
begin
  Result:= TT4s.Findings(TT3.Go(pFx, pArgs).StdOut, CRule);
end;

function PrefixT(const pAll: TArray<TT4sFind>; pLine: Integer): Boolean;
begin
  var M: TArray<TT4sFind>:= TT4s.AtLine(pAll, pLine);
  Result:= (Length(M) = 1) and TT4g.Rx(M[0].Msg, CPrefixT);
end;

function HasLine(const pLines: TArray<string>; const pWanted: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if SameText(L, pWanted) then
      Exit(True);
end;

procedure AssertSet(pRec: TC4Rec; const pTag: string; const pFs: TArray<TT4sFind>; const pL: TDeclLines);
begin
  var One:= function(const pName, pSev, pRx: string; out pDetail: string): Boolean
    begin
      var M: TArray<TT4sFind>:= TT4s.AtLine(pFs, pL.Get(pName));
      Result:= (Length(M) = 1) and (M[0].Severity = pSev) and TT4g.Rx(M[0].Msg, pRx);
      pDetail:= (if Length(M) = 0 then 'no finding' else '[' + M[0].Severity + '] ' + M[0].Msg);
    end;
  var None:= function(const pName: string; out pDetail: string): Boolean
    begin
      var M: TArray<TT4sFind>:= TT4s.AtLine(pFs, pL.Get(pName));
      Result:= Length(M) = 0;
      pDetail:= IntToStr(Length(M)) + ' finding(s)';
    end;
  var D: string;
  var Ok: Boolean:= None('EKeyViolation', D);
  pRec.Add(pTag + '-B1 EKeyViolation(EDatabaseError): no finding (library hop)', Ok, D);
  Ok:= One('KeyViolation', 'info', 'the "E" prefix', D);
  pRec.Add(pTag + '-B2 KeyViolation(EDatabaseError): asks E (positive control)', Ok, D);
  Ok:= None('EBase', D);
  pRec.Add(pTag + '-B3a EBase(EDatabaseError): no finding', Ok, D);
  Ok:= None('EDerived', D);
  pRec.Add(pTag + '-B3b EDerived(EBase): no finding (two-level chain)', Ok, D);
  Ok:= One('Widget', 'info', 'the "T" prefix', D);
  pRec.Add(pTag + '-B4 Widget(TObject): asks T', Ok, D);
  Ok:= One('EWidget', 'info', 'the "T" prefix', D);
  pRec.Add(pTag + '-B5 EWidget(TLibThing): asks T (E is no exemption)', Ok, D);
  Ok:= One('Foo', 'error', '^Ancestor "', D);
  pRec.Add(pTag + '-B6 Foo(TVendorThing): one error gap finding, no prefix finding', Ok, D);
  Ok:= One('Vendor', 'error', '^Ancestor "', D);
  pRec.Add(pTag + '-B7 Vendor(EVendorBase): one error gap finding', Ok, D);
  Ok:= One('EVendor', 'error', '^Ancestor "', D);
  pRec.Add(pTag + '-B8 EVendor(EVendorBase): one error gap finding', Ok, D);
  Ok:= One('Plain', 'info', 'the "T" prefix', D);
  pRec.Add(pTag + '-B9 Plain = class: asks T', Ok, D);
  Ok:= One('Svc', 'info', 'the "I" prefix', D);
  pRec.Add(pTag + '-B10 Svc = interface: asks I', Ok, D);
  Ok:= One('Rec', 'info', '^Record .*the "T" prefix', D);
  pRec.Add(pTag + '-B11 Rec = record: asks T, says Record', Ok, D);
  pRec.Add(pTag + ' total finding count is 9 (nothing extra)', Length(pFs) = 9, 'count=' + IntToStr(Length(pFs)));  // dl:ok magic-literal@41c7 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
end;

procedure TDLT4gs2TypePrefixExceptionAncestorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4gs2excanc');
  try
    // Section A: store-less lint of a fixture (no --db)
    Fx.Put('ExcPrefix.pas', TT4s.Src(['unit ExcPrefix;', '', 'interface', '', 'uses', '  Data.DB;', '', 'type',
      '  EKeyViolation = class(EDatabaseError);', '  EQualified = class(Data.DB.EDatabaseError);',
      '  EPlain = class(Exception);', '  Widget = class(TObject);', '  EWidget = class(TObject);', '',
      'implementation', '', 'end.']));
    var A: TArray<TT4sFind>:= ProjFindings(Fx, ['lint', Fx.P('ExcPrefix.pas'), '--rule', CRule, '--json']);
    var Ad: string:= 'lines: ' + TT4s.LinesText(A);
    FRec.Add('X1 EKeyViolation = class(EDatabaseError): no finding', Length(TT4s.AtLine(A, 9)) = 0, Ad);  // dl:ok magic-literal@44dc -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('X2 EQualified = class(Data.DB.EDatabaseError): no finding', Length(TT4s.AtLine(A, 10)) = 0, Ad);  // dl:ok magic-literal@1168 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('X3 EPlain = class(Exception): no finding', Length(TT4s.AtLine(A, 11)) = 0, Ad);  // dl:ok magic-literal@b41f -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('X4 Widget = class(TObject) still fires (positive control)', Length(TT4s.AtLine(A, 12)) > 0, Ad);  // dl:ok magic-literal@f3da -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('X5 EWidget = class(TObject) still fires: E alone is no exemption', Length(TT4s.AtLine(A, 13)) > 0, Ad);  // dl:ok magic-literal@6c74 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check

    // Section Y: store-backed, library store forced nil
    Fx.Put('store\StoreChain.pas', TT4s.Src(['unit StoreChain;', '', 'interface', '', 'type',
      '  EWidget = class(TObject);', '  Foo = class(EWidget);', '  Widget = class(TObject);', '', 'implementation', '', 'end.']));
    TT3.Go(Fx, ['index', Fx.P('store'), '--db', Fx.P('store.sqlite')]);
    var S: TArray<TT4sFind>:= ProjFindings(Fx, ['lint', Fx.P('store\StoreChain.pas'), '--db', Fx.P('store.sqlite'),
      '--library-db', Fx.P('no-such-library.sqlite'), '--rule', CRule, '--json']);
    var Sd: string:= 'lines: ' + TT4s.LinesText(S);
    FRec.Add('Y1 store-backed, no lib: EWidget = class(TObject) asks for T', PrefixT(S, 6), Sd);  // dl:ok magic-literal@95bb -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('Y2 store-backed, no lib: Foo = class(EWidget) asks for T', PrefixT(S, 7), Sd);  // dl:ok magic-literal@e007 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('Y3 store-backed, no lib: Widget = class(TObject) asks for T', PrefixT(S, 8), Sd);  // dl:ok magic-literal@c1ad -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check

    // Section B: split library/project fixture
    var FixDir: string:= TDLPaths.Repo('tests\lint-project\typeprefix-split');
    var LibDir: string:= TPath.Combine(FixDir, 'lib');
    var AppDir: string:= TPath.Combine(FixDir, 'app');
    var Apas: string:= TPath.Combine(AppDir, 'typeprefixapp.pas');
    var LibDb: string:= Fx.P('tp_lib.sqlite');
    var AppDb: string:= Fx.P('tp_app.sqlite');
    TT3.Go(Fx, ['index', LibDir, '--db', LibDb]);
    TT3.Go(Fx, ['index', AppDir, '--db', AppDb]);
    FRec.Add('B0a both fixture dbs built', FileExists(LibDb) and FileExists(AppDb), 'index failed');
    var Qa: string:= TT3.Go(Fx, ['query', '--name', 'EDatabaseError', '--db', AppDb, '--json']).StdOut;
    var Ql: string:= TT3.Go(Fx, ['query', '--name', 'EDatabaseError', '--db', LibDb, '--json']).StdOut;
    FRec.Add('B0b premise: EDatabaseError NOT in the app db', not TT4g.Rx(Qa, 'EDatabaseError'), 'the split is gone');
    FRec.Add('B0c premise: EDatabaseError IS in the lib db', TT4g.Rx(Ql, 'EDatabaseError'), 'lib db lacks it');

    var Src: TArray<string>:= TFile.ReadAllLines(Apas, TEncoding.ASCII);
    var L: TDeclLines;
    L.Names:= ['EKeyViolation', 'KeyViolation', 'EBase', 'EDerived', 'Widget', 'EWidget', 'Foo', 'Vendor', 'EVendor', 'Plain', 'Svc', 'Rec'];
    var Missing: string:= '';
    for var N: string in L.Names do
    begin
      var Found: Integer:= -1;
      for var I: Integer:= 0 to High(Src) do
        if TRegEx.IsMatch(Src[I], '^\s+' + TRegEx.Escape(N) + '\s*=', [roIgnoreCase]) then
        begin
          Found:= I + 1;
          Break;
        end;
      L.Lines:= L.Lines + [Found];
      if Found = -1 then
        Missing:= Missing + ' ' + N;
    end;
    FRec.Add('B0d fixture lines located', Missing = '', Missing);

    AssertSet(FRec, 'B', ProjFindings(Fx, ['lint', Apas, '--db', AppDb, '--library-db', LibDb, '--rule', CRule, '--json']), L);
    AssertSet(FRec, 'BA', ProjFindings(Fx, ['lint-all', '--db', AppDb, '--db', LibDb, '--rule', CRule, '--json']), L);

    // Section C: --fix --fix-naming on a copy
    TDirectory.CreateDirectory(Fx.P('fix\lib'));
    TFile.Copy(TPath.Combine(LibDir, 'typeprefixlib.pas'), Fx.P('fix\lib\typeprefixlib.pas'));
    var Cpas: string:= Fx.P('fix\app\typeprefixfix.pas');
    Fx.Put('fix\app\typeprefixfix.pas', TT4s.Src(['unit typeprefixfix;', '', 'interface', '', 'uses', '  typeprefixlib;', '', 'type',
      '  KeyDup = class(EDatabaseError);', '  Widget = class(TObject);', '  Foo = class(TVendorThing);',
      '  EKeyViolation = class(EDatabaseError);', '', 'implementation', '', 'end.']));
    TT3.Go(Fx, ['index', Fx.P('fix\lib'), '--db', Fx.P('fix\c_lib.sqlite')]);
    TT3.Go(Fx, ['index', Fx.P('fix\app'), '--db', Fx.P('fix\c_app.sqlite')]);
    TT3.Go(Fx, ['lint', Cpas, '--db', Fx.P('fix\c_app.sqlite'), '--library-db', Fx.P('fix\c_lib.sqlite'),
      '--fix', '--fix-naming', '--apply', '--rule', CRule]);
    var Out: TArray<string>:= TFile.ReadAllLines(Cpas, TEncoding.ASCII);
    var OutTxt: string:= string.Join(#10, Out);
    FRec.Add('C1 KeyDup = class(EDatabaseError) became EKeyDup', HasLine(Out, '  EKeyDup = class(EDatabaseError);'), OutTxt);
    FRec.Add('C2 Widget = class(TObject) became TWidget', HasLine(Out, '  TWidget = class(TObject);'), OutTxt);
    FRec.Add('C3 Foo = class(TVendorThing) untouched (gap)', HasLine(Out, '  Foo = class(TVendorThing);'), OutTxt);
    FRec.Add('C4 EKeyViolation = class(EDatabaseError) untouched', HasLine(Out, '  EKeyViolation = class(EDatabaseError);'), OutTxt);
    FRec.Add('C5 no TEKeyDup / TKeyDup / TEKeyViolation / TKeyViolation anywhere',
      not TT4g.Rx(OutTxt, 'TEKeyDup|TKeyDup|TEKeyViolation|TKeyViolation'), OutTxt);

    // Section S: stale project index
    var StPas: string:= Fx.P('stale\StaleUnit.pas');
    Fx.Put('stale\StaleUnit.pas', TT4s.Src(['unit StaleUnit;', '', 'interface', '', 'type', '  Widget = class(TObject);', '', 'implementation', '', 'end.']));
    TT3.Go(Fx, ['index', Fx.P('stale'), '--db', Fx.P('stale.sqlite')]);
    Fx.Put('stale\StaleUnit.pas', TT4s.Src(['unit StaleUnit;', '', 'interface', '', 'type', '  Widget = class(TObject);',
      '  EStale1 = class(Exception);', '  Stale2 = class(TObject);', '', 'implementation', '', 'end.']));
    var Stf: TArray<TT4sFind>:= ProjFindings(Fx, ['lint', StPas, '--db', Fx.P('stale.sqlite'), '--library-db', LibDb, '--rule', CRule, '--json']);
    var Stl: string:= 'lines: ' + TT4s.LinesText(Stf);
    FRec.Add('S1 stale: indexed Widget = class(TObject) still asks for T (positive control)', PrefixT(Stf, 6), Stl);  // dl:ok magic-literal@08ad -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('S2 stale: EStale1 = class(Exception) has no finding', Length(TT4s.AtLine(Stf, 7)) = 0, Stl);  // dl:ok magic-literal@410b -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    FRec.Add('S3 stale: Stale2 = class(TObject) has no finding', Length(TT4s.AtLine(Stf, 8)) = 0, Stl);  // dl:ok magic-literal@5745 -- REVIEWED 2026-12-06 DTEST4G: expected fixture line number or literal copied from the runner check
    TT3.Go(Fx, ['lint', StPas, '--db', Fx.P('stale.sqlite'), '--library-db', LibDb, '--fix', '--fix-naming', '--apply', '--rule', CRule]);
    var StOut: TArray<string>:= TFile.ReadAllLines(StPas, TEncoding.ASCII);
    FRec.Add('S4 stale --fix --fix-naming: EStale1 unchanged', HasLine(StOut, '  EStale1 = class(Exception);'), string.Join(#10, StOut));
    FRec.Add('S5 stale --fix --fix-naming: Stale2 unchanged', HasLine(StOut, '  Stale2 = class(TObject);'), string.Join(#10, StOut));
  finally
    Fx.Free;
    SetEnvironmentVariable('DRAGLINT_RENAME_TEST_UNGATED', nil);
  end;
end;

procedure TDLT4gs2TypePrefixExceptionAncestorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs2TypePrefixExceptionAncestorTest.T1TypePrefixExceptionAncestorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function SetIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + '-B1 EKeyViolation(EDatabaseError): no finding (library hop)',
    pTag + '-B2 KeyViolation(EDatabaseError): asks E (positive control)',
    pTag + '-B3a EBase(EDatabaseError): no finding',
    pTag + '-B3b EDerived(EBase): no finding (two-level chain)',
    pTag + '-B4 Widget(TObject): asks T',
    pTag + '-B5 EWidget(TLibThing): asks T (E is no exemption)',
    pTag + '-B6 Foo(TVendorThing): one error gap finding, no prefix finding',
    pTag + '-B7 Vendor(EVendorBase): one error gap finding',
    pTag + '-B8 EVendor(EVendorBase): one error gap finding',
    pTag + '-B9 Plain = class: asks T',
    pTag + '-B10 Svc = interface: asks I',
    pTag + '-B11 Rec = record: asks T, says Record',
    pTag + ' total finding count is 9 (nothing extra)'];
end;

function AllIds: TArray<string>;
begin
  Result:= ['X1 EKeyViolation = class(EDatabaseError): no finding',
    'X2 EQualified = class(Data.DB.EDatabaseError): no finding',
    'X3 EPlain = class(Exception): no finding',
    'X4 Widget = class(TObject) still fires (positive control)',
    'X5 EWidget = class(TObject) still fires: E alone is no exemption',
    'Y1 store-backed, no lib: EWidget = class(TObject) asks for T',
    'Y2 store-backed, no lib: Foo = class(EWidget) asks for T',
    'Y3 store-backed, no lib: Widget = class(TObject) asks for T',
    'B0a both fixture dbs built', 'B0b premise: EDatabaseError NOT in the app db',
    'B0c premise: EDatabaseError IS in the lib db', 'B0d fixture lines located'];
  Result:= Result + SetIds('B') + SetIds('BA') + [
    'C1 KeyDup = class(EDatabaseError) became EKeyDup',
    'C2 Widget = class(TObject) became TWidget',
    'C3 Foo = class(TVendorThing) untouched (gap)',
    'C4 EKeyViolation = class(EDatabaseError) untouched',
    'C5 no TEKeyDup / TKeyDup / TEKeyViolation / TKeyViolation anywhere',
    'S1 stale: indexed Widget = class(TObject) still asks for T (positive control)',
    'S2 stale: EStale1 = class(Exception) has no finding',
    'S3 stale: Stale2 = class(TObject) has no finding',
    'S4 stale --fix --fix-naming: EStale1 unchanged',
    'S5 stale --fix --fix-naming: Stale2 unchanged'];
end;

initialization
  TC4Registry.Add('T1TypePrefixExceptionAncestorCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4gs2TypePrefixExceptionAncestorTest);

end.

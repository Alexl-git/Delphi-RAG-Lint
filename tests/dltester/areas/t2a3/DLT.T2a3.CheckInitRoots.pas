unit DLT.T2a3.CheckInitRoots;

/// <summary>check-init lane HBROOTS (1.52): the happens-before roots (DRagLint.Query.HappensBefore.Roots, spec 5.2).
/// c1 the roots-order chain is OrdC, OrdB, OrdA, OrdD, then the program block, reliable; c2 the same order is what
/// `init-order-hazard` (lint-all) reports, with a control (no hazard row for OrdD); c3 the roots-conditional chain is
/// unreliable at CndX.pas; c4 no ordered root is itself escaped; c5 each escape class of spec 5.2 is reported with its
/// class name; c6 controls: plain routines are NOT escaped; c7 an unknown QName answers `&lt;missing&gt;`.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_roots.ps1 (6 checks + 18 escape cases -> 24 tests). The runner
/// compiled tests\fixtures\happens-before\roots-harness\RootsHarness.dpr with dcc64 and parsed its CHAIN / ROOT / ESC
/// lines; the twin calls LoadRoots and THbEscapeClassifier directly (white-box, same units) and builds the same facts.
/// Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_check_init_roots.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitRootsTest = class
  strict private
    FWork: string;
    FDb: string;
    FChains: TArray<string>;
    FRootClasses: TArray<string>;
    FQNames: TArray<string>;
    FEscClasses: TArray<string>;
    FHazards: TArray<string>;
    FHazardFiles: TArray<string>;
    function Chain(const pProgram: string): TArray<string>;
    function Hazard(const pFile, pLater, pEarlier: string): Boolean;
    function IndexOfUnit(const pUnits: TArray<string>; const pName: string): Integer;
  public
    /// <summary>Stages and indexes the three fixtures, reads roots and escape classes, and lints init-order-hazard.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>c1: the roots-order chain is C, B, A, D plus the program block, reliable.</summary>
    [Test] procedure C1RootsOrderChain;
    /// <summary>c2: init-order-hazard says OrdB initializes after OrdC, as the chain says.</summary>
    [Test] procedure C2BAfterC;
    /// <summary>c2: init-order-hazard says OrdA initializes after OrdB, as the chain says.</summary>
    [Test] procedure C2AAfterB;
    /// <summary>c2 CONTROL: no hazard row for OrdD (and at least two rows exist).</summary>
    [Test] procedure C2ControlNoRowForOrdD;
    /// <summary>c3: the roots-conditional chain is unreliable at CndX.pas.</summary>
    [Test] procedure C3ConditionalChainUnreliable;
    /// <summary>c4 CONTROL: no ordered root is itself escaped.</summary>
    [Test] procedure C4ControlNoOrderedRootEscaped;
    /// <summary>c5/c6/c7: the escape class of one routine.</summary>
    /// <param name="pIndex">Index into the QName / expected-class table.</param>
    [Test]
    [TestCase('c5 EscForm.TEscMainForm.BtnGoClick', '0')] [TestCase('c5 EscUnit.TEscPub.PubMethod', '1')]
    [TestCase('c5 EscUnit.TEscMsg.WMNull', '2')] [TestCase('c5 EscUnit.TEscJob.Run', '3')]
    [TestCase('c5 EscUnit.EscAddrProc', '4')] [TestCase('c5 EscUnit.TEscHolder.HandlerEvt', '5')]
    [TestCase('c5 EscUnit.EscExported', '6')] [TestCase('c5 EscUnit.TEscThread.Execute', '7')]
    [TestCase('c5 EscUnit.TEscCls.CreateCls', '8')] [TestCase('c5 EscUnit.EscOrphan', '9')]
    [TestCase('c5 EscUnit.finalization', '10')] [TestCase('c6 CONTROL EscUnit.EscPlain', '11')]
    [TestCase('c6 CONTROL EscUnit.EscDriver', '12')] [TestCase('c6 CONTROL EscUnit.TEscChild.DoIt', '13')]
    [TestCase('c6 CONTROL EscUnit.TEscBase.DoIt', '14')] [TestCase('c6 CONTROL EscUnit.EscValue', '15')]
    [TestCase('c6 CONTROL EscUnit.TEscHolder.GetCount', '16')] [TestCase('c7 EscUnit.NoSuchRoutine', '17')]
    procedure EscapeClass(pIndex: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Query.HappensBefore.Roots,
  DRagLint.Storage.SQLite,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  // QName -> expected escape class (the runner's $esc table, in its order).
  ESC_CASES: array[0..17] of array[0..1] of string = (
    ('EscForm.TEscMainForm.BtnGoClick', 'dfm-event'), ('EscUnit.TEscPub.PubMethod', 'published'),
    ('EscUnit.TEscMsg.WMNull', 'message-handler'), ('EscUnit.TEscJob.Run', 'interface-method'),
    ('EscUnit.EscAddrProc', 'address-taken'), ('EscUnit.TEscHolder.HandlerEvt', 'address-taken'),
    ('EscUnit.EscExported', 'exported'), ('EscUnit.TEscThread.Execute', 'thread-execute'),
    ('EscUnit.TEscCls.CreateCls', 'class-ctor-dtor'), ('EscUnit.EscOrphan', 'zero-callers'),
    ('EscUnit.finalization', 'finalization'), ('EscUnit.EscPlain', 'none'), ('EscUnit.EscDriver', 'none'),
    ('EscUnit.TEscChild.DoIt', 'none'), ('EscUnit.TEscBase.DoIt', 'none'), ('EscUnit.EscValue', 'none'),
    ('EscUnit.TEscHolder.GetCount', 'none'), ('EscUnit.NoSuchRoutine', '<missing>'));
  CHAIN_PARTS = 4;  // program | unreliable | reason | names
  MIN_ORDERED_ROOTS = 5;
  MIN_HAZARD_ROWS = 2;

procedure TDLT2a3CheckInitRootsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-hbroots');
  var Src: string:= TPath.Combine(FWork, 'src');
  for var Fx: string in ['roots-order', 'roots-conditional', 'roots-escaped'] do
    TDirectory.Copy(TDLPaths.Repo('tests\fixtures\happens-before\' + Fx), TPath.Combine(Src, Fx));
  FDb:= TPath.Combine(FWork, 'roots.sqlite');
  var Code: Integer;
  TT2a3.Verb(['index', Src, '--db', FDb], FWork, Code);
  if Code <> 0 then
    raise EInvalidOpException.CreateFmt('index exit %d', [Code]);
  // What RootsHarness.dpr printed: CHAIN|<program>|<unreliable>|<reason>|<names>, ROOT rows, ESC rows.
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var Classifier: THbEscapeClassifier:= THbEscapeClassifier.Create(Store);
  try
    for var C: THbRootChain in LoadRoots(Store).Chains do
    begin
      var Names: string:= '';
      for var R: THbOrderedRoot in C.Roots do
        Names:= Names + (if Names = '' then '' else ';') + R.Display;
      FChains:= FChains + [Format('%s|%d|%s|%s', [C.ProgramName, Ord(C.Unreliable), C.UnreliableReason, Names])];
      for var R: THbOrderedRoot in C.Roots do
        FRootClasses:= FRootClasses + [EscapeClassCode(Classifier.ClassOf(R.SymbolId))];
    end;
    for var I: Integer:= 0 to High(ESC_CASES) do
    begin
      var Syms: TArray<TSymbol>:= Store.FindSymbolsByQualifiedName(ESC_CASES[I][0]);
      FQNames:= FQNames + [ESC_CASES[I][0]];
      FEscClasses:= FEscClasses + [(if Length(Syms) = 0 then '<missing>' else if Length(Syms) > 1 then '<ambiguous>'
        else EscapeClassCode(Classifier.ClassOf(Syms[0].Id)))];
    end;
  finally
    Classifier.Free;
  end;
  var Raw: string:= TDLEngine.Run(['lint-all', '--db', FDb, '--rule', 'init-order-hazard', '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B >= 0 then
    for var F: TDLFinding in TDLJson.Findings(Raw.Substring(B)).Items do
    begin
      FHazards:= FHazards + [F.Message];
      FHazardFiles:= FHazardFiles + [TPath.GetFileName(F.FilePath)];
    end;
end;

procedure TDLT2a3CheckInitRootsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLT2a3CheckInitRootsTest.Chain(const pProgram: string): TArray<string>;
begin
  // The fields of the one CHAIN row of a program: [program, unreliable, reason, names]; empty strings when absent.
  Result:= ['', '', '', ''];
  for var C: string in FChains do
    if C.StartsWith(pProgram + '|') then
      Exit(C.Split(['|'], CHAIN_PARTS));
end;

function TDLT2a3CheckInitRootsTest.Hazard(const pFile, pLater, pEarlier: string): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to High(FHazards) do
    if (FHazardFiles[I] = pFile)
      and TT2a3.Rx(FHazards[I], 'but ' + pLater + ' initializes after ' + pEarlier + ' in RootsOrder\.dpr:') then
      Exit(True);
end;

function TDLT2a3CheckInitRootsTest.IndexOfUnit(const pUnits: TArray<string>; const pName: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pUnits) do
    if pUnits[I].Replace('initialization of ', '') = pName then
      Exit(I);
end;

procedure TDLT2a3CheckInitRootsTest.C1RootsOrderChain;
begin
  var O: TArray<string>:= Chain('RootsOrder.dpr');
  Assert.IsTrue((O[3] = 'initialization of OrdC;initialization of OrdB;initialization of OrdA;initialization of OrdD;'
    + 'program block of RootsOrder.dpr') and (O[1] = '0'), 'got ' + string.Join('|', O));
end;

procedure TDLT2a3CheckInitRootsTest.C2BAfterC;
begin
  var Units: TArray<string>:= Chain('RootsOrder.dpr')[3].Split([';']);
  var C: Integer:= IndexOfUnit(Units, 'OrdC');
  Assert.IsTrue(Hazard('OrdC.pas', 'OrdB', 'OrdC') and (C >= 0) and (C < IndexOfUnit(Units, 'OrdB')),
    'OrdB initializes after OrdC, as the chain says');
end;

procedure TDLT2a3CheckInitRootsTest.C2AAfterB;
begin
  var Units: TArray<string>:= Chain('RootsOrder.dpr')[3].Split([';']);
  var B: Integer:= IndexOfUnit(Units, 'OrdB');
  Assert.IsTrue(Hazard('OrdB.pas', 'OrdA', 'OrdB') and (B >= 0) and (B < IndexOfUnit(Units, 'OrdA')),
    'OrdA initializes after OrdB, as the chain says');
end;

procedure TDLT2a3CheckInitRootsTest.C2ControlNoRowForOrdD;
begin
  var D: Integer:= 0;
  for var F: string in FHazardFiles do
    if F = 'OrdD.pas' then
      Inc(D);
  Assert.IsTrue((Length(FHazards) >= MIN_HAZARD_ROWS) and (D = 0), Format('rows: %d, OrdD: %d', [Length(FHazards), D]));
end;

procedure TDLT2a3CheckInitRootsTest.C3ConditionalChainUnreliable;
begin
  var C: TArray<string>:= Chain('RootsCond.dpr');
  Assert.IsTrue((C[1] = '1') and C[2].StartsWith('CndX.pas:'), 'got ' + string.Join('|', C));
end;

procedure TDLT2a3CheckInitRootsTest.C4ControlNoOrderedRootEscaped;
begin
  var Escaped: string:= '';
  for var R: string in FRootClasses do
    if R <> 'none' then
      Escaped:= Escaped + R + ' / ';
  Assert.IsTrue((Length(FRootClasses) >= MIN_ORDERED_ROOTS) and (Escaped = ''),
    Format('roots: %d, escaped: %s', [Length(FRootClasses), Escaped]));
end;

procedure TDLT2a3CheckInitRootsTest.EscapeClass(pIndex: Integer);
begin
  if not InRange(pIndex, 0, High(ESC_CASES)) then
    raise ERangeError.Create('escape case index');
  if not InRange(pIndex, 0, High(FEscClasses)) then
    raise ERangeError.Create('escape class index');
  if not InRange(pIndex, 0, High(FQNames)) then
    raise ERangeError.Create('qname index');
  Assert.AreEqual(ESC_CASES[pIndex][1], FEscClasses[pIndex], FQNames[pIndex]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitRootsTest);

end.
